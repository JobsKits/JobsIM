// calling_codes.go
// JobsIM
// Created by Jobs on 2026年12月26日，星期六.

package main

import (
	_ "embed"
	"strings"
)

//go:embed calling.tsv
var callingRegions string

func callingChoices() (labels, prefixes []string) {
	for row := range strings.Lines(callingRegions) {
		fields := strings.Split(strings.TrimSpace(row), "\t")
		if len(fields) != 4 || len(fields[0]) != 2 {
			continue
		}
		iso := fields[0]
		flag := string([]rune{0x1f1e6 + rune(iso[0]-'A'), 0x1f1e6 + rune(iso[1]-'A')})
		prefix := "+" + fields[1]
		labels = append(labels, flag+"  "+tr(fields[3], fields[2])+"  "+prefix+"  "+iso)
		prefixes = append(prefixes, prefix)
	}
	return labels, prefixes
}

func joinCallingNumber(prefix, input string) string {
	number := strings.Map(func(r rune) rune {
		switch r {
		case ' ', '(', ')', '-', '.':
			return -1
		}
		return r
	}, strings.TrimSpace(input))
	if strings.HasPrefix(number, "00") {
		return "+" + number[2:]
	}
	if number == "" || strings.HasPrefix(number, "+") {
		return number
	}
	return prefix + number
}

func (c *client) phoneInput() (string, error) {
	// Preserve direct international input for scripts. Interactive terminals use the searchable picker.
	if !isConsole() {
		value, err := c.commandPrompt(tr("含国家区号的电话（? 选择区号）：", "Phone with calling code (? for list): "))
		if err != nil || value != "?" {
			return joinCallingNumber("", value), err
		}
	}
	labels, prefixes := callingChoices()
	title := tr("选择国家或地区", "Select a country or region")
	var i int
	var err error
	if isConsole() {
		i, err = c.chooseOption(title, labels)
	} else {
		i, err = numberedChoice(c.reader, title, labels)
	}
	if err != nil || i < 0 {
		return "", err
	}
	value, err := c.commandPrompt(labels[i] + tr(" · 本地号码：", " · Local number: "))
	if err != nil {
		return "", err
	}
	return joinCallingNumber(prefixes[i], value), nil
}
