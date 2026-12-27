// JobsIM registration challenges are issued by the identity service.
package jobsim

import (
	"bytes"
	"context"
	"crypto/hmac"
	"crypto/rand"
	"encoding/base64"
	"fmt"
	"image"
	"image/color"
	"image/png"
	"math"
	"math/big"
	"net"
	"net/http"
	"strings"
	"time"
)

func init() {
	migrations["identity"] += `
 CREATE TABLE IF NOT EXISTS auth.registration_captchas(
 id uuid PRIMARY KEY, code_digest bytea NOT NULL, restore_epoch bigint NOT NULL,
 expires_at timestamptz NOT NULL);
 CREATE INDEX IF NOT EXISTS registration_captchas_expiry ON auth.registration_captchas(expires_at);
 CREATE TABLE IF NOT EXISTS auth.contact_send_deadlines(
 bucket bytea PRIMARY KEY, retry_at timestamptz NOT NULL);
 CREATE INDEX IF NOT EXISTS contact_deadlines_expiry ON auth.contact_send_deadlines(retry_at);
 `
}

func (a *App) registrationCaptcha(w http.ResponseWriter, r *http.Request) error {
	w.Header().Set("Cache-Control", "no-store")
	if err := a.anonymousAuthOrigin(r); err != nil {
		return err
	}
	var input struct {
		PreviousID string `json:"previousId"`
	}
	if err := decode(r, &input); err != nil {
		return err
	}
	ctx := r.Context()
	host, _, _ := net.SplitHostPort(r.RemoteAddr)
	if err := a.rate(ctx, "captcha:"+host, 20); err != nil {
		return err
	}
	for _, feature := range []string{"registration", "registration_captcha"} {
		if err := a.requireFeature(ctx, feature); err != nil {
			return err
		}
	}
	epoch, err := a.currentIdentityEpoch(ctx)
	if err != nil {
		return err
	}
	number, err := rand.Int(rand.Reader, big.NewInt(100000))
	if err != nil {
		return err
	}
	code := fmt.Sprintf("%05d", number.Int64())
	data, err := renderRegistrationCode(code)
	if err != nil {
		return err
	}
	id := newID()
	if !validAssetID(input.PreviousID) {
		input.PreviousID = ""
	}
	var expires time.Time
	err = a.DB.QueryRow(ctx, `WITH cleanup AS (
 DELETE FROM auth.registration_captchas WHERE id=NULLIF($4,'')::uuid OR id IN
 (SELECT id FROM auth.registration_captchas WHERE expires_at<=clock_timestamp() LIMIT 64 FOR UPDATE SKIP LOCKED))
 INSERT INTO auth.registration_captchas(id,code_digest,restore_epoch,expires_at)
 VALUES($1,$2,$3,clock_timestamp()+interval '3 minutes') RETURNING expires_at`,
		id, keyedDigest(a.Config.Key, "registration-captcha:"+id, []byte(code)), epoch, input.PreviousID).Scan(&expires)
	if err != nil {
		return err
	}
	respond(w, 201, map[string]any{"captchaId": id, "imageBase64": base64.StdEncoding.EncodeToString(data), "expiresAt": expires.UTC()})
	return nil
}

func (a *App) validateRegistrationCaptcha(ctx context.Context, epoch int64, id, code string) error {
	active, err := a.featureEnabled(ctx, "registration_captcha")
	if err != nil || !active {
		return err
	}
	invalid := fail(400, "CAPTCHA_INVALID", "Refresh the image and enter the new code")
	if !validAssetID(id) {
		return invalid
	}
	// Consume even a wrong answer. Two concurrent submissions cannot both win.
	var expected []byte
	err = a.DB.QueryRow(ctx, `DELETE FROM auth.registration_captchas WHERE id=$1 AND restore_epoch=$2
 AND expires_at>clock_timestamp() RETURNING code_digest`, id, epoch).Scan(&expected)
	if err != nil || !hmac.Equal(expected, keyedDigest(a.Config.Key, "registration-captcha:"+id, []byte(strings.TrimSpace(code)))) {
		return invalid
	}
	return nil
}

