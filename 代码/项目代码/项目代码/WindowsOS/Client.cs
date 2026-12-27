// Created by Jobs on 2026年12月18日，星期五.
using System.Globalization;
using System.IO;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Security.Cryptography.X509Certificates;
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace JobsIM;

record Person(string Id, string Username, string DisplayName, bool Admin = false)
{
    public string Label => string.IsNullOrWhiteSpace(DisplayName) ? Username : DisplayName;
}

record ContactRequest(string Id, string RequesterId, string RecipientId, string State, Person? Requester, string? RequesterName);
record ContactList(Person[]? Items, ContactRequest[]? Requests);
record Room(string Id, string Kind, string Title, string[] MemberIds, string SendAdmission, bool ReadOnly,
            string MembershipGeneration, DateTimeOffset UpdatedAt)
{
    public bool MaySend => !ReadOnly && !string.IsNullOrWhiteSpace(SendAdmission) &&
        !string.IsNullOrWhiteSpace(MembershipGeneration);
}
record ChatLine(string Id, string ConversationId, string SenderId, string ClientMsgId, string Type, string Text,
                bool Deleted, bool ContentUnavailable, string? AttachmentId, DateTimeOffset CreatedAt, string Version);
record History(ChatLine[]? Items, string Cursor)
{
    public const int PageSize = 100;
    // 服务端按事件先分页，再去重、过滤。可见条数不能判断是否已经读完。
    public static string? EarlierBoundary(string boundary, int count = PageSize)
    {
        var parts = boundary.Split(':');
        if (parts.Length != 2 || count is < 1 or > PageSize ||
            !ulong.TryParse(parts[0], NumberStyles.None, CultureInfo.InvariantCulture, out _) ||
            !ulong.TryParse(parts[1], NumberStyles.None, CultureInfo.InvariantCulture, out var end))
            throw new GatewayError("INVALID_CURSOR");
        return end > (ulong)count ? FormattableString.Invariant($"{parts[0]}:{end - (ulong)count}") : null;
    }
}
record Batch<T>(T[]? Items);
record ErrorBody(string Code);
record Fault(ErrorBody Error);
record Instance(string DeploymentId, string ProtocolVersion, string RestoreEpoch, int RegistrationPasswordMinimum,
                Dictionary<string, bool> Features, string Name)
{
    public int PasswordMinimum(bool admin = false) => !admin && RegistrationPasswordMinimum == 4 ? 4 : 15;
}
record Session(string Token, Person User, string DeviceId, string FamilyId, string RestoreEpoch,
               string RefreshToken, string RefreshGeneration, string? SourceContextId = null)
{
    public override string ToString() => "JobsIM session";
}

class GatewayError(string code, int status = 0) : Exception(code)
{
    public string Code { get; } = code;
    public int Status { get; } = status;
    public bool SessionEnded => Status == 401 || Code == "RESTORE_EPOCH_CHANGED";
}

// 发送意图属于某个实例、账号家族和成员代际，不从后一次会话列表回填。
record Upload(string Protocol, string RequestId, string UploadState, string Id, string Sha256);
record Document(string Name, byte[] Data, string RequestId);
record Intent(string Family, string RoomId, string Membership, string Epoch, string Admission, string ClientId, string Text, Document? File = null)
{
    public string? AttachmentId { get; set; }
    public object Payload => new
    {
        clientMsgId = ClientId,
        type = File == null ? "text" : "file",
        text = Text,
        restoreEpoch = Epoch,
        sendAdmission = Admission,
        attachmentId = AttachmentId
    };
}

sealed partial class Client : IDisposable
{
    readonly HttpClient http;
    readonly SemaphoreSlim serial = new(1, 1);
    readonly CancellationTokenSource lifetime = new();
    readonly X509Certificate2? root;
    readonly Guid? expectedDeployment;
    Session? session;
    Instance? server;
    public Person? Self => session?.User;
    public int NewPasswordMinimum => server?.PasswordMinimum(Self?.Admin == true) ?? 15;
    public Uri Origin => http.BaseAddress!;
    public static string Nonce() => Guid.NewGuid().ToString();
    static readonly JsonSerializerOptions json = new(JsonSerializerDefaults.Web);

