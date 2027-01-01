import { PrivateChat } from "./E2EE";
import { fileContent } from "./E2EEProtocol";
import E2EEPanel, { EncryptedFile, encryptedLabel, encryptionError } from "./E2EEPanel";
import { ProfileAvatarHistory } from "./ProfileAvatarHistory";
import { PasswordPair, AccountLink, ImageCaptcha, type PasswordCheck } from "./ContactFields";
import { AccountRecovery } from "./AccountHelp";
import { ProfileContacts } from "./ProfileContacts";
import { ContactDirectoryRows } from "./ContactDirectoryRows";
import { isRectInVisibleViewport, useVisibleViewport } from "./useVisibleViewport";
import { authProtocol, authSnapshot, authSnapshotCurrent, clearInitialProofs, expireInitial, finishActivatedInitial, finishInitial, hasAuthResponsibility, matchesInitialProof, pendingInitial, prepareInitial, retainInitialProof, unconfirmedInitial, type InitialAuth } from "./AuthSession";
import PrivateMedia from "./PrivateMedia";
import { MessageTab, type UnreadSnapshot } from "./MessageTab";
import { prepareAvatarFile } from "./AvatarFile";
import { type AvatarCancellation, cancellationPurpose, pendingAvatarCancellations, rememberAvatarCancellation } from "./AvatarCancellation";
import AudioRecorderPanel from "./AudioRecorderPanel";
import { VideoCallDialog, requestRTC, useVideoCall, useVideoCallForeground, videoCallLabel } from "./VideoCall";
import AttachmentSendPanel from "./AttachmentSendPanel";
import { AttachmentSendActions, type AttachmentSendContext } from "./AttachmentSendActions";
import { acceptAttachmentMessage, linkAttachmentEnqueue, withAttachmentPublication } from "./AttachmentSendStore";
import { attachmentLabel } from "./AttachmentSendLabels";
import { runDurableSync } from "./SyncEngine";
import { createLiveSync, syncSocketFactory, type SyncPullResult } from "./LiveSync";
import { appendedMessageIds, newMessagesLabel, restoreThreadAnchor, visibleThreadAnchor, type ThreadAnchor } from "./ThreadViewport";
import { adoptSelfDraft, hasDurableSyncResponsibility, loadPersonalState } from "./SyncStore";
import { SelfStateActions } from "./SelfStateActions";
import SelfStatePanel from "./SelfStatePanel";
import SelfDraftRecovery from "./SelfDraftRecovery";
import SettingsWorkspace, { SettingsRow, useSettingsNavigation, type SettingsPage } from "./SettingsWorkspace";
import SettingsPrivacy from "./SettingsPrivacy";
import { settingsLabel } from "./SettingsLabels";
import DataExportPanel from "./DataExportPanel";
import { dataExportLabel } from "./DataExportLabels";
import PasswordChangePanel from "./PasswordChangePanel";
import type { PasswordChangeContext } from "./PasswordChangeActions";
import { userPasswordMinimum } from "./PasswordChangeProtocol";
import { passwordChangeLabel } from "./PasswordChangeLabels";
import AccountDeletionPanel from "./AccountDeletionPanel";
import type { AccountDeletionContext } from "./AccountDeletionActions";
import { accountDeletionLabel } from "./AccountDeletionLabels";
import GroupGovernancePanel from "./GroupGovernancePanel";
import GroupJoinPanel from "./GroupJoinPanel";
import { MigrationPanel } from "./MigrationPanel";
import { migrationLabel } from "./MigrationLabels";
import { ReceiptPanel } from "./ReceiptPanel";
import { receiptLabel } from "./ReceiptLabels";
import type { GroupGovernanceContext } from "./GroupGovernanceActions";
import { groupLabel } from "./GroupGovernanceLabels";
import type { DataExportContext } from "./DataExportActions";
import { emptyPersonalState, personalStateRecord, type PersonalState } from "./SelfStateProtocol";
import { selfLabel } from "./SelfStateLabels";
import { compareMessageOrder, materializeSyncSpace, refreshSyncForwardViews, validOriginalMessageResult } from "./SyncView";
import { SyncProtocolError } from "./SyncProtocol";
import { applyGlobalMessages } from "./GlobalMessages";
import { applyKnownGlobals, bindMessageNamespace, refreshMessageFacts, subscribeGlobalMessages } from "./MessageFacts";
import {
  attachmentPath,
  messagePayload,
  mergeMessageProjection,
  unavailableForward,
} from "./forward";
import {
  Fragment,
  useState,
  useEffect,
  useLayoutEffect,
  useMemo,
  useRef,
  useCallback,
  type FormEvent,
  type ReactNode,
} from "react";
import {
  MessageCircle,
  Users,
  Bookmark,
  Settings,
  Plus,
  Search,
  ArrowLeft,
  ArrowDown,
  CircleArrowUp,
  MapPin,
  MoreHorizontal,
  Paperclip,
  Send,
  Smile,
  Reply,
  Pin,
  Check,
  CheckCheck,
  RefreshCw,
  ArrowLeftRight,
  WifiOff,
  ShieldCheck,
  LogOut,
  Monitor,
  ChevronDown,
  ChevronRight,
  X,
  Eye,
  EyeOff,
  FileText,
  Download,
  Trash2,
  Copy,
  Edit3,
  CornerUpRight,
  Lock,
  UserRound,
  Server,
  ArchiveRestore,
  FileArchive,
  Flag,
  KeyRound,
  Image as ImageIcon,
  Mic,
  Phone,
  Video,
} from "lucide-react";
import {
  api,
  json,
  ApiError,
  apiBytes,
  clearCredentials,
  resetRequestContext,
  withAuthLifecycle,
} from "./api";
import AdminPanel from "./AdminPanel";
import { supportLogLabels } from "./SupportLogLabels";
import ProductionAdminSetup, { readProductionAdminReminder, verifyProductionAdminSetup } from "./ProductionAdminSetup";
import AdminWorkspace, { type AdminSection } from "./AdminWorkspace";
import AdminWebsiteContact from "./AdminWebsiteContact";
import ReportPanel, { type ReportTarget } from "./ReportPanel";
import GroupControls, { type GroupAction } from "./GroupControls";
import PeerControls from "./PeerControls";
import { usePeerPresence } from "./PeerPresence";
import MessageLookup from "./MessageLookup";
import { chatFeedbackLabel, containsInlineMention, inlineMentionAt, RecallConfirmation, recallRemaining, type MentionToken } from "./ChatFeedback";
import { albumVideoLabel, ChatVideoUploadPreview, useChatVideoUploads } from "./ChatVideoUpload";
import AnnouncementPanel from "./AnnouncementPanel";

import {
  loadSpace,
  saveSpace,
  saveView,
  queueMessage,
  acknowledgeOriginalOutbox,
  freezeConversation,
  freezeOutboxMessage,
  freezeNamespace,
  isolateAuthNamespace,
  prepareOutboxAttempt,
  saveIntent,
  loadIntent,
  clearIntent,
} from "./storage";
import { translate } from "./i18n";
import { pref, rememberPreference, useAppearance } from "./useAppearance";
import {
  emptySpace,
  type Space,
  type User,
  type Message,
  type Conversation,
  type Session,
} from "./types";
type OriginalOutboxProof = { clientMsgId: string; conversationId: string; originalBody: unknown };
async function proveOriginalOutbox(
  candidates: readonly Message[],
  key: string,
  principalId: string,
  epoch: string,
  isCurrent: () => boolean,
  request: typeof api = api,
): Promise<OriginalOutboxProof[]> {
  const proofs: OriginalOutboxProof[] = [];
  const pending = candidates.filter(row => row.e2eeWire && row.sendAttempted && !row.frozen && row.senderId === principalId && (row.restoreEpoch ?? "1") === epoch);
  for (let offset = 0; offset < pending.length; offset += 4) {
    await Promise.all(pending.slice(offset, offset + 4).map(async original => {
      const body = messagePayload(original);
      try {
        const accepted = await request<Message>("/conversations/" + encodeURIComponent(original.conversationId) + "/message-results", json("POST", body));
        if (!isCurrent()) throw new SyncProtocolError("SYNC_CONTEXT_CHANGED");
        if (!validOriginalMessageResult(accepted, principalId, original.conversationId, original.clientMsgId)) return;
        if (!accepted.deleted && !accepted.contentUnavailable && (accepted.e2eeState !== "verified" || accepted.e2eeWire !== original.e2eeWire)) return;
        proofs.push({ clientMsgId: original.clientMsgId, conversationId: original.conversationId, originalBody: body });
      } catch (error) {
        if (!isCurrent()) throw new SyncProtocolError("SYNC_CONTEXT_CHANGED");
        if (error instanceof ApiError && ["NOT_A_MEMBER", "HISTORY_NOT_ALLOWED"].includes(error.code)) {
          if (isCurrent()) await freezeOutboxMessage(key, original.clientMsgId, error.code);
          throw new SyncProtocolError("SYNC_PERMISSION_CHANGED");
        }
        if (error instanceof ApiError && ["RESTORE_EPOCH_CHANGED", "STORE_GENERATION_CHANGED"].includes(error.code)) throw error;
        if (error instanceof ApiError && [403, 404, 409].includes(error.status) && !error.code.startsWith("AUTH_")) return;
        if (error instanceof ApiError && error.status >= 500 && !error.code.startsWith("AUTH_")) return;
        if (error instanceof TypeError || error instanceof DOMException && ["TimeoutError", "NetworkError"].includes(error.name)) return;
        throw error;
      }
    }));
  }
  return proofs;
}

function transientSyncFailure(error: unknown): boolean {
  return error instanceof TypeError ||
    (error instanceof DOMException && ["TimeoutError", "NetworkError"].includes(error.name)) ||
    (error instanceof ApiError && (error.status === 429 ||
      ([502, 503, 504].includes(error.status) && ["network", "SYNC_UNAVAILABLE"].includes(error.code))));
}

async function gatewayReachable(signal: AbortSignal): Promise<boolean> {
  try {
    const response = await fetch("/api/health", {
      cache: "no-store",
      credentials: "omit",
      redirect: "error",
      signal: AbortSignal.any([signal, AbortSignal.timeout(3_000)]),
    });
    if (!response.ok) return false;
    const health = await response.json();
    return health?.status === "ok" && health.service === "gateway";
  } catch {
    return false;
  }
}

