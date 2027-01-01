// Created by Jobs on 2026年12月25日，星期五.
using System.Diagnostics;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;

namespace JobsIM;

public partial class MainWindow
{
    int minimumPassword = 15;
    int registrationRevision;
    string? captchaScope;
    RegistrationImage? captcha;
    bool captchaBusy;

    // 浏览器打开同一已核验实例的公共找回页，不带账号、地址、密码或会话。
    async void ChooseRecovery(object sender, RoutedEventArgs e)
    {
        if (client != null || !Welcome.IsEnabled || !HasServer()) return;
        Welcome.IsEnabled = false;
        try
        {
            using var peer = pendingLogin = NewLoginClient();
            var info = await BootstrapLogin(peer);
            if (closed) return;
            var url = peer.AccountHelp(info.Features);
            Process.Start(new ProcessStartInfo(url.AbsoluteUri) { UseShellExecute = true });
        }
        catch (Exception ex) { if (!closed) ShowError("ForgotPassword", ex); }
        finally { pendingLogin = null; Welcome.IsEnabled = true; }
    }

    async void LoadRegistrationPolicy()
    {
        minimumPassword = 15;
        var revision = ++registrationRevision;
        if (string.IsNullOrWhiteSpace(Address.Text) && accounts.ReturnTo == null) return;
        try
        {
            using var peer = NewLoginClient();
            var info = await BootstrapLogin(peer);
            if (!closed && client == null && revision == registrationRevision && entryMode == EntryMode.Register)
            {
                ApplyRegistrationPolicy(info);
                if (CaptchaPanel.IsVisible) await LoadCaptcha(peer, revision);
            }
        }
        catch (Exception ex)
        {
            if (!closed && revision == registrationRevision) ShowError("VerifyConnection", ex);
        }
    }

    void ApplyRegistrationPolicy(Instance info)
    {
        minimumPassword = info.PasswordMinimum();
        RefreshPasswordFeedback();
        if (info.Features.GetValueOrDefault("registration_captcha")) CaptchaPanel.Visibility = Visibility.Visible;
        else ResetCaptcha();
        UpdateCredentialInputs();
    }

    void ResetCaptcha()
    {
        captcha = null;
        captchaScope = null;
        captchaBusy = false;
        CaptchaPanel.Visibility = Visibility.Collapsed;
        CaptchaPicture.Source = null;
        CaptchaInput.Clear();
        UpdateCredentialInputs();
    }

    void ReloadCaptcha(object sender, RoutedEventArgs e)
    {
        if (!captchaBusy && Welcome.IsEnabled) LoadRegistrationPolicy();
    }

    async Task LoadCaptcha(Client peer, int revision)
    {
        if (captchaBusy) return;
        captchaBusy = true;
        var previous = captcha?.CaptchaId;
        captcha = null;
        CaptchaInput.Clear();
        CaptchaPicture.Source = null;
        UpdateCredentialInputs();
        try
        {
            var next = await peer.Captcha(previous);
            if (closed || revision != registrationRevision || client != null || entryMode != EntryMode.Register) return;
            var bitmap = new System.Windows.Media.Imaging.BitmapImage();
            using var input = new System.IO.MemoryStream(Convert.FromBase64String(next.ImageBase64));
            bitmap.BeginInit();
            bitmap.CacheOption = System.Windows.Media.Imaging.BitmapCacheOption.OnLoad;
            bitmap.StreamSource = input;
            bitmap.EndInit();
            bitmap.Freeze();
            captchaScope = peer.LoginScope;
            captcha = next;
            CaptchaPicture.Source = bitmap;
        }
        finally
        {
            if (revision == registrationRevision) { captchaBusy = false; UpdateCredentialInputs(); }
        }
    }

    void CaptchaChanged(object sender, TextChangedEventArgs e)
    {
        if (IsInitialized) UpdateCredentialInputs();
    }

