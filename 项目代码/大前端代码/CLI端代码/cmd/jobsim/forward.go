// Created by Jobs on 2026年11月15日，星期日.
package main

import (
	"fmt"
	"net/url"
)

type forwardSource struct {
	ID                 string `json:"id"`
	Deleted            bool   `json:"deleted"`
	Unavailable        bool   `json:"contentUnavailable"`
	ForwardUnavailable bool   `json:"forwardUnavailable"`
	AttachmentURL      string `json:"attachmentURL"`
}

func maskForward(item map[string]any) {
	item["text"] = ""
	item["forwardUnavailable"] = true
	for _, key := range []string{"attachmentId", "attachmentURL", "attachmentName", "forwardAdmission"} {
		delete(item, key)
	}
}

func (c *client) downloadForward(id, destination string) error {
	var current forwardSource
	if err := c.call("GET", "/api/messages/"+url.PathEscape(id), nil, &current); err != nil {
		return err
	}
	path := "/api/messages/" + url.PathEscape(id) + "/attachment"
	if current.ID != id || current.Deleted || current.Unavailable || current.ForwardUnavailable || current.AttachmentURL != path {
		return fmt.Errorf("current forwarded attachment unavailable")
	}
	return c.downloadPath(path, destination)
}
