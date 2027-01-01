// Created by Jobs on 2026年12月18日，星期五.
using System.Globalization;
using System.IO;
using System.Net.Http;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Threading;
using Microsoft.Win32;

namespace JobsIM;

public partial class MainWindow : Window
{
    sealed record Row(string Id, string Label, string Detail)
    {
        public string Initial => Label.Length > 0 ? StringInfo.GetNextTextElement(Label) : "·";
    }

    readonly DispatcherTimer poll = new() { Interval = TimeSpan.FromSeconds(4) };
    readonly DesktopAccounts accounts = new();
    Dictionary<string, ThreadState> threads => accounts.Current!.Threads;
    readonly Dictionary<string, Person> people = new();
    readonly Dictionary<string, string> nicknames = new();
    ContactRequest[] requests = [];
    Client? client => accounts.Current?.Connection;
    ThreadState? current;
    string? authId;
    bool contactsTab, rebuilding, closed, polling;
    int selection, tick;
    string? createId, createSignature;
    string? notice;
    DateTime noticeUntil;

    public MainWindow()
    {
        InitializeComponent();
        Composer.TextChanged += (_, _) => { if (current is { Verified: true }) current.Draft = Composer.Text; };
        ConfigureAppearance();
        ConfigureLogin();
        ConfigureSettings();
        poll.Tick += (_, _) => _ = RefreshAll();
        Closing += (_, e) => e.Cancel = accounts.HasUnsent && !Confirm(T("Discard"));
        Closed += (_, _) =>
        {
            closed = true;
            pendingLogin?.Dispose();
            AccountPopup.IsOpen = false;
            poll.Stop();
            SystemEvents.UserPreferenceChanged -= SystemChanged;
            SwitchPopup.IsOpen = false;
            accounts.Dispose();
        };
    }

    void SetStatus(string key, bool error = false, string detail = "")
    {
        Status.Text = detail == "" ? T(key) : T(key) + "  ·  " + detail;
        Status.SetResourceReference(ForegroundProperty, error ? "Danger" : "Secondary");
    }

    void ShowError(string stage, Exception error)
    {
        var failure = error as GatewayError;
        var reason = failure?.Code ?? (error is HttpRequestException ? "HTTPS / TLS" :
            error is OperationCanceledException ? "TIMEOUT" : "INVALID_RESPONSE");
        if (failure?.SessionEnded == true && client != null) ClearSession();
        var message = reason switch
        {
            "USERNAME_NOT_FOUND" => T("NotFound"),
            "INCORRECT_PASSWORD" => T("Password"),
            "RECOVERY_REJECTED" or "RECOVERY_CONSUMED" or "RECOVERY_EXPIRED" => T("CheckRecovery"),
            "INVALID_PASSWORD" => string.Format(T("NewLoginPassword"), (pendingLogin ?? client)?.NewPasswordMinimum ?? 15),
            _ when reason.StartsWith("sealed", StringComparison.Ordinal) => T(reason),
            "E2EE_KEYS_MISSING" => T("sealedMissing"),
            "E2EE_ROSTER_CHANGED" => T("sealedChanged"),
            "E2EE_REQUIRED" => T("sealedUnsupported"),
            "TEXT_LIMIT" => "UTF-8  ≤  16 KiB",
            "READ_ONLY" or "SEND_ADMISSION_CHANGED" => T("ReadOnly"),
            "HTTPS_ORIGIN" => T("Server"),
            "DEPLOYMENT_CHANGED" => T("InvalidDeployment"),
            _ when failure?.Status == 401 => T("Login"),
            _ => T("Failed")
        };
        notice = message + " · " + reason;
        noticeUntil = DateTime.Now.AddSeconds(8);
        SetStatus(stage, true, notice);
    }


    bool Confirm(string question) => MessageBox.Show(this, question, Title, MessageBoxButton.OKCancel,
        MessageBoxImage.Question, MessageBoxResult.Cancel) == MessageBoxResult.OK;

