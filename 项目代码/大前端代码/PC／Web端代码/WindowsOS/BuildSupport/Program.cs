// Created by Jobs on 2026年12月19日，星期六.
using System.Diagnostics;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;
using JobsIM;

static string MacTool(string binary, params string[] values)
{
    var info = new ProcessStartInfo(binary) { RedirectStandardOutput = true, UseShellExecute = false };
    foreach (var value in values) info.ArgumentList.Add(value);
    using var process = Process.Start(info) ?? throw new InvalidDataException();
    var result = process.StandardOutput.ReadToEnd().Trim();
    process.WaitForExit();
    if (process.ExitCode != 0) throw new InvalidDataException();
    return result;
}

static DebugDeployment? Prepare(string repo)
{
    string? explicitFile = DebugDeployment.ExplicitReceipt;
    string? authority = DebugDeployment.Setting("JOBS_IM_FRONTEND_PUBLIC_CA_FILE");
    if (DebugDeployment.Setting("JOBS_IM_ALLOW_UNCONFIGURED_BUILD") == "1" &&
        DebugDeployment.Setting("JOBS_IM_FRONTEND_BUILD_RECEIPT") == null) return null;
    if (explicitFile != null) return DebugDeployment.FromReceipt(explicitFile, authority);

    var key = Convert.ToHexStringLower(SHA256.HashData(Encoding.UTF8.GetBytes(repo)))[..16];
    if (OperatingSystem.IsWindows())
        return DebugDeployment.FromReceipt(DebugDeployment.WindowsReceipt(key), authority, key);
    if (!OperatingSystem.IsMacOS()) throw new InvalidDataException();

    // Mac 交叉构建沿用 iOS 的项目引用。只接受当前用户持有且与部署身份匹配的引用。
    var reference = Path.Combine(repo, ".jobsim-local", "instance.ref");
    Guid? deployment = null;
    if (File.Exists(reference))
    {
        var lines = Encoding.UTF8.GetString(DebugDeployment.ReadPublicFile(reference, 256)).TrimEnd().Split('\n');
        var uid = MacTool("/usr/bin/id", "-u");
        if (lines.Length != 4 || lines[0] != "JobsIM-instance-ref-v1" ||
            !Regex.IsMatch(lines[1], "^[a-f0-9]{16}$") || !Guid.TryParseExact(lines[2], "D", out var id) ||
            lines[3] != uid || MacTool("/usr/bin/stat", "-f", "%u", reference) != uid)
            throw new InvalidDataException();
        key = lines[1];
        deployment = id;
    }
    var support = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),
        "Library", "Application Support");
    string? instance = null;
    foreach (var root in new[] { Path.Combine(support, "JobsSoftwareProjects", "IMServer"), Path.Combine(support, "JobsIM") })
    {
        var candidate = Path.Combine(root, "Instances", key);
        FileAttributes attributes;
        try { attributes = File.GetAttributes(candidate); }
        catch (FileNotFoundException) { continue; }
        catch (DirectoryNotFoundException) { continue; }
        if (instance != null || !attributes.HasFlag(FileAttributes.Directory) || attributes.HasFlag(FileAttributes.ReparsePoint))
        {
            Console.Error.WriteLine("error JOBSIM001: MacOS 实例目录冲突或无效，请显式指定 JOBS_IM_FRONTEND_BUILD_RECEIPT。");
            throw new InvalidDataException();
        }
        instance = candidate;
    }
    var input = Path.Combine(instance ?? throw new DirectoryNotFoundException(), DebugDeployment.Receipt);
    var result = DebugDeployment.FromReceipt(input, authority);
    if (deployment != null && result.DeploymentId != deployment) throw new InvalidDataException();
    return result;
}

try
{
    var output = Path.GetFullPath(args[0]);
    var deployment = Prepare(Path.GetFullPath("../../../../..", Directory.GetCurrentDirectory()));
    var content = JsonSerializer.SerializeToUtf8Bytes(deployment);
    Directory.CreateDirectory(Path.GetDirectoryName(output)!);
    if (!File.Exists(output) || !File.ReadAllBytes(output).AsSpan().SequenceEqual(content))
        File.WriteAllBytes(output, content);
    Console.WriteLine(deployment == null ? "JobsIM Debug · 无配置隔离构建" : "JobsIM Debug · 已校验公开连接资料");
    return 0;
}
catch (Exception ex)
{
    Console.Error.WriteLine($"error JOBSIM001: 请先部署并核对 frontend-build.json 与公开 CA，或指定 JOBS_IM_FRONTEND_BUILD_RECEIPT。({ex.GetType().Name})");
    return 1;
}
