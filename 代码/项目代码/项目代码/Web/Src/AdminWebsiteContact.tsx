// Created by Jobs on 2026年12月8日，星期二.

import { useCallback, useEffect, useRef, useState, type FormEvent } from "react";
import { Download, Paperclip, X } from "lucide-react";
import { ApiError, api, apiBytes, json } from "./api";
import "./AdminWebsiteContact.css";

const inboxPath = "/admin/website-contact";
const replyLimit = 2000;
const attachmentLimit = 9;
const attachmentBytesLimit = 1_000_000_000;
const chunkBytes = 1024 * 1024;
const pollEveryMs = 12000;
const requestTimeoutMs = 8000;
const uploadTimeoutMs = 60000;
const downloadTimeoutMs = 15 * 60 * 1000;

type Labels = (key: string) => string;
type InboxThread = { id: string; updatedAt: string; waiting: boolean };
type InboxPage = { items: InboxThread[]; nextCursor?: string };
type MessageAttachment = { id: string; name: string; size: number };
type InboxMessage = { id: string; text: string; own: boolean; createdAt: string; attachments?: MessageAttachment[] };
type PendingFile = { id: string; file: File; uploaded: number; started: boolean };
type ReplyPayload = { clientId: string; text: string; attachments: string[] };
type ReplyDraft = { text: string; files: PendingFile[]; submitted?: ReplyPayload };

function attachmentPath(thread: string, id: string): string {
  return thread + "/attachments/" + encodeURIComponent(id);
}

function errorLabel(error: unknown): string {
  if (!(error instanceof ApiError)) return "failure";
  if (error.code === "WEBSITE_CONTACT_ATTACHMENT_QUOTA") return "websiteContactFileQuota";
  if (error.status === 413) return "websiteContactFileSize";
  if (error.status === 401) return "sessionExpired";
  if (error.status === 403 || error.status === 404) return "contentUnavailable";
  return "failure";
}

function useInboxRead<T>(path: string, poll: boolean) {
  const [result, setResult] = useState<{ path: string; data?: T; error?: string }>();
  const [version, setVersion] = useState(0);
  const reload = useCallback(() => setVersion(version => version + 1), []);

  useEffect(() => {
    const scope = new AbortController();
    let reading = false;
    async function read() {
      if (scope.signal.aborted || reading) return;
      reading = true;
      try {
        const data = await api<T>(path, { signal: scope.signal }, requestTimeoutMs);
        if (!scope.signal.aborted) setResult({ path, data });
      } catch (error) {
        if (!scope.signal.aborted) setResult({ path, error: errorLabel(error) });
      } finally {
        reading = false;
      }
    }
    function readIfVisible() {
      if (!document.hidden) void read();
    }
    void read();
    if (!poll) return () => scope.abort();

    const timer = window.setInterval(readIfVisible, pollEveryMs);
    document.addEventListener("visibilitychange", readIfVisible);
    return () => {
      scope.abort();
      window.clearInterval(timer);
      document.removeEventListener("visibilitychange", readIfVisible);
    };
  }, [path, poll, version]);

  return { ...(result?.path === path ? result : undefined), reload };
}

function Timestamp({ value, locale }: { value: string; locale: string }) {
  return <time dateTime={value}>{new Date(value).toLocaleString(locale === "system" ? undefined : locale, {
    dateStyle: "short",
    timeStyle: "short",
  })}</time>;
}

