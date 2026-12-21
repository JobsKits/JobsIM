// 命令行宿主只读取启动信息，不发送登录凭据。
package main

import (
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"time"
)

func serverName(origin, expectedID string) (string, error) {
	base, err := url.Parse(origin)
	if err != nil || base.Hostname() == "" || base.User != nil ||
		(base.Scheme != "https" && !(base.Scheme == "http" && base.Hostname() == "127.0.0.1")) ||
		expectedID == "" {
		return "", fmt.Errorf("请传入 HTTPS 服务地址和部署标识")
	}
	client := &http.Client{
		Timeout: 8 * time.Second,
		CheckRedirect: func(*http.Request, []*http.Request) error {
			return http.ErrUseLastResponse
		},
	}
	response, err := client.Get(base.Scheme + "://" + base.Host + "/api/bootstrap")
	if err != nil {
		return "", err
	}
	defer response.Body.Close()
	if response.StatusCode != http.StatusOK {
		return "", fmt.Errorf("JobsIM HTTP %d", response.StatusCode)
	}
	var data struct{ ProtocolVersion, DeploymentID, Name string }
	if err = json.NewDecoder(io.LimitReader(response.Body, 1<<20)).Decode(&data); err != nil {
		return "", err
	}
	if data.ProtocolVersion != "1" || data.DeploymentID != expectedID || data.Name == "" {
		return "", fmt.Errorf("协议版本、部署标识或名称无效")
	}
	return data.Name, nil
}

func main() {
	if len(os.Args) != 3 {
		fmt.Fprintln(os.Stderr, "用法：go run main.go 服务地址 部署标识")
		os.Exit(2)
	}
	name, err := serverName(os.Args[1], os.Args[2])
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	fmt.Println(name)
}
