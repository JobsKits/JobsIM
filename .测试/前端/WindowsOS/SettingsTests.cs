// Created by Jobs on 2026年12月19日，星期六.
using JobsIM;

static class SettingsTests
{
    public static async Task Run(string url, string ca, Action<bool, string> check)
    {
        if (!Client.ParseOrigin(url).IsLoopback) throw new InvalidOperationException("Isolated loopback only");
        using var a = new Client(url, ca);
        using var b = new Client(url, ca);
        using var other = new Client(url, ca);
        if ((await a.Bootstrap()).RegistrationPasswordMinimum != 4) throw new InvalidOperationException("Local test instance required");
        var suffix = Client.Nonce()[..8];
        var password = "test_" + Client.Nonce();
        await a.Authenticate(true, "prefs_" + suffix, password, "", Client.Nonce());
        await b.Authenticate(true, "friend_" + suffix, password, "", Client.Nonce());
        await other.Authenticate(false, a.Self!.Username, password, "", Client.Nonce());
        var original = await a.Profile();
        await a.Profile(new() { ["displayName"] = "临时账号", ["signature"] = "确认资料", ["address"] = "杭州", ["birthday"] = "2000-01-01" });
        var changed = await a.Profile();
        check(changed.Id == original.Id && changed.DisplayName == "临时账号" && changed.Signature == "确认资料" &&
            changed.Address == "杭州" && changed.Birthday == "2000-01-01", "profile roundtrip");
        var email = suffix + "@example.com";
        check((await a.Details("email", email)).Emails.Contains(email) &&
            !(await a.Details("email", email, true)).Emails.Contains(email), "email add and remove");
        foreach (bool invitations in new[] { true, false })
        {
            var old = await a.Privacy(invitations);
            await a.Privacy(invitations, !old);
            check(await a.Privacy(invitations) != old, invitations ? "invite confirmation" : "username discovery");
            await a.Privacy(invitations, old);
        }
        await a.Location(region: "杭州市", latitude: 30.27, longitude: 120.16);
        check((await a.Location()).Region == "杭州市" && !(await a.Location(true)).Enabled, "region share and clear");
        var devices = await a.Devices();
        try { await a.Revoke(devices.CurrentDeviceId); throw new Exception("revoked self"); }
        catch (GatewayError e) when (e.Code == "CURRENT_DEVICE") { check(true, "self revocation rejected"); }
        await a.Revoke((await other.Devices()).CurrentDeviceId);
        check((await a.Devices()).Items.Length == 1, "second device revoked");
        var peer = b.Self!.Id;
        await b.Invite(a.Self.Id);
        await a.Answer((await a.Contacts()).Requests!.Single(r => r.RequesterId == peer).Id, true);
        await b.SetPresence(true);
        check((await a.Presence([peer])).Items!.Single().Online, "contact online");
        await b.SetPresence(false);
        check(!(await a.Presence([peer])).Items!.Single().Online, "contact offline");
        var reportId = Client.Nonce();
        var report = await a.Report(peer, "测试举报", reportId);
        check((await a.Report(peer, "测试举报", reportId)).Id == report.Id &&
            (await a.Reports()).Items!.Single().Id == report.Id && (await b.Reports()).Items?.Length is null or 0, "report scope and retry");
        check((await a.AccountSummary()).Length > 0, "verified account summary");
        if (a.HasDrafts)
        {
            var room = (await a.Create([peer], null, Client.Nonce())).Id;
            var draft = await a.Draft(room);
            var save = await a.PrepareDraft(draft, "云草稿");
            await a.FinishDraft(room, save, false);
            await a.FinishDraft(room, save, true);
            check((await a.Draft(room)).OwnedText == "云草稿", "cloud draft and original request");
            try { await a.PrepareDraft(draft, "stale"); throw new Exception("accepted stale draft"); }
            catch (GatewayError e) when (e.Code == "DRAFT_VERSION_CONFLICT") { check(true, "stale draft rejected"); }
            await a.FinishDraft(room, await a.PrepareDraft(await a.Draft(room), null), false);
            check(string.IsNullOrEmpty((await a.Draft(room)).OwnedText), "draft removed");
        }
        await a.Block(peer, true);
        check((await a.ContactState(peer)).BlockedByMe && (await a.Presence([peer])).Items?.Length is null or 0, "block hides presence");
        await a.Block(peer, false);
        check(!(await a.ContactState(peer)).BlockedByMe, "unblock");
        await a.RemoveContact(peer);
        check(!(await a.ContactState(peer)).Friend, "remove contact");
        await a.Logout();
        await b.Logout();
    }
}
