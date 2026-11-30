package jobsim

import (
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"image"
	_ "image/jpeg"
	_ "image/png"
	"io"
	"net/http"

	"github.com/jackc/pgx/v5"
)

const splashImageLimit = 3 * 1024 * 1024

type splashImage struct {
	Digest      string `json:"sha256,omitempty"`
	ContentType string `json:"contentType"`
	Data        []byte `json:"data,omitempty"`
}

type splashResponse struct {
	DeploymentID string       `json:"deploymentId"`
	Image        *splashImage `json:"image"`
	Unchanged    bool         `json:"unchanged,omitempty"`
}

func (a *App) splashRoutes(handle func(string, func(http.ResponseWriter, *http.Request) error)) {
	handle("GET /api/splash", a.getSplash)
	handle("PUT /api/admin/splash", a.setSplash)
	handle("DELETE /api/admin/splash", a.removeSplash)
}

func (a *App) getSplash(w http.ResponseWriter, r *http.Request) error {
	result := splashResponse{DeploymentID: a.Config.DeploymentID}
	var picture splashImage
	err := a.DB.QueryRow(r.Context(), `
SELECT digest, content_type, CASE WHEN digest <> $1 THEN data ELSE NULL END
FROM control.splash_image WHERE singleton`, r.URL.Query().Get("knownDigest")).
		Scan(&picture.Digest, &picture.ContentType, &picture.Data)
	switch {
	case errors.Is(err, pgx.ErrNoRows):
	case err != nil:
		return err
	case picture.Digest == r.URL.Query().Get("knownDigest"):
		result.Unchanged = true
	default:
		result.Image = &picture
	}
	respond(w, http.StatusOK, result)
	return nil
}

func (a *App) setSplash(w http.ResponseWriter, r *http.Request) error {
	if err := a.authorizeSplashChange(r); err != nil {
		return err
	}
	var picture struct {
		ContentType string `json:"contentType"`
		Data        []byte `json:"data"`
	}
	decoder := json.NewDecoder(http.MaxBytesReader(w, r.Body, splashImageLimit*4/3+1024))
	decoder.DisallowUnknownFields()
	if err := decoder.Decode(&picture); err != nil || decoder.Decode(new(any)) != io.EOF {
		return fail(400, "INVALID_SPLASH_IMAGE", "Upload a JPEG or PNG of up to 3 MiB")
	}
	if !validSplashImage(picture.ContentType, picture.Data) {
		return fail(400, "INVALID_SPLASH_IMAGE", "Upload a complete JPEG or PNG of up to 3 MiB and 12 megapixels")
	}
	digest := sha256.Sum256(picture.Data)
	sum := hex.EncodeToString(digest[:])
	_, err := a.DB.Exec(r.Context(), `
INSERT INTO control.splash_image(singleton, content_type, digest, data)
VALUES(true, $1, $2, $3)
ON CONFLICT (singleton) DO UPDATE SET
  content_type = excluded.content_type, digest = excluded.digest, data = excluded.data`,
		picture.ContentType, sum, picture.Data)
	if err != nil {
		return err
	}
	respond(w, http.StatusOK, splashResponse{
		DeploymentID: a.Config.DeploymentID,
		Image:        &splashImage{Digest: sum, ContentType: picture.ContentType},
	})
	return nil
}

func (a *App) removeSplash(w http.ResponseWriter, r *http.Request) error {
	if err := a.authorizeSplashChange(r); err != nil {
		return err
	}
	if _, err := a.DB.Exec(r.Context(), `DELETE FROM control.splash_image WHERE singleton`); err != nil {
		return err
	}
	respond(w, http.StatusOK, splashResponse{DeploymentID: a.Config.DeploymentID})
	return nil
}

func (a *App) authorizeSplashChange(r *http.Request) error {
	user, err := a.current(r)
	if err != nil {
		return err
	}
	if !user.Admin {
		return fail(403, "ADMIN_REQUIRED", "Administrator required")
	}
	return nil
}

func validSplashImage(contentType string, data []byte) bool {
	if len(data) == 0 || len(data) > splashImageLimit {
		return false
	}
	spec, format, err := image.DecodeConfig(bytes.NewReader(data))
	if err != nil || (format != "jpeg" && format != "png") || contentType != "image/"+format ||
		spec.Width < 1 || spec.Height < 1 || spec.Width > 5000 || spec.Height > 5000 ||
		spec.Width*spec.Height > 12_000_000 {
		return false
	}
	_, _, err = image.Decode(bytes.NewReader(data))
	return err == nil
}
