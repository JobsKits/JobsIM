import { useEffect, useId, useRef, useState } from "react";
import { ChevronDown, RefreshCw, Search, Users } from "lucide-react";
import { ApiError, api, json } from "./api";
import { authSnapshot, authSnapshotCurrent, type AuthSnapshot } from "./AuthSession";

type Label = (key: string) => string;
type RequestOwner = {
  auth: AuthSnapshot;
  signal: AbortSignal;
  pending: boolean;
};

const discovery = {
  label: "usernameDiscovery", icon: Search, path: "/me/profile-discovery", field: "allowed",
};
const inviteConfirmation = {
  label: "groupInviteConfirmation", icon: Users, path: "/conversations/invitation-confirmation", field: "enabled",
};

export default function SettingsPrivacy({ label, ownerKey, allowGroupInvitations, onAccepted }: {
  label: Label;
  ownerKey: string;
  allowGroupInvitations: boolean;
  onAccepted: () => void;
}) {
  return <>
    <PrivacySetting key={ownerKey + "|discovery"} label={label} preference={discovery} />
    {allowGroupInvitations && <>
      <PrivacySetting key={ownerKey + "|confirm-invites"} label={label} preference={inviteConfirmation} />
      <InvitationInbox key={ownerKey + "|invite-inbox"} label={label} onAccepted={onAccepted} />
    </>}
  </>;
}

function useRequestOwner() {
  const owner = useRef<RequestOwner | null>(null);
  useEffect(() => {
    const controller = new AbortController();
    owner.current = { auth: authSnapshot(), signal: controller.signal, pending: false };
    return () => controller.abort();
  }, []);
  return owner;
}

function current(owner: RequestOwner | null): owner is RequestOwner {
  return owner !== null && !owner.signal.aborted && authSnapshotCurrent(owner.auth);
}

type PreferenceState =
  | { status: "loading" | "unsupported" | "failed" | "unconfirmed" }
  | { status: "ready" | "saving"; enabled: boolean };

function PrivacySetting({ label, preference }: { label: Label; preference: typeof discovery }) {
  const owner = useRequestOwner();
  const [currentValue, setCurrentValue] = useState<PreferenceState>({ status: "loading" });
  const { icon: Icon } = preference;

  async function update(enabled?: boolean) {
    const request = owner.current;
    if (!current(request) || request.pending) return;
    request.pending = true;
    const write = enabled !== undefined;
    setCurrentValue(write ? { status: "saving", enabled: !enabled } : { status: "loading" });
    try {
      const changes = write ? json("PUT", { [preference.field]: enabled }) : {};
      const result = await api<Record<string, unknown>>(preference.path, {
        ...changes, signal: request.signal, cache: "no-store", redirect: "error",
      });
      const confirmed = result?.[preference.field];
      if (typeof confirmed !== "boolean") throw new SyntaxError("Invalid privacy preference response");
      if (current(request)) setCurrentValue({ status: "ready", enabled: confirmed });
    } catch (error) {
      if (!current(request)) return;
      if (unsupported(error)) setCurrentValue({ status: "unsupported" });
      else setCurrentValue({ status: write && uncertain(error) ? "unconfirmed" : "failed" });
    } finally {
      request.pending = false;
    }
  }

  useEffect(() => { void update(); }, [preference]);

  const title = label(preference.label);
  const rowLabel = <>
    <span className="settings-row-icon"><Icon size={18} aria-hidden="true" /></span>
    <span className="settings-row-label">{title}</span>
  </>;
  if (currentValue.status === "ready" || currentValue.status === "saving") {
    const saving = currentValue.status === "saving";
    return <button type="button" className="settings-row" role="switch" aria-label={title}
      aria-checked={currentValue.enabled} aria-busy={saving} aria-disabled={saving}
      onClick={() => { void update(!currentValue.enabled); }}>
      {rowLabel}<span className="settings-switch" data-on={currentValue.enabled} aria-hidden="true" />
    </button>;
  }
  if (currentValue.status === "failed" || currentValue.status === "unconfirmed") {
    return <div className="settings-privacy-status">
      <button type="button" className="settings-row" aria-label={`${title} · ${label("reload")}`}
        onClick={() => { void update(); }}>
        {rowLabel}<span className="settings-row-value"><RefreshCw size={16} aria-hidden="true" />{label("reload")}</span>
      </button>
      <p className="self-state-hint" role="status">{label(currentValue.status === "unconfirmed" ? "unknownResult" : "failure")}</p>
    </div>;
  }
  return <div className="settings-row">
    {rowLabel}<span className="settings-row-value" role="status">{label(currentValue.status === "loading" ? "working" : "notSupported")}</span>
  </div>;
}

type GroupInvitation = {
  id: string;
  conversationId: string;
  title: string;
  inviterName?: string;
  expiresAt: number;
};
type InboxState =
  | { status: "loading" | "unsupported" | "failed" }
  | { status: "ready"; items: GroupInvitation[] };

const invitationInbox = "/conversations/member-invitations";
const objectID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