    void ClearSession(bool dispose = true)
    {
        var outgoing = accounts.SignOut();
        if (dispose) outgoing?.Connection.Dispose();
        ResetWorkspace();
        Username.Clear();
        SetAuthMode(EntryMode.Login);
        Welcome.Visibility = Visibility.Visible;
    }

    void ResetWorkspace()
    {
        poll.Stop();
        SwitchPopup.IsOpen = false;
        SwitchRows.Children.Clear();
        current = null;
        selection++;
        tick = 0;
        polling = false;
        editingDirectory = false;
        DirectoryCommands.IsEnabled = true;
        notice = null;
        ResetSettings();
        people.Clear();
        nicknames.Clear();
        requests = [];
        createId = createSignature = authId = null;
        Account.Text = AccountInitial.Text = RetryText.Text = RoomTitle.Text = Status.Text = "";
        foreach (var field in new[] { GroupTitle, Filter, Composer })
        {
            // 防止 Ctrl+Z 将前一个账号的文字带回输入框。
            field.IsUndoEnabled = false;
            field.Clear();
            field.IsUndoEnabled = true;
        }
        PendingContacts.Children.Clear();
        Rows.ItemsSource = null;
        Messages.Children.Clear();
        Workspace.Visibility = SignOut.Visibility = Chat.Visibility = Visibility.Collapsed;
        EmptyRoom.Visibility = Visibility.Visible;
    }

    async void LogOut(object sender, RoutedEventArgs e)
    {
        if (accounts.Current is not { } account || switching) return;
        var old = account.Connection;
        if (!Confirm(T("Logout") + "  @" + account.Username + "?" + (account.HasUnsent ? "\n" + T("Discard") : "")) ||
            accounts.Current != account) return;
        ClearSession(false);
        Welcome.IsEnabled = false;
        SetStatus("Logout");
        try { await old.Logout(); if (!closed) ShowConnection(); }
        catch { if (!closed) SetStatus("Logout", true, T("LocalOnly")); }
        finally { Welcome.IsEnabled = true; }
    }

    void Refresh(object sender, RoutedEventArgs e) => _ = RefreshAll(true);
    async Task RefreshAll(bool manual = false)
    {
        if (client is not { } live || polling) return;
        int version = accounts.Version;
        if (IsActive && DateTimeOffset.UtcNow >= nextLease) _ = UpdatePresence();
        polling = true;
        string stage = "Chats";
        try
        {
            if (manual || tick++ % 3 == 0 || contactsTab)
            {
                stage = "People";
                try
                {
                    var book = await live.Contacts();
                    if (accounts.Version != version) return;
                    requests = (book.Requests ?? []).Where(r => r.RecipientId == live.Self?.Id && r.State == "pending").ToArray();
                    people.Clear();
                    foreach (var peer in book.Items ?? []) people[peer.Id] = peer;
                    if (contactsTab) await ReadPresence(live);
                    if (accounts.Version != version) return;
                }
                catch (Exception ex)
                {
                    if (accounts.Version == version) ShowError(stage, ex);
                    if (accounts.Version != version) return;
                }
            }
            stage = "Chats";
            var rooms = await live.Rooms();
            if (accounts.Version != version) return;
            foreach (var room in rooms) UpdateThread(room);
            var visible = rooms.Select(r => r.Id).ToHashSet();
            foreach (var stale in threads.Values.Where(t => !visible.Contains(t.Room.Id)).ToList())
            {
                // 可能超出列表上限，也可能已撤权。隐藏缓存，单独核权后再显示。
                stale.Verified = false;
                if (stale == current) RenderChat(false);
                else if (stale.Draft.Length == 0 && stale.Pending == null) threads.Remove(stale.Room.Id);
            }
            RenderList();
            if (current == null && !contactsTab && rooms.Length > 0 && Filter.Text == "")
            {
                var saved = accounts.Current!.SelectedRoom;
                Select(saved != null && visible.Contains(saved) ? saved : rooms[0].Id);
            }
            else if (current != null) await Load(current, selection);
            if (accounts.Version == version && (notice == null || DateTime.Now >= noticeUntil))
            {
                notice = null;
                SetStatus("Connected", false, DateTime.Now.ToString("T"));
            }
        }
        catch (Exception ex) { if (accounts.Version == version) ShowError(stage, ex); }
        finally { if (accounts.Version == version) polling = false; }
    }

