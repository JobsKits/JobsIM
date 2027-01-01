// Created by Jobs on 2026年12月19日，星期六.
using System.Windows;
using System.Windows.Controls;
using Windows.Devices.Geolocation;

namespace JobsIM;

public partial class MainWindow
{
    readonly Dictionary<(Client, string), long> sendDeadline = new();
    event Action? refreshCodeButtons;

    async Task EditBindings(Client live, int revision)
    {
        var policy = await live.BindingPolicy();
        if (!Active(live, revision)) return;
        var bindings = await live.Bindings();
        if (!Active(live, revision)) return;
        foreach (var (kind, feature, title) in new[] {
            ("email", "email_otp", "BindEmail"), ("phone", "sms_otp", "BindPhone") })
        {
            if (!policy.Features.GetValueOrDefault(feature)) continue;
            var values = kind == "email" ? bindings.Email : bindings.Phone;
            if (values.Length > 0) Note("✓ " + T(title) + " · " + T("ContactVerified"), true);
            else ContactEditor(live, revision, bindings, kind, T(title), "", true, true);
        }
    }

    async Task EditProfile(Client live, int revision)
    {
        var profile = await live.Profile();
        if (!Active(live, revision)) return;
        Note("@" + profile.Username, true);
        var identifier = Field(P("profileUID"), profile.Id);
        identifier.IsReadOnly = true;
        if (profile.CreatedAt is { } created) Note(P("profileRegisteredAt") + "  ·  " + created.LocalDateTime.ToString("g"));
        var fields = new Dictionary<string, TextBox>
        {
            ["displayName"] = Field(P("displayName"), profile.DisplayName),
            ["signature"] = Field(P("profileSignature"), profile.Signature),
            ["birthday"] = Field(P("profileBirthday") + "   YYYY-MM-DD", profile.Birthday ?? ""),
            ["address"] = Field(P("profileAddress"), profile.Address ?? "")
        };
        var original = profile.Fields;
        Command(P("save"), async () =>
        {
            var patch = fields.Where(item => item.Value.Text.Trim() != original[item.Key])
                .ToDictionary(item => item.Key, item => item.Value.Text.Trim());
            if (patch.Count == 0) return;
            var result = await live.Profile(patch);
            if (!Active(live, revision)) return;
            UpdateAccountLabel(accounts.Current!);
            original = result.Fields;
            foreach (var (key, field) in fields) field.Text = original[key];
            Result("profileUpdated");
        }, true);

        var details = await live.Details();
        if (!Active(live, revision)) return;
        var bindings = await live.Bindings();
        if (!Active(live, revision)) return;
        var policy = await live.BindingPolicy();
        if (!Active(live, revision)) return;
        var smsEnabled = policy.Features.GetValueOrDefault("sms_otp");
        Note(P("profileContactSection"), true);
        foreach (var (kind, label, list, verified) in new[]
            {
                ("email", "profileAddEmail", details.Emails, bindings.Email),
                ("phone", "profileAddPhone", details.Phones, bindings.Phone)
            })
        {
            foreach (var value in verified.Select(item => item.Value).Concat(list).Distinct(StringComparer.Ordinal))
                ContactEditor(live, revision, bindings, kind, P(label), value, smsEnabled);
            ContactEditor(live, revision, bindings, kind, P(label), "", smsEnabled);
        }
    }

