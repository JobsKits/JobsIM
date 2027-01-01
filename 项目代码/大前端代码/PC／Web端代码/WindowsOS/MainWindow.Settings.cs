// Created by Jobs on 2026年12月19日，星期六.
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Data;
using System.Windows.Input;

namespace JobsIM;

public partial class MainWindow
{
    static readonly string[] sections = [
        "settingsBasic", "myProfile", "contacts", "settingsPrivacyGroup", "devices",
        "settingsAccountSecurity", "myReports", "settingsDataTools",
#if DEBUG
        "settingsDebug",
#endif
    ];
    int settingsRevision;
    string P(string key) => T("Prefs_" + key);
    bool Active(Client live, int revision) =>
        !closed && client == live && revision == settingsRevision && SettingsPane.Visibility == Visibility.Visible;

    void ConfigureSettings()
    {
        Languages.SelectionChanged += (_, _) =>
        {
            if (!configuring && SettingsPane.IsVisible && SettingsSections.SelectedIndex == 0)
                Dispatcher.InvokeAsync(() => { if (SettingsSections.SelectedIndex == 0) ReloadSection(); });
        };
        foreach (var key in sections)
        {
            var label = new TextBlock();
            label.SetResourceReference(TextBlock.TextProperty, "Prefs_" + key);
            SettingsSections.Items.Add(new ListBoxItem { Content = label });
        }
        PreviewKeyDown += (_, e) =>
        {
            if (switching || SwitchPopup.IsOpen) return;
            if (e.Key == Key.Escape && accounts.ReturnTo != null && entryMode == EntryMode.Login && !AccountPopup.IsOpen)
            {
                CancelAddAccount(this, e);
                e.Handled = true;
                return;
            }
            if (client == null) return;
            if (e.Key == Key.Escape && SettingsPane.IsVisible) LeaveSettings(this, e);
            else if (e.Key == Key.OemComma && Keyboard.Modifiers == ModifierKeys.Control) ShowSettings(this, e);
            else return;
            e.Handled = true;
        };
        baseTitle = Title;
        Activated += (_, _) => { Title = baseTitle; _ = UpdatePresence(); };
        Deactivated += (_, _) => _ = UpdatePresence();
    }

    void ToggleBindingInfo(object sender, RoutedEventArgs e) => BindingTip.IsOpen = !BindingTip.IsOpen;

    void ShowBindingPage()
    {
        Workspace.Visibility = Visibility.Collapsed;
        SettingsSections.SelectedIndex = -1;
        SettingsPane.Visibility = Visibility.Visible;
        ReloadSection();
        BackToChat.Focus();
    }

    void ShowSettings(object sender, RoutedEventArgs e)
    {
        if (switching || client == null || SettingsPane.IsVisible) return;
        Workspace.Visibility = Visibility.Collapsed;
        SettingsPane.Visibility = Visibility.Visible;
        SettingsSections.SelectedIndex = 0;
        BackToChat.Focus();
    }

    void LeaveSettings(object sender, RoutedEventArgs e)
    {
        settingsRevision++;
        BindingTip.IsOpen = false;
        SettingsPane.Visibility = Visibility.Collapsed;
        SettingsSections.SelectedIndex = -1;
        SectionBody.Children.Clear();
        SectionResult.Text = "";
        if (client == null) return;
        Workspace.Visibility = Visibility.Visible;
        OpenSettings.Focus();
    }

    void SectionChanged(object sender, SelectionChangedEventArgs e)
    {
        if (SettingsSections.SelectedIndex >= 0) ReloadSection();
    }

    void ReloadSection(object sender, RoutedEventArgs e) => ReloadSection();

    async void ReloadSection()
    {
        var index = SettingsSections.SelectedIndex;
        if (client is not { } live || SettingsPane.Visibility != Visibility.Visible) return;
        BindingTip.IsOpen = false;
        BindingInfo.Visibility = index < 0 ? Visibility.Visible : Visibility.Collapsed;
        int revision = ++settingsRevision;
        SectionTitle.SetResourceReference(TextBlock.TextProperty, index < 0 ? "BindingTitle" : "Prefs_" + sections[index]);
        SectionResult.Text = "";
        SectionBody.Children.Clear();
        SettingsScroll.ScrollToTop();
        SectionBody.IsEnabled = false;
        try
        {
            if (index < 0)
            {
                await EditBindings(live, revision);
                return;
            }
            switch (sections[index])
            {
                case "settingsBasic": BasicPreferences(live); break;
                case "myProfile": await EditProfile(live, revision); break;
                case "contacts": ContactPreferences(live, revision); break;
                case "settingsPrivacyGroup": await PrivacyPreferences(live, revision); break;
                case "devices": await DevicePreferences(live, revision); break;
                case "settingsAccountSecurity":
                    Command(P("settingsAccountSecurity"), () => AccountSettings(live), true);
                    break;
                case "myReports": await MyReports(live, revision); break;
                case "settingsDataTools": await DataTools(live, revision); break;
#if DEBUG
                case "settingsDebug":
                    Note(P("settingsServerAddress"), true);
                    Note(live.Origin.GetLeftPart(UriPartial.Authority));
                    Note(live.VerifiedConnection.DeploymentId.ToString());
                    break;
#endif
            }
        }
        catch (Exception error) { SettingsError(live, revision, error); }
        finally { if (Active(live, revision)) SectionBody.IsEnabled = true; }
    }