    void UpdateThread(Room room)
    {
        if (threads.TryGetValue(room.Id, out var previous))
        {
            if (previous.Room.MembershipGeneration == room.MembershipGeneration) { previous.Room = room; return; }
            Forget(room.Id);
        }
        threads[room.Id] = new(room);
    }

    void Forget(string id)
    {
        threads.Remove(id);
        if (current?.Room.Id != id) return;
        selection++;
        current = null;
        Messages.Children.Clear();
        Chat.Visibility = Visibility.Collapsed;
        EmptyRoom.Visibility = Visibility.Visible;
        Composer.Text = "";
        RenderList();
    }

    string PersonLabel(string id) => id == client?.Self?.Id ? T("You") :
        people.GetValueOrDefault(id)?.Label ?? nicknames.GetValueOrDefault(id) ?? id[..Math.Min(id.Length, 8)];

    string Label(Room room)
    {
        if (room.Kind == "self") return T("Saved");
        if (room.Kind == "direct" && room.MemberIds?.FirstOrDefault(id => id != client?.Self?.Id) is { } peer)
            return PersonLabel(peer);
        return string.IsNullOrWhiteSpace(room.Title) ? T("Group") : room.Title;
    }

    void ShowChats(object sender, RoutedEventArgs e) => SwitchList(false);
    void ShowPeople(object sender, RoutedEventArgs e) => SwitchList(true);

    void SwitchList(bool contacts)
    {
        contactsTab = contacts;
        Rows.SelectionMode = contacts ? SelectionMode.Multiple : SelectionMode.Single;
        Filter.Clear();
        ChatsTab.Style = (Style)FindResource(contacts ? typeof(Button) : "Action");
        PeopleTab.Style = (Style)FindResource(contacts ? "Action" : typeof(Button));
        DirectoryCommands.Visibility = RequestsScroll.Visibility = contacts ? Visibility.Visible : Visibility.Collapsed;
        RenderList();
    }

    void SearchChanged(object sender, TextChangedEventArgs e) => RenderList();
    void SearchKey(object sender, KeyEventArgs e)
    {
        if (e.Key != Key.Enter) return;
        if (contactsTab) FindPerson(sender, e);
        else if (Rows.Items.Count > 0) Select(((Row)Rows.Items[0]).Id);
    }

    void RenderList()
    {
        if (client == null || !IsInitialized) return;
        rebuilding = true;
        try
        {
            Help.Text = T(contactsTab ? "ContactHint" : "Search");
            var q = Filter.Text.Trim();
            var selected = contactsTab ? Rows.SelectedItems.Cast<Row>().Select(r => r.Id).ToHashSet() : [];
            IEnumerable<Row> items = contactsTab
                ? people.Values.OrderByDescending(p => preferences.Stars.Contains(p.Id)).ThenBy(p => p.Label)
                    .Select(p => new Row(p.Id, (preferences.Stars.Contains(p.Id) ? "★  " : "") + p.Label, ContactLabel(p)))
                : threads.Values.OrderByDescending(t => t.Room.UpdatedAt).Select(t => new Row(
                    t.Room.Id, Label(t.Room), t.Pending != null ? T(t.Sending ? "Sending" : "Retry") :
                    t.Draft.Length > 0 ? T("Draft") : (t.Room.Kind == "group" ? T("Group") : T("Direct")) +
                    "   ·   " + t.Room.UpdatedAt.LocalDateTime.ToString("g")));
            var visible = items.Where(r => (r.Label + " " + r.Detail).Contains(q, StringComparison.CurrentCultureIgnoreCase)
                || !contactsTab && threads[r.Id].MatchesMessage(q)).ToArray();
            if (!Rows.Items.Cast<Row>().SequenceEqual(visible))
            {
                Rows.ItemsSource = visible;
                if (contactsTab) foreach (var row in visible.Where(r => selected.Contains(r.Id))) Rows.SelectedItems.Add(row);
            }
            if (!contactsTab) Rows.SelectedItem = visible.FirstOrDefault(r => r.Id == current?.Room.Id);
            EmptyList.Text = visible.Length == 0 ? T(contactsTab ? "ContactHint" : "StartHint") : "";
            if (contactsTab) RenderRequests();
        }
        finally { rebuilding = false; }
    }