type AvatarIntent = {
  namespace: string;
  requestId: string;
  expectedVersion: string;
  restoreEpoch: string;
  file: File;
  name: string;
};
type AvatarResult = {
  operationId: string;
  status: string;
  current: boolean;
  user: User;
};
const settle = async (jobs: Promise<unknown>[]) => {
  const results = await Promise.allSettled(jobs);
  const failure = results.find((result) => result.status === "rejected");
  if (failure?.status === "rejected") throw failure.reason;
};
const uid = () => crypto.randomUUID();
const contactRequestErrorLabels = new Map([
  ["CONTACT_REQUEST_PENDING", "contactRequestPending"],
  ["CONTACT_RATE_LIMITED", "contactRequestRateLimited"],
  ["IDEMPOTENCY_CONFLICT", "contactRequestConflict"],
  ["REQUEST_STALE", "contactRequestStale"],
]);
function isCallRecord(message: Message) {
  return message.type === "text" && /^jobsim-call:[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}$/.test(message.clientMsgId ?? "");
}
function notificationBody(message: Message, previews: boolean, fallback: string): string {
  if (!previews || message.type !== "text" || message.forwarded || message.forwardUnavailable) return fallback;
  return message.text.trim().slice(0, 160) || fallback;
}
const serverHistoryKey = "jobsim.serverAddressHistory";
function serverAddressOrigin(value: string): string {
  const draft = value.trim().replace(/^http:\/\//i, "https://");
  const parts = /^https:\/\/(?:\[[a-f0-9:.]+\]|[a-z0-9.-]+)(?::([0-9]+))?\/?$/i.exec(draft);
  if (!parts || (parts[1] && Number(parts[1]) < 1)) throw Error("Invalid HTTPS origin");
  return new URL(draft).origin;
}
function loadServerHistory(): string[] {
  const stored = pref<unknown>(serverHistoryKey, []);
  if (!Array.isArray(stored)) return [];
  return Array.from(new Set(stored.filter((value): value is string => {
    try {
      return typeof value === "string" && serverAddressOrigin(value) === value;
    } catch {
      return false;
    }
  }))).slice(0, 8);
}
function Avatar({
  name,
  size = 44,
  group = false,
  src,
}: {
  name: string;
  size?: number;
  group?: boolean;
  src?: string;
}) {
  const [image, setImage] = useState("/Logo.svg");
  useEffect(() => {
    let active = true,
      objectURL = "";
    const controller = new AbortController();
    setImage("/Logo.svg");
    if (!src || !/^\/api\/avatars\/[A-Za-z0-9_-]+$/.test(src)) return;
    void apiBytes(src.substring(4), { signal: controller.signal })
      .then((blob) => {
        if (!active) return;
        objectURL = URL.createObjectURL(blob);
        setImage(objectURL);
      })
      .catch(() => {
        if (active) setImage("/Logo.svg");
      });
    return () => {
      active = false;
      controller.abort();
      if (objectURL) URL.revokeObjectURL(objectURL);
    };
  }, [src]);
  return (
    <div
      className={"avatar " + (group ? "group-avatar" : "")}
      style={{ width: size, height: size, fontSize: size * 0.35 }}
    >
      {group ? (
        <Users size={size * 0.43} />
      ) : src ? (
        <img
          src={image}
          alt={name}
          width={size}
          height={size}
          onError={() => setImage("/Logo.svg")}
        />
      ) : (
        Array.from(name || "J")
          .slice(0, 2)
          .join("")
      )}
    </div>
  );
}
function IconButton({
  label,
  children,
  onClick,
  active = false,
  disabled = false,
  current = false,
}: {
  label: string;
  children: ReactNode;
  onClick?: () => void;
  active?: boolean;
  disabled?: boolean;
  current?: boolean;
}) {
  return (
    <button
      type="button"
      className={"icon-button " + (active ? "active" : "")}
      title={label}
      aria-label={label}
      aria-current={current ? "page" : undefined}
      onClick={onClick}
      disabled={disabled}
    >
      {children}
    </button>
  );
}
const debugAdminPrefillHelp: Record<string, string> = {
  "zh-CN": "如地址栏提示证书不受信任，请核对部署终端的证书指纹并信任本实例证书。部署机直连本机后台可预填调试账号和密码，也可从部署终端的「后端管理页面」进入。",
  "zh-TW": "瀏覽器信任目前執行個體的 HTTPS 憑證後，在部署終端的執行選單選擇「後台管理頁面」，即可自動填入偵錯帳號和密碼。",
  en: "Once the browser trusts this instance’s HTTPS certificate, reopen the admin page from the deployment terminal menu to fill both fields.",
  ja: "ブラウザーがこのインスタンスの HTTPS 証明書を信頼したら、デプロイ端末のメニューから管理画面を開き直すと、両方の項目が入力されます。",
  fr: "Une fois le certificat HTTPS approuvé par le navigateur, rouvrez la page d’administration depuis le menu du terminal de déploiement pour remplir les deux champs.",
  es: "Una vez que el navegador confíe en el certificado HTTPS, vuelve a abrir la página de administración desde el menú del terminal de despliegue para rellenar ambos campos.",
  de: "Sobald der Browser dem HTTPS-Zertifikat vertraut, öffne die Verwaltungsseite erneut über das Menü im Bereitstellungsterminal, um beide Felder auszufüllen.",
  ru: "Когда браузер начнёт доверять сертификату HTTPS, снова откройте страницу администратора из меню терминала развёртывания, чтобы заполнить оба поля.",
  ko: "브라우저가 이 인스턴스의 HTTPS 인증서를 신뢰한 후 배포 터미널 메뉴에서 관리 페이지를 다시 열면 두 항목이 자동으로 입력됩니다.",
  bo: "བཤེར་ཆས་ཀྱིས་ HTTPS དཔང་ཡིག་ལ་ཡིད་ཆེས་བྱས་རྗེས། འགྲེམས་སྤེལ་མཐའ་སྣེའི་འདེམས་བྱང་ནས་དོ་དམ་ཤོག་ངོས་བསྐྱར་དུ་ཕྱེ་ན། མིང་དང་གསང་ཚིག་རང་འགུལ་གྱིས་འགོད་ཐུབ།",
};

function canRequestDirectAdminPrefill() {
  if (location.protocol !== "https:" || !window.isSecureContext) return false;
  const host = location.hostname;
  if (host === "localhost" || host === "[::1]") return true;
  const octets = host.split(".");
  if (octets.length !== 4 || !octets.every(octet => /^\d{1,3}$/.test(octet))) return false;
  const [first, second] = octets.map(Number);
  return first === 10 || first === 127 || (first === 192 && second === 168) ||
    (first === 172 && second >= 16 && second <= 31);
}

function AdminLoginPassword({
  t,
  password,
  setPassword,
  onClear,
}: {
  t: (key: string) => string;
  password: string;
  setPassword: (value: string) => void;
  onClear: () => void;
}) {
  const input = useRef<HTMLInputElement>(null);
  const [visible, setVisible] = useState(false);
  return (
    <div className="admin-login-password">
      <label htmlFor="admin-login-password">{t("password")}</label>
      <div className="admin-login-password-row">
        <input
          ref={input}
          id="admin-login-password"
          required
          type={visible ? "text" : "password"}
          name="password" placeholder={t("password")}
          autoComplete="current-password"
          minLength={6}
          maxLength={128}
          value={password}
          onChange={(event) => setPassword(event.target.value)}
        />
        {password && (
          <div className="admin-login-password-actions">
            <IconButton
              label={t(visible ? "hidePassword" : "showPassword")}
              active={visible}
              onClick={() => setVisible(!visible)}
            >
              {visible ? <EyeOff size={19} aria-hidden="true" /> : <Eye size={19} aria-hidden="true" />}
            </IconButton>
            <IconButton
              label={t("clearPassword")}
              onClick={() => {
                setPassword("");
                setVisible(false);
                onClear();
                input.current?.focus();
              }}
            >
              <X size={19} aria-hidden="true" />
            </IconButton>
          </div>
        )}
      </div>
    </div>
  );
}
function MessageImage({ src, alt }: { src: string; alt: string }) {
  const [resolved, setResolved] = useState("/Logo.svg");
  useEffect(() => {
    let active = true;
    setResolved("/Logo.svg");
    const image = new window.Image();
    image.onload = () => {
      if (active) setResolved(src);
    };
    image.src = src;
    return () => {
      active = false;
      image.onload = null;
    };
  }, [src]);
  return (
    <a href={src} target="_blank" rel="noopener noreferrer">
      <img
        className={
          "message-image " + (resolved === "/Logo.svg" ? "media-fallback" : "")
        }
        src={resolved}
        alt={alt}
        width="280"
        height="180"
        onError={() => setResolved("/Logo.svg")}
      />
    </a>
  );
}
const mobileLayout = "(max-width: 700px), (max-width: 1000px) and (hover: none) and (pointer: coarse)";

export default function App() {
  useVisibleViewport();
  const administrationEntry = /^\/admin\/?$/.test(location.pathname);
  const { language, locale, theme, setLanguage, setTheme } = useAppearance();
  const t = useCallback((k: string) => settingsLabel(locale, k) ?? translate(locale, k), [locale]);
  const settingsNavigation = useSettingsNavigation();
  const [font, setFont] = useState(() => pref("jobsim.font", "normal"));
  const [personalHolder, setPersonalHolder] = useState<{ namespace: string; data: PersonalState }>({ namespace: "", data: emptyPersonalState() });
  const [chatFilter, setChatFilter] = useState("inbox");
  const [selfBusy, setSelfBusy] = useState(false);
  const [fontPending, setFontPending] = useState<string[]>([]);
  const [readCounts, setReadCounts] = useState<{ namespace: string; counts: Record<string, { count: string; watermark: string; localRevision?: string }> }>({ namespace: "", counts: {} });
  const [visibleRevision, setVisibleRevision] = useState(0);
  const [notify, setNotify] = useState(() =>
    pref("jobsim.notifications", false),
  );
  const [changingNotifications, setChangingNotifications] = useState(false);
  const [previewPreference, setPreviewPreference] = useState<{ key: string; enabled: boolean }>();
  const [viewActive, setViewActive] = useState(
    () => document.visibilityState === "visible" && document.hasFocus(),
  );
  const readingBottom = useRef(true);
  const [live, setLiveState] = useState<Space>(emptySpace);
  const [session, setSession] = useState<Session | null>(null);
  const [deployment, setDeployment] = useState("");
  const [online, setOnlineState] = useState(false);
  const connectionRevision = useRef(0);
  const setOnline = useCallback((connected: boolean) => {
    connectionRevision.current++;
    setOnlineState(connected);
  }, []);
  const [booted, setBooted] = useState(false);
  const [chatSection, setSection] = useState("messages");
  const section = settingsNavigation.page ? "settings" : chatSection;
  const [selected, setSelected] = useState("");
  const [mobileOpen, setMobileOpen] = useState(false);
  const [compact, setCompact] = useState(() => matchMedia(mobileLayout).matches);
  useEffect(() => {
    const query = matchMedia(mobileLayout);
    const resize = () => setCompact(query.matches);
    query.addEventListener("change", resize);
    return () => query.removeEventListener("change", resize);
  }, []);
  const [query, setQuery] = useState("");
  const [serverAddressDraft, setServerAddressDraft] = useState("");
  const [serverHistory, setServerHistory] = useState(loadServerHistory);
  const [modal, setModalState] = useState("");
  const profileDialog = useRef<HTMLElement>(null);
  const profileOpener = useRef<HTMLButtonElement>(null);
  const [authNotice, setAuthNotice] = useState("");
  const [addingAccount, setAddingAccount] = useState(false);
  const [accountActionBusy, setAccountActionBusy] = useState(false);
  const accountAction = useRef(false);
  const accountSwipe = useRef<{ pointer: number; x: number; y: number } | null>(null);
  const [logoutSource, setLogoutSource] = useState("");
  const [adminUsername, setAdminUsername] = useState("");
  const [adminPassword, setAdminPassword] = useState("");
  const [productionSetupToken, setProductionSetupToken] = useState("");
  const [confirmedProductionSetupToken, setConfirmedProductionSetupToken] = useState("");
  const [registrationPasswordMinimum, setRegistrationPasswordMinimum] = useState<4 | 15>(15);
  const [adminPrefillRevision, setAdminPrefillRevision] = useState(0);
  const openAdminLoginOnBoot = useRef(false);
  const adminDeploymentToken = useRef("");
  const directAdminPrefillRequested = useRef(false);
  const adminPrefillCredentials = useRef<{ username: string; password: string } | null>(null);
  const adminPrefillRequest = useRef<AbortController | null>(null);
  const authRequest = useRef("");
  const registrationCheck = useRef<PasswordCheck>(null);
  const [captchaRevision, setCaptchaRevision] = useState(0);
  const [loginReady, setLoginReady] = useState(false);
  const [authUsername, setAuthUsername] = useState("");
  const discardAdminPrefill = () => {
    adminDeploymentToken.current = "";
    adminPrefillRequest.current?.abort();
    adminPrefillCredentials.current = null;
  };
  const adminSignInForm = useRef<HTMLFormElement>(null);
  const adminSignInEdited = useRef(false);
  const checkLogin = () => {
    const form = adminSignInForm.current;
    const fields = form && new FormData(form);
    setLoginReady(!!fields && !!String(fields.get("username") || "").trim() && !!fields.get("password"));
  };
  useLayoutEffect(checkLogin, [modal, adminUsername, adminPassword]);
  const modalGeneration = useRef(0);
  const modalValue = useRef("");
  const setModal = useCallback((value: string) => {
    setAuthNotice("");
    if (value === "connect" && modalValue.current !== "connect") {
      setServerAddressDraft(location.protocol === "https:" ? location.origin : "");
      setServerHistory(loadServerHistory());
    }
    if (!["signIn", "register", "recovery"].includes(value)) setAuthUsername("");
    if (value !== "signIn") {
      setAdminUsername("");
      setAdminPassword("");
      adminSignInEdited.current = false;
    } else if (modalValue.current !== "signIn" && adminPrefillCredentials.current) {
      const { username, password } = adminPrefillCredentials.current;
      setAdminUsername(username);
      setAdminPassword(password);
      authRequest.current = "";
    }
    modalGeneration.current++;
    modalValue.current = value;
    setModalState(value);
  }, []);
  const openProfile = (opener: HTMLButtonElement) => {
    profileOpener.current = opener;
    setModal("profile");
  };
  const [notice, setNotice] = useState("");
  const [busy, setBusy] = useState(false);
  const [attachmentRevision, setAttachmentRevision] = useState(0);
  const [composerPanelOwner, setComposerPanelOwner] = useState("");
  const [requiresOTP, setRequiresOTP] = useState(false);
  const [initialTeacher, setInitialTeacher] = useState("");
  const [avatarPending, setAvatarPending] = useState<AvatarIntent | null>(null);
  const [reply, setReply] = useState<Message | null>(null);
  const [editing, setEditing] = useState<Message | null>(null);
  const [more, setMore] = useState("");
  const [recalling, setRecalling] = useState<Message | null>(null);
  const [sharePosition, setSharePosition] = useState<{ link: string; conversationId: string; generation: number } | null>(null);
  const [locationBusy, setLocationBusy] = useState(false);
  const [mentionToken, setMentionToken] = useState<MentionToken | null>(null);
  const mentionChoicesRef = useRef<HTMLDivElement>(null);
  const [details, setDetails] = useState(false);
  const [reportTarget, setReportTarget] = useState<ReportTarget | null>(null);
  const [announcementSource, setAnnouncementSource] = useState<Message | null>(
    null,
  );
  const [contacts, setContacts] = useState<User[]>([]);
  const [requests, setRequests] = useState<any[]>([]);
  const [people, setPeople] = useState<User[]>([]);
  const [members, setMembers] = useState<User[]>([]);
  const [memberCursor, setMemberCursor] = useState("");
  const [generated, setGenerated] = useState<string[]>([]);
  const [sessions, setSessions] = useState<any[]>([]);
  const [pick, setPick] = useState<string[]>([]);
  const [forwarding, setForwarding] = useState<Message | null>(null);
  const [lookupReload, setLookupReload] = useState(0);
  const fileInput = useRef<HTMLInputElement>(null);
  const albumVideoInput = useRef<HTMLInputElement>(null);
  const avatarInput = useRef<HTMLInputElement>(null);
  const capabilityChecked = useRef(0);
  const mentionReviewOffset = useRef(0);
  const forwardReviewOffset = useRef(0);
  const outboxReviewOffset = useRef(0);
  const composer = useRef<HTMLTextAreaElement>(null);
  const thread = useRef<HTMLDivElement>(null);
  const threadAnchor = useRef<ThreadAnchor | undefined>(undefined);
  const priorThread = useRef<{ owner: string; view: HTMLDivElement; messages: readonly Message[]; snapshot: string } | null>(null);
  const unseenThread = useRef(new Set<string>());
  const syncSnapshot = useRef("");
  const [threadNotice, setThreadNotice] = useState({ owner: "", count: 0 });
  const namespace = useRef("");
  const localDraftRevision = useRef(0);
  const composerMetadata = useRef({ reply, editing });
  composerMetadata.current = { reply, editing };
  const observationBusy = useRef(false);
  const observedLocally = useRef(new Set<string>());
  const globalMessages = useRef({ scope: "", ids: new Set<string>() });
  const globalStorageFailure = useRef(false);
  const forwardProjectionGeneration = useRef(0);
  const changing = useRef(0);
  const currentSelection = useRef(selected);
  currentSelection.current = selected;
  const grouping = useRef(false);
  const liveSync = useRef<ReturnType<typeof createLiveSync> | null>(null);
  const syncFlight = useRef<Promise<SyncPullResult> | null>(null);
  const sending = useRef(false);
  const peopleRequest = useRef(0);
  const contactRequestsInFlight = useRef(new Set<string>());
  const createdConversations = useRef(new Map<string, { generation: number; revision: number; conversation: Conversation }>());
  const creationRevision = useRef(0);
  const confirmedContactGroups = useRef(new Map<string, { revision: number; conversation: Conversation; scope: string }>());
  const [contactGroupDirectory, setContactGroupDirectory] = useState<{ scope: string; items: Conversation[] }>();
  const creatingConversation = useRef(false);
  const [peopleQueried, setPeopleQueried] = useState(false);
  const [features, setFeatures] = useState<Record<string, boolean>>({});
  const featureState = useRef<Record<string, boolean>>({});
  const [syncPhase, setSyncPhase] = useState<"" | "catchingUp" | "syncPaused">("");
  const syncGuard = useRef({ namespace: "", required: false, ready: false });
  const publishFeatures = (next: Record<string, boolean>) => {
    if (featureState.current.admin_totp_required === false && next.admin_totp_required !== false) {
      discardAdminPrefill();
      setAdminUsername("");
      setAdminPassword("");
    }
    // Older servers may still advertise plaintext-only features.
    next = { ...next, e2ee: next.e2ee === true && next.e2ee_jim1 === true, cloud_drafts: false, forwarding: false, forward_bundles: false };
    featureState.current = next;
    setFeatures(next);
  };
  const liveRef = useRef(live);
  liveRef.current = live;
  const setLive = useCallback((update: Space | ((previous: Space) => Space)) => {
    setLiveState(previous => {
      const next = typeof update === "function" ? update(previous) : update;
      const facts = globalMessages.current;
      const safe = namespace.current && facts.scope === namespace.current.split("|").slice(0, 4).join("|")
        ? applyKnownGlobals(next, facts.ids) : next;
      return namespace.current && globalStorageFailure.current ? { ...safe, conversations: [], messages: {}, cursors: {}, profiles: {}, unread: {}, mentionUnread: {} } : safe;
    });
  }, []);
  useEffect(() => subscribeGlobalMessages(notice => {
    if (!namespace.current || namespace.current.split("|").slice(0, 4).join("|") !== notice.scope) return;
    const previous = globalMessages.current;
    const changed = previous.scope !== notice.scope || notice.ids.some(id => !previous.ids.has(id));
    globalMessages.current = { scope: notice.scope, ids: new Set(notice.ids) };
    if (notice.storageFailed !== undefined) globalStorageFailure.current = notice.storageFailed;
    if (notice.storageFailed) {
      syncGuard.current.ready = false;
      setNotice(t("syncRestricted"));
    }
    if (!changed && !notice.storageFailed) return;
    forwardProjectionGeneration.current++;
    liveRef.current = applyGlobalMessages(liveRef.current, globalMessages.current.ids);
    setLive(liveRef.current);
    setReply(null);
    setEditing(null);
    setForwarding(null);
    setAnnouncementSource(null);
    setReportTarget(null);
    setMore("");
    setDetails(false);
    setLookupReload(value => value + 1);
    if (["forward", "announcement", "search", "reports"].includes(modalValue.current)) setModal("");
  }), [setLive, setModal, t]);
  const space = live;
  const personal = personalHolder.namespace === namespace.current ? personalHolder.data : emptyPersonalState();
  const cloudFont = personalStateRecord(personal, "preferences")?.fontPreset;
  const effectiveFont = features.sync_self_state === true && typeof cloudFont === "string" ? cloudFont === "standard" ? "normal" : cloudFont : font;
  const me = session?.user;
  const conversation = space.conversations.find((c) => c.id === selected);
  const encryptionScope = namespace.current;
  const encryptionGeneration = changing.current;
  const client = useMemo(() => new PrivateChat(encryptionScope, api, () =>
    encryptionScope === namespace.current && encryptionGeneration === changing.current),
    [encryptionScope, encryptionGeneration]);
  useEffect(() => {
    if (administrationEntry || !session || !encryptionScope || !online || features.e2ee !== true) return;
    let active = true;
    void client.enroll().then(device => {
      if (active && device.status !== "active") setNotice(encryptedLabel(locale, device.status));
    }).catch(() => { if (active) setNotice(encryptedLabel(locale, "failure")); });
    return () => { active = false; };
  }, [administrationEntry, session, client, encryptionScope, online, features.e2ee, locale]);
  const videoCallForeground = useVideoCallForeground();
  const videoCall = useVideoCall({
    identity: session ? [session.user.id, session.deviceId, session.familyId, session.restoreEpoch].join("|") : "",
    selected,
    enabled: !administrationEntry && !!session && features.video_calls === true && online,
    audioEnabled: features.audio_calls === true,
    active: videoCallForeground,
    request: requestRTC,
  });
  const presenceNamespace = namespace.current;
  const presenceGeneration = changing.current;
  const presenceScope = !administrationEntry && session && presenceNamespace
    ? JSON.stringify([presenceNamespace, session.familyId ?? "", presenceGeneration])
    : "";
  const presenceContextCurrent = useCallback(
    () => namespace.current === presenceNamespace && changing.current === presenceGeneration,
    [presenceNamespace, presenceGeneration],
  );
  const directPeer = section === "messages" && conversation?.kind === "direct"
    ? conversation.memberIds.find(id => id !== me?.id)
    : undefined;
  const presenceCandidateKey = useMemo(() => {
    if (!presenceScope) return "";
    const ids = contacts.flatMap(contact => {
      if (contact.id === me?.id) return [];
      return section === "contacts" || contact.id === directPeer ? [contact.id] : [];
    });
    return [...new Set(ids)].sort().join(",");
  }, [presenceScope, contacts, me?.id, section, directPeer]);
  const peerPresence = usePeerPresence(presenceScope, presenceCandidateKey, presenceContextCurrent);
  const directPresence = directPeer && contacts.some(contact => contact.id === directPeer)
    ? peerPresence.get(directPeer)
    : undefined;
  const threadOwner = conversation ? JSON.stringify([namespace.current, selected, section, conversation.membershipGeneration]) : "";
  const threadActive = viewActive && (!compact || mobileOpen);
  const readContext = useRef({ selected, section, active: threadActive });
  readContext.current = { selected, section, active: threadActive };
  const notifyRef = useRef(notify);
  notifyRef.current = notify;
  const previewKey = deployment && me ? `jobsim.notificationPreview:${deployment}:${me.id}` : "";
  const previews = !!previewKey && (previewPreference?.key === previewKey ? previewPreference.enabled : pref<boolean>(previewKey, false) === true);
  const previewKeyRef = useRef(previewKey);
  previewKeyRef.current = previewKey;
  const previewsAllowed = () => !!previewKeyRef.current && pref<boolean>(previewKeyRef.current, false) === true;
  const draft = space.drafts[selected] ?? "";
  const hasDraftText = !!draft.trim();
  const composerPanelOpen = compact && !!threadOwner && composerPanelOwner === threadOwner && !hasDraftText;
  const mentionDraft = space.mentionDrafts?.[selected] ?? {
    userIds: [],
    all: false,
  };
  const videoUploads = useChatVideoUploads(namespace.current, session?.familyId ?? "");
  const videoUploadsByMessage = new Map(videoUploads.rows
    .filter(row => row.message.conversationId === selected)
    .map(row => [row.message.clientMsgId, row]));
  const messages = useMemo(
    () => (space.messages[selected] ?? []).filter((message) => section !== "favorites" || message.favorite),
    [space.messages, selected, section],
  );
  const uploadingMessages = section === "messages" ? [...videoUploadsByMessage.values()].flatMap(
    row => messages.some(message => message.clientMsgId === row.message.clientMsgId) ? [] : [row.message],
  ) : [];
  const threadMessages = [...messages, ...uploadingMessages];
  useEffect(() => {
    for (const row of videoUploads.rows) {
      if (space.messages[row.message.conversationId]?.some(message => !message.pending && message.clientMsgId === row.message.clientMsgId)) {
        void videoUploads.forget(row).catch(() => {});
      }
    }
  }, [space.messages, videoUploads.rows]);
  useLayoutEffect(() => {
    if (readingBottom.current && thread.current) thread.current.scrollTop = thread.current.scrollHeight;
  }, [selected, uploadingMessages.length]);
  const enabled = (name: string) => features[name] === true;
  const canAttemptText =
    !globalStorageFailure.current &&
    !!conversation &&
    !conversation.readOnly &&
    features.send_admission === true;
  const canSend = canAttemptText && !!conversation.sendAdmission;
  useEffect(() => {
    rememberPreference("jobsim.notifications", notify);
  }, [notify]);
  useEffect(() => {
    if (!previewKey) return;
    const update = (event: StorageEvent) => {
      if (event.key === previewKey || event.key === null) {
        setPreviewPreference({ key: previewKey, enabled: pref<boolean>(previewKey, false) === true });
      }
    };
    window.addEventListener("storage", update);
    return () => window.removeEventListener("storage", update);
  }, [previewKey]);
  useEffect(() => {
    const update = () =>
      setViewActive(
        document.visibilityState === "visible" && document.hasFocus(),
      );
    document.addEventListener("visibilitychange", update);
    window.addEventListener("focus", update);
    window.addEventListener("blur", update);
    return () => {
      document.removeEventListener("visibilitychange", update);
      window.removeEventListener("focus", update);
      window.removeEventListener("blur", update);
    };
  }, []);
  useEffect(() => {
    const resize = () => setVisibleRevision(value => value + 1);
    window.addEventListener("resize", resize);
    return () => window.removeEventListener("resize", resize);
  }, []);
  const markRead = () => {
    if (featureState.current.sync_self_state === true) return;
    if (
      threadActive &&
      section === "messages" &&
      selected &&
      readingBottom.current
    )
      setLive((value) =>
        value.unread?.[selected]?.length ||
        value.mentionUnread?.[selected]?.length
          ? {
              ...value,
              unread: { ...value.unread, [selected]: [] },
              mentionUnread: { ...value.mentionUnread, [selected]: [] },
            }
          : value,
      );
  };
  useEffect(() => {
    markRead();
  }, [selected, section, threadActive]);

  const invalidateSession = () => {
    liveSync.current?.dispose();
    changing.current++;
    resetRequestContext();
    namespace.current = "";
    setSession(null);
    setLive(emptySpace());
    setSelected("");
    setSection("messages");
    setMobileOpen(false);
    setContacts([]);
    setRequests([]);
    setMembers([]);
    setPeople([]);
    setReply(null);
    setEditing(null);
    setForwarding(null);
    setAnnouncementSource(null);
    setAddingAccount(false);
    setNotice("");
    setModal("signIn");
  };
  const withTrace = (message: string, error: unknown) =>
    error instanceof ApiError && error.traceId
      ? message + "\n" + (supportLogLabels[locale] ?? supportLogLabels.en).traceId + " " + error.traceId
      : message;
  const report = (e: unknown) => {
    if ((e instanceof ApiError && e.code === "AUTH_REQUEST_ABORTED") || (e instanceof DOMException && e.name === "AbortError")) return;
    const privateError = encryptionError(locale, e);
    if (privateError) { setNotice(privateError); return; }
    if (e instanceof SyncProtocolError && e.code === "SELF_LOCAL_DRAFT_CHANGED") { setNotice(selfLabel(locale, "localChanged")); return; }
    if (e instanceof SyncProtocolError && e.code === "SELF_STATE_PENDING_OPERATION") { setNotice(selfLabel(locale, "pendingState")); return; }
    if (e instanceof SyncProtocolError && e.code === "SELF_STATE_VERSION_CHANGED") { setNotice(selfLabel(locale, "stateChanged")); return; }
    if (e instanceof ApiError && ["PREFERENCE_VERSION_CONFLICT", "VIEW_VERSION_CONFLICT", "MANUAL_UNREAD_CHANGED", "DRAFT_VERSION_CONFLICT"].includes(e.code)) { setNotice(selfLabel(locale, "stateChanged")); return; }
    if (e instanceof ApiError && ["AUTH_REFRESH_UNKNOWN", "AUTH_CONTEXT_CHANGED"].includes(e.code)) {
      setNotice(t(e.code === "AUTH_REFRESH_UNKNOWN" ? "authRefreshUnknown" : "authContextChanged"));
      return;
    }
    if (e instanceof ApiError && e.status === 401 && session) {
      invalidateSession();
      setAuthNotice(t("sessionExpired"));
      return;
    }
    setNotice(withTrace(
      e instanceof ApiError && e.status === 401
        ? t(
            ["signIn", "register", "recovery"].includes(modal)
              ? "authFailed"
              : "sessionExpired",
          )
        : e instanceof ApiError && e.status === 404
          ? t("notSupported")
          : t("failure"),
      e,
    ));
  };
  useEffect(() => {
    const required = (event: Event) => {
      const code = (event as CustomEvent<{ code: string }>).detail.code;
      invalidateSession();
      setAuthNotice(t(code === "AUTH_REFRESH_UNKNOWN" ? "authRefreshUnknown" : code === "AUTH_CONTEXT_CHANGED" ? "authContextChanged" : "sessionExpired"));
    };
    window.addEventListener("jobsim-auth-required", required);
    return () => window.removeEventListener("jobsim-auth-required", required);
  }, [t]);
  useEffect(() => {
    rememberPreference("jobsim.font", font);
    document.documentElement.dataset.font = effectiveFont;
  }, [font, effectiveFont]);
  useLayoutEffect(() => {
    if (modal === "profile") {
      const dialog = profileDialog.current;
      if (dialog) dialog.scrollTop = 0;
      dialog?.querySelector<HTMLButtonElement>("button:not(:disabled)")?.focus({ preventScroll: true });
    } else if (!modal) {
      const opener = profileOpener.current;
      profileOpener.current = null;
      if (opener?.isConnected) opener.focus({ preventScroll: true });
    }
  }, [modal]);
  useEffect(() => {
    authRequest.current = "";
    clearInitialProofs();
    setRequiresOTP(false);
    setInitialTeacher("");
    setPeopleQueried(false);
    if (!modal || modal === "profile") return;
    const previous = document.activeElement as HTMLElement | null;
    const id = requestAnimationFrame(() => {
      const dialog = document.querySelector(".modal");
      if (!dialog || dialog.contains(document.activeElement)) return;
      (dialog.querySelector<HTMLElement>("input") ?? dialog.querySelector<HTMLElement>("button"))?.focus();
    });
    return () => {
      cancelAnimationFrame(id);
      previous?.focus();
    };
  }, [modal]);
  useEffect(() => {
    if (!notice) return;
    const id = setTimeout(() => setNotice(""), 6000);
    return () => clearTimeout(id);
  }, [notice]);
  const activate = async (s: Session, dep: string) => {
    liveSync.current?.dispose();
    resetRequestContext();
    const generation = ++changing.current;
    // 客服后台只需要身份会话，避免读取个人聊天库或启动待发队列。
    if (administrationEntry && !s.user.admin) {
      namespace.current = "";
      syncGuard.current = { namespace: "", required: false, ready: false };
      discardAdminPrefill();
      setSession(s);
      finishActivatedInitial(s.familyId);
      return;
    }
    const epoch = s.restoreEpoch ?? "1";
    const source = s.sourceContextId ?? "personal";
    const legacyKey = location.origin + "|" + dep + "|" + s.user.id + "|personal|" + s.deviceId;
    const key = authProtocol()
      ? location.origin + "|" + dep + "|" + s.user.id + "|" + source + "|" + epoch + "|" + s.deviceId
      : legacyKey;
    if (key !== legacyKey) {
      await isolateAuthNamespace(location.origin + "|" + dep + "|" + s.user.id + "|" + source, key);
    }
    let stored = await loadSpace(key);
    if ((stored.restoreEpoch ?? "1") !== epoch) {
      await saveSpace(key + "|archive|" + (stored.restoreEpoch ?? "1"), stored);
      stored = await freezeNamespace(
        key,
        {
          ...stored,
          restoreEpoch: epoch,
          conversations: [],
          messages: {},
          cursors: {},
        },
        stored.restoreEpoch ?? "1",
      );
      setNotice(t("restoreChanged"));
    }
    stored = { ...stored, restoreEpoch: epoch };
    const requiresSync = featureState.current.authoritative_sync === true || await hasDurableSyncResponsibility(key);
    const globals = await refreshMessageFacts(key, () => generation === changing.current);
    if (generation !== changing.current) return;
    if (!requiresSync) {
      stored = await new PrivateChat(key, api, () => generation === changing.current).openSpace(stored);
      if (generation !== changing.current) return;
    }
    syncSnapshot.current = "";
    syncGuard.current = { namespace: key, required: requiresSync, ready: false };
    setSyncPhase(requiresSync ? "catchingUp" : "");
    namespace.current = key;
    globalStorageFailure.current = false;
    bindMessageNamespace(key);
    globalMessages.current = { scope: key.split("|").slice(0, 4).join("|"), ids: globals };
    forwardProjectionGeneration.current++;
    setLive(requiresSync ? { ...stored, conversations: [], messages: {}, cursors: {}, profiles: {}, unread: {}, mentionUnread: {} } : stored);
    discardAdminPrefill();
    setSession(s);
    setContacts([]);
    setRequests([]);
    setSelected(requiresSync ? "" : stored.conversations[0]?.id ?? "");
    setSection("messages");
    setMobileOpen(false);
    finishActivatedInitial(s.familyId);
  };
  const bootstrap = useCallback(() => withAuthLifecycle(async () => {
    try {
      const bootstrapTimeout = adminDeploymentToken.current ? 12_000 : 3_000;
      const b = await api<{
        deploymentId: string;
        name: string;
        features: Record<string, boolean>;
        restoreEpoch: string;
        registrationPasswordMinimum?: number;
      }>("/bootstrap", {}, bootstrapTimeout);
      setDeployment(b.deploymentId);
      setRegistrationPasswordMinimum(userPasswordMinimum(b.registrationPasswordMinimum));
      publishFeatures(b.features ?? {});
      setOnline(true);
      if (location.protocol === "https:" && /^[a-zA-Z0-9_-]{1,128}$/.test(b.deploymentId)) {
        const recent = [location.origin, ...loadServerHistory().filter((address) => address !== location.origin)].slice(0, 8);
        try {
          localStorage.setItem(serverHistoryKey, JSON.stringify(recent));
          setServerHistory(recent);
        } catch {
          // Browser storage can be unavailable without affecting the connection.
        }
      }
      try {
        if (authProtocol() && unconfirmedInitial())
          await api("/auth/confirm", json("POST", {}));
        const m = await api<Session>("/auth/context");
        await activate(
          { ...m, restoreEpoch: m.restoreEpoch ?? b.restoreEpoch },
          b.deploymentId,
        );
      } catch (e) {
        if (e instanceof ApiError && e.status === 401) openAdminLoginOnBoot.current = administrationEntry;
        else setNotice(t("connectionError"));
      }
    } catch {
      setOnline(false);
    } finally {
      setBooted(true);
    }
  }).catch(report), [administrationEntry, t]);
  useLayoutEffect(() => {
    if (!booted || !openAdminLoginOnBoot.current) return;
    // 首次设置优先。关闭登录框后，迟到的预填或状态更新不能再次打断用户。
    openAdminLoginOnBoot.current = false;
    if (session || modalGeneration.current !== 0 || (productionSetupToken && features.admin_totp_required !== false)) return;
    setModal("signIn");
  }, [booted, session, productionSetupToken, features.admin_totp_required, setModal]);
  useEffect(() => {
    if (!productionSetupToken || !booted || !online || session || features.admin_totp_required === false) return;
    let active = true;
    void verifyProductionAdminSetup(productionSetupToken).then(() => {
      if (active) setConfirmedProductionSetupToken(productionSetupToken);
    }).catch(error => {
      if (!active) return;
      if (error instanceof ApiError && [403, 404].includes(error.status)) {
        setProductionSetupToken(current => current === productionSetupToken ? "" : current);
        setModal("signIn");
      } else {
        setNotice(t("connectionError"));
      }
    });
    return () => { active = false; };
  }, [productionSetupToken, booted, online, session, features.admin_totp_required, t]);
  useLayoutEffect(() => {
    if (!administrationEntry) return;
    const prefix = "#jobsim-admin=";
    const collect = () => {
      const setup = "#jobsim-setup=";
      if (!location.hash.startsWith(prefix) && !location.hash.startsWith(setup)) return;
      const isSetup = location.hash.startsWith(setup);
      const token = location.hash.slice((isSetup ? setup : prefix).length);
      history.replaceState(history.state, "", location.pathname + location.search);
      if (location.protocol === "https:" && /^[A-Za-z0-9_-]{43}$/.test(token)) {
        if (isSetup) {
          setConfirmedProductionSetupToken("");
          setProductionSetupToken(token);
          return;
        }
        adminDeploymentToken.current = token;
        setAdminPrefillRevision((value) => value + 1);
      }
    };
    collect();
    window.addEventListener("hashchange", collect);
    return () => window.removeEventListener("hashchange", collect);
  }, [administrationEntry]);
  useEffect(() => {
    void bootstrap();
  }, []);
  useEffect(() => {
    if (!administrationEntry || !booted || !online) return;
    const token = adminDeploymentToken.current;
    adminDeploymentToken.current = "";
    if (features.admin_totp_required !== false || session) return;
    if (!token) {
      if (directAdminPrefillRequested.current || adminPrefillCredentials.current || !canRequestDirectAdminPrefill()) return;
      directAdminPrefillRequested.current = true;
    }
    const generation = modalGeneration.current;
    const request = new AbortController();
    adminPrefillRequest.current = request;
    const timeout = window.setTimeout(() => request.abort(), 15000);
    void (async () => {
      try {
        const response = await fetch("/api/admin/deployment-credentials", {
          method: "POST",
          headers: { "Content-Type": "application/json", "X-JobsIM-Client": "web" },
          body: JSON.stringify(token ? { token } : {}),
          credentials: "omit",
          mode: "same-origin",
          cache: "no-store",
          redirect: "error",
          referrerPolicy: "no-referrer",
          signal: request.signal,
        });
        if (!response.ok) return;
        const result: { username?: unknown; password?: unknown } | null = await response.json();
        if (request.signal.aborted
          || typeof result?.username !== "string" || !/^[A-Za-z0-9_]{3,32}$/.test(result.username)
          || typeof result.password !== "string" || result.password.length > 128
          || (result.password.length < 15 && !/^[A-Za-z0-9_-]{6}$/.test(result.password))) return;
        adminPrefillCredentials.current = { username: result.username, password: result.password };

        const form = adminSignInForm.current;
        if (!form) {
          if (token && !modalValue.current && generation === modalGeneration.current) setModal("signIn");
          return;
        }
        const draft = new FormData(form);
        if (adminSignInEdited.current || draft.get("password") || draft.get("otp")) return;
        const usernameInput = form.elements.namedItem("username");
        if (usernameInput instanceof HTMLInputElement) usernameInput.value = result.username;
        setAdminUsername(result.username);
        setAdminPassword(result.password);
      } catch {
        // The sign-in form explains how to obtain a fresh handoff.
      } finally {
        if (adminPrefillRequest.current === request) adminPrefillRequest.current = null;
        window.clearTimeout(timeout);
      }
    })();
    return () => {
      window.clearTimeout(timeout);
      request.abort();
    };
  }, [administrationEntry, adminPrefillRevision, booted, online, session, setModal, features.admin_totp_required]);
  useEffect(() => {
    const key = (e: KeyboardEvent) => {
      if (!administrationEntry && session && (e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k" &&
          !["switchAccount", "confirmSignOut", "signIn", "register", "recovery"].includes(modalValue.current)) {
        e.preventDefault();
        const search = document.querySelector<HTMLInputElement>(
          ".sidebar .search input",
        );
        if (search && search.getClientRects().length && getComputedStyle(search).visibility !== "hidden") search.focus();
        else setModal("search");
      }
      if (e.key === "Escape") setMore("");
    };
    window.addEventListener("keydown", key);
    return () => window.removeEventListener("keydown", key);
  }, [administrationEntry, session, setModal]);
  useEffect(() => {
    if (!namespace.current || !session) return;
    if (syncGuard.current.required && !syncGuard.current.ready) return;
    void saveView(namespace.current, live).catch(() => setNotice(t("failure")));
  }, [live, session, t]);
  useEffect(() => {
    const guard = (e: BeforeUnloadEvent) => {
      if (Object.values(live.drafts).some(Boolean) || live.outbox.length) {
        e.preventDefault();
        e.returnValue = "";
      }
    };
    window.addEventListener("beforeunload", guard);
    return () => window.removeEventListener("beforeunload", guard);
  }, [live]);
  const performSync = async (signal: AbortSignal): Promise<SyncPullResult> => {
    if (!session || signal.aborted) return {};
    const current = changing.current;
    const family = authSnapshot().auth?.familyId;
    const creationAtStart = creationRevision.current;
    const isActive = () => !signal.aborted && current === changing.current &&
      (!family || authSnapshot().auth?.familyId === family);
    const request: typeof api = (path, init, timeout) => api(path, { ...init, signal }, timeout);
    try {
      if (Date.now() - capabilityChecked.current > 30000) {
        const capabilities = await request<{ features: Record<string, boolean> }>(
          "/capabilities",
        );
        if (!isActive()) return {};
        publishFeatures(capabilities.features);
        capabilityChecked.current = Date.now();
        setOnline(true);
      }
      const key = namespace.current;
      if (featureState.current.authoritative_sync === true) syncGuard.current = { ...syncGuard.current, namespace: key, required: true };
      if (syncGuard.current.namespace === key && syncGuard.current.required) {
        const isCurrent = () => isActive() && namespace.current === key;
        const restrict = () => {
          if (!isCurrent()) return;
          syncGuard.current.ready = false;
          setLive(value => ({ ...value, conversations: [], messages: {}, cursors: {}, profiles: {}, unread: {}, mentionUnread: {} }));
          setSelected("");
          setReply(null);
          setEditing(null);
          setForwarding(null);
          setAnnouncementSource(null);
          setReportTarget(null);
          setMembers([]);
          setMore("");
          if (!["signIn", "register", "recovery", "connect", ""].includes(modalValue.current)) setModal("");
        };
        if (featureState.current.authoritative_sync !== true) {
          restrict();
          throw new SyncProtocolError("SYNC_CAPABILITY_REQUIRED");
        }
        const wasReady = syncGuard.current.ready;
        const originalDrafts = liveRef.current.drafts;
        const originalMentions = liveRef.current.mentionDrafts;
        const result = await runDurableSync({
          namespace: key,
          binding: { scopeId: deployment, principalId: session.user.id, sourceContextId: "personal", deviceId: session.deviceId, restoreEpoch: session.restoreEpoch ?? "1" },
          request: (path, init) => request(path, init, 15000),
          isTransportFailure: transientSyncFailure,
          signal,
          isCurrent,
          materialize: (previous, projections, mode) => materializeSyncSpace(previous, projections, {
            ...mode,
            currentUserId: session.user.id,
            readingConversationId: readContext.current.active && readContext.current.section === "messages" && readingBottom.current ? readContext.current.selected : undefined,
          }),
          reconcileOutbox: async (candidates: readonly Message[]) => {
            const pending = candidates.filter(row => row.e2eeWire && row.sendAttempted && !row.frozen && row.senderId === session.user.id && (row.restoreEpoch ?? "1") === (session.restoreEpoch ?? "1"));
            if (!pending.length) return [];
            const start = outboxReviewOffset.current % pending.length;
            const batch = pending.slice(start, start + 32);
            if (batch.length < 32) batch.push(...pending.slice(0, Math.min(start, 32 - batch.length)));
            outboxReviewOffset.current = start + batch.length;
            return proveOriginalOutbox(batch, key, session.user.id, session.restoreEpoch ?? "1", isCurrent, request);
          },
          onCatchUp: () => {
            if (!isCurrent()) return;
            syncGuard.current.ready = false;
            setSyncPhase("catchingUp");
          },
          onRestriction: restrict,
        });
        if (!isCurrent()) return {};
        if (result.hasMore) return { hasMore: true };
        const personalState = featureState.current.sync_self_state === true
          ? await loadPersonalState(key, { scopeId: deployment, principalId: session.user.id, sourceContextId: "personal", deviceId: session.deviceId, restoreEpoch: session.restoreEpoch ?? "1" }, isCurrent)
          : emptyPersonalState();
        if (!isCurrent()) return {};
        setPersonalHolder({ namespace: key, data: personalState });
        const globals = await refreshMessageFacts(key, isCurrent);
        if (!isCurrent()) return {};
        globalMessages.current = { scope: key.split("|").slice(0, 4).join("|"), ids: globals };
        result.space = await client.openSpace(applyKnownGlobals(result.space, globals));
        if (!isCurrent()) return {};
        const forwardGeneration = forwardProjectionGeneration.current;
        const candidates = Object.values(result.space.messages).flat().filter(row => row.forwarded && !row.pending && !row.deleted && !row.contentUnavailable);
        candidates.sort((a, b) => Number(b.conversationId === currentSelection.current) - Number(a.conversationId === currentSelection.current) || b.createdAt.localeCompare(a.createdAt));
        let refreshed = await refreshSyncForwardViews(result.space, candidates.slice(0, 16), request, isCurrent);
        if (!isCurrent()) return {};
        if (forwardGeneration !== forwardProjectionGeneration.current) refreshed = applyGlobalMessages(refreshed, globalMessages.current.ids);
        if (wasReady && syncGuard.current.ready && document.visibilityState === "hidden" && notifyRef.current && "Notification" in window && Notification.permission === "granted") {
          const known = new Set(Object.values(liveRef.current.messages).flat().map(row => row.id));
          for (const conversation of refreshed.conversations) {
            const muted = personalStateRecord(personalState, "conversation_view", conversation.id)?.mutedUntil;
            if (typeof muted === "string" && Date.parse(muted) > Date.now()) continue;
            const latest = (refreshed.messages[conversation.id] ?? []).filter(row => !row.pending && !row.deleted && !row.contentUnavailable && row.senderId !== session.user.id && !known.has(row.id)).at(-1);
            if (!latest) continue;
            try {
              const notification = new Notification("JobsIM", { body: notificationBody(latest, previewsAllowed(), t("messages")), tag: conversation.id });
              notification.onclick = () => { notification.close(); if (isCurrent()) { window.focus(); openConversation(conversation); } };
            } catch { /* Notifications run only after durable synchronization and must not block it. */ }
          }
        }
        syncSnapshot.current = result.snapshotId;
        syncGuard.current.ready = true;
        setSyncPhase("");
        const concurrentCreations = [...createdConversations.current.values()].filter(
          row => row.generation === current && row.revision > creationAtStart &&
            !refreshed.conversations.some(conversation => conversation.id === row.conversation.id),
        ).map(row => row.conversation);
        const conversations = [...concurrentCreations, ...refreshed.conversations];
        for (const [id, row] of createdConversations.current) {
          if (row.generation !== current || row.revision <= creationAtStart) createdConversations.current.delete(id);
        }
        setNotice(value => value === t("syncRestricted") ? "" : value);
        // A pull may have loaded its view before the user inserted an emoji or typed.
        setLive(current => ({
          ...refreshed,
          conversations,
          drafts: current.drafts === originalDrafts ? refreshed.drafts : current.drafts,
          mentionDrafts: current.mentionDrafts === originalMentions ? refreshed.mentionDrafts : current.mentionDrafts,
        }));
        const visible = new Map(Object.values(refreshed.messages).flat().map(row => [row.id, row]));
        const currentMessage = (row: Message | null) => {
          const fresh = row ? visible.get(row.id) : undefined;
          return fresh && !fresh.deleted && !fresh.contentUnavailable && !fresh.forwardUnavailable ? fresh : null;
        };
        setReply(currentMessage);
        setEditing(currentMessage);
        setForwarding(currentMessage);
        setAnnouncementSource(currentMessage);
        setReportTarget(target => target?.targetType === "message" && !currentMessage(visible.get(target.targetId) ?? null) ? null : target);
        setSelected(previous => conversations.some(row => row.id === previous)
          ? previous : conversations[0]?.id ?? "");
        setOnline(true);
        return {};
      }
      const cs = await request<{ items: Conversation[] }>("/conversations");
      if (!isActive()) return {};
      const conversations = cs.items ?? [];
      if (selected && !conversations.some((item) => item.id === selected)) {
        try {
          const currentConversation = await request<Conversation>(
            "/conversations/" + encodeURIComponent(selected),
          );
          if (!isActive()) return {};
          conversations.push(currentConversation);
        } catch (error) {
          if (!(error instanceof ApiError && [403, 404].includes(error.status)))
            throw error;
        }
      }
      const allowed = new Set(conversations.map((c) => c.id));
      setLive((s) => ({
        ...s,
        conversations,
        messages: Object.fromEntries(
          Object.entries(s.messages).filter(([id]) => allowed.has(id)),
        ),
      }));
      setSelected(previous => allowed.has(previous) ? previous : conversations[0]?.id ?? "");
      const ordered = [...conversations].sort((a, b) =>
        a.id === selected ? -1 : b.id === selected ? 1 : 0,
      );
      for (let offset = 0; offset < ordered.length; offset += 4) {
        await settle(
          ordered.slice(offset, offset + 4).map(async (conversation) => {
            const peerId = conversation.memberIds.find(
              (id) => id !== session.user.id,
            );
            if (
              conversation.id === selected ||
              (!conversation.title &&
                peerId &&
                !liveRef.current.profiles?.[peerId])
            ) {
              const roster = await request<{ items: User[] }>(
                "/conversations/" +
                  encodeURIComponent(conversation.id) +
                  "/members",
              );
              if (!isActive()) return;
              setLive((s) => ({
                ...s,
                profiles: {
                  ...s.profiles,
                  ...Object.fromEntries(
                    (roster.items ?? []).map((user) => [user.id, user]),
                  ),
                },
              }));
            }

            let cursor = liveRef.current.cursors[conversation.id] ?? "0";
            for (let page = 0; page < 5; page++) {
              if (!isActive()) return;
              const r = await request<{ items: Message[]; cursor: string }>(
                "/conversations/" +
                  encodeURIComponent(conversation.id) +
                  "/messages?limit=200&after=" +
                  encodeURIComponent(cursor),
              );
              if (!isActive()) return;
              const previous = cursor;
              const incoming = r.items ?? [];
              const key = namespace.current;
              const isCurrent = () => isActive() && key === namespace.current;
              const candidateSpace = await loadSpace(key);
              const candidateIDs = new Set(incoming.filter(row => row.senderId === session.user.id).map(row => row.clientMsgId));
              const proofs = await proveOriginalOutbox(candidateSpace.outbox.filter(row => candidateIDs.has(row.clientMsgId)), key, session.user.id, session.restoreEpoch ?? "1", isCurrent, request);
              const acknowledged = await acknowledgeOriginalOutbox(key, session.user.id, proofs, isCurrent);
              if (!isActive()) return;
              const hadHistory = previous.split(":").at(-1) !== "0";
              const latest = hadHistory && notifyRef.current ? incoming.filter(m => m.senderId !== session.user.id &&
                !m.deleted && !m.contentUnavailable && !liveRef.current.messages[conversation.id]?.some(old => old.id === m.id)).at(-1) : undefined;
              if (
                latest &&
                document.visibilityState === "hidden" &&
                "Notification" in window &&
                Notification.permission === "granted"
              ) {
                try {
                  const notification = new Notification("JobsIM", {
                    body: notificationBody(latest, previewsAllowed(), t("messages")),
                    tag: conversation.id,
                  });
                  notification.onclick = () => {
                    notification.close();
                    if (isActive()) {
                      window.focus();
                      openConversation(conversation);
                    }
                  };
                } catch {
                  /* Notification availability must not interrupt message persistence. */
                }
              }
              setLive((s) => {
                const accepted = new Set(acknowledged);
                const map = new Map(
                  (s.messages[conversation.id] ?? [])
                    .filter((m) => !m.pending || !accepted.has(m.clientMsgId))
                    .map((m) => [m.id, m]),
                );
                const reading =
                  readContext.current.active &&
                  readContext.current.section === "messages" &&
                  readContext.current.selected === conversation.id &&
                  readingBottom.current;
                const unread = new Set(
                  reading ? [] : (s.unread?.[conversation.id] ?? []),
                );
                const mentionUnread = new Set(
                  reading ? [] : (s.mentionUnread?.[conversation.id] ?? []),
                );
                for (const m of incoming) {
                  const previous = map.get(m.id);
                  if (m.deleted) {
                    unread.delete(m.id);
                    mentionUnread.delete(m.id);
                  } else if (
                    !previous &&
                    !reading &&
                    m.senderId !== session.user.id
                  ) {
                    unread.add(m.id);
                    if (m.mentionedMe) mentionUnread.add(m.id);
                  }
                  if (!m.mentionedMe) mentionUnread.delete(m.id);
                  if (previous && BigInt(previous.version) > BigInt(m.version))
                    continue;
                  map.set(
                    m.id,
                    mergeMessageProjection(previous, {
                      ...m,
                      reactions: m.reactions ?? [],
                    }),
                  );
                }
                return {
                  ...s,
                  unread: { ...s.unread, [conversation.id]: [...unread] },
                  mentionUnread: {
                    ...s.mentionUnread,
                    [conversation.id]: [...mentionUnread],
                  },
                  outbox: s.outbox.filter((m) => !accepted.has(m.clientMsgId)),
                  messages: {
                    ...s.messages,
                    [conversation.id]: [...map.values()].sort(compareMessageOrder),
                  },
                  cursors: { ...s.cursors, [conversation.id]: r.cursor },
                };
              });
              cursor = r.cursor;
              if (cursor.split(":").at(-1) === previous.split(":").at(-1))
                break;
            }
          }),
        );
      }
      const unreadMentions = Object.entries(
        liveRef.current.mentionUnread ?? {},
      ).flatMap(([conversationId, ids]) =>
        ids.map((id) => ({ conversationId, id })),
      );
      if (unreadMentions.length) {
        const start = mentionReviewOffset.current % unreadMentions.length;
        const batch = [
          ...unreadMentions.slice(start),
          ...unreadMentions.slice(0, start),
        ].slice(0, 20);
        mentionReviewOffset.current = start + batch.length;
        await settle(
          batch.map(async ({ conversationId, id }) => {
            let message: Message | undefined;
            try {
              message = await request<Message>(
                "/messages/" + encodeURIComponent(id),
              );
            } catch (error) {
              if (
                !(
                  error instanceof ApiError && [403, 404].includes(error.status)
                )
              )
                throw error;
            }
            if (!isActive()) return;
            const projection = message;
            setLive((value) => ({
              ...value,
              mentionUnread: {
                ...value.mentionUnread,
                [conversationId]:
                  projection?.mentionedMe && !projection.deleted
                    ? (value.mentionUnread?.[conversationId] ?? [])
                    : (value.mentionUnread?.[conversationId] ?? []).filter(
                        (item) => item !== id,
                      ),
              },
              messages: {
                ...value.messages,
                [conversationId]: (
                  value.messages[conversationId] ?? []
                ).flatMap((old) =>
                  old.id !== id
                    ? [old]
                    : !projection
                      ? []
                      : BigInt(old.version) > BigInt(projection.version)
                        ? [old]
                        : [mergeMessageProjection(old, projection)],
                ),
              },
            }));
          }),
        );
      }
      const forwards = Object.values(liveRef.current.messages)
        .flat()
        .filter(
          (message) =>
            message.forwarded && !message.pending && !message.deleted,
        );
      if (forwards.length) {
        const start = forwardReviewOffset.current % forwards.length;
        const batch = [
          ...forwards.slice(start),
          ...forwards.slice(0, start),
        ].slice(0, 20);
        forwardReviewOffset.current = start + batch.length;
        await settle(
          batch.map(async (cached) => {
            const forwardGeneration = forwardProjectionGeneration.current;
            let projection: Message;
            try {
              projection = await request<Message>(
                "/messages/" + encodeURIComponent(cached.id),
              );
            } catch (error) {
              if (
                error instanceof ApiError &&
                (error.status === 401 || error.code === "RESTORE_EPOCH_CHANGED")
              )
                throw error;
              projection = unavailableForward(cached);
            }
            if (!isActive()) return;
            if (forwardGeneration !== forwardProjectionGeneration.current) projection = unavailableForward(projection);
            setLive((value) => ({
              ...value,
              messages: {
                ...value.messages,
                [cached.conversationId]: (
                  value.messages[cached.conversationId] ?? []
                ).map((old) =>
                  old.id !== cached.id ||
                  BigInt(old.version) > BigInt(projection.version)
                    ? old
                    : projection,
                ),
              },
            }));
          }),
        );
      }
      if (!isActive()) return {};
      setOnline(true);
      return {};
    } catch (e) {
      if (!isActive()) return {};
      if (syncGuard.current.required) {
        syncGuard.current.ready = false;
        setSyncPhase("syncPaused");
      }
      if (e instanceof SyncProtocolError && e.code === "SYNC_NO_PROGRESS") return { retryAfterMs: 3_000 };
      if (e instanceof ApiError && e.code === "SYNC_STREAM_INCOMPLETE") return { retryAfterMs: e.retryAfterMs ?? 3_000 };
      if (e instanceof ApiError && ["SYNC_EVENT_TOO_LARGE", "SYNC_METADATA_TOO_LARGE"].includes(e.code)) {
        setOnline(true);
        return { blocked: true };
      }
      const answered = e instanceof ApiError && e.fromServer;
      if (answered) setOnline(true);
      setLive((value) => ({
        ...value,
        messages: Object.fromEntries(
          Object.entries(value.messages).map(([id, rows]) => [
            id,
            rows.map((message) =>
              message.forwarded && !message.pending
                ? unavailableForward(message)
                : message,
            ),
          ]),
        ),
      }));
      if (e instanceof ApiError && e.code === "RESTORE_EPOCH_CHANGED") {
        changing.current++;
        resetRequestContext();
        setAddingAccount(false);
        setSession(null);
        setModal("signIn");
        setAuthNotice(t("restoreChanged"));
        namespace.current = "";
      } else if (e instanceof ApiError && e.status === 401) {
        invalidateSession();
        setAuthNotice(t("sessionExpired"));
      } else if (e instanceof ApiError && e.code === "STORE_GENERATION_CHANGED") {
        invalidateSession();
        setAuthNotice(t("syncStoreChanged"));
      }
      if (e instanceof ApiError) {
        if (e.status === 401 || (e.status === 403 && syncGuard.current.required) || ["RESTORE_EPOCH_CHANGED", "STORE_GENERATION_CHANGED", "AUTH_CONTEXT_CHANGED", "AUTH_REFRESH_UNKNOWN", "PASSWORD_CHANGE_RESULT_UNKNOWN", "ACCOUNT_DELETION_RESULT_UNKNOWN"].includes(e.code)) return { blocked: true };
      }
      if (!answered) {
        const checkedRevision = connectionRevision.current;
        const reachable = await gatewayReachable(signal);
        if (!isActive()) return {};
        if (checkedRevision === connectionRevision.current) setOnline(reachable);
      }
      if (e instanceof ApiError && (e.status === 429 || (e.status === 503 && e.retryAfterMs !== undefined))) {
        return { retryAfterMs: e.retryAfterMs ?? 3_000 };
      }
      return {};
    }
  };
  const performSyncRef = useRef(performSync);
  performSyncRef.current = performSync;
  const sync = useCallback(() => liveSync.current?.request() ?? Promise.resolve(), []);
  useEffect(() => {
    if (!session || !namespace.current) return;
    const generation = changing.current;
    const key = namespace.current;
    const familyId = session.familyId ?? "";
    const isCurrent = () => generation === changing.current && key === namespace.current &&
      (!familyId || authSnapshot().auth?.familyId === familyId);
    const transport = createLiveSync({
      isCurrent,
      connect: syncSocketFactory(window.location, familyId),
      onReconnect: () => {
        if (!isCurrent() || !syncGuard.current.required) return;
        syncGuard.current.ready = false;
        setSyncPhase("catchingUp");
      },
      pull: async signal => {
        while (syncFlight.current) {
          await syncFlight.current;
          if (signal.aborted || !isCurrent()) return {};
        }
        if (signal.aborted || !isCurrent()) return {};
        const flight = performSyncRef.current(signal);
        syncFlight.current = flight;
        try { return await flight; }
        finally { syncFlight.current = null; }
      },
    });
    liveSync.current = transport;
    const visibility = () => {
      if (document.visibilityState === "visible") transport.resume();
      else transport.pause();
    };
    document.addEventListener("visibilitychange", visibility);
    window.addEventListener("pagehide", transport.pause);
    window.addEventListener("pageshow", visibility);
    window.addEventListener("online", transport.online);
    visibility();
    return () => {
      liveSync.current = null;
      transport.dispose();
      document.removeEventListener("visibilitychange", visibility);
      window.removeEventListener("pagehide", transport.pause);
      window.removeEventListener("pageshow", visibility);
      window.removeEventListener("online", transport.online);
    };
  }, [session, deployment]);
  const contactRefreshRevision = useRef(0);
  const resolvingFriendPage = useRef(false);
  const refreshContacts = useCallback(async (quiet = false) => {
    const revision = ++contactRefreshRevision.current;
    if (!session) return;
    const generation = changing.current;
    try {
      const result = await api<{ items: User[]; requests: any[] }>("/contacts");
      if (generation !== changing.current || revision !== contactRefreshRevision.current) return;
      setContacts(result.items ?? []);
      const pending = (result.requests ?? []).filter(
          (request) =>
            request.state === "pending" &&
            request.recipientId === session.user.id,
        );
      setRequests(pending);
      if (resolvingFriendPage.current && !pending.length && modalValue.current === "friendRequests") setModal("");
      resolvingFriendPage.current = false;
    } catch (error) {
      if (!quiet && generation === changing.current) report(error);
    }
  }, [session]);
  useEffect(() => {
    if (!namespace.current) return;
    void refreshContacts(section !== "contacts");
    if (!session) return;
    const update = () => { if (!document.hidden) void refreshContacts(true); };
    const timer = setInterval(update, 5000);
    return () => clearInterval(timer);
  }, [section, refreshContacts]);
  const contactGroupScope = session && namespace.current ? namespace.current + "|" + session.familyId : "";
  useEffect(() => {
    if (!contactGroupScope || section !== "contacts" || features.groups !== true) return;
    const controller = new AbortController(), snapshot = authSnapshot();
    const current = () => !controller.signal.aborted && authSnapshotCurrent(snapshot);
    let refreshing = false;
    const refresh = async () => {
      if (refreshing || !current()) return;
      refreshing = true;
      const before = creationRevision.current;
      try {
        const groups = new Map<string, Conversation>();
        let after = "";
        do {
          const page: { items: Conversation[]; nextCursor?: string } = await api(
            "/conversations/groups?limit=100" + (after ? "&after=" + encodeURIComponent(after) : ""),
            { signal: controller.signal },
          );
          if (!current()) return;
          for (const group of page.items ?? []) {
            if (group.kind === "group" && group.state !== "dissolved") groups.set(group.id, group);
          }
          const next = page.nextCursor ?? "";
          if (next && next <= after) throw Error("GROUP_DIRECTORY_CURSOR_INVALID");
          after = next;
        } while (after);
        for (const [id, group] of confirmedContactGroups.current) {
          if (group.scope !== contactGroupScope || group.revision <= before) confirmedContactGroups.current.delete(id);
          else if (!groups.has(id)) groups.set(id, group.conversation);
        }
        setContactGroupDirectory({ scope: contactGroupScope, items: [...groups.values()] });
      } catch (error) {
        if (current() && error instanceof ApiError && error.status === 404) setContactGroupDirectory(undefined);
      } finally {
        refreshing = false;
      }
    };
    void refresh();
    const timer = window.setInterval(() => { if (!document.hidden) void refresh(); }, 5000);
    return () => { controller.abort(); window.clearInterval(timer); };
  }, [contactGroupScope, section, features.groups]);
  const sendContactRequest = async (userId: string) => {
    const key = namespace.current;
    const generation = changing.current;
    const purpose = "contact-request|" + userId;
    const flight = "jobsim-contact-request|" + key + "|" + userId;
    const isCurrent = () => generation === changing.current && key === namespace.current;
    if (!session || !key || contactRequestsInFlight.current.has(flight)) return;
    contactRequestsInFlight.current.add(flight);
    const submit = async () => {
      if (!isCurrent()) return;
      let intent = await loadIntent<{ requestId: string }>(key, purpose);
      if (!isCurrent()) return;
      if (!intent) {
        intent = { requestId: uid() };
        await saveIntent(key, purpose, intent);
      }
      if (!isCurrent()) return;
      let result: { state: string };
      try {
        result = await api<{ state: string }>("/contacts/requests", json("POST", { userId, requestId: intent.requestId }));
      } catch (error) {
        if (!isCurrent()) return;
        const label = error instanceof ApiError && error.fromServer
          ? contactRequestErrorLabels.get(error.code)
          : undefined;
        if (error instanceof ApiError && error.fromServer && (label || [400, 403, 404, 409, 413, 415, 422].includes(error.status))) {
          await clearIntent(key, purpose, intent.requestId);
          if (!isCurrent()) return;
          if (label) setNotice(t(label));
          else report(error);
        } else if (error instanceof ApiError && error.status === 401) {
          report(error);
        } else {
          setNotice(t("unknownResult"));
        }
        return;
      }
      await clearIntent(key, purpose, intent.requestId);
      if (isCurrent()) setNotice(t(result?.state === "accepted" ? "contactRequestAlreadyFriend" : "requestSent"));
    };
    try {
      if (navigator.locks) await navigator.locks.request(flight, submit);
      else await submit();
    } catch (error) {
      if (isCurrent()) report(error);
    } finally {
      contactRequestsInFlight.current.delete(flight);
    }
  };
  const resolveRequest = async (requestId: string, accept: boolean) => {
    const generation = changing.current;
    try {
      await api(
        "/contacts/requests/" +
          encodeURIComponent(requestId) +
          "/" +
          (accept ? "accept" : "reject"),
        json("POST", {}),
      );
      if (generation !== changing.current) return;
      setNotice(t("saved"));
      ++contactRefreshRevision.current;
      setRequests(previous => previous.filter(row => row.id !== requestId));
      resolvingFriendPage.current = modalValue.current === "friendRequests";
      await refreshContacts();
    } catch (error) {
      if (generation === changing.current) report(error);
    }
  };
  useEffect(() => {
    setReply(null);
    setEditing(null);
    setMentionToken(null);
    setRecalling(null);
    setSharePosition(null);
    setMore("");
    setDetails(false);
    setMembers([]);
    setMemberCursor("");
  }, [selected]);
  useLayoutEffect(() => {
    const box = thread.current;
    if (!box || !threadOwner || !box.getClientRects().length) {
      priorThread.current = null;
      threadAnchor.current = undefined;
      unseenThread.current.clear();
      setThreadNotice(previous => previous.count ? { owner: threadOwner, count: 0 } : previous);
      return;
    }
    const previous = priorThread.current;
    const snapshot = syncSnapshot.current;
    const sameThread = previous?.owner === threadOwner && previous.view === box;
    if (readingBottom.current) {
      box.scrollTop = box.scrollHeight;
      unseenThread.current.clear();
    } else if (sameThread) {
      if (threadAnchor.current) restoreThreadAnchor(box, threadAnchor.current);
      if (section === "messages" && previous.snapshot === snapshot)
        unseenThread.current = appendedMessageIds(previous.messages, messages, unseenThread.current);
      else unseenThread.current.clear();
    } else unseenThread.current.clear();
    priorThread.current = { owner: threadOwner, view: box, messages, snapshot };
    threadAnchor.current = readingBottom.current ? undefined : visibleThreadAnchor(box);
    const count = unseenThread.current.size;
    setThreadNotice(previous => previous.owner === threadOwner && previous.count === count ? previous : { owner: threadOwner, count });
  }, [messages, mobileOpen, section, threadOwner]);
  useLayoutEffect(() => {
    const box = thread.current;
    if (!box || !threadActive || typeof ResizeObserver === "undefined") return;
    let height = box.clientHeight;
    const observer = new ResizeObserver(() => {
      if (height === box.clientHeight) return;
      height = box.clientHeight;
      if (readingBottom.current) box.scrollTop = box.scrollHeight;
      else if (threadAnchor.current) restoreThreadAnchor(box, threadAnchor.current);
    });
    observer.observe(box);
    return () => observer.disconnect();
  }, [threadActive, threadOwner]);
  const jumpToLatest = () => {
    const box = thread.current;
    if (!box) return;
    readingBottom.current = true;
    threadAnchor.current = undefined;
    unseenThread.current.clear();
    box.scrollTop = box.scrollHeight;
    box.querySelector<HTMLElement>("article.message:last-of-type")?.focus({ preventScroll: true });
    setThreadNotice({ owner: threadOwner, count: 0 });
    markRead();
    if (features.sync_self_state === true) setVisibleRevision(value => value + 1);
  };
  const updateDraft = (value: string) => {
    localDraftRevision.current++;
    setLive(s => {
      const previous = s.drafts[selected] ?? "";
      const mentions = s.mentionDrafts?.[selected];
      const drafts = { ...s.drafts, [selected]: value };
      if (!mentions) return { ...s, drafts };
      const removed = (label: string) => containsInlineMention(previous, label) && !containsInlineMention(value, label);
      const userIds = mentions.userIds.filter(id => {
        const username = members.find(member => member.id === id)?.username ?? s.profiles?.[id]?.username;
        return !username || !removed(username);
      });
      return { ...s, drafts, mentionDrafts: { ...s.mentionDrafts, [selected]: {
        userIds, all: mentions.all && !removed(t("mentionAll")),
      } } };
    });
  };
  const readCountVersions = useMemo(() => {
    const versions: Record<string, string> = {};
    const readStates = new Map(Object.entries(personal.records)
      .filter(([key]) => key.startsWith("read_state|"))
      .map(([, row]) => [row.conversationId, row.version]));
    for (const conversation of space.conversations) {
      const { id } = conversation;
      const history = space.messages[id] ?? [];
      let index = history.length - 1;
      while (index >= 0 && history[index].pending) index--;
      const last = history[index];
      const unread = space.unread?.[id];
      versions[id] = JSON.stringify([conversation.membershipGeneration, conversation.cursor,
        last?.id, last?.version, readStates.get(id), unread?.length, unread?.at(-1)]);
    }
    return versions;
  }, [space.conversations, space.messages, space.unread, personal.records]);
  const captureSelfActions = () => {
    if (!session || !namespace.current || !syncGuard.current.ready || features.sync_self_state !== true) throw new SyncProtocolError("SYNC_SELF_STATE_UNAVAILABLE");
    const auth = authSnapshot().auth;
    if (!auth || auth.userId !== session.user.id || auth.deviceId !== session.deviceId || auth.deploymentId !== deployment || auth.restoreEpoch !== (session.restoreEpoch ?? "1")) throw new SyncProtocolError("SYNC_CONTEXT_CHANGED");
    const key = namespace.current, generation = changing.current, family = auth.familyId;
    const isCurrent = () => namespace.current === key && changing.current === generation && authSnapshot().auth?.familyId === family;
    return new SelfStateActions({ namespace: key,
      identity: { scopeId: deployment, principalId: session.user.id, sourceContextId: "personal", deviceId: session.deviceId, restoreEpoch: session.restoreEpoch ?? "1" },
      isCurrent, request: (path, options) => api(path, options, 15000),
    });
  };
  const captureDataExportContext = (): DataExportContext | undefined => {
    if (!session || !namespace.current) return undefined;
    const auth = authSnapshot().auth;
    if (!auth || auth.userId !== session.user.id || auth.deviceId !== session.deviceId || auth.deploymentId !== deployment || auth.restoreEpoch !== (session.restoreEpoch ?? "1")) return undefined;
    const key = namespace.current, generation = changing.current, family = auth.familyId;
    return { namespace: key,
      identity: { scopeId: deployment, userId: session.user.id, deviceId: session.deviceId, epoch: session.restoreEpoch ?? "1" },
      isCurrent: () => namespace.current === key && changing.current === generation && authSnapshot().auth?.familyId === family,
    };
  };
  const capturePasswordChangeContext = (): PasswordChangeContext | undefined => {
    if (!deployment) return undefined;
    const scopeId = deployment, generation = changing.current, family = authSnapshot().auth?.familyId;
    const original = captureDataExportContext();
    return { scopeId,
      minimum: registrationPasswordMinimum,
      onMinimum: setRegistrationPasswordMinimum,
      identity: original && session ? { ...original.identity, username: session.user.username, epoch: original.identity.epoch, familyId: family!, namespace: original.namespace } : undefined,
      isCurrent: () => deployment === scopeId && changing.current === generation && authSnapshot().auth?.familyId === family,
      onPause: () => { invalidateSession(); },
    };
  };
  const captureAccountDeletionContext = (): AccountDeletionContext | undefined => {
    const context = capturePasswordChangeContext();
    return context ? { ...context, onPause: () => invalidateSession() } : undefined;
  };
  const captureGroupContext = (): GroupGovernanceContext | undefined => {
    const context = capturePasswordChangeContext();
    if (!context?.identity) return undefined;
    return { identity: context.identity, isCurrent: context.isCurrent, request: (path, options) => api(path, options, 15000) };
  };
  useEffect(() => {
    setSelfBusy(false);
    setFontPending([]);
    setReadCounts({ namespace: "", counts: {} });
  }, [session?.deviceId, session?.user.id, session?.restoreEpoch, deployment]);
  const changeFont = async (value: string) => {
    if (features.sync_self_state !== true) { setFont(value); return; }
    if (selfBusy) return;
    const actions = captureSelfActions();
    setSelfBusy(true);
    try {
      const result = await actions.font(value === "normal" ? "standard" : value as "small" | "large");
      if (!actions.context.isCurrent()) return;
      setNotice(result.current ? t("saved") : selfLabel(locale, "oldResult"));
      await sync();
    } catch (error) { if (actions.context.isCurrent()) report(error); }
    finally {
      if (actions.context.isCurrent()) {
        try { setFontPending((await actions.operations()).filter(row => row.kind === "preferences" && ["pending", "prepared"].includes(row.status)).map(row => row.requestId)); }
        catch (error) { report(error); }
        setSelfBusy(false);
      }
    }
  };
  const retryFont = async () => {
    if (selfBusy) return;
    const actions = captureSelfActions();
    setSelfBusy(true);
    try {
      const pending = (await actions.operations()).filter(row => row.kind === "preferences" && ["pending", "prepared"].includes(row.status));
      for (const row of pending) await actions.resume(row.requestId, true);
      if (actions.context.isCurrent()) { setFontPending([]); await sync(); }
    } catch (error) { if (actions.context.isCurrent()) report(error); }
    finally { if (actions.context.isCurrent()) setSelfBusy(false); }
  };
  const adoptCloudText = async (text: string, expectedLocal: string) => {
    const actions = captureSelfActions(), conversationId = currentSelection.current, revision = localDraftRevision.current;
    const expectedMentions = structuredClone(liveRef.current.mentionDrafts?.[conversationId] ?? { userIds: [], all: false });
    const metadata = JSON.stringify(composerMetadata.current);
    const isCurrent = () => actions.context.isCurrent() && currentSelection.current === conversationId && revision === localDraftRevision.current && JSON.stringify(composerMetadata.current) === metadata && JSON.stringify(liveRef.current.mentionDrafts?.[conversationId] ?? { userIds: [], all: false }) === JSON.stringify(expectedMentions) && (liveRef.current.drafts[conversationId] ?? "") === expectedLocal;
    try {
      await adoptSelfDraft(actions.context.namespace, actions.context.identity, conversationId, expectedLocal, text, isCurrent, expectedMentions);
      if (!isCurrent()) throw new SyncProtocolError("SELF_LOCAL_DRAFT_CHANGED");
      localDraftRevision.current++;
      setLive(value => ({ ...value, drafts: { ...value.drafts, [conversationId]: text }, mentionDrafts: { ...value.mentionDrafts, [conversationId]: { userIds: [], all: false } } }));
      setReply(null);
      setEditing(null);
    } catch (error) {
      if (actions.context.isCurrent()) setNotice(selfLabel(locale, "localChanged"));
      throw error;
    }
  };
  useEffect(() => {
    if (!session || features.sync_self_state !== true || !syncGuard.current.ready) return;
    const actions = captureSelfActions();
    void actions.operations().then(rows => {
      if (actions.context.isCurrent()) setFontPending(rows.filter(row => row.kind === "preferences" && ["pending", "prepared"].includes(row.status)).map(row => row.requestId));
    }).catch(() => {});
  }, [session, features.sync_self_state, live.syncRevision]);
  useEffect(() => {
    if (!session || !viewActive || modal || section !== "messages" || !selected || !conversation?.membershipGeneration || features.sync_self_state !== true || !syncGuard.current.ready) return;
    const original = captureSelfActions(), conversationId = selected, membership = conversation.membershipGeneration;
    let alive = true;
    const observing = () => alive && original.context.isCurrent() && !modalValue.current && document.visibilityState === "visible" && document.hasFocus() && readContext.current.active && readContext.current.section === "messages" && readContext.current.selected === conversationId && liveRef.current.conversations.find(row => row.id === conversationId)?.membershipGeneration === membership;
    const actions = new SelfStateActions({ ...original.context, isCurrent: observing });
    const timer = setTimeout(async () => {
      if (!observing() || observationBusy.current || !thread.current) return;
      const box = thread.current.getBoundingClientRect();
      const observed = messages.filter(row => !row.pending && !row.deleted && !row.contentUnavailable && row.senderId !== session.user.id).filter(row => {
        const article = document.getElementById("message-" + row.id), bubble = article?.querySelector(".bubble") ?? article;
        const rect = bubble?.getBoundingClientRect();
        if (!article || !rect || !isRectInVisibleViewport(rect, box)) return false;
        const x = (rect.left + rect.right) / 2, y = (rect.top + rect.bottom) / 2;
        return [[x, y], [rect.left + 2, y], [rect.right - 2, y], [x, rect.top + 2], [x, rect.bottom - 2]].every(([left, top]) => {
          const hit = document.elementFromPoint(left, top);
          return !!hit && article.contains(hit);
        });
      }).map(row => row.id).filter(id => !observedLocally.current.has(actions.context.namespace + "|" + conversation?.membershipGeneration + "|" + id)).slice(0, 200);
      observationBusy.current = true;
      try {
        if (observed.length) {
          const result = await actions.observe(conversationId, observed, membership);
          if (!alive || !actions.context.isCurrent()) return;
          if (result.status === "applied" && result.current) {
            for (const id of observed) observedLocally.current.add(actions.context.namespace + "|" + conversation?.membershipGeneration + "|" + id);
            const ids = new Set(observed);
            setLive(value => value.conversations.find(row => row.id === conversationId)?.membershipGeneration !== result.result.membershipGeneration ? value : ({ ...value,
              unread: { ...value.unread, [conversationId]: (value.unread?.[conversationId] ?? []).filter(id => !ids.has(id)) },
              mentionUnread: { ...value.mentionUnread, [conversationId]: (value.mentionUnread?.[conversationId] ?? []).filter(id => !ids.has(id)) },
            }));
          }
        }
        const count = await actions.get("read", conversationId);
        if (alive && actions.context.isCurrent()) setReadCounts(previous => ({ namespace: actions.context.namespace, counts: { ...(previous.namespace === actions.context.namespace ? previous.counts : {}), [conversationId]: { count: count.unreadCount!, watermark: count.countSourceWatermark!, localRevision: readCountVersions[conversationId] } } }));
      } catch {
        if (alive && actions.context.isCurrent()) setReadCounts(previous => ({ namespace: actions.context.namespace, counts: Object.fromEntries(Object.entries(previous.namespace === actions.context.namespace ? previous.counts : {}).filter(([id]) => id !== conversationId)) }));
      } finally { observationBusy.current = false; }
    }, 300);
    return () => { alive = false; clearTimeout(timer); };
  }, [session, viewActive, modal, details, mobileOpen, section, selected, features.sync_self_state, conversation?.membershipGeneration, messages.length, live.syncRevision, visibleRevision]);
  const countRefreshKey = JSON.stringify(readCountVersions);
  useEffect(() => {
    if (!session || !compact || !features.sync_self_state || !syncGuard.current.ready || !viewActive) return;
    const actions = captureSelfActions();
    let active = true;
    const missing = Object.entries(readCountVersions).filter(([id, version]) =>
      readCounts.namespace !== actions.context.namespace || readCounts.counts[id]?.localRevision !== version);
    async function refreshCounts() {
      for (let offset = 0; active && offset < missing.length; offset += 4) {
        const batch = await Promise.all(missing.slice(offset, offset + 4).map(async ([id, version]) => {
          try {
            const result = await actions.get("read", id);
            return [id, { count: result.unreadCount!, watermark: result.countSourceWatermark!, localRevision: version }] as const;
          } catch { return undefined; }
        }));
        if (!active || !actions.context.isCurrent()) return;
        const updates = batch.filter(value => value !== undefined);
        if (updates.length) setReadCounts(previous => ({ namespace: actions.context.namespace,
          counts: { ...(previous.namespace === actions.context.namespace ? previous.counts : {}), ...Object.fromEntries(updates) } }));
      }
    }
    void refreshCounts();
    return () => { active = false; };
  }, [session, compact, viewActive, online, features.sync_self_state, countRefreshKey]);
  const writeMessage = async (m: Message, generation = changing.current, mode: "send" | "retry" | "check" = "send") => {
    const originalFamily = m.originFamilyId;
    const sendCurrent = () => generation === changing.current && (!originalFamily || authSnapshot().auth?.familyId === originalFamily);
    if (!sendCurrent() || !session || m.frozen) return;
    if (globalStorageFailure.current) { setNotice(t("syncRestricted")); return; }
    const mayPublish = () => !syncGuard.current.required || syncGuard.current.ready;
    if (mode !== "check" && !mayPublish()) {
      setNotice(t("syncRestricted"));
      return;
    }
    if ((m.restoreEpoch ?? "1") !== (session.restoreEpoch ?? "1")) {
      setNotice(t("restoreChanged"));
      return;
    }
    try {
      const support = await api<{
        deploymentId: string;
        restoreEpoch?: string;
        features: Record<string, boolean>;
      }>("/bootstrap");
      if (!sendCurrent()) return;
      if (support.deploymentId !== deployment) {
        setNotice(t("notSupported"));
        return;
      }
      if (support.restoreEpoch && support.restoreEpoch !== (session.restoreEpoch ?? "1")) {
        invalidateSession();
        setAuthNotice(t("restoreChanged"));
        return;
      }
      const key = namespace.current;
      if (mode !== "check" && !mayPublish()) return;
      const original = mode === "check"
        ? (await loadSpace(key)).outbox.find(row => row.clientMsgId === m.clientMsgId)
        : await prepareOutboxAttempt(key, m.clientMsgId);
      if (
        !original ||
        !sendCurrent() ||
        key !== namespace.current
      )
        return;
      m = original;
      if (mode !== "check") {
        setLive((value) => ({
          ...value,
          outbox: value.outbox.map((message) =>
            message.clientMsgId === m.clientMsgId
              ? { ...message, sendAttempted: true }
              : message,
          ),
        }));
      }
      if (!m.e2eeWire || support.features.e2ee !== true || support.features.e2ee_jim1 !== true) {
        setNotice(encryptedLabel(locale, "failure"));
        return;
      }
      const payload = messagePayload(m);
      let result: Message | undefined;
      if (m.sendAttempted || mode !== "send") {
        try {
          result = await api<Message>(
            `/conversations/${m.conversationId}/message-results`,
            json("POST", payload),
          );
        } catch (error) {
          if (!(error instanceof ApiError && error.status === 404 && error.code === "MESSAGE_RESULT_NOT_FOUND")) throw error;
          if (mode === "check") {
            setNotice(t("originalMessageAbsent"));
            return;
          }
        }
      }
      if (!sendCurrent()) return;
      if (!result) {
        if (
          support.features?.send_admission !== true ||
          (m.mentionAll && support.features?.role_admission !== true) ||
          (m.type === "forward" && support.features?.forwarding !== true)
        ) {
          setNotice(t("notSupported"));
          return;
        }
        const publish = () => {
          if (!sendCurrent() || namespace.current !== key || !mayPublish()) throw new SyncProtocolError("SYNC_NOT_READY");
          return api<Message>(`/conversations/${m.conversationId}/messages`, json("POST", payload));
        };
        if (m.attachmentRequestId) {
          const context = captureAttachmentContext();
          if (!context || context.identity.familyId !== m.originFamilyId) return;
          result = await withAttachmentPublication(context, m, publish);
        } else result = await publish();
      }
      if (!sendCurrent()) return;
      if (!result.deleted && !result.contentUnavailable && (result.e2eeState !== "verified" || result.e2eeWire !== m.e2eeWire))
        throw Error("E2EE_INVALID");
      if (!validOriginalMessageResult(result, session.user.id, m.conversationId, m.clientMsgId)) throw new SyncProtocolError("SYNC_INVALID_RECONCILIATION");
      const isCurrent = () => sendCurrent() && key === namespace.current;
      if (m.attachmentRequestId) {
        const context = captureAttachmentContext();
        if (!context || context.identity.familyId !== m.originFamilyId) return;
        await acceptAttachmentMessage(context, result);
        setAttachmentRevision(value => value + 1);
      }
      const removed = await acknowledgeOriginalOutbox(key, session.user.id, [{ clientMsgId: m.clientMsgId, conversationId: m.conversationId, originalBody: payload }], isCurrent);
      if (!sendCurrent()) return;
      if (!removed.includes(m.clientMsgId)) return;
      const accepted = result;
      setLive((s) => {
        const rows = s.messages[m.conversationId] ?? [];
        const prior = rows.find(
          (old) =>
            !old.pending &&
            (old.id === accepted.id || old.clientMsgId === m.clientMsgId),
        );
        const projection = mergeMessageProjection(prior, accepted);
        return {
          ...s,
          outbox: s.outbox.filter((o) => o.clientMsgId !== m.clientMsgId),
          messages: {
            ...s.messages,
            [m.conversationId]: [
              ...rows.filter((o) => o.clientMsgId !== m.clientMsgId),
              { ...projection, reactions: projection.reactions ?? [] },
            ],
          },
        };
      });
      setOnline(true);
    } catch (error) {
      if (!sendCurrent()) return;
      if (encryptionError(locale, error)) { report(error); return; }
      if (error instanceof ApiError) {
        if (error.fromServer) setOnline(true);
        if (error.code === "RESTORE_EPOCH_CHANGED") {
          invalidateSession();
          setAuthNotice(t("restoreChanged"));
        } else if (
          [
            "SEND_ADMISSION_CHANGED",
            "MENTION_ALL_FORBIDDEN",
            "MENTION_FORBIDDEN",
            "MENTION_MEMBER_REQUIRED",
            "QUALIFICATION_CHANGED",
            "FORWARD_SOURCE_CHANGED",
            "FORWARD_ADMISSION_CHANGED",
            "FORWARD_SOURCE_UNAVAILABLE",
            "INVALID_FORWARD",
            "FORWARD_PROTOCOL_REQUIRED",
            "FORWARD_DEPTH_LIMIT",
            "NOT_A_MEMBER",
            "HISTORY_NOT_ALLOWED",
            "MEMBERSHIP_CHANGED",
          ].includes(error.code)
        ) {
          const key = namespace.current;
          await freezeOutboxMessage(key, m.clientMsgId, error.code);
          if (!sendCurrent() || key !== namespace.current)
            return;
          setLive((space) => ({
            ...space,
            outbox: space.outbox.map((message) =>
              message.clientMsgId === m.clientMsgId
                ? { ...message, frozen: true, freezeReason: error.code }
                : message,
            ),
            messages: {
              ...space.messages,
              [m.conversationId]: (
                space.messages[m.conversationId] ?? []
              ).filter(
                (message) =>
                  !message.pending || message.clientMsgId !== m.clientMsgId,
              ),
            },
          }));
          setNotice(t("sendAdmissionChanged"));
          void sync();
          return "denied" as const;
        } else report(error);
      } else {
        setNotice(t("unknownResult"));
      }
    }
  };
  const send = async (event?: FormEvent) => {
    event?.preventDefault();
    if (!canAttemptText || !conversation || !me || busy || !draft.trim() || sending.current) return;
    const generation = changing.current, key = namespace.current, snapshot = authSnapshot();
    const current = () => generation === changing.current && key === namespace.current &&
      selected === currentSelection.current && authSnapshotCurrent(snapshot);
    const revision = localDraftRevision.current;
    sending.current = true;
    try {
      let admission = conversation.sendAdmission;
      if (!admission) {
        const detail = await api<Conversation>("/conversations/" + encodeURIComponent(selected));
        if (!current() || revision !== localDraftRevision.current) return;
        if (detail.id !== selected || detail.readOnly || !detail.sendAdmission ||
            (conversation.membershipGeneration && conversation.membershipGeneration !== detail.membershipGeneration)) {
          setNotice(t("sendPermissionUnavailable"));
          return;
        }
        admission = detail.sendAdmission;
      }
      if (editing || features.e2ee !== true) throw Error("E2EE_REQUIRED");
      const now = new Date().toISOString();
      const m: Message = {
        id: uid(),
        conversationId: selected,
        senderId: me.id,
        clientMsgId: uid(),
        type: "text",
        text: draft,
        replyToId: reply?.id,
        createdAt: now,
        updatedAt: now,
        version: "1",
        sequence: "0",
        deleted: false,
        reactions: [],
        pinned: false,
        favorite: false,
        pending: true,
        restoreEpoch: session?.restoreEpoch ?? "1",
        sendAdmission: admission,
        mentionedUserIds: mentionDraft.userIds.length
          ? [...mentionDraft.userIds]
          : undefined,
        mentionAll: mentionDraft.all || undefined,
      };
      m.e2eeWire = await client.protect(conversation, m);
      if (!current() || revision !== localDraftRevision.current) return;
      const latest = liveRef.current;
      const next = {
        ...latest,
        drafts: { ...latest.drafts, [selected]: "" },
        mentionDrafts: {
          ...latest.mentionDrafts,
          [selected]: { userIds: [], all: false },
        },
        outbox: [...latest.outbox, m],
        messages: {
          ...latest.messages,
          [selected]: [...(latest.messages[selected] ?? []), m],
        },
      };
      await queueMessage(key, next, m);
      if (generation !== changing.current) return;
      setReply((current) => (current?.id === m.replyToId ? null : current));
      setLive((current) => ({
        ...current,
        drafts: {
          ...current.drafts,
          [selected]:
            (current.drafts[selected] ?? "") === draft
              ? ""
              : current.drafts[selected],
        },
        mentionDrafts: {
          ...current.mentionDrafts,
          [selected]:
            JSON.stringify(
              current.mentionDrafts?.[selected] ?? { userIds: [], all: false },
            ) === JSON.stringify(mentionDraft)
              ? { userIds: [], all: false }
              : current.mentionDrafts![selected],
        },
        outbox: [
          ...current.outbox.filter((old) => old.clientMsgId !== m.clientMsgId),
          m,
        ],
        messages: {
          ...current.messages,
          [selected]: [
            ...(current.messages[selected] ?? []).filter(
              (old) => old.clientMsgId !== m.clientMsgId,
            ),
            m,
          ],
        },
      }));
      if (await writeMessage(m, generation) === "denied" && generation === changing.current && key === namespace.current && revision === localDraftRevision.current) {
        setLive(space => space.drafts[selected] ? space : {
          ...space, drafts: {...space.drafts, [selected]: draft},
          mentionDrafts: {...space.mentionDrafts, [selected]: mentionDraft},
        });
      }
    } catch (error) {
      if (current()) {
        if (error instanceof ApiError && [403, 404].includes(error.status)) setNotice(t("sendPermissionUnavailable"));
        else report(error);
      }
    } finally {
      sending.current = false;
    }
  };
  const requestPosition = () => {
    if (!navigator.geolocation || !canAttemptText || editing || locationBusy) return;
    const conversationId = selected, generation = changing.current;
    const isCurrent = () => generation === changing.current && conversationId === currentSelection.current;
    setLocationBusy(true);
    navigator.geolocation.getCurrentPosition(({ coords }) => {
      setLocationBusy(false);
      if (!isCurrent()) return;
      const position = coords.latitude.toFixed(5) + "," + coords.longitude.toFixed(5);
      setSharePosition({ link: "https://maps.apple.com/?ll=" + position, conversationId, generation });
      setModal("shareLocation");
    }, () => {
      setLocationBusy(false);
      if (isCurrent()) setNotice(t("contentUnavailable"));
    }, { timeout: 10000, maximumAge: 0 });
  };
  const sendPosition = async () => {
    if (!sharePosition || !me || !conversation || !canAttemptText || sending.current) return;
    const { conversationId, generation, link } = sharePosition;
    const key = namespace.current, snapshot = authSnapshot();
    const isCurrent = () => generation === changing.current && key === namespace.current &&
      conversationId === currentSelection.current && authSnapshotCurrent(snapshot);
    if (!isCurrent()) return;
    sending.current = true;
    try {
      let admission = conversation.sendAdmission;
      if (!admission) {
        const detail = await api<Conversation>("/conversations/" + encodeURIComponent(conversationId));
        if (!isCurrent()) return;
        if (detail.id !== conversationId || detail.readOnly || !detail.sendAdmission ||
            (conversation.membershipGeneration && conversation.membershipGeneration !== detail.membershipGeneration)) {
          setNotice(t("sendPermissionUnavailable"));
          return;
        }
        admission = detail.sendAdmission;
      }
      const now = new Date().toISOString(), id = uid(), latest = liveRef.current;
      const message: Message = {
        id, clientMsgId: id, conversationId, senderId: me.id, type: "text", text: link,
        createdAt: now, updatedAt: now, sequence: "0", version: "1",
        deleted: false, reactions: [], pinned: false, favorite: false, pending: true,
        restoreEpoch: session?.restoreEpoch ?? "1", sendAdmission: admission,
      };
      if (features.e2ee !== true) throw Error("E2EE_REQUIRED");
      message.e2eeWire = await client.protect(conversation, message);
      if (!isCurrent()) return;
      const queued = (state: Space) => ({
        ...state,
        outbox: [...state.outbox, message],
        messages: { ...state.messages, [conversationId]: [...(state.messages[conversationId] ?? []), message] },
      });
      await queueMessage(key, queued(latest), message);
      if (!isCurrent()) return;
      readingBottom.current = true;
      setLive(queued);
      setSharePosition(null);
      setModal("");
      await writeMessage(message, generation);
    } catch (error) {
      if (isCurrent()) report(error);
    } finally {
      sending.current = false;
    }
  };
  const recheckForward = async (message: Message) => {
    if (!session || message.pending || message.deleted) return;
    const generation = changing.current, key = namespace.current;
    const forwardGeneration = forwardProjectionGeneration.current;
    const isCurrent = () => generation === changing.current && key === namespace.current;
    try {
      const refreshed = await refreshSyncForwardViews(liveRef.current, [message], api, isCurrent);
      const fresh = refreshed.messages[message.conversationId]?.find(row => row.id === message.id);
      if (!fresh || !isCurrent() || forwardGeneration !== forwardProjectionGeneration.current) return;
      setLive(previous => ({ ...previous, messages: { ...previous.messages, [message.conversationId]: (previous.messages[message.conversationId] ?? []).map(row => row.id === message.id && BigInt(row.version) <= BigInt(fresh.version) && !(row.deleted && !fresh.deleted) ? fresh : row) } }));
    } catch (error) { if (isCurrent()) report(error); }
  };
  const mutate = async (m: Message, action: string, value?: string, confirmedRecall = false) => {
    if (action === "announce") {
      setAnnouncementSource(m);
      setMore("");
      setModal("announcement");
      return;
    }
    if (action === "report") {
      if (!features.reports) {
        setNotice(t("notSupported"));
        return;
      }
      setReportTarget({
        targetType: "message",
        targetId: m.id,
        label: messageText(m),
      });
      setMore("");
      setModal("reports");
      return;
    }
    if ((m.contentUnavailable || m.forwardUnavailable) && action !== "recall") {
      setNotice(t("contentUnavailable"));
      return;
    }
    setMore("");
    const capability = (
      {
        pin: "pins",
        favorite: "favorites",
        reaction: "reactions",
        forward: "forwarding",
      } as Record<string, string>
    )[action];
    if (capability && !enabled(capability)) {
      setNotice(t("notSupported"));
      return;
    }
    if (action === "reply") {
      localDraftRevision.current++;
      setReply(m);
      composer.current?.focus();
      return;
    }
    if (action === "edit-start" || action === "edit" || action === "forward") {
      setNotice(t("notSupported"));
      return;
    }
    if (action === "copy") {
      await navigator.clipboard.writeText(m.text);
      setNotice(t("copied"));
      return;
    }
    if (action === "recall") {
      if (!confirmedRecall) {
        setRecalling(m);
        setMore("");
        setModal("recall");
        return;
      }
      const current = liveRef.current.messages[m.conversationId]?.find(message => message.id === m.id);
      if (!current || current.deleted || current.senderId !== me?.id || !recallRemaining(current.createdAt)) return;
      setRecalling(null);
      setModal("");
    }
    try {
      const base = "/messages/" + m.id;
      await api(
        base +
          (action === "pin"
            ? "/pin"
            : action === "favorite"
              ? "/favorite"
              : action === "reaction"
                ? "/reactions"
                : ""),
        json(
          action === "pin"
            ? m.pinned
              ? "DELETE"
              : "PUT"
            : action === "favorite"
              ? m.favorite
                ? "DELETE"
                : "PUT"
              : action === "recall" ? "DELETE" : "POST",
          action === "reaction"
              ? { emoji: "👍" }
              : undefined,
        ),
      );
      await sync();
    } catch (e) {
      report(e);
    }
  };
  const captureAttachmentContext = (): AttachmentSendContext | undefined => {
    const snapshot = authSnapshot(), auth = snapshot.auth, key = namespace.current, generation = changing.current, selection = currentSelection.current;
    if (!session || !auth?.userId || !auth.deviceId || !auth.familyId || !key) return;
    const identity = { namespace: key, userId: auth.userId, deviceId: auth.deviceId, familyId: auth.familyId, restoreEpoch: auth.restoreEpoch };
    const isCurrent = () => generation === changing.current && key === namespace.current && selection === currentSelection.current && authSnapshotCurrent(snapshot);
    const context: AttachmentSendContext = {
      identity, isCurrent,
      enqueue: async entry => {
        if (!isCurrent() || featureState.current.media !== true) throw Error("ATTACHMENT_CONTEXT_CHANGED");
        const message = entry.message, latest = liveRef.current;
        const next = { ...latest, outbox: [...latest.outbox.filter(value => value.clientMsgId !== message.clientMsgId), message], messages: { ...latest.messages, [message.conversationId]: [...(latest.messages[message.conversationId] ?? []).filter(value => value.clientMsgId !== message.clientMsgId), message] } };
        await queueMessage(key, next, message, linkAttachmentEnqueue(context, entry, message));
        if (!isCurrent()) return;
        setLive(current => ({ ...current, outbox: [...current.outbox.filter(value => value.clientMsgId !== message.clientMsgId), message], messages: { ...current.messages, [message.conversationId]: [...(current.messages[message.conversationId] ?? []).filter(value => value.clientMsgId !== message.clientMsgId), message] } }));
        setAttachmentRevision(value => value + 1);
        await writeMessage(message, generation);
      },
      accepted: async (entry, message) => {
        if (!isCurrent()) throw Error("ATTACHMENT_CONTEXT_CHANGED");
        await acceptAttachmentMessage(context, message);
        const removed = await acknowledgeOriginalOutbox(key, identity.userId, [{ clientMsgId: entry.clientMsgId, conversationId: entry.message.conversationId, originalBody: messagePayload(entry.message) }], isCurrent);
        if (!isCurrent()) return;
        if (removed.includes(entry.clientMsgId)) setLive(current => ({ ...current, outbox: current.outbox.filter(value => value.clientMsgId !== entry.clientMsgId), messages: { ...current.messages, [message.conversationId]: [...(current.messages[message.conversationId] ?? []).filter(value => value.clientMsgId !== entry.clientMsgId), message] } }));
        setAttachmentRevision(value => value + 1);
      },
    };
    return context;
  };
  const upload = async (file: File, recordingCurrent: () => boolean = () => true): Promise<boolean> => {
    const generation = changing.current, key = namespace.current, selection = selected, snapshot = authSnapshot();
    const isCurrent = () => generation === changing.current && key === namespace.current && currentSelection.current === selection && recordingCurrent() && (!session?.familyId || authSnapshotCurrent(snapshot));
    if (!isCurrent() || !canSend || editing || busy) return false;
    if (!conversation?.sendAdmission || !me || features.e2ee !== true || features.media !== true) {
      setNotice(encryptedLabel(locale, "failure"));
      return false;
    }
    setBusy(true);
    try {
      const fileBody = await fileContent(file);
      const now = new Date().toISOString();
      const message: Message = {
        id: uid(), clientMsgId: uid(), conversationId: selected, senderId: me.id, type: "text",
        text: fileBody.name, createdAt: now, updatedAt: now, version: "1", sequence: "0",
        deleted: false, reactions: [], pinned: false, favorite: false, pending: true,
        restoreEpoch: session?.restoreEpoch ?? "1", sendAdmission: conversation.sendAdmission,
        replyToId: reply?.id, mentionedUserIds: [...mentionDraft.userIds], mentionAll: mentionDraft.all || undefined,
      };
      if (!isCurrent()) return false;
      message.e2eeWire = await client.protect(conversation, message, fileBody);
      if (!isCurrent()) return false;
      const queued = (value: Space) => ({
        ...value, outbox: [...value.outbox, message],
        messages: { ...value.messages, [selected]: [...(value.messages[selected] ?? []), message] },
      });
      await queueMessage(key, queued(liveRef.current), message);
      if (!isCurrent()) return false;
      setLive(queued);
      readingBottom.current = true;
      setReply(null);
      await writeMessage(message, generation);
      return true;
    } catch (e) {
      if (isCurrent()) report(e);
      return false;
    } finally {
      if (generation === changing.current && key === namespace.current) setBusy(false);
    }
  };
  const openConversation = (c: Conversation) => {
    readingBottom.current = true;
    setLive((value) => ({
      ...value,
      unread: { ...value.unread, [c.id]: [] },
      mentionUnread: { ...value.mentionUnread, [c.id]: [] },
    }));
    setSelected(c.id);
    settingsNavigation.navigate(null);
    setSection("messages");
    setMobileOpen(true);
  };
  const createConversation = async (
    ids: string[],
    kind = "direct",
    title = "",
  ) => {
    const generation = changing.current, key = namespace.current;
    const selectedMembers = [...new Set(ids)];
    if (!key || creatingConversation.current || kind === "group" && selectedMembers.length < 2) return;
    const isCurrent = () => generation === changing.current && key === namespace.current;
    creatingConversation.current = true;
    const purpose = JSON.stringify(["create-conversation", kind, title, [...selectedMembers].sort()]);
    let intent: { requestId: string } | undefined;
    try {
      intent = await loadIntent<{ requestId: string }>(key, purpose) ?? { requestId: uid() };
      if (!isCurrent()) return;
      await saveIntent(key, purpose, intent);
      if (!isCurrent()) return;
      const c = await api<Conversation>(
        "/conversations",
        json("POST", { kind, title, memberIds: selectedMembers, requestId: intent.requestId,
          contactSelection: kind === "group" || undefined }),
      );
      if (!isCurrent()) return;
      const revision = ++creationRevision.current;
      createdConversations.current.set(c.id, { generation, revision, conversation: c });
      if (kind === "group") {
        confirmedContactGroups.current.set(c.id, { revision, conversation: c, scope: contactGroupScope });
        setContactGroupDirectory(directory => directory?.scope === contactGroupScope
          ? { ...directory, items: [c, ...directory.items.filter(group => group.id !== c.id)] }
          : directory);
      }
      setLive((s) => ({
        ...s,
        conversations: [c, ...s.conversations.filter((x) => x.id !== c.id)],
      }));
      openConversation(c);
      setPick([]);
      setModal("");
      await clearIntent(key, purpose, intent.requestId);
      if (isCurrent()) void sync();
    } catch (e) {
      if (!isCurrent()) return;
      if (intent && e instanceof ApiError && e.fromServer && [400, 403, 404, 409, 422].includes(e.status)) {
        await clearIntent(key, purpose, intent.requestId);
      }
      if (isCurrent()) report(e);
    } finally {
      creatingConversation.current = false;
    }
  };
  const findPeople = async (value: string) => {
    const request = ++peopleRequest.current;
    const generation = changing.current;
    setPeopleQueried(true);
    try {
      const r = await api<{ items: User[] }>(
        "/users?q=" + encodeURIComponent(value),
      );
      if (request === peopleRequest.current && generation === changing.current)
        setPeople(r.items ?? []);
    } catch (e) {
      if (request === peopleRequest.current) report(e);
    }
  };
  const refreshMembers = async (id = selected, append = false) => {
    const generation = changing.current;
    try {
      const after = append ? memberCursor : "";
      const result = await api<{ items: User[]; nextCursor?: string }>(
        "/conversations/" + encodeURIComponent(id) + "/members?limit=50" + (after ? "&after=" + encodeURIComponent(after) : ""),
      );
      if (generation === changing.current && currentSelection.current === id) {
        setMembers(rows => append ? [...rows, ...(result.items ?? []).filter(item => !rows.some(row => row.id === item.id))] : result.items ?? []);
        setMemberCursor(result.nextCursor ?? "");
      }
    } catch (error) {
      if (generation === changing.current) report(error);
    }
  };
  const updateInlineMention = (value: string, caret: number) => {
    const token = conversation?.kind === "group" && features.mentions === true && canAttemptText
      ? inlineMentionAt(value, caret) : null;
    if (token && !mentionToken && !members.length) void refreshMembers();
    setMentionToken(token);
  };
  const selectInlineMention = (member?: User) => {
    if (!mentionToken) return;
    const label = member ? member.username : t("mentionAll");
    const replacement = "@" + label + " ";
    const value = draft.slice(0, mentionToken.start) + replacement + draft.slice(mentionToken.end);
    const cursor = mentionToken.start + replacement.length;
    localDraftRevision.current++;
    setLive(space => ({
      ...space,
      drafts: { ...space.drafts, [selected]: value },
      mentionDrafts: { ...space.mentionDrafts, [selected]: {
        userIds: member ? [...new Set([...mentionDraft.userIds, member.id])] : mentionDraft.userIds,
        all: !member || mentionDraft.all,
      } },
    }));
    setMentionToken(null);
    requestAnimationFrame(() => {
      composer.current?.focus();
      composer.current?.setSelectionRange(cursor, cursor);
    });
  };
  const showMembers = async () => {
    setDetails((value) => !value);
    await refreshMembers();
  };
  const groupAction = async (
    action: GroupAction,
    target?: User,
    title?: string,
  ) => {
    const current = conversation;
    if (
      !current ||
      current.kind !== "group" ||
      current.readOnly ||
      grouping.current
    )
      return;
    if (
      (action === "remove" || action === "leave") &&
      !target?.membershipGeneration
    ) {
      setNotice(t("reload"));
      return;
    }
    const generation = changing.current,
      key = namespace.current;
    grouping.current = true;
    setBusy(true);
    try {
      const path = "/conversations/" + encodeURIComponent(current.id);
      if (action === "transfer") throw new SyncProtocolError("GROUP_PERMISSION_CHANGED");
      if (action === "rename") {
        const updated = await api<Conversation>(
          path,
          json(
            "PATCH",
            { title },
          ),
        );
        if (generation !== changing.current) return;
        setLive((space) => ({
          ...space,
          conversations: space.conversations.map((c) =>
            c.id === updated.id ? updated : c,
          ),
        }));
        await refreshMembers(current.id);
      } else {
        await api(
          path +
            "/members/" +
            encodeURIComponent(target!.id) +
            "?membershipGeneration=" +
            encodeURIComponent(target!.membershipGeneration!),
          json("DELETE"),
        );
        if (generation !== changing.current) return;
        if (action === "leave") {
          const latest = liveRef.current,
            messages = { ...latest.messages },
            cursors = { ...latest.cursors },
            drafts = { ...latest.drafts };
          delete messages[current.id];
          delete cursors[current.id];
          delete drafts[current.id];
          const next = {
            ...latest,
            conversations: latest.conversations.filter(
              (c) => c.id !== current.id,
            ),
            messages,
            cursors,
            drafts,
            outbox: latest.outbox.map((m) =>
              m.conversationId === current.id ? { ...m, frozen: true } : m,
            ),
          };
          await freezeConversation(key, current.id, next);
          if (generation !== changing.current) return;
          changing.current++;
          resetRequestContext();
          setLive(next);
          setSelected("");
          setDetails(false);
          setMembers([]);
        } else {
          await refreshMembers(current.id);
          void sync();
        }
      }
      setNotice(t("saved"));
    } catch (error) {
      if (generation === changing.current) {
        report(error);
        void sync();
        void refreshMembers(current.id);
      }
    } finally {
      grouping.current = false;
      if (namespace.current === key) setBusy(false);
    }
  };
  const freezeDirectQueue = async (conversationId: string) => {
    const key = namespace.current;
    const generation = ++changing.current;
    resetRequestContext();
    const latest = liveRef.current;
    const next = {
      ...latest,
      outbox: latest.outbox.map((message) =>
        message.conversationId === conversationId
          ? { ...message, frozen: true }
          : message,
      ),
      messages: {
        ...latest.messages,
        [conversationId]: (latest.messages[conversationId] ?? []).filter(
          (message) => !message.pending,
        ),
      },
    };
    await freezeConversation(key, conversationId, next);
    if (generation !== changing.current || key !== namespace.current)
      throw Error("Account changed");
    liveRef.current = next;
    setLive(next);
  };
  const auth = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (busy || (modal === "signIn" && !loginReady)) return;
    if (modal === "register" && !registrationCheck.current?.validate()) return;
    if (modal === "register" && features.registration_captcha && !new FormData(event.currentTarget).get("captchaId")) {
      setAuthNotice(t("invalidImage")); return;
    }
    return submitAuthForm(new FormData(event.currentTarget), modal);
  };
  const submitAuthForm = async (data: FormData, flow: string) => {
    if (accountAction.current) return;
    const initialNewPassword = flow === "signIn" && initialTeacher ? String(data.get("initialNewPassword") ?? "") : "";
    if (flow === "signIn" && initialTeacher &&
        (data.get("username") !== initialTeacher || initialNewPassword !== data.get("initialConfirmation") ||
         initialNewPassword === data.get("password") || Array.from(initialNewPassword.normalize()).length < 15)) {
      setAuthNotice(passwordChangeLabel(locale, "initialInvalid"));
      return;
    }
    if (administrationEntry && flow === "signIn" && features.admin_totp_required === false && !window.isSecureContext) {
      setAuthNotice(debugAdminPrefillHelp[locale] ?? debugAdminPrefillHelp.en);
      return;
    }
    if (addingAccount) {
      accountAction.current = true;
      setAccountActionBusy(true);
    }
    setBusy(true);
    setAuthNotice("");
    const requestId = authRequest.current || (authRequest.current = uid());
    const username = String(data.get("username") ?? "").trim();
    const password = String(data.get("password") ?? "");
    const captcha = flow === "register" && features.registration_captcha
      ? { captchaId: String(data.get("captchaId") || ""), captchaCode: String(data.get("captchaCode") || "") } : {};
    const otp = String(data.get("otp") ?? "");
    const submittedModal = modalGeneration.current;
    const pausePreviousPresentation = () => {
      changing.current++;
      resetRequestContext();
      namespace.current = "";
      setSession(null);
      setLive(emptySpace());
      setSelected("");
      setReply(null);
      setEditing(null);
      setForwarding(null);
      setAnnouncementSource(null);
    };
    return withAuthLifecycle(async () => {
    let initial: InitialAuth | undefined;
    try {
      if (submittedModal !== modalGeneration.current) return;
      if (flow === "recovery") {
        await api(
          "/auth/recover",
          json("POST", {
            username,
            password,
            code: data.get("code"),
            requestId,
          }),
        );
        if (submittedModal !== modalGeneration.current) return;
        discardAdminPrefill();
        setModal("signIn");
        setAuthNotice(t("saved"));
        return;
      }
      let recoverRejectedDebugAdminFamily = false;
      if (authProtocol() || hasAuthResponsibility()) {
        const live = await api<{ deploymentId: string; features?: Record<string, boolean> }>("/bootstrap", {}, 3000);
        if (live.deploymentId !== deployment) throw new ApiError(409, "AUTH_CONTEXT_CHANGED", "Instance identity changed");
        publishFeatures(live.features ?? {});
        if (!authProtocol() && hasAuthResponsibility()) throw Error("AUTH_RECOVERY_REQUIRED");
        recoverRejectedDebugAdminFamily = administrationEntry && flow === "signIn" &&
          live.features?.admin_totp_required === false && live.features?.auth_retirement_chain === true;
      }
      const proofFor = (intent: InitialAuth) => JSON.stringify({ username: intent.username, password, otp, deviceName: intent.deviceName,
        ...(intent.kind === "register" ? captcha : {}),
        ...(initialNewPassword ? { initialNewPassword } : {}) });
      if (authProtocol()) {
        const previous = pendingInitial(username);
        let freshProof = false;
        if (previous && !previous.expired) {
          const matches = matchesInitialProof(previous.requestId, proofFor(previous));
          if (matches !== true) {
            if (featureState.current.auth_retirement_chain === true) freshProof = true;
            else if (matches === false) throw Error("AUTH_RECOVERY_REQUIRED");
            else if (!window.confirm(t("authOriginalProofConfirm"))) return;
          }
        }
        if (!addingAccount) pausePreviousPresentation();
        initial = prepareInitial(flow === "register" ? "register" : "login", username, freshProof);
        retainInitialProof(initial.requestId, proofFor(initial));
      }
      const sendAuthentication = (intent?: InitialAuth) => api<Session>(
        "/auth/" + (intent?.kind ?? (flow === "register" ? "register" : "login")),
        json("POST", {
          username: intent?.username ?? username,
          password,
          ...(initialNewPassword ? { initialNewPassword } : {}),
          ...(!intent || intent.kind === "register" ? captcha : {}),
          deviceName: intent?.deviceName ?? navigator.platform + " Web",
          requestId: intent?.requestId ?? requestId,
          ...(intent?.previousFamilyId ? { previousFamilyId: intent.previousFamilyId } : {}),
          ...(intent?.previousRequestId ? { previousRequestId: intent.previousRequestId } : {}),
          ...(intent?.previousRequestIds ? { previousRequestIds: intent.previousRequestIds } : {}),
          ...(otp ? { otp } : {}),
        }),
      );
      try {
        await sendAuthentication(initial);
      } catch (error) {
        if (flow === "register" && (!initial || initial.kind === "register") &&
            error instanceof ApiError && error.fromServer && error.status < 500 &&
            (error.code === "CAPTCHA_INVALID" || (features.registration_captcha && error.status === 400))) {
          if (initial) finishInitial(initial.requestId);
          if (submittedModal !== modalGeneration.current) return;
          setCaptchaRevision(value => value + 1);
          authRequest.current = "";
          setAuthNotice(t(error.code === "CAPTCHA_INVALID" ? "invalidImage" : "failure"));
          return;
        }
        if (!recoverRejectedDebugAdminFamily || submittedModal !== modalGeneration.current ||
          initial?.kind !== "reauthenticate" || !initial.previousFamilyId ||
          !(error instanceof ApiError) || !error.fromServer || error.status !== 403 ||
          error.code !== "PREVIOUS_FAMILY_INVALID") throw error;
        initial = prepareInitial("login", username, true, initial.previousFamilyId);
        retainInitialProof(initial.requestId, proofFor(initial));
        await sendAuthentication(initial);
      }
      if (addingAccount) {
        // A successful initial response has replaced the browser's session cookie.
        pausePreviousPresentation();
        setAddingAccount(false);
      }
      clearCredentials();
      await api("/auth/confirm", json("POST", {}));
      const s = await api<Session>("/auth/context");
      if (data.get("displayName")) {
        try {
          s.user = await api<User>(
            "/me",
            json("PATCH", { displayName: String(data.get("displayName")) }),
          );
        } catch (e) {
          report(e);
        }
      }
      if (submittedModal !== modalGeneration.current) throw new ApiError(409, "AUTH_REQUEST_ABORTED", "Authentication view changed");
      await activate(s, deployment);
      const registered = initial ? initial.kind === "register" : flow === "register";
      setModal(registered && (featureState.current.email_otp || featureState.current.sms_otp) ? "linkPrompt" : "");
      setOnline(true);
      authRequest.current = "";
      return true;
    } catch (e) {
      if (submittedModal !== modalGeneration.current) return;
      if (e instanceof ApiError && e.code === "INITIAL_PASSWORD_REQUIRED" && flow === "signIn") {
        setInitialTeacher(username);
        setAuthNotice(passwordChangeLabel(locale, "initial"));
      } else if (e instanceof ApiError && e.code === "INITIAL_PASSWORD_INVALID") {
        setAuthNotice(passwordChangeLabel(locale, "initialInvalid"));
      } else if (
        e instanceof ApiError &&
        ["MFA_REQUIRED", "MFA_INVALID", "MFA_REPLAY"].includes(e.code)
      ) {
        setRequiresOTP(true);
        setAuthNotice(t(e.code === "MFA_REQUIRED" ? "otpRequired" : e.code === "MFA_REPLAY" ? "authOTPReplay" : "authOTPInvalid"));
      } else if ((e instanceof Error && e.message === "AUTH_RECOVERY_REQUIRED") || (e instanceof ApiError && e.code === "AUTH_RECOVERY_REQUIRED")) {
        setAuthNotice(t("authRecoveryUnavailable"));
      } else if (e instanceof Error && e.message === "AUTH_ORIGINAL_PROOF_CHANGED") {
        setAuthNotice(t("authRecoveryUnavailable"));
      } else if (e instanceof ApiError && e.code === "DELIVERY_EXPIRED" && initial) {
        expireInitial(initial.requestId);
        setAuthNotice(t("authDeliveryExpired"));
      } else if (initial && !(e instanceof ApiError && e.status < 500)) {
        setAuthNotice(withTrace(t("authInitialUnknown"), e));
      } else if (e instanceof ApiError && e.status === 401) {
        setAuthNotice(withTrace(t("authFailed"), e));
      } else if (e instanceof ApiError && e.status === 404) {
        setAuthNotice(withTrace(t("notSupported"), e));
      } else if (e instanceof TypeError || (e instanceof DOMException && e.name === "TimeoutError")) {
        setAuthNotice(t("connectionError"));
      } else if (!((e instanceof ApiError && e.code === "AUTH_REQUEST_ABORTED") || (e instanceof DOMException && e.name === "AbortError"))) {
        setAuthNotice(withTrace(t("failure"), e));
      }
    }
    }).catch(error => {
      if (submittedModal === modalGeneration.current) {
        setAuthNotice(t(error instanceof ApiError && error.code === "AUTH_CONTEXT_CHANGED" ? "authContextChanged" : "failure"));
      }
    }).finally(() => {
      setBusy(false);
      if (addingAccount) {
        accountAction.current = false;
        setAccountActionBusy(false);
      }
    });
  };
  const settleAvatar = async (
    result: AvatarResult,
    key: string,
    generation: number,
  ) => {
    if (!["applied", "cancelled", "superseded"].includes(result.status)) {
      setNotice(t("working"));
      return;
    }
    const user = await api<User>("/me");
    if (generation !== changing.current) return;
    await clearIntent(key, "avatar", result.operationId);
    if (generation !== changing.current) return;
    setSession((s) => (s ? { ...s, user } : s));
    setAvatarPending(pending => pending?.requestId === result.operationId ? null : pending);
    setNotice(t("avatarChecked"));
  };
  const inspectAvatar = async (
    intent: AvatarIntent,
    key = namespace.current,
  ) => {
    const generation = changing.current;
    if (intent.restoreEpoch !== (session?.restoreEpoch ?? "1")) {
      await saveIntent(key, "avatar-archive-" + intent.restoreEpoch, intent);
      await clearIntent(key, "avatar", intent.requestId);
      if (generation === changing.current) {
        setAvatarPending(null);
        setNotice(t("restoreChanged"));
      }
      return;
    }
    try {
      const result = await api<AvatarResult>(
        "/me/avatar/operations/" + encodeURIComponent(intent.requestId),
      );
      if (generation !== changing.current) return;
      await settleAvatar(result, key, generation);
    } catch (error) {
      if (
        generation === changing.current &&
        !(error instanceof ApiError && error.status === 404)
      )
        report(error);
    }
  };
  useEffect(() => {
    setAvatarPending(null);
    if (!session || !presenceNamespace) return;
    const key = namespace.current,
      generation = changing.current;
    void loadIntent<AvatarIntent>(key, "avatar")
      .then((intent) => {
        if (generation !== changing.current) return;
        setAvatarPending(intent ?? null);
        if (intent) void inspectAvatar(intent, key);
      })
      .catch(report);
  }, [presenceNamespace]);
  const resumeAvatarCancellations = useRef<() => void>(() => {});
  useEffect(() => {
    if (!presenceNamespace || !session) return;
    const generation = changing.current, epoch = session.restoreEpoch ?? "1";
    let stopped = false, running = false, requested = false, timer = 0, delay = 3000;
    const current = () => !stopped && generation === changing.current && presenceNamespace === namespace.current;
    const reconcile = async (original: AvatarCancellation) => {
      const path = "/me/avatar/operations/" + encodeURIComponent(original.requestId);
      let result: AvatarResult;
      try { result = await api<AvatarResult>(path, { method: "DELETE" }); }
      catch {
        if (!current()) return false;
        // Older peers can still prove that the original operation reached a terminal state.
        try { result = await api<AvatarResult>(path); }
        catch { return false; }
      }
      if (!current() || result.operationId !== original.requestId ||
          !["applied", "cancelled", "superseded"].includes(result.status)) return false;
      await settleAvatar(result, original.namespace, generation);
      if (!current()) return false;
      await clearIntent(original.namespace, cancellationPurpose(original.requestId), original.requestId);
      return true;
    };
    const retry = async () => {
      if (!current() || !navigator.onLine || document.hidden) return;
      if (running) { requested = true; return; }
      running = true;
      window.clearTimeout(timer);
      let unresolved = false;
      try {
        for (const original of await pendingAvatarCancellations(presenceNamespace, epoch)) {
          if (!current()) return;
          if (!await reconcile(original)) unresolved = true;
        }
      } catch { unresolved = true; }
      finally {
        running = false;
        if (current()) {
          if (requested) { requested = false; void retry(); }
          else if (unresolved) {
            timer = window.setTimeout(retry, delay);
            delay = Math.min(delay * 2, 60000);
          } else delay = 3000;
        }
      }
    };
    const resume = () => { delay = 3000; void retry(); };
    resumeAvatarCancellations.current = resume;
    resume();
    window.addEventListener("online", resume);
    document.addEventListener("visibilitychange", resume);
    return () => {
      stopped = true;
      window.clearTimeout(timer);
      window.removeEventListener("online", resume);
      document.removeEventListener("visibilitychange", resume);
      resumeAvatarCancellations.current = () => {};
    };
  }, [presenceNamespace, presenceGeneration, session?.restoreEpoch]);

  const avatarTransfer = useRef<{controller: AbortController; original: AvatarCancellation; mayHavePosted: boolean} | null>(null);
  const [avatarUploading, setAvatarUploading] = useState(false);
  useEffect(() => {
    setAvatarUploading(false);
    return () => { avatarTransfer.current?.controller.abort(); avatarTransfer.current = null; };
  }, [presenceNamespace, presenceGeneration]);
  const cancelAvatar = () => {
    const transfer = avatarTransfer.current;
    if (!transfer) return;
    const {original} = transfer;
    const saved = transfer.mayHavePosted
      ? rememberAvatarCancellation(original)
      : clearIntent(original.namespace, "avatar", original.requestId);
    transfer.controller.abort();
    setAvatarPending(pending => pending?.requestId === original.requestId ? null : pending);
    setModal("profile");
    void saved.then(() => resumeAvatarCancellations.current()).catch(error => {
      if (namespace.current === original.namespace) report(error);
    });
  };
  const publishAvatar = async (file?: File) => {
    if (!session || avatarTransfer.current || (!avatarPending && !file)) return;
    const key = namespace.current, generation = changing.current;
    const active = () => key === namespace.current && generation === changing.current;
    const controller = new AbortController();
    let intent = avatarPending;
    const original = {namespace: key, requestId: intent?.requestId ?? uid(), restoreEpoch: session.restoreEpoch ?? "1"};
    const transfer = {controller, original, mayHavePosted: !!intent};
    avatarTransfer.current = transfer;
    setAvatarUploading(true);
    try {
      if (intent) {
        const stored = await loadIntent<AvatarIntent>(key, "avatar");
        if (!active() || controller.signal.aborted || stored?.requestId !== intent.requestId) {
          if (active() && !controller.signal.aborted) setAvatarPending(stored ?? null);
          return;
        }
      } else if (file) {
        const prepared = await prepareAvatarFile(file, controller.signal);
        controller.signal.throwIfAborted();
        if (!active()) return;
        intent = { ...original, expectedVersion: session.user.profileVersion ?? "1", file: prepared, name: file.name };
        await saveIntent(key, "avatar", intent);
        controller.signal.throwIfAborted();
        if (active()) setAvatarPending(intent);
      }
      if (!intent || !active() || intent.namespace !== key) return;
      if (intent.restoreEpoch !== (session.restoreEpoch ?? "1")) {
        await inspectAvatar(intent, key);
        return;
      }
      const form = new FormData();
      form.append("file", intent.file, intent.name);
      form.append("requestId", intent.requestId);
      form.append("expectedVersion", intent.expectedVersion);
      transfer.mayHavePosted = true;
      const result = await api<AvatarResult>("/me/avatar", { method: "POST", body: form, signal: controller.signal }, 120000);
      if (active()) await settleAvatar(result, key, generation);
    } catch (error) {
      if (!controller.signal.aborted && active()) {
        if (error instanceof RangeError || (error instanceof ApiError && error.code === "INVALID_AVATAR_VIDEO")) {
          setNotice(t(error instanceof RangeError ? error.message : "avatarVideoFormat"));
        } else report(error);
        if (intent && error instanceof ApiError && [400, 413, 415, 422].includes(error.status)) {
          await clearIntent(key, "avatar", intent.requestId);
          if (active()) setAvatarPending(null);
        }
      }
    } finally {
      if (avatarTransfer.current === transfer) {
        avatarTransfer.current = null;
        setAvatarUploading(false);
        if (modalValue.current === "cancelAvatar") setModal("profile");
      }
    }
  };
  const signOut = async () => {
    if (accountAction.current || !session) return;
    const generation = changing.current;
    const snapshot = authSnapshot();
    accountAction.current = true;
    setAccountActionBusy(true);
    try {
      const finishSignOut = async () => {
        if (generation !== changing.current || !authSnapshotCurrent(snapshot)) return;
        await api("/auth/logout", json("POST", {}));
        if (generation !== changing.current) return;
        settingsNavigation.navigate(null);
        invalidateSession();
        clearCredentials();
      };
      if (navigator.locks) await withAuthLifecycle(finishSignOut);
      else await finishSignOut();
    } catch (e) {
      if (generation === changing.current) report(e);
    } finally {
      accountAction.current = false;
      setAccountActionBusy(false);
    }
  };
  const confirmSignOut = (source: string) => {
    setLogoutSource(source);
    setModal("confirmSignOut");
  };
  const openAccountAddition = () => {
    setAddingAccount(true);
    setNotice("");
    setModal("signIn");
  };
  const displayUser = (id: string) =>
    id === me?.id
      ? me.displayName
      : (space.profiles?.[id]?.displayName ??
        [...contacts, ...members].find(
          (u) => u.id === id,
        )?.displayName ??
        id.slice(0, 8));
  const avatarFor = (id: string) => {
    const user =
      id === me?.id
        ? me
        : (space.profiles?.[id] ??
          [...contacts, ...members, ...people].find((user) => user.id === id));
    return user?.avatarThumbnailURL || user?.avatarURL;
  };
  const conversationAvatar = (c: Conversation) =>
    c.kind === "direct"
      ? avatarFor(c.memberIds.find((id) => id !== me?.id) ?? "")
      : c.kind === "self"
        ? avatarFor(me?.id ?? "")
        : undefined;
  const conversationLabel = (c: Conversation) =>
    c.title?.trim() ||
    (c.kind === "self"
      ? t("note")
      : c.kind === "group"
        ? t("group")
        : displayUser(c.memberIds.find((id) => id !== me?.id) ?? ""));
  const dayKey = (value: string) => {
    const d = new Date(value);
    return d.getFullYear() + "-" + d.getMonth() + "-" + d.getDate();
  };
  const date = (s: string) => {
    try {
      return new Intl.DateTimeFormat(locale, {
        hour: "2-digit",
        minute: "2-digit",
      }).format(new Date(s));
    } catch {
      return new Date(s).toLocaleTimeString();
    }
  };
  const filteredContacts = contacts.filter((u) =>
    u.displayName.includes(query),
  );
  const messageText = (message?: Message) =>
    !message
      ? ""
      : message.deleted
        ? t("recall")
        : message.contentUnavailable || message.forwardUnavailable
          ? t("contentUnavailable")
          : message.type === "forward" && message.pending
            ? t("forwardPending")
            : message.e2eeState === "locked" ? encryptedLabel(locale, "locked") : message.text;
  const visible = space.conversations.filter((c) => {
    const view = personalStateRecord(personal, "conversation_view", c.id);
    return features.sync_self_state !== true || chatFilter === "allChats" || (chatFilter === "archived" ? view?.archived === true : chatFilter === "hidden" ? view?.hidden === true : view?.archived !== true && view?.hidden !== true);
  }).filter((c) =>
    conversationLabel(c)
      .toLocaleLowerCase()
      .includes(query.toLocaleLowerCase()),
  ).sort((a, b) => {
    const left = personalStateRecord(personal, "conversation_view", a.id)?.pinnedRank;
    const right = personalStateRecord(personal, "conversation_view", b.id)?.pinnedRank;
    return (typeof left === "number" ? left : 1000000) - (typeof right === "number" ? right : 1000000) || b.updatedAt.localeCompare(a.updatedAt);
  });
  const empty = (label: string, icon: ReactNode, action?: () => void) => (
    <div className="empty">
      <div className="empty-icon">{icon}</div>
      <h2>{label}</h2>
      <p>{t("welcomeText")}</p>
      <button className="secondary" onClick={action ?? (() => void sync())}>
        <RefreshCw size={16} />
        {t("reload")}
      </button>
    </div>
  );
  const chooseLookup = async (candidate: Message) => {
    const generation = changing.current;
    let target: Conversation, message: Message;
    try {
      [target, message] = await Promise.all([
        api<Conversation>(
          "/conversations/" + encodeURIComponent(candidate.conversationId),
        ),
        api<Message>("/messages/" + encodeURIComponent(candidate.id)),
      ]);
    } catch (error) {
      if (candidate.forwarded && generation === changing.current)
        setLive((value) => ({
          ...value,
          messages: {
            ...value.messages,
            [candidate.conversationId]: (
              value.messages[candidate.conversationId] ?? []
            ).map((old) =>
              old.id === candidate.id ? unavailableForward(old) : old,
            ),
          },
        }));
      throw error;
    }
    if (generation !== changing.current || !target) return;
    readingBottom.current = false;
    setLive((value) => {
      const previous = value.messages[message.conversationId] ?? [];
      const newest = previous.find((item) => item.id === message.id);
      const result =
        newest &&
        (BigInt(newest.version) > BigInt(message.version) ||
          (newest.forwardUnavailable &&
            BigInt(newest.version) === BigInt(message.version)))
          ? newest
          : mergeMessageProjection(newest, message);
      return {
        ...value,
        conversations: [
          target,
          ...value.conversations.filter((item) => item.id !== target.id),
        ],
        messages: {
          ...value.messages,
          [message.conversationId]: [
            ...previous.filter((item) => item.id !== message.id),
            result,
          ].sort(compareMessageOrder),
        },
      };
    });
    setSelected(target.id);
    settingsNavigation.navigate(null);
    setSection("messages");
    setMobileOpen(true);
    closeModal();
    requestAnimationFrame(() =>
      requestAnimationFrame(() =>
        document
          .getElementById("message-" + message.id)
          ?.scrollIntoView({ block: "center" }),
      ),
    );
  };
  const forwardTo = async (target: Conversation) => {
    const source = forwarding;
    if (!source || sending.current || !me) return;
    if (!source.forwardAdmission || !source.contentVersion || !session) {
      setNotice(t("notSupported"));
      return;
    }
    if (
      liveRef.current.outbox.some(
        (message) =>
          message.type === "forward" &&
          message.conversationId === target.id &&
          message.forwardOfId === source.id &&
          !message.frozen,
      )
    ) {
      setNotice(t("unknownResult"));
      return;
    }
    const generation = changing.current,
      key = namespace.current;
    sending.current = true;
    setBusy(true);
    try {
      const current = await api<Conversation>(
        "/conversations/" + encodeURIComponent(target.id),
      );
      if (generation !== changing.current) return;
      if (current.readOnly || !current.sendAdmission) {
        setNotice(t("sendPermissionUnavailable"));
        return;
      }
      const now = new Date().toISOString();
      const message: Message = {
        id: uid(),
        clientMsgId: uid(),
        conversationId: current.id,
        senderId: session.user.id,
        type: "forward",
        text: "",
        createdAt: now,
        updatedAt: now,
        version: "1",
        sequence: "0",
        deleted: false,
        reactions: [],
        pinned: false,
        favorite: false,
        pending: true,
        forwarded: true,
        restoreEpoch: session.restoreEpoch ?? "1",
        sendAdmission: current.sendAdmission,
        forwardOfId: source.id,
        forwardSourceVersion: source.contentVersion,
        forwardAdmission: source.forwardAdmission,
      };
      const latest = liveRef.current;
      await queueMessage(
        key,
        {
          ...latest,
          conversations: [
            current,
            ...latest.conversations.filter((item) => item.id !== current.id),
          ],
          outbox: [...latest.outbox, message],
          messages: {
            ...latest.messages,
            [current.id]: [...(latest.messages[current.id] ?? []), message],
          },
        },
        message,
      );
      if (generation !== changing.current || key !== namespace.current) return;
      setLive((value) => ({
        ...value,
        conversations: [
          current,
          ...value.conversations.filter((item) => item.id !== current.id),
        ],
        outbox: [
          ...value.outbox.filter(
            (item) => item.clientMsgId !== message.clientMsgId,
          ),
          message,
        ],
        messages: {
          ...value.messages,
          [current.id]: [
            ...(value.messages[current.id] ?? []).filter(
              (item) => item.clientMsgId !== message.clientMsgId,
            ),
            message,
          ],
        },
      }));
      closeModal();
      openConversation(current);
      await writeMessage(message, generation);
    } catch (error) {
      if (generation === changing.current) report(error);
    } finally {
      sending.current = false;
      if (key === namespace.current) setBusy(false);
    }
  };
  const closeModal = () => {
    if (accountAction.current) return;
    if (modal === "cancelAvatar" || modal === "myFile") { setModal("profile"); return; }
    if (modal === "confirmSignOut") {
      setModal(logoutSource);
      return;
    }
    if (addingAccount) {
      if (modal === "register" || modal === "recovery") {
        setModal("signIn");
        return;
      }
      setAddingAccount(false);
      setNotice("");
      setModal(session ? "profile" : "signIn");
      return;
    }
    setModal("");
    setGenerated([]);
    setForwarding(null);
    setPeople([]);
    setPeopleQueried(false);
    peopleRequest.current++;
    setPick([]);
  };
  const requestRows = requests.map(request => (
    <div className="contact-request" key={request.id}>
      <span>{request.requester?.displayName || request.requester?.username ||
        request.displayName || request.requesterId || request.id.slice(0, 8)}</span>
      <button onClick={() => void resolveRequest(request.id, true)}>{t("accept")}</button>
      <button onClick={() => void resolveRequest(request.id, false)}>{t("reject")}</button>
    </div>
  ));
  const pendingRequesterCount = new Set(
    requests.map(request => request.requesterId || request.requester?.id).filter(Boolean),
  ).size;
  const contactGroups = contactGroupDirectory?.scope === contactGroupScope ? contactGroupDirectory.items :
    space.conversations.filter(conversation =>
      conversation.kind === "group" && !conversation.readOnly && (!conversation.state || conversation.state === "active" || conversation.state === "open"));
  const selectedGroupContacts = pick.filter(id => contacts.some(contact => contact.id === id));
  const inlineMembers = mentionToken ? members.filter(member => member.id !== me?.id &&
    (member.displayName.toLocaleLowerCase().includes(mentionToken.query) ||
      member.username.toLocaleLowerCase().includes(mentionToken.query))).slice(0, 8) : [];
  const allowsInlineMentionAll = mentionToken && conversation?.ownerId === me?.id &&
    features.role_admission === true && (!mentionToken.query ||
      t("mentionAll").toLocaleLowerCase().includes(mentionToken.query) || "all".startsWith(mentionToken.query));
  const tabUnread: UnreadSnapshot = {};
  for (const c of space.conversations) {
    const ids = space.unread?.[c.id] ?? [];
    const server = readCounts.namespace === namespace.current && readCounts.counts[c.id]?.localRevision === readCountVersions[c.id]
      ? readCounts.counts[c.id]?.count : undefined;
    tabUnread[c.id] = { count: server === undefined ? ids.length : Number(server), ids, generation: c.membershipGeneration };
  }
  const adminPanel = (workspaceSection?: AdminSection) => session?.user.admin === true ? (
    <AdminPanel
      t={t}
      actorId={session.user.id}
      canWrite={features.admin_writes === true}
      reportsEnabled={features.reports === true}
      requiresAdminOTP={features.admin_totp_required !== false}
      workspaceSection={workspaceSection}
      onNotice={setNotice}
      onFeatures={publishFeatures}
    />
  ) : null;
  const adminWorkspacePanel = (section: AdminSection) => section !== "website-contact" ? adminPanel(section) : (
    session?.user.admin === true && features.website_contact === true &&
    <AdminWebsiteContact
      key={JSON.stringify([deployment, session.user.id])}
      t={t}
      locale={locale}
      canWrite={features.admin_writes === true}
    />
  );
  const authFormOpen = ["signIn", "register", "recovery"].includes(modal);
  const changingInitialPassword = modal === "signIn" && !!initialTeacher;
  const visibleNotice = changingInitialPassword ? "" : authFormOpen ? authNotice : notice;
  const toggleNotifications = async () => {
    if (changingNotifications) return;
    const owner = changing.current;
    if (notify) {
      setNotify(false);
      setNotice(t("notifications") + " · " + t("off"));
      return;
    }
    if (typeof window.Notification?.requestPermission !== "function") {
      setNotice(t("notSupported"));
      return;
    }
    setChangingNotifications(true);
    try {
      const allowed = await Notification.requestPermission() === "granted";
      if (owner !== changing.current) return;
      setNotify(allowed);
      setNotice(t("notifications") + " · " + t(allowed ? "on" : "off"));
    } catch {
      if (owner === changing.current) setNotice(t("notSupported"));
    } finally {
      setChangingNotifications(false);
    }
  };

  const renderSettings = () => {
    const navigate = settingsNavigation.navigate;
    const shortcut = (page: SettingsPage, title: string, icon: ReactNode, danger = false) =>
      <SettingsRow label={title} icon={icon} page={page} navigate={navigate} danger={danger} />;
    const signedScope = namespace.current + "|" + (session?.familyId ?? "");
    const draftRecovery = !!session && features.sync_self_state === true && features.cloud_drafts === true && syncGuard.current.ready;
    const titles = {
      security: t("settingsSecurity"), password: passwordChangeLabel(locale, "title"),
      deletion: accountDeletionLabel(locale, "title"), export: dataExportLabel(locale, "title"),
      migration: migrationLabel(locale, "title"), drafts: selfLabel(locale, "draftRecovery"), receipts: receiptLabel(locale, "title"),
    };
    const data = <>
      {shortcut("export", titles.export, <FileArchive />)}
      {shortcut("migration", titles.migration, <ArchiveRestore />)}
      {draftRecovery && shortcut("drafts", titles.drafts, <FileText />)}
      {shortcut("receipts", titles.receipts, <ShieldCheck />)}
    </>;
    return <SettingsWorkspace key={signedScope} navigation={settingsNavigation} label={t}
      identity={<button className="settings-identity" type="button" onClick={event => openProfile(event.currentTarget)} aria-label={t("profile")}>
        <Avatar name={me?.displayName || "JobsIM"} src={me?.avatarThumbnailURL || me?.avatarURL} size={44} />
        <span className="settings-identity-copy"><strong>{me?.displayName || "JobsIM"}</strong>{me?.username && <span>@{me.username}</span>}</span>
      </button>}
      theme={theme} setTheme={setTheme} language={language} setLanguage={setLanguage}
      font={{ value: effectiveFont, busy: selfBusy, change: value => void changeFont(value).catch(report),
        hint: features.sync_self_state === true ? selfLabel(locale, "cloudFont") : undefined,
        retry: fontPending.length && features.sync_self_state === true ? () => void retryFont().catch(report) : undefined,
        retryLabel: selfLabel(locale, "retryOriginal") }}
      notifications={notify} notificationsBusy={changingNotifications} toggleNotifications={() => void toggleNotifications()}
      previews={previews} togglePreviews={() => {
        if (!previewKey) return;
        const enabled = !previewsAllowed();
        try {
          localStorage.setItem(previewKey, JSON.stringify(enabled));
          setPreviewPreference({ key: previewKey, enabled });
          setNotice(t("notificationPreview") + " · " + t(enabled ? "on" : "off"));
        } catch (error) {
          report(error);
        }
      }}
      privacy={<SettingsPrivacy label={t} ownerKey={signedScope} allowGroupInvitations={features.groups === true} onAccepted={() => void sync()} />}
      account={<>
        <SettingsRow icon={<Lock />} label={encryptedLabel(locale, "title")} arrow onClick={() => setModal("e2eeAccount")} />
        <SettingsRow icon={<Monitor />} label={t("devices")} arrow onClick={() => {
          setModal("devices");
          void api<{ items: typeof sessions }>("/auth/sessions").then(result => setSessions(result.items ?? [])).catch(report);
        }} />
        {shortcut("security", titles.security, <Lock />)}
        {features.reports && <SettingsRow icon={<Flag />} label={t("myReports")} arrow onClick={() => { setReportTarget(null); setModal("reports"); }} />}
        {session?.user.admin && <SettingsRow icon={<ShieldCheck />} label={t("admin")} arrow onClick={() => setModal("admin")} />}
        {!settingsNavigation.mobile && <SettingsRow icon={<LogOut />} label={t("logout")} danger onClick={() => confirmSignOut("")} />}
      </>}
      data={data}
      connection={<>
        <SettingsRow icon={<Server />} label={t("server")} value={location.host} arrow onClick={() => setModal("connect")} />
        <SettingsRow icon={<FileText />} label={t("faq")} href="/website/#faq" />
      </>}
      details={{
        security: { title: titles.security, rows: true, content: <>
          <SettingsRow icon={<KeyRound />} label={t("settingsRecovery")} arrow onClick={() => setModal("codes")} />
          {shortcut("password", titles.password, <Lock />)}
          {shortcut("deletion", titles.deletion, <Trash2 />, true)}
        </> },
        password: { title: titles.password, content: <PasswordChangePanel context={capturePasswordChangeContext()} enabled={features.own_password_change === true}
          administrator={session?.user.admin === true} locale={locale} t={t} onLogin={() => setModal("signIn")} /> },
        deletion: { title: titles.deletion, content: <AccountDeletionPanel context={captureAccountDeletionContext()} enabled={features.own_account_deletion === true}
          administrator={session?.user.admin === true} locale={locale} t={t} onLogin={() => setModal("signIn")} /> },
        data: { title: t("settingsTools"), rows: true, content: data },
        export: { title: titles.export, content: <DataExportPanel context={captureDataExportContext()} enabled={features.chat_export === true}
          locale={locale} t={t} onConnect={() => setModal("connect")} onReload={() => void sync()} /> },
        migration: { title: titles.migration, content: <MigrationPanel context={captureGroupContext()} enabled={features.authoritative_sync === true && syncGuard.current.ready}
          observations={settingsNavigation.page === "migration" ? JSON.stringify([space.conversations.map(row => [row.id, row.membershipGeneration, row.state, row.readOnly]), Object.values(space.messages).flat().filter(row => row.forwarded || row.deleted).map(row => [row.id, row.contentVersion, row.deleted, row.contentUnavailable, row.forwardUnavailable])]) : ""}
          administrator={session?.user.admin === true} locale={locale} t={t} onLogin={() => setModal("signIn")} onReload={() => void sync()} /> },
        drafts: { title: titles.drafts, content: draftRecovery ? <SelfDraftRecovery actions={captureSelfActions()}
          conversationIds={space.conversations.map(row => row.id)} locale={locale} t={t} onChanged={() => void sync()} onError={report} /> : <p role="status">{t("notSupported")}</p> },
        receipts: { title: titles.receipts, content: <ReceiptPanel context={captureGroupContext()} enabled={features.authoritative_sync === true && syncGuard.current.ready}
          locale={locale} t={t} onLogin={() => setModal("signIn")} /> },
      }} />;
  };

  return (
    <div className={"app " + (administrationEntry ? "admin-entry" : !session ? "auth-entry" : section === "settings" ? "thread-open settings-open" : mobileOpen ? "thread-open" : "")}>
      {administrationEntry && booted && online && !session && productionSetupToken && confirmedProductionSetupToken === productionSetupToken && features.admin_totp_required !== false ? (
        <ProductionAdminSetup token={productionSetupToken} deployment={deployment} t={t} locale={locale}
          onSignIn={async data => {
            const signedIn = await submitAuthForm(data, "signIn");
            if (signedIn) {
              setConfirmedProductionSetupToken("");
              setProductionSetupToken(current => current === productionSetupToken ? "" : current);
            }
            return signedIn;
          }}
          onClose={() => { setConfirmedProductionSetupToken(""); setProductionSetupToken(""); setModal("signIn"); }} />
      ) : administrationEntry ? (
        <AdminWorkspace
          t={t}
          locale={locale}
          language={language}
          onLocale={setLanguage}
          theme={theme}
          onTheme={setTheme}
          reportsEnabled={features.reports === true}
          websiteContactEnabled={features.website_contact === true}
          booted={booted}
          user={session?.user}
          blocked={!!modal}
          onSignIn={() => setModal("signIn")}
          onSignOut={() => void signOut()}
        >
          {adminWorkspacePanel}
        </AdminWorkspace>
      ) : !session ? (
        <main className="auth-entry-content" inert={!!modal}>
          <img className="auth-logo" src="/Logo.svg" alt="" width="44" height="44" />
          <h1>JobsIM</h1>
          <p>{t(booted ? online ? "loginHint" : "connectionError" : "working")}</p>
          <div className="auth-entry-actions">
            <button className="primary" type="button" disabled={!booted} onClick={() => setModal("signIn")}>
              {t("signIn")}
            </button>
            <button className="secondary" type="button" onClick={() => setModal("connect")}>
              {t("connect")}
            </button>
          </div>
        </main>
      ) : <>
      <a className="skip-link" href="#conversation" tabIndex={modal ? -1 : undefined}>
        {t("messages")}
      </a>
      <nav className="rail" aria-label="JobsIM" inert={!!modal}>
        <img
          className="brand-mark"
          src="/Logo.svg"
          alt="JobsIM"
          width="38"
          height="38"
        />
        <div className="rail-links">
          {(compact ? ["contacts", "messages", "favorites"] : ["messages", "contacts", "favorites"]).map(key => {
            const select = () => { settingsNavigation.navigate(null); setSection(key); setMobileOpen(false); };
            if (key === "messages") return <MessageTab key={"messages:" + namespace.current} namespace={namespace.current}
              snapshot={tabUnread} active={section === key} label={t(key)} actionLabel={t("clearMessageBadge")} onSelect={select} onError={report} />;
            const Icon = key === "contacts" ? Users : Bookmark;
            return <IconButton key={key} label={t(key)} active={section === key} current={section === key} onClick={select}>
              <Icon size={22} />{key === "contacts" && pendingRequesterCount > 0 && <span className="tab-count">{pendingRequesterCount}</span>}
            </IconButton>;
          })}
        </div>
        <div className="rail-bottom">
          <IconButton
            label={t("settings")}
            active={section === "settings"}
            current={section === "settings"}
            onClick={() => settingsNavigation.navigate("overview")}
          >
            <Settings size={22} />
          </IconButton>
          <button
            className="me-avatar"
            aria-label={t("profile")}
            onClick={event => session ? openProfile(event.currentTarget) : setModal("signIn")}
          >
            <Avatar
              name={me?.displayName ?? "Jobs"}
              src={me?.avatarThumbnailURL || me?.avatarURL}
              size={36}
            />
          </button>
        </div>
      </nav>
      <aside className="sidebar" inert={!!modal}>
        <header className={"sidebar-heading" + (section === "contacts" ? " contacts-heading" : "")}>
          <div>
            <div className="brand-name">
              JobsIM
            </div>
            <h1>{t(section === "settings" ? "messages" : section)}</h1>
          </div>
          <IconButton
            label={t("newChat")}
            onClick={() => {
              setModal("newChat");
              setPeople(
                contacts,
              );
            }}
          >
            <Plus size={23} />
          </IconButton>
        </header>
        <label className="search">
          <Search size={17} />
          <input
            aria-label={t("search")}
            placeholder={t("search")}
            value={query}
            onChange={(e) => setQuery(e.target.value)}
          />
          <kbd>⌘ K</kbd>
        </label>
        <div className="space-label">
          <span
            className={"status-dot " + (online ? "connected" : "")}
          />
          <span role="status">{t(online ? syncPhase || "online" : "offline")}</span>
          <button
            onClick={() => {
              if (section === "favorites")
                setLookupReload((value) => value + 1);
              void (Promise.all([sync(), refreshContacts()]));
            }}
            aria-label={t("reload")}
          >
            <RefreshCw size={14} />
          </button>
        </div>
        {features.sync_self_state === true && section !== "contacts" && section !== "favorites" && (
          <label className="chat-filter">
            <span>{selfLabel(locale, "myState")}</span>
            <span className="chat-filter-choice">
              <select value={chatFilter} onChange={event => setChatFilter(event.target.value)}>
                {["inbox", "allChats", "archived", "hidden"].map(filter => (
                  <option key={filter} value={filter}>{selfLabel(locale, filter)}</option>
                ))}
              </select>
              <ChevronDown className="chat-filter-chevron" size={15} aria-hidden="true" />
            </span>
          </label>
        )}
        <div className="conversation-list">
          {section === "contacts" ? (
            <>
              <button
                className="new-contact"
                onClick={() => {
                  setModal("newChat");
                  void findPeople("");
                }}
              >
                <UserRound size={19} />
                {t("add")}
              </button>
              {compact && <button type="button" className={"new-contact contact-requests-heading" + (pendingRequesterCount ? "" : " empty")} onClick={() => { resolvingFriendPage.current = false; setModal("friendRequests"); }}>
                <Users size={19} />{t("newFriends")}{pendingRequesterCount > 0 && <span className="unread">{pendingRequesterCount}</span>}
              </button>}
              <details className="contact-groups">
                <summary className={"new-contact contact-groups-heading" + (contactGroups.length ? "" : " empty")}>
                  <Users size={19} />{t("group")} <span>{contactGroups.length}</span><ChevronDown size={16} />
                </summary>
                {contactGroups.map(group => (
                  <button key={group.id} type="button" className="contact-row" onClick={() => {
                    setLive(value => value.conversations.some(item => item.id === group.id)
                      ? value : { ...value, conversations: [group, ...value.conversations] });
                    openConversation(group);
                  }}>
                    <Avatar name={conversationLabel(group)} group size={36} />
                    <div><strong>{conversationLabel(group)}</strong></div>
                    <ChevronRight size={16} />
                  </button>
                ))}
              </details>
              <ContactDirectoryRows key={namespace.current} scope={namespace.current} locale={locale}
                contacts={contacts} filtered={filteredContacts} self={me}
                showSelf={!query || !!me?.displayName.includes(query)}
                open={user => void createConversation(user.id === me?.id ? [] : [user.id], user.id === me?.id ? "self" : "direct")}
                report={report} render={u => {
                  const presence = u.id === me?.id ? undefined : peerPresence.get(u.id);
                  return <>
                    <div className={"contact-presence-avatar" + (presence === false ? " is-offline" : "")}>
                      <Avatar
                        name={u.displayName}
                        src={u.avatarThumbnailURL || u.avatarURL}
                      />
                      {presence !== undefined && (
                        <span className={"peer-presence contact-presence-badge " + (presence ? "is-online" : "is-offline")}>
                          {t(presence ? "peerOnline" : "offline")}
                        </span>
                      )}
                    </div>
                    <div>
                      <strong>{u.displayName}</strong>
                      <small>@{u.username}</small>
                    </div>
                    <ChevronRight size={16} />
                  </>;
                }} />
              {!compact && requestRows}
              {!filteredContacts.length &&
                empty(t(query ? "noResults" : "emptyContacts"), <Users />)}
            </>
          ) : section === "favorites" ? (
            <MessageLookup
              key={namespace.current + "|favorites|" + lookupReload}
              kind="favorites"
              membershipLocale={features.membership_policy ? locale : undefined}
              cached={Object.values(space.messages).flat()}
              filter={query}
              t={t}
              text={messageText}
              date={date}
              onChoose={chooseLookup}
              onError={report}
            />
          ) : (
            <>
              {visible.map((c) => {
                const ms = space.messages[c.id] ?? [];
                const last = ms.at(-1);
                const selfView = personalStateRecord(personal, "conversation_view", c.id);
                const sourceCount = readCounts.namespace === namespace.current && readCounts.counts[c.id]?.localRevision === readCountVersions[c.id] ? readCounts.counts[c.id] : undefined;
                const estimated = space.unread?.[c.id]?.length ?? 0;
                const unreadLabel = features.sync_self_state === true ? sourceCount?.count ?? (estimated ? "~" + estimated : "") : estimated ? String(estimated) : "";
                return (
                  <button
                    className={
                      "conversation-row " +
                      (selected === c.id ? "selected" : "")
                    }
                    key={c.id}
                    aria-current={selected === c.id ? "true" : undefined}
                    onClick={() => openConversation(c)}
                  >
                    <Avatar
                      name={conversationLabel(c)}
                      src={conversationAvatar(c)}
                      group={c.kind === "group"}
                    />
                    <div className="conversation-copy">
                      <div className="conversation-title">
                        <strong>{conversationLabel(c)}</strong>
                        <time>{date(last?.createdAt ?? c.updatedAt)}</time>
                      </div>
                      <div className="conversation-preview">
                        <span>
                          {last?.deleted
                            ? t("recall")
                            : messageText(last) || t("emptyMessages")}
                        </span>
                        {!!space.mentionUnread?.[c.id]?.length && (
                          <span
                            className="mention-badge"
                            aria-label={
                              t("mentionsUnread") +
                              " " +
                              space.mentionUnread[c.id].length
                            }
                          >
                            @
                          </span>
                        )}
                        {unreadLabel && unreadLabel !== "0" && (
                          <span
                            className="unread"
                            aria-label={t("unread") + " " + unreadLabel}
                          >
                            {unreadLabel}
                          </span>
                        )}
                        {selfView?.manualUnread === true && <span className="manual-unread-dot" aria-label={selfLabel(locale, "manualUnread")}>●</span>}
                        {ms.some((m) => m.pending && !m.frozen) &&
                          !space.unread?.[c.id]?.length && (
                            <span className="unread">•</span>
                          )}
                      </div>
                    </div>
                  </button>
                );
              })}
              {!visible.length && (!syncGuard.current.required || syncGuard.current.ready) &&
                empty(
                  t(query ? "noResults" : "emptyChats"),
                  <MessageCircle />,
                  () => void (sync()),
                )}
            </>
          )}
        </div>
        <footer className="sidebar-footer">
          {online ? <ShieldCheck size={15} aria-hidden="true" /> : <WifiOff size={15} aria-hidden="true" />}
          <span role="status">{t(online ? syncPhase || "secure" : "offline")}</span>
          {!online && <button onClick={() => setModal("connect")}>{t("connect")}</button>}
        </footer>
      </aside>
      <main id="conversation" className="workspace" inert={!!modal}>
        {section === "settings" ? renderSettings() : conversation ? (
          <>
            <header className="thread-header">
              <div className="mobile-back">
                <IconButton
                  label={t("back")}
                  onClick={() => setMobileOpen(false)}
                >
                  <ArrowLeft size={21} />
                </IconButton>
              </div>
              <Avatar
                name={conversationLabel(conversation)}
                src={conversationAvatar(conversation)}
                group={conversation.kind === "group"}
                size={40}
              />
              <button
                className="thread-title"
                onClick={() => void showMembers()}
              >
                <h2>{conversationLabel(conversation)}</h2>
                <span>
                  {conversation.kind === "group"
                    ? conversation.memberIds.length + " " + t("members")
                    : t(conversation.kind === "self" ? "note" : "direct")}
                  {directPresence !== undefined && (
                    <span className={"peer-presence thread-peer-presence " + (directPresence ? "is-online" : "is-offline")}>
                      <span aria-hidden="true">·</span>
                      {t(directPresence ? "peerOnline" : "offline")}
                    </span>
                  )}
                </span>
              </button>
              <div className="header-actions">
                <IconButton label={encryptedLabel(locale, "title")} onClick={() => setModal("e2ee")}>
                  <Lock size={17} />
                </IconButton>
                <IconButton
                  label={t("search")}
                  onClick={() => setModal("search")}
                >
                  <Search size={20} />
                </IconButton>
                <IconButton
                  label={t("info")}
                  active={details}
                  onClick={() => void showMembers()}
                >
                  <MoreHorizontal size={23} />
                </IconButton>
              </div>
            </header>
            {!online ? (
              <button
                type="button"
                className="notice-banner offline-banner"
                onClick={() => void sync()}
              >
                <span>
                  <WifiOff size={16} aria-hidden="true" />
                  {t("conversationRetryConnection")}
                </span>
              </button>
            ) : null}
            <div className="thread-window">
              <div
              className="thread-body"
              ref={thread}
              onScroll={(event) => {
                const box = event.currentTarget;
                readingBottom.current =
                  box.scrollHeight - box.scrollTop - box.clientHeight < 100;
                threadAnchor.current = readingBottom.current ? undefined : visibleThreadAnchor(box);
                if (readingBottom.current) {
                  unseenThread.current.clear();
                  setThreadNotice(previous => previous.count ? { owner: threadOwner, count: 0 } : previous);
                  markRead();
                }
                if (features.sync_self_state === true) setVisibleRevision(value => value + 1);
              }}
            >
              {messages.some((m) => m.pinned && !m.deleted) && (
                <div className="pinned-bar">
                  <Pin size={16} />
                  <span>
                    {messageText(messages.find((m) => m.pinned && !m.deleted))}
                  </span>
                </div>
              )}
              {threadMessages.map((m, i) => {
                const own = m.senderId === me?.id;
                const prev = threadMessages[i - 1];
                const localVideo = own ? videoUploadsByMessage.get(m.clientMsgId) : undefined;
                const videoUpload = m.pending && localVideo && m.attachmentId
                  ? { ...localVideo, state: "queued" as const } : m.pending ? localVideo : undefined;
                const stagedVideo = videoUpload && !m.attachmentId ? videoUpload : undefined;
                const grouped =
                  prev?.senderId === m.senderId &&
                  dayKey(prev.createdAt) === dayKey(m.createdAt) &&
                  new Date(m.createdAt).getTime() -
                    new Date(prev.createdAt).getTime() <
                    180000;
                const attachment = attachmentPath(m);
                return (
                  <Fragment key={m.id}>
                    {(!prev ||
                      dayKey(prev.createdAt) !== dayKey(m.createdAt)) && (
                      <div className="date-divider">
                        <span>
                          {new Intl.DateTimeFormat(locale, {
                            year: "numeric",
                            month: "long",
                            day: "numeric",
                          }).format(new Date(m.createdAt))}
                        </span>
                      </div>
                    )}
                    <article
                      className={
                        "message " +
                        (own ? "own" : "") +
                        " " +
                        (grouped ? "grouped" : "")
                      }
                      key={m.id}
                      id={"message-" + m.id}
                      tabIndex={0}
                      aria-label={
                        displayUser(m.senderId) +
                        ": " +
                        (m.deleted
                          ? t("recall")
                          : m.contentUnavailable || m.forwardUnavailable
                            ? t("contentUnavailable")
                            : m.text)
                      }
                    >
                      {!own && !grouped ? (
                        <Avatar
                          name={displayUser(m.senderId)}
                          src={avatarFor(m.senderId)}
                          size={34}
                        />
                      ) : (
                        <span className="avatar-spacer" />
                      )}
                      <div className="message-content">
                        {!own && !grouped && (
                          <span className="sender-name">
                            {displayUser(m.senderId)}
                          </span>
                        )}
                        <div
                          className={"bubble " + (m.deleted ? "recalled" : "")}
                        >
                          {m.replyToId &&
                            !(m.contentUnavailable || m.forwardUnavailable) && (
                              <div className="reply-preview">
                                <Reply size={13} />
                                {messageText(
                                  space.messages[selected]?.find(
                                    (x) => x.id === m.replyToId,
                                  ),
                                ) || t("reply")}
                              </div>
                            )}
                          {m.deleted ? (
                            <span>{t("recall")}</span>
                          ) : m.contentUnavailable || m.forwardUnavailable ? (
                            <>
                              <span>{t("contentUnavailable")}</span>
                              {m.forwarded && !m.pending && (
                                <button className="secondary" onClick={() => void recheckForward(m)}>
                                  <RefreshCw size={13} /> {t("reload")}
                                </button>
                              )}
                            </>
                          ) : (
                            <>
                              {!m.pending && !isCallRecord(m) && m.e2eeState === "legacy" &&
                                <small className="e2ee-legacy">{encryptedLabel(locale, "legacy")}</small>}
                              {m.e2eeState === "verified" && m.e2eeFile ? (
                                <EncryptedFile file={m.e2eeFile} download={t("download")} />
                              ) : videoUpload ? (
                                <ChatVideoUploadPreview row={videoUpload} locale={locale} toggle={() => videoUploads.toggle(videoUpload)} />
                              ) : attachment ? (
                                <PrivateMedia
                                  path={attachment}
                                  type={m.type}
                                  name={m.text}
                                  version={m.version}
                                  t={t}
                                  initialPoster={localVideo?.poster}
                                  playback={{ namespace: namespace.current, messageId: m.id, conversationId: m.conversationId, contentVersion: m.contentVersion ?? m.version, familyId: session?.familyId, forwarded: m.forwarded, locale }}
                                />
                              ) : (
                                /^https:\/\/maps\.apple\.com\/\?ll=-?\d{1,2}\.\d{5},-?\d{1,3}\.\d{5}$/.test(m.text) ? (
                                  <p><a href={m.text} target="_blank" rel="noopener noreferrer">{chatFeedbackLabel(locale, "location")}</a></p>
                                ) : <p>{messageText(m)}</p>
                              )}
                              {m.forwarded && (
                                <small className="mention-label">
                                  {t("forwarded")}
                                </small>
                              )}
                              {m.mentionedMe && (
                                <small className="mention-badge">
                                  {t("mentionedYou")}
                                </small>
                              )}
                              {(m.mentionAll ||
                                !!m.mentionedUserIds?.length) && (
                                <small className="mention-label">
                                  {m.mentionAll
                                    ? t("mentionAll")
                                    : (m.mentionedUserIds ?? [])
                                        .map((id) => "@" + displayUser(id))
                                        .join(" ")}
                                </small>
                              )}
                              {!m.deleted &&
                                !m.forwarded &&
                                m.type !== "file" &&
                                m.type !== "image" &&
                                !isCallRecord(m) &&
                                (m.contentVersion ?? m.version) !== "1" && (
                                  <small className="edited-mark">
                                    {t("edit")}
                                  </small>
                                )}
                            </>
                          )}
                        </div>
                        <div className="message-meta">
                          <time>{date(m.createdAt)}</time>
                          {m.pinned && <Pin size={10} />}{" "}
                          {m.favorite && <Bookmark size={10} />}{" "}
                          {own &&
                            (stagedVideo ? null : m.pending ? (
                              <>
                                <button onClick={() => void writeMessage(m, changing.current, "check")}>
                                  {t("checkOriginalMessage")}
                                </button>
                                <button className="message-retry" onClick={() => void writeMessage(m, changing.current, "retry")}>
                                  {chatFeedbackLabel(locale, "resend")}
                                </button>
                              </>
                            ) : (
                              <Check size={12} aria-label={t("accepted")} />
                            ))}
                        </div>
                        {!(m.contentUnavailable || m.forwardUnavailable) &&
                          !!m.reactions?.length && (
                            <button
                              className="reaction-chip"
                              onClick={() => void mutate(m, "reaction")}
                            >
                              {m.reactions
                                .map((r: any) =>
                                  typeof r === "string" ? r : r.emoji,
                                )
                                .join(" ")}{" "}
                              {m.reactions.length}
                            </button>
                          )}
                      </div>
                      {(m.contentUnavailable || m.forwardUnavailable) &&
                        !m.deleted &&
                        own && (
                          <button
                            className="text-danger"
                            onClick={() => void mutate(m, "recall")}
                          >
                            {t("recall")}
                          </button>
                        )}
                      {!stagedVideo && !m.deleted &&
                        !(m.contentUnavailable || m.forwardUnavailable) && (
                          <div className="message-actions">
                            <IconButton
                              label={t("reply")}
                              onClick={() => void mutate(m, "reply")}
                            >
                              <Reply size={15} />
                            </IconButton>
                            <IconButton
                              label={t("favorite")}
                              onClick={() => void mutate(m, "favorite")}
                            >
                              <Bookmark size={15} />
                            </IconButton>
                            <IconButton
                              label={t("manage")}
                              active={more === m.id}
                              onClick={() => setMore(more === m.id ? "" : m.id)}
                            >
                              <MoreHorizontal size={17} />
                            </IconButton>
                            {more === m.id && (
                              <div className="message-menu">
                                {[
                                  ...(features.reports
                                    ? [[t("report"), "report", ShieldCheck]]
                                    : []),
                                  [t("copy"), "copy", Copy],
                                  ...(features.announcements &&
                                  conversation.kind === "group" &&
                                  conversation.ownerId === me?.id &&
                                  !conversation.readOnly
                                    ? [[t("setAnnouncement"), "announce", Pin]]
                                    : []),
                                  [t(m.pinned ? "unpin" : "pin"), "pin", Pin],
                                  [t("react"), "reaction", Smile],
                                  ...(own
                                    ? [[t("recall"), "recall", Trash2]]
                                    : []),
                                ].map(([label, action, Icon]) => (
                                  <button
                                    key={String(action)}
                                    onClick={() =>
                                      void mutate(m, String(action))
                                    }
                                  >
                                    <Icon size={15} />
                                    {String(label)}
                                  </button>
                                ))}
                              </div>
                            )}
                          </div>
                        )}
                    </article>
                  </Fragment>
                );
              })}
              {!messages.length &&
                empty(t("emptyMessages"), <MessageCircle size={26} />)}
              <div className="thread-spacer" />
              </div>
              <div className="thread-new-messages" aria-live="polite">
                {threadNotice.owner === threadOwner && threadNotice.count > 0 && (
                  <button type="button" onClick={jumpToLatest}>
                    <ArrowDown size={16} aria-hidden="true" />
                    {newMessagesLabel(locale, threadNotice.count)}
                  </button>
                )}
              </div>
            </div>
            <form className="composer" onSubmit={(e) => void send(e)}>
              {(reply || editing) && (
                <div className="composer-reply">
                  <Reply size={15} />
                  <div>
                    <strong>{t(editing ? "edit" : "reply")}</strong>
                    <span>{messageText(reply ?? editing ?? undefined)}</span>
                  </div>
                  <IconButton
                    label={t("cancel")}
                    onClick={() => {
                      localDraftRevision.current++;
                      setReply(null);
                      setEditing(null);
                    }}
                  >
                    <X size={16} />
                  </IconButton>
                </div>
              )}
              {(mentionDraft.all || !!mentionDraft.userIds.length) && (
                <div className="composer-reply">
                  <span>
                    {mentionDraft.all
                      ? t("mentionAll")
                      : mentionDraft.userIds
                          .map((id) => "@" + displayUser(id))
                          .join(" ")}
                  </span>
                  <IconButton
                    label={t("cancel")}
                    onClick={() => {
                      localDraftRevision.current++;
                      setLive((value) => ({
                        ...value,
                        mentionDrafts: {
                          ...value.mentionDrafts,
                          [selected]: { userIds: [], all: false },
                        },
                      }));
                    }}
                  >
                    <X size={15} />
                  </IconButton>
                </div>
              )}
              <div className="composer-accessories">
              <div className={"composer-panel" + (composerPanelOpen ? " open" : "")} id="conversation-tools"
                inert={compact && !composerPanelOpen}>
              <div className="composer-tools">
                <IconButton
                  label={t("attachment")}
                  onClick={() => { setComposerPanelOwner(""); fileInput.current?.click(); }}
                  disabled={busy || !canSend || features.media !== true}
                >
                  <Paperclip size={20} />
                </IconButton>
                <IconButton label={albumVideoLabel(locale)}
                  onClick={() => { setComposerPanelOwner(""); albumVideoInput.current?.click(); }}
                  disabled={busy || !canSend || !!editing || features.media !== true}>
                  <Video size={20} />
                </IconButton>
                {!compact && <IconButton
                  label={t("emoji")}
                  onClick={() => setModal("emoji")}
                >
                  <Smile size={20} />
                </IconButton>}
                <IconButton label={chatFeedbackLabel(locale, "location")}
                  disabled={locationBusy || busy || !canAttemptText || !!editing || !navigator.geolocation}
                  onClick={() => { setComposerPanelOwner(""); requestPosition(); }}>
                  <MapPin size={20} />
                </IconButton>
                {conversation.kind === "direct" && features.video_calls === true && (
                  <>
                    <IconButton label={videoCallLabel(locale)} disabled={!canSend || videoCall.view.status !== "idle"}
                      onClick={() => { setComposerPanelOwner(""); void videoCall.start(conversation.id, directPeer); }}>
                      <Video size={20} />
                    </IconButton>
                    {features.audio_calls === true &&
                      <IconButton label={videoCallLabel(locale, "title", "audio")} disabled={!canSend || videoCall.view.status !== "idle"}
                        onClick={() => { setComposerPanelOwner(""); void videoCall.start(conversation.id, directPeer, "audio"); }}>
                        <Phone size={20} />
                      </IconButton>}
                  </>
                )}
                <span className="composer-context">
                  {t(conversation.kind === "group" ? "group" : "direct")}
                </span>
              </div>
              </div>
              <AudioRecorderPanel contextKey={[namespace.current, session?.familyId ?? "", selected, reply?.id ?? "", editing?.id ?? ""].join("|")}
                disabled={busy || !canSend || !!editing || features.media !== true} holdToSend={compact} locale={locale} onSend={upload} />
              </div>
              <AttachmentSendPanel context={captureAttachmentContext()} revision={attachmentRevision} locale={locale}
                conversationName={id => { const source = space.conversations.find(value => value.id === id); return source ? conversationLabel(source) : id; }} />
              {mentionToken && (allowsInlineMentionAll || inlineMembers.length > 0 || memberCursor) && (
                <div className="inline-mention-choices" ref={mentionChoicesRef} aria-label={t("mentions")}>
                  {allowsInlineMentionAll && <button type="button" onPointerDown={event => event.preventDefault()}
                    onClick={() => selectInlineMention()}>{t("mentionAll")}</button>}
                  {inlineMembers.map(member => (
                    <button key={member.id} type="button" onPointerDown={event => event.preventDefault()} onClick={() => selectInlineMention(member)}>
                      {member.displayName} <small>@{member.username}</small>
                    </button>
                  ))}
                  {memberCursor && <button type="button" onPointerDown={event => event.preventDefault()}
                    onClick={() => void refreshMembers(selected, true)}>{t("loadMore")}</button>}
                </div>
              )}
              <div className="composer-draft">
              <textarea
                ref={composer}
                name="message"
                aria-label={t("placeholder")}
                placeholder={t("placeholder")}
                value={draft}
                onChange={(e) => {
                  setComposerPanelOwner("");
                  updateDraft(e.currentTarget.value);
                  updateInlineMention(e.currentTarget.value, e.currentTarget.selectionStart);
                }}
                onFocus={() => setComposerPanelOwner("")}
                onSelect={e => updateInlineMention(e.currentTarget.value, e.currentTarget.selectionStart)}
                onKeyDown={(e) => {
                  if (e.nativeEvent.isComposing) return;
                  const firstChoice = mentionChoicesRef.current?.querySelector("button");
                  if (e.key === "ArrowDown" && firstChoice) {
                    e.preventDefault();
                    firstChoice.focus();
                    return;
                  }
                  if (e.key === "Escape" && mentionToken) {
                    e.preventDefault();
                    setMentionToken(null);
                    return;
                  }
                  if (
                    !compact &&
                    e.key === "Enter" &&
                    !e.shiftKey &&
                    !e.nativeEvent.isComposing
                  ) {
                    e.preventDefault();
                    void send();
                  }
                }}
                rows={2}
              />
              <div className="composer-bottom">
                <span>
                  <Lock size={12} />
                  {encryptedLabel(locale, "title")}
                </span>
                {compact && <button type="button" className="icon-button composer-emoji" aria-label={t("emoji")}
                  onClick={() => { setComposerPanelOwner(""); setModal("emoji"); }}><Smile size={21} /></button>}
                {compact && !hasDraftText ? <button type="button" className="icon-button composer-add-button"
                  aria-label={composerPanelOpen ? t("close") : t("attachment")} aria-expanded={composerPanelOpen} aria-controls="conversation-tools"
                  onClick={() => {
                    if (!composerPanelOpen) composer.current?.blur();
                    setComposerPanelOwner(composerPanelOpen ? "" : threadOwner);
                  }}><Plus size={22} /></button> : <button
                    className="send-button"
                    type="submit"
                    disabled={busy || !canAttemptText || !hasDraftText}
                  >
                    {busy ? t("working") : t("send")}
                    <Send size={16} />
                  </button>}
              </div>
              </div>
              <input
                ref={fileInput}
                className="sr-only"
                type="file"
                aria-label={t("attachment")}
                onChange={(e) => {
                  const f = e.target.files?.[0];
                  if (f) void upload(f);
                  e.target.value = "";
                }}
              />
              <input
                ref={albumVideoInput}
                className="sr-only"
                type="file"
                accept="video/*"
                aria-hidden="true"
                tabIndex={-1}
                onChange={event => {
                  const file = event.currentTarget.files?.[0];
                  event.currentTarget.value = "";
                  if (file) void upload(file);
                }}
              />
            </form>
          </>
        ) : (
          <>
            <header className="thread-header">
              <h2>{t("messages")}</h2>
            </header>
            <div className="empty workspace-empty">
              <div className="empty-icon" aria-hidden="true"><MessageCircle size={32} /></div>
              <h2>{t("noSelection")}</h2>
              <button className="secondary" onClick={() => setModal("newChat")}>
                <Plus size={17} aria-hidden="true" />
                {t("newChat")}
              </button>
            </div>
          </>
        )}
      </main>
      <VideoCallDialog call={videoCall} locale={locale} peerName={videoCall.view.peer ? displayUser(videoCall.view.peer) : undefined} />
      {details && conversation && (
        <aside className="detail-panel">
          <header>
            <h2>{t("info")}</h2>
            <IconButton label={t("close")} onClick={() => setDetails(false)}>
              <X size={19} />
            </IconButton>
          </header>
          <div className="detail-identity">
            <Avatar
              name={conversationLabel(conversation)}
              src={conversationAvatar(conversation)}
              size={72}
              group={conversation.kind === "group"}
            />
            <h3>{conversationLabel(conversation)}</h3>
            <p>{t(conversation.kind === "group" ? "group" : "direct")}</p>
          </div>
          {session && features.sync_self_state === true && syncGuard.current.ready && <SelfStatePanel
            key={namespace.current + "|" + conversation.id + "|self-state"}
            actions={captureSelfActions()} conversationId={conversation.id} locale={locale}
            localDraft={draft} selectedReply={reply} cloudEnabled={features.cloud_drafts === true}
            t={t} onAdopt={adoptCloudText} onChanged={() => void sync()} onError={report}
          />}
          {conversation.kind === "group" ? (
            <GroupControls
              conversation={conversation}
              members={members}
              actorId={me?.id ?? ""}
              busy={busy}
              t={t}
              avatar={(user) => (
                <Avatar
                  name={user.displayName}
                  src={user.avatarThumbnailURL || user.avatarURL}
                  size={34}
                />
              )}
              onReload={() => void refreshMembers()}
              onAction={groupAction}
              hasMore={!!memberCursor}
              onLoadMore={() => void refreshMembers(conversation.id, true)}
              governance={<GroupGovernancePanel context={captureGroupContext()} conversationId={conversation.id} members={members}
                locale={locale} t={t} onMessage={setNotice} onChanged={async () => { await sync(); await refreshMembers(conversation.id); }} />}
            />
          ) : (
            <>
              <h3 className="detail-label">
                {t("members")} <span>{members.length}</span>
              </h3>
              {members.map((user) => (
                <div className="member-row" key={user.id}>
                  <Avatar
                    name={user.displayName}
                    src={user.avatarThumbnailURL || user.avatarURL}
                    size={34}
                  />
                  <span>{user.displayName}</span>
                </div>
              ))}
            </>
          )}
          {conversation.kind === "group" &&
            features.announcements &&
            session && (
              <AnnouncementPanel
                key={
                  namespace.current + "|" + conversation.id + "|announcement"
                }
                conversation={conversation}
                namespace={namespace.current}
                restoreEpoch={session.restoreEpoch ?? "1"}
                t={t}
                onError={report}
                onNotice={setNotice}
                onChoose={chooseLookup}
              />
            )}
          {conversation.kind === "group" &&
            conversation.ownerId === me?.id &&
            !conversation.readOnly && (
              <button
                className="secondary"
                disabled={busy}
                onClick={() => setModal("addMember")}
              >
                <Plus size={16} />
                {t("add")}
              </button>
            )}
          {conversation.kind === "direct" &&
            conversation.memberIds.some((id) => id !== me?.id) && (
              <PeerControls
                key={
                  namespace.current +
                  "|" +
                  conversation.id +
                  "|" +
                  session?.restoreEpoch
                }
                namespace={namespace.current}
                restoreEpoch={session?.restoreEpoch ?? "1"}
                peerId={conversation.memberIds.find((id) => id !== me?.id)!}
                t={t}
                onNotice={setNotice}
                onError={report}
                onBoundary={() => freezeDirectQueue(conversation.id)}
                onChanged={() => {
                  void refreshContacts();
                  void sync();
                }}
              />
            )}
          {features.reports && conversation.kind !== "self" && (
            <button
              className="secondary"
              onClick={() => {
                const peer = conversation.memberIds.find((id) => id !== me?.id);
                setReportTarget(
                  conversation.kind === "direct" && peer
                    ? {
                        targetType: "user",
                        targetId: peer,
                        label: displayUser(peer),
                      }
                    : {
                        targetType: "conversation",
                        targetId: conversation.id,
                        label: conversationLabel(conversation),
                      },
                );
                setModal("reports");
              }}
            >
              <ShieldCheck size={16} />
              {t("report")}
            </button>
          )}
          <div className="detail-footer">
            <ShieldCheck size={17} />
            {t("privacy")}
          </div>
        </aside>
      )}
      </>}
      {modal && (
        <div
          className={"modal-overlay" + (modal === "switchAccount" ? " account-switch-overlay" : "")}
          onMouseDown={(e) => {
            if (e.target !== e.currentTarget) return;
            if (modal === "signIn" || modal === "confirmSignOut" || modal === "linkPrompt") e.preventDefault();
            else closeModal();
          }}
        >
          <section
            ref={modal === "profile" ? profileDialog : undefined}
            className={
              "modal " +
              (modal === "admin" ? "admin-modal " : "") +
              (modal === "profile" ? "personal-center-modal " : "") +
              (modal === "switchAccount" ? "account-switch-modal " : "") +
              (authFormOpen
                ? "auth-modal "
                : "") +
              (administrationEntry && modal === "signIn" ? "admin-sign-in-modal" : "")
            }
            role="dialog"
            aria-modal="true"
            aria-labelledby="modal-title"
            onKeyDown={(e) => {
              if (e.key === "Escape") closeModal();
              if (e.key === "Tab") {
                const items = [...e.currentTarget.querySelectorAll<HTMLElement>("button,input,select,textarea,a[href]")]
                  .filter(item => item.tabIndex >= 0 && !item.matches(":disabled") && item.getClientRects().length > 0);
                const first = items[0],
                  last = items.at(-1);
                if (e.shiftKey && document.activeElement === first) {
                  e.preventDefault();
                  last?.focus();
                } else if (!e.shiftKey && document.activeElement === last) {
                  e.preventDefault();
                  first?.focus();
                }
              }
            }}
          >
            <IconButton label={t("close")} onClick={closeModal} disabled={accountActionBusy}>
              <X size={20} />
            </IconButton>
            {(modal === "e2eeAccount" || modal === "e2ee") && session ? (
              <E2EEPanel key={encryptionScope} client={client} conversation={modal === "e2ee" ? conversation : undefined}
                locale={locale} t={t} display={displayUser} onChanged={() => void sync()} />
            ) : modal === "friendRequests" ? <>
              <h2 id="modal-title">{t("friendRequests")}</h2>
              {requestRows.length ? requestRows : empty(t("noFriendRequests"), <Users />)}
            </> : modal === "shareLocation" && sharePosition ? <>
              <h2 id="modal-title">{chatFeedbackLabel(locale, "location")}</h2>
              <p className="location-preview">{sharePosition.link}</p>
              <div className="auth-entry-actions">
                <button type="button" className="secondary" onClick={closeModal}>{t("cancel")}</button>
                <button type="button" className="primary" onClick={() => void sendPosition()}>{t("send")}</button>
              </div>
            </> : modal === "recall" && recalling ? <>
              <h2 id="modal-title">{t("confirmRecall")}</h2>
              <RecallConfirmation key={recalling.id} createdAt={recalling.createdAt}
                recall={t("recall")} cancel={t("cancel")} onCancel={closeModal}
                onRecall={() => void mutate(recalling, "recall", undefined, true)} />
            </> : modal === "cancelAvatar" ? <>
              <h2 id="modal-title">{t("cancelAvatarQuestion")}</h2>
              <div className="auth-entry-actions">
                <button type="button" className="secondary" onClick={() => setModal("profile")}>{t("continueUpload")}</button>
                <button type="button" className="danger" onClick={cancelAvatar}>{t("cancelUpload")}</button>
              </div>
            </> : (modal === "linkPrompt" || modal === "linkAccount") && session ? (
              <AccountLink owner={session.user.id} key={session.familyId} t={t} enabled={features} start={modal === "linkAccount"}
                next={() => setModal("linkAccount")} cancel={closeModal} />
            ) : modal === "myFile" && me ? (
              <>
                <h2 id="modal-title">{t("myFile")}</h2>
                <ProfileContacts owner={me.id} key={namespace.current + "|" + session?.familyId} t={t} emailEnabled={features.email_otp === true} phoneEnabled={features.sms_otp === true} />
              </>
            ) : modal === "recovery" && !administrationEntry ? (
              <>
                <AccountRecovery t={t} account={authUsername} onSuccess={() => { setModal("signIn"); setAuthNotice(t("saved")); }} />
                <div className="auth-links"><button type="button" onClick={() => setModal("signIn")}>{t("signIn")}</button></div>
              </>
            ) : authFormOpen ? (
              <>
                <img
                  key={modal}
                  className={!administrationEntry && !changingInitialPassword && modal !== "recovery" ? "auth-logo" : undefined}
                  src="/Logo.svg" width="44" height="44" alt="JobsIM"
                />
                <h2 id="modal-title">{changingInitialPassword ? passwordChangeLabel(locale, "submit") : t(modal)}</h2>
                {modal !== "register" && <p role="status">{changingInitialPassword ? (authNotice || passwordChangeLabel(locale, "initial")) : administrationEntry && modal === "signIn" && features.admin_totp_required === false
                  ? debugAdminPrefillHelp[locale] ?? debugAdminPrefillHelp.en
                  : t("loginHint")}</p>}
                <form
                  key={"form-" + modal}
                  ref={modal === "signIn" ? adminSignInForm : undefined}
                  onInput={() => { if (modal === "signIn") checkLogin(); }}
                  onSubmit={(e) => void auth(e)}
                  onChange={() => {
                    if (administrationEntry && modal === "signIn") adminSignInEdited.current = true;
                    if (modal === "register") setAuthNotice("");
                    authRequest.current = "";
                  }}
                >
                  <label>
                    {t("username")}
                    <input
                      required
                      name="username" placeholder={t("username")}
                      readOnly={modal === "signIn" && !!initialTeacher}
                      onChange={e => setAuthUsername(e.target.value.trim())}
                      autoComplete="username"
                      defaultValue={authUsername || (addingAccount ? "" : (administrationEntry && modal === "signIn" && adminUsername)
                        || (pendingInitial()?.username ?? authSnapshot().auth?.username ?? ""))}
                      minLength={3}
                      maxLength={32}
                      pattern="[A-Za-z0-9_]+"
                      spellCheck={false}
                    />
                  </label>
                  {modal === "register" && (
                    <label>
                      {t("displayName")}
                      <input
                        name="displayName" placeholder={t("displayName")}
                        autoComplete="nickname"
                        maxLength={60}
                      />
                    </label>
                  )}
                  {modal === "recovery" && (
                    <label>
                      {t("recoveryCode")}
                      <input
                        required
                        name="code" placeholder={t("recoveryCode")}
                        autoComplete="one-time-code"
                      />
                    </label>
                  )}
                  {modal === "register" ? (
                    <>
                      <PasswordPair t={t} minimum={registrationPasswordMinimum} check={registrationCheck} />
                      {features.registration_captcha === true && <ImageCaptcha t={t} refresh={captchaRevision} disabled={busy} />}
                    </>
                  ) : administrationEntry && modal === "signIn" ? (
                    <AdminLoginPassword
                      t={t}
                      password={adminPassword}
                      setPassword={setAdminPassword}
                      onClear={() => {
                        adminSignInEdited.current = true;
                        authRequest.current = "";
                      }}
                    />
                  ) : (
                    <label>
                      {t(modal === "recovery" ? "newPassword" : "password")}
                      <input
                        required
                        type="password"
                        name="password" placeholder={t(modal === "recovery" ? "newPassword" : "password")}
                        autoComplete={
                          modal === "signIn" ? "current-password" : "new-password"
                        }
                        minLength={modal === "recovery" ? 15 : undefined}
                        maxLength={128}
                      />
                    </label>
                  )}
                  {administrationEntry && modal === "signIn" && features.admin_totp_required !== false && readProductionAdminReminder(deployment) && (
                    <details><summary>{locale.startsWith("zh-") ? "查看此浏览器保存的助记提示" : "Show this browser’s password reminder"}</summary><p>{readProductionAdminReminder(deployment)}</p></details>
                  )}
                  {modal === "signIn" && initialTeacher && <>
                    <label>
                      {passwordChangeLabel(locale, "new")}
                      <input required autoFocus type="password" name="initialNewPassword" placeholder={passwordChangeLabel(locale, "new")} autoComplete="new-password" minLength={15} maxLength={128} />
                    </label>
                    <label>
                      {passwordChangeLabel(locale, "confirm")}
                      <input required type="password" name="initialConfirmation" placeholder={t("confirmPassword")} autoComplete="new-password" minLength={15} maxLength={128} />
                    </label>
                  </>}
                  {requiresOTP && features.admin_totp_required !== false && (
                    <label>
                      {t("otp")}
                      <input
                        name="otp" placeholder={t("otp")}
                        required
                        inputMode="numeric"
                        autoComplete="one-time-code"
                        pattern="[0-9]{6}"
                        minLength={6}
                        maxLength={6}
                      />
                    </label>
                  )}

                  <button className="primary" disabled={busy || (modal === "signIn" && !loginReady)}>
                    {!busy && initialTeacher && modal === "signIn" ? passwordChangeLabel(locale, "submit") : t(busy ? "working" : modal)}
                  </button>
                  {modal === "signIn" && addingAccount && session && (
                    <button className="secondary auth-return" type="button" onClick={closeModal} disabled={accountActionBusy}>
                      <ArrowLeft size={18} aria-hidden="true" />
                      {t("returnToApp")}
                    </button>
                  )}
                </form>
                <div className="auth-links">
                  {(administrationEntry ? ["signIn", "recovery"] : ["signIn", "register", "recovery"])
                    .filter((m) => m !== modal)
                    .map((m) => (
                      <button key={m} onClick={() => setModal(m)} disabled={accountActionBusy}>
                        {t(m)}
                      </button>
                    ))}
                  {!administrationEntry && !addingAccount && <button onClick={() => setModal("accountDeletion")}>{accountDeletionLabel(locale, "title")}</button>}
                </div>
              </>
            ) : modal === "switchAccount" && me ? (
              <>
                <h2 id="modal-title" className="sr-only">{t("switchAccount")}</h2>
                <div
                  className="account-switch-row"
                  onPointerDown={event => {
                    if (!event.isPrimary || event.button !== 0 || (event.target instanceof Element && event.target.closest("button"))) return;
                    accountSwipe.current = { pointer: event.pointerId, x: event.clientX, y: event.clientY };
                    event.currentTarget.setPointerCapture(event.pointerId);
                  }}
                  onPointerUp={event => {
                    const start = accountSwipe.current;
                    if (start?.pointer !== event.pointerId) return;
                    accountSwipe.current = null;
                    const left = start.x - event.clientX;
                    if (left >= 48 && left > Math.abs(event.clientY - start.y)) confirmSignOut("switchAccount");
                  }}
                  onLostPointerCapture={() => { accountSwipe.current = null; }}
                >
                  <Avatar name={me.displayName} src={me.avatarThumbnailURL || me.avatarURL} size={40} />
                  <span>{me.displayName || me.username}</span>
                  <IconButton label={t("remove")} onClick={() => confirmSignOut("switchAccount")}>
                    <Trash2 size={19} />
                  </IconButton>
                </div>
                <button className="setting-line account-add" type="button" onClick={openAccountAddition}>{t("addAccount")}</button>
              </>
            ) : modal === "confirmSignOut" ? (
              <>
                <h2 id="modal-title">{t("logout")}</h2>
                <p>{t("confirmSignOut")}</p>
                <div className="account-confirm-actions">
                  <button className="secondary" type="button" onClick={closeModal} disabled={accountActionBusy}>{t("cancel")}</button>
                  <button className="secondary text-danger" type="button" onClick={() => void signOut()} disabled={accountActionBusy}>{t("logout")}</button>
                </div>
              </>
            ) : modal === "accountDeletion" ? (
              <>
                <h2 id="modal-title">{accountDeletionLabel(locale, "title")}</h2>
                <AccountDeletionPanel context={captureAccountDeletionContext()} enabled={features.own_account_deletion === true}
                  administrator={session?.user.admin === true} locale={locale} t={t} onLogin={() => setModal("signIn")} />
              </>
            ) : modal === "joinGroup" ? (
              <>
                <h2 id="modal-title">{groupLabel(locale, "joinByCode")}</h2>
                <GroupJoinPanel context={captureGroupContext()} locale={locale} t={t} onChanged={async () => { await sync(); }} onLogin={() => setModal("signIn")} />
              </>
            ) : modal === "connect" ? (
              <>
                <Server size={30} />
                <h2 id="modal-title">{t("connect")}</h2>
                <p>{t("serverHint")}</p>
                <form
                  onSubmit={(e) => {
                    e.preventDefault();
                    try {
                      const origin = serverAddressOrigin(serverAddressDraft);
                      if (origin === location.origin) {
                        void bootstrap();
                        setModal("");
                      } else location.assign(origin);
                    } catch {
                      setNotice(t("connectionError"));
                    }
                  }}
                >
                  <label>
                    {t("server")}
                    <input
                      type="url"
                      name="server"
                      value={serverAddressDraft}
                      onFocus={() => setServerAddressDraft((value) => value || "http://")}
                      onChange={(event) => setServerAddressDraft(event.target.value)}
                      required
                      autoComplete="url"
                    />
                  </label>
                  {serverHistory.map((origin) => (
                    <button key={origin} type="button" className="secondary" onClick={() => setServerAddressDraft(origin)}>
                      {origin}
                    </button>
                  ))}
                  <button className="primary" disabled={serverAddressDraft.trim().length <= "http://".length}>
                    {t("connect")}
                  </button>
                </form>
                <div className="server-status">
                  <ShieldCheck size={17} />
                  {t("connectedTo")}: {location.host}
                </div>
              </>
            ) : modal === "newChat" || modal === "addMember" ? (
              <>
                <h2 id="modal-title">
                  {t(modal === "addMember" ? "members" : "newChat")}
                </h2>
                {modal === "newChat" && <button type="button" className="secondary" onClick={() => setModal("joinGroup")}>{groupLabel(locale,"joinByCode")}</button>}
                <label className="search">
                  <Search size={17} />
                  <input
                    autoFocus
                    placeholder={t("searchPeople")}
                    aria-label={t("searchPeople")}
                    onChange={(e) => void findPeople(e.target.value)}
                  />
                </label>
                <div className="people-list">
                  {peopleQueried &&
                    !people.length &&
                    empty(t("noResults"), <Users />, () => void findPeople(""))}
                  {(peopleQueried ? people : contacts).map((u) => (
                    <div className="person-choice" key={u.id}>
                      <button
                        onClick={() => {
                          if (modal === "addMember") {
                            void api(
                                "/conversations/" + selected + "/members",
                                json("POST", { userId: u.id }),
                              )
                                .then(() => {
                                  setNotice(t("saved"));
                                  closeModal();
                                  void refreshMembers();
                                })
                                .catch(report);
                          } else void createConversation([u.id]);
                        }}
                      >
                        <Avatar
                          name={u.displayName}
                          src={u.avatarThumbnailURL || u.avatarURL}
                          size={38}
                        />
                        <span>
                          {u.displayName}
                          <small>@{u.username}</small>
                        </span>
                      </button>
                      <input
                        type="checkbox"
                        aria-label={t("chooseMembers") + " " + u.displayName}
                        disabled={!contacts.some(contact => contact.id === u.id)}
                        checked={pick.includes(u.id)}
                        onChange={(e) =>
                          setPick((v) =>
                            e.target.checked
                              ? [...v, u.id]
                              : v.filter((x) => x !== u.id),
                          )
                        }
                      />
                      <IconButton
                        label={t("add")}
                        onClick={() => void sendContactRequest(u.id)}
                      >
                        <Plus size={17} />
                      </IconButton>
                    </div>
                  ))}
                </div>
                {modal === "newChat" && (
                  <form
                    onSubmit={(e) => {
                      e.preventDefault();
                      void createConversation(
                        selectedGroupContacts,
                        "group",
                        String(
                          new FormData(e.currentTarget).get("title") ?? "",
                        ),
                      );
                    }}
                  >
                    <label>
                      {t("title")}
                      <input name="title" required placeholder={t("group")} />
                    </label>
                    <button className="primary" disabled={selectedGroupContacts.length < 2}>
                      {t("createGroup")}
                    </button>
                  </form>
                )}
              </>
            ) : modal === "forward" ? (
              <>
                <h2 id="modal-title">{t("forward")}</h2>
                {forwarding && <p>{messageText(forwarding)}</p>}
                {space.conversations.map((c) => (
                  <button
                    key={c.id}
                    className="contact-row"
                    disabled={busy || c.readOnly || !c.sendAdmission}
                    onClick={() => void forwardTo(c)}
                  >
                    <Avatar
                      name={conversationLabel(c)}
                      src={conversationAvatar(c)}
                      size={36}
                    />
                    {conversationLabel(c)}
                    <ChevronRight size={17} />
                  </button>
                ))}
                {!space.conversations.length &&
                  empty(t("emptyChats"), <MessageCircle />)}
              </>
            ) : modal === "search" ? (
              <>
                <h2 id="modal-title">{t("search")}</h2>
                <p>{encryptedLabel(locale, "search")}</p>
                <MessageLookup
                  key={namespace.current + "|search|" + selected}
                  kind="search"
                  membershipLocale={features.membership_policy ? locale : undefined}
                  cached={Object.values(space.messages).flat()}
                  conversationId={selected || undefined}
                  t={t}
                  text={messageText}
                  date={date}
                  onChoose={chooseLookup}
                  onError={report}
                />
              </>
            ) : modal === "announcement" && conversation && session ? (
              <>
                <h2 id="modal-title">{t("announcement")}</h2>
                <AnnouncementPanel
                  key={
                    namespace.current +
                    "|" +
                    conversation.id +
                    "|announcement-modal"
                  }
                  conversation={conversation}
                  namespace={namespace.current}
                  restoreEpoch={session.restoreEpoch ?? "1"}
                  source={announcementSource}
                  t={t}
                  onError={report}
                  onNotice={setNotice}
                  onChoose={chooseLookup}
                />
              </>
            ) : modal === "reports" && session ? (
              <ReportPanel
                key={
                  namespace.current + "|" + (reportTarget?.targetId ?? "list")
                }
                namespace={namespace.current}
                restoreEpoch={session.restoreEpoch ?? "1"}
                target={reportTarget}
                t={t}
                onNotice={setNotice}
              />
            ) : modal === "admin" ? adminPanel() : modal === "emoji" ? (
              <>
                <h2 id="modal-title">{t("emoji")}</h2>
                <div className="emoji-grid">
                  {[
                    "😊",
                    "👍",
                    "❤️",
                    "🎉",
                    "🙏",
                    "😂",
                    "😮",
                    "👏",
                    "✅",
                    "🤝",
                    "🌹",
                    "💡",
                  ].map((emoji) => (
                    <button
                      key={emoji}
                      aria-label={t("emoji") + " " + emoji}
                      onClick={() => {
                        updateDraft(draft + emoji);
                        closeModal();
                        composer.current?.focus();
                      }}
                    >
                      {emoji}
                    </button>
                  ))}
                </div>
              </>
            ) : modal === "codes" ? (
              <>
                <Lock size={28} />
                <h2 id="modal-title">{t("generateCodes")}</h2>
                <p>{t("recoveryWarning")}</p>
                {generated.length ? (
                  <pre className="recovery-codes">{generated.join("\n")}</pre>
                ) : (
                  <form
                    onSubmit={(e) => {
                      e.preventDefault();
                      void api<{ codes?: string[] }>(
                        "/auth/recovery-codes",
                        json("POST", {
                          password: new FormData(e.currentTarget).get(
                            "password",
                          ),
                          requestId: uid(),
                        }),
                      )
                        .then((r) => setGenerated(r.codes ?? []))
                        .catch(report);
                    }}
                  >
                    <label>
                      {t("password")}
                      <input
                        name="password"
                        type="password"
                        required
                        autoComplete="current-password"
                      />
                    </label>
                    <button className="primary">{t("generateCodes")}</button>
                  </form>
                )}
              </>
            ) : modal === "devices" ? (
              <>
                <h2 id="modal-title">{t("devices")}</h2>
                {sessions.length
                  ? sessions.map((s) => (
                      <div className="setting-line" key={s.deviceId ?? s.id}>
                        <span>
                          <Monitor size={18} />
                          {s.deviceName ?? s.name ?? s.deviceId}
                        </span>
                        <button
                          onClick={() =>
                            void api(
                              "/auth/sessions/" + (s.deviceId ?? s.id),
                              json("DELETE"),
                            )
                              .then(() =>
                                setSessions((x) => x.filter((v) => v !== s)),
                              )
                              .catch(report)
                          }
                        >
                          {t("remove")}
                        </button>
                      </div>
                    ))
                  : empty(t("devices"), <Monitor />, () => {
                      void api<{ items: any[] }>("/auth/sessions")
                          .then((r) => setSessions(r.items))
                          .catch(report);
                    })}
              </>
            ) : (
              <>
                <ProfileAvatarHistory key={namespace.current + "|" + (session?.familyId ?? "") + "|" + compact}
                  enabled={compact && features.avatars === true} locale={locale} label={t}>
                <header className="profile-header">
                  <Avatar
                    name={me?.displayName ?? "Jobs"}
                    src={me?.avatarThumbnailURL || me?.avatarURL}
                    size={56}
                  />
                  <div className="profile-identity">
                    <h2 id="modal-title">{me?.displayName ?? "JobsIM"}</h2>
                    {me?.username && <p className="profile-handle">@{me.username}
                      {avatarUploading && <button type="button" className="avatar-upload-indicator" aria-label={t("cancelUpload")}
                        onClick={() => setModal("cancelAvatar")}><CircleArrowUp size={22} /></button>}
                    </p>}
                    {features.avatars && (
                      <div className="profile-avatar-actions">
                        <button
                          type="button"
                          onClick={() => avatarPending ? void publishAvatar() : avatarInput.current?.click()}
                          disabled={busy || avatarUploading}
                        >
                          <ImageIcon size={16} aria-hidden="true" />
                          <span>{t(avatarPending ? "retry" : "changeAvatar")}</span>
                        </button>
                        {avatarPending && !avatarUploading && (
                          <button type="button" onClick={() => void inspectAvatar(avatarPending)}>
                            {t("reload")}
                          </button>
                        )}
                        <input
                          ref={avatarInput}
                          type="file"
                          accept="image/jpeg,image/png,image/gif,video/mp4,.mp4"
                          hidden
                          onChange={(event) => {
                            const file = event.target.files?.[0];
                            if (file) void publishAvatar(file);
                            event.target.value = "";
                          }}
                        />
                      </div>
                    )}
                  </div>
                </header>
                </ProfileAvatarHistory>
                <form
                  className="profile-name-form"
                  onSubmit={(e) => {
                    e.preventDefault();
                    const displayName = String(
                      new FormData(e.currentTarget).get("displayName") ?? "",
                    );
                    void api<User>("/me", json("PATCH", { displayName }))
                      .then((user) => {
                        setSession((s) => (s ? { ...s, user } : s));
                        setNotice(t("saved"));
                        closeModal();
                      })
                      .catch(report);
                  }}
                >
                  <label>
                    {t("displayName")}
                    <input
                      name="displayName"
                      required
                      maxLength={60}
                      defaultValue={me?.displayName}
                    />
                  </label>
                  <button className="primary" type="submit">{t("save")}</button>
                </form>
                <div className="account-profile-actions">
                  <SettingsRow icon={<UserRound />} label={t("myFile")} arrow onClick={() => setModal("myFile")} />
                  <SettingsRow icon={<Settings />} label={t("settings")} arrow onClick={() => {
                    closeModal();
                    settingsNavigation.navigate("overview");
                  }} />
                  <SettingsRow icon={<ArrowLeftRight />} label={t("switchAccount")} arrow onClick={() => setModal("switchAccount")} />
                  <SettingsRow icon={<LogOut />} label={t("logout")} danger onClick={() => confirmSignOut("profile")} />
                </div>
              </>
            )}
          </section>
        </div>
      )}
      {visibleNotice && (
        <div className="toast" role="status" aria-live="polite">
          <span>{visibleNotice}</span>
          <button aria-label={t("close")} onClick={() => authFormOpen ? setAuthNotice("") : setNotice("")}>
            <X size={16} />
          </button>
        </div>
      )}
    </div>
  );
}