function InvitationInbox({ label, onAccepted }: { label: Label; onAccepted: () => void }) {
  const owner = useRequestOwner();
  const contents = useId();
  const [expanded, setExpanded] = useState(false);
  const [inbox, setInbox] = useState<InboxState>({ status: "loading" });
  const [accepting, setAccepting] = useState("");
  const [feedback, setFeedback] = useState("");

  async function read(request: RequestOwner) {
    try {
      const result = await api<{ items: unknown }>(invitationInbox, {
        signal: request.signal, cache: "no-store", redirect: "error",
      });
      const items = parseInvitations(result?.items);
      if (current(request)) setInbox({ status: "ready", items });
    } catch (error) {
      if (current(request)) setInbox({ status: unsupported(error) ? "unsupported" : "failed" });
    }
  }

  async function refresh() {
    const request = owner.current;
    if (!current(request) || request.pending) return;
    request.pending = true;
    setInbox({ status: "loading" });
    try {
      await read(request);
    } finally {
      request.pending = false;
    }
  }

  async function accept(invite: GroupInvitation) {
    const request = owner.current;
    if (!current(request) || request.pending) return;
    if (invite.expiresAt <= Date.now()) {
      setFeedback("groupInvitationUnavailable");
      void refresh();
      return;
    }
    request.pending = true;
    setAccepting(invite.id);
    setFeedback("");
    try {
      await acceptOriginal(request, invite);
      if (!current(request)) return;
      setInbox(previous => previous.status === "ready"
        ? { status: "ready", items: previous.items.filter(row => row.id !== invite.id) }
        : previous);
      setFeedback("saved");
      onAccepted();
    } catch (error) {
      if (!current(request)) return;
      setFeedback(error instanceof ApiError && error.code === "GROUP_INVITATION_UNAVAILABLE"
        ? "groupInvitationUnavailable" : uncertain(error) ? "unknownResult" : "failure");
      await read(request);
    } finally {
      request.pending = false;
      if (current(request)) setAccepting("");
    }
  }

  return <div className="settings-invitations">
    <button type="button" className="settings-row" aria-controls={contents} aria-expanded={expanded} onClick={() => {
      setExpanded(!expanded);
      if (!expanded) void refresh();
    }}>
      <span className="settings-row-icon"><Users size={18} aria-hidden="true" /></span>
      <span className="settings-row-label">{label("groupInvitations")}</span>
      <span className="settings-row-value"><ChevronDown size={16} aria-hidden="true" /></span>
    </button>
    <div id={contents} hidden={!expanded} className="settings-invitation-list">
      {feedback && <p className="self-state-hint" role="status">{label(feedback)}</p>}
      {inbox.status === "ready" ? <>
        {inbox.items.length === 0
          ? <p className="self-state-hint">{label("groupInvitationsEmpty")}</p>
          : <ul>{inbox.items.map(row => <li key={row.id} className="settings-invitation">
            <div><strong>{row.title}</strong>{row.inviterName && <small>{row.inviterName}</small>}</div>
            <button type="button" className="secondary" disabled={!!accepting}
              onClick={() => { void accept(row); }}>{label(accepting === row.id ? "working" : "accept")}</button>
          </li>)}</ul>}
        <button type="button" className="secondary" disabled={!!accepting} onClick={() => { void refresh(); }}>
          <RefreshCw size={16} aria-hidden="true" />{label("reload")}
        </button>
      </> : <p className="self-state-hint" role="status">
        {label(inbox.status === "loading" ? "working" : inbox.status === "unsupported" ? "notSupported" : "failure")}
        {inbox.status === "failed" && <button type="button" className="secondary" onClick={() => { void refresh(); }}>{label("reload")}</button>}
      </p>}
    </div>
  </div>;
}

function parseInvitations(value: unknown): GroupInvitation[] {
  if (!Array.isArray(value)) throw new SyntaxError("Invalid invitations response");
  const items = new Map<string, GroupInvitation>();
  for (const row of value) {
    if (!row || typeof row !== "object" || typeof row.id !== "string" || !objectID.test(row.id) ||
        typeof row.conversationId !== "string" || !objectID.test(row.conversationId) ||
        typeof row.title !== "string" || !row.title.trim() || typeof row.expiresAt !== "string") continue;
    const expiresAt = Date.parse(row.expiresAt);
    if (!Number.isFinite(expiresAt) || expiresAt <= Date.now()) continue;
    items.set(row.id, { id: row.id, conversationId: row.conversationId, title: row.title, expiresAt,
      inviterName: typeof row.inviterName === "string" ? row.inviterName.trim() : undefined });
  }
  return [...items.values()];
}

async function acceptOriginal(owner: RequestOwner, invite: GroupInvitation) {
  const options = { ...json("POST", { inviteId: invite.id }), signal: owner.signal, redirect: "error" as const };
  const submit = async () => {
    const result = await api<{ status: unknown; conversation: { id?: unknown } }>(invitationInbox + "/accept", options);
    if (result?.status !== "joined" || result.conversation?.id !== invite.conversationId) {
      throw new SyntaxError("Invalid invitation acceptance response");
    }
  };
  try {
    await submit();
  } catch (error) {
    // The service checks the original recipient and replays the accepted generation for the same ID.
    if (!current(owner) || !uncertain(error)) throw error;
    await submit();
  }
}

function unsupported(error: unknown): boolean {
  return error instanceof ApiError && [404, 405, 501].includes(error.status);
}

function uncertain(error: unknown): boolean {
  return error instanceof TypeError || error instanceof SyntaxError ||
    (error instanceof DOMException && error.name === "TimeoutError") ||
    (error instanceof ApiError && [502, 503, 504].includes(error.status));
}