function VisitorThread({ id, t, locale, canWrite, draft, onDraft, onBack, onReply }: {
  id: string;
  t: Labels;
  locale: string;
  canWrite: boolean;
  draft: ReplyDraft;
  onDraft: (draft?: ReplyDraft) => void;
  onBack: () => void;
  onReply: () => void;
}) {
  const path = inboxPath + "/" + encodeURIComponent(id);
  const history = useInboxRead<{ items: InboxMessage[] }>(path + "/history", true);
  const posting = useRef<AbortController | undefined>(undefined);
  const download = useRef<AbortController | undefined>(undefined);
  const title = useRef<HTMLHeadingElement>(null);
  const messages = useRef<HTMLOListElement>(null);
  const filePicker = useRef<HTMLInputElement>(null);
  const followLatest = useRef(true);
  const [sending, setSending] = useState(false);
  const [writeError, setWriteError] = useState("");
  const [downloading, setDownloading] = useState("");
  const [downloadError, setDownloadError] = useState("");
  const text = draft.text.trim();
  const length = Array.from(text).length;
  const totalBytes = draft.files.reduce((total, { file }) => total + file.size, 0);
  const uploadedBytes = draft.files.reduce((total, { uploaded }) => total + uploaded, 0);
  const canSend = canWrite && !!history.data && (length > 0 || draft.files.length > 0) && length <= replyLimit && !sending;

  useEffect(() => {
    title.current?.focus();
    return () => {
      posting.current?.abort();
      download.current?.abort();
    };
  }, []);

  useEffect(() => {
    const list = messages.current;
    if (list && followLatest.current) list.scrollTop = list.scrollHeight;
  }, [history.data]);

  async function reply(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!canSend || posting.current) return;
    const request = new AbortController();
    const attachments = draft.files.map(({ id }) => id);
    const original = draft.submitted;
    const sameAttachments = original?.attachments.length === attachments.length &&
      original.attachments.every((id, index) => id === attachments[index]);
    const payload = original?.text === text && sameAttachments ? original : { text, attachments, clientId: crypto.randomUUID() };
    let files = draft.files;
    posting.current = request;
    setWriteError("");
    setSending(true);
    try {
      for (const pending of draft.files) {
        const { id, file } = pending;
        const query = new URLSearchParams({ name: file.name, size: String(file.size) });
        for (let offset = pending.uploaded; offset < file.size;) {
          files = files.map(item => item.id === id ? { ...item, started: true } : item);
          onDraft({ text: draft.text, files, submitted: payload });
          const index = Math.floor(offset / chunkBytes);
          const end = Math.min(offset + chunkBytes, file.size);
          await api<void>(attachmentPath(path, id) + "/chunks/" + index + "?" + query, {
            method: "PUT",
            headers: { "Content-Type": "application/octet-stream" },
            body: file.slice(offset, end),
            signal: request.signal,
          }, uploadTimeoutMs);
          if (request.signal.aborted) return;
          offset = end;
          files = files.map(item => item.id === id ? { ...item, uploaded: end } : item);
          onDraft({ text: draft.text, files, submitted: payload });
        }
      }
      onDraft({ text: draft.text, files, submitted: payload });
      await api<{ id: string }>(path + "/reply", { ...json("POST", payload), signal: request.signal }, requestTimeoutMs);
      if (request.signal.aborted) return;
      onDraft();
      history.reload();
      onReply();
    } catch (error) {
      if (request.signal.aborted) return;
      setWriteError(errorLabel(error));
      if (error instanceof ApiError && [401, 403, 404].includes(error.status)) history.reload();
    } finally {
      if (!request.signal.aborted) {
        posting.current = undefined;
        setSending(false);
      }
    }
  }

  function chooseFiles(selection: FileList | null) {
    if (!canWrite || posting.current || !selection?.length) return;
    const selected = Array.from(selection);
    if (selected.length + draft.files.length > attachmentLimit) {
      setWriteError("websiteContactFileCount");
      return;
    }
    if (selected.some(file => file.size === 0) ||
      selected.reduce((bytes, file) => bytes + file.size, totalBytes) > attachmentBytesLimit) {
      setWriteError("websiteContactFileSize");
      return;
    }
    onDraft({ ...draft, files: [...draft.files, ...selected.map(file => ({
      id: crypto.randomUUID(), file, uploaded: 0, started: false,
    }))] });
    setWriteError("");
  }

  async function removeFile(file: PendingFile) {
    if (!canWrite || posting.current) return;
    const request = new AbortController();
    posting.current = request;
    setWriteError("");
    setSending(true);
    try {
      if (file.started) {
        try {
          await api<void>(attachmentPath(path, file.id), { method: "DELETE", signal: request.signal }, requestTimeoutMs);
        } catch (error) {
          if (!(error instanceof ApiError && error.status === 404)) throw error;
        }
      }
      if (!request.signal.aborted) onDraft({ text: draft.text, files: draft.files.filter(item => item.id !== file.id) });
    } catch (error) {
      if (!request.signal.aborted) setWriteError(errorLabel(error));
    } finally {
      if (!request.signal.aborted) {
        posting.current = undefined;
        setSending(false);
      }
    }
  }

  async function downloadFile(file: MessageAttachment) {
    if (download.current) return;
    const request = new AbortController();
    download.current = request;
    setDownloading(file.id);
    setDownloadError("");
    try {
      const blob = await apiBytes(attachmentPath(path, file.id), { signal: request.signal }, downloadTimeoutMs);
      if (request.signal.aborted) return;
      if (blob.size !== file.size) throw Error("Incomplete attachment download");
      const url = URL.createObjectURL(blob);
      const link = document.createElement("a");
      link.href = url;
      link.download = file.name;
      document.body.append(link);
      link.click();
      link.remove();
      window.setTimeout(() => URL.revokeObjectURL(url), 60000);
    } catch (error) {
      if (!request.signal.aborted) setDownloadError(errorLabel(error));
    } finally {
      if (!request.signal.aborted) {
        download.current = undefined;
        setDownloading("");
      }
    }
  }

  return (
    <section className="admin-website-thread" aria-labelledby="admin-website-thread-title">
      <header className="admin-website-contact-bar">
        <button type="button" className="admin-website-back" onClick={onBack}>{t("back")}</button>
        <h2 tabIndex={-1} ref={title} id="admin-website-thread-title">{t("websiteContactVisitor")} {id.slice(0, 8)}</h2>
        <button type="button" onClick={history.reload}>{t("websiteContactRefresh")}</button>
      </header>
      {history.error ? <p role="status">{t(history.error)}</p> : !history.data ? (
        <p role="status">{t("working")}</p>
      ) : (
        <>
          <ol
            className="admin-website-messages"
            aria-labelledby="admin-website-thread-title"
            tabIndex={0}
            ref={messages}
            onScroll={event => {
              const list = event.currentTarget;
              followLatest.current = list.scrollHeight - list.scrollTop - list.clientHeight < 32;
            }}
          >
            {history.data.items.map(message => (
              <li className={message.own ? "admin-website-message-staff" : undefined} key={message.id}>
                <div>
                  <span>{t(message.own ? "admin" : "websiteContactVisitor")}</span>
                  <Timestamp value={message.createdAt} locale={locale} />
                </div>
                {message.text && <p>{message.text}</p>}
                {!!message.attachments?.length && (
                  <ul className="admin-website-attachments">
                    {message.attachments.map(attachment => (
                      <li key={attachment.id}>
                        <button type="button" aria-label={t("download") + " " + attachment.name}
                          disabled={!!downloading} onClick={() => void downloadFile(attachment)}>
                          <Download size={17} aria-hidden />
                          <span>{downloading === attachment.id ? t("working") : attachment.name}</span>
                        </button>
                      </li>
                    ))}
                  </ul>
                )}
              </li>
            ))}
          </ol>
          {canWrite && (
            <form className="admin-website-reply" onSubmit={reply}>
              <label htmlFor="admin-website-reply">{t("reply")}</label>
              <textarea
                id="admin-website-reply"
                value={draft.text}
                rows={3}
                disabled={sending}
                aria-describedby="admin-website-length"
                aria-invalid={length > replyLimit}
                onChange={event => onDraft({ ...draft, text: event.target.value })}
              />
              {!!draft.files.length && (
                <ul className="admin-website-attachments">
                  {draft.files.map(file => (
                    <li key={file.id}>
                      <span>{file.file.name}</span>
                      <button type="button" aria-label={t("remove") + " " + file.file.name} disabled={sending} onClick={() => void removeFile(file)}>
                        <X size={17} aria-hidden />
                      </button>
                    </li>
                  ))}
                </ul>
              )}
              {sending && totalBytes > 0 && uploadedBytes < totalBytes && (
                <progress className="admin-website-upload" aria-label={t("working")} value={uploadedBytes} max={totalBytes} />
              )}
              <input type="file" hidden multiple ref={filePicker} onChange={event => {
                chooseFiles(event.currentTarget.files);
                event.currentTarget.value = "";
              }} />
              <span id="admin-website-length">{length} / {replyLimit}</span>
              <button type="button" className="admin-website-attach" aria-label={t("websiteContactChooseFiles")} title={t("websiteContactChooseFiles")}
                disabled={sending || draft.files.length >= attachmentLimit} onClick={() => filePicker.current?.click()}>
                <Paperclip size={19} aria-hidden />
              </button>
              <button type="submit" className="primary" disabled={!canSend}>{t(sending ? "working" : "send")}</button>
            </form>
          )}
        </>
      )}
      {downloadError && <p role="alert">{t(downloadError)}</p>}
      {writeError && <p role="alert">{t(writeError)}</p>}
    </section>
  );
}

