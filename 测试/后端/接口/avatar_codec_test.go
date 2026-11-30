package jobsim

import (
	"bytes"
	"encoding/binary"
	"hash/crc32"
	"image"
	"image/color"
	"image/jpeg"
	"image/png"
	"testing"
)

func TestAvatarDecodeAndCanonicalOutputs(t *testing.T) {
	source := image.NewNRGBA(image.Rect(0, 0, 200, 100))
	for y := 0; y < 100; y++ {
		for x := 0; x < 200; x++ {
			source.SetNRGBA(x, y, color.NRGBA{220, 30, 10, 128})
		}
	}
	var encoded bytes.Buffer
	if e := png.Encode(&encoded, source); e != nil {
		t.Fatal(e)
	}
	decoded, e := decodeStaticAvatar(encoded.Bytes())
	if e != nil {
		t.Fatal(e)
	}
	for _, size := range []int{512, 128} {
		out, e := encodeAvatarSquare(decoded, size)
		if e != nil {
			t.Fatal(e)
		}
		img, e := jpeg.Decode(bytes.NewReader(out))
		if e != nil {
			t.Fatal(e)
		}
		if img.Bounds().Dx() != size || img.Bounds().Dy() != size {
			t.Fatal("canonical dimensions differ")
		}
		r, g, b, _ := img.At(size/2, size/2).RGBA()
		if r < 50000 || g < 30000 || b < 30000 {
			t.Fatal("alpha was not flattened on a white background")
		}
	}
	if _, e = decodeStaticAvatar([]byte("untrusted filename.png")); e == nil {
		t.Fatal("non-image accepted")
	}
	if _, e = decodeStaticAvatar([]byte("GIF89a\x01\x00\x01\x00\x00\x00\x00")); e == nil {
		t.Fatal("dynamic avatar accepted")
	}
	// APNG is rejected from its structured animation-control chunk, even when the default frame is valid PNG.
	payload := make([]byte, 8)
	binary.BigEndian.PutUint32(payload, 2)
	chunk := append([]byte("acTL"), payload...)
	control := make([]byte, 4)
	binary.BigEndian.PutUint32(control, 8)
	control = append(control, chunk...)
	crc := make([]byte, 4)
	binary.BigEndian.PutUint32(crc, crc32.ChecksumIEEE(chunk))
	control = append(control, crc...)
	animated := append(append(append([]byte{}, encoded.Bytes()[:33]...), control...), encoded.Bytes()[33:]...)
	if _, e = decodeStaticAvatar(animated); e == nil {
		t.Fatal("APNG accepted as a static avatar")
	}
}

func TestAvatarFilePublishIsIdempotentAndNeverOverwrites(t *testing.T) {
	a := &App{Config: Config{StateDir: t.TempDir(), Key: bytes.Repeat([]byte{42}, 32)}}
	id := a.avatarObjectID("owner", "stable-operation", "root")
	if id == a.avatarObjectID("other-owner", "stable-operation", "root") || id == a.avatarObjectID("owner", "stable-operation", "thumbnail") {
		t.Fatal("avatar output identity escaped its owner or kind")
	}
	if e := a.writeAvatarFile(id, []byte("first complete canonical bytes")); e != nil {
		t.Fatal(e)
	}
	if e := a.writeAvatarFile(id, []byte("first complete canonical bytes")); e != nil {
		t.Fatal(e)
	}
	if e := a.writeAvatarFile(id, []byte("different output")); e == nil {
		t.Fatal("prior output overwritten")
	}
}

