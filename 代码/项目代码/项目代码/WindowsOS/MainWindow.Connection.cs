// Created by Jobs on 2026年12月19日，星期六.
using System.IO;
using System.Text.Json;
using System.Windows;
using System.Windows.Controls;
using Microsoft.Win32;

namespace JobsIM;

public partial class MainWindow
{
    LoginConnection? savedConnection;
    Guid? expectedInstance;
    byte[]? loginCA;
    string? caLabel;
    bool fromDeployment, invalidDeployment;
    Client? pendingLogin;

    void ConfigureLogin()
    {
        SetAuthMode(EntryMode.Login);
#if DEBUG
        Title += " · Debug";
        ConnectionButton.Visibility = ConnectionCommands.Visibility = Visibility.Collapsed;
        ConnectionPage.Content = null;
        DebugConnection.Content = ConnectionFields;
        DebugConnection.Visibility = Visibility.Visible;
        try
        {
            using var resource = typeof(MainWindow).Assembly.GetManifestResourceStream(DebugDeployment.Resource);
            var bundled = DebugDeployment.Load(resource);
            if (bundled != null)
            {
                SetConnection(new(bundled.Url, bundled.DeploymentId, bundled.Authority));
                fromDeployment = true;
            }
        }
        catch { invalidDeployment = true; }
#else
        try
        {
            savedConnection = WindowsVault.Read<LoginConnection>("connection");
            SetConnection(savedConnection);
        }
        catch { invalidDeployment = true; }
#endif
        ShowConnection();
        Loaded += (_, _) => Username.Focus();
    }

    void SetConnection(LoginConnection? connection)
    {
        Address.Text = connection?.Url ?? "";
        ResetConnection();
        expectedInstance = connection?.DeploymentId;
        loginCA = connection?.Authority;
        ShowConnection();
    }

    void ResetConnection()
    {
        registrationRevision++;
        ResetCaptcha();
        fromDeployment = invalidDeployment = false;
        loginCA = null;
        expectedInstance = null;
        caLabel = null;
        Username.Clear();
        ClearLoginSecrets();
    }

    Client NewLoginClient()
    {
        if (accounts.ReturnTo is not { } source)
            return new(Address.Text, authority: loginCA, deployment: expectedInstance);
        var connection = source.Connection.VerifiedConnection;
        return new(connection.Url, authority: connection.Authority, deployment: connection.DeploymentId);
    }

    async Task<Instance> BootstrapLogin(Client candidate)
    {
        var info = await candidate.Bootstrap();
        accounts.CheckConnection(candidate.LoginScope);
        return info;
    }

    void ShowConnection()
    {
        CaLabel.Text = (fromDeployment ? T("AutoConfig") + " · " : "") +
            (loginCA == null ? T("SystemCA") : caLabel ?? "ca.crt");
        CaLabel.ToolTip = CaLabel.Text;
        if (invalidDeployment) SetStatus("InvalidDeployment", true);
        else if (fromDeployment) SetStatus("AutoConfig");
        else SetStatus(string.IsNullOrWhiteSpace(Address.Text) ? "LoginSettings" : "Welcome");
    }

    void ServerChanged(object sender, TextChangedEventArgs e)
    {
        if (IsInitialized) ClearCA(sender, e);
    }

    void ClearCA(object sender, RoutedEventArgs e)
    {
        ResetConnection();
        ShowConnection();
    }

    static OpenFileDialog CertificatePicker() => new()
    {
        Filter = "CA (*.crt;*.pem;*.cer;*.der)|*.crt;*.pem;*.cer;*.der",
        CheckFileExists = true
    };

    void ChooseCA(object sender, RoutedEventArgs e)
    {
        var pick = CertificatePicker();
        if (pick.ShowDialog(this) != true) return;
        try
        {
            var certificate = LoginConnection.ReadCA(pick.FileName);
            ResetConnection();
            loginCA = certificate;
            caLabel = Path.GetFileName(pick.FileName);
            ShowConnection();
        }
        catch { SetStatus("InvalidDeployment", true); }
    }

    void ImportConnection(object sender, RoutedEventArgs e)
    {
        var pick = new OpenFileDialog { Title = T("ImportConnection"), Filter = "JSON (*.json)|*.json", CheckFileExists = true };
        if (pick.ShowDialog(this) != true) return;
        try
        {
            var data = LoginConnection.ReadFile(pick.FileName, 4096);
            byte[]? certificate = null;
            using var descriptor = JsonDocument.Parse(data);
            if (descriptor.RootElement.TryGetProperty("caSha256", out var hash) && hash.ValueKind == JsonValueKind.String)
            {
                var ca = CertificatePicker();
                ca.Title = T("ChooseCA");
                ca.InitialDirectory = Path.GetDirectoryName(pick.FileName);
                if (ca.ShowDialog(this) != true) return;
                certificate = LoginConnection.ReadCA(ca.FileName);
            }
            var imported = LoginConnection.Import(data, certificate);
            if (Confirm($"{T("ImportConnection")}\n{imported.Url}")) SetConnection(imported);
        }
        catch { SetStatus("InvalidDeployment", true); }
    }

    void EditConnection(object sender, RoutedEventArgs e)
    {
        ClearLoginSecrets();
        ConnectionButton.Visibility = LoginFields.Visibility = Visibility.Collapsed;
        ConnectionPage.Visibility = Visibility.Visible;
        AuthTitle.SetResourceReference(TextBlock.TextProperty, "LoginSettings");
        Address.Focus();
    }

    void CancelConnection(object sender, RoutedEventArgs e)
    {
        SetConnection(savedConnection);
        ConnectionPage.Visibility = Visibility.Collapsed;
        ConnectionButton.Visibility = LoginFields.Visibility = Visibility.Visible;
        SetAuthMode(EntryMode.Login);
        Username.Focus();
    }

    async void SaveConnection(object sender, RoutedEventArgs e)
    {
        if (!Welcome.IsEnabled || client != null) return;
        Welcome.IsEnabled = false;
        try
        {
            SetStatus("Connecting");
            using var candidate = pendingLogin = NewLoginClient();
            await candidate.Bootstrap();
            if (closed) return;
            var verified = candidate.VerifiedConnection;
            WindowsVault.Write("connection", verified);
            savedConnection = verified;
            CancelConnection(sender, e);
            SetStatus("Connected");
        }
        catch (Exception ex) { if (!closed) ShowError("VerifyConnection", ex); }
        finally { pendingLogin = null; Welcome.IsEnabled = true; }
    }

    bool HasServer()
    {
        if (!string.IsNullOrWhiteSpace(Address.Text)) return true;
#if DEBUG
        DebugConnection.IsExpanded = true;
        Address.Focus();
#else
        EditConnection(this, new RoutedEventArgs());
#endif
        SetStatus("LoginSettings");
        return false;
    }
}