    void UpdateCredentialInputs()
    {
        if (SubmitLogin == null) return;
        using var secret = Password.SecurePassword;
        using var confirmation = PasswordAgain.SecurePassword;
        using var otp = Otp.SecurePassword;
        bool password = secret.Length > 0;
        bool username = Username.Text.Length > 0;
        UsernameIcon.Visibility = username ? Visibility.Collapsed : Visibility.Visible;
        PasswordIcon.Visibility = password ? Visibility.Collapsed : Visibility.Visible;
        ConfirmIcon.Visibility = confirmation.Length > 0 ? Visibility.Collapsed : Visibility.Visible;
        OtpIcon.Visibility = otp.Length > 0 ? Visibility.Collapsed : Visibility.Visible;
        CaptchaIcon.Visibility = CaptchaInput.Text.Length > 0 ? Visibility.Collapsed : Visibility.Visible;
        string? imageCode = CaptchaPanel.Visibility != Visibility.Visible ? null :
            captcha == null ? "" : CaptchaInput.Text.Trim();
        SubmitLogin.IsEnabled = Client.CanSubmitCredentials(Username.Text, password,
            entryMode == EntryMode.Register, confirmation.Length > 0, imageCode);
        SubmitLogin.SetResourceReference(BackgroundProperty, SubmitLogin.IsEnabled ? "Primary" : "Line");
    }

    void ClearRegistrationField(object sender, RoutedEventArgs e)
    {
        var input = sender is Button { Tag: "PasswordAgain" } ? PasswordAgain : Password;
        input.Clear();
        input.Focus();
        ResetRequest(input, e);
    }

    void ResetRequest(object sender, RoutedEventArgs e)
    {
        authId = null;
        if (!IsInitialized) return;
        UpdateCredentialInputs();
        if (sender == Otp) return;
        if (sender == Password) MarkPassword(false, "");
        MarkPassword(true, "");
    }

    void MarkPassword(bool again, string message)
    {
        var label = again ? PasswordAgainFeedback : PasswordFeedback;
        var border = again ? PasswordAgainOutline : PasswordOutline;
        label.Text = message;
        label.Visibility = message.Length == 0 ? Visibility.Collapsed : Visibility.Visible;
        if (message.Length > 0) border.SetResourceReference(Border.BorderBrushProperty, "Danger");
        else border.BorderBrush = Brushes.Transparent;
    }

    string PasswordError(PasswordBox box, string? expected = null)
    {
        var warning = Client.PasswordWarning(box.Password, minimumPassword, expected);
        return warning == "" ? "" : string.Format(T(warning), minimumPassword);
    }

    void RefreshPasswordFeedback()
    {
        if (entryMode != EntryMode.Register) return;
        if (PasswordFeedback.Visibility == Visibility.Visible)
            MarkPassword(false, PasswordError(Password));
        if (PasswordAgainFeedback.Visibility == Visibility.Visible)
            MarkPassword(true, PasswordError(PasswordAgain, Password.Password));
    }

    void ConfirmFocused(object sender, KeyboardFocusChangedEventArgs e)
    {
        if (entryMode == EntryMode.Register) MarkPassword(false, PasswordError(Password));
    }

    void ConfirmBlurred(object sender, KeyboardFocusChangedEventArgs e)
    {
        if (entryMode != EntryMode.Register || PasswordAgain.Password.Length == 0 ||
            e.NewFocus is Button { Tag: "PasswordAgain" } || e.NewFocus == SubmitLogin) return;
        MarkPassword(true, PasswordError(PasswordAgain, Password.Password));
    }

    bool ValidateRegistration()
    {
        var first = PasswordError(Password);
        var second = PasswordError(PasswordAgain, Password.Password);
        MarkPassword(false, first);
        MarkPassword(true, second);
        if (first.Length != 0 || second.Length != 0)
        {
            (first.Length != 0 ? PasswordFeedback : PasswordAgainFeedback).BringIntoView();
            return false;
        }
        return true;
    }
}
