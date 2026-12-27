// Created by Jobs on 2026年12月26日，星期六.
using System.Windows;
using System.Windows.Automation;
using System.Windows.Controls;
using System.Windows.Input;

namespace JobsIM;

public partial class MainWindow
{
    CallingRegion? SelectCallingRegion(CallingRegion current)
    {
        int locale = Languages.SelectedIndex == 0 ? LocaleColumn() : Languages.SelectedIndex;
        var dialog = new Window
        {
            Title = T("CallingRegion"), Owner = this, WindowStartupLocation = WindowStartupLocation.CenterOwner,
            Width = Math.Min(430, SystemParameters.WorkArea.Width - 24),
            Height = Math.Min(560, SystemParameters.WorkArea.Height - 24),
            MinWidth = 300, MinHeight = 280, FontFamily = FontFamily, FontSize = FontSize
        };
        dialog.Resources.MergedDictionaries.Add(Resources);
        dialog.SetResourceReference(BackgroundProperty, "Surface");
        dialog.SetResourceReference(ForegroundProperty, "Ink");
        var content = new DockPanel { Margin = new Thickness(16) };
        dialog.Content = content;
        var label = new TextBlock { Text = T("RegionSearch"), Margin = new Thickness(0, 0, 0, 8) };
        DockPanel.SetDock(label, Dock.Top);
        content.Children.Add(label);
        var query = new TextBox { Margin = new Thickness(0, 0, 0, 10), MaxLength = 64 };
        AutomationProperties.SetLabeledBy(query, label);
        DockPanel.SetDock(query, Dock.Top);
        content.Children.Add(query);
        var choices = new ListBox();
        AutomationProperties.SetName(choices, T("CallingRegion"));
        content.Children.Add(choices);
        var regions = CallingRegion.All.OrderBy(r => r.Name(locale)).ToArray();
        CallingRegion? selected = null;
        void Choose(CallingRegion region)
        {
            selected = region;
            dialog.DialogResult = true;
        }
        void Filter()
        {
            choices.Items.Clear();
            foreach (var region in regions.Where(r => r.Matches(query.Text)))
            {
                var row = new DockPanel { Margin = new Thickness(6, 9, 6, 9) };
                var code = new TextBlock { Text = region.Prefix, Margin = new Thickness(8, 0, 0, 0) };
                DockPanel.SetDock(code, Dock.Right);
                row.Children.Add(code);
                row.Children.Add(new TextBlock { Text = region.Flag + "  " + region.Name(locale), TextWrapping = TextWrapping.Wrap });
                var item = new ListBoxItem { Tag = region, Content = row, HorizontalContentAlignment = HorizontalAlignment.Stretch };
                AutomationProperties.SetName(item, region.Name(locale) + " " + region.Prefix);
                item.MouseLeftButtonUp += (_, _) => Choose(region);
                choices.Items.Add(item);
                if (region == current) choices.SelectedItem = item;
            }
            if (choices.SelectedIndex < 0 && choices.Items.Count > 0) choices.SelectedIndex = 0;
            if (choices.SelectedItem != null) choices.ScrollIntoView(choices.SelectedItem);
        }
        query.TextChanged += (_, _) => Filter();
        dialog.Loaded += (_, _) => { Filter(); query.Focus(); };
        dialog.PreviewKeyDown += (_, e) =>
        {
            if (e.Key == Key.Escape) dialog.Close();
            else if (e.Key == Key.Enter && choices.SelectedItem is ListBoxItem { Tag: CallingRegion region }) Choose(region);
            else if (e.Key == Key.Down && query.IsKeyboardFocused && choices.SelectedItem is ListBoxItem item) item.Focus();
            else return;
            e.Handled = true;
        };
        return dialog.ShowDialog() == true ? selected : null;
    }
}
