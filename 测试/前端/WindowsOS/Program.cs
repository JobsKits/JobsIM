// Created by Jobs on 2026年12月18日，星期五.
using JobsIM;
using System.Globalization;
using System.Reflection;
using System.Text.Json;
using System.Text.RegularExpressions;

static void Check(bool ok, string label)
{
    if (!ok) throw new Exception(label);
    Console.WriteLine("PASS " + label);
}

foreach (var bad in new[] { "http://host", "https://key@host", "https://host/x", "https://host?q", "https://host#x", "https://host/../" })
{
    try { Client.ParseOrigin(bad); throw new Exception("Unsafe origin"); }
    catch (GatewayError) { }
}
Check(Client.ParseOrigin("https://localhost:8443/").Port == 8443, "strict HTTPS origins");
Check(Words.All.All(row => row.Length == 11 && row.All(value => !string.IsNullOrWhiteSpace(value))), "ten complete translations");
var keys = Words.All.Select(row => row[0]).ToHashSet();
Check(Words.All.Length == keys.Count, "unique translations");
var locales = new[] { "zh-Hans-CN", "zh-Hant-HK", "bo-CN", "en-US", "ja-JP", "fr-CA", "es-MX", "de-AT", "ru-RU", "ko-KR" };
Check(locales.Select(id => Words.LocaleColumn(CultureInfo.GetCultureInfo(id))).SequenceEqual(Enumerable.Range(1, 10)),
    "system locale maps regional variants to all ten translation columns");
Check(new[] { "zh-TW", "zh-MO", "zh-HK", "zh-Hant", "zh-Hant-TW" }.All(id => Words.LocaleColumn(CultureInfo.GetCultureInfo(id)) == 2) &&
    Words.LocaleColumn(CultureInfo.GetCultureInfo("zh-Hans-HK")) == 1 &&
    Words.LocaleColumn(CultureInfo.GetCultureInfo("it-IT")) == 4, "explicit Chinese script, region and English fallback");
Check(new[] { "Light", "Dark", "Glass" }.All(key => Words.All.Single(row => row[0] == key).Length == 11) &&
    AccountWords.All.Single(row => row[0] == "PasswordLimit").Skip(1).All(text =>
        string.Format(text, 4).Contains("4") && string.Format(text, 15).Contains("15")),
    "theme choices and registration feedback support dark, light, glass and both minimums in each language");
Check(SettingsWords.All.All(row => row.Length == 11 && row.All(value => !string.IsNullOrWhiteSpace(value))) &&
    SettingsWords.All.Select(row => row[0]).Distinct().Count() == SettingsWords.All.Length, "settings ten languages");
keys.UnionWith(SettingsWords.All.Select(row => "Prefs_" + row[0]));
Check(AccountWords.All.All(row => row.Length == 11 && row.All(value => !string.IsNullOrWhiteSpace(value)) && keys.Add(row[0])),
    "localized and unique account security labels");
keys.UnionWith(["Canvas", "Ink", "Secondary", "Soft", "Tint", "Surface", "Primary", "Line", "Accent", "Danger"]);
using (var view = new StreamReader(Assembly.GetExecutingAssembly().GetManifestResourceStream("JobsIM.Window")!))
{
    var xaml = view.ReadToEnd();
    Check(Regex.Matches(xaml, @"\{DynamicResource (\w+)\}").All(m => keys.Contains(m.Groups[1].Value)),
        "all dynamic resources mapped");
    Check(Regex.IsMatch(xaml, "<TextBox x:Name=\"Address\"[^>]+TextChanged=\"ServerChanged\""),
        "address changes wired separately from ordinary credential edits");
    LoginTests.Offline(xaml, Check);
    await AccountSwitchTests.Offline(xaml, Check);
}
var editable = new Room("room", "group", "", [], "stamp", false, "1", DateTimeOffset.UtcNow);
Check(editable.MaySend && !(editable with { ReadOnly = true }).MaySend &&
      !(editable with { SendAdmission = " " }).MaySend && !(editable with { MembershipGeneration = "" }).MaySend,
      "sending requires active membership and a writable admission");
Client.ValidateText(new string('好', 5461) + "a");
try { Client.ValidateText(new string('好', 5461) + "ab"); throw new Exception("UTF-8 limit"); }
catch (GatewayError e) when (e.Code == "TEXT_LIMIT") { Check(true, "UTF-8 text boundary and multibyte overflow"); }
Check(History.EarlierBoundary("7:10245") == "7:10145" && History.EarlierBoundary("7:101") == "7:1" &&
      History.EarlierBoundary("7:100") == null && History.EarlierBoundary("7:0") == null,
      "backward event windows independent of filtered item count");
var stamp = "7:18446744073709551615";
Client.ValidatePage(new History([], stamp), "r", "7", "7:18446744073709551614");
foreach (var invalid in new[] { "0", "6:20", "7:2:2", "7:-3", "7:1", "7:18446744073709551616", "7: 3" })
{
    try { Client.ValidatePage(new History([], invalid), "r", "7", "7:2"); throw new Exception("Unsafe history"); }
    catch (GatewayError e) when (e.Code == "INVALID_CURSOR") { }
}
Check(true, "full-width history cursor and rollback checks");
var frozen = new Intent("family", "room", "membership", "7", "original", Client.Nonce(), "你好");
var body = JsonSerializer.SerializeToElement(frozen.Payload);
Check(body.GetProperty("clientMsgId").GetString() == frozen.ClientId &&
      body.GetProperty("sendAdmission").GetString() == "original" &&
      body.GetProperty("restoreEpoch").GetString() == "7" &&
      body.GetProperty("text").GetString() == frozen.Text, "frozen retry body");
