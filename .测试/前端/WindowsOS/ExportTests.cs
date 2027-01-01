// Created by Jobs on 2026年12月19日，星期六.
using System.IO.Compression;
using System.Text.Json;

namespace JobsIM;

static class ExportTests
{
    public static void ValidateArchive(Action<bool, string> check)
    {
        foreach (string extra in new[] { "../outside", "MAnifest.json", "unsafe\\name" })
        {
            using var buffer = new MemoryStream();
            using (var zip = new ZipArchive(buffer, ZipArchiveMode.Create, leaveOpen: true))
                foreach (string name in new[] { "manifest.json", "account-export.json", extra }) zip.CreateEntry(name);
            try { Client.ValidateExport(buffer); throw new Exception("unsafe archive accepted"); }
            catch (InvalidDataException) { }
        }
        check(true, "unsafe or duplicate paths in exported ZIP rejected");
        using var incomplete = new MemoryStream();
        using (var zip = new ZipArchive(incomplete, ZipArchiveMode.Create, leaveOpen: true)) zip.CreateEntry("manifest.json");
        try { Client.ValidateExport(incomplete); throw new Exception("incomplete archive accepted"); }
        catch (InvalidDataException) { check(true, "incomplete personal archive rejected"); }
    }

    public static async Task Verify(string url, string certificate, Action<bool, string> check)
    {
        if (!Client.ParseOrigin(url).IsLoopback) throw new InvalidOperationException("Isolated loopback only");
        using var owner = new Client(url, authority: LoginConnection.ReadCA(certificate));
        var info = await owner.Bootstrap();
        if (info.RegistrationPasswordMinimum != 4) throw new InvalidOperationException("Local registration fixture required");
        await owner.Authenticate(true, "win_e_" + Client.Nonce()[..8], "fixture_" + Client.Nonce(), "", Client.Nonce());
        var request = owner.NewExport();
        try { await owner.PersonalExport(request with { UserId = Client.Nonce() }, true); throw new Exception("wrong account"); }
        catch (GatewayError e) when (e.Code == "EXPORT_CONTEXT_CHANGED") { check(true, "wrong export owner rejected"); }
        try { await owner.PersonalExport(request); throw new Exception("lookup created an export"); }
        catch (GatewayError e) when (e.Code == "EXPORT_OPERATION_NOT_FOUND") { check(true, "lookup does not create an export"); }
        var job = await owner.PersonalExport(request, true);
        check((await owner.PersonalExport(request, true)).Id == job.Id, "same export request only queues one task");
        request = request with { JobId = job.Id };
        var restored = JsonSerializer.Deserialize<ExportRequest>(JsonSerializer.Serialize(request))!;
        for (int attempt = 0; attempt < 50 && job.State is "requested" or "building"; ++attempt)
        {
            await Task.Delay(500);
            job = await owner.PersonalExport(restored);
        }
        check(job.Downloadable, "published ZIP confirmed after restoring operation ID");
        using var archive = new MemoryStream();
        await owner.DownloadExport(restored, archive);
        check(archive.Length > 22, "short-lived ticket and complete personal ZIP");
        archive.SetLength(archive.Length - 4);
        try { Client.ValidateExport(archive); throw new Exception("truncated ZIP accepted"); }
        catch (InvalidDataException) { check(true, "truncated ZIP rejected"); }
        var cancel = restored.Cancel();
        check(cancel == cancel.Cancel(), "stable export cancellation request");
        try { await owner.DownloadExport(cancel, new MemoryStream()); throw new Exception("download after cancellation"); }
        catch (GatewayError e) when (e.Code == "EXPORT_NOT_READY") { check(true, "unknown cancellation blocks download"); }
        job = await owner.PersonalExport(cancel, cancel: true);
        check(job.State == "cancelled" && (await owner.PersonalExport(restored)).State == "cancelled",
            "cancelled on server and verified by ID");
        await owner.Logout();
    }
}
