package main

import (
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strings"
	"time"
)

var updateVersion = regexp.MustCompile(`^v[0-9][A-Za-z0-9.+-]*$`)

func moduleUpdateEnvironment() []string {
	var env []string
	for _, entry := range reportEnvironment() {
		name, _, _ := strings.Cut(entry, "=")
		if !strings.EqualFold(name, "GOFLAGS") && !strings.EqualFold(name, "GOROOT") && !strings.EqualFold(name, "GOTELEMETRY") {
			env = append(env, entry)
		}
	}
	return append(env, "GOFLAGS=-buildvcs=false", "GOTELEMETRY=off")
}

func moduleUpdateTargets(path string) ([]string, map[string]string, error) {
	raw, err := os.ReadFile(path)
	if err != nil || len(raw) == 0 || len(raw) > reportOutputLimit {
		return nil, nil, errors.New("无法读取非空的业务依赖更新报告")
	}
	var args []string
	wanted := make(map[string]string)
	for _, line := range strings.Split(strings.TrimSpace(string(raw)), "\n") {
		row := strings.Split(strings.TrimSuffix(line, "\r"), "\t")
		if len(row) != 3 || !reportField.MatchString(row[0]) || !updateVersion.MatchString(row[1]) || !updateVersion.MatchString(row[2]) || wanted[row[0]] != "" {
			return nil, nil, errors.New("业务依赖更新报告行无效")
		}
		wanted[row[0]] = row[2]
		args = append(args, row[0]+"@"+row[2])
	}
	return args, wanted, nil
}

func moduleZipProgress(cache string, wanted map[string]string) (int, int64) {
	var ready int
	var transferred int64
	for module, version := range wanted {
		escaped := strings.Builder{}
		for _, ch := range module + "/@v/" + version {
			if ch >= 'A' && ch <= 'Z' {
				escaped.WriteByte('!')
				ch += 'a' - 'A'
			}
			escaped.WriteRune(ch)
		}
		path := filepath.Join(cache, "cache", "download", filepath.FromSlash(escaped.String())+".zip")
		if _, err := os.Stat(path + "hash"); err == nil {
			if file, err := os.Stat(path); err == nil && file.Size() > 0 {
				ready++
				continue
			}
		}
		parts, _ := filepath.Glob(path + "*.tmp")
		for _, partial := range parts {
			if file, err := os.Stat(partial); err == nil && file.Mode().IsRegular() {
				transferred += file.Size()
			}
		}
	}
	return ready, transferred
}

func runModuleDownload(cmd *exec.Cmd, wanted map[string]string, progress io.Writer) error {
	probe := exec.Command(cmd.Path, "env", "GOMODCACHE")
	probe.Dir, probe.Env = cmd.Dir, cmd.Env
	cache, err := probe.Output()
	cacheDir := strings.TrimSpace(string(cache))
	if err != nil || !filepath.IsAbs(cacheDir) {
		return cmd.Run()
	}
	if err := cmd.Start(); err != nil {
		return err
	}
	done := make(chan error, 1)
	go func() { done <- cmd.Wait() }()
	start := time.Now()
	ticker := time.NewTicker(4 * time.Second)
	defer ticker.Stop()
	for {
		select {
		case err := <-done:
			return err
		case <-ticker.C:
			ready, bytes := moduleZipProgress(cacheDir, wanted)
			fmt.Fprintf(progress, "后端依赖｜归档已缓存 %d/%d，下载中 %d 字节，已用 %d 秒\n",
				ready, len(wanted), bytes, int(time.Since(start).Seconds()))
		}
	}
}

