// Created by Jobs on 2026年12月19日，星期六.
using System.Security.Cryptography;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;

namespace JobsIM;

public partial class MainWindow
{
    static string AccountFile(Client server, string name) =>
        "intent-" + Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(server.LoginScope + "\0" + name)));

    Task AccountSettings(Client live)
    {
        if (client != live || live.Self is not { } owner) return Task.CompletedTask;
        bool resumePolling = poll.IsEnabled;
        poll.Stop();
        try
        {
            var file = AccountFile(live, owner.Username);
            var ticket = WindowsVault.Read<AccountTicket>(file);
            if (ticket != null && (ticket.Final || ticket.UserId != owner.Id)) ticket = null;
            if (ticket != null && !live.OwnsTicket(ticket))
            {
                MessageBox.Show(T("SafetyReview"), T("SafetyTitle"), MessageBoxButton.OK, MessageBoxImage.Information);
                return Task.CompletedTask;
            }
            ShowAccountDialog(live, owner.Username, ticket, false);
        }
        catch { SetStatus("VaultError", true); }
        finally { if (resumePolling && client == live) poll.Start(); }
        return Task.CompletedTask;
    }

    async void CheckAccountProgress(object sender, RoutedEventArgs e)
    {
        if (client != null || !Welcome.IsEnabled || !HasServer()) return;
        var name = Username.Text.Trim();
        if (name == "") { SetStatus("Username", true); Username.Focus(); return; }
        ClearLoginSecrets();
        Welcome.IsEnabled = false;
        try
        {
            using var live = pendingLogin = NewLoginClient();
            await BootstrapLogin(live);
            if (closed) return;
            var ticket = WindowsVault.Read<AccountTicket>(AccountFile(live, name));
            if (ticket == null || ticket.Username != name || ticket.Scope != live.LoginScope)
            {
                SetStatus("SafetyEmpty");
                return;
            }
            ShowAccountDialog(live, name, ticket, true);
        }
        catch (Exception error) { if (!closed) ShowError("SafetyStatus", error); }
        finally { pendingLogin = null; Welcome.IsEnabled = true; }
    }

    void ShowAccountDialog(Client live, string username, AccountTicket? ticket, bool anonymous)
    {
        var file = AccountFile(live, username);
        var host = Application.Current.Windows.OfType<Window>().FirstOrDefault(w => w.IsActive) ?? this;
        var dialog = new Window
        {
            Title = T("SafetyTitle"), Owner = host, ShowInTaskbar = false, WindowStartupLocation = WindowStartupLocation.CenterOwner,
            Width = 494, Height = Math.Min(696, SystemParameters.WorkArea.Height - 36),
            MinWidth = 394, MinHeight = 360, FontFamily = FontFamily, FontSize = FontSize
        };
        dialog.Resources.MergedDictionaries.Add(Resources);
        dialog.SetResourceReference(BackgroundProperty, "Surface");
        dialog.SetResourceReference(ForegroundProperty, "Ink");
        var panel = new StackPanel { Margin = new Thickness(24, 20, 24, 20) };
        dialog.Content = new ScrollViewer { Content = panel, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };

        TextBlock Label(string text)
        {
            var label = new TextBlock { Text = text, Margin = new Thickness(0, 8, 0, 6), TextWrapping = TextWrapping.Wrap };
            panel.Children.Add(label);
            return label;
        }

        PasswordBox PasswordField(TextBlock label)
        {
            var input = new PasswordBox { MaxLength = 256 };
            System.Windows.Automation.AutomationProperties.SetLabeledBy(input, label);
            panel.Children.Add(input);
            return input;
        }

        Button ActionButton(string key, Panel parent)
        {
            var button = new Button
            {
                Content = new TextBlock { Text = T(key), TextAlignment = TextAlignment.Center, TextWrapping = TextWrapping.Wrap },
                Padding = new Thickness(8, 8, 8, 8), Margin = new Thickness(2, 4, 2, 4)
            };
            parent.Children.Add(button);
            return button;
        }

        var title = Label("@" + username);
        title.FontSize = 21;
        title.FontWeight = FontWeights.SemiBold;
        var choices = new UniformGrid { Columns = 3 };
        panel.Children.Add(choices);
        var change = ActionButton("SafetyPassword", choices);
        var codes = ActionButton("SafetyCodes", choices);
        var deletion = ActionButton("SafetyDelete", choices);
        var detail = Label("");
        var secretLabel = Label(T("Password"));
        var secret = PasswordField(secretLabel);
        var byCode = new CheckBox { Content = T("RecoveryCode"), Margin = new Thickness(0, 8, 0, 0) };
        byCode.SetResourceReference(ForegroundProperty, "Ink");
        panel.Children.Add(byCode);
        var nextLabel = Label(string.Format(T("NewLoginPassword"), live.NewPasswordMinimum));
        var next = PasswordField(nextLabel);
        var confirmLabel = Label(T("ConfirmLoginPassword"));
        var again = PasswordField(confirmLabel);
        var otpLabel = Label(T("Otp"));
        var otp = PasswordField(otpLabel);
        otp.MaxLength = 6;
        var feedback = Label("");
        feedback.SetResourceReference(ForegroundProperty, "Danger");
        var output = new TextBox
        {
            IsReadOnly = true, Visibility = Visibility.Collapsed, FontFamily = new FontFamily("Consolas"),
            MaxHeight = 285, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, IsUndoEnabled = false
        };
        panel.Children.Add(output);
        var submit = ActionButton("SafetyPassword", panel);
        var check = ActionButton("SafetyCheck", panel);
        var retry = ActionButton("SafetyRetry", panel);
        var cancel = ActionButton("SafetyCancelDelete", panel);
        var done = ActionButton("SafetyClose", panel);
        bool busy = false, forceLogin = false, cancellationUnknown = false;
        var action = ticket?.Deletion == true ? deletion : change;
        string? codeNonce = null;

        void ClearProofs()
        {
            secret.Clear();
            next.Clear();
            again.Clear();
            otp.Clear();
        }

        void ClearOutput()
        {
            output.Clear();
            output.Visibility = Visibility.Collapsed;
        }

        void Render()
        {
            var final = ticket?.Final == true;
            var rights = ticket is { Deletion: true, Status: "requested" or "cancel_pending" or "processing" };
            choices.Visibility = ticket == null ? Visibility.Visible : Visibility.Collapsed;
            foreach (Button button in choices.Children) button.SetResourceReference(BackgroundProperty, button == action ? "Tint" : "Soft");
            var heading = action == codes ? "SafetyCodes" : action == change ? "SafetyPassword" : "SafetyDelete";
            submit.Content = T(heading);
            submit.SetResourceReference(BackgroundProperty, action == deletion ? "Soft" : "Primary");
            if (action == deletion) submit.SetResourceReference(ForegroundProperty, "Danger");
            else submit.Foreground = Brushes.White;
            detail.Text = ticket == null ? action == change ? string.Format(T("SafetyChangeHint"), live.NewPasswordMinimum) :
                T(action == codes ? "SafetyCodesHint" : "SafetyDeleteHint") :
                T(heading) + " · " + T("Safety_" + ticket.Status);
            if (ticket?.CancelUntil != null && ticket.Status == "requested")
                detail.Text += "\n" + T("SafetyDeadline") + "  " + ticket.CancelUntil.Value.ToLocalTime().ToString("g");
            if (ticket != null && !final) detail.Text += "\n" + T("SafetyOriginal");
            secretLabel.Text = T(byCode.IsChecked == true ? "RecoveryCode" : "Password");
            secretLabel.Visibility = secret.Visibility = final || action == change ? Visibility.Collapsed : Visibility.Visible;
            byCode.Visibility = rights ? Visibility.Visible : Visibility.Collapsed;
            nextLabel.Visibility = next.Visibility = confirmLabel.Visibility = again.Visibility =
                !final && action == change ? Visibility.Visible : Visibility.Collapsed;
            otpLabel.Visibility = otp.Visibility = !final && (action == deletion || action == change && live.Self?.Admin == true) && byCode.IsChecked != true ? Visibility.Visible : Visibility.Collapsed;
            submit.Visibility = ticket == null ? Visibility.Visible : Visibility.Collapsed;
            retry.Visibility = ticket?.Status is "unknown" or "pending" ? Visibility.Visible : Visibility.Collapsed;
            check.Visibility = ticket != null && !final ? Visibility.Visible : Visibility.Collapsed;
            cancel.Visibility = ticket?.Cancellable == true && !cancellationUnknown ? Visibility.Visible : Visibility.Collapsed;
        }

        void Choose(object sender, RoutedEventArgs args)
        {
            action = (Button)sender;
            ClearProofs();
            ClearOutput();
            feedback.Text = "";
            codeNonce = null;
            Render();
        }

        async void Perform(object sender, RoutedEventArgs args)
        {
            if (busy || closed || !anonymous && client != live) return;
            if (action != change && secret.Password.Length == 0) { secret.Focus(); return; }
            if (action == change && (next.Password != again.Password || !Client.ValidPassword(next.Password, live.NewPasswordMinimum)))
            {
                feedback.Text = next.Password != again.Password ? T("PasswordMismatch") :
                    Client.CommonPassword(next.Password) ? T("WeakPassword") : nextLabel.Text;
                return;
            }
            if (!anonymous && action != codes && accounts.Current?.HasUnsent == true && !Confirm(T("Discard"))) return;
            if (sender != check)
            {
                string warning = sender == cancel ? T("SafetyCancelDelete") : sender == retry ? T("SafetyRetry") : detail.Text;
                if (MessageBox.Show(dialog, warning + "\n@" + username, dialog.Title, MessageBoxButton.OKCancel,
                        MessageBoxImage.Warning, MessageBoxResult.Cancel) != MessageBoxResult.OK) return;
            }
            busy = true;
            panel.IsEnabled = false;
            feedback.Text = T("Connecting");
            ClearOutput();
            bool initial = ticket == null;
            try
            {
                if (action == codes)
                {
                    var issued = await live.GenerateRecoveryCodes(secret.Password, codeNonce ??= Client.Nonce());
                    if (closed || client != live) return;
                    codeNonce = null;
                    feedback.Text = T("SafetyCodesOnce");
                    output.Text = string.Join(Environment.NewLine, issued);
                    output.Visibility = Visibility.Visible;
                    return;
                }
                ticket ??= live.NewAccountTicket(action == deletion);
                if (sender == cancel) ticket = ticket.PrepareCancellation();
                WindowsVault.Write(file, ticket);
                if (sender == cancel || sender == check && (byCode.IsChecked == true || ticket.Status is "requested" or "cancel_pending"))
                {
                    cancellationUnknown = sender == cancel;
                    ticket = await live.DeletionRights(ticket, secret.Password, otp.Password, byCode.IsChecked == true, sender == cancel);
                }
                else ticket = await live.AccountRequest(ticket, secret.Password, next.Password, otp.Password, sender != check);
                cancellationUnknown = false;
                forceLogin = !anonymous && live.OwnsTicket(ticket) && ticket.Status != "retired";
                try
                {
                    if (ticket.Status is "changed" or "requested" or "processing" or "completed" or "cancelled" or "cancel_pending")
                    {
                        var history = LoginHistory.For(live);
                        if (ticket.Status == "completed") history.Remove(username, ticket.UserId);
                        else history.Invalidate(username, ticket.UserId);
                    }
                }
                finally { WindowsVault.Write(file, ticket); }
                feedback.Text = forceLogin ? T("SafetyReview") : "";
            }
            catch (GatewayError error)
            {
                if ((anonymous && ticket?.Status == "unknown" && error.Status == 404 &&
                        error.Code is "ACCOUNT_DELETION_NOT_FOUND" or "PASSWORD_CHANGE_OPERATION_NOT_FOUND") ||
                    (initial && action != codes && error.Status is 400 or 403 or 429))
                {
                    try { WindowsVault.Delete(file); }
                    catch { feedback.Text = T("VaultError"); return; }
                    ticket = null;
                    if (anonymous) { busy = false; dialog.Close(); SetStatus("SafetyEmpty"); return; }
                }
                feedback.Text = T("Failed") + " · " + error.Code;
            }
            catch (Exception error)
            {
                feedback.Text = T(error is CryptographicException or UnauthorizedAccessException ? "VaultError" : "SafetyUnknown");
            }
            finally
            {
                ClearProofs();
                busy = false;
                panel.IsEnabled = true;
                Render();
            }
        }

        byCode.Click += (_, _) => { ClearProofs(); Render(); };
        change.Click += Choose;
        deletion.Click += Choose;
        codes.Click += Choose;
        submit.Click += Perform;
        check.Click += Perform;
        retry.Click += Perform;
        cancel.Click += Perform;
        done.Click += (_, _) => dialog.Close();
        dialog.Deactivated += (_, _) => ClearOutput();
        dialog.Closing += (_, args) => args.Cancel = busy;
        dialog.Closed += (_, _) => { ClearProofs(); ClearOutput(); };
        Render();
        dialog.ShowDialog();
        if (forceLogin && client == live)
        {
            ClearSession();
            if (host != this && host.IsVisible) host.Close();
            SetStatus("SafetyReview");
        }
    }
}
