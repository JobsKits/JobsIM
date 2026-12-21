// 用真实的 JobsIM 网关将启动请求转给进程内的 control 测试服务。
package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"time"

	jobsim "jobsim/backend"
)

const exampleID = "jobsim-example"

func main() {
	wait := flag.Duration("serve", 0, "自检后在回环地址保留网关的时长，例如 3m")
	flag.Parse()

	control := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method != http.MethodGet || r.URL.Path != "/api/bootstrap" {
			http.NotFound(w, r)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(map[string]string{
			"protocolVersion": "1",
			"deploymentId":    exampleID,
			"name":            "JobsIM Demo",
		})
	}))
	defer control.Close()

	app := jobsim.App{
		Role:   "gateway",
		Config: jobsim.Config{RoleURLs: map[string]string{"control": control.URL}},
	}
	// 仅暴露匿名启动接口，避免把测试网关用作实际服务。
	mux := http.NewServeMux()
	mux.Handle("GET /api/bootstrap", app.Handler())
	server := httptest.NewServer(mux)
	defer server.Close()
	client := &http.Client{Timeout: 5 * time.Second}
	response, err := client.Get(server.URL + "/api/bootstrap")
	if err != nil {
		panic(err)
	}
	defer response.Body.Close()
	var result map[string]string
	if response.StatusCode != http.StatusOK ||
		json.NewDecoder(io.LimitReader(response.Body, 64<<10)).Decode(&result) != nil ||
		result["protocolVersion"] != "1" || result["deploymentId"] != exampleID {
		panic("JobsIM gateway: bootstrap failed")
	}
	fmt.Println(server.URL, exampleID)
	if *wait > 0 {
		time.Sleep(*wait)
	}
}
