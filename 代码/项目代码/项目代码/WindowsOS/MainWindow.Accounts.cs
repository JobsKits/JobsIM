// Created by Jobs on 2026年12月19日，星期六.
using System.Globalization;
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;

namespace JobsIM;

public partial class MainWindow
{
    bool switching;

    void UpdateAccountLabel(DesktopAccount account)
    {
        var name = account.Connection.Self?.Label ?? account.Username;
        AccountInitial.Text = StringInfo.GetNextTextElement(name);
        Account.Text = name == account.Username ? "@" + name : name + "  ·  @" + account.Username;
        SwitchAccounts.ToolTip = T("SwitchAccount") + "  ·  " + account.Connection.Origin.Authority;
        AutomationProperties.SetName(SwitchAccounts, T("SwitchAccount") + "  " + Account.Text);
    }

    void OpenAccountMenu(object sender, RoutedEventArgs e)
    {
        if (accounts.Current is not { } source || switching || SettingsPane.IsVisible && !SectionBody.IsEnabled) return;
        if (SwitchPopup.IsOpen) { CloseAccountMenu(); return; }
        SwitchRows.Children.Clear();
        foreach (var item in accounts.Choices.OrderByDescending(item => item == source))
        {
            var active = item == source;
            string name = item.Connection.Self?.Label ?? item.Username;
            var row = new DockPanel { Margin = new Thickness(0, 2, 0, 2) };
            string action = T(active ? "Logout" : "HideAccount") + "  @" + item.Username;
            var remove = new Button
            {
                Content = new TextBlock { FontFamily = new System.Windows.Media.FontFamily("Segoe MDL2 Assets"),
                    Text = active ? "\uF3B1" : "\uE711" },
                Width = 38, Margin = new Thickness(5, 0, 0, 0), ToolTip = action
            };
            AutomationProperties.SetName(remove, action);
            remove.SetResourceReference(ForegroundProperty, active ? "Danger" : "Secondary");
            remove.Click += (_, _) =>
            {
                CloseAccountMenu();
                if (source != accounts.Current) return;
                if (active) LogOut(this, new RoutedEventArgs());
                else if (Confirm(action + "?") && source == accounts.Current)
                {
                    accounts.Hide(item);
                    OpenAccountMenu(this, new RoutedEventArgs());
                }
            };
            DockPanel.SetDock(remove, Dock.Right);
            row.Children.Add(remove);

            var identity = new DockPanel();
            var avatar = new Border
            {
                Width = 36, Height = 36, CornerRadius = new CornerRadius(18), Margin = new Thickness(0, 0, 10, 0),
                Child = new TextBlock { Text = StringInfo.GetNextTextElement(name), HorizontalAlignment = HorizontalAlignment.Center,
                    VerticalAlignment = VerticalAlignment.Center, FontWeight = FontWeights.Bold }
            };
            avatar.SetResourceReference(Border.BackgroundProperty, active ? "Surface" : "Tint");
            identity.Children.Add(avatar);
            if (active)
            {
                var mark = new TextBlock { Text = "✓", Margin = new Thickness(6, 0, 0, 0), FontWeight = FontWeights.Bold,
                    FontSize = 18, ToolTip = T("CurrentAccount") };
                mark.SetResourceReference(ForegroundProperty, "Accent");
                DockPanel.SetDock(mark, Dock.Right);
                identity.Children.Add(mark);
            }
            var labels = new StackPanel();
            labels.Children.Add(new TextBlock { Text = name, FontWeight = FontWeights.SemiBold,
                TextWrapping = TextWrapping.NoWrap, TextTrimming = TextTrimming.CharacterEllipsis });
            labels.Children.Add(new TextBlock { Text = "@" + item.Username, Style = (Style)FindResource("Muted"),
                TextWrapping = TextWrapping.NoWrap, TextTrimming = TextTrimming.CharacterEllipsis });
            identity.Children.Add(labels);
            var choose = new Button { Content = identity, HorizontalContentAlignment = HorizontalAlignment.Stretch, Padding = new Thickness(10, 7, 10, 7) };
            AutomationProperties.SetName(choose, T(active ? "CurrentAccount" : "SwitchAccount") + "  @" + item.Username);
            choose.SetResourceReference(BackgroundProperty, active ? "Tint" : "Soft");
            choose.Click += async (_, _) =>
            {
                CloseAccountMenu();
                if (!active && accounts.Current == source) await SwitchTo(item);
            };
            row.Children.Add(choose);
            SwitchRows.Children.Add(row);
        }
        SwitchPopup.IsOpen = true;
        SwitchRows.MoveFocus(new TraversalRequest(FocusNavigationDirection.First));
    }

