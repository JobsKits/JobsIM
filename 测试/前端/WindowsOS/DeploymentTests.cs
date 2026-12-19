// Created by Jobs on 2026年12月19日，星期六.
using System.Reflection.Metadata;
using System.Reflection.PortableExecutable;
using System.Text;
using System.Text.Json;
using JobsIM;

static class DeploymentTests
{
    static bool Rejected(Action read)
    {
        try { read(); return false; }
        catch (Exception ex) when (ex is InvalidDataException or JsonException) { return true; }
    }

    // 读取目标体系结构的 PE 清单，检查过程不加载 Windows 可执行文件。
    static MemoryStream? GetResource(byte[] binary)
    {
        using var file = new PEReader(new MemoryStream(binary));
        var metadata = file.GetMetadataReader();
        foreach (var handle in metadata.ManifestResources)
        {
            var entry = metadata.GetManifestResource(handle);
            if (metadata.GetString(entry.Name) != DebugDeployment.Resource) continue;
            var offset = checked(file.PEHeaders.CorHeader!.ResourcesDirectory.RelativeVirtualAddress + (int)entry.Offset);
            var reader = file.GetSectionData(offset).GetReader();
            return new MemoryStream(reader.ReadBytes(reader.ReadInt32()));
        }
        return null;
    }

    public static async Task Verify(string[] args, Action<bool, string> check)
    {
        var bytes = File.ReadAllBytes(args[2]);
        var expected = DebugDeployment.FromReceipt(args[3], args[4]);
        using var stream = GetResource(File.ReadAllBytes(args[1])) ?? throw new Exception("Missing Debug deployment");
        var bundled = JsonSerializer.Deserialize<DebugDeployment>(stream) ?? throw new Exception("Debug unconfigured");
        check(expected.Mode == "debug" && expected.DeploymentId == bundled.DeploymentId && expected.Url == bundled.Url &&
              expected.Authority!.SequenceEqual(bundled.Authority!), "embedded deployment matches receipt and CA");
        check(GetResource(bytes) == null &&
              bytes.AsSpan().IndexOf(Encoding.UTF8.GetBytes(bundled.Url)) < 0 &&
              bytes.AsSpan().IndexOf(Encoding.UTF8.GetBytes(bundled.DeploymentId.ToString())) < 0 &&
              bytes.AsSpan().IndexOf(Encoding.UTF8.GetBytes(Convert.ToBase64String(bundled.Authority!))) < 0,
              "Release excludes Debug resource, address, ID and CA");

        var work = Directory.CreateTempSubdirectory("jobsim-win-receipt-");
        try
        {
            var receipt = Path.Combine(work.FullName, "frontend-build.json");
            void Write(string mode, string url, string? deployment = null) =>
                File.WriteAllText(receipt, JsonSerializer.Serialize(new { mode, url, deploymentId = deployment ?? bundled.DeploymentId.ToString(), unexpected = "discard" }));
            const string live = "https://chat.example.test:443";
            Write("online", live);
            var online = DebugDeployment.FromReceipt(receipt);
            check(online.Authority == null && online.Url == live && !JsonSerializer.Serialize(online).Contains("discard"),
                  "system trust, extra receipt fields stripped");
            check(Rejected(() => bundled.Refresh(receipt, null)), "cannot silently change trust mode");
            foreach (var url in new[] { "https://example.test", "http://example.test:443", "https://user@example.test:443",
                     "https://example.test:443/", "https://example.test:443?x", "https://example.test:0",
                     "https://example.test:65536", "https://example.test:443#bad" })
            {
                Write("online", url);
                if (!Rejected(() => DebugDeployment.FromReceipt(receipt))) throw new Exception("Invalid origin accepted");
            }
            check(true, "strict receipt origins require explicit HTTPS port");
            Write("online", live, "not-a-guid");
            check(Rejected(() => DebugDeployment.FromReceipt(receipt)), "invalid deployment id rejected");
            Write("online", live, Guid.NewGuid().ToString());
            check(Rejected(() => online.Refresh(receipt, null)), "foreign deployment rejected");
            Write("unknown", live);
            check(Rejected(() => DebugDeployment.FromReceipt(receipt)), "unsupported mode rejected");
            File.WriteAllText(receipt, new string(' ', 4097));
            check(Rejected(() => DebugDeployment.FromReceipt(receipt)), "oversized receipt rejected");
            foreach (var host in new[] { "127.0.0.1", "10.1", "192.168.01.1", "8.8.8.8", "chat.example.test", "172.32.1.1" })
            {
                Write("debug", $"https://{host}:9443");
                if (!Rejected(() => DebugDeployment.FromReceipt(receipt, args[4]))) throw new Exception("Unsafe origin accepted");
            }
            check(true, "CA limited to canonical RFC 1918 IPv4");
            foreach (var host in new[] { "10.100.1.2", "172.16.1.1", "172.31.255.250", "192.168.21.1" })
            {
                var url = $"https://{host}:9443";
                Write("debug", url);
                if (bundled.Refresh(receipt, args[4]).Url != url) throw new Exception("Refresh failed");
            }
            check(true, "same deployment across supported private address ranges");
            check(Rejected(() => DebugDeployment.FromReceipt(receipt)), "missing CA rejected");
            var bad = Path.Combine(work.FullName, "invalid.crt");
            File.WriteAllText(bad, File.ReadAllText(args[4]) + "\nextra data");
            check(Rejected(() => DebugDeployment.FromReceipt(receipt, bad)), "extra content after certificate rejected");
        }
        finally { work.Delete(true); }

        // 仅做不带凭据的两次 bootstrap，不调用认证或业务写入接口。
        if (args[0] != "--bootstrap") return;
        stream.Position = 0;
        var profile = DebugDeployment.Load(stream) ?? throw new Exception("Debug missing");
        if (profile.Url != expected.Url || profile.DeploymentId != expected.DeploymentId ||
            !profile.Authority!.SequenceEqual(expected.Authority!)) throw new Exception("Unexpected local override");
        using var ok = new Client(profile.Url, authority: profile.Authority, deployment: profile.DeploymentId);
        _ = await ok.Bootstrap();
        check(true, "read-only TLS bootstrap matches deployment");
        using var wrong = new Client(profile.Url, authority: profile.Authority, deployment: Guid.NewGuid());
        try { _ = await wrong.Bootstrap(); throw new Exception("Mismatched instance accepted"); }
        catch (GatewayError e) when (e.Code == "DEPLOYMENT_CHANGED")
        { check(true, "bootstrap stops before credentials on mismatched deployment"); }
    }
}
