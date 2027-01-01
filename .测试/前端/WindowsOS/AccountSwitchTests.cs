// Created by Jobs on 2026年12月19日，星期六.
using System.Net.Http.Json;
using System.Xml.Linq;

namespace JobsIM;

// 只编入测试工程。按需延迟本人接口，确保响应到达前不会打开旧工作区。
sealed partial class Client
{
    internal Client(HttpMessageHandler testTransport)
    {
        http = new HttpClient(testTransport) { BaseAddress = new Uri("https://localhost") };
    }
}

static class AccountSwitchTests
{
    sealed class ReturnTransport : HttpMessageHandler
    {
        readonly Instance instance = new(Client.Nonce(), "1", "1", 4, new(), "test");
        readonly Person user = new(Client.Nonce(), "alice", "Alice");
        public bool Offline { get; set; }
        public TaskCompletionSource? HoldProfile { get; set; }
        public TaskCompletionSource Requested { get; } = new(TaskCreationOptions.RunContinuationsAsynchronously);

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken token)
        {
            if (Offline) throw new HttpRequestException();
            switch (request.RequestUri?.AbsolutePath)
            {
                case "/api/bootstrap" when request.Headers.Authorization == null:
                    return new() { Content = JsonContent.Create(instance) };
                case "/api/auth/login":
                    return new() { Content = JsonContent.Create(new Session(Client.Nonce(), user, Client.Nonce(),
                        Client.Nonce(), "1", Client.Nonce(), "1")) };
                case "/api/me" when request.Headers.Authorization != null:
                    if (HoldProfile != null)
                    {
                        Requested.TrySetResult();
                        await HoldProfile.Task.WaitAsync(token);
                    }
                    return new() { Content = JsonContent.Create(user) };
                default: throw new InvalidOperationException("unexpected test request");
            }
        }
    }

    public static async Task Offline(string xaml, Action<bool, string> check)
    {
        var tree = XDocument.Parse(xaml);
        XNamespace x = "http://schemas.microsoft.com/winfx/2006/xaml";
        XElement Element(string name) => tree.Descendants().Single(node => (string?)node.Attribute(x + "Name") == name);
        var popup = Element("SwitchPopup");
        check((string?)Element("SwitchAccounts").Attribute("Click") == "OpenAccountMenu" &&
            (string?)popup.Attribute("StaysOpen") == "False", "account switcher is a dismissible header menu");
        check(Element("SwitchRows").IsBefore(Element("AddOtherAccount")) &&
            (string?)Element("AddOtherAccount").Attribute("Click") == "BeginAddAccount" &&
            Element("AddOtherAccount").Ancestors().Contains(popup), "add account follows the scoped account list");
        check((string?)Element("ReturnApplication").Attribute("Visibility") == "Collapsed" &&
            (string?)Element("ReturnApplication").Attribute("Click") == "CancelAddAccount" &&
            Element("SubmitLogin").ElementsAfterSelf().First() == Element("ReturnApplication"),
            "return to app hidden at initial sign-in and below submit");
        using var accounts = new DesktopAccounts();
        try { await accounts.CancelAdd(); throw new Exception("missing origin accepted"); }
        catch (GatewayError error) when (error.SessionEnded) { }
        check(accounts.Current == null && accounts.ReturnTo == null && !accounts.Choices.Any() && !accounts.HasUnsent,
            "starting the app never activates a remembered account");
        using var client = new Client("https://localhost");
        try { _ = new DesktopAccount(client); throw new Exception("unauthenticated client accepted"); }
        catch (GatewayError e) when (e.Code == "INVALID_SESSION") { check(true, "no account slot without a signed-in user"); }

        var transport = new ReturnTransport();
        using var local = new Client(transport);
        await local.Authenticate(false, "alice", Client.Nonce(), "", Client.Nonce());
        var source = new DesktopAccount(local);
        accounts.SignIn(source);
        accounts.BeginAdd();
        transport.Offline = true;
        try { await accounts.CancelAdd(); throw new Exception("unverified return accepted offline"); }
        catch (HttpRequestException)
        { check(accounts.Current == null && accounts.ReturnTo == source, "network failure preserves return without exposing the workspace"); }
        transport.Offline = false;
        await accounts.CancelAdd();
        check(accounts.Current == source && accounts.ReturnTo == null, "verified return after network recovery");

        accounts.BeginAdd();
        transport.HoldProfile = new(TaskCreationOptions.RunContinuationsAsynchronously);
        var delayed = accounts.CancelAdd();
        await transport.Requested.Task.WaitAsync(TimeSpan.FromSeconds(3));
        check(accounts.Current == null && accounts.ReturnTo == source, "workspace remains hidden while profile verification is pending");
        accounts.SignOut();
        transport.HoldProfile.SetResult();
        try { await delayed; throw new Exception("late profile activated an obsolete workspace"); }
        catch (OperationCanceledException)
        { check(accounts.Current == null && accounts.ReturnTo == null, "late verification cannot reactivate the previous account"); }
    }

    public static async Task Run(string url, string ca, Action<bool, string> check)
    {
        if (!Client.ParseOrigin(url).IsLoopback) throw new InvalidOperationException("Isolated loopback only");
        using var accounts = new DesktopAccounts();
        using var first = new Client(url, ca);
        using var second = new Client(url, ca);
        using var duplicate = new Client(url, ca);
        if ((await first.Bootstrap()).RegistrationPasswordMinimum != 4) throw new InvalidOperationException("Local test instance required");
        var suffix = Client.Nonce()[..8];
        string userA = "switch_a_" + suffix, userB = "switch_b_" + suffix;
        var secret = "local_" + Client.Nonce();
        await first.Authenticate(true, userA, secret, "", Client.Nonce());
        var a = new DesktopAccount(first);
        accounts.SignIn(a);
        check(accounts.Choices.Single() == a && accounts.Current == a, "first authenticated workspace active");
        accounts.BeginAdd();
        check(accounts.ReturnTo == a && accounts.Current == null, "old workspace retained during add");
        try { accounts.CheckLogin(a.Scope, userA); throw new Exception("duplicate allowed"); }
        catch (GatewayError error) when (error.Code == "ACCOUNT_ALREADY_ACTIVE")
        { check(true, "duplicate username rejected before creating another session"); }
        try { accounts.CheckLogin(Client.Nonce(), userB); throw new Exception("foreign scope allowed"); }
        catch (GatewayError error) when (error.Code == "DEPLOYMENT_CHANGED")
        { check(true, "foreign trust, deployment or restore generation rejected"); }
        try { await second.Authenticate(false, userB, secret, "", Client.Nonce()); throw new Exception("unknown account signed in"); }
        catch (GatewayError error) when (error.Status == 401)
        { check(accounts.ReturnTo == a && second.Self == null, "failed sign-in leaves original workspace intact"); }
        await accounts.CancelAdd();
        check(accounts.Current == a && accounts.ReturnTo == null && (await first.Profile()).Id == a.UserId,
            "cancel returns to original account without another sign-in");

        accounts.BeginAdd();
        await second.Authenticate(true, userB, secret, "", Client.Nonce());
        var b = new DesktopAccount(second);
        accounts.SignIn(b);
        check(accounts.Current == b && accounts.Choices.Count() == 2 && accounts.ReturnTo == null,
            "registration activates a second account");
        try { await first.VerifyAccount(Client.Nonce(), a.UserId); throw new Exception("foreign deployment accepted"); }
        catch (GatewayError error) when (error.Code == "DEPLOYMENT_CHANGED")
        { check(accounts.Current == b && accounts.Choices.Count() == 2, "failed deployment check preserves both accounts"); }
        await second.Invite(a.UserId);
        await first.Answer((await first.Contacts()).Requests!.Single(item => item.RequesterId == b.UserId).Id, true);
        var roomA = await first.Create([b.UserId], null, Client.Nonce());
        var roomB = await second.GetRoom(roomA.Id);
        var pending = first.Draft(roomA, "A pending");
        a.SelectedRoom = b.SelectedRoom = roomA.Id;
        a.Threads[roomA.Id] = new(roomA) { Draft = "A", Pending = pending };
        b.Threads[roomB.Id] = new(roomB) { Draft = "B", Verified = true };
        var version = accounts.Version;
        await accounts.Switch(a);
        check(accounts.Current == a && accounts.Current.Threads[roomA.Id].Draft == "A" && !b.Threads[roomB.Id].Verified &&
            accounts.HasUnsent, "same room ID has independent drafts and hidden account loses verified state");
        try { await second.Send(pending, true); throw new Exception("foreign send accepted"); }
        catch (GatewayError error) when (error.Code == "SESSION_CHANGED") { check(true, "another family cannot replay pending intent"); }
        await first.SetPresence(true);
        await first.SetPresence(false);
        await accounts.Switch(b);
        check(accounts.Current == b && accounts.Version != version && b.Threads[roomB.Id].Draft == "B" &&
            b.Threads[roomB.Id].Pending == null && a.Threads[roomA.Id].Pending == pending,
            "round-trip invalidates old callbacks and keeps the pending intent on its original account");
        check(!(await second.Presence([a.UserId])).Items!.Single().Online, "paused account not shown online");
        await duplicate.Authenticate(false, userA, secret, "", Client.Nonce());
        await duplicate.Revoke((await first.Devices()).CurrentDeviceId);
        try { await accounts.Switch(a); throw new Exception("revoked device activated"); }
        catch (GatewayError error) when (error.SessionEnded)
        {
            check(accounts.Current == b && accounts.Choices.Single() == b && (await second.Profile()).Id == b.UserId,
                "target revocation leaves source signed in");
        }
        accounts.BeginAdd();
        var replacement = new DesktopAccount(duplicate);
        accounts.SignIn(replacement);
        accounts.Hide(b);
        check(accounts.Current == replacement && accounts.Choices.Single() == replacement &&
            (await second.Profile()).Id == b.UserId && b.Threads[roomB.Id].Draft == "B",
            "hiding a noncurrent entry neither signs it out nor clears its draft");
        accounts.Hide(replacement);
        check(accounts.Choices.Single() == replacement, "current account cannot be hidden");
        var signedOut = accounts.SignOut();
        await signedOut!.Connection.Logout();
        check(accounts.Current == null && accounts.ReturnTo == null && accounts.HasUnsent &&
            (await second.Profile()).Id == b.UserId, "logout returns to sign-in and neither enters nor clears other accounts");
        using var reentry = new Client(url, ca);
        await reentry.Authenticate(false, userA, secret, "", Client.Nonce());
        accounts.SignIn(new DesktopAccount(reentry));
        accounts.BeginAdd();
        using var otherDevice = new Client(url, ca);
        await otherDevice.Authenticate(false, userA, secret, "", Client.Nonce());
        await otherDevice.Revoke((await reentry.Devices()).CurrentDeviceId);
        check(reentry.Self?.Id == a.UserId && accounts.ReturnTo?.Connection == reentry,
            "remote revocation leaves stale local identity while adding an account");
        try { await accounts.CancelAdd(); throw new Exception("returned to revoked source"); }
        catch (GatewayError error) when (error.SessionEnded)
        { check(accounts.Current == null && accounts.ReturnTo == null && (await second.Profile()).Id == b.UserId,
            "revoked source removed before activating cached workspace without disturbing another account"); }
        await otherDevice.Logout();
        await second.Logout();
    }
}