func upgradeModuleReport(goBin, moduleDir, baseline, report string, out, errOut io.Writer) error {
	sdk, source, baseline, _, err := validateReportPaths(goBin, moduleDir, baseline)
	if err != nil {
		return err
	}
	pins, wanted, err := moduleUpdateTargets(report)
	if err != nil {
		return err
	}
	dir, err := os.MkdirTemp(filepath.Dir(baseline), "module-update-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(dir)
	candidate := filepath.Join(dir, "candidate.mod")
	for _, ext := range []string{".mod", ".sum"} {
		from := strings.TrimSuffix(baseline, ".mod") + ext
		raw, err := os.ReadFile(from)
		if os.IsNotExist(err) && ext == ".sum" {
			continue
		}
		if err != nil {
			return err
		}
		if err := os.WriteFile(strings.TrimSuffix(candidate, ".mod")+ext, raw, 0600); err != nil {
			return err
		}
	}
	run := func(output io.Writer, args ...string) error {
		cmd := exec.Command(sdk, args...)
		cmd.Dir, cmd.Env, cmd.Stdout, cmd.Stderr = source, moduleUpdateEnvironment(), output, errOut
		return cmd.Run()
	}
	fmt.Fprintln(out, "按报告更新后端 Go 模块，显示归档下载和校验进度。")
	download := exec.Command(sdk, append([]string{"get", "-modfile=" + candidate}, pins...)...)
	download.Dir, download.Env = source, moduleUpdateEnvironment()
	download.Stdout, download.Stderr = errOut, errOut
	if err := runModuleDownload(download, wanted, out); err != nil {
		return err
	}
	var selected limitedReportBuffer
	if err := run(&selected, "list", "-m", "-mod=readonly", "-modfile="+candidate, "-f", "{{.Path}} {{.Version}}{{if .Replace}} replaced{{end}}", "all"); err != nil {
		return err
	}
	for _, line := range strings.Split(selected.String(), "\n") {
		row := strings.Fields(line)
		if len(row) == 2 && wanted[row[0]] == row[1] {
			delete(wanted, row[0])
		}
	}
	if len(wanted) != 0 {
		return errors.New("候选未解析到报告指定版本")
	}
	if err := run(out, "test", "-count=1", "-mod=readonly", "-modfile="+candidate, "./..."); err != nil {
		return err
	}
	return publishModuleUpdate(sdk, source, baseline, candidate)
}

// Commit the pair under a single writer guard. Each rename is atomic. If the
// process is interrupted mid-commit, the retained guard carries the originals.
func publishModuleUpdate(goBin, moduleDir, baseline, candidate string) error {
	_, module, baseline, source, err := validateReportPaths(goBin, moduleDir, baseline)
	if err != nil {
		return err
	}
	candidate, err = filepath.Abs(candidate)
	if err != nil || filepath.Ext(candidate) != ".mod" || candidate == baseline {
		return errors.New("候选模块清单路径无效")
	}
	guard := filepath.Join(module, ".jobsim-module-update")
	if err := os.Mkdir(guard, 0700); err != nil {
		return fmt.Errorf("无法取得源码锁更新的独占目录 %s: %w", guard, err)
	}
	keepGuard := false
	defer func() {
		if !keepGuard {
			_ = os.RemoveAll(guard)
		}
	}()
	compiled := []string{candidate, strings.TrimSuffix(candidate, ".mod") + ".sum"}
	updated := make([]sourceSnapshot, len(source))
	for i, file := range source {
		next, err := snapshotFile(compiled[i], file.exists)
		if err != nil {
			return err
		}
		if !next.exists {
			continue
		}
		canonical, err := filepath.EvalSymlinks(compiled[i])
		if err != nil || withinDirectory(module, canonical) || file.exists && os.SameFile(next.info, file.info) {
			return errors.New("候选必须是模块外的普通独立文件")
		}
		if !unchanged(file) || !unchanged(next) {
			return errors.New("准备期间模块锁发生变化")
		}
		mode := os.FileMode(0644)
		if file.exists {
			mode = file.info.Mode().Perm()
			data, err := os.ReadFile(file.path)
			if err != nil {
				return err
			}
			if err := os.WriteFile(filepath.Join(guard, filepath.Base(file.path)+".old"), data, mode); err != nil {
				return err
			}
		}
		data, err := os.ReadFile(compiled[i])
		if err != nil {
			return err
		}
		newPath := filepath.Join(guard, filepath.Base(file.path)+".new")
		if err := os.WriteFile(newPath, data, mode); err != nil {
			return err
		}
		newFile, err := snapshotFile(newPath, true)
		if err != nil || newFile.hash != next.hash {
			return errors.New("候选模块锁发生变化")
		}
		updated[i] = newFile
	}
	for _, file := range source {
		if !unchanged(file) {
			return errors.New("源码依赖锁已被其他操作修改，保留现有文件")
		}
	}
	var committed []int
	for i, file := range source {
		if !updated[i].exists {
			continue
		}
		err := errors.New("源码依赖锁在发布期间发生变化")
		if unchanged(file) {
			err = os.Rename(updated[i].path, file.path)
		}
		if err == nil {
			committed = append(committed, i)
			continue
		}
		for j := len(committed) - 1; j >= 0; j-- {
			prior := committed[j]
			previous := source[prior]
			replaced := updated[prior]
			replaced.path = previous.path
			if !unchanged(replaced) {
				keepGuard = true
				continue
			}
			var restoreErr error
			if previous.exists {
				restoreErr = os.Rename(filepath.Join(guard, filepath.Base(previous.path)+".old"), previous.path)
			} else {
				restoreErr = os.Remove(previous.path)
			}
			keepGuard = keepGuard || restoreErr != nil
		}
		if keepGuard {
			return fmt.Errorf("发布未完成，恢复材料保留于 %s: %w", guard, err)
		}
		return err
	}
	return nil
}
