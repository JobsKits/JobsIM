// Created by Jobs on 2026年12月19日，星期六.
using System.IO;
using System.Text.Json;
using System.Windows;
using Microsoft.Win32;

namespace JobsIM;

public partial class MainWindow
{
    void SaveJson(string file, byte[] bytes)
    {
        var picker = new SaveFileDialog { Filter = "JSON (*.json)|*.json", FileName = file, AddExtension = true };
        var live = client;
        if (picker.ShowDialog(this) != true || live == null || live != client) return;
        string temporary = picker.FileName + "." + Client.Nonce() + ".tmp";
        try
        {
            File.WriteAllBytes(temporary, bytes);
            File.Move(temporary, picker.FileName, true);
            Result("done");
        }
        finally { File.Delete(temporary); }
    }

    async Task DataTools(Client live, int revision)
    {
        Command(P("summary") + "  ·  JSON", async () =>
        {
            var data = await live.AccountSummary();
            if (Active(live, revision)) SaveJson("JobsIM-account.json", data);
        });
        Command(P("backup") + "  ·  JSON", () =>
        {
            var visible = threads.Values.Where(t => t.Verified).SelectMany(t => t.Lines.Values)
                .Where(line => !line.Deleted && !line.ContentUnavailable).OrderBy(line => line.CreatedAt)
                .Select(line => new { line.Id, line.ConversationId, line.SenderId, line.Type, line.Text, line.CreatedAt });
            SaveJson("JobsIM-history.json", JsonSerializer.SerializeToUtf8Bytes(visible, JsonSerializerOptions.Web));
            return Task.CompletedTask;
        });
        Note(P("loadedHistory"));
        ExportTools(live);
        if (!live.HasDrafts || current is not { Verified: true } state) return;
        string room = state.Room.Id;
        Note(P("cloudDraft") + "  ·  " + Label(state.Room), true);
        Note(P("cloudDraftHelp"));
        string key = PreferenceKey(live) + "-draft-" + Guid.Parse(room).ToString("N");
        // 已提交但响应未知的草稿要用原请求核对，不能自动换成当前版本覆盖。
        async Task Submit(DraftRequest original, bool retry)
        {
            if (!retry) WindowsVault.Write(key, original);
            try { await live.FinishDraft(room, original, retry); }
            catch (GatewayError error) when (error.Code is "DRAFT_VERSION_CONFLICT" or "DRAFT_ADMISSION_CHANGED" or "DRAFT_OPERATION_RETIRED")
            {
                WindowsVault.Delete(key);
                throw;
            }
            WindowsVault.Delete(key);
            if (Active(live, revision)) { ReloadSection(); Result("done"); }
        }
        if (WindowsVault.Read<DraftRequest>(key) is { } pending)
        {
            Command(T("Retry"), () => Submit(pending, true));
            return;
        }
        var draft = await live.Draft(room);
        if (!Active(live, revision)) return;
        bool StillSelected() => current == state && current.Verified && Active(live, revision);
        void LoadText(string text)
        {
            if (!StillSelected() || (state.Draft.Length > 0 && !Confirm(P("draftConflict") + " · " + P("overwriteDraft")))) return;
            if (!StillSelected()) return;
            Composer.Text = state.Draft = text;
            LeaveSettings(this, new RoutedEventArgs());
            Composer.CaretIndex = text.Length;
            Composer.Focus();
        }
        Note(string.IsNullOrEmpty(draft.OwnedText) ? P("empty") : draft.OwnedText);
        if (draft.OwnedText is { Length: > 0 } owned)
            Command(P("loadCloudDraft"), () => { LoadText(owned); return Task.CompletedTask; });
        if (draft.Recovery is { } recovery)
            Command(P("recoverCloudDraft"), () => { LoadText(recovery.OwnedText); return Task.CompletedTask; });
        if (draft.PendingOperationId != null || string.IsNullOrWhiteSpace(draft.DraftAdmission)) return;
        async Task Change(string? text)
        {
            if (!StillSelected() || !Confirm(text == null ? P("clearCloudDraft") : P("saveCloudDraft"))) return;
            if (WindowsVault.Read<DraftRequest>(key) != null) { ReloadSection(); return; }
            var original = await live.PrepareDraft(draft, text);
            if (!StillSelected()) return;
            await Submit(original, false);
        }
        if (draft.Writable && draft.ReplyState == "none" && state.Draft.Length > 0)
            Command(P("saveCloudDraft"), () => Change(state.Draft));
        if (draft.OwnedText != null || draft.ReplyState != "none")
            Command(P("clearCloudDraft"), () => Change(null));
    }
}