    public static Uri ParseOrigin(string value)
    {
        if (!Uri.TryCreate(value.Trim(), UriKind.Absolute, out var uri) || uri.Scheme != "https" ||
            string.IsNullOrEmpty(uri.Host) || uri.UserInfo != "" || uri.AbsolutePath != "/" ||
            uri.Query != "" || uri.Fragment != "" || uri.Port < 1 ||
            !Regex.IsMatch(value.Trim(), @"^https://[^/\\@?#\s]+/?$", RegexOptions.IgnoreCase))
            throw new GatewayError("HTTPS_ORIGIN");
        return uri;
    }

    public Client(string origin, string? ca = null, byte[]? authority = null, Guid? deployment = null)
    {
        var endpoint = ParseOrigin(origin);
        expectedDeployment = deployment;
        var transport = new SocketsHttpHandler
        {
            UseCookies = false,
            AllowAutoRedirect = false,
            ConnectTimeout = TimeSpan.FromSeconds(5),
            PooledConnectionLifetime = TimeSpan.FromMinutes(2)
        };
        // 手动选择或本次部署提供的 CA 只用于当前连接，TLS 栈仍检查主机名、有效期与证书链。
        if (authority != null || !string.IsNullOrWhiteSpace(ca))
        {
            root = authority == null ? X509CertificateLoader.LoadCertificateFromFile(ca!) :
                X509CertificateLoader.LoadCertificate(authority);
            if (root.Extensions.OfType<X509BasicConstraintsExtension>().FirstOrDefault()?.CertificateAuthority != true)
                throw new GatewayError("INVALID_CA");
            transport.SslOptions.CertificateChainPolicy = new X509ChainPolicy
            {
                TrustMode = X509ChainTrustMode.CustomRootTrust,
                CustomTrustStore = { root },
                RevocationMode = X509RevocationMode.NoCheck,
                DisableCertificateDownloads = true,
                ApplicationPolicy = { new("1.3.6.1.5.5.7.3.1") }
            };
        }
        http = new HttpClient(transport)
        {
            BaseAddress = endpoint,
            Timeout = TimeSpan.FromSeconds(20),
            MaxResponseContentBufferSize = 64 << 20
        };
    }

    static string Id(string value) => Guid.TryParseExact(value, "D", out _) ? value : throw new GatewayError("INVALID_ID");
    static async Task EnsureSuccess(HttpResponseMessage response)
    {
        if (response.IsSuccessStatusCode) return;
        string? code = null;
        try { code = (await response.Content.ReadFromJsonAsync<Fault>())?.Error?.Code; }
        catch (JsonException) { }
        throw new GatewayError(code is not null && Regex.IsMatch(code, "^[A-Z_0-9]{1,64}$")
            ? code : $"HTTP_{(int)response.StatusCode}", (int)response.StatusCode);
    }

    async Task<T> Request<T>(string path, object? data, string? token, HttpMethod? method = null)
    {
        using var request = new HttpRequestMessage(method ?? (data == null ? HttpMethod.Get : HttpMethod.Post), "api/" + path);
        if (path == "auth/login") request.Headers.Add("X-JobsIM-Auth-Feedback", "fields-v1");
        if (token != null) request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        if (data is Func<HttpContent> body) request.Content = body();
        else if (data != null) request.Content = JsonContent.Create(data, data.GetType(), options: json);
        using var response = await http.SendAsync(request, lifetime.Token);
        await EnsureSuccess(response);
        if (typeof(T) == typeof(byte[])) return (T)(object)await response.Content.ReadAsByteArrayAsync(lifetime.Token);
        if (typeof(T) == typeof(object)) return default!;
        return await response.Content.ReadFromJsonAsync<T>(json, lifetime.Token) ?? throw new GatewayError("INVALID_RESPONSE");
    }

