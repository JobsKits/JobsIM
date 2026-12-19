// Created by Jobs on 2026年12月19日，星期六.
using System.Windows;
using System.Windows.Controls;
using Windows.Devices.Geolocation;

namespace JobsIM;

public partial class MainWindow
{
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
            if (client != live) return;
            Account.Text = live.Self!.Label + "   ·   " + live.Origin.Authority;
            if (!Active(live, revision)) return;
            original = result.Fields;
            foreach (var (key, field) in fields) field.Text = original[key];
            Result("profileUpdated");
        }, true);

        var details = await live.Details();
        if (!Active(live, revision)) return;
        Note(P("profileContactSection"), true);
        foreach (var (kind, label, list) in new[] { ("email", "profileAddEmail", details.Emails), ("phone", "profileAddPhone", details.Phones) })
        {
            foreach (var value in list)
                Command("×   " + value, async () =>
                {
                    if (!Confirm(P("profileClearBirthday") + "  " + value)) return;
                    await live.Details(kind, value, true);
                    if (Active(live, revision)) ReloadSection();
                });
            var input = Field(P(label));
            Command(P(label), async () =>
            {
                if (string.IsNullOrWhiteSpace(input.Text)) return;
                await live.Details(kind, input.Text.Trim());
                if (Active(live, revision)) ReloadSection();
            });
        }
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
                if (client != live) return;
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
