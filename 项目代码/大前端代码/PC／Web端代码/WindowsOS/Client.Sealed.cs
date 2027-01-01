// Created by Jobs on 2026年12月31日，星期四.
using System.IO;
using System.Runtime.Versioning;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace JobsIM;

record SealedDevice(string UserId, string Kid, string EncryptionKey, string SigningKey, string Proof, string Status);
record SealedRoster(SealedDevice[] Items, string[] Missing);
record SealedListing(SealedDevice Current, SealedDevice[] Items, SealedDevice[] Changes);

// 私钥由当前 Windows 用户的 CNG 密钥存储提供程序保护。只把公钥和签名交给服务器。
sealed class SealedIdentity : IDisposable
{
    record Header(string Alg, string Typ, string Kid, string Cid, string Uid, string Mid);
    record KeyId(string Kid);
    record Recipient(KeyId Header, [property: JsonPropertyName("encrypted_key")] string Wrapped);
    record Envelope(string Protected, Recipient[] Recipients, string Iv, string Ciphertext, string Tag);
    record Attachment(string Name, string Mime, string Data, string Caption);
    const string FilePrefix = "\0JIMFILE1.";
    static readonly JsonSerializerOptions json = new(JsonSerializerDefaults.Web) { PropertyNameCaseInsensitive = false };
    static readonly UTF8Encoding utf = new(false, true);
    static readonly string protection = Encode("{\"alg\":\"RSA-OAEP-256\",\"enc\":\"A256GCM\"}"u8);
    readonly RSA signer, recipient;
    readonly string user;
    readonly string? pinsFile;
    readonly Dictionary<string, HashSet<string>> pins;
    readonly Dictionary<string, SealedDevice> changes = [], known = [];
    public readonly SealedDevice Local;
    public SealedDevice[] Changes => changes.Values.ToArray();

    static string Encode(ReadOnlySpan<byte> value) =>
        Convert.ToBase64String(value).TrimEnd('=').Replace('+', '-').Replace('/', '_');
    static byte[] Decode(string value)
    {
        if (string.IsNullOrEmpty(value)) throw new GatewayError("sealedInvalid");
        var bytes = Convert.FromBase64String(value.Replace('-', '+').Replace('_', '/').PadRight((value.Length + 3) / 4 * 4, '='));
        return Encode(bytes) == value ? bytes : throw new GatewayError("sealedInvalid");
    }

    [SupportedOSPlatform("windows")]
    static RSA Key(string name, CngKeyUsages usages)
    {
        var parameters = new CngKeyCreationParameters
        {
            ExportPolicy = CngExportPolicies.None, KeyUsage = usages,
            Provider = CngProvider.MicrosoftSoftwareKeyStorageProvider
        };
        parameters.Parameters.Add(new CngProperty("Length", BitConverter.GetBytes(2048), CngPropertyOptions.None));
        using var key = CngKey.Exists(name, parameters.Provider)
            ? CngKey.Open(name, parameters.Provider) : CngKey.Create(CngAlgorithm.Rsa, name, parameters);
        return new RSACng(key);
    }