    void RenderRequests()
    {
        PendingContacts.Children.Clear();
        foreach (var r in requests)
        {
            var panel = new StackPanel { Margin = new Thickness(4, 4, 4, 10) };
            panel.Children.Add(new TextBlock { Text = r.Requester?.Label ?? r.RequesterName ?? PersonLabel(r.RequesterId) });
            var actions = new System.Windows.Controls.Primitives.UniformGrid { Columns = 2, Margin = new Thickness(0, 4, 0, 0) };
            foreach (bool accept in new[] { true, false })
            {
                var button = new Button { Content = T(accept ? "Accept" : "Reject") };
                button.Click += async (_, _) => await DirectoryCall(async live =>
                {
                    int version = accounts.Version;
                    await live.Answer(r.Id, accept);
                    if (accounts.Version == version) await RefreshAll(true);
                });
                actions.Children.Add(button);
            }
            panel.Children.Add(actions);
            PendingContacts.Children.Add(panel);
        }
    }

    bool editingDirectory;
    async Task DirectoryCall(Func<Client, Task> action)
    {
        if (client is not { } live || editingDirectory) return;
        int version = accounts.Version;
        editingDirectory = true;
        DirectoryCommands.IsEnabled = false;
        try { await action(live); }
        catch (Exception ex) { if (accounts.Version == version) ShowError("People", ex); }
        finally
        {
            if (accounts.Version == version) { editingDirectory = false; DirectoryCommands.IsEnabled = true; }
        }
    }

    void FindPerson(object sender, RoutedEventArgs e) => _ = DirectoryCall(async live =>
    {
        int version = accounts.Version;
        var person = await live.Find(Filter.Text.Trim());
        if (accounts.Version != version) return;
        if (people.ContainsKey(person.Id)) await Create(live, [person.Id], null, viaUsername: true);
        else if (Confirm($"{T("Invite")}\n{person.Label} · @{person.Username}"))
        {
            await live.Invite(person.Id);
            if (accounts.Version == version) SetStatus("Invited");
        }
    });

    void StartDirect(object sender, RoutedEventArgs e) => _ = DirectoryCall(async live =>
    {
        if (Rows.SelectedItems.Count == 1) await Create(live, [((Row)Rows.SelectedItems[0]!).Id], null);
        else SetStatus("ContactHint", true);
    });

    void StartGroup(object sender, RoutedEventArgs e) => _ = DirectoryCall(async live =>
    {
        var peers = Rows.SelectedItems.Cast<Row>().Select(r => r.Id).Order().ToArray();
        if (peers.Length < 2) { SetStatus("GroupHint", true); return; }
        await Create(live, peers, GroupTitle.Text.Trim());
    });

    async Task Create(Client live, string[] peers, string? title, bool viaUsername = false)
    {
        var signature = string.Join(",", peers) + "|" + title;
        if (createSignature != signature) { createId = Client.Nonce(); createSignature = signature; }
        int version = accounts.Version;
        var room = await live.Create(peers, title, createId!, viaUsername);
        if (accounts.Version != version) return;
        createSignature = createId = null;
        GroupTitle.Clear();
        UpdateThread(room);
        SwitchList(false);
        Select(room.Id);
    }

    void OpenRow(object sender, MouseButtonEventArgs e)
    {
        if (contactsTab && Rows.SelectedItems.Count == 1) StartDirect(sender, e);
    }

    void RowKey(object sender, KeyEventArgs e)
    {
        if (contactsTab && e.Key == Key.Enter) StartDirect(sender, e);
    }

    void SelectRow(object sender, SelectionChangedEventArgs e)
    {
        if (!contactsTab && !rebuilding && Rows.SelectedItem is Row row) Select(row.Id);
    }

