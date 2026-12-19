// Created by Jobs on 2026年12月19日，星期六.
using System.Security.Cryptography;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace JobsIM;

static class LoginTests
{
    public static void Offline(string xaml, Action<bool, string> check)
    {
        check(Regex.IsMatch(xaml, "<Expander x:Name=\"DebugConnection\"[^>]+Visibility=\"Collapsed\"[^>]+IsExpanded=\"False\"") &&
            xaml.Contains("x:Name=\"ConnectionPage\" Visibility=\"Collapsed\""), "debug and production connection controls start closed");
        check(xaml.Contains("PreviewMouseLeftButtonUp=\"OpenHistory\"") && xaml.Contains("PreviewKeyDown=\"UsernameKey\"") &&
            xaml.Contains("Click=\"RememberChanged\"") && xaml.Contains("Click=\"ChooseRecovery\""), "username history, opt-in and recovery controls wired");
        var id = Guid.NewGuid();
        const string url = "https://localhost:12345";
        byte[] ca = [1, 3, 5, 7];
        var receipt = JsonSerializer.SerializeToUtf8Bytes(new { url, deploymentId = id, protocolVersion = "1", caSha256 = Convert.ToHexString(SHA256.HashData(ca)) });
        var connection = LoginConnection.Import(receipt, ca);
        var scope = connection.Scope("1");
        check(connection.DeploymentId == id && connection.Authority!.SequenceEqual(ca) &&
            scope == (connection with { Url = url + "/" }).Scope("1"), "verified connection receipt and canonical origin");
        check(scope != connection.Scope("2") && scope != (connection with { DeploymentId = Guid.NewGuid() }).Scope("1") &&
            scope != (connection with { Authority = null }).Scope("1") && scope != (connection with { Url = "https://localhost:12346" }).Scope("1"),
            "credential scope isolates server, deployment, trust and restore epoch");
        try { LoginConnection.Import(receipt, [7]); throw new Exception("CA mismatch accepted"); }
        catch (InvalidDataException) { check(true, "different imported certificate rejected"); }
        using var candidate = new Client(url);
        try { _ = candidate.LoginScope; throw new Exception("unverified server"); }
        catch (GatewayError e) when (e.Code == "UNVERIFIED_SERVER") { check(true, "no login history before bootstrap"); }

        var user = new Person(Client.Nonce(), "testuser", "Display");
        var other = new Person(Client.Nonce(), "Other", "Display");
        var history = new LoginEntries();
        history.Record(scope, user, "temporary fixture");
        history.Record(scope, other, null);
        history = JsonSerializer.Deserialize<LoginEntries>(JsonSerializer.SerializeToUtf8Bytes(history))!;
        check(history.Accounts[0].Username == "Other" && history.Accounts[0].Password == null &&
            history.Accounts[1].Password != null, "latest successful sign-in first and only opted-in password filled");
        check(history.ForgetPassword(scope, "testuser") && history.Accounts.Count == 2 && history.Accounts.All(a => a.Password == null),
            "unchecking keeps the username and removes the saved password");
        history.Record(scope, user, "old");
        history.Record(scope, user with { Username = "renamed" }, null);
        history.Record(scope, user with { Id = Client.Nonce(), Username = "renamed" }, null);
        check(history.Accounts.Count == 2 && history.Accounts.All(a => a.Password == null), "renamed and reassigned usernames never inherit passwords");

        var alternate = connection with { Url = "https://localhost:12346", Authority = null };
        var second = alternate.Scope("1");
        check(scope != second && connection.HistoryKey("1") == alternate.HistoryKey("1") &&
            connection.HistoryKey("2") != connection.HistoryKey("1") &&
            (connection with { DeploymentId = Guid.NewGuid() }).HistoryKey("1") != connection.HistoryKey("1"),
            "deployment history is shared across origins but isolated by instance and restore epoch");
        history = new LoginEntries();
        history.Record(scope, user, "first");
        history.Record(second, user, "second");
        history.Record(second, other, "unrelated");
        history = JsonSerializer.Deserialize<LoginEntries>(JsonSerializer.SerializeToUtf8Bytes(history))!;
        check(history.ForScope(scope).Single().Password == "first" &&
            history.ForScope(second).Single(a => a.UserId == user.Id).Password == "second",
            "same account never borrows a password from another origin");
        check(history.ForgetPassword(scope, user.Username) && history.ForScope(scope).Single().Password == null &&
            history.ForScope(second).All(a => a.Password != null), "explicit opt-out targets only the selected account and origin");
        history.Record(scope, user, "first");
        check(history.Invalidate(user.Username) && history.Accounts.Count == 3 &&
            history.Accounts.All(a => a.UserId == user.Id ? a.Password == null : a.Password == "unrelated"),
            "recovery invalidates matching passwords on every origin and keeps unrelated accounts");
        history.Record(scope, user with { Username = "renamed" }, "first");
        history.Record(second, user, "second");
        check(history.Invalidate("renamed", user.Id) &&
            history.Accounts.All(a => a.UserId == user.Id ? a.Password == null : a.Password == "unrelated"),
            "password change matches account ID across renamed accounts and trusted origins");
    }

