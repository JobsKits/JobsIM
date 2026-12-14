// Deployment URL cards are generated locally; addresses never leave this process.
package main

import (
	"bytes"
	"encoding/base32"
	"encoding/json"
	"flag"
	"fmt"
	"html/template"
	"io"
	"net/url"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"

	qrcode "github.com/skip2/go-qrcode"
)

type entries []string

func (e *entries) String() string     { return strings.Join(*e, ",") }
func (e *entries) Set(s string) error { *e = append(*e, s); return nil }

type card struct {
	Label, URL, SVG string
	Image           template.HTML
	Bitmap          [][]bool
}
type page struct {
	Title, Generated string
	Cards            []card
	Expired          bool
}

const pageHTML = `<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src 'self' data:;"><title>{{.Title}}</title><style>body{font:16px system-ui,sans-serif;background:#eef2f7;color:#172236;margin:0;padding:24px}main{max-width:940px;margin:auto}h1{font-size:26px}.cards{display:flex;flex-wrap:wrap;gap:24px}.card{background:white;border:1px solid #d5dce5;border-radius:16px;padding:24px;flex:1 1 300px;min-width:0}.qr{background:#fff;max-width:360px;margin:auto}.qr svg{width:100%;height:auto;display:block}a{color:#0759bd;overflow-wrap:anywhere}textarea{width:100%;box-sizing:border-box;min-height:72px;padding:12px;font:14px monospace;margin:16px 0}small{color:#48566b}.notice{border-left:4px solid #c56c00;padding:12px;background:#fff5de}</style><main><h1>{{.Title}}</h1>{{if .Expired}}<p class="notice">此页二维码已失效。请使用当前部署结果中的最新扫码页，或从仍在运行的菜单选择「打开网页二维码」。</p>{{else}}<p class="notice">扫码打开对应入口，再按页面要求登录。二维码只包含下面的访问地址。临时地址仅在本次服务与隧道运行期间有效；重新部署后请使用新码。</p><div class="cards">{{range .Cards}}<section class="card"><h2>{{.Label}}</h2><div class="qr">{{.Image}}</div><textarea readonly aria-label="{{.Label}}完整地址">{{.URL}}</textarea><a href="{{.URL}}" rel="noreferrer">打开{{.Label}}</a> · <a href="{{.SVG}}" download>保存二维码 SVG</a></section>{{end}}</div>{{end}}<p><small>生成时间：{{.Generated}}。地址与二维码生成成功不代表公网验收通过；请用手机实际验证登录、写入与刷新重读。</small></p></main></html>`

// Reject credential-bearing or wildcard addresses before displaying or encoding anything.
func parseCard(raw string) (card, error) {
	label, address, ok := strings.Cut(raw, "|")
	if !ok || strings.TrimSpace(label) == "" || strings.ContainsAny(raw, "\r\n\t\x1b") {
		return card{}, fmt.Errorf("入口必须为 标题|完整HTTP地址，不能含控制字符")
	}
	u, err := url.Parse(address)
	if err != nil || (u.Scheme != "http" && u.Scheme != "https") || u.Hostname() == "" || u.Opaque != "" {
		return card{}, fmt.Errorf("入口必须为完整HTTP或HTTPS地址")
	}
	if u.User != nil {
		return card{}, fmt.Errorf("入口不能含账户凭据")
	}
	query, err := url.ParseQuery(u.RawQuery)
	if err != nil {
		return card{}, fmt.Errorf("入口查询参数无效")
	}
	fragment, _ := url.ParseQuery(u.Fragment)
	for _, fields := range []url.Values{query, fragment} {
		for key := range fields {
			switch strings.ToLower(key) {
			case "token", "access_token", "refresh_token", "password", "passwd", "secret", "api_key", "apikey", "authorization", "credential", "session", "sessionid", "code", "signature", "sig":
				return card{}, fmt.Errorf("入口不能含认证或签名参数")
			}
		}
	}
	if u.Hostname() == "0.0.0.0" || u.Hostname() == "::" {
		return card{}, fmt.Errorf("监听通配地址不能作为访问入口")
	}
	qr, err := qrcode.New(address, qrcode.Medium)
	if err != nil {
		return card{}, fmt.Errorf("二维码内容过长或无法编码")
	}
	return card{Label: label, URL: address, Bitmap: qr.Bitmap()}, nil
}

