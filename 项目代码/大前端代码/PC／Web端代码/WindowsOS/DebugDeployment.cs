// Created by Jobs on 2026年12月19日，星期六.
using System.IO;
using System.Net;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace JobsIM;

// 仅 Debug 使用。构建器和客户端共享收据校验，随包只带公开值，不保存来源文件路径。
sealed record DebugDeployment(string Mode, string Url, Guid DeploymentId, byte[]? Authority, string? InstanceKey)
{
    public const string Resource = "JobsIM.DebugDeployment";
    public const string Receipt = "frontend-build.json";
    public static string? Setting(string key) => Environment.GetEnvironmentVariable(key) is { Length: > 0 } value ? value : null;
    public static string? ExplicitReceipt => Setting("JOBS_IM_FRONTEND_BUILD_RECEIPT") ??
        (Setting("JOBS_IM_DEPLOY_STATE") is { } state ? Path.Combine(state, Receipt) : null);

    public static string WindowsReceipt(string key) =>
        Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "JobsIM", "Instances", key, "local", Receipt);

    public static byte[] ReadPublicFile(string file, int limit)
    {
        var info = new FileInfo(file);
        if (!info.Exists || info.Attributes.HasFlag(FileAttributes.ReparsePoint) || info.Length < 1 || info.Length > limit)
            throw new InvalidDataException();
        using var source = info.OpenRead();
        var bytes = new byte[info.Length];
        source.ReadExactly(bytes);
        if (source.ReadByte() != -1) throw new InvalidDataException();
        return bytes;
    }

    static void ValidateOrigin(string mode, string url)
    {
        if (mode is not ("debug" or "online") || !Uri.TryCreate(url, UriKind.Absolute, out var origin) ||
            !Regex.IsMatch(url, @"\Ahttps://[^/\\@?#%\s]+:[0-9]{1,5}\z", RegexOptions.IgnoreCase) ||
            origin.Scheme != "https" || origin.UserInfo.Length != 0 || origin.Port < 1 ||
            origin.HostNameType is not (UriHostNameType.Dns or UriHostNameType.IPv4 or UriHostNameType.IPv6))
            throw new InvalidDataException();

        // 自建 CA 仅限规范的 RFC 1918 IPv4，拒绝 URI 解析器会改写的数字简写。
        if (mode == "debug")
        {
            string host = url[8..url.LastIndexOf(':')];
            if (origin.HostNameType != UriHostNameType.IPv4 || host != origin.Host)
                throw new InvalidDataException();
            var ip = IPAddress.Parse(host).GetAddressBytes();
            if (ip[0] != 10 && !(ip[0] == 172 && ip[1] is >= 16 and <= 31) && !(ip[0] == 192 && ip[1] == 168))
                throw new InvalidDataException();
        }
    }

    static byte[] ReadAuthority(string path)
    {
        var pem = Encoding.ASCII.GetString(ReadPublicFile(path, 65535)).Trim();
        if (!PemEncoding.TryFind(pem, out var fields) || pem[fields.Label] != "CERTIFICATE" || pem[fields.Location] != pem)
            throw new InvalidDataException();
        var der = Convert.FromBase64String(pem[fields.Base64Data]);
        using var ca = X509CertificateLoader.LoadCertificate(der);
        if (!ca.RawData.AsSpan().SequenceEqual(der) || ca.HasPrivateKey ||
            ca.Extensions.OfType<X509BasicConstraintsExtension>().FirstOrDefault()?.CertificateAuthority != true ||
            DateTime.Now < ca.NotBefore || DateTime.Now > ca.NotAfter)
            throw new InvalidDataException();
        return der;
    }

    public static DebugDeployment FromReceipt(string file, string? caFile = null, string? key = null)
    {
        using var input = new MemoryStream(ReadPublicFile(Path.GetFullPath(file), 4096));
        using var document = JsonDocument.Parse(input, new JsonDocumentOptions { AllowDuplicateProperties = false });
        var root = document.RootElement;
        string mode = root.GetProperty("mode").GetString() ?? "";
        string url = root.GetProperty("url").GetString() ?? "";
        if (!Guid.TryParseExact(root.GetProperty("deploymentId").GetString(), "D", out var id) || id == Guid.Empty)
            throw new InvalidDataException();
        ValidateOrigin(mode, url);
        var ca = mode == "debug"
            ? ReadAuthority(caFile ?? Path.Combine(Path.GetDirectoryName(Path.GetFullPath(file))!, "TLS", "ca.crt"))
            : null;
        return new(mode, url, id, ca, key);
    }

    public DebugDeployment Refresh(string? receipt, string? caFile)
    {
        if (receipt == null && InstanceKey != null && OperatingSystem.IsWindows())
        {
            var local = WindowsReceipt(InstanceKey);
            if (File.Exists(local)) receipt = local;
        }
        if (receipt == null) return this;
        var fresh = FromReceipt(receipt, caFile);
        if (fresh.DeploymentId != DeploymentId || fresh.Mode != Mode) throw new InvalidDataException();
        return fresh;
    }

    public static DebugDeployment? Load(Stream? stream)
    {
        if (stream == null) throw new InvalidDataException();
        var embedded = JsonSerializer.Deserialize<DebugDeployment>(stream);
        if (embedded == null) return null;
        ValidateOrigin(embedded.Mode, embedded.Url);
        if (embedded.DeploymentId == Guid.Empty || (embedded.Mode == "debug") != (embedded.Authority != null) ||
            (embedded.InstanceKey != null && !Regex.IsMatch(embedded.InstanceKey, @"\A[0-9a-f]{16}\z")))
            throw new InvalidDataException();
        var file = ExplicitReceipt;
        var ca = Setting("JOBS_IM_FRONTEND_PUBLIC_CA_FILE");
        if ((file != null && !Path.IsPathFullyQualified(file)) || (ca != null && !Path.IsPathFullyQualified(ca)))
            throw new InvalidDataException();
        return embedded.Refresh(file, ca);
    }
}