    public static async Task Account(string url, string certificate, Action<bool, string> check)
    {
        if (!Client.ParseOrigin(url).IsLoopback) throw new InvalidOperationException("Isolated loopback only");
        var ca = LoginConnection.ReadCA(certificate);
        using var owner = new Client(url, authority: ca);
        var info = await owner.Bootstrap();
        if (info.RegistrationPasswordMinimum != 4) throw new InvalidOperationException("Local registration fixture required");
        string username = "win_s_" + Client.Nonce()[..8];
        string old = "fixture_" + Client.Nonce(), next = "changed_" + Client.Nonce();
        await owner.Authenticate(true, username, old, "", Client.Nonce());
        var original = owner.NewAccountTicket(false);
        var change = await owner.AccountRequest(original, old, next, "", true);
        check(change.Status == "changed", "password change accepted");
        using var anonymous = new Client(url, authority: ca, deployment: owner.VerifiedConnection.DeploymentId);
        await anonymous.Bootstrap();
        check((await anonymous.AccountRequest(original, old, next, "", false)).Status == "changed", "original password request verified after sign-out");
        using var updated = new Client(url, authority: ca);
        await updated.Authenticate(false, username, next, "", Client.Nonce());
        try { await updated.AccountRequest(original, old, next, "", true); throw new Exception("new session borrowed"); }
        catch (GatewayError e) when (e.Code == "ACCOUNT_CONTEXT_CHANGED") { check(true, "successor family cannot retry previous intent"); }
        var codes = await updated.GenerateRecoveryCodes(next, Client.Nonce());
        check(codes.Distinct().Count() == 10, "ten distinct single-use recovery codes");
        var deletion = await updated.AccountRequest(updated.NewAccountTicket(true), next, "", "", true);
        check(deletion.Cancellable, "temporary account deletion has a cancellation deadline");
        var receipt = JsonSerializer.Serialize(deletion);
        check(!receipt.Contains(next) && !receipt.Contains(codes[0]), "checkpoint excludes passwords and codes");
        deletion = JsonSerializer.Deserialize<AccountTicket>(receipt)!;
        var verified = await anonymous.DeletionRights(deletion, codes[0], "", true, false);
        check(verified.Status == "requested", "query via single-purpose recovery proof");
        var cancellation = verified.PrepareCancellation();
        check(cancellation.CancelRequestId == cancellation.PrepareCancellation().CancelRequestId, "cancellation request ID stable");
        var cancelled = await anonymous.DeletionRights(cancellation, next, "", false, true);
        check(cancelled.Status == "cancelled", "account deletion cancelled before deadline");
        using var restored = new Client(url, authority: ca);
        await restored.Authenticate(false, username, next, "", Client.Nonce());
        check(restored.Self?.Username == username, "explicit sign-in after cancellation");
        await restored.Logout();
    }

    public static async Task Recovery(string url, string certificate, Action<bool, string> check)
    {
        if (!Client.ParseOrigin(url).IsLoopback) throw new InvalidOperationException("Isolated loopback only");
        var ca = LoginConnection.ReadCA(certificate);
        using var owner = new Client(url, authority: ca);
        var info = await owner.Bootstrap();
        if (info.RegistrationPasswordMinimum != 4) throw new InvalidOperationException("Local registration fixture required");
        string username = "win_r_" + Client.Nonce()[..8];
        string old = "fixture_" + Client.Nonce(), next = "changed_" + Client.Nonce();
        await owner.Authenticate(true, username, old, "", Client.Nonce());
        string code = (await owner.GenerateRecoveryCodes(old, Client.Nonce()))[0];
        var deployed = owner.VerifiedConnection;
        using var client = new Client(url, authority: ca, deployment: deployed.DeploymentId);
        await client.Bootstrap();
        check(client.LoginScope == owner.LoginScope, "second connection verified the same instance");
        try { await client.Recover(username, code, "tiny", false, Client.Nonce()); throw new Exception("short password accepted"); }
        catch (GatewayError e) when (e.Code == "INVALID_PASSWORD") { check(true, "strong recovery policy even on debug servers"); }
        string request = Client.Nonce();
        await client.Recover(username, code, next, false, request);
        await client.Recover(username, code, next, false, request);
        check(client.Self == null, "recovery and idempotent retry do not sign in");
        try { await client.Recover(username, code, next, false, Client.Nonce()); throw new Exception("recovery code reused"); }
        catch (GatewayError e) when (e.Code == "RECOVERY_REJECTED") { check(true, "recovery code cannot be reused"); }
        try { await client.Authenticate(false, username, old, "", Client.Nonce()); throw new Exception("old password accepted"); }
        catch (GatewayError e) when (e.Status == 401) { check(true, "previous password no longer accepted"); }
        await client.Authenticate(false, username, next, "", Client.Nonce());
        check(client.Self?.Username == username, "explicit sign-in with new password");
        await client.Logout();
    }
}
