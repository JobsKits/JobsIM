// Created by Jobs on 2026年12月19日，星期六.
using System.Net.Http;
using System.Text.Json;

namespace JobsIM;

record PublicProfile(string Id, string Username, string DisplayName, string Signature, string? Birthday,
                     string? Address, DateTimeOffset? CreatedAt)
{
    public Dictionary<string, string> Fields => new()
    {
        ["displayName"] = DisplayName, ["signature"] = Signature,
        ["birthday"] = Birthday ?? "", ["address"] = Address ?? ""
    };
}
record ContactDetails(string[] Emails, string[] Phones);
sealed record VerificationRequest(string ChallengeId, DateTimeOffset ExpiresAt, bool Simulated = false);
sealed record BoundValue(string Value);
sealed record ContactBindings(BoundValue[] Email, BoundValue[] Phone, Dictionary<string, bool> Delivery, bool Simulated = false)
{
    public bool Verified(string kind, string value) =>
        (kind == "email" ? Email : Phone).Any(item => item.Value == value);
}
record SessionDevice(string DeviceId, string Name, DateTimeOffset CreatedAt, DateTimeOffset ExpiresAt);
record SessionList(string CurrentDeviceId, SessionDevice[] Items);
record RegionPreference(bool Enabled, string? Region);
record UserReport(string Id, string TargetType, string TargetId, string Reason, string State, DateTimeOffset CreatedAt);
record Relationship(string PeerId, bool BlockedByMe, bool Friend);
record ContactPresence(string UserId, bool Online);

sealed partial class Client
{
    public async Task<PublicProfile> Profile(Dictionary<string, string>? updates = null)
    {
        var response = updates is { Count: > 0 }
            ? await Call<PublicProfile>("me", updates, HttpMethod.Patch)
            : await Call<PublicProfile>("me");
        if (session is not { } active || response.Id != active.User.Id || response.Username != active.User.Username ||
            updates?.Any(pair => response.Fields.GetValueOrDefault(pair.Key) != pair.Value) == true)
            throw new GatewayError("PROFILE_CONFLICT");
        session = active with { User = active.User with { DisplayName = response.DisplayName } };
        return response;
    }

    public Task<ContactDetails> Details(string? kind = null, string? value = null, bool remove = false, string? previousValue = null) =>
        kind == null ? Call<ContactDetails>("me/profile-contact-details") :
        Call<ContactDetails>("me/profile-contact-details", previousValue != null
            ? new { kind, value, previousValue, operation = "replace" }
            : new { kind, value, operation = remove ? "remove" : "add" }, HttpMethod.Put);

    public Task<Instance> BindingPolicy() => ReadInstance();
    public Task<ContactBindings> Bindings() => Call<ContactBindings>("me/contact-bindings");

    public Task<VerificationRequest> StartBinding(string kind, string value) =>
        Call<VerificationRequest>("me/contact-bindings/challenges", new { kind, value });

    public Task<ContactBindings> VerifyBinding(string challengeId, string code) =>
        Call<ContactBindings>("me/contact-bindings/verify", new { challengeId, code });

    public async Task<bool> Privacy(bool invitations, bool? update = null)
    {
        var path = invitations ? "conversations/invitation-confirmation" : "me/profile-discovery";
        var key = invitations ? "enabled" : "allowed";
        var response = update.HasValue
            ? await Call<Dictionary<string, bool>>(path, new Dictionary<string, bool> { [key] = update.Value }, HttpMethod.Put)
            : await Call<Dictionary<string, bool>>(path);
        if (!response.TryGetValue(key, out var value) || update.HasValue && value != update)
            throw new GatewayError("INVALID_RESPONSE");
        return value;
    }

    public async Task<RegionPreference> Location(bool revoke = false, string? region = null, double? latitude = null, double? longitude = null)
    {
        object? body = null;
        if (region != null)
        {
            if (revoke || string.IsNullOrWhiteSpace(region) || latitude is not (>= -90 and <= 90) ||
                longitude is not (>= -180 and <= 180)) throw new GatewayError("INVALID_LOCATION");
            body = new { region, latitudeTenths = (int)Math.Round(latitude.Value * 10),
                         longitudeTenths = (int)Math.Round(longitude.Value * 10) };
        }
        var result = await Call<RegionPreference>("me/location", body,
            revoke ? HttpMethod.Delete : body == null ? HttpMethod.Get : HttpMethod.Put);
        if (result.Enabled && (revoke || string.IsNullOrWhiteSpace(result.Region)) ||
            region != null && (!result.Enabled || result.Region != region)) throw new GatewayError("INVALID_RESPONSE");
        return result;
    }

    public async Task<SessionList> Devices()
    {
        var result = await Call<SessionList>("auth/sessions");
        if (result.CurrentDeviceId != session?.DeviceId || result.Items?.Any(d => d.DeviceId == result.CurrentDeviceId) != true)
            throw new GatewayError("INVALID_RESPONSE");
        return result;
    }

    public async Task Revoke(string device)
    {
        if (string.Equals(device, session?.DeviceId, StringComparison.OrdinalIgnoreCase)) throw new GatewayError("CURRENT_DEVICE");
        var result = await Call<Dictionary<string, string>>("auth/sessions/" + Id(device), method: HttpMethod.Delete);
        if (result.GetValueOrDefault("status") != "revoked") throw new GatewayError("INVALID_RESPONSE");
    }

    public Task<Batch<UserReport>> Reports() => Call<Batch<UserReport>>("reports");

    public async Task<UserReport> Report(string peer, string reason, string requestId)
    {
        if (string.IsNullOrWhiteSpace(reason) || peer == Self?.Id) throw new GatewayError("INVALID_REPORT");
        var result = await Call<UserReport>("reports", new { targetType = "user", targetId = Id(peer), reason, requestId });
        if (result.TargetType != "user" || result.TargetId != peer) throw new GatewayError("INVALID_RESPONSE");
        return result;
    }

    public async Task<byte[]> AccountSummary()
    {
        var bytes = await Call<byte[]>("me/export");
        using var document = JsonDocument.Parse(bytes, new JsonDocumentOptions { AllowDuplicateProperties = false });
        var root = document.RootElement;
        if (root.GetProperty("user").GetProperty("id").GetString() != Self?.Id ||
            root.GetProperty("deploymentId").GetString() != server?.DeploymentId ||
            root.GetProperty("includesChatBodies").GetBoolean() || root.GetProperty("includesCredentials").GetBoolean())
            throw new GatewayError("INVALID_RESPONSE");
        return bytes;
    }

    public async Task<Relationship> ContactState(string peer)
    {
        var state = await Call<Relationship>($"contacts/{Id(peer)}/relationship");
        if (state.PeerId != peer) throw new GatewayError("INVALID_RESPONSE");
        return state;
    }

    public Task Block(string peer, bool blocked) =>
        Call<object>("blocks/" + Id(peer), method: blocked ? HttpMethod.Put : HttpMethod.Delete);

    public Task RemoveContact(string peer) => Call<object>("contacts/" + Id(peer), method: HttpMethod.Delete);

    public Task SetPresence(bool online) => Call<object>("me/presence", new { online }, HttpMethod.Patch);

    public Task<Batch<ContactPresence>> Presence(string[] userIds) =>
        Call<Batch<ContactPresence>>("contacts/presence", new { userIds });
}
