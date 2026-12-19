// Created by Jobs on 2026年12月19日，星期六.
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace JobsIM;

// 文件名仅包含作用域摘要。用户历史、可选密码及已核验的正式连接均由当前 Windows 用户保护。
static class WindowsVault
{
#if DEBUG
    const string Edition = "Debug";
#else
    const string Edition = "Release";
#endif
    static readonly string Folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "JobsIM", "WindowsOS", Edition);
    static int Limit(string key) => key.StartsWith("exports-", StringComparison.Ordinal) ? 8 << 20 : 1 << 20;
    static byte[] Entropy(string key) => Encoding.UTF8.GetBytes("JobsIM.WindowsOS." + Edition + "." + key);

    public static void Delete(string key) => File.Delete(Path.Combine(Folder, key + ".bin"));

    public static T? Read<T>(string key)
    {
        var file = Path.Combine(Folder, key + ".bin");
        if (!File.Exists(file)) return default;
        var clear = ProtectedData.Unprotect(LoginConnection.ReadFile(file, Limit(key)), Entropy(key), DataProtectionScope.CurrentUser);
        try { return JsonSerializer.Deserialize<T>(clear) ?? throw new InvalidDataException(); }
        finally { CryptographicOperations.ZeroMemory(clear); }
    }

    public static void Write<T>(string key, T value)
    {
        var clear = JsonSerializer.SerializeToUtf8Bytes(value);
        byte[] encrypted;
        try { encrypted = ProtectedData.Protect(clear, Entropy(key), DataProtectionScope.CurrentUser); }
        finally { CryptographicOperations.ZeroMemory(clear); }
        if (encrypted.Length > Limit(key)) throw new InvalidDataException();
        Directory.CreateDirectory(Folder);
        var path = Path.Combine(Folder, key + ".bin");
        var temporary = path + "." + Guid.NewGuid().ToString("N");
        try
        {
            File.WriteAllBytes(temporary, encrypted);
            File.Move(temporary, path, true);
        }
        finally { File.Delete(temporary); }
    }
}

sealed class LoginHistory(string key, string scope)
{
    public static LoginHistory For(Client client) => new(client.LoginHistoryKey, client.LoginScope);
    public string Scope => scope;
    LoginEntries Read() => WindowsVault.Read<LoginEntries>(key) ?? new();
    public string[] Names => Read().ForScope(scope).Select(a => a.Username).ToArray();
    public string? PasswordFor(string name) => Read().ForScope(scope).FirstOrDefault(a => a.Username == name)?.Password;

    public void Record(Person user, string? password)
    {
        var entries = Read();
        entries.Record(scope, user, password);
        WindowsVault.Write(key, entries);
    }

    public void ForgetPassword(string username)
    {
        var entries = Read();
        if (entries.ForgetPassword(scope, username)) WindowsVault.Write(key, entries);
    }

    public void Invalidate(string username, string? userId = null)
    {
        var entries = Read();
        if (entries.Invalidate(username, userId)) WindowsVault.Write(key, entries);
    }

    public void Remove(string username, string? userId = null)
    {
        var entries = Read();
        if (entries.Accounts.RemoveAll(a => userId != null ? a.UserId == userId : a.Scope == scope && a.Username == username) != 0)
            WindowsVault.Write(key, entries);
    }
}