// Only owned ordinary output files may be atomically replaced.
func writeOutput(dir, name string, data []byte) error {
	destination := filepath.Join(dir, name)
	if st, err := os.Lstat(destination); err == nil && !st.Mode().IsRegular() {
		return fmt.Errorf("拒绝替换非普通输出文件")
	} else if err != nil && !os.IsNotExist(err) {
		return err
	}
	tmp, err := os.CreateTemp(dir, ".qr-*")
	if err != nil {
		return err
	}
	defer os.Remove(tmp.Name())
	if _, err = tmp.Write(data); err != nil {
		tmp.Close()
		return err
	}
	if err = tmp.Close(); err != nil {
		return err
	}
	return os.Rename(tmp.Name(), destination)
}

func terminalCard(out io.Writer, c card, width, height int, ansi, matrixOnly bool) {
	// A deployment summary already lists all addresses when no terminal matrix can be shown.
	if matrixOnly && width == 0 {
		return
	}
	if ansi {
		fmt.Fprintf(out, "\n\x1b[1;31m%s\x1b[0m\n\x1b[32;4m%s\x1b[0m\n", c.Label, c.URL)
	} else {
		fmt.Fprintf(out, "\n%s\n%s\n", c.Label, c.URL)
	}
	if width == 0 {
		return
	}
	if err := terminalBitmap(out, c.Bitmap, width, height, ansi, terminalCardQR); err != nil {
		fmt.Fprintf(out, "%s。放大终端后可从运行菜单重新显示。\n", err)
	}
}

type terminalQRMode uint8

const (
	terminalAuthenticatorQR terminalQRMode = iota
	terminalCardQR
	terminalInlineQR
)

// Use background-filled square modules at full size or pack two module rows per character.
func terminalBitmap(out io.Writer, bitmap [][]bool, width, height int, ansi bool, mode terminalQRMode) error {
	size := len(bitmap)
	describe := mode == terminalCardQR
	inlineEntry := mode == terminalInlineQR
	compactPadding, fullPadding := 1, 1
	if mode != terminalAuthenticatorQR {
		compactPadding, fullPadding = 5, 6
	}
	if inlineEntry {
		compactPadding = 4
	}
	columns, rows := size+2, (size+1)/2+compactPadding
	fullWidth := width >= 2*size+2
	fullFits := fullWidth && (height == 0 || height >= size+fullPadding)
	compactFits := width >= columns && (height == 0 || height >= rows)
	if !compactFits && !(inlineEntry && fullWidth) {
		return fmt.Errorf("显示二维码至少需要 %d 列 × %d 行", columns, rows)
	}
	var rendered strings.Builder
	if ansi && (fullFits || (inlineEntry && !compactFits && fullWidth)) {
		if describe {
			fmt.Fprintln(&rendered, "终端二维码（黑白方格）：")
		}
		darkCell, lightCell := "\x1b[40m  ", "\x1b[47m  "
		if inlineEntry {
			// Full cells preserve finder geometry across fonts and survive scrollback whitespace trimming.
			darkCell, lightCell = "\x1b[30;40m██", "\x1b[37;47m██"
		}
		for _, row := range bitmap {
			for _, dark := range row {
				if dark {
					rendered.WriteString(darkCell)
				} else {
					rendered.WriteString(lightCell)
				}
			}
			rendered.WriteString("\x1b[0m\n")
		}
		_, err := io.WriteString(out, rendered.String())
		return err
	}
	cells := [4]string{" ", "▀", "▄", "█"}
	if ansi {
		// Use cell backgrounds for solid modules so font line spacing cannot split them.
		cells = [4]string{"\x1b[47m ", "\x1b[30;47m▀", "\x1b[30;47m▄", "\x1b[40m "}
		if inlineEntry {
			// Mix light/dark with the same lower-half glyph edge to avoid gaps on Apple Terminal.
			cells = [4]string{"\x1b[37;47m█", "\x1b[37;40m▄", "\x1b[30;47m▄", "\x1b[30;40m█"}
		}
		if describe {
			fmt.Fprintln(&rendered, "终端二维码（紧凑黑白方格）：")
		}
	} else if describe {
		fmt.Fprintln(&rendered, "终端二维码（字符显示；颜色由终端主题决定）：")
	}
	for y := 0; y < size; y += 2 {
		for x := range bitmap[y] {
			pattern := 0
			if bitmap[y][x] {
				pattern += 1
			}
			if y+1 < size && bitmap[y+1][x] {
				pattern += 2
			}
			rendered.WriteString(cells[pattern])
		}
		if ansi {
			rendered.WriteString("\x1b[0m")
		}
		rendered.WriteByte('\n')
	}
	_, err := io.WriteString(out, rendered.String())
	return err
}