export default function AdminWebsiteContact({ t, locale, canWrite }: { t: Labels; locale: string; canWrite: boolean }) {
  const [before, setBefore] = useState<string[]>([]);
  const [selected, setSelected] = useState("");
  const [drafts, setDrafts] = useState<Record<string, ReplyDraft>>({});
  const lastContact = useRef<HTMLButtonElement>(null);
  const cursor = before.at(-1);
  const list = useInboxRead<InboxPage>(cursor ? inboxPath + "?before=" + encodeURIComponent(cursor) : inboxPath, !cursor);
  const nextCursor = list.data?.nextCursor;

  function changePage(cursors: string[]) {
    setBefore(cursors);
    setSelected("");
  }

  function closeThread() {
    setSelected("");
    requestAnimationFrame(() => lastContact.current?.focus());
  }

  return (
    <div className="admin-website-contact" data-thread-open={!!selected}>
      <section className="admin-website-inbox" aria-label={t("websiteContact")}>
        <header className="admin-website-contact-bar">
          <button type="button" onClick={list.reload}>{t("websiteContactRefresh")}</button>
        </header>
        {list.error ? <p role="status">{t(list.error)}</p> : !list.data ? (
          <p role="status">{t("working")}</p>
        ) : list.data.items.length ? (
          <ul>
            {list.data.items.map(item => (
              <li key={item.id}>
                <button type="button" aria-current={selected === item.id ? "true" : undefined} onClick={event => {
                  lastContact.current = event.currentTarget;
                  setSelected(item.id);
                }}>
                  <strong>{t("websiteContactVisitor")} {item.id.slice(0, 8)}</strong>
                  <span className={item.waiting ? "admin-website-waiting" : undefined}>{t(item.waiting ? "websiteContactWaiting" : "websiteContactReplied")}</span>
                  <Timestamp value={item.updatedAt} locale={locale} />
                </button>
              </li>
            ))}
          </ul>
        ) : <p role="status">{t("websiteContactEmpty")}</p>}
        {(before.length > 0 || nextCursor) && (
          <footer className="admin-website-contact-bar">
            {!!before.length && <button type="button" onClick={() => changePage(before.slice(0, -1))}>{t("back")}</button>}
            {nextCursor && <button type="button" onClick={() => changePage([...before, nextCursor])}>{t("loadMore")}</button>}
          </footer>
        )}
      </section>
      {selected ? (
        <VisitorThread
          key={selected}
          id={selected}
          t={t}
          locale={locale}
          canWrite={canWrite}
          draft={drafts[selected] ?? { text: "", files: [] }}
          onDraft={draft => setDrafts(current => {
            const next = { ...current };
            if (draft) next[selected] = draft;
            else delete next[selected];
            return next;
          })}
          onBack={closeThread}
          onReply={list.reload}
        />
      ) : <p className="admin-website-no-selection">{t("noSelection")}</p>}
    </div>
  );
}
