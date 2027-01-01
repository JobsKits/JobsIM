// Created by Jobs on 2026年12月19日，星期六.
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;

namespace JobsIM;

public partial class MainWindow
{
    record LocalPreferences(int Size, bool Notifications, bool Preview, HashSet<string> Stars)
    {
        public LocalPreferences() : this(1, false, false, []) { }
    }

    LocalPreferences preferences = new();
    readonly Dictionary<string, bool> presence = new();
    DateTimeOffset nextLease;
    string baseTitle = "JobsIM";

    static string PreferenceKey(Client live) =>
        "preferences-" + live.LoginScope + "-" + Guid.ParseExact(live.Self!.Id, "D").ToString("N");

    void LoadPreferences(Client live)
    {
        try
        {
            preferences = WindowsVault.Read<LocalPreferences>(PreferenceKey(live)) is { Size: >= 0 and <= 2, Stars: not null } saved
                ? saved : new();
        }
        catch { preferences = new(); SetStatus("VaultError", true); }
        FontSize = 12 + preferences.Size * 2;
        _ = UpdatePresence();
    }

    void StorePreferences(Client live, LocalPreferences value)
    {
        if (live != client || closed) return;
        WindowsVault.Write(PreferenceKey(live), value);
        preferences = value;
        FontSize = 12 + preferences.Size * 2;
        RenderList();
        RenderChat(false, true);
    }

    void ResetSettings()
    {
        LeaveSettings(this, new RoutedEventArgs());
        preferences = new();
        presence.Clear();
        nextLease = default;
        Title = baseTitle;
        FontSize = 14;
    }

    string ContactLabel(Person person) => "@" + person.Username +
        (presence.TryGetValue(person.Id, out bool online) ? "  ·  " + P(online ? "online" : "offline") : "");

    // 前台续租，退至后台只释放此登录设备的在线状态。
    async Task UpdatePresence()
    {
        if (closed || client is not { } live) return;
        int version = accounts.Version;
        nextLease = DateTimeOffset.UtcNow.AddSeconds(30);
        try { await live.SetPresence(IsActive); }
        catch (Exception error)
        {
            if (accounts.Version == version && error is GatewayError { SessionEnded: true }) ShowError("Connected", error);
        }
    }

    async Task ReadPresence(Client live)
    {
        int version = accounts.Version;
        var values = new Dictionary<string, bool>();
        try
        {
            foreach (var batch in people.Keys.ToArray().Chunk(100))
            {
                var result = await live.Presence(batch);
                if (accounts.Version != version) return;
                foreach (var peer in result.Items ?? []) if (batch.Contains(peer.UserId)) values[peer.UserId] = peer.Online;
            }
        }
        catch (Exception error)
        {
            values.Clear();
            if (accounts.Version == version && error is GatewayError { SessionEnded: true }) ShowError("People", error);
        }
        if (accounts.Version != version) return;
        presence.Clear();
        foreach (var entry in values) presence[entry.Key] = entry.Value;
    }

    [DllImport("user32.dll")]
    static extern bool FlashWindow(nint hwnd, bool invert);

    void NotifyIncoming(ChatLine line)
    {
        if (IsActive || !preferences.Notifications || line.SenderId == client?.Self?.Id ||
            line.Deleted || line.ContentUnavailable || line.Version != "1") return;
        var message = preferences.Preview && !string.IsNullOrWhiteSpace(line.Text)
            ? string.Concat(line.Text.ReplaceLineEndings(" ").EnumerateRunes().Take(55)) : P("notificationMessage");
        Title = message + "  ·  " + baseTitle;
        FlashWindow(new WindowInteropHelper(this).Handle, true);
        System.Media.SystemSounds.Asterisk.Play();
    }
}