    void CloseAccountMenu()
    {
        SwitchPopup.IsOpen = false;
        SwitchAccounts.Focus();
    }

    void AccountMenuKey(object sender, KeyEventArgs e)
    {
        if (e.Key is Key.Up or Key.Down && Keyboard.FocusedElement is UIElement focused)
        {
            var direction = e.Key == Key.Up ? FocusNavigationDirection.Up : FocusNavigationDirection.Down;
            focused.MoveFocus(new TraversalRequest(direction));
            e.Handled = true;
            return;
        }
        if (e.Key != Key.Escape) return;
        CloseAccountMenu();
        e.Handled = true;
    }

    async Task SwitchTo(DesktopAccount target)
    {
        if (accounts.Current is not { } previous || switching) return;
        switching = true;
        Workspace.IsEnabled = SettingsPane.IsEnabled = SwitchAccounts.IsEnabled = SignOut.IsEnabled = OpenSettings.IsEnabled = false;
        SetStatus("Connecting");
        try
        {
            await accounts.Switch(target);
            _ = PausePresence(previous);
            EnterAccount(true);
        }
        catch (Exception error)
        {
            // 目标账户被撤销时，只提示重新登录，不能让原账户退出。
            if (closed || accounts.Current != previous) return;
            if (error is GatewayError { SessionEnded: true })
            {
                notice = T("AccountExpired");
                noticeUntil = DateTime.Now.AddSeconds(8);
                SetStatus("AccountExpired", true);
            }
            else ShowError("SwitchAccount", error);
        }
        finally
        {
            switching = false;
            Workspace.IsEnabled = SettingsPane.IsEnabled = SwitchAccounts.IsEnabled = SignOut.IsEnabled = OpenSettings.IsEnabled = true;
        }
    }

    async Task PausePresence(DesktopAccount previous)
    {
        int version = accounts.Version;
        try { await previous.Connection.SetPresence(false); }
        catch (GatewayError error) when (error.SessionEnded)
        {
            if (closed || version != accounts.Version || accounts.ReturnTo != previous) return;
            accounts.Invalidate(previous.Scope, previous.Username);
            ReturnApplication.Visibility = Visibility.Collapsed;
            if (Welcome.IsEnabled)
            {
                SetAuthMode(entryMode);
                SetStatus("AccountExpired", true);
            }
        }
        catch { /* 离线时由服务端按租期收回，不能改变新账号的在线状态。 */ }
    }

    void BeginAddAccount(object sender, RoutedEventArgs e)
    {
        CloseAccountMenu();
        if (accounts.Current is not { } previous || switching) return;
        accounts.BeginAdd();
        ResetWorkspace();
        Username.Clear();
        Welcome.Visibility = Visibility.Visible;
        SetAuthMode(EntryMode.Login);
        SetStatus("AddAccount", false, previous.Connection.Origin.Authority);
        _ = PausePresence(previous);
    }

    async void CancelAddAccount(object sender, RoutedEventArgs e)
    {
        if (closed || !Welcome.IsEnabled || entryMode != EntryMode.Login || accounts.ReturnTo is not { } source) return;
        CloseHistory();
        Welcome.IsEnabled = false;
        SetStatus("Connecting");
        int version = accounts.Version;
        try
        {
            await accounts.CancelAdd();
        }
        catch (Exception error)
        {
            if (closed || version != accounts.Version) return;
            if (accounts.ReturnTo != source)
            {
                SetAuthMode(EntryMode.Login);
                SetStatus("AccountExpired", true);
            }
            else ShowError("ReturnToApp", error);
            return;
        }
        finally { Welcome.IsEnabled = true; }
        if (!closed && accounts.Current == source) EnterAccount(false);
    }

    void EnterAccount(bool changed)
    {
        sendDeadline.Clear();
        ResetWorkspace();
        ClearLoginSecrets();
        Username.Clear();
        var account = accounts.Current!;
        Welcome.Visibility = Visibility.Collapsed;
        Workspace.Visibility = SignOut.Visibility = Visibility.Visible;
        UpdateAccountLabel(account);
        LoadPreferences(account.Connection);
        SwitchList(false);
        SetStatus(changed ? "AccountSwitched" : "Connected");
        if (changed)
        {
            notice = T("AccountSwitched");
            noticeUntil = DateTime.Now.AddSeconds(3);
        }
        poll.Start();
        _ = RefreshAll(true);
    }
}
