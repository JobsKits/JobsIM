using System.Net;
using System.Text.Json;

if (args.Length != 2 || !Uri.TryCreate(args[0], UriKind.Absolute, out var origin)
    || !string.IsNullOrEmpty(origin.UserInfo) || string.IsNullOrEmpty(origin.Host)
    || !(origin.Scheme == "https" || (origin.Scheme == "http" && origin.Host == "127.0.0.1"))
    || string.IsNullOrWhiteSpace(args[1]))
{
    Console.Error.WriteLine("用法：JobsIMProbe 服务地址 部署标识");
    return 2;
}

using var client = new HttpClient(new HttpClientHandler { AllowAutoRedirect = false, UseCookies = false });
client.Timeout = TimeSpan.FromSeconds(8);
try
{
    using var response = await client.GetAsync(new Uri(origin, "/api/bootstrap"));
    if (response.StatusCode != HttpStatusCode.OK)
        throw new InvalidDataException($"JobsIM HTTP {(int)response.StatusCode}");
    using var document = await JsonDocument.ParseAsync(await response.Content.ReadAsStreamAsync());
    var info = document.RootElement;
    if (info.ValueKind != JsonValueKind.Object)
        throw new InvalidDataException("启动信息格式无效");
    string? Read(string key) =>
        info.TryGetProperty(key, out var value) && value.ValueKind == JsonValueKind.String ? value.GetString() : null;
    var name = Read("name");
    if (Read("protocolVersion") != "1" || Read("deploymentId") != args[1] || string.IsNullOrWhiteSpace(name))
        throw new InvalidDataException("协议版本、部署标识或名称无效");
    Console.WriteLine(name);
    return 0;
}
catch (Exception error) when (error is HttpRequestException or TaskCanceledException
                              or InvalidDataException or JsonException)
{
    Console.Error.WriteLine(error.Message);
    return 1;
}