    public async Task<Instance> Bootstrap() => server = await ReadInstance();

    async Task<Instance> ReadInstance()
    {
        var bootstrap = await Request<Instance>("bootstrap", null, null);
        if (expectedDeployment.HasValue &&
            (!Guid.TryParseExact(bootstrap.DeploymentId, "D", out var actual) || actual != expectedDeployment))
            throw new GatewayError("DEPLOYMENT_CHANGED");
        if (bootstrap.ProtocolVersion != "1" || !Guid.TryParseExact(bootstrap.DeploymentId, "D", out var id) || id == Guid.Empty ||
            !ulong.TryParse(bootstrap.RestoreEpoch, NumberStyles.None, CultureInfo.InvariantCulture, out _) || bootstrap.Features == null)
            throw new GatewayError("UNSUPPORTED_SERVER");
        return bootstrap;
    }

    // 先无凭据核验当前服务，再用目标会话核对本人。失败时不改写原连接的身份。
    public async Task VerifyAccount(string scope, string userId)
    {
        var instance = await ReadInstance();
        if (LoginScope != scope || instance.DeploymentId != server!.DeploymentId ||
            instance.RestoreEpoch != server.RestoreEpoch)
            throw new GatewayError("DEPLOYMENT_CHANGED");
        if (session?.User.Id != userId) throw new GatewayError("REAUTH_REQUIRED", 401);
        var profile = await Profile();
        if (profile.Id != userId || session?.User.Id != userId) throw new GatewayError("PROFILE_CONFLICT");
    }

    public async Task Authenticate(bool register, string username, string password, string otp, string requestId, string? captchaId = null, string? captchaCode = null)
    {
        if (session != null) throw new GatewayError("SESSION_ACTIVE");
        var bootstrap = server ?? await Bootstrap();
        if (!Regex.IsMatch(username, "^[A-Za-z0-9_]{3,32}$")) throw new GatewayError("INVALID_USERNAME");
        if (register)
        {
            var size = password.Normalize().EnumerateRunes().Count();
            if (size < bootstrap.PasswordMinimum()) throw new GatewayError("PASSWORD_TOO_SHORT");
            if (size > 128) throw new GatewayError("PASSWORD_TOO_LONG");
        }
        var auth = await Request<Session>(register ? "auth/register" : "auth/login",
            register && !string.IsNullOrEmpty(captchaId)
                ? new { username, password, requestId, deviceName = "WindowsOS", otp, captchaId, captchaCode }
                : new { username, password, requestId, deviceName = "WindowsOS", otp }, null);
        if (auth.User?.Username != username || string.IsNullOrEmpty(auth.Token) ||
            string.IsNullOrEmpty(auth.FamilyId) || auth.RestoreEpoch != bootstrap.RestoreEpoch)
            throw new GatewayError("INVALID_SESSION");
        lifetime.Token.ThrowIfCancellationRequested();
        session = auth;
    }

    // 所有已登录调用串行化，只有访问过期才消费一次刷新凭据；未知结果要求重新登录。
    async Task<T> Call<T>(string path, object? data = null, HttpMethod? method = null)
    {
        await serial.WaitAsync(lifetime.Token);
        try
        {
            var old = session ?? throw new GatewayError("SIGNED_OUT", 401);
            try { return await Request<T>(path, data, old.Token, method); }
            catch (GatewayError error) when (error is { Status: 401, Code: "ACCESS_EXPIRED" })
            {
                Session next;
                try
                {
                    next = await Request<Session>("auth/refresh", new
                    {
                        old.RefreshToken,
                        old.FamilyId,
                        old.RefreshGeneration,
                        requestId = Nonce()
                    }, null);
                    if (next.User.Id != old.User.Id || next.DeviceId != old.DeviceId ||
                        next.FamilyId != old.FamilyId || next.RestoreEpoch != old.RestoreEpoch ||
                        string.IsNullOrEmpty(next.Token) || string.IsNullOrEmpty(next.RefreshToken))
                        throw new GatewayError("INVALID_SESSION");
                }
                catch
                {
                    session = null;
                    throw new GatewayError("REAUTH_REQUIRED", 401);
                }
                lifetime.Token.ThrowIfCancellationRequested();
                session = next;
                return await Request<T>(path, data, next.Token, method);
            }
        }
        finally { serial.Release(); }
    }