var authenticatorUsername = regexp.MustCompile(`^[A-Za-z0-9_]{3,32}$`)

// Read the checked private deployment receipt from stdin. The URI stays in memory.
func renderAuthenticatorQR(input io.Reader, out io.Writer, width, height int, ansi bool) error {
	const maxReceiptBytes = 4096
	var enrollment struct {
		Username string `json:"username"`
		Secret   string `json:"totpSecret"`
	}
	raw, err := io.ReadAll(io.LimitReader(input, maxReceiptBytes+1))
	if err != nil || len(raw) > maxReceiptBytes || json.Unmarshal(raw, &enrollment) != nil || !authenticatorUsername.MatchString(enrollment.Username) {
		return fmt.Errorf("验证器绑定资料无效")
	}
	encoding := base32.StdEncoding.WithPadding(base32.NoPadding)
	seed, err := encoding.DecodeString(enrollment.Secret)
	if err != nil || len(seed) != 20 || encoding.EncodeToString(seed) != enrollment.Secret {
		return fmt.Errorf("验证器绑定密钥无效")
	}
	const issuer = "JobsIM"
	// TOTP defaults to SHA-1, six digits and 30 seconds. Omit default parameters
	// so the same enrollment fits a smaller matrix in shorter terminal windows.
	query := url.Values{
		"secret": {enrollment.Secret},
		"issuer": {issuer},
	}
	address := url.URL{Scheme: "otpauth", Host: "totp", Path: "/" + issuer + ":" + enrollment.Username, RawQuery: query.Encode()}
	qr, err := qrcode.New(address.String(), qrcode.Medium)
	if err != nil {
		return fmt.Errorf("验证器绑定二维码无法编码")
	}
	return terminalBitmap(out, qr.Bitmap(), width, height, ansi, terminalAuthenticatorQR)
}