    void Select(string id)
    {
        if (accounts.Current is not { } account || !account.Threads.TryGetValue(id, out var next)) return;
        account.SelectedRoom = id;
        next.Verified = false;
        current = next;
        selection++;
        Chat.Visibility = Visibility.Visible;
        EmptyRoom.Visibility = Visibility.Collapsed;
        RenderList();
        RenderChat(true);
        _ = Load(next, selection);
    }

    async Task Load(ThreadState state, int version)
    {
        if (client is not { } live || state.LoadVersion == version) return;
        state.LoadVersion = version;
        try
        {
            var room = await live.GetRoom(state.Room.Id);
            if (live != client || selection != version) return;
            UpdateThread(room);
            if (current != state) return;
            bool opening = !state.Verified;
            state.Verified = true;
            if (opening)
            {
                Composer.Text = state.Draft;
                Composer.CaretIndex = Composer.Text.Length;
            }
            RenderChat(opening);
            if (room.Kind == "group" && room.MemberIds?.Any(id => !nicknames.ContainsKey(id)) == true)
            {
                var members = await live.Members(room.Id);
                if (live != client || selection != version) return;
                foreach (var member in members) nicknames[member.Id] = member.Label;
                state.Changed = true;
            }
            for (int i = 0; i < 10; i++)
            {
                var before = state.Cursor;
                var page = await live.Read(room, before, tail: before == "0");
                if (live != client || selection != version) return;
                if (before == "0")
                {
                    state.EarlierEnd = History.EarlierBoundary(page.Cursor);
                    state.Changed = true;
                }
                foreach (var line in page.Items ?? [])
                {
                    if (line.ConversationId != room.Id) continue;
                    if (before != "0" && !state.Lines.ContainsKey(line.Id)) NotifyIncoming(line);
                    state.Changed |= state.Lines.GetValueOrDefault(line.Id) != line;
                    state.Lines[line.Id] = line;
                    if (line.SenderId == live.Self?.Id && line.ClientMsgId == state.Pending?.ClientId) state.Pending = null;
                }
                state.Cursor = page.Cursor;
                if (before == "0" || before == page.Cursor) break;
            }
            RenderChat(false);
            RenderList();
        }
        catch (Exception ex)
        {
            if (client != live || selection != version) return;
            if (ex is GatewayError { Status: 403 or 404 or 410 }) Forget(state.Room.Id);
            ShowError("History", ex);
        }
        finally { if (state.LoadVersion == version) state.LoadVersion = null; }
    }


    async Task Earlier(ThreadState state)
    {
        if (client is not { } live || current != state || !state.Verified || state.LoadingEarlier) return;
        int version = selection;
        state.LoadingEarlier = true;
        try
        {
            var room = await live.GetRoom(state.Room.Id);
            if (live != client || selection != version || !state.Verified) return;
            UpdateThread(room);
            if (current != state) return;
            // 旧页与实时增量分开定位，向上翻页不能改变下一轮刷新起点。
            int target = state.VisibleCount + 300;
            for (int i = 0; i < 3 && state.Lines.Count < target && state.EarlierEnd is { } end; i++)
            {
                var (page, earlierEnd) = await live.ReadEarlier(room, end);
                if (live != client || selection != version || !state.Verified) return;
                foreach (var line in page.Items ?? []) state.Lines.TryAdd(line.Id, line);
                state.EarlierEnd = earlierEnd;
            }
            var oldExtent = Timeline.ExtentHeight;
            var oldOffset = Timeline.VerticalOffset;
            state.VisibleCount = target;
            RenderChat(false, true);
            Timeline.UpdateLayout();
            Timeline.ScrollToVerticalOffset(oldOffset + Timeline.ExtentHeight - oldExtent);
        }
        catch (Exception ex)
        {
            if (client != live || selection != version) return;
            if (ex is GatewayError { Status: 403 or 404 or 410 }) Forget(state.Room.Id);
            ShowError("History", ex);
        }
        finally { state.LoadingEarlier = false; }
    }

