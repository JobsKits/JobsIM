// Created by Jobs on 2026年12月19日，星期六.
using System.IO;
using System.IO.Compression;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Text.RegularExpressions;

namespace JobsIM;

sealed record ExportRequest(string RequestId, string RestoreEpoch, string UserId, string? JobId = null, string? CancelId = null)
{
    public ExportRequest Cancel() => JobId == null ? throw new GatewayError("EXPORT_NOT_FOUND")
        : this with { CancelId = CancelId ?? Client.Nonce() };
}

sealed record ExportJob(string Id, string ArtifactId, string RestoreEpoch, string BuildGeneration, string State,
    DateTimeOffset ExpiresAt, string CleanupState)
{
    public bool Downloadable => State == "ready" && CleanupState == "published" && ExpiresAt > DateTimeOffset.UtcNow;
    public bool Cancellable => State is "requested" or "building" or "ready";
}

sealed partial class Client
{
    const long MaxArchive = 1L << 30;
    sealed record ExportResult(ExportJob Job, string Scope, string Format);
    sealed record DownloadTicket(string Format, DateTimeOffset ExpiresAt, string DownloadToken)
    {
        public override string ToString() => "JobsIM download ticket";
    }

    public bool ExportsEnabled => server?.Features.GetValueOrDefault("chat_export") == true;

    public ExportRequest NewExport()
    {
        if (!ExportsEnabled || session is not { } owner) throw new GatewayError("EXPORT_DISABLED");
        return new(Nonce(), owner.RestoreEpoch, owner.User.Id);
    }

    void RequireExportOwner(ExportRequest request)
    {
        if (session is not { } owner || owner.User.Id != request.UserId || owner.RestoreEpoch != request.RestoreEpoch ||
            server?.RestoreEpoch != request.RestoreEpoch || !Guid.TryParseExact(request.RequestId, "D", out _))
            throw new GatewayError("EXPORT_CONTEXT_CHANGED");
    }

    async Task RequireExportCapability(ExportRequest request)
    {
        RequireExportOwner(request);
        var current = await Call<Instance>("bootstrap");
        RequireExportOwner(request);
        if (current.DeploymentId != server?.DeploymentId || current.RestoreEpoch != request.RestoreEpoch)
            throw new GatewayError("EXPORT_CONTEXT_CHANGED");
        if (current.Features?.GetValueOrDefault("chat_export") != true) throw new GatewayError("EXPORT_DISABLED");
    }

    public async Task<ExportJob> PersonalExport(ExportRequest request, bool create = false, bool cancel = false)
    {
        RequireExportOwner(request);
        ExportResult result;
        if (request.JobId != null)
        {
            var path = "me/data-exports/" + Id(request.JobId);
            result = cancel
                ? await Call<ExportResult>(path + "/cancel", new { requestId = Id(request.CancelId ?? "") })
                : await Call<ExportResult>(path);
        }
        else
        {
            if (cancel || request.CancelId != null) throw new GatewayError("EXPORT_NOT_FOUND");
            // 结果未知时先核对同一请求。只有显式重试且服务端确认尚未受理才允许创建。
            var body = new { request.RequestId, request.RestoreEpoch };
            try { result = await Call<ExportResult>("me/data-export-results", body); }
            catch (GatewayError error) when (create && error is { Status: 404, Code: "EXPORT_OPERATION_NOT_FOUND" })
            {
                await RequireExportCapability(request);
                result = await Call<ExportResult>("me/data-exports", body);
            }
        }
        RequireExportOwner(request);
        var job = result.Job;
        if (result.Format != "zip" || result.Scope != "personal_current" || job == null ||
            job.RestoreEpoch != request.RestoreEpoch || request.JobId != null && job.Id != request.JobId ||
            !Guid.TryParseExact(job.Id, "D", out _) || !Guid.TryParseExact(job.ArtifactId, "D", out _) ||
            !Positive(job.BuildGeneration) || job.ExpiresAt == default ||
            !Regex.IsMatch(job.CleanupState ?? "", @"\A[a-z_]{1,48}\z") ||
            job.State is not ("requested" or "building" or "ready" or "cancelled" or "expired" or "failed"))
            throw new GatewayError("INVALID_EXPORT");
        return job;
    }

    public async Task DownloadExport(ExportRequest original, Stream destination)
    {
        if (original.JobId == null || original.CancelId != null) throw new GatewayError("EXPORT_NOT_READY");
        if (!destination.CanRead || !destination.CanWrite || !destination.CanSeek || destination.Length != 0)
            throw new InvalidDataException();
        await RequireExportCapability(original);
        var job = await PersonalExport(original);
        if (!job.Downloadable) throw new GatewayError("EXPORT_NOT_READY");
        string path = "me/data-exports/" + job.Id;
        var ticket = await Call<DownloadTicket>(path + "/download-ticket", new { });
        var now = DateTimeOffset.UtcNow;
        if (ticket.Format != "zip" || ticket.ExpiresAt <= now || ticket.ExpiresAt > now.AddSeconds(65) ||
            ticket.ExpiresAt > job.ExpiresAt || !Regex.IsMatch(ticket.DownloadToken ?? "", @"\A[A-Za-z0-9_-]{16,256}\z"))
            throw new GatewayError("INVALID_EXPORT_TICKET");

        // 单次短票仅经同源请求头发出，流式写入尚未发布的文件。
        using var timeout = CancellationTokenSource.CreateLinkedTokenSource(lifetime.Token);
        timeout.CancelAfter(ticket.ExpiresAt - now);
        var token = timeout.Token;
        await serial.WaitAsync(token);
        try
        {
            RequireExportOwner(original);
            using var request = new HttpRequestMessage(HttpMethod.Get, "api/" + path + "/download");
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", session!.Token);
            request.Headers.Add("X-JobsIM-Download-Token", ticket.DownloadToken);
            using var response = await http.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, token);
            if (!response.IsSuccessStatusCode) throw new GatewayError("EXPORT_DOWNLOAD_REJECTED", (int)response.StatusCode);
            var headers = response.Content.Headers;
            if (headers.ContentType?.MediaType != "application/zip" || headers.ContentLength > MaxArchive)
                throw new InvalidDataException();
            await using var stream = await response.Content.ReadAsStreamAsync(token);
            byte[] buffer = new byte[65536];
            long size = 0;
            int count;
            while ((count = await stream.ReadAsync(buffer, token)) > 0)
            {
                if ((size += count) > MaxArchive) throw new InvalidDataException();
                await destination.WriteAsync(buffer.AsMemory(0, count), token);
            }
            await destination.FlushAsync(token);
            await Task.Run(() => ValidateExport(destination, token), token);
            RequireExportOwner(original);
        }
        finally { serial.Release(); }
    }

    internal static void ValidateExport(Stream stream, CancellationToken token = default)
    {
        if (stream.Length is < 22 or > MaxArchive) throw new InvalidDataException();
        stream.Position = 0;
        using var archive = new ZipArchive(stream, ZipArchiveMode.Read, leaveOpen: true);
        var names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        if (archive.Entries.Count > (32 << 20) / 46) throw new InvalidDataException();
        foreach (var entry in archive.Entries)
        {
            token.ThrowIfCancellationRequested();
            string name = entry.FullName;
            if (name.Length == 0 || name[0] == '/' || name.IndexOfAny(['\\', ':', '\0']) >= 0 ||
                name.Split('/').Contains("..") || !names.Add(name)) throw new InvalidDataException();
            using var header = entry.Open();
        }
        if (!names.Contains("manifest.json") || !names.Contains("account-export.json")) throw new InvalidDataException();
    }
}