    public async Task Logout()
    {
        try { if (session != null) await Call<object>("auth/logout", new { }); }
        finally { Dispose(); }
    }

    public Task<ContactList> Contacts() => Call<ContactList>("contacts");
    public async Task<Person> Find(string username)
    {
        if (!Regex.IsMatch(username, "^[A-Za-z0-9_]{3,32}$")) throw new GatewayError("INVALID_USERNAME");
        var users = await Call<Batch<Person>>("users?q=" + Uri.EscapeDataString(username));
        return users.Items?.FirstOrDefault(p => p.Username == username && p.Id != Self?.Id)
            ?? throw new GatewayError("USERNAME_NOT_FOUND");
    }

    public Task Invite(string peerId) =>
        Call<object>("contacts/requests", new { userId = Id(peerId), requestId = Nonce() });

    public Task Answer(string requestId, bool accept) =>
        Call<object>($"contacts/requests/{Id(requestId)}/" + (accept ? "accept" : "reject"), new { });

    public Task<Room> Create(string[] peers, string? title, string requestId, bool viaUsername = false) =>
        Call<Room>("conversations", new
        {
            kind = title is null ? "direct" : "group",
            contactSelection = title is not null,
            viaUsername = title is null && viaUsername,
            title = title ?? "",
            memberIds = peers.Select(Id).Distinct().ToArray(),
            requestId
        });

    public async Task<Room[]> Rooms() => (await Call<Batch<Room>>("conversations")).Items ?? [];
    public async Task<Room> GetRoom(string id)
    {
        var room = await Call<Room>("conversations/" + Id(id));
        if (room.Id != id || string.IsNullOrWhiteSpace(room.MembershipGeneration))
            throw new GatewayError("UNMATCHED_RESPONSE");
        return room;
    }
    public async Task<Person[]> Members(string id) =>
        (await Call<Batch<Person>>("conversations/" + Id(id) + "/members")).Items ?? [];

    public async Task<History> Read(Room room, string after, bool tail = false, int limit = History.PageSize)
    {
        if (limit is < 1 or > History.PageSize) throw new GatewayError("INVALID_LIMIT");
        var query = $"limit={limit}&after={Uri.EscapeDataString(after)}" + (tail ? "&tail=true" : "");
        var page = await Call<History>($"conversations/{Id(room.Id)}/messages?{query}");
        ValidatePage(page, room.Id, server!.RestoreEpoch, after);
        return page;
    }

    public async Task<(History Page, string? EarlierEnd)> ReadEarlier(Room room, string end, int count = History.PageSize)
    {
        if (server == null || !end.StartsWith(server.RestoreEpoch + ":", StringComparison.Ordinal))
            throw new GatewayError("INVALID_CURSOR");
        var start = History.EarlierBoundary(end, count);
        var after = start ?? $"{server.RestoreEpoch}:0";
        var limit = start == null ? int.Parse(end.Split(':')[1], CultureInfo.InvariantCulture) : count;
        return (await Read(room, after, limit: limit), start);
    }

    internal static void ValidatePage(History page, string roomId, string epoch, string after)
    {
        ulong Sequence(string? stamp)
        {
            var cursor = stamp?.Split(':');
            if (cursor is not [_, _] || cursor[0] != epoch ||
                !ulong.TryParse(cursor[1], NumberStyles.None, CultureInfo.InvariantCulture, out var sequence))
                throw new GatewayError("INVALID_CURSOR");
            return sequence;
        }
        if (Sequence(page.Cursor) < (after == "0" ? 0 : Sequence(after)) ||
            page.Items?.Any(m => m.ConversationId != roomId) == true)
            throw new GatewayError("INVALID_CURSOR");
    }

