// Created by Jobs on 2026年12月19日，星期六.
using System.Globalization;
using System.Text.Json.Serialization;

namespace JobsIM;

// 只保留原单身份与服务端状态。核对和重试时由本人重新输入证明。
sealed record AccountTicket(string Scope, string RequestId, string UserId, string Username, string DeviceId,
    string FamilyId, string RestoreEpoch, bool Deletion, string Status = "unknown", string? DeletionId = null,
    string? RequestVersion = null, DateTimeOffset? CancelUntil = null, string? CancelRequestId = null)
{
    [JsonIgnore]
    public bool Final => Status is "changed" or "retired" or "completed" or "cancelled";

    [JsonIgnore]
    public bool Cancellable => Status == "requested" && CancelUntil > DateTimeOffset.UtcNow;

    public AccountTicket PrepareCancellation()
    {
        if (!Cancellable) throw new GatewayError("DELETION_CANCEL_CLOSED");
        return this with { CancelRequestId = CancelRequestId ?? Client.Nonce() };
    }
}

sealed partial class Client
{
    sealed record RecoveryBatch(string[] Codes, string BatchId)
    {
        public override string ToString() => "JobsIM recovery batch";
    }

    sealed record AccountReply(string RequestId, string Status, string RestoreEpoch, bool? RequiresNewLogin,
        string? DeletionId, string? RequestVersion, DateTimeOffset? CancelUntil, string? CancelRequestId,
        string? CredentialGeneration, string? SecurityVersion, bool? Current);

    sealed record RightsProof(string Proof, string DeletionId, string RequestVersion,
        string Purpose, DateTimeOffset ExpiresAt, string RestoreEpoch)
    {
        public override string ToString() => "JobsIM account verification";
    }

    public async Task<string[]> GenerateRecoveryCodes(string password, string requestId)
    {
        var result = await Call<RecoveryBatch>("auth/recovery-codes", new { password, requestId });
        if (!Guid.TryParse(result.BatchId, out _) || result.Codes == null || result.Codes.Length == 0 ||
            result.Codes.Any(string.IsNullOrWhiteSpace)) throw new GatewayError("CODES_UNAVAILABLE");
        return result.Codes;
    }

    public AccountTicket NewAccountTicket(bool deletion)
    {
        var owner = session ?? throw new GatewayError("SIGNED_OUT", 401);
        if (server?.Features.GetValueOrDefault(deletion ? "own_account_deletion" : "own_password_change") != true)
            throw new GatewayError("ACCOUNT_FEATURE_UNAVAILABLE");
        return new(LoginScope, Nonce(), owner.User.Id, owner.User.Username, owner.DeviceId, owner.FamilyId,
            owner.RestoreEpoch, deletion);
    }

    public bool OwnsTicket(AccountTicket ticket) =>
        session is { } owner && LoginScope == ticket.Scope && owner.User.Id == ticket.UserId &&
        owner.User.Username == ticket.Username && owner.DeviceId == ticket.DeviceId &&
        owner.FamilyId == ticket.FamilyId && owner.RestoreEpoch == ticket.RestoreEpoch;

    static bool Positive(string? value) => ulong.TryParse(value, NumberStyles.None, CultureInfo.InvariantCulture, out var n) && n > 0;

    static AccountTicket AcceptAccountReply(AccountTicket original, AccountReply reply)
    {
        if (reply.RequestId != original.RequestId || reply.RestoreEpoch != original.RestoreEpoch ||
            original.Final && reply.Status != original.Status || reply.RequiresNewLogin == null)
            throw new GatewayError("ACCOUNT_RESULT_UNKNOWN");
        if (!original.Deletion)
        {
            if (reply.Status is not ("changed" or "retired" or "pending") || !Positive(reply.SecurityVersion) ||
                !Positive(reply.CredentialGeneration) || reply.Current == null ||
                reply.Status == "changed" && reply.RequiresNewLogin != true || reply.Current == true && reply.Status != "changed")
                throw new GatewayError("ACCOUNT_RESULT_UNKNOWN");
            return original with { Status = reply.Status };
        }
        if (reply.Status is not ("pending" or "requested" or "cancel_pending" or "processing" or "cancelled" or "completed" or "retired") ||
            !Guid.TryParseExact(reply.DeletionId, "D", out _) || reply.RequiresNewLogin != true || !Positive(reply.RequestVersion) ||
            original.DeletionId != null && original.DeletionId != reply.DeletionId ||
            original.RequestVersion != null && ulong.Parse(reply.RequestVersion!) < ulong.Parse(original.RequestVersion) ||
            original.CancelRequestId != null && !string.IsNullOrEmpty(reply.CancelRequestId) && reply.CancelRequestId != original.CancelRequestId)
            throw new GatewayError("ACCOUNT_RESULT_UNKNOWN");
        return original with
        {
            Status = reply.Status, DeletionId = reply.DeletionId, RequestVersion = reply.RequestVersion,
            CancelUntil = reply.CancelUntil,
            CancelRequestId = string.IsNullOrEmpty(reply.CancelRequestId) ? original.CancelRequestId : reply.CancelRequestId
        };
    }

