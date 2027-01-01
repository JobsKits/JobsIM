// Created by Jobs on 2026年12月19日，星期六.
namespace JobsIM;

// 会话只保留当前成员代际的可见正文、编辑草稿和一笔未决原单。
sealed class ThreadState(Room room)
{
    public Room Room = room;
    public string Draft = "";
    public Intent? Pending;
    public bool Sending { get; set; }
    public bool Verified { get; set; }
    public bool LoadingEarlier { get; set; }
    public int? LoadVersion { get; set; }
    public int VisibleCount = 300;
    public bool Changed = true;
    public string Cursor = "0";
    public string? EarlierEnd { get; set; }
    public Dictionary<string, ChatLine> Lines = new();

    public bool MatchesMessage(string query) => Verified && query.Length != 0 && Lines.Values.Any(line =>
        !line.Deleted && !line.ContentUnavailable && (line.Marker is null or "sealedLegacy") &&
        line.Text.Contains(query, StringComparison.CurrentCultureIgnoreCase));
}

sealed class DesktopAccount
{
    public Client Connection { get; }
    public string Scope { get; }
    public string UserId { get; }
    public string Username { get; }
    public bool Hidden { get; set; }
    public Dictionary<string, ThreadState> Threads { get; } = new();
    public string? SelectedRoom { get; set; }
    public bool HasUnsent => Threads.Values.Any(t => t.Draft.Length != 0 || t.Pending != null || t.Sending);

    public DesktopAccount(Client live)
    {
        if (live.Self is not { } person || !Guid.TryParseExact(person.Id, "D", out var id) || id == Guid.Empty)
            throw new GatewayError("INVALID_SESSION");
        Connection = live;
        Scope = live.LoginScope;
        UserId = person.Id;
        Username = person.Username;
    }
}

// 登录历史只供输入框回填。这里保管本次运行中的独立连接和内存数据，始终只有一个前台账号。
sealed class DesktopAccounts : IDisposable
{
    readonly List<DesktopAccount> entries = [];
    public DesktopAccount? Current { get; private set; }
    public DesktopAccount? ReturnTo { get; private set; }
    public int Version { get; private set; }
    public bool HasUnsent => entries.Any(item => item.HasUnsent);
    public IEnumerable<DesktopAccount> Choices => entries.Where(item => !item.Hidden && item.Scope == Current?.Scope);

    public void CheckConnection(string scope)
    {
        if (ReturnTo is { } source && source.Scope != scope) throw new GatewayError("DEPLOYMENT_CHANGED");
    }

    public void CheckLogin(string scope, string username)
    {
        if (Current != null) throw new GatewayError("SESSION_ACTIVE");
        if (ReturnTo == null) return;
        CheckConnection(scope);
        if (entries.Any(item => !item.Hidden && item.Scope == scope && item.Username == username))
            throw new GatewayError("ACCOUNT_ALREADY_ACTIVE");
    }

    public DesktopAccount? Existing(DesktopAccount account) =>
        entries.Find(item => item.Scope == account.Scope && item.UserId == account.UserId);

    public void SignIn(DesktopAccount account)
    {
        CheckLogin(account.Scope, account.Username);
        if (Existing(account) is { } old)
        {
            if (ReturnTo != null && !old.Hidden) throw new GatewayError("ACCOUNT_ALREADY_ACTIVE");
            entries.Remove(old);
            old.Connection.Dispose();
        }
        entries.Insert(0, account);
        SetCurrent(account);
    }

    public void BeginAdd()
    {
        ReturnTo = Current ?? throw new GatewayError("SIGNED_OUT");
        SetCurrent(null);
    }

    public Task CancelAdd()
    {
        if (ReturnTo is not { } source) throw new GatewayError("REAUTH_REQUIRED", 401);
        return VerifyAndActivate(source, returning: true);
    }

    public void Hide(DesktopAccount item)
    {
        if (item != Current && Choices.Contains(item)) item.Hidden = true;
    }

    public Task Switch(DesktopAccount target)
    {
        if (target == Current || !Choices.Contains(target)) throw new GatewayError("INVALID_ACCOUNT");
        return VerifyAndActivate(target, returning: false);
    }

    async Task VerifyAndActivate(DesktopAccount target, bool returning)
    {
        int revision = Version;
        // 等待期间可能已登录其他账号、移除入口或重新进入添加页。
        bool StillSelected() => revision == Version && (returning
            ? Current == null && ReturnTo == target
            : target != Current && Choices.Contains(target));
        try
        {
            if (target.Connection.Self?.Id != target.UserId) throw new GatewayError("REAUTH_REQUIRED", 401);
            await target.Connection.VerifyAccount(target.Scope, target.UserId);
        }
        catch (GatewayError error) when (error.SessionEnded)
        {
            if (StillSelected()) Remove(target);
            throw;
        }
        if (!StillSelected()) throw new OperationCanceledException();
        SetCurrent(target);
    }

    public void Invalidate(string scope, string username)
    {
        var item = entries.Find(item => item.Scope == scope && item.Username == username);
        if (item != null && item != Current) Remove(item);
    }

    void Remove(DesktopAccount item)
    {
        if (ReturnTo == item) ReturnTo = null;
        entries.Remove(item);
        item.Connection.Dispose();
    }

    public DesktopAccount? SignOut()
    {
        var previous = Current;
        if (previous != null) entries.Remove(previous);
        ReturnTo = null;
        SetCurrent(null);
        return previous;
    }

    void SetCurrent(DesktopAccount? next)
    {
        // 快速 A → B → A 后，旧请求仍持有同一连接，另用激活代次区分。
        Version++;
        if (Current != null)
            foreach (var room in Current.Threads.Values) room.Verified = false;
        Current = next;
        if (next != null) ReturnTo = null;
    }

    public void Dispose()
    {
        SetCurrent(null);
        ReturnTo = null;
        foreach (var item in entries) item.Connection.Dispose();
        entries.Clear();
    }
}