    public static SealedIdentity Create(string instance, string user)
    {
        if (!OperatingSystem.IsWindows()) throw new GatewayError("sealedNoKey");
        var scope = Convert.ToHexString(SHA256.HashData(utf.GetBytes(instance + "\n" + user)));
        var path = Directory.CreateDirectory(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "JobsIM", "VerifiedDevices")).FullName;
        var signing = Key("JobsIM.sign." + scope, CngKeyUsages.Signing);
        try
        {
            return new(user, signing, Key("JobsIM.open." + scope, CngKeyUsages.Decryption), Path.Combine(path, scope + ".json"));
        }
        catch { signing.Dispose(); throw; }
    }

    internal SealedIdentity(string owner, RSA signing, RSA encryption, string? file)
    {
        user = owner;
        signer = signing;
        recipient = encryption;
        pinsFile = file;
        pins = file != null && File.Exists(file)
            ? JsonSerializer.Deserialize<Dictionary<string, HashSet<string>>>(File.ReadAllBytes(file)) ?? throw new GatewayError("sealedChanged")
            : [];
        var pub = signer.ExportSubjectPublicKeyInfo();
        var sealKey = Encode(recipient.ExportSubjectPublicKeyInfo());
        var signKey = Encode(pub);
        Local = new(user, Encode(SHA256.HashData(pub)), sealKey, signKey,
            Sign($"JobsIM-device-v1\n{user}\n{sealKey}\n{signKey}"), "pending");
        Pin(Local);
    }

    string Sign(string value) => Encode(signer.SignData(utf.GetBytes(value), HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1));

    static RSA PublicKey(string value)
    {
        var der = Decode(value);
        using var source = RSA.Create();
        source.ImportSubjectPublicKeyInfo(der, out var consumed);
        var exported = source.ExportParameters(false);
        if (consumed != der.Length || source.KeySize != 2048 || exported.Exponent is not [1, 0, 1])
            throw new GatewayError("sealedInvalid");
        return RSA.Create(exported);
    }

    public static void Validate(SealedDevice device)
    {
        if (string.IsNullOrWhiteSpace(device.UserId) || device.UserId.Contains('\n') ||
            device.Status is not ("active" or "pending" or "revoked") ||
            device.EncryptionKey == device.SigningKey || Encode(SHA256.HashData(Decode(device.SigningKey))) != device.Kid)
            throw new GatewayError("sealedInvalid");
        using var recipient = PublicKey(device.EncryptionKey);
        using var key = PublicKey(device.SigningKey);
        var body = $"JobsIM-device-v1\n{device.UserId}\n{device.EncryptionKey}\n{device.SigningKey}";
        if (!key.VerifyData(utf.GetBytes(body), Decode(device.Proof), HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1))
            throw new GatewayError("sealedInvalid");
    }

    void Pin(SealedDevice device)
    {
        if (!pins.TryGetValue(device.UserId, out var ids)) pins[device.UserId] = ids = [];
        if (ids.Add(device.Kid) && pinsFile != null)
        {
            var temp = pinsFile + "." + Guid.NewGuid().ToString("N");
            try
            {
                File.WriteAllBytes(temp, JsonSerializer.SerializeToUtf8Bytes(pins));
                File.Move(temp, pinsFile, true);
            }
            catch { ids.Remove(device.Kid); throw; }
            finally { File.Delete(temp); }
        }
        known[device.Kid] = device;
        changes.Remove(device.Kid);
    }

    public void Confirm(SealedDevice device)
    {
        if (changes.GetValueOrDefault(device.Kid) != device) throw new GatewayError("sealedChanged");
        Validate(device);
        Pin(device);
    }

    public object Authorization(SealedDevice device)
    {
        if (device.UserId != user || device.Kid == Local.Kid || device.Status is not ("pending" or "active"))
            throw new GatewayError("sealedInvalid");
        Validate(device);
        var action = device.Status == "pending" ? "approve" : "revoke";
        var proof = Sign($"JobsIM-authorize-v1\n{user}\n{Local.Kid}\n{device.Kid}\n{action}\n{device.EncryptionKey}");
        return new { Local.Kid, target = device.Kid, action, proof };
    }

    public void Approved(SealedDevice device) => Pin(device);

    static bool ValidName(string value) =>
        !string.IsNullOrEmpty(value) && value is not ("." or "..") && utf.GetByteCount(value) <= 255 &&
        value.IndexOfAny(['/', '\\']) < 0 && !value.Any(c => char.IsControl(c) ||
            c is >= '\u202a' and <= '\u202e' or >= '\u2066' and <= '\u2069');

    static byte[] Payload(Intent item)
    {
        Client.ValidateText(item.Text);
        if (item.Text.StartsWith('\0')) throw new GatewayError("sealedInvalid");
        if (item.File is not { } file)
            return item.Text.Length > 0 ? utf.GetBytes(item.Text) : throw new GatewayError("sealedInvalid");
        if (!ValidName(file.Name)) throw new GatewayError("sealedInvalid");
        if (file.Data.Length is < 1 or > 262144) throw new GatewayError("sealedTooLarge");
        var attachment = new Attachment(file.Name, "application/octet-stream", Encode(file.Data), "");
        return utf.GetBytes(FilePrefix + JsonSerializer.Serialize(attachment, json));
    }

    public string Seal(Intent item, SealedRoster roster)
    {
        if (roster.Missing is not { Length: 0 } || roster.Items is not { Length: > 0 } ||
            !roster.Items.Contains(Local with { Status = "active" }) ||
            roster.Items.Select(d => d.Kid).Distinct().Count() != roster.Items.Length)
            throw new GatewayError("sealedMissing");
        bool changed = false;
        foreach (var device in roster.Items)
        {
            Validate(device);
            if (device.Status != "active") throw new GatewayError("sealedInvalid");
            if (pins.TryGetValue(device.UserId, out var trusted) && !trusted.Contains(device.Kid))
            {
                changes[device.Kid] = device;
                changed = true;
            }
        }
        if (changed) throw new GatewayError("sealedChanged");
        var clear = Payload(item);
        var key = RandomNumberGenerator.GetBytes(32);
        try
        {
            var iv = RandomNumberGenerator.GetBytes(12);
            var tag = new byte[16];
            var cipher = new byte[clear.Length];
            using var aes = new AesGcm(key, 16);
            aes.Encrypt(iv, clear, cipher, tag, utf.GetBytes(protection));
            var recipients = roster.Items.Select(device =>
            {
                using var pub = PublicKey(device.EncryptionKey);
                var boxed = pub.Encrypt(key, RSAEncryptionPadding.OaepSHA256);
                Pin(device);
                return new Recipient(new KeyId(device.Kid), Encode(boxed));
            }).ToArray();
            var header = new Header("RS256", "JIM1", Local.Kid, item.RoomId, user, item.ClientId);
            var body = new Envelope(protection, recipients, Encode(iv), Encode(cipher), Encode(tag));
            var input = Encode(JsonSerializer.SerializeToUtf8Bytes(header, json)) + "." +
                        Encode(JsonSerializer.SerializeToUtf8Bytes(body, json));
            var wire = "JIM1." + input + "." + Sign(input);
            return wire.Length <= 900 * 1024 ? wire : throw new GatewayError("sealedTooLarge");
        }
        finally
        {
            CryptographicOperations.ZeroMemory(key);
            CryptographicOperations.ZeroMemory(clear);
        }
    }

    public async Task<ChatLine> Open(ChatLine line, Func<string, Task<SealedDevice>> getDevice)
    {
        if (line.Deleted || line.ContentUnavailable || line.Type != "text") return line;
        if (!line.Text.StartsWith("JIM1.", StringComparison.Ordinal)) return line with { Marker = "sealedLegacy" };
        if (line.Text.Length > 900 * 1024) throw new GatewayError("sealedInvalid");
        var parts = line.Text.Split('.');
        if (parts.Length != 4 || parts[1].Length >= 2048) throw new GatewayError("sealedInvalid");
        var h = JsonSerializer.Deserialize<Header>(Decode(parts[1]), json);
        if (h == null || h != new Header("RS256", "JIM1", h.Kid, line.ConversationId, line.SenderId, line.ClientMsgId) ||
            Decode(h.Kid).Length != 32) throw new GatewayError("sealedInvalid");
        var device = known.GetValueOrDefault(h.Kid) ?? await getDevice(h.Kid);
        Validate(device);
        if (device.UserId != h.Uid || device.Kid != h.Kid) throw new GatewayError("sealedInvalid");
        using var signing = PublicKey(device.SigningKey);
        if (!signing.VerifyData(utf.GetBytes(parts[1] + "." + parts[2]), Decode(parts[3]),
            HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1)) throw new GatewayError("sealedInvalid");
        if (pins.TryGetValue(device.UserId, out var trusted) && !trusted.Contains(device.Kid))
        {
            changes[device.Kid] = device;
            throw new GatewayError("sealedChanged");
        }
        var box = JsonSerializer.Deserialize<Envelope>(Decode(parts[2]), json);
        if (box == null || box.Protected != protection || box.Recipients is not { Length: > 0 } ||
            !box.Recipients.Any(r => r.Header.Kid == h.Kid) ||
            box.Recipients.Select(r => r.Header.Kid).Distinct().Count() != box.Recipients.Length)
            throw new GatewayError("sealedInvalid");
        var our = box.Recipients.SingleOrDefault(r => r.Header.Kid == Local.Kid) ?? throw new GatewayError("sealedNoKey");
        var key = recipient.Decrypt(Decode(our.Wrapped), RSAEncryptionPadding.OaepSHA256);
        try
        {
            var cipher = Decode(box.Ciphertext);
            if (key.Length != 32 || cipher.Length > 384 * 1024) throw new GatewayError("sealedInvalid");
            var clear = new byte[cipher.Length];
            using var aes = new AesGcm(key, 16);
            aes.Decrypt(Decode(box.Iv), cipher, Decode(box.Tag), clear, utf.GetBytes(box.Protected));
            var text = utf.GetString(clear);
            CryptographicOperations.ZeroMemory(clear);
            Pin(device);
            if (text.StartsWith(FilePrefix, StringComparison.Ordinal))
            {
                var file = JsonSerializer.Deserialize<Attachment>(text[FilePrefix.Length..], json);
                if (file == null || !ValidName(file.Name) || file.Caption == null || utf.GetByteCount(file.Caption) > 16384 ||
                    file.Mime == null || file.Mime.Length > 200)
                    throw new GatewayError("sealedInvalid");
                var bytes = Decode(file.Data);
                if (bytes.Length > 262144) throw new GatewayError("sealedTooLarge");
                return line with { Text = "📎 " + file.Name + (file.Caption == "" ? "" : "\n" + file.Caption), SealedFile = bytes };
            }
            if (clear.Length > 16384 || text.StartsWith('\0')) throw new GatewayError("sealedInvalid");
            return line with { Text = text };
        }
        finally { CryptographicOperations.ZeroMemory(key); }
    }

    public void Dispose()
    {
        signer.Dispose();
        recipient.Dispose();
    }
}