    public async Task<AccountTicket> AccountRequest(AccountTicket ticket, string password, string newPassword, string otp, bool submit)
    {
        if (ticket.Scope != LoginScope || session != null && !OwnsTicket(ticket))
            throw new GatewayError("ACCOUNT_CONTEXT_CHANGED");
        if (string.IsNullOrEmpty(password) || !ticket.Deletion && newPassword.Normalize().EnumerateRunes().Count() is < 15 or > 128)
            throw new GatewayError("INVALID_PASSWORD");
        object Body(string code) => ticket.Deletion
            ? new { ticket.RequestId, ticket.Username, ticket.DeviceId, ticket.RestoreEpoch, password, otp = code }
            : new { ticket.RequestId, ticket.Username, ticket.DeviceId, ticket.RestoreEpoch, currentPassword = password, newPassword, otp = code };
        var check = ticket.Deletion ? "auth/deletion-results" : "auth/password-change-results";
        var path = ticket.Deletion ? "auth/deletion-requests" : "auth/password-change";
        // 先查原单。只允许原设备原会话首次创建，服务端已受理的请求按同一原单匿名续跑。
        try
        {
            var known = AcceptAccountReply(ticket, await Request<AccountReply>(check, Body(""), null));
            if (!submit || known.Status != "pending") return known;
            return AcceptAccountReply(known, await Request<AccountReply>(path, Body(""), null));
        }
        catch (GatewayError error) when (error.Status == 404 &&
            error.Code == (ticket.Deletion ? "ACCOUNT_DELETION_NOT_FOUND" : "PASSWORD_CHANGE_OPERATION_NOT_FOUND"))
        {
            if (!submit || ticket.Status != "unknown" || !OwnsTicket(ticket)) throw;
        }
        return AcceptAccountReply(ticket, await Call<AccountReply>(path, Body(otp)));
    }

    public async Task<AccountTicket> DeletionRights(AccountTicket ticket, string secret, string otp, bool recoveryCode, bool cancel)
    {
        if (ticket.Scope != LoginScope || !ticket.Deletion || ticket.DeletionId == null || !Positive(ticket.RequestVersion) ||
            session != null && !OwnsTicket(ticket) || cancel && (!ticket.Cancellable || ticket.CancelRequestId == null))
            throw new GatewayError("DELETION_CHECK_REQUIRED");
        var purpose = cancel ? "cancel" : "query";
        var credentials = new Dictionary<string, string>
        {
            ["username"] = ticket.Username, ["deletionId"] = ticket.DeletionId,
            ["requestVersion"] = ticket.RequestVersion!, ["purpose"] = purpose,
            [recoveryCode ? "recoveryCode" : "password"] = secret
        };
        if (!recoveryCode && otp != "") credentials["otp"] = otp;
        var proof = await Request<RightsProof>("auth/data-rights/proofs", credentials, null);
        if (proof.DeletionId != ticket.DeletionId || proof.Purpose != purpose || proof.RestoreEpoch != ticket.RestoreEpoch ||
            !Positive(proof.RequestVersion) || cancel && proof.RequestVersion != ticket.RequestVersion ||
            proof.Proof == null || proof.Proof.Length is < 32 or > 128 ||
            proof.ExpiresAt <= DateTimeOffset.UtcNow || proof.ExpiresAt > DateTimeOffset.UtcNow.AddSeconds(330))
            throw new GatewayError("INVALID_ACCOUNT_PROOF");
        object body = cancel ? new { proof.Proof, requestId = ticket.CancelRequestId } : new { proof.Proof };
        var reply = await Request<AccountReply>("auth/data-rights/" + purpose, body, null);
        if (cancel && (reply.CancelRequestId != ticket.CancelRequestId || reply.Status is not ("cancel_pending" or "cancelled")))
            throw new GatewayError("ACCOUNT_RESULT_UNKNOWN");
        return AcceptAccountReply(ticket, reply);
    }
}
