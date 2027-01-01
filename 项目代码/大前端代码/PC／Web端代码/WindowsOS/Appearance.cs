// Created by Jobs on 2026年12月18日，星期五.
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media;
using Microsoft.Win32;

namespace JobsIM;

public partial class MainWindow
{
    bool configuring = true;
    static readonly string[] languageNames = [
        "◎ System", "🇨🇳 简体中文", "🇨🇳 繁體中文", "🇨🇳 བོད་ཡིག", "🇬🇧 English", "🇯🇵 日本語",
        "🇫🇷 Français", "🇪🇸 Español", "🇩🇪 Deutsch", "🇷🇺 Русский", "🇰🇷 한국어"
    ];
    static readonly string settingsFile = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "JobsIM", "WindowsOS", "appearance.txt");

    void ConfigureAppearance()
    {
        Languages.ItemsSource = languageNames;
        var saved = Array.Empty<string>();
        try { if (File.Exists(settingsFile)) saved = File.ReadAllLines(settingsFile); }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { }
        Languages.SelectedIndex = int.TryParse(saved.ElementAtOrDefault(0), out var lang) && lang >= 0 && lang < languageNames.Length ? lang : 0;
        ApplyAppearance(int.TryParse(saved.ElementAtOrDefault(1), out var theme) && theme >= 0 && theme <= 3 ? theme : 0);
        SourceInitialized += (_, _) => ApplyAppearance(Themes.SelectedIndex);
        SystemEvents.UserPreferenceChanged += SystemChanged;
        configuring = false;
    }

    void SystemChanged(object sender, UserPreferenceChangedEventArgs e) =>
        Dispatcher.InvokeAsync(() => { if (!closed) ApplyAppearance(Themes.SelectedIndex); });

    void PreferencesChanged(object sender, SelectionChangedEventArgs e)
    {
        if (configuring || Languages.SelectedIndex < 0 || Themes.SelectedIndex < 0) return;
        ApplyAppearance(Themes.SelectedIndex);
        try
        {
            Directory.CreateDirectory(Path.GetDirectoryName(settingsFile)!);
            File.WriteAllLines(settingsFile, [Languages.SelectedIndex.ToString(), Themes.SelectedIndex.ToString()]);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { SetStatus("Failed", true); }
    }

    [DllImport("dwmapi.dll")]
    static extern int DwmSetWindowAttribute(nint hwnd, int attribute, ref int value, int length);

    static int LocaleColumn() => Words.LocaleColumn(CultureInfo.CurrentUICulture);

    string T(string name) => Resources[name] as string ?? name;
    void ApplyAppearance(int mode)
    {
        configuring = true;
        int column = Languages.SelectedIndex == 0 ? LocaleColumn() : Languages.SelectedIndex;
        foreach (var row in Words.All) Resources[row[0]] = row[column];
        foreach (var row in SettingsWords.All) Resources["Prefs_" + row[0]] = row[column];
        foreach (var row in AccountWords.All) Resources[row[0]] = row[column];
        var systemLabel = "◎ " + T("System");
        if (Languages.Items[0] as string != systemLabel)
        {
            int selected = Languages.SelectedIndex;
            Languages.ItemsSource = new[] { systemLabel }.Concat(languageNames.Skip(1)).ToArray();
            Languages.SelectedIndex = selected;
        }
        RefreshPasswordFeedback();
        Themes.ItemsSource = new[] { T("System"), T("Light"), T("Dark"), T("Glass") };
        Themes.SelectedIndex = mode;
        var follow = (int?)Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme", 1);
        bool dark = mode == 2 || mode != 1 && follow == 0;
        var hwnd = new WindowInteropHelper(this).Handle;
        bool glass = mode == 3 && hwnd != 0 && !SystemParameters.HighContrast && OperatingSystem.IsWindowsVersionAtLeast(10, 0, 22621);
        if (hwnd != 0 && OperatingSystem.IsWindowsVersionAtLeast(10, 0, 22000))
        {
            int night = dark ? 1 : 0;
            DwmSetWindowAttribute(hwnd, 20, ref night, sizeof(int));
            int material = glass ? 3 : 1;
            glass = DwmSetWindowAttribute(hwnd, 38, ref material, sizeof(int)) == 0 && glass;
        }
        void Paint(string key, string day, string night)
        {
            var brush = (SolidColorBrush)new BrushConverter().ConvertFromString(dark ? night : day)!;
            brush.Freeze();
            Resources[key] = brush;
        }
        Paint("Surface", "#FFFFFF", "#162334");
        Paint("Canvas", glass ? "#E5EBF3FC" : "#EEF3F9", glass ? "#E2111B2D" : "#0F1928");
        Paint("Ink", "#162A45", "#F0F5FE");
        Paint("Secondary", "#475F7D", "#B8C8DA");
        Paint("Line", "#DBE3EF", "#344860");
        Paint("Tint", "#DCEBFF", "#1B4267");
        Paint("Primary", "#105DC8", "#155BB4");
        Paint("Accent", "#064DA1", "#A9D5FF");
        Paint("Soft", "#F1F5FA", "#23354B");
        Paint("Danger", "#AC2A29", "#FF9C92");
        if (SystemParameters.HighContrast)
        {
            foreach (string key in new[] { "Surface", "Canvas", "Soft" }) Resources[key] = SystemColors.WindowBrush;
            foreach (string key in new[] { "Ink", "Secondary", "Accent", "Line", "Danger" }) Resources[key] = SystemColors.WindowTextBrush;
            Resources["Tint"] = SystemColors.ControlBrush;
        }
        if (accounts.Current is { } account)
        {
            UpdateAccountLabel(account);
            RenderList();
            RenderChat(false, true);
        }
        else if (accounts.ReturnTo is { } source) SetStatus("AddAccount", false, source.Connection.Origin.Authority);
        else ShowConnection();
        configuring = false;
    }
}