    public Intent Draft(Room room, string text)
    {
        ValidateText(text);
        if (session == null || server?.Features.GetValueOrDefault("send_admission") != true || !room.MaySend)
            throw new GatewayError("READ_ONLY");
        return new(session.FamilyId, Id(room.Id), room.MembershipGeneration, session.RestoreEpoch,
            room.SendAdmission, Nonce(), text);
    }

    internal static void ValidateText(string text)
    {
        if (System.Text.Encoding.UTF8.GetByteCount(text) > 16 * 1024) throw new GatewayError("TEXT_LIMIT");
    }

    public Task<byte[]> Download(string fileId) => Call<byte[]>("media/" + Id(fileId));

    async Task<string> UploadDocument(Document file, bool retry)
    {
        var identity = session!;
        var digest = Convert.ToHexStringLower(SHA256.HashData(file.Data));
        var fields = new Dictionary<string, string>
        {
            ["userId"] = identity.User.Id,
            ["deviceId"] = identity.DeviceId,
            ["familyId"] = identity.FamilyId,
            ["restoreEpoch"] = identity.RestoreEpoch,
            ["requestId"] = file.RequestId,
            ["name"] = file.Name,
            ["size"] = file.Data.Length.ToString(CultureInfo.InvariantCulture),
            ["sha256"] = digest
        };
        Upload? receipt = null;
        if (retry)
        {
            try { receipt = await Call<Upload>("media/upload-results", fields); }
            catch (GatewayError ex) when (ex is { Status: 404, Code: "UPLOAD_NOT_FOUND" }) { }
        }
        if (receipt == null || receipt.UploadState == "prepared")
        {
            var caps = await Call<JsonElement>("media/capabilities");
            if (caps.GetProperty("protocol").GetString() != "stable-upload-v1" || !caps.GetProperty("supported").GetBoolean())
                throw new GatewayError("UNSUPPORTED_UPLOAD");
            receipt = await Call<Upload>("media", new Func<HttpContent>(() =>
            {
                var form = new MultipartFormDataContent();
                foreach (var pair in fields) form.Add(new StringContent(pair.Value), pair.Key);
                var content = new ByteArrayContent(file.Data);
                content.Headers.ContentType = new MediaTypeHeaderValue("application/octet-stream");
                form.Add(content, "file", file.Name);
                return form;
            }));
        }
        if (receipt.UploadState != "committed" || receipt.Sha256 != digest || receipt.RequestId != file.RequestId)
            throw new GatewayError("UPLOAD_UNCONFIRMED");
        return Id(receipt.Id);
    }

    public async Task<ChatLine> Send(Intent item, bool retry = false)
    {
        if (session?.FamilyId != item.Family || session.RestoreEpoch != item.Epoch)
            throw new GatewayError("SESSION_CHANGED");
        var sender = session.User.Id;
        ChatLine Validate(ChatLine response)
        {
            if (response.SenderId != sender || response.ConversationId != item.RoomId || response.ClientMsgId != item.ClientId)
                throw new GatewayError("UNMATCHED_RESPONSE");
            return response;
        }
        var path = "conversations/" + Id(item.RoomId);
        if (item.File != null && item.AttachmentId == null)
            item.AttachmentId = await UploadDocument(item.File, retry);
        if (retry)
        {
            try { return Validate(await Call<ChatLine>(path + "/message-results", item.Payload)); }
            catch (GatewayError e) when (e is { Status: 404, Code: "MESSAGE_RESULT_NOT_FOUND" }) { }
            var now = await GetRoom(item.RoomId);
            if (!now.MaySend || now.MembershipGeneration != item.Membership || now.SendAdmission != item.Admission)
                throw new GatewayError("SEND_ADMISSION_CHANGED");
        }
        return Validate(await Call<ChatLine>(path + "/messages", item.Payload));
    }

    public void Dispose()
    {
        if (lifetime.IsCancellationRequested) return;
        lifetime.Cancel();
        session = null;
        http.Dispose();
        root?.Dispose();
    }
}