    private void RenderChat(bool bottom, bool force = false)
    {
        if (current is not { } state || client == null) return;
        RoomTitle.Text = Label(state.Room);
        if (!state.Verified)
        {
            Attach.IsEnabled = SendButton.IsEnabled = RetryButton.IsEnabled = false;
            Composer.IsReadOnly = true;
            Composer.Clear();
            RetryText.Text = "";
            RetryStrip.Visibility = Visibility.Collapsed;
            Messages.Children.Clear();
            state.Changed = true;
            return;
        }
        var maySend = state.Room.MaySend;
        Attach.IsEnabled = SendButton.IsEnabled = maySend && !state.Sending && state.Pending == null;
        Composer.IsReadOnly = state.Sending;
        RetryStrip.Visibility = state.Pending == null ? Visibility.Collapsed : Visibility.Visible;
        RetryButton.IsEnabled = maySend && !state.Sending;
        RetryText.Text = state.Pending == null ? "" : $"{T(state.Sending ? "Sending" : "Failed")} · {state.Pending.Text}";
        if (!maySend && state.Pending == null)
        {
            RetryText.Text = T("ReadOnly");
            RetryStrip.Visibility = Visibility.Visible;
            RetryButton.IsEnabled = false;
        }
        if (!bottom && !force && !state.Changed) return;
        state.Changed = false;
        var nearBottom = Timeline.VerticalOffset >= Timeline.ScrollableHeight - 44;
        Messages.Children.Clear();
        if (state.EarlierEnd != null || state.Lines.Count > state.VisibleCount)
        {
            var more = new Button { Content = "↑  " + T("History"), HorizontalAlignment = HorizontalAlignment.Center };
            more.Click += async (_, _) => await Earlier(state);
            Messages.Children.Add(more);
        }
        foreach (var line in state.Lines.Values.OrderBy(x => x.CreatedAt).TakeLast(state.VisibleCount))
        {
            bool own = line.SenderId == client.Self?.Id;
            var box = new StackPanel
            {
                MaxWidth = Math.Max(260, ActualWidth * .46),
                Margin = new Thickness(0, 6, 0, 5),
                HorizontalAlignment = own ? HorizontalAlignment.Right : HorizontalAlignment.Left
            };
            var caption = new TextBlock
            {
                Style = (Style)FindResource("Muted"),
                HorizontalAlignment = box.HorizontalAlignment,
                Text = PersonLabel(line.SenderId) + "   " + line.CreatedAt.LocalDateTime.ToString("g"),
                Margin = new Thickness(3, 0, 3, 5)
            };
            box.Children.Add(caption);
            var bubble = new Border { CornerRadius = new CornerRadius(14), Padding = new Thickness(14, 10, 14, 10) };
            bubble.SetResourceReference(Border.BackgroundProperty, own ? "Tint" : "Surface");
            var body = new StackPanel();
            var value = line.Deleted ? T("Removed") : line.ContentUnavailable ? T("Unavailable") :
                line.Marker is { } tag ? T(tag) + " " + line.Text :
                string.IsNullOrEmpty(line.Text) ? $"[{line.Type}]" : line.Text;
            var content = new TextBlock { Text = value, FontSize = FontSize + 1, TextWrapping = TextWrapping.Wrap };
            body.Children.Add(content);
            if (!line.Deleted && !line.ContentUnavailable)
            {
                var menu = new ContextMenu();
                var copy = new MenuItem { Header = T("Copy") };
                copy.Click += (_, _) =>
                {
                    if (current == state && state.Lines.GetValueOrDefault(line.Id) == line)
                        try { Clipboard.SetText(value); } catch { SetStatus("Copy", true); }
                };
                menu.Items.Add(copy);
                content.ContextMenu = menu;
                if (line.SealedFile != null || !string.IsNullOrEmpty(line.AttachmentId))
                {
                    var download = new Button { Content = T("Save"), Margin = new Thickness(0, 8, 0, 0) };
                    download.Click += async (_, _) =>
                    {
                        if (current == state && state.Lines.GetValueOrDefault(line.Id) == line)
                            await SaveFile(line);
                    };
                    body.Children.Add(download);
                }
            }
            bubble.Child = body;
            box.Children.Add(bubble);
            Messages.Children.Add(box);
        }
        if (Messages.Children.Count == 0)
            Messages.Children.Add(new TextBlock
            {
                Text = T("NoMessages"),
                Style = (Style)FindResource("Muted"),
                HorizontalAlignment = HorizontalAlignment.Center,
                Margin = new Thickness(20)
            });
        if (bottom || nearBottom) Timeline.ScrollToEnd();
    }

