// Created by Jobs on 2026年12月19日，星期六.
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;

namespace JobsIM;

public partial class MainWindow
{
    enum EntryMode { Login, Register, Recover }
    EntryMode entryMode;
    LoginHistory? loginHistory;
    string? filledScope;
    int historyVersion;

    void ChooseLogin(object sender, RoutedEventArgs e) => SetAuthMode(EntryMode.Login);
    void ChooseRegistration(object sender, RoutedEventArgs e) => SetAuthMode(EntryMode.Register);
    void ChooseRecovery(object sender, RoutedEventArgs e) => SetAuthMode(EntryMode.Recover);

    void SetAuthMode(EntryMode mode)
    {
        entryMode = mode;
        ClearLoginSecrets();
        bool login = mode == EntryMode.Login, recover = mode == EntryMode.Recover;
        AuthTabs.Visibility = recover ? Visibility.Collapsed : Visibility.Visible;
        AccountProgress.Visibility = login ? Visibility.Visible : Visibility.Collapsed;
        LoginAssistance.Visibility = HistoryButton.Visibility = OtpPanel.Visibility = login ? Visibility.Visible : Visibility.Collapsed;
        ConfirmationFields.Visibility = login ? Visibility.Collapsed : Visibility.Visible;
        RecoveryFields.Visibility = BackLogin.Visibility = recover ? Visibility.Visible : Visibility.Collapsed;
        LoginTab.SetResourceReference(BackgroundProperty, login ? "Tint" : "Soft");
        RegisterTab.SetResourceReference(BackgroundProperty, login ? "Soft" : "Tint");
        var adding = accounts.ReturnTo != null;
        ReturnApplication.Visibility = adding && login ? Visibility.Visible : Visibility.Collapsed;
#if DEBUG
        DebugConnection.Visibility = adding ? Visibility.Collapsed : Visibility.Visible;
#else
        ConnectionButton.Visibility = adding ? Visibility.Collapsed : Visibility.Visible;
#endif
        AuthTitle.SetResourceReference(TextBlock.TextProperty, recover ? "ForgotPassword" : adding ? "AddAccount" : "Welcome");
        PasswordLabel.SetResourceReference(TextBlock.TextProperty, recover ? "NewLoginPassword" : "Password");
        SubmitLogin.SetResourceReference(ContentProperty, recover ? "RecoverLogin" : login ? "Login" : "Register");
        UseGrant.IsChecked = false;
        ProofLabel.SetResourceReference(TextBlock.TextProperty, "RecoveryCode");
        OtpPanel.IsExpanded = false;
        if (recover && Username.Text.Length > 0) Proof.Focus();
        else Username.Focus();
    }

    void ProofTypeChanged(object sender, RoutedEventArgs e)
    {
        authId = null;
        Proof.Clear();
        ProofLabel.SetResourceReference(TextBlock.TextProperty, UseGrant.IsChecked == true ? "ResetGrant" : "RecoveryCode");
        Proof.Focus();
    }

    void ResetRequest(object sender, RoutedEventArgs e) => authId = null;

    void CloseHistory()
    {
        historyVersion++;
        AccountPopup.IsOpen = false;
        HistoryList.ItemsSource = null;
    }

    void ClearLoginSecrets()
    {
        CloseHistory();
        loginHistory = null;
        filledScope = authId = null;
        Password.Clear();
        PasswordAgain.Clear();
        Proof.Clear();
        Otp.Clear();
        Remember.IsChecked = false;
    }

    void UsernameChanged(object sender, TextChangedEventArgs e)
    {
        if (IsInitialized) ClearLoginSecrets();
    }

    async void RememberChanged(object sender, RoutedEventArgs e)
    {
        if (Remember.IsChecked == true || entryMode != EntryMode.Login || !Welcome.IsEnabled) return;
        string name = Username.Text.Trim();
        if (filledScope != null)
        {
            Password.Clear();
            filledScope = null;
        }
        if (name.Length == 0 || !HasServer()) return;
        CloseHistory();
        Welcome.IsEnabled = false;
        try
        {
            // 手输账号没有下拉记录。先核验实例，再定位要清除的本机凭据。
            if (loginHistory == null)
            {
                using var candidate = pendingLogin = NewLoginClient();
                await BootstrapLogin(candidate);
                if (closed) return;
                loginHistory = LoginHistory.For(candidate);
            }
            loginHistory.ForgetPassword(name);
        }
        catch (Exception error)
        {
            if (closed) return;
            if (loginHistory == null) ShowError("VerifyConnection", error);
            else SetStatus("VaultError", true);
        }
        finally { pendingLogin = null; Welcome.IsEnabled = true; }
    }