ExportTests.ValidateArchive(Check);
if (args.Length == 0) return;
if (args.Length == 3 && args[0] == "--multi-account")
{
    await AccountSwitchTests.Run(args[1], args[2], Check);
    return;
}
if (args.Length == 3 && args[0] == "--settings")
{
    await SettingsTests.Run(args[1], args[2], Check);
    return;
}
if (args.Length == 3 && args[0] == "--export")
{
    await ExportTests.Verify(args[1], args[2], Check);
    return;
}
if (args.Length == 3 && args[0] == "--account")
{
    await LoginTests.Account(args[1], args[2], Check);
    return;
}
if (args.Length == 3 && args[0] == "--recover")
{
    await LoginTests.Recovery(args[1], args[2], Check);
    return;
}
if (args.Length == 5 && args[0] is "--inspect" or "--bootstrap")
{
    await DeploymentTests.Verify(args, Check);
    return;
}
if (args.Length != 3 || args[0] != "--isolated") throw new ArgumentException("Use --isolated <https-origin> <ca-file>");
if (!Client.ParseOrigin(args[1]).IsLoopback) throw new ArgumentException("Only an isolated loopback server is allowed");
using (var untrusted = new Client(args[1]))
{
    try { await untrusted.Bootstrap(); throw new Exception("Untrusted CA"); }
    catch (HttpRequestException e) when (e.HttpRequestError == HttpRequestError.SecureConnectionError)
    { Check(true, "private CA not trusted by default"); }
}
using var a = new Client(args[1], args[2]);
using var b = new Client(args[1], args[2]);
using var c = new Client(args[1], args[2]);
string suffix = Client.Nonce()[..8];
var password = "Local_" + Client.Nonce();
var first = "win_a_" + suffix;
var stage = "bootstrap";
try
{
    foreach (var (peer, username) in new[] { (a, first), (b, "win_b_" + suffix), (c, "win_c_" + suffix) })
    {
        var info = await peer.Bootstrap();
        Check(info.RegistrationPasswordMinimum == 4, "isolated local registration");
        stage = "register";
        await peer.Authenticate(true, username, password, "", Client.Nonce());
        Check(peer.Self?.Username == username, stage);
    }
    foreach (var peer in new[] { b, c })
    {
        stage = "lookup";
        var found = await peer.Find(first);
        stage = "invite";
        await peer.Invite(found.Id);
        stage = "accept";
        var req = (await a.Contacts()).Requests!.Single(r => r.RequesterId == peer.Self!.Id);
        await a.Answer(req.Id, true);
        Check((await peer.Contacts()).Items!.Any(p => p.Username == first), "mutual contact");
    }
    foreach (var group in new[] { false, true })
    {
        stage = group ? "group" : "direct";
        string[] members = group ? [b.Self!.Id, c.Self!.Id] : [(await a.Find(b.Self!.Username)).Id];
        var request = Client.Nonce();
        var room = await a.Create(members, group ? "WindowsOS" : null, request, viaUsername: !group);
        Check(room.Kind == stage, stage);
        if (group)
            Check((await a.Create(members, "WindowsOS", request)).Id == room.Id, "same request reuses group");
        else
            Check((await a.Create(members, null, Client.Nonce())).Id == room.Id, "username and contact open same direct chat");
        var other = (await b.Rooms()).Single(x => x.Id == room.Id);
        Check((await b.GetRoom(other.Id)).MembershipGeneration == other.MembershipGeneration, "selected membership verified");
        if (group) Check((await b.Members(room.Id)).Length == 3, "three active members");
        stage = "empty history";
        var start = await b.Read(other, "0");
        stage = "send";
        var intent = a.Draft(room, "Hello · 聊天");
        var sent = await a.Send(intent);
        stage = "reconcile";
        Check((await a.Send(intent, true)).Id == sent.Id, "lookup and deduplicate");
        stage = "history";
        var page = await b.Read(other, start.Cursor);
        Check(page.Items!.Single(x => x.Id == sent.Id).Text == intent.Text, "history and cursor");
        if (!group)
        {
            stage = "file";
            var doc = new Document("测试.txt", "Test document"u8.ToArray(), Client.Nonce());
            var attachment = a.Draft(room, doc.Name) with { File = doc };
            var sentDoc = await a.Send(attachment);
            var raw = await b.Download(sentDoc.AttachmentId!);
            Check(doc.Data.SequenceEqual(raw), "file byte match");
        }
        stage = "reply";
        var reply = await b.Send(b.Draft(other, "OK"));
        Check((await a.Read(room, "0")).Items!.Any(x => x.Id == reply.Id), "reply");
        stage = "tail";
        var latest = await a.Read(room, "0", tail: true, limit: 1);
        Check(latest.Items!.Single().Id == reply.Id, "tail starts at latest event");
        var earlier = await a.ReadEarlier(room, History.EarlierBoundary(latest.Cursor, 1)!, 1);
        Check(earlier.Page.Items!.Single().Id != reply.Id && earlier.Page.Cursor != latest.Cursor,
            "backfill independently retrieves previous event");
        var followup = await b.Send(b.Draft(other, "Next"));
        Check((await a.Read(room, latest.Cursor)).Items!.Single().Id == followup.Id, "backfill did not rewind live cursor");
        if (group) Check((await c.Read(room, "0")).Items!.Any(x => x.Id == reply.Id), "third member");
    }
    stage = "logout";
    await Task.WhenAll(a.Logout(), b.Logout(), c.Logout());
    using var next = new Client(args[1], args[2]);
    stage = "login";
    await next.Authenticate(false, first, password, "", Client.Nonce());
    Check((await next.Rooms()).Length >= 2, "login after logout");
    await next.Logout();
}
catch (GatewayError e)
{
    Console.Error.WriteLine($"{stage} {e.Status} {e.Code}");
    Environment.ExitCode = 1;
}
