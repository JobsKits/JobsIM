// Created by Jobs on 2026年12月11日，星期五.

package main

import (
	"bytes"
	_ "embed"
	"encoding/base64"
	"fmt"
	"image"
	"image/draw"
	"image/png"
	"strings"

	qrcode "github.com/skip2/go-qrcode"
)

// Logo.png is the 128 px raster of Web/Public/Logo.svg.
//
//go:embed Logo.png
var entryLogoPNG []byte

func brandedEntryImages(c card) (string, []byte, error) {
	// The terminal keeps its original medium-correction matrix and dimensions.
	bitmap := c.Bitmap
	var badgeSize int
	if qr, err := qrcode.New(c.URL, qrcode.Highest); err == nil {
		bitmap = qr.Bitmap()
		badgeSize = min((len(bitmap)-8)/6, 7)
	}

	const scale = 8
	size := len(bitmap)
	var whiteArea image.Rectangle
	if badgeSize > 0 {
		// Reserve a centered, module-aligned white rim around the badge.
		rimStart := (size-badgeSize)/2 - 1
		whiteArea = image.Rect(rimStart, rimStart, size-rimStart, size-rimStart)
	}
	pixels := image.NewRGBA(image.Rect(0, 0, size*scale, size*scale))
	draw.Draw(pixels, pixels.Bounds(), image.White, image.Point{}, draw.Src)
	var svg strings.Builder
	fmt.Fprintf(&svg, `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" width="%d" height="%d" role="img" aria-label="访问二维码"><rect width="100%%" height="100%%" fill="white"/><path fill="black" shape-rendering="crispEdges" d="`, size, size, size*scale, size*scale)
	for y, row := range bitmap {
		for x, dark := range row {
			if dark && !image.Pt(x, y).In(whiteArea) {
				fmt.Fprintf(&svg, "M%d %dh1v1h-1z", x, y)
				module := image.Rect(x*scale, y*scale, (x+1)*scale, (y+1)*scale)
				draw.Draw(pixels, module, image.Black, image.Point{}, draw.Src)
			}
		}
	}
	svg.WriteString(`"/>`)
	if badgeSize > 0 {
		badgeStart := float64(size-badgeSize) / 2
		fmt.Fprintf(&svg, `<image data-logo="JobsIM" x="%.1f" y="%.1f" width="%d" height="%d" href="data:image/png;base64,%s"/>`, badgeStart, badgeStart, badgeSize, badgeSize, base64.StdEncoding.EncodeToString(entryLogoPNG))
		if err := drawEntryLogo(pixels, badgeSize*scale); err != nil {
			return "", nil, err
		}
	}
	svg.WriteString(`</svg>`)
	var raster bytes.Buffer
	if err := png.Encode(&raster, pixels); err != nil {
		return "", nil, err
	}
	return svg.String(), raster.Bytes(), nil
}

func drawEntryLogo(pixels *image.RGBA, size int) error {
	logo, err := png.Decode(bytes.NewReader(entryLogoPNG))
	if err != nil {
		return err
	}
	badge := image.NewRGBA(image.Rect(0, 0, size, size))
	bounds := logo.Bounds()
	for y := 0; y < size; y++ {
		for x := 0; x < size; x++ {
			badge.Set(x, y, logo.At(bounds.Min.X+x*bounds.Dx()/size, bounds.Min.Y+y*bounds.Dy()/size))
		}
	}
	start := (pixels.Bounds().Dx() - size) / 2
	draw.Draw(pixels, badge.Bounds().Add(image.Pt(start, start)), badge, image.Point{}, draw.Over)
	return nil
}
