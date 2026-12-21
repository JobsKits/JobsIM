// Created by Jobs on 2026年12月19日，星期六.
using System.IO;
using System.Windows;
using System.Windows.Controls;
using Microsoft.Win32;

namespace JobsIM;

public partial class MainWindow
{
    sealed record ExportRow(ExportRequest Request, ExportJob? LastKnown = null);

    void ExportTools(Client live)
    {
        int revision = settingsRevision;
        if (!Active(live, revision) || live.Self is not { } owner) return;
        var key = "exports-" + live.LoginScope + "-" + Guid.Parse(owner.Id).ToString("N");
        var rows = WindowsVault.Read<List<ExportRow>>(key) ?? [];
        Note(P("dataExport"), true);
        Note(P("exportSummary"));
        if (!live.ExportsEnabled) Note(P("exportRestricted"));
        Button create = null!;
        var list = new ComboBox { Margin = new Thickness(0, 12, 0, 6), Padding = new Thickness(8, 6, 8, 6) };
        var actions = new WrapPanel();
        var empty = Note(P("exportEmpty"));
        System.Windows.Automation.AutomationProperties.SetName(list, P("dataExport"));
        SectionBody.Children.Add(list);
        var description = Note("");
        SectionBody.Children.Add(actions);
        create = Command(P("exportCreate"), () => Update(new(live.NewExport()), create: true), true);
        create.Visibility = live.ExportsEnabled ? Visibility.Visible : Visibility.Collapsed;

        Button AddAction(string label, Func<ExportRow, Task> action)
        {
            var button = Command(P(label), () => list.SelectedIndex is var index && index >= 0 && index < rows.Count
                ? action(rows[index]) : Task.CompletedTask);
            SectionBody.Children.Remove(button);
            button.Margin = new Thickness(0, 8, 8, 0);
            actions.Children.Add(button);
            return button;
        }

        AddAction("exportCheck", row => Update(row));
        var retry = AddAction("exportRetry", row => Update(row, create: true));
        var download = AddAction("exportDownload", Download);
        var cancel = AddAction("exportCancel", row => Confirm(P("exportCancelConfirm"))
            ? Update(row with { Request = row.Request.Cancel() }, cancel: true) : Task.CompletedTask);
        cancel.SetResourceReference(ForegroundProperty, "Danger");
        Note(P("exportLocalOnly"));

        void SelectRow()
        {
            if (list.SelectedIndex < 0 || list.SelectedIndex >= rows.Count) return;
            var (request, job) = rows[list.SelectedIndex];
            string details = P("export_" + (job?.State ?? "unknown"));
            if (job != null) details += "   ·   " + P("exportDeadline") + "  " + job.ExpiresAt.ToLocalTime().ToString("g");
            if (request.JobId == null) details += "\n" + P("exportPendingHint");
            else if (request.CancelId != null && job?.Cancellable == true) details += "\n" + P("exportNotConfirmed");
            else if (job?.Downloadable == true) details += "\n" + P("exportDownloadHint");
            description.Text = details;
            retry.Visibility = live.ExportsEnabled && request.JobId == null ? Visibility.Visible : Visibility.Collapsed;
            download.Visibility = live.ExportsEnabled && job?.Downloadable == true && request.CancelId == null
                ? Visibility.Visible : Visibility.Collapsed;
            cancel.Content = P(request.CancelId == null ? "exportCancel" : "exportRetryCancel");
            cancel.Visibility = job?.Cancellable == true ? Visibility.Visible : Visibility.Collapsed;
        }

        void Render(int index)
        {
            create.IsEnabled = rows.All(row => row.Request.JobId != null);
            empty.Visibility = rows.Count == 0 ? Visibility.Visible : Visibility.Collapsed;
            list.Visibility = description.Visibility = actions.Visibility = rows.Count == 0 ? Visibility.Collapsed : Visibility.Visible;
            list.ItemsSource = rows.Select(row => row.Request.JobId ?? row.Request.RequestId).ToArray();
            if (rows.Count > 0) list.SelectedIndex = index;
        }

        int Save(ExportRow row)
        {
            var updated = new List<ExportRow>(rows);
            var index = rows.FindIndex(item => item.Request.RequestId == row.Request.RequestId);
            if (index < 0)
            {
                if (rows.Any(item => item.Request.JobId == null)) throw new GatewayError("EXPORT_PENDING");
                updated.Insert(0, row);
                index = 0;
            }
            else updated[index] = row;
            WindowsVault.Write(key, updated);
            rows = updated;
            return index;
        }

        async Task Update(ExportRow row, bool create = false, bool cancel = false)
        {
            if (!Active(live, revision)) return;
            // 先落盘再发送。响应丢失或页面切换后，可以继续核对同一申请或取消操作。
            int index = Save(row);
            try
            {
                var result = await live.PersonalExport(row.Request, create, cancel);
                if (!Active(live, revision)) return;
                Save(new(row.Request with { JobId = result.Id }, result));
            }
            finally { if (Active(live, revision)) Render(index); }
        }

        async Task Download(ExportRow row)
        {
            var save = new SaveFileDialog
            {
                FileName = "jobsim-personal-data.zip", Filter = "ZIP (*.zip)|*.zip",
                DefaultExt = ".zip", AddExtension = true, OverwritePrompt = true, Title = P("exportDownload")
            };
            if (save.ShowDialog(this) != true || !Active(live, revision)) return;
            var path = save.FileName;
            if (!Path.GetExtension(path).Equals(".zip", StringComparison.OrdinalIgnoreCase)) throw new InvalidDataException();
            bool replace = File.Exists(path);
            string temporary = Path.Combine(Path.GetDirectoryName(path)!, ".jobsim-" + Guid.NewGuid().ToString("N") + ".part");
            var pending = new FileStream(temporary, FileMode.CreateNew, FileAccess.ReadWrite, FileShare.None, 65536, true);
            try
            {
                await using (pending) await live.DownloadExport(row.Request, pending);
                if (!Active(live, revision)) return;
                File.Move(temporary, path, replace);
                Result("done");
            }
            finally { File.Delete(temporary); }
        }

        list.SelectionChanged += (_, _) => SelectRow();
        Render(0);
    }
}