    void UsernameKey(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Escape) CloseHistory();
        if (e.Key != Key.Down || entryMode != EntryMode.Login) return;
        e.Handled = true;
        if (AccountPopup.IsOpen) FocusHistory();
        else OpenHistory(sender, e);
    }

    void FocusHistory()
    {
        HistoryList.SelectedIndex = 0;
        HistoryList.UpdateLayout();
        (HistoryList.ItemContainerGenerator.ContainerFromIndex(0) as ListBoxItem)?.Focus();
    }

    async void OpenHistory(object sender, RoutedEventArgs e)
    {
        if (entryMode != EntryMode.Login || client != null || !Welcome.IsEnabled || !HasServer()) return;
        if (AccountPopup.IsOpen) { CloseHistory(); return; }
        var version = ++historyVersion;
        try
        {
            using var candidate = NewLoginClient();
            await BootstrapLogin(candidate);
            if (version != historyVersion || closed || !Username.IsKeyboardFocusWithin && !HistoryButton.IsKeyboardFocusWithin) return;
            var history = LoginHistory.For(candidate);
            if (filledScope != null && history.Scope != filledScope) ClearLoginSecrets();
            loginHistory = history;
            var names = history.Names;
            if (names.Length == 0) return;
            HistoryList.ItemsSource = names;
            AccountPopup.IsOpen = true;
            if (e is KeyEventArgs) FocusHistory();
        }
        catch (Exception error)
        {
            if (!closed && version == historyVersion) ShowError("LoginHistory", error);
        }
    }

    void HistoryKey(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Escape) { CloseHistory(); Username.Focus(); e.Handled = true; }
        if (e.Key != Key.Enter || HistoryList.SelectedItem is not string name || e.OriginalSource is Button) return;
        e.Handled = true;
        FillLogin(name);
    }

    void SelectLogin(object sender, RoutedEventArgs e)
    {
        if (sender is Button { DataContext: string name }) FillLogin(name);
    }

    void FillLogin(string username)
    {
        if (loginHistory is not { } history) return;
        ClearLoginSecrets();
        Username.Text = username;
        try
        {
            loginHistory = history;
            var password = history.PasswordFor(username);
            if (password != null)
            {
                filledScope = history.Scope;
                Password.Password = password;
                Remember.IsChecked = true;
            }
            Password.Focus();
        }
        catch { SetStatus("VaultError", true); }
    }

    void RemoveLogin(object sender, RoutedEventArgs e)
    {
        if (sender is not Button { DataContext: string name } || loginHistory is not { } history) return;
        CloseHistory();
        if (!Confirm($"{T("RemoveLogin")}\n@{name}")) return;
        try
        {
            history.Remove(name);
            if (Username.Text == name) Username.Clear();
        }
        catch { SetStatus("VaultError", true); }
    }

    async void SubmitCredentials(object sender, RoutedEventArgs e)
    {
        if (client != null || !Welcome.IsEnabled || !HasServer()) return;
        CloseHistory();
        bool register = entryMode == EntryMode.Register, recover = entryMode == EntryMode.Recover;
        bool adding = accounts.ReturnTo != null;
        string username = Username.Text.Trim();
        if ((register || recover) && Password.Password != PasswordAgain.Password)
        {
            SetStatus("PasswordMismatch", true);
            PasswordAgain.Focus();
            return;
        }
        Welcome.IsEnabled = false;
        string stage = "Server";
        try
        {
            SetStatus("Connecting");
            var candidate = pendingLogin = NewLoginClient();
            var info = await BootstrapLogin(candidate);
            if (closed) return;
            if (filledScope != null && candidate.LoginScope != filledScope)
            {
                ClearLoginSecrets();
                throw new GatewayError("DEPLOYMENT_CHANGED");
            }
            stage = recover ? "RecoverLogin" : register ? "Register" : "Login";
            if (register || recover)
            {
                int minimum = !recover && info.RegistrationPasswordMinimum == 4 ? 4 : 15;
                if (Password.Password.Normalize().EnumerateRunes().Count() < minimum)
                {
                    SetStatus("Password", true, $"{minimum}–128");
                    return;
                }
                if (!Confirm($"{T(stage)} · {username}\n{candidate.Origin}")) return;
            }
            SetStatus(stage);
            if (recover)
            {
                await candidate.Recover(username, Proof.Password.Trim(), Password.Password, UseGrant.IsChecked == true,
                    authId ??= Client.Nonce());
                if (closed) return;
                accounts.Invalidate(candidate.LoginScope, username);
                SetAuthMode(EntryMode.Login);
                try
                {
                    LoginHistory.For(candidate).Invalidate(username);
                    SetStatus("RecoveryDone");
                }
                catch { SetStatus("VaultError", true); }
                return;
            }
            accounts.CheckLogin(candidate.LoginScope, username);
            await candidate.Authenticate(register, username, Password.Password, Otp.Password, authId ??= Client.Nonce());
            if (closed) return;
            var account = new DesktopAccount(candidate);
            var previous = accounts.Existing(account);
            if (previous != null && (adding && !previous.Hidden ||
                previous.HasUnsent && !Confirm("@" + previous.Username + "\n" + T("Discard"))))
            {
                authId = null;
                await candidate.Logout();
                if (!closed && adding && !previous.Hidden) SetStatus("AlreadySignedIn", true);
                return;
            }
            accounts.SignIn(account);
            pendingLogin = null;
            bool stored = true;
            try
            {
                LoginHistory.For(candidate).Record(candidate.Self!, !register && Remember.IsChecked == true ? Password.Password : null);
            }
            catch { stored = false; }
            EnterAccount(adding);
            if (!stored && client == candidate) SetStatus("VaultError", true);
        }
        catch (Exception ex)
        {
            if (closed) return;
            if (ex is GatewayError { Code: "ACCOUNT_ALREADY_ACTIVE" })
            {
                SetStatus("AlreadySignedIn", true);
                return;
            }
            if (ex is GatewayError { Code: "MFA_REQUIRED" or "MFA_INVALID" or "MFA_REPLAY" })
                OtpPanel.IsExpanded = true;
            ShowError(stage, ex);
        }
        finally
        {
            pendingLogin?.Dispose();
            pendingLogin = null;
            Welcome.IsEnabled = true;
            if (!closed && adding && client == null && accounts.ReturnTo == null)
                SetAuthMode(entryMode);
        }
    }
}