sealed partial class Client
{
    SealedIdentity? identity;

    async Task<SealedDevice> RegisterDevice()
    {
        if (session == null || server == null) throw new GatewayError("SESSION_CHANGED");
        var device = (identity ??= SealedIdentity.Create(server.DeploymentId, session.User.Id)).Local;
        var status = await Call<SealedDevice>("e2ee/devices", new { device.EncryptionKey, device.SigningKey, device.Proof });
        if (status != (device with { Status = status.Status })) throw new GatewayError("sealedInvalid");
        return status;
    }

    public async Task<SealedListing> SealedDevices()
    {
        var current = await RegisterDevice();
        var devices = await Call<SealedRoster>("e2ee/devices");
        foreach (var device in devices.Items)
        {
            if (device.UserId != current.UserId) throw new GatewayError("sealedInvalid");
            SealedIdentity.Validate(device);
        }
        return new(current, devices.Items, identity!.Changes);
    }

    public async Task ReviewKey(SealedDevice device, bool verify)
    {
        var keys = identity ?? throw new GatewayError("sealedNoKey");
        if (verify) { keys.Confirm(device); return; }
        var result = await Call<Dictionary<string, bool>>("e2ee/authorize", keys.Authorization(device));
        if (!result.GetValueOrDefault("ok")) throw new GatewayError("sealedInvalid");
        if (device.Status == "pending") keys.Approved(device);
    }

    internal async Task<ChatLine> OpenMessage(ChatLine line)
    {
        try
        {
            if (identity == null) await RegisterDevice();
            return await identity!.Open(line, kid => Call<SealedDevice>("e2ee/keys/" + kid));
        }
        catch (GatewayError error) when (error.SessionEnded) { throw; }
        catch (Exception error) when (error is not OperationCanceledException)
        {
            var code = error is GatewayError e && e.Code.StartsWith("sealed", StringComparison.Ordinal) ? e.Code : "sealedInvalid";
            return line with { Text = "", Marker = code, AttachmentId = null,
                AwaitingVerification = code == "sealedChanged" ? line.Text : null };
        }
    }
}