func TestAvatarVideoDurationAndUploadBudget(t *testing.T) {
	box := func(kind string, parts ...[]byte) []byte {
		out := append(make([]byte, 4), kind...)
		for _, part := range parts {
			out = append(out, part...)
		}
		binary.BigEndian.PutUint32(out[:4], uint32(len(out)))
		return out
	}
	videoFixture := func(milliseconds uint32) []byte {
		tkhd := make([]byte, 8)
		binary.BigEndian.PutUint32(tkhd[:4], 640<<16)
		binary.BigEndian.PutUint32(tkhd[4:], 480<<16)
		mdhd := make([]byte, 20)
		binary.BigEndian.PutUint32(mdhd[12:16], 1_000)
		binary.BigEndian.PutUint32(mdhd[16:20], milliseconds)
		hdlr := append(make([]byte, 8), "vide"...)
		return bytes.Join([][]byte{
			box("ftyp", []byte("isom\x00\x00\x00\x00")),
			box("moov", box("trak", box("tkhd", tkhd), box("mdia", box("mdhd", mdhd), box("hdlr", hdlr)))),
			box("mdat", []byte{1}),
		}, nil)
	}
	if !validateAvatarVideo(videoFixture(60_000)) {
		t.Fatal("a one-minute silent video was rejected")
	}
	if validateAvatarVideo(videoFixture(60_001)) {
		t.Fatal("a video longer than one minute was accepted")
	}
	prefix := []byte(avatarVideoPrefix)
	if limit, err := avatarUploadLimit(prefix, avatarImageUploadLimit+1); err != nil || limit != mediaUploadFileLimit {
		t.Fatalf("video incorrectly used the image avatar limit: %d, %v", limit, err)
	}
	if _, err := avatarUploadLimit(prefix, mediaUploadFileLimit+1); err == nil {
		t.Fatal("video exceeded the standard media service budget")
	}
	if _, err := avatarUploadLimit([]byte("GIF89a"), avatarImageUploadLimit+1); err == nil {
		t.Fatal("GIF bypassed the image avatar limit")
	}
}

func TestAvatarVideoPrivatePlaybackKeepsPublicRootSilent(t *testing.T) {
	box := func(kind string, parts ...[]byte) []byte {
		out := append(make([]byte, 4), kind...)
		for _, part := range parts {
			out = append(out, part...)
		}
		binary.BigEndian.PutUint32(out[:4], uint32(len(out)))
		return out
	}
	track := func(handler string, duration uint32) []byte {
		tkhd := make([]byte, 8)
		if handler == "vide" {
			binary.BigEndian.PutUint32(tkhd[0:4], 640<<16)
			binary.BigEndian.PutUint32(tkhd[4:8], 480<<16)
		}
		mdhd := make([]byte, 20)
		binary.BigEndian.PutUint32(mdhd[12:16], 1000)
		binary.BigEndian.PutUint32(mdhd[16:20], duration)
		hdlr := append(make([]byte, 8), handler...)
		return box("trak", box("tkhd", tkhd), box("mdia", box("mdhd", mdhd), box("hdlr", hdlr)))
	}
	movie := func(tracks ...[]byte) []byte {
		return bytes.Join([][]byte{box("ftyp", []byte("isom\x00\x00\x00\x00")), box("moov", tracks...), box("mdat", []byte{1})}, nil)
	}
	var poster bytes.Buffer
	if err := png.Encode(&poster, image.NewRGBA(image.Rect(0, 0, 16, 16))); err != nil {
		t.Fatal(err)
	}
	video := track("vide", 5000)
	silent := movie(video)
	audible := movie(track("soun", 5000), video)
	encode := func(first, second []byte) []byte {
		header := make([]byte, 8)
		binary.BigEndian.PutUint32(header[0:4], uint32(poster.Len()))
		binary.BigEndian.PutUint32(header[4:8], uint32(len(first)))
		return bytes.Join([][]byte{[]byte(avatarVideoWithPlaybackPrefix), header, poster.Bytes(), first, second}, nil)
	}
	root, thumbnail, owner, err := decodeAvatarVideoPlayback(encode(silent, audible))
	if err != nil || len(thumbnail) == 0 || !bytes.Equal(root, silent) || !bytes.Equal(owner, audible) {
		t.Fatalf("video variants not preserved: %v", err)
	}
	for _, malformed := range [][]byte{
		encode(audible, audible), encode(silent, silent), encode(silent, movie(video, track("soun", 60_001))),
		encode(silent, movie(video, track("soun", 5000), track("text", 5000))),
	} {
		if _, _, _, err := decodeAvatarVideoPlayback(malformed); err == nil {
			t.Fatal("malformed playback was accepted")
		}
	}
	if limit, err := avatarUploadLimit([]byte(avatarVideoWithPlaybackPrefix), avatarImageUploadLimit+1); err != nil || limit != mediaUploadFileLimit {
		t.Fatalf("private playback incorrectly used the image upload budget: %d, %v", limit, err)
	}
}