// Distort the strokes on the server. A client gets the pixels, never the answer.
func renderRegistrationCode(code string) ([]byte, error) {
	digits := [10][]image.Point{
		{{1, 0}, {3, 0}, {4, 1}, {4, 6}, {3, 7}, {1, 7}, {0, 6}, {0, 1}, {1, 0}},
		{{0, 2}, {2, 0}, {2, 7}, {0, 7}, {4, 7}},
		{{0, 1}, {1, 0}, {3, 0}, {4, 1}, {4, 2}, {0, 7}, {4, 7}},
		{{0, 0}, {4, 0}, {2, 3}, {3, 3}, {4, 4}, {4, 6}, {3, 7}, {1, 7}, {0, 6}},
		{{3, 7}, {3, 0}, {0, 5}, {4, 5}},
		{{4, 0}, {0, 0}, {0, 3}, {3, 3}, {4, 4}, {4, 6}, {3, 7}, {1, 7}, {0, 6}},
		{{4, 1}, {3, 0}, {1, 0}, {0, 2}, {0, 6}, {1, 7}, {3, 7}, {4, 6}, {4, 4}, {3, 3}, {1, 3}, {0, 4}},
		{{0, 0}, {4, 0}, {1, 7}},
		{{1, 3}, {0, 2}, {0, 1}, {1, 0}, {3, 0}, {4, 1}, {4, 2}, {3, 3}, {1, 3}, {0, 4}, {0, 6}, {1, 7}, {3, 7}, {4, 6}, {4, 4}, {3, 3}},
		{{4, 3}, {3, 4}, {1, 4}, {0, 3}, {0, 1}, {1, 0}, {3, 0}, {4, 1}, {4, 5}, {3, 7}, {1, 7}, {0, 6}},
	}
	var noise [1024]byte
	if _, err := rand.Read(noise[:]); err != nil {
		return nil, err
	}
	img := image.NewRGBA(image.Rect(0, 0, 176, 60))
	for y := 0; y < 60; y++ {
		for x := 0; x < 176; x++ {
			img.SetRGBA(x, y, color.RGBA{238, 248, 246, 255})
		}
	}
	for i := 32; i+1 < len(noise); i += 2 {
		img.SetRGBA(int(noise[i])%176, int(noise[i+1])%60, color.RGBA{113, 166, 160, 255})
	}
	for i, c := range code {
		ink := color.RGBA{byte(20 + noise[i]%60), byte(42 + noise[i+5]%55), byte(76 + noise[i+10]%70), 255}
		angle := (float64(noise[15+i])/255 - .5) * .43
		s, co := math.Sincos(angle)
		glyph := digits[c-'0']
		for n, p := range glyph[1:] {
			from := glyph[n]
			for step := 0; step <= 64; step++ {
				f := float64(step) / 64
				x := (float64(from.X) + f*float64(p.X-from.X) - 2) * 5
				y := (float64(from.Y) + f*float64(p.Y-from.Y) - 3.5) * 5
				px := 22 + 33*i + int(math.Round(x*co-y*s+1.3*math.Sin(y*.23+float64(i))))
				py := 26 + int(noise[20+i]%9) + int(math.Round(x*s+y*co))
				for j := -2; j <= 2; j++ {
					for k := -2; k <= 2; k++ {
						if j*j+k*k <= 5 {
							img.SetRGBA(px+j, py+k, ink)
						}
					}
				}
			}
		}
	}
	for i := 0; i < 3; i++ {
		for x := 0; x < 176; x++ {
			y := 12 + 15*i + int(10*math.Sin(float64(x+int(noise[25+i]))*.06))
			img.SetRGBA(x, y, color.RGBA{85, 150, 154, 255})
		}
	}
	var result bytes.Buffer
	err := png.Encode(&result, img)
	return result.Bytes(), err
}
