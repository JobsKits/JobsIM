// Created by Jobs on 2026年12月31日，星期四.
using System.Security.Cryptography;
using System.Text.Json;

namespace JobsIM;

static class SealedTests
{
    public static async Task Run(Action<bool, string> check)
    {
        static SealedIdentity Device(string user) => new(user, RSA.Create(2048), RSA.Create(2048), null);
        using var alice = Device("alice");
        using var bob = Device("bob");
        using var carol = Device("carol");
        var active = new[] { alice, bob, carol }.Select(i => i.Local with { Status = "active" }).ToArray();
        Task<SealedDevice> Lookup(string kid) => Task.FromResult(active.Single(x => x.Kid == kid));
        var plain = "不会上传这段原文 🧑🏽‍💻";
        var intent = new Intent("family", Client.Nonce(), "member", "7", "stamp", Client.Nonce(), plain);
        intent.Ciphertext = alice.Seal(intent, new(active.Take(2).ToArray(), []));
        var body = JsonSerializer.SerializeToElement(intent.Payload);
        check(body.GetProperty("clientMsgId").GetString() == intent.ClientId &&
              body.GetProperty("sendAdmission").GetString() == intent.Admission &&
              body.GetProperty("restoreEpoch").GetString() == intent.Epoch &&
              body.GetProperty("text").GetString() == intent.Ciphertext && !intent.Ciphertext.Contains(plain),
              "only JIM1 in original send and retry payload");
        var message = new ChatLine("id", intent.RoomId, "alice", intent.ClientId, "text", intent.Ciphertext,
            false, false, null, DateTimeOffset.UtcNow, "1");
        var opened = await bob.Open(message, Lookup);
        check(opened.Text == plain, "signed direct message");
        var thread = new ThreadState(new Room(intent.RoomId, "direct", "", [], "stamp", false, "member", DateTimeOffset.UtcNow));
        thread.Lines.Add(opened.Id, opened);
        check(!thread.MatchesMessage(plain), "unverified conversation excluded from local search");
        thread.Verified = true;
        check(thread.MatchesMessage(plain), "local search matches decrypted message");
        thread.Lines[opened.Id] = opened with { Deleted = true };
        check(!thread.MatchesMessage(plain), "recalled message excluded from local search");
        try { await bob.Open(message with { Text = message.Text[..^1] }, Lookup); throw new Exception("truncated signature accepted"); }
        catch (Exception ex) when (ex is GatewayError or FormatException or CryptographicException) { check(true, "signature tampering rejected"); }
        try { await carol.Open(message, Lookup); throw new Exception("outsider received message"); }
        catch (GatewayError e) when (e.Code == "sealedNoKey") { check(true, "outsider excluded"); }
        try { await bob.Open(message with { ConversationId = Client.Nonce() }, Lookup); throw new Exception("relabelled"); }
        catch (GatewayError e) when (e.Code == "sealedInvalid") { check(true, "conversation binding"); }
        var bytes = RandomNumberGenerator.GetBytes(262144);
        var file = intent with { File = new Document("材料.txt", bytes, Client.Nonce()), ClientId = Client.Nonce() };
        var group = message with { Text = alice.Seal(file, new(active, [])), ClientMsgId = file.ClientId };
        foreach (var peer in new[] { bob, carol })
        {
            var line = await peer.Open(group, Lookup);
            check(line.SealedFile != null && line.SealedFile.SequenceEqual(bytes), "group attachment 256 KiB");
        }
        try { _ = alice.Seal(intent, new(active, ["missing"])); throw new Exception("incomplete roster"); }
        catch (GatewayError e) when (e.Code == "sealedMissing") { check(true, "incomplete roster refused"); }
        using var extra = Device("bob");
        var changed = new SealedRoster([..active, extra.Local with { Status = "active" }], []);
        try { _ = alice.Seal(intent, changed); throw new Exception("device bypass"); }
        catch (GatewayError e) when (e.Code == "sealedChanged") { check(true, "new device requires verification"); }
        alice.Confirm(alice.Changes.Single());
        var confirmed = message with { Text = alice.Seal(intent, changed) };
        check((await extra.Open(confirmed, Lookup)).Text == plain, "new device verified");
    }
}
