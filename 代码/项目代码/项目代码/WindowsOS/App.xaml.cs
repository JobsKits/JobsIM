// Created by Jobs on 2026年12月18日，星期五.
using System.Security.Principal;
using System.Windows;

namespace JobsIM;

public partial class App : Application
{
    private EventWaitHandle? activate;
    private RegisteredWaitHandle? listener;

    protected override void OnStartup(StartupEventArgs e)
    {
        base.OnStartup(e);
        var key = @"Local\JobsIM.Activate." + WindowsIdentity.GetCurrent().User!.Value;
#if DEBUG
        key += ".Debug";
#endif
        activate = new EventWaitHandle(false, EventResetMode.AutoReset, key, out bool first);
        if (!first)
        {
            activate.Set();
            Shutdown();
            return;
        }
        MainWindow = new MainWindow();
        MainWindow.Show();
        listener = ThreadPool.RegisterWaitForSingleObject(activate, (_, _) =>
            Dispatcher.InvokeAsync(() =>
            {
                if (MainWindow is not { } window) return;
                if (window.WindowState == WindowState.Minimized) window.WindowState = WindowState.Normal;
                window.Activate();
                window.Focus();
            }), null, Timeout.Infinite, false);
    }

    protected override void OnExit(ExitEventArgs e)
    {
        listener?.Unregister(null);
        activate?.Dispose();
        base.OnExit(e);
    }
}