    void SettingsError(Client live, int revision, Exception error)
    {
        if (!Active(live, revision)) return;
        if (error is GatewayError { SessionEnded: true }) { ShowError("Prefs_settings", error); return; }
        SectionResult.SetResourceReference(ForegroundProperty, "Danger");
        SectionResult.Text = T("Failed") + (error is GatewayError gateway ? " · " + gateway.Code : "");
    }

    void Result(string key)
    {
        SectionResult.SetResourceReference(ForegroundProperty, "Accent");
        SectionResult.Text = P(key);
    }

    TextBlock Note(string text, bool heading = false)
    {
        var label = new TextBlock { Text = text, Margin = new Thickness(0, heading ? 16 : 6, 0, 6),
            FontWeight = heading ? FontWeights.SemiBold : FontWeights.Normal };
        label.SetResourceReference(ForegroundProperty, heading ? "Ink" : "Secondary");
        SectionBody.Children.Add(label);
        return label;
    }

    TextBox Field(string label, string value = "")
    {
        var field = new TextBox { Text = value };
        AutomationProperties.SetLabeledBy(field, Note(label, true));
        SectionBody.Children.Add(field);
        return field;
    }

    Button Command(string label, Func<Task> action, bool primary = false)
    {
        var button = new Button { Content = new TextBlock { Text = label }, HorizontalAlignment = HorizontalAlignment.Left,
            Margin = new Thickness(0, 10, 0, 4) };
        if (primary) button.Style = (Style)FindResource("Action");
        button.Click += async (_, _) =>
        {
            if (client is not { } live || !SectionBody.IsEnabled) return;
            int revision = settingsRevision;
            SectionResult.Text = "";
            SectionBody.IsEnabled = false;
            try { await action(); }
            catch (Exception error) { SettingsError(live, revision, error); }
            finally { if (Active(live, revision)) SectionBody.IsEnabled = true; }
        };
        SectionBody.Children.Add(button);
        return button;
    }

    ComboBox Choice(string title, object[] choices, int index = 0)
    {
        var box = new ComboBox { ItemsSource = choices, SelectedIndex = choices.Length == 0 ? -1 : index, Padding = new Thickness(9, 6, 9, 6) };
        AutomationProperties.SetLabeledBy(box, Note(title, true));
        SectionBody.Children.Add(box);
        return box;
    }

    CheckBox Toggle(string label, bool value, Func<bool, Task> apply)
    {
        var toggle = new CheckBox { Content = new TextBlock { Text = label }, IsChecked = value,
            Margin = new Thickness(0, 12, 0, 6) };
        toggle.SetResourceReference(ForegroundProperty, "Ink");
        toggle.Click += async (_, _) =>
        {
            if (client is not { } live) return;
            int revision = settingsRevision;
            toggle.IsEnabled = false;
            bool next = toggle.IsChecked == true;
            try { await apply(next); }
            catch (Exception error) { toggle.IsChecked = !next; SettingsError(live, revision, error); }
            finally { toggle.IsEnabled = true; }
        };
        SectionBody.Children.Add(toggle);
        return toggle;
    }

    void BasicPreferences(Client live)
    {
        foreach (var (name, source) in new[] { ("Language", Languages), ("Theme", Themes) })
        {
            var choice = Choice(T(name), []);
            // 源控件已有设置值。替换主题选项时忽略短暂的空选择。
            choice.SetBinding(ItemsControl.ItemsSourceProperty, new Binding("ItemsSource") { Source = source });
            choice.SetBinding(ComboBox.SelectedIndexProperty, new Binding("SelectedIndex") { Source = source, Mode = BindingMode.OneWay });
            choice.SelectionChanged += (_, _) =>
            {
                if (!configuring && choice.SelectedIndex >= 0 && choice.SelectedIndex != source.SelectedIndex)
                    source.SelectedIndex = choice.SelectedIndex;
            };
        }
        var font = Choice(P("font"), [P("small"), P("standard"), P("large")], preferences.Size);
        font.SelectionChanged += (_, _) =>
        {
            if (font.SelectedIndex < 0) return;
            try { StorePreferences(live, preferences with { Size = font.SelectedIndex }); }
            catch (Exception error)
            {
                SettingsError(live, settingsRevision, error);
                if (font.SelectedIndex != preferences.Size) font.SelectedIndex = preferences.Size;
            }
        };
        Note(P("notifications"), true);
        CheckBox? preview = null;
        var enabled = Toggle(P("notificationEnabled"), preferences.Notifications, value =>
        {
            StorePreferences(live, preferences with { Notifications = value, Preview = value && preferences.Preview });
            preview!.IsEnabled = value;
            preview.IsChecked = preferences.Preview;
            return Task.CompletedTask;
        });
        preview = Toggle(P("notificationPreview"), preferences.Preview, value =>
        {
            StorePreferences(live, preferences with { Preview = value });
            return Task.CompletedTask;
        });
        preview.IsEnabled = enabled.IsChecked == true;
        Note(P("notificationPrivacy"));
    }
}
