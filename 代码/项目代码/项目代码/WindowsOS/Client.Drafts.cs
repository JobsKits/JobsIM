// Created by Jobs on 2026年12月19日，星期六.
using System.Net.Http;

namespace JobsIM;

record DraftRecovery(string OperationId, string OwnedText);
record CloudDraft(string ConversationId, string UserId, string SourceContextId, string RevisionEpoch, string Version,
    string? OwnedText, string ReplyState, string? DraftAdmission, bool Writable, string? PendingOperationId, DraftRecovery? Recovery);

record DraftRequest(string Method, Dictionary<string, string> Body)
{
    public override string ToString() => "JobsIM draft operation";
}

sealed partial class Client
{
    record DraftStatus(string Status, bool Current);

    public bool HasDrafts => server?.Features.GetValueOrDefault("cloud_drafts") == true;

    public async Task<CloudDraft> Draft(string room)
    {
        if (!HasDrafts) throw new GatewayError("DRAFT_DISABLED");
        var draft = await Call<CloudDraft>($"conversations/{Id(room)}/draft");
        if (session == null || draft.UserId != Self?.Id || draft.ConversationId != room ||
            draft.RevisionEpoch != session.RestoreEpoch || string.IsNullOrEmpty(draft.SourceContextId) ||
            draft.SourceContextId != session.SourceContextId || !ulong.TryParse(draft.Version, out _))
            throw new GatewayError("INVALID_RESPONSE");
        return draft;
    }

    public async Task<DraftRequest> PrepareDraft(CloudDraft expected, string? text)
    {
        var draft = await Draft(expected.ConversationId);
        if (draft.UserId != expected.UserId || draft.RevisionEpoch != expected.RevisionEpoch ||
            draft.Version != expected.Version || draft.PendingOperationId != null || string.IsNullOrEmpty(draft.DraftAdmission) ||
            text != null && (!draft.Writable || draft.ReplyState != "none")) throw new GatewayError("DRAFT_VERSION_CONFLICT");
        var original = new Dictionary<string, string>
        {
            ["requestId"] = Nonce(), ["revisionEpoch"] = draft.RevisionEpoch,
            ["expectedVersion"] = draft.Version, ["draftAdmission"] = draft.DraftAdmission
        };
        if (text != null) { ValidateText(text); original["ownedText"] = text; }
        return new(text == null ? "DELETE" : "PUT", original);
    }

    public async Task FinishDraft(string room, DraftRequest original, bool retry)
    {
        var path = $"conversations/{Id(room)}/draft";
        DraftStatus? status = null;
        if (retry)
        {
            try { status = await Call<DraftStatus>(path + "-results", original); }
            catch (GatewayError error) when (error.Code == "DRAFT_OPERATION_NOT_FOUND") { }
        }
        if (status == null || status.Status == "prepared")
            status = await Call<DraftStatus>(path, original.Body, original.Method == "PUT" ? HttpMethod.Put : HttpMethod.Delete);
        if (status.Status == "retired" || status.Status == "applied" && !status.Current)
            throw new GatewayError("DRAFT_OPERATION_RETIRED");
        if (status.Status != "applied") throw new GatewayError("DRAFT_OPERATION_PENDING");
    }
}