func run(args []string, input io.Reader, out io.Writer) error {
	fs := flag.NewFlagSet("deployqr", flag.ContinueOnError)
	fs.SetOutput(io.Discard)
	var values entries
	dir := fs.String("output-dir", "", "本次运行独占的输出目录")
	title := fs.String("title", "部署访问入口", "页面标题")
	width := fs.Int("terminal-width", 0, "终端列数；0不绘制终端二维码")
	height := fs.Int("terminal-height", 0, "终端行数；0不限制高度")
	ansi := fs.Bool("ansi", false, "终端允许黑白ANSI二维码")
	expire := fs.Bool("expire", false, "将本次页面标记失效")
	authenticator := fs.Bool("authenticator", false, "从标准输入读取绑定资料，仅绘制终端二维码")
	terminalEntry := fs.String("terminal-entry", "", "仅绘制指定 HTTPS 入口的黑白方格二维码")
	matrixOnly := fs.Bool("matrix-only", false, "融入已有部署结果，在终端逐项显示用途、完整地址和二维码")
	terminalCardFiles := fs.Bool("terminal-card-files", false, "为部署入口分别保存终端二维码，不输出重复标题和地址")
	fs.Var(&values, "entry", "入口标题|完整URL，可重复")
	if err := fs.Parse(args); err != nil {
		return fmt.Errorf("二维码参数无效")
	}
	_, noColor := os.LookupEnv("NO_COLOR")
	showColor := *ansi && !noColor && os.Getenv("TERM") != "dumb"
	if *terminalEntry != "" {
		valid := fs.NArg() == 0 && showColor && *width > 0 && *height > 0 && strings.HasPrefix(*terminalEntry, "https://")
		fs.Visit(func(f *flag.Flag) {
			switch f.Name {
			case "terminal-entry", "terminal-width", "terminal-height", "ansi":
			default:
				valid = false
			}
		})
		if !valid {
			return fmt.Errorf("访问二维码需要完整 HTTPS 入口和支持颜色的终端尺寸")
		}
		entry, err := parseCard("访问入口|" + *terminalEntry)
		if err != nil {
			return err
		}
		return terminalBitmap(out, entry.Bitmap, *width, *height, showColor, terminalInlineQR)
	}
	if *authenticator {
		valid := fs.NArg() == 0 && *width > 0 && *height >= 0
		fs.Visit(func(f *flag.Flag) {
			switch f.Name {
			case "authenticator", "terminal-width", "terminal-height", "ansi":
			default:
				valid = false
			}
		})
		if !valid {
			return fmt.Errorf("验证器二维码只支持终端绘制参数")
		}
		return renderAuthenticatorQR(input, out, *width, *height, showColor)
	}
	if *dir == "" || fs.NArg() != 0 || *width < 0 || *height < 0 || (!*expire && len(values) == 0) {
		return fmt.Errorf("需要 --output-dir 和至少一个 --entry")
	}
	var cards []card
	for _, raw := range values {
		c, err := parseCard(raw)
		if err != nil {
			return err
		}
		cards = append(cards, c)
	}
	// Validate before writing; do not follow a symlink output directory.
	if st, err := os.Lstat(*dir); err == nil && (!st.IsDir() || st.Mode()&os.ModeSymlink != 0) {
		return fmt.Errorf("二维码目录不能为符号链接或文件")
	} else if err != nil && !os.IsNotExist(err) {
		return err
	}
	if err := os.MkdirAll(*dir, 0700); err != nil {
		return err
	}
	for i := range cards {
		cards[i].SVG = fmt.Sprintf("%02d.svg", i+1)
		svg, raster, err := brandedEntryImages(cards[i])
		if err != nil {
			return err
		}
		cards[i].Image = template.HTML(svg)
		if err := writeOutput(*dir, cards[i].SVG, []byte(svg)); err != nil {
			return err
		}
		if err := writeOutput(*dir, fmt.Sprintf("%02d.png", i+1), raster); err != nil {
			return err
		}
		if *terminalCardFiles {
			var matrix bytes.Buffer
			if *width > 0 {
				if err := terminalBitmap(&matrix, cards[i].Bitmap, *width, *height, showColor, terminalCardQR); err != nil {
					fmt.Fprintf(&matrix, "%s。放大终端后可从运行菜单重新显示。\n", err)
				}
			}
			if err := writeOutput(*dir, fmt.Sprintf("%02d-terminal.txt", i+1), matrix.Bytes()); err != nil {
				return err
			}
		}
	}
	t, err := template.New("page").Parse(pageHTML)
	if err != nil {
		return err
	}
	var b bytes.Buffer
	if err := t.Execute(&b, page{Title: *title, Generated: time.Now().Format(time.RFC3339), Cards: cards, Expired: *expire}); err != nil {
		return err
	}
	if err := writeOutput(*dir, "index.html", b.Bytes()); err != nil {
		return err
	}
	if !*expire {
		// Keep the primary (first) address visible above the prompt when multiple cards scroll.
		const heading = "━━━━━━━━━━ 部署结果 ━━━━━━━━━━"
		if !*matrixOnly && !*terminalCardFiles {
			if showColor {
				fmt.Fprintf(out, "\n\x1b[1;31m%s\x1b[0m\n", heading)
			} else {
				fmt.Fprintln(out, "\n"+heading)
			}
		}
		if !*terminalCardFiles {
			for i := len(cards) - 1; i >= 0; i-- {
				terminalCard(out, cards[i], *width, *height, showColor, *matrixOnly)
			}
		}
		abs, _ := filepath.Abs(filepath.Join(*dir, "index.html"))
		fmt.Fprintf(out, "\n本地二维码备份：\n%s\n", abs)
	}
	return nil
}
func main() {
	if err := run(os.Args[1:], os.Stdin, os.Stdout); err != nil {
		fmt.Fprintln(os.Stderr, "二维码未生成：", err)
		os.Exit(1)
	}
}