    async Task SaveFile(ChatLine line)
    {
        if (client is not { } live) return;
        int version = accounts.Version;
        var save = new SaveFileDialog { FileName = "JobsIM-" + Guid.NewGuid().ToString("N") + ".bin", OverwritePrompt = true };
        if (save.ShowDialog(this) != true) return;
        try
        {
            var bytes = line.SealedFile ?? await live.Download(line.AttachmentId!);
            if (accounts.Version != version) return;
            await System.IO.File.WriteAllBytesAsync(save.FileName, bytes);
            if (accounts.Version == version) SetStatus("Save");
        }
        catch (Exception error) { if (accounts.Version == version) ShowError("File", error); }
    }

    void ComposerKey(object sender, KeyEventArgs e)
    {
        if (e.Key == Key.Enter && Keyboard.Modifiers == ModifierKeys.None)
        {
            e.Handled = true;
            if (SendButton.IsEnabled) SendMessage(sender, e);
        }
    }

    void SendMessage(object sender, RoutedEventArgs e)
    {
        if (string.IsNullOrWhiteSpace(Composer.Text)) return;
        _ = Submit(null, false);
    }

    void Retry(object sender, RoutedEventArgs e) => _ = Submit(null, true);

    async void SendFile(object sender, RoutedEventArgs e)
    {
        var pick = new OpenFileDialog { CheckFileExists = true, Multiselect = false };
        if (pick.ShowDialog(this) != true || current is not { } target || client is not { } live) return;
        int version = accounts.Version;
        var file = new FileInfo(pick.FileName);
        try
        {
            if (file.Length > 262144) throw new GatewayError("sealedTooLarge");
            if (!Confirm($"{T("Send")} · {Label(target.Room)}\n{file.Name}")) return;
            var bytes = await System.IO.File.ReadAllBytesAsync(file.FullName);
            if (current == target && accounts.Version == version) await Submit(new Document(file.Name, bytes, Client.Nonce()), false);
        }
        catch (Exception ex) { if (accounts.Version == version) ShowError("File", ex); }
    }

    async Task Submit(Document? file, bool retry)
    {
        if (client is not { } live || current is not { Verified: true } thread || !thread.Room.MaySend || thread.Sending ||
            retry != (thread.Pending != null)) return;
        int version = accounts.Version;
        try
        {
            if (!retry)
            {
                thread.Pending = live.Draft(thread.Room, file?.Name ?? Composer.Text) with { File = file };
                if (file == null) Composer.Clear();
            }
            thread.Sending = true;
            RenderChat(false);
            var result = await live.Send(thread.Pending!, retry);
            if (accounts.Version != version || threads.GetValueOrDefault(thread.Room.Id) != thread) return;
            thread.Lines[result.Id] = result;
            thread.Pending = null;
            SetStatus("Accepted");
        }
        catch (Exception ex)
        {
            if (accounts.Version != version) return;
            if ((ex is GatewayError { Status: 400 or 403 or 409 or 410 or 413 or 422 }
                 or GatewayError { Code: "SEND_ADMISSION_CHANGED" or "UNSUPPORTED_UPLOAD" or "sealedTooLarge" or "sealedInvalid" }) && thread.Pending is { } failed)
            {
                thread.Pending = null;
                if (failed.File == null) thread.Draft = failed.Text + (thread.Draft == "" ? "" : "\n" + thread.Draft);
                if (current == thread) Composer.Text = thread.Draft;
            }
            ShowError("Send", ex);
        }
        finally
        {
            thread.Sending = false;
            if (accounts.Version == version)
            {
                if (current == thread) RenderChat(true);
                RenderList();
            }
        }
    }
}
