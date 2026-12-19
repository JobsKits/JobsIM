// Created by Jobs on 2026年12月19日，星期六.
using System.IO;
using System.Security.Cryptography;
using System.Security.Cryptography.X509Certificates;
using System.Text;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace JobsIM;

sealed record LoginConnection(string Url, Guid DeploymentId, byte[]? Authority)
{
    public static byte[] ReadFile(string file, int limit)
    {
        using var stream = File.OpenRead(file);
        if (stream.Length is < 1 || stream.Length > limit) throw new InvalidDataException();
        var contents = new byte[stream.Length];
        stream.ReadExactly(contents);
        return contents;
    }

    public static byte[] ReadCA(string file)
    {
        var bytes = ReadFile(file, 65535);
        using var certificate = X509CertificateLoader.LoadCertificate(bytes);
        if (certificate.HasPrivateKey ||
            certificate.Extensions.OfType<X509BasicConstraintsExtension>().FirstOrDefault()?.CertificateAuthority != true ||
            DateTime.Now < certificate.NotBefore || DateTime.Now > certificate.NotAfter)
            throw new InvalidDataException();
        return certificate.RawData;
    }

    public static LoginConnection Import(byte[] receipt, byte[]? ca)
    {
        using var document = JsonDocument.Parse(receipt, new JsonDocumentOptions { AllowDuplicateProperties = false });
        var root = document.RootElement;
        string? Property(string key) => root.TryGetProperty(key, out var node) ? node.GetString() : null;
        var url = Client.ParseOrigin(Property("url") ?? "");
        var fingerprint = Property("caSha256")?.Replace(":", "");
        var trust = Property("tlsTrust");
        if (!Guid.TryParseExact(Property("deploymentId"), "D", out var deployment) || deployment == Guid.Empty ||
            Property("protocolVersion") is not (null or "1") || trust is not (null or "system") ||
            (trust == "system" && (ca != null || fingerprint != null)) ||
            (trust == null && (ca == null || !string.Equals(fingerprint, Convert.ToHexString(SHA256.HashData(ca)),
                StringComparison.OrdinalIgnoreCase))))
            throw new InvalidDataException();
        return new(url.GetLeftPart(UriPartial.Authority), deployment, ca);
    }

    public string Scope(string epoch)
    {
        string trust = Authority == null ? "system" : Convert.ToHexString(SHA256.HashData(Authority));
        var key = string.Join('\0', Client.ParseOrigin(Url).GetLeftPart(UriPartial.Authority), DeploymentId.ToString("D"), epoch, trust);
        return Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(key)));
    }

    // 同一实例可由多个地址访问。只有凭据失效操作需要跨地址生效。
    public string HistoryKey(string epoch) =>
        "history-" + Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(DeploymentId.ToString("D") + "\0" + epoch)));
}

sealed partial class Client
{
    public LoginConnection VerifiedConnection => server == null ? throw new GatewayError("UNVERIFIED_SERVER") :
        new(Origin.GetLeftPart(UriPartial.Authority), Guid.Parse(server.DeploymentId), root?.RawData);

    public string LoginScope => VerifiedConnection.Scope(server!.RestoreEpoch);
    public string LoginHistoryKey => VerifiedConnection.HistoryKey(server!.RestoreEpoch);

    public async Task Recover(string username, string proof, string password, bool resetGrant, string requestId)
    {
        if (session != null) throw new GatewayError("SESSION_ACTIVE");
        if (server == null) await Bootstrap();
        if (!Regex.IsMatch(username, @"\A[A-Za-z0-9_]{3,32}\z")) throw new GatewayError("INVALID_USERNAME");
        if (string.IsNullOrWhiteSpace(proof)) throw new GatewayError("RECOVERY_REJECTED");
        if (password.Normalize().EnumerateRunes().Count() is < 15 or > 128) throw new GatewayError("INVALID_PASSWORD");
        var result = resetGrant
            ? await Request<JsonElement>("auth/reset-password", new { username, grant = proof, password, requestId }, null)
            : await Request<JsonElement>("auth/recover", new { username, code = proof, password, requestId }, null);
        if (!result.TryGetProperty("status", out var status) || status.GetString() != "recovered")
            throw new GatewayError("INVALID_RESPONSE");
    }
}
