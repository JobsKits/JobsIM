// Created by Jobs on 2026年12月19日，星期六.
namespace JobsIM;

sealed class LoginEntries
{
    public sealed record Account(string Username, string UserId, string? Password, string Scope)
    {
        public override string ToString() => Username;
    }
    public List<Account> Accounts { get; init; } = [];

    public IEnumerable<Account> ForScope(string scope) => Accounts.Where(a => a.Scope == scope);

    public void Record(string scope, Person user, string? password)
    {
        if (!Guid.TryParseExact(user.Id, "D", out var id) || id == Guid.Empty || string.IsNullOrWhiteSpace(user.Username))
            throw new GatewayError("INVALID_SESSION");
        Accounts.RemoveAll(a => a.Scope == scope && (a.UserId == user.Id || a.Username == user.Username));
        Accounts.Insert(0, new(user.Username, user.Id, password, scope));
    }

    public bool ForgetPassword(string scope, string username) =>
        ClearPasswords(a => a.Scope == scope && a.Username == username);

    public bool Invalidate(string username, string? userId = null) =>
        ClearPasswords(a => userId != null ? a.UserId == userId : a.Username == username);

    bool ClearPasswords(Predicate<Account> matches)
    {
        bool changed = false;
        for (var i = 0; i < Accounts.Count; i++)
        {
            var entry = Accounts[i];
            if (entry.Password == null || !matches(entry)) continue;
            Accounts[i] = entry with { Password = null };
            changed = true;
        }
        return changed;
    }
}