    void ContactEditor(Client live, int revision, ContactBindings bindings, string kind, string label, string original, bool smsEnabled, bool standalone = false)
    {
        bool saved = original.Length != 0;
        bool verified = saved && bindings.Verified(kind, original);
        var parts = original.Split('@', 2);
        var title = Note(saved ? original : label, true);
        var (region, localNumber) = CallingRegion.Default().Split(kind == "phone" ? original : "");
        var initialCode = region.Code;
        Action? regionChanged = null;
        var input = new TextBox { Text = kind == "phone" ? localNumber : parts[0] };
        var domain = new TextBox { Text = parts.ElementAtOrDefault(1) ?? "" };
        System.Windows.Automation.AutomationProperties.SetLabeledBy(input, title);
        if (kind == "email")
        {
            System.Windows.Automation.AutomationProperties.SetName(input, T("MailLocalLabel"));
            System.Windows.Automation.AutomationProperties.SetName(domain, T("MailDomainLabel"));
            var grid = new Grid();
            grid.ColumnDefinitions.Add(new());
            grid.ColumnDefinitions.Add(new() { Width = GridLength.Auto });
            grid.ColumnDefinitions.Add(new());
            var separator = new TextBlock { Text = "@", Margin = new Thickness(8, 0, 8, 0) };
            Grid.SetColumn(separator, 1);
            Grid.SetColumn(domain, 2);
            grid.Children.Add(input);
            grid.Children.Add(separator);
            grid.Children.Add(domain);
            SectionBody.Children.Add(grid);
        }
        else
        {
            var phone = new DockPanel();
            var prefix = new Button { Margin = new Thickness(0, 0, 8, 0), MinWidth = 88 };
            DockPanel.SetDock(prefix, Dock.Left);
            void UpdatePrefix()
            {
                var locale = Languages.SelectedIndex == 0 ? LocaleColumn() : Languages.SelectedIndex;
                prefix.Content = region.Flag + "  " + region.Prefix + " ▾";
                prefix.ToolTip = region.Name(locale);
                System.Windows.Automation.AutomationProperties.SetName(prefix,
                    T("CallingRegion") + " " + region.Name(locale) + " " + region.Prefix);
            }
            UpdatePrefix();
            prefix.Click += (_, _) =>
            {
                if (SelectCallingRegion(region) is not { } chosen || chosen == region || !Active(live, revision)) return;
                region = chosen;
                UpdatePrefix();
                regionChanged?.Invoke();
                input.Focus();
            };
            input.TextChanged += (_, _) =>
            {
                var number = input.Text.Trim();
                if (!number.StartsWith('+') && !number.StartsWith("00", StringComparison.Ordinal)) return;
                var parsed = region.Split(number);
                if (parsed.National == number) return;
                region = parsed.Region;
                UpdatePrefix();
                input.Text = parsed.National;
                input.CaretIndex = input.Text.Length;
            };
            phone.Children.Add(prefix);
            phone.Children.Add(input);
            SectionBody.Children.Add(phone);
        }
        bool Unchanged() => saved && (kind == "phone"
            ? input.Text == localNumber && region.Code == initialCode
            : input.Text == parts[0] && domain.Text == (parts.ElementAtOrDefault(1) ?? ""));
        string Value() => kind == "email" ? Client.EmailAddress(input.Text, domain.Text) :
            Unchanged() ? original : region.International(input.Text);
        var badge = Note("✓ " + T("ContactVerified"));
        badge.SetResourceReference(ForegroundProperty, "Accent");
        var save = Command(saved ? P("save") : label, async () =>
        {
            var replacement = Value();
            if (replacement.Length == 0 || original == replacement) return;
            if (verified && !Confirm(original + " → " + replacement)) return;
            await live.Details(kind, replacement, previousValue: saved ? original : null);
            if (Active(live, revision)) ReloadSection();
        });
        if (standalone) save.Visibility = Visibility.Collapsed;
        if (saved) Command(P("profileClearBirthday") + " · " + original, async () =>
        {
            if (!Confirm(P("profileClearBirthday") + " · " + original)) return;
            await live.Details(kind, original, true);
            if (Active(live, revision)) ReloadSection();
        });
        bool available = bindings.Delivery.GetValueOrDefault(kind);
        bool preview = !available && kind == "phone" && smsEnabled;
        if (standalone && !available && !preview) Note(T("Failed"));
        VerificationRequest? pending = null;
        Button? send = null, verify = null;
        TextBox? code = null;
        void Refresh()
        {
            badge.Visibility = Unchanged() && verified ? Visibility.Visible : Visibility.Collapsed;
            save.IsEnabled = !Unchanged();
            if (send != null && code != null && verify != null)
            {
                send.Visibility = !saved || Unchanged() ? Visibility.Visible : Visibility.Collapsed;
                code.Visibility = verify.Visibility = pending == null ? Visibility.Collapsed : Visibility.Visible;
            }
        }
        if ((available || preview) && !verified)
        {
            var key = (live, kind);
            var timer = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromMilliseconds(250) };
            void Tick()
            {
                var remaining = (sendDeadline.GetValueOrDefault(key) - Environment.TickCount64 + 999) / 1000;
                send!.IsEnabled = remaining <= 0;
                send.Content = remaining > 0 ? $"{remaining} s" : T("SendContactCode");
                if (remaining <= 0) timer.Stop();
            }
            void SyncDeadline()
            {
                Tick();
                if (sendDeadline.GetValueOrDefault(key) > Environment.TickCount64) timer.Start();
            }
            timer.Tick += (_, _) => Tick();
            send = Command(T("SendContactCode"), async () =>
            {
                if (saved && !Unchanged()) return;
                pending = null;
                code!.Clear();
                Refresh();
                if (sendDeadline.GetValueOrDefault(key) > Environment.TickCount64) return;
                var request = await live.StartBinding(kind, Value());
                if (!Active(live, revision)) return;
                sendDeadline[key] = Environment.TickCount64 + 60000;
                refreshCodeButtons?.Invoke();
                pending = request;
                Refresh();
                if (SystemParameters.ClientAreaAnimation)
                    code.BeginAnimation(OpacityProperty, new System.Windows.Media.Animation.DoubleAnimation(0, 1, TimeSpan.FromMilliseconds(180)));
                code.Focus();
                code.BringIntoView();
            });
            send.Unloaded += (_, _) => { refreshCodeButtons -= SyncDeadline; timer.Stop(); };
            send.Loaded += (_, _) => { refreshCodeButtons += SyncDeadline; SyncDeadline(); };
            SectionBody.Children.Remove(send);
            var row = new DockPanel { Margin = new Thickness(0, 10, 0, 4) };
            DockPanel.SetDock(send, Dock.Right);
            send.Margin = new Thickness(8, 0, 0, 0);
            row.Children.Add(send);
            var labelCode = T(preview ? "SmsTestCode" : "ContactCode");
            code = new TextBox { MaxLength = preview ? 128 : 6, ToolTip = labelCode, MinHeight = 36 };
            System.Windows.Automation.AutomationProperties.SetName(code, labelCode);
            row.Children.Add(code);
            SectionBody.Children.Add(row);
            verify = Command(T("CheckContactCode"), async () =>
            {
                if (pending == null || saved && !Unchanged()) return;
                var result = await live.VerifyBinding(pending.ChallengeId, code.Text.Trim());
                if (!Active(live, revision)) return;
                if (result.Simulated)
                {
                    pending = null;
                    Refresh();
                    input.IsEnabled = false;
                    row.Visibility = Visibility.Collapsed;
                    timer.Stop();
                    Note(T("SmsPreview"));
                    return;
                }
                if (!result.Verified(kind, Value())) throw new GatewayError("INVALID_RESPONSE");
                pending = null;
                ReloadSection();
            }, true);
        }
        void InvalidateChallenge()
        {
            pending = null;
            code?.Clear();
            Refresh();
        }
        regionChanged = InvalidateChallenge;
        input.TextChanged += (_, _) => InvalidateChallenge();
        domain.TextChanged += (_, _) => InvalidateChallenge();
        Refresh();
    }

    async Task PrivacyPreferences(Client live, int revision)
    {
        foreach (var invitations in new[] { false, true })
        {
            var value = await live.Privacy(invitations);
            if (!Active(live, revision)) return;
            Toggle(P(invitations ? "inviteConfirm" : "usernameSearchAllowed"), value,
                update => live.Privacy(invitations, update));
        }
        var shared = await live.Location();
        if (!Active(live, revision)) return;
        Note(P("shareLocation"), true);
        Note(P("shareLocationHint"));
        if (shared.Enabled)
        {
            Note(shared.Region!);
            Command(P("profileClearBirthday"), async () =>
            {
                await live.Location(revoke: true);
                if (Active(live, revision)) ReloadSection();
            });
        }
        var region = Field(P("city"), shared.Region ?? "");
        Command(P("profileLocateAddress"), async () =>
        {
            string name = region.Text.Trim();
            if (name.Length == 0) { region.Focus(); return; }
            if (!Confirm(P("shareLocationHint") + "\n" + name)) return;
            var status = await Geolocator.RequestAccessAsync();
            if (!Active(live, revision)) return;
            if (status != GeolocationAccessStatus.Allowed) { Result("locationPermissionRequired"); return; }
            Geoposition position;
            try
            {
                var sensor = new Geolocator { DesiredAccuracy = PositionAccuracy.Default };
                position = await sensor.GetGeopositionAsync(TimeSpan.FromMinutes(2), TimeSpan.FromSeconds(20));
            }
            catch (Exception) { if (Active(live, revision)) Result("locationUnavailable"); return; }
            if (!Active(live, revision)) return;
            var point = position.Coordinate.Point.Position;
            await live.Location(region: name, latitude: point.Latitude, longitude: point.Longitude);
            if (Active(live, revision)) ReloadSection();
        }, true);
    }

    async Task DevicePreferences(Client live, int revision)
    {
        var devices = await live.Devices();
        if (!Active(live, revision)) return;
        foreach (var device in devices.Items.OrderByDescending(d => d.DeviceId == devices.CurrentDeviceId))
        {
            bool local = device.DeviceId == devices.CurrentDeviceId;
            Note(device.Name + (local ? "  ·  " + P("currentDevice") : ""), true);
            Note(P("deviceIdentifier") + "   " + device.DeviceId);
            Note(P("deviceLoginTime") + "   " + device.CreatedAt.LocalDateTime.ToString("g"));
            Note(P("deviceExpiryTime") + "   " + device.ExpiresAt.LocalDateTime.ToString("g"));
            if (!local) Command(P("revokeDevice"), async () =>
            {
                if (!Confirm(device.Name + "\n" + P("deviceRevokeRequiresSignIn"))) return;
                await live.Revoke(device.DeviceId);
                if (Active(live, revision)) ReloadSection();
            });
        }
        var list = await live.SealedDevices();
        if (!Active(live, revision)) return;
        Note(T("sealedDevices"), true);
        foreach (var device in list.Items.Concat(list.Changes).Distinct())
        {
            bool own = list.Current.Kid == device.Kid;
            bool verify = list.Changes.Contains(device);
            Note((own ? P("currentDevice") : device.UserId) + " · " + T("sealed_" + device.Status), true);
            Note(device.Kid).TextWrapping = TextWrapping.Wrap;
            if (own || list.Current.Status != "active" || device.Status == "revoked") continue;
            string title = verify ? T("sealedVerify") : device.Status == "pending" ? T("sealedApprove") : P("revokeDevice");
            Command(title, async () =>
            {
                if (!Confirm(title + "\n" + T("sealedCompare") + "\n" + device.UserId + "\n" + device.Kid)
                    || !Active(live, revision)) return;
                await live.ReviewKey(device, verify);
                if (!Active(live, revision)) return;
                if (verify)
                {
                    // 游标已越过先前未信任的密文，确认后在本机重新打开，不重新提交消息。
                    foreach (var state in threads.Values.Where(t => t.Verified).ToArray())
                    {
                        foreach (var line in state.Lines.Values.Where(l => l.AwaitingVerification != null).ToArray())
                        {
                            var source = line with { Text = line.AwaitingVerification!, Marker = null, AwaitingVerification = null };
                            var opened = await live.OpenMessage(source);
                            if (!Active(live, revision)) return;
                            if (state.Verified && state.Lines.GetValueOrDefault(line.Id) == line)
                            {
                                state.Lines[line.Id] = opened;
                                state.Changed = true;
                            }
                        }
                    }
                    RenderList();
                    RenderChat(false);
                }
                ReloadSection();
            });
        }
    }

    void ContactPreferences(Client live, int revision)
    {
        if (people.Count == 0) Note(P("empty"));
        foreach (var peer in people.Values.OrderByDescending(p => preferences.Stars.Contains(p.Id)).ThenBy(p => p.Label))
        {
            bool starred = preferences.Stars.Contains(peer.Id);
            Note((starred ? "★  " : "") + peer.Label + "   ·   " + ContactLabel(peer), true);
            var actions = new WrapPanel();
            SectionBody.Children.Add(actions);
            void AddAction(string label, Func<Task> handler)
            {
                var button = Command(label, handler);
                SectionBody.Children.Remove(button);
                button.Margin = new Thickness(0, 4, 8, 4);
                actions.Children.Add(button);
            }
            AddAction(P(starred ? "unstarContact" : "starContact"), () =>
            {
                var stars = preferences.Stars.ToHashSet();
                if (starred) stars.Remove(peer.Id);
                else stars.Add(peer.Id);
                StorePreferences(live, preferences with { Stars = stars });
                ReloadSection();
                return Task.CompletedTask;
            });
            AddAction(P("block") + " / " + P("unblock"), async () =>
            {
                var relationship = await live.ContactState(peer.Id);
                if (!Active(live, revision)) return;
                string action = P(relationship.BlockedByMe ? "unblock" : "block");
                if (!Confirm(action + "  @" + peer.Username)) return;
                await live.Block(peer.Id, !relationship.BlockedByMe);
                if (!Active(live, revision)) return;
                await RefreshAll(true);
                if (Active(live, revision)) Result("done");
            });
            AddAction(P("removeContact"), async () =>
            {
                if (!Confirm("@" + peer.Username + "\n" + P("removeContactWarning"))) return;
                await live.RemoveContact(peer.Id);
                if (!Active(live, revision)) return;
                people.Remove(peer.Id);
                var stars = preferences.Stars.ToHashSet();
                if (stars.Remove(peer.Id)) StorePreferences(live, preferences with { Stars = stars });
                RenderList();
                if (Active(live, revision)) ReloadSection();
            });
        }
    }

    async Task MyReports(Client live, int revision)
    {
        var users = people.Values.OrderBy(p => p.Label).ToArray();
        if (users.Length > 0)
        {
            var whom = Choice(P("reportUser"), users.Select(p => p.Label + "  @" + p.Username).ToArray());
            var reason = Field(P("reportReason"));
            string? previous = null;
            string requestId = Client.Nonce();
            Command(P("submitReport"), async () =>
            {
                if (whom.SelectedIndex < 0 || string.IsNullOrWhiteSpace(reason.Text)) { reason.Focus(); return; }
                string target = users[whom.SelectedIndex].Id;
                var signature = target + reason.Text.Trim();
                if (previous != signature) { requestId = Client.Nonce(); previous = signature; }
                if (!Confirm(P("submitReport") + "   @" + users[whom.SelectedIndex].Username)) return;
                await live.Report(target, reason.Text.Trim(), requestId);
                if (Active(live, revision)) { ReloadSection(); Result("reportSubmitted"); }
            }, true);
        }
        var list = await live.Reports();
        if (!Active(live, revision)) return;
        if (list.Items is not { Length: > 0 }) { Note(P("empty")); return; }
        foreach (var report in list.Items)
        {
            Note(report.CreatedAt.LocalDateTime.ToString("g") + "   ·   " + report.State, true);
            Note((people.GetValueOrDefault(report.TargetId)?.Label ?? report.TargetId) + "   ·   " + report.Reason);
        }
    }
}
