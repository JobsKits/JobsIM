import { CaptchaImage, RecoveryOptions, GuestBubble, GuestHistory, BindingResult, ContactVerification, MailChallengeReceipt, ContactDetail, DisplayContact, BoundContacts, ProofResponse } from '../Data/ContactVerification';
import { PhoneDirectory, PhoneRegion } from '../Data/PhoneDirectory';
import i18n from '@ohos.i18n';
import common from '@ohos.app.ability.common';
import ConfigurationConstant from '@ohos.app.ability.ConfigurationConstant';
import preferences from '@ohos.data.preferences';
import util from '@ohos.util';
import http from '@ohos.net.http';
import picker from '@ohos.file.picker';
import fs from '@ohos.file.fs';
import cryptoFramework from '@ohos.security.cryptoFramework';
import { ChatEncryption, DeviceKey } from '../Data/ChatEncryption';
import { KeyWords } from '../Data/KeyWords';
import { SecureSession, NativeServices } from '../Data/NativeServices';
import { AvatarTransfer, chatVideoPoster, stageAvatar } from '../Data/AvatarTransfer';
import { Api, ContactUploadScope } from '../Data/Api';
import { ChatVideoUpload } from '../Data/ChatVideo';
import { verificationFormat } from '../Data/ContactVerificationMedia';
import { camera, cameraPicker } from '@kit.CameraKit';
import { JobsGridLabels, JobsGridMedia, JobsMediaGrid, JobsMediaPreview } from 'jobs_media_grid';
import { JobsMediaSource, JobsMediaSourceSheet } from 'jobs_media_source_sheet';
import { AuthCoordinator } from '../Data/AuthCoordinator';
import { LocalStore } from '../Data/Store';
import { SyncStore } from '../Data/SyncStore';
import { SyncEngine, SyncEnginePorts } from '../Data/SyncEngine';
import { LiveSync } from '../Data/LiveSync';
import { ActiveCall, VideoCall, VideoCallBridge } from '../components/VideoCall';
import { AuthLogo } from '../components/AuthLogo';
import { SyncIdentity, SyncJSON, SyncRules } from '../Data/SyncProtocol';
import { SyncText } from '../Data/SyncText';
import { PresenceText } from '../Data/PresenceText';
import { SelfState, SelfPorts } from '../Data/SelfState';
import { SelfRules, SelfView, SelfDraft, SelfRead, SelfResult, SelfOperation } from '../Data/SelfProtocol';
import { SelfText } from '../Data/SelfText';
import { ExportRules, ExportIntent, ExportView } from '../Data/ExportProtocol';
import { ExportStore } from '../Data/ExportStore';
import { ExportService, ExportPorts } from '../Data/ExportService';
import { ExportFiles } from '../Data/ExportFiles';
import { ExportText } from '../Data/ExportText';
import { PasswordChange, PasswordRules, PasswordIntent, PasswordOwner, PasswordProof, PasswordPorts } from '../Data/PasswordChange';
import { PasswordStore } from '../Data/PasswordStore';
import { PasswordText } from '../Data/PasswordText';
import { Deletion, DeletionRules, DeletionIntent, DeletionPorts, DeletionResult } from '../Data/Deletion';
import { DeletionStore, DeletionLocalPlan } from '../Data/DeletionStore';
import { DeletionFiles } from '../Data/DeletionFiles';
import { DeletionText } from '../Data/DeletionText';
import { GroupTools, GroupPorts, GroupEnvironment, GroupIntent, GroupRules, GroupPage } from '../Data/GroupTools';
import { GroupStore } from '../Data/GroupStore';
import { GroupText } from '../Data/GroupText';
import { MigrationService, MigrationPorts } from '../Data/MigrationService';
import { MigrationIdentity, MigrationRules } from '../Data/MigrationProtocol';
import { MigrationStore, MigrationIntent } from '../Data/MigrationStore';
import { MigrationFiles, MigrationNative } from '../Data/MigrationNative';
import { MigrationText } from '../Data/MigrationText';
import { ReceiptFiles } from '../Data/ReceiptNative';
import { ReceiptCleanup } from '../Data/ReceiptCleanup';
import { ReceiptIntent } from '../Data/ReceiptProtocol';
import { ReceiptStore } from '../Data/ReceiptStore';
import { ReceiptService, ReceiptPorts } from '../Data/ReceiptService';
import { ReceiptText } from '../Data/ReceiptText';
import { ReceiptCoordinator, ReceiptCoordinatorPorts, ReceiptCandidate, ReceiptCachePage } from '../Data/ReceiptCoordinator';
import relationalStore from '@ohos.data.relationalStore';
import pasteboard from '@ohos.pasteboard';
import abilityAccessCtrl, { Permissions } from '@ohos.abilityAccessCtrl';
import geoLocationManager from '@ohos.geoLocationManager';
import image from '@ohos.multimedia.image';
import vibrator from '@ohos.vibrator';
import sensor from '@ohos.sensor';
import settings from '@ohos.settings';
import { ChatSuspension, ChatShake } from '../Data/ChatSuspension';
import { playTabTick } from '../Data/TabFeedback';
import photoAccessHelper from '@ohos.file.photoAccessHelper';
import fileUri from '@ohos.file.fileuri';
import { generateBarcode, scanBarcode, scanCore } from '@kit.ScanKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Strings } from '../Data/Strings';
import { MobileText } from '../Data/MobileText';
import { AccountText } from '../Data/AccountText';
import { ContactRequestText } from '../Data/ContactRequestText';
import { audioDuration, VoiceHold } from '../Data/VoiceHold';
import { ChatPattern } from '../components/ChatPattern';
import { DeploymentAddress } from '../Data/DeploymentAddress';
import { User, Conversation, Message, ChatVideoMark, Bootstrap, AuthResult, ConversationList, MessageList, LookupPage, UserList, Codes, Isolation, MediaResult, ContactRequest, ContactsResult, GroupMember, MemberList, ReopenResult, PendingOperation, Rules, DraftState, AuthContext, SessionPointer, DeviceSession, SessionList, AvatarPending, AvatarOperation, Report, ReportList, ReportDraft, Reaction, ConversationDraft, Announcement, AnnouncementIntent, AnnouncementMutation, AnnouncementOperation, AuthConnection, AuthPorts, AuthStateEntry, CredentialPair, ApiFailure } from '../Data/Models';

enum JobsIMTypeSize {
  Welcome = 30,
  PageTitle = 25,
  SectionTitle = 19,
  RowTitle = 17,
  Body = 16,
  Control = 14,
  Metadata = 13
}

interface SelfOperationItem { id: string; kind: string; state: string; reason: string; }
interface SelfDraftItem { conversation: string; title: string; writable: boolean; }
interface ProfileCode { code: string; expiresAt: string; }
interface AvatarHistoryItem { avatarThumbnailURL: string; }
interface AvatarHistory { items: AvatarHistoryItem[]; }
interface PresenceItem { userId: string; online: boolean; }
interface PresenceResponse { items: PresenceItem[]; }
interface PresenceLookup { userIds: string[]; }
interface PresenceUpdate { online: boolean; }
interface ProfileEdits { address?: string; signature?: string; }
interface PeerReadReceipts { readMessageIds: string[]; }
interface ContactRequestReceipt { id?: string; state: string; }

interface FrontendBuildReceipt { url: string; deploymentId: string; caPem?: string; }

interface JobsIMFieldColors {
  text: string;
  placeholder: string;
  fill: string;
  border: string;
}

@Extend(TextInput) function jobsInputStyle(scale: number, colors: JobsIMFieldColors) {
  .fontSize(JobsIMTypeSize.Body * scale)
  .fontColor(colors.text)
  .placeholderColor(colors.placeholder)
  .backgroundColor(colors.fill)
  .border({ width: 1, color: colors.border, radius: 12 })
  .padding({ left: 14, right: 14 })
}

@Extend(TextArea) function jobsTextAreaStyle(scale: number, colors: JobsIMFieldColors) {
  .fontSize(JobsIMTypeSize.Body * scale)
  .fontColor(colors.text)
  .placeholderColor(colors.placeholder)
  .backgroundColor(colors.fill)
  .border({ width: 1, color: colors.border, radius: 12 })
  .padding(14)
}

function initialPhoneRegion(): PhoneRegion {
  try { return PhoneDirectory.initial(i18n.System.getSystemRegion()); }
  catch (_) { return PhoneDirectory.initial('CN'); }
}

@Entry
@Component
struct Index {
  @State receiptAutoEnabled:boolean=false;
  private receiptAutoIdentity?:MigrationIdentity;
  private receiptAutomatic?:ReceiptCoordinator;
  @State receiptRows:ReceiptIntent[]=[];
  @State receiptContext:string='';
  @State receiptReport:string='';
  @State receiptProfiles:string[]=[];
  @State receiptArchive:string[]=[];
  @State receiptTarget:string='';
  @State receiptNotice:string='';
  @State receiptBusy:boolean=false;
  @State receiptShown:number=20;
  private receiptLife:number=0;
  private receiptTimer:number=-1;
  private receiptService?:ReceiptService;
  @State migrationQualified:string[]=[];
  @State migrationRows: MigrationIntent[] = [];
  @State migrationHistory: string[] = [];
  @State migrationCandidates: Message[] = [];
  @State migrationSelected: string[] = [];
  @State migrationFull: boolean = false;
  @State migrationPassword: string = '';
  @State migrationOTP: string = '';
  @State migrationCode: string = '';
  @State migrationID: string = '';
  @State migrationNotice: string = '';
  @State migrationBusy: boolean = false;
  @State migrationShown: number = 20;
  private migrationLife: number = 0;
  private migrationTimer: number = -1;
  private migrationService?: MigrationService;
  private migrationIdentity?: MigrationIdentity;
  @State groupSnapshot: string = '';
  @State groupInvites: string[] = [];
  @State groupRequests: string[] = [];
  @State groupOperations: GroupIntent[] = [];
  @State groupMembersNext: string = '';
  @State groupInvitesNext: string = '';
  @State groupRequestsNext: string = '';
  @State groupControlId: string = '';
  @State groupBusy: boolean = false;
  @State groupNotice: string = '';
  @State groupCode: string = '';
  @State groupOTP: string = '';
  @State groupMuteAll: boolean = false;
  @State groupSlow: string = '0';
  @State groupCapacity: string = '200';
  @State groupUses: string = '1';
  @State groupApproval: boolean = true;
  @State groupShown: number = 20;
  private groupLife: number = 0;
  private groupService?: GroupTools;
  @State deletionRows: DeletionIntent[] = [];
  @State deletionPassword: string = '';
  @State deletionRecovery: string = '';
  @State deletionOTP: string = '';
  @State deletionBusy: boolean = false;
  @State deletionNotice: string = '';
  @State deletionShown: number = 20;
  private deletionLife: number = 0;
  @State passwordRows: PasswordIntent[] = [];
  @State passwordNew: string = '';
  @State passwordConfirm: string = '';
  @State passwordOTP: string = '';
  @State passwordBusy: boolean = false;
  @State passwordNotice: string = '';
  @State passwordShown: number = 20;
  private passwordLife: number = 0;
  @StorageLink('JobsIM.foreground') @Watch('abilityVisibilityChanged') appVisible: boolean = true;
  @State syncRestricted: boolean = false;
  @State localEntries: boolean = false;
  @State selfSupported: boolean = false;
  @State selfAll: boolean = false;
  @State selfViews: Record<string, SelfView> = {};
  @State selfDraft: SelfDraft | undefined = undefined;
  @State selfRead: SelfRead | undefined = undefined;
  @State selfView: SelfView | undefined = undefined;
  @State selfOperations: SelfOperationItem[] = [];
  @State selfDraftEntries: SelfDraftItem[] = [];
  @State cloudFont: string = 'standard';
  @State @Watch('exportPageChanged') page: string = 'chats';
  @State exportRows: ExportIntent[] = [];
  @State exportViews: Record<string, ExportView> = {};
  @State exportSupported: boolean = false;
  @State exportBusy: boolean = false;
  @State exportDownloading: boolean = false;
  @State exportNotice: string = '';
  @State exportVisibleCount: number = 20;
  private exportService?: ExportService;
  private exportFiles?: ExportFiles;
  private exportLife: number = 0;
  private exportTransfer: number = 0;
  @State language: string = 'zh-Hans';
  @State theme: string = 'system';
  @State fontScale: number = 1;
  @StorageProp('JobsIM.hostDark') hostDark: boolean = false;
  private get dark(): boolean {
    return Rules.darkTheme(this.theme, this.hostDark);
  }
  @State base: string = 'https://localhost:9443';
  @State connectionAddress: string = '';
  @State recentServerAddresses: string[] = [];
  private frontendBuild?: FrontendBuildReceipt;
  private connectionAddressEdited: boolean = false;
  private connectionFormVersion: number = 0;
  @State importingConnectionAddress: boolean = false;
  @State connectionAddressImportError: boolean = false;
  @State expectedId: string = '';
  @State caPem: string = '';
  @State caFingerprint: string = '';
  private caPath: string = '';
  @State deploymentId: string = '';
  @State restoreEpoch: string = '1';
  @State profile: string = '';
  @State token: string = '';
  @State userId: string = '';
  @State deviceId: string = '';
  @State me: User | undefined = undefined;
  @State deviceSessions: DeviceSession[] = [];
  @State reports: Report[] = [];
  @State reportType: string = 'message';
  @State reportTarget: string = '';
  @State reportReason: string = '';
  @State avatarPending: boolean = false;
  @State avatarUploading: boolean = false;
  private avatarTransfer?: AvatarTransfer;
  private cancellingAvatars: Set<string> = new Set();
  @State avatarPath: string = '';
  private secure: SecureSession = new SecureSession();
  private sessionAlias: string = '';
  private sourceContextId: string = '';
  private auth?: AuthCoordinator;
  private authIdentity: string = '';
  private authOwner: string = '';
  private ownAvatarRef: string = '';
  @State mode: string = 'login';
  @State username: string = '';
  @State password: string = '';
  @State confirmRegistration: string = '';
  @State firstError: boolean = false;
  @State confirmError: boolean = false;
  @State registrationMinimum: number = 15;
  @State mailEnabled: boolean = false;
  @State mailDelivery: boolean = false;
  @State phoneDelivery: boolean = false;
  @State contactKind: string = 'email';
  @State private phoneRegion: PhoneRegion = initialPhoneRegion();
  @State private regionPicker: boolean = false;
  @State private regionQuery: string = '';
  private regionLanguage: string = '';
  private regionNames: Map<string, string> = new Map<string, string>();
  private regionScroller: Scroller = new Scroller();
  @State contactPrefix: string = '';
  @State contactDomain: string = '';
  @State contactChallenge: string = '';
  @State contactCode: string = '';
  @State contactStatus: string = '';
  @State smsEnabled: boolean = false;
  @State simulatedSMS: boolean = false;
  private smsRecovery: boolean = false;
  @State captchaEnabled: boolean = false;
  @State captchaCode: string = '';
  @State captchaId: string = '';
  @State captchaImage: string = '';
  @State identityLayer: string = '';
  @State remaining: number = 0;
  @State showBindingHelp: boolean = false;
  @State recoveryHints: string[] = [];
  @State recoveryHint: string = '';
  @State recoveryProof: string = '';
  @State resetPassword: string = '';
  @State resetRepeat: string = '';
  @State guestReady: boolean = false;
  @State guestInput: string = '';
  @State guestItems: GuestBubble[] = [];
  private visitor?: Api;
  private guestPending: string = '';
  private guestSequence: number = 0;
  private guestTimer: number = -1;
  private guestScroller: Scroller = new Scroller();
  private countdownTimer: number = -1;
  private contactDeadlines: Map<string,number> = new Map();
  @State editingValue: string = '';
  @State contactEntries: DisplayContact[] = [];
  private contactRevision: number = 0;
  @State code: string = '';
  @State authNotice: string = '';
  @State addAccountFamily: string = '';
  @State accountSheetOpen: boolean = false;
  private accountConfirmationOpen: boolean = false;
  private accountScroller: ListScroller = new ListScroller();
  @State savedAccounts: User[] = [];
  @State infoKey: string = '';
  @State infoSource: string = 'raw';
  @State offline: boolean = false;
  @State connectionFailed: boolean = false;
  @State busy: boolean = false;
  @State conversations: Conversation[] = [];
  @State people: User[] = [];
  @State contactPresence: Record<string, boolean> = {};
  @State contactAvatars: Record<string, image.PixelMap> = {};
  @State requests: ContactRequest[] = [];
  private contactDirectoryRead?: Promise<void>;
  private contactDirectoryScope: string = '';
  private contactDirectoryGeneration: number = 0;
  @State verificationPerson: User | undefined = undefined;
  @State verificationRequest: ContactRequest | undefined = undefined;
  @State verificationItems: JobsGridMedia[] = [];
  @State verificationText: string = '';
  @State verificationSources: boolean = false;
  @State verificationPreviewIndex: number = -1;
  @State verificationQueued: boolean = false;
  @State verificationNotice: string = '';
  @State verificationDragging: boolean = false;
  private verificationFiles: string[] = [];
  private verificationActive: Set<string> = new Set();
  private verificationGeneration: number = 0;
  @State results: User[] = [];
  @State blockedIds: string[] = [];
  @State managedPeer: string = '';
  @State members: GroupMember[] = [];
  @State groupTitle: string = '';
  @State groupNewMember: string = '';
  @State groupNewOwner: string = '';
  @State @Watch('refreshFavoriteState') rows: Message[] = [];
  @State private favoriteIDs: Set<string> = new Set<string>();
  @State editingConversations: boolean = false;
  @State selectedConversations: string[] = [];
  private visibleOutgoing: Set<string> = new Set();
  @State emojiTab: string = '';
  @State chatTools: boolean = false;
  private chatTimelineScroller: Scroller = new Scroller();
  private followChatTail: boolean = true;
  private chatTailTimer: number = -1;
  @State videoCall: VideoCallBridge | undefined = undefined;
  @State videoCallsSupported: boolean = false;
  private videoPollAt: number = 0;
  private videoPollBusy: boolean = false;
  private openedIncomingCall: string = '';
  @State recentEmoji: string[] = [];
  @State peerReadIDs: string[] = [];
  @State recallTarget: Message | undefined = undefined;
  @State recallSeconds: number = 0;
  @State avatarExpanded: boolean = false;
  @State avatarHistoryPaths: string[] = [];
  @State addressDraft: string = '';
  @State signatureDraft: string = '';
  @State locatingAddress: boolean = false;
  @State profileCodeImage: image.PixelMap | undefined = undefined;
  @State profileCodeLink: string = '';
  private profileCodeExpiry: number = 0;
  private profileCodeTimer: number = -1;
  private profileCodeLoading: boolean = false;
  private profileCodeSaving: boolean = false;
  private scanInProgress: boolean = false;
  private addressLookup: number = 0;
  private avatarHistoryRequest: number = 0;
  @State voiceMode: boolean = false;
  @State voiceSeconds: number = -1;
  @State voiceSamples: number[] = [];
  @State audioDurations: Record<string, number> = {};
  private audioDurationLoading: Set<string> = new Set<string>();
  private audioDurationScope: number = 0;
  private voiceSession?: VoiceHold;
  private voiceStartedAt: number = 0;
  private voiceTimer: number = -1;
  private voiceMeterBusy: boolean = false;
  private recallTimer: number = -1;
  private peerReceiptsSupported: boolean = false;
  private readonly emojiChoices: string[] = ['😀', '😂', '🥰', '😎', '😊', '🤔', '😭', '😴', '😅',
    '🤩', '😮', '😡', '👍', '👏', '🙏', '👋', '❤️', '💚', '✨', '🎉', '🤝', '💪', '🔥', '🌙'];
  @State lookupKind: string = 'favorites';
  @State lookupRows: Message[] = [];
  @State lookupQuery: string = '';
  @State lookupSubmitted: string = '';
  @State lookupCursor: string = '';
  @State lookupMore: boolean = false;
  @State lookupFocusId: string = '';
  private lookupScope: string = '';
  @State conversation: Conversation | undefined = undefined;
  @State draft: string = '';
  @State mentionedUserIds: string[] = [];
  @State mentionAll: boolean = false;
  @State mentionsSupported: boolean = false;
  private sendAdmissionSupported: boolean = false;
  @State announcementsSupported: boolean = false;
  @State roleAdmissionSupported: boolean = false;
  @State forwardingSupported: boolean = false;
  @State forwardSource: Message | undefined = undefined;
  @State mentionUnread: Record<string, number> = {};
  @State announcement: Announcement | undefined = undefined;
  @State announcementCandidate: Message | undefined = undefined;
  @State announcementExpiry: string = 'never';
  @State announcementPending: boolean = false;
  @State announcementRejected: boolean = false;
  @State query: string = '';
  @State replyId: string = '';
  @State editId: string = '';
  @State editVersion: string = '';
  @State newTitle: string = '';
  @State memberIds: string = '';
  @State newGroup: boolean = true;
  @State codes: string[] = [];
  @State messageBadge: number = 0;
  @State private displayedUnread: Record<string, number> = {};
  @State private dismissedManual: Record<string, string> = {};
  @State messageMenuOpen: boolean = false;
  @State private suspendedChats: string[] = [];
  @State private suspendedMenuOpen: boolean = false;
  @State private dockLeft: boolean = false;
  @State private dockRatio: number = 1;
  @State private screenWidth: number = 0;
  @State private screenHeight: number = 0;
  @State private draggingDock: boolean = false;
  @State private dockDragX: number = 0;
  @State private dockDragY: number = 0;
  private dockMoved: boolean = false;
  @State private chatOffset: number = 0;
  @State private collapsingChat: boolean = false;
  private dragFromEdge: boolean = false;
  private chatWidth: number = 0;
  private chatHeight: number = 0;
  private suspensionGeneration: number = 0;
  private shake: ChatShake = new ChatShake();
  private listeningForShake: boolean = false;
  @State sendingText: boolean = false;
  @State sendingMessageIDs: string[] = [];
  @State starredContactIds: string[] = [];
  @State starredContactsExpanded: boolean = true;
  private starredContactRevision: number = 0;
  @State chatVideoMarks: ChatVideoMark[] = [];
  @State chatVideoActiveId: string = '';
  @State chatVideoProgress: number = 0;
  @State chatVideoPaused: boolean = false;
  @State chatVideoFrames: Record<string, string> = {};
  private chatVideoUpload?: ChatVideoUpload;
  private chatVideoSelecting: boolean = false;
  private chatVideoFrameLoading: Set<string> = new Set<string>();
  private chatVideoScope: number = 0;

  private badgeGeneration: number = 0;
  @State unread: Record<string, number> = {};
  @State historyMore: boolean = false;
  @State notificationsEnabled: boolean = false;
  private pollTimer: number = -1;
  private liveSync?: LiveSync;
  private liveOwner: string = '';
  private liveToken: string = '';
  private liveEligible: boolean = false;
  private liveFailures: number = 0;
  private liveRetryAt: number = 0;
  private syncPollAt: number = 0;
  private presenceTimer: number = -1;
  private presenceRevision: number = 0;
  private presenceKey: string = '';
  private presenceWrite: Promise<void> = Promise.resolve();
  private contactAvatarRefs: Map<string, string> = new Map();
  private foregroundVisible: boolean = true;
  private draftTail: Promise<void> = Promise.resolve();
  private draftRevision: number = 0;
  private cloudReplyVersion: string = '';
  private observedVisible: Map<string, string> = new Map();
  private selfService?: SelfState;
  private selfKey: string = '';
  private cloudFontKey: string = '';
  private chatKeys?: ChatEncryption;
  @State keyDevices: DeviceKey[] = [];
  @State roomDevices: DeviceKey[] = [];
  @State localKid: string = '';
  @State verifiedRoom: string = '';
  @State showKeys: boolean = false;

  private secureChat(): ChatEncryption {
    if (!this.userId || !this.deploymentId) { throw new Error('E2EE_OWNER'); }
    const scope = JSON.stringify(['JIM1', this.base, this.profile, this.deploymentId, this.userId]);
    if (!this.chatKeys || this.chatKeys.scope !== scope) {
      this.chatKeys = new ChatEncryption(scope, this.userId, this.store);
    }
    return this.chatKeys;
  }
  private async refreshKeys(room?: Conversation): Promise<void> {
    const key = this.secureChat();
    const api = this.api();
    const self = await key.register(api);
    const own = await key.devices(api);
    if (key !== this.chatKeys) { return; }
    this.localKid = self.kid;
    this.keyDevices = own;
    this.roomDevices = [];
    this.verifiedRoom = '';
    this.showKeys = true;
    if (room && self.status === 'active') {
      const devices = await key.directory(api,room);
      if (key === this.chatKeys && this.conversation?.id === room.id) {
        this.roomDevices = devices;
        this.verifiedRoom = room.id;
      }
    }
  }
  private changeKey(device: DeviceKey, action: string, room?: Conversation): void {
    const key = this.secureChat();
    const api = this.api();
    AlertDialog.show({ title: KeyWords.get(this.language, action === 'approve' ? 1 : 2), message: KeyWords.get(this.language, 3)+'\n'+device.kid,
      primaryButton: {value:this.t('cancel'),action:()=>{}},
      secondaryButton:{value:this.g('confirm'),action:()=>this.run(async()=>{
        if (key !== this.chatKeys) { return; }
        await key.authorize(api,device,action);
        if (key === this.chatKeys) { await this.refreshKeys(room); }
      })} });
  }
  @Builder private encryptionPanel(room?: Conversation) {
    Column({space: 8}) {
      Button('🔒 '+KeyWords.get(this.language,0)).type(ButtonType.Normal).height(44)
        .width('100%').borderRadius(12).backgroundColor(this.panel()).fontColor(this.accentText())
        .enabled(!this.busy).onClick(()=>{
          if (this.showKeys) { this.showKeys=false; }
          else { this.run(async()=>this.refreshKeys(room)); }
        })
      if (this.showKeys) {
        Text(KeyWords.get(this.language,3)).fontColor(this.foreground())
        ForEach(this.keyDevices, (device:DeviceKey)=>{
          Text((device.kid === this.localKid ? '📱 ' : '')+KeyWords.get(this.language,device.status==='active'?6:device.status==='pending'?7:8)+' · '+device.kid)
            .copyOption(CopyOptions.LocalDevice).fontColor(this.foreground()).fontSize(13)
          if (device.kid !== this.localKid && device.status !== 'revoked') {
            Row({space:10}) {
              if (device.status==='pending') {
                Button(KeyWords.get(this.language,1)).onClick(()=>this.changeKey(device,'approve',room))
              }
              Button(KeyWords.get(this.language,2)).onClick(()=>this.changeKey(device,'revoke',room))
            }
          }
        },(device:DeviceKey)=>device.kid+device.status)
        if (room && room.id===this.verifiedRoom && this.roomDevices.length>0) {
          ForEach(this.roomDevices,(device:DeviceKey)=>{
            Text(device.userId+' · '+device.kid).fontColor(this.foreground()).fontSize(13).copyOption(CopyOptions.LocalDevice)
          },(device:DeviceKey)=>device.kid)
          Button(KeyWords.get(this.language,4)).onClick(()=>this.run(async()=>{
            if (room && room.id===this.verifiedRoom && this.roomDevices.length>0) {
              await this.secureChat().pin(room,this.roomDevices,true);
              this.showKeys=false;
            }
          }))
        }
      }
    }.width('100%')
  }
  private async chatRows(rows: Message[]): Promise<Message[]> {
    const scope=this.namespace();
    const key=this.secureChat();
    const api=this.api();
    const result: Message[]=[];
    for (const raw of rows) {
      if (scope!==this.namespace()) { return []; }
      const row=JSON.parse(JSON.stringify(raw)) as Message;
      if (!row.deleted && !row.contentUnavailable && row.text) {
        if (row.text.startsWith('JIM1.')) {
          try {
            const plain=await key.open(api,row);
            const attachment=ChatEncryption.attachment(plain);
            row.text=attachment ? '📎 '+attachment.name+' '+attachment.caption : plain;
            row.encryptedAttachment = attachment !== undefined;
          } catch (_) { row.text='🔒 '+this.t('contentUnavailable'); }
        } else if (!row.clientMsgId.startsWith('jobsim-call:')) {
          row.text=KeyWords.get(this.language,5)+' · '+row.text;
        }
      }
      result.push(row);
    }
    return scope===this.namespace()?result:[];
  }
  private async saveEncryptedFile(row:Message):Promise<void> {
    const scope=this.namespace();
    const current = ():boolean=>scope===this.namespace() && this.conversation?.id===row.conversationId;
    const original = (await this.store.list(scope,row.conversationId,false)).find((m:Message)=>m.id===row.id && !m.deleted && !m.contentUnavailable);
    if (!original || !current()) { return; }
    const item=ChatEncryption.attachment(await this.secureChat().open(this.api(),original));
    if (!item || !current()) { return; }
    const options=new picker.DocumentSaveOptions();
    options.newFileNames=['JobsIM-'+util.generateRandomUUID(true)+'.bin'];
    const uris=await new picker.DocumentViewPicker(getContext(this) as common.UIAbilityContext).save(options);
    if (!uris.length || !current()) { return; }
    const data=new util.Base64Helper().decodeSync(item.data.replace(/-/g,'+').replace(/_/g,'/')+'='.repeat((4-item.data.length%4)%4));
    const dest=fs.openSync(uris[0],fs.OpenMode.WRITE_ONLY|fs.OpenMode.TRUNC);
    try {
      if (fs.writeSync(dest.fd,data.buffer)!==data.length) { throw new Error('E2EE_FILE_SAVE'); }
    } finally { fs.closeSync(dest); }
  }

  private registeredKeys?: ChatEncryption;
  private store: LocalStore = new LocalStore();
  private syncData: SyncStore = new SyncStore(this.store, NativeServices.syncCodec(), () => util.generateRandomUUID(true));
  private synchronizer?: SyncEngine;
  private syncKey: string = '';
  private syncLife: number = 0;
  private forwardViews: Map<string, Message> = new Map();
  private prefs?: preferences.Preferences;

  aboutToAppear(): void {
    this.run(async () => {
      const context = getContext(this) as common.UIAbilityContext;
      await this.store.open(context);
      ExportFiles.cleanup(context);
      await this.syncData.open(); await this.drainSyncCleanup();
      this.prefs = await preferences.getPreferences(context, { name: 'JobsIM.settings' });
      const preferredLanguage = await this.prefs.get('language', 'zh-Hans') as string;
      this.language = Strings.languages.includes(preferredLanguage) ? preferredLanguage : 'zh-Hans';
      this.base = await this.prefs.get('base', this.base) as string;
      this.deploymentId = await this.prefs.get('deploymentId', '') as string;
      this.restoreEpoch = await this.prefs.get('restoreEpoch', '1') as string;
      this.caPath = await this.prefs.get('caPath', '') as string;
      this.caFingerprint = await this.prefs.get('caFingerprint', '') as string;
      this.expectedId = this.deploymentId;
      try {
        const content = context.resourceManager.getRawFileContentSync('jobsim-frontend-build.json');
        this.frontendBuild = JSON.parse(util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(content)) as FrontendBuildReceipt;
      } catch (_) {
        // Standalone packages can omit the deployment receipt.
      }
      this.recentServerAddresses = this.loadServerAddresses(await this.prefs.get('serverAddressHistory', '[]') as string);
      if (!this.connectionAddressEdited) { this.fillConnectionDraft(); }
      this.profile = await this.prefs.get('profile', '') as string;
      if (this.profile.length === 0) { this.profile = util.generateRandomUUID(true); }
      const preferredTheme = await this.prefs.get('theme', 'system') as string;
      this.fontScale = Number(await this.prefs.get('fontScale', '1'));
      this.notificationsEnabled = await this.prefs.get('notifications', false) as boolean;
      this.applyTheme(preferredTheme);
      await this.restoreSession();
      this.startPolling();
    });
  }
  private updateGuestVisibility(): void {
    if (this.guestTimer >= 0) { clearTimeout(this.guestTimer); this.guestTimer = -1; }
    this.guestSequence++;
    if (this.visitor && this.guestReady && this.isPresenceVisible()) { this.readSupport(this.visitor); }
  }
  onPageShow(): void {
    this.foregroundVisible = true;
    this.updateGuestVisibility();
    this.startPolling(); if(this.page==='migration'){this.openMigration(false);} if(this.page==='receipts'){this.openReceipt();} }
  onPageHide(): void {
    this.foregroundVisible = false;
    this.updateGuestVisibility();
    this.resetChatPanels(); this.cancelAddressLookup(); this.closeAvatarHistory(); this.receiptAutomatic?.stop(); this.closeReceipt(); this.closeMigration(); this.closeGroupTools(); this.closeDeletion(); this.clearPasswordInput(); this.passwordLife++; this.passwordBusy = false; this.foregroundVisible = false; this.closeExport(); this.stopSync(); this.stopPolling(); }
  aboutToDisappear(): void { this.closeIdentity(); if (this.countdownTimer >= 0) { clearTimeout(this.countdownTimer); } this.foregroundVisible = false; this.clearContactVerification(); this.clearContactAvatars(); this.resetChatPanels(); this.cancelAddressLookup(); this.closeAvatarHistory(); this.clearProfileCode(); this.receiptAutomatic?.stop(); this.closeReceipt(); this.closeMigration(); this.closeGroupTools(); this.closeDeletion(); this.clearPasswordInput(); this.passwordLife++; this.passwordBusy = false; this.closeExport(); this.stopSync(); this.stopPolling(); }
  private abilityVisibilityChanged(): void { this.updateGuestVisibility(); if (!this.appVisible) { this.resetChatPanels(); this.receiptAutomatic?.stop(); this.closeReceipt(); this.closeMigration(); this.closeGroupTools(); this.closeDeletion(); this.clearPasswordInput(); this.passwordLife++; this.passwordBusy = false; this.stopSync(); this.stopPolling(); } else if (this.foregroundVisible) { this.startPolling(); if(this.page==='migration'){this.openMigration(false);} if(this.page==='receipts'){this.openReceipt();} } }
  private stopSync(): void { this.syncLife++; this.synchronizer?.cancel(); this.synchronizer = undefined; this.syncKey = ''; }
  private startPolling(): void {
    this.updateShakeListener();
    this.startPresence();
    if (this.pollTimer >= 0) { return; }
    this.syncPollAt = 0;
    this.pollTimer = setInterval(() => this.tickSync(), 500);
    this.tickSync();
  }
  private syncPollEnabled(): boolean {
    return this.foregroundVisible && this.appVisible && this.token.length > 0 &&
      !['exports', 'password', 'deletion', 'groupTools', 'migration', 'receipts'].includes(this.page) &&
      !this.passwordPaused() && !this.deletionPaused();
  }
  private liveBinding(): string {
    const owner = this.auth?.stamp() ?? '';
    if (!owner || !this.auth?.currentFamily() || !this.syncPollEnabled() || !this.liveEligible || this.syncRestricted) { return ''; }
    return this.base + '|' + owner;
  }
  private closeLiveSync(): void {
    this.liveSync?.close();
    this.liveSync = undefined;
  }
  private tickSync(): void {
    const now = Date.now();
    this.pollVideoCall(now);
    const owner = this.liveBinding();
    if (this.liveOwner !== owner || (owner && this.liveToken !== this.token)) {
      this.closeLiveSync();
      this.liveOwner = owner;
      this.liveToken = owner ? this.token : '';
      this.liveFailures = 0;
      this.liveRetryAt = 0;
      this.syncPollAt = 0;
    }
    if (owner && !this.liveSync && now >= this.liveRetryAt) {
      const socket = new LiveSync();
      const token = this.token;
      this.liveSync = socket;
      const current = (): boolean => this.liveSync === socket && owner === this.liveBinding() && token === this.token;
      socket.open(this.base, token, this.caPath, current, () => {
        if (!current()) { return; }
        this.liveFailures = 0;
        this.syncPollAt = 0;
        this.pullSync(Date.now());
      }, () => {
        if (!current()) { return; }
        this.liveSync = undefined;
        const cap = Math.min(30000, 1000 * Math.pow(2, Math.min(5, this.liveFailures++)));
        this.liveRetryAt = Date.now() + 500 + Math.floor(Math.random() * (cap - 499));
        this.syncPollAt = 0;
      });
    }
    this.pullSync(now);
  }
  private pullSync(now: number): void {
    if (!this.syncPollEnabled() || this.addAccountFamily || this.accountSheetOpen ||
      this.accountConfirmationOpen || this.busy || now < this.syncPollAt) { return; }
    this.syncPollAt = now + (this.liveSync?.connected ? 30000 : 3000);
    this.run(async () => this.reload());
  }
  private stopPolling(): void {
    this.stopShakeListener();
    this.resetChatDrag();
    this.closeVideoCall();
    this.stopPresence(true);
    this.closeLiveSync();
    this.liveOwner = '';
    this.liveToken = '';
    if (this.pollTimer >= 0) { clearInterval(this.pollTimer); this.pollTimer = -1; }
  }
  private presenceIdentity(): string {
    if (!this.token || !this.userId) { return ''; }
    return this.namespace() + '|' + (this.auth?.currentFamily() ?? '');
  }
  private isPresenceVisible(): boolean { return this.foregroundVisible && this.appVisible; }
  private sendPresence(owner: string, online: boolean): Promise<void> {
    const next = this.presenceWrite.then(async () => {
      if (owner !== this.presenceIdentity() || this.isPresenceVisible() !== online) { return; }
      const update: PresenceUpdate = { online: online };
      await this.api().request<Object>('/me/presence', 'PATCH', JSON.stringify(update));
    });
    this.presenceWrite = next.catch((_failure: Error) => {});
    return this.presenceWrite;
  }
  private stopPresence(reportOffline: boolean): void {
    const owner = this.presenceIdentity();
    if (this.presenceTimer >= 0) {
      clearInterval(this.presenceTimer);
      this.presenceTimer = -1;
      if (reportOffline && owner) { this.sendPresence(owner, false); }
    }
    this.presenceRevision++;
    this.presenceKey = '';
    this.contactPresence = {};
  }
  private startPresence(): void {
    const owner = this.presenceIdentity();
    if (!owner || !this.isPresenceVisible()) { return; }
    const targets = Array.from(new Set([this.userId].concat(this.people.map((person: User) => person.id)))).sort();
    const key = owner + '|' + targets.join(',');
    if (this.presenceTimer >= 0 && this.presenceKey === key) { return; }
    if (this.presenceTimer >= 0) { clearInterval(this.presenceTimer); }
    this.contactPresence = {};
    this.presenceKey = key;
    const revision = ++this.presenceRevision;
    const tick = (): void => { this.refreshPresence(owner, targets, revision); };
    tick();
    this.presenceTimer = setInterval(tick, 30000);
  }
  private async refreshPresence(owner: string, targets: string[], revision: number): Promise<void> {
    const current = (): boolean => this.isPresenceVisible() && this.presenceIdentity() === owner && this.presenceRevision === revision;
    if (!current()) { return; }
    await this.sendPresence(owner, true);
    const values: Record<string, boolean> = {};
    try {
      for (let offset = 0; offset < targets.length; offset += 100) {
        if (!current()) { return; }
        const batch = targets.slice(offset, offset + 100);
        const lookup: PresenceLookup = { userIds: batch };
        const response = await this.api().request<PresenceResponse>('/contacts/presence', 'POST', JSON.stringify(lookup));
        for (const item of response.items) {
          if (batch.includes(item.userId) && typeof item.online === 'boolean') { values[item.userId] = item.online; }
        }
      }
      if (current()) { this.contactPresence = values; }
    } catch (_) {
      if (current()) { this.contactPresence = {}; }
    }
  }
  private chatPeerPresence(): boolean | undefined {
    const conversation = this.conversation;
    if (conversation?.kind !== 'direct' || !Rules.writable(conversation)) { return undefined; }
    const peer = conversation.memberIds.find((id: string) => id !== this.userId);
    return peer ? this.contactPresence[peer] : undefined;
  }
  private presenceColor(online: boolean): string {
    if (!online) { return this.secondaryText(); }
    return this.dark ? '#4DE691' : '#1B7745';
  }
  private clearContactAvatars(): void {
    for (const key of Object.keys(this.contactAvatars)) {
      this.contactAvatars[key].release().catch((_failure: Error) => {});
    }
    this.contactAvatars = {};
    this.contactAvatarRefs.clear();
  }
  private reconcileContactAvatars(people: User[]): void {
    const assets: Record<string, image.PixelMap> = {};
    let stale = false;
    for (const id of Array.from(this.contactAvatarRefs.keys())) {
      const person = people.find((user: User) => user.id === id);
      const cached = this.contactAvatars[id];
      if (person?.avatarThumbnailURL === this.contactAvatarRefs.get(id)) {
        if (cached) { assets[id] = cached; }
      } else {
        this.contactAvatarRefs.delete(id);
        if (cached) { cached.release().catch((_failure: Error) => {}); stale = true; }
      }
    }
    if (stale) { this.contactAvatars = assets; }
  }
  private async loadContactAvatar(person: User): Promise<void> {
    const owner = this.presenceIdentity();
    const ref = person.avatarThumbnailURL ?? '';
    if (!owner || !/^\/api\/avatars\/[a-zA-Z0-9_-]+$/.test(ref) || this.contactAvatarRefs.has(person.id)) { return; }
    this.contactAvatarRefs.set(person.id, ref);
    const current = (): boolean => owner === this.presenceIdentity() && this.contactAvatarRefs.get(person.id) === ref;
    try {
      const result = await this.api().download(ref.substring(4));
      if (!current()) { return; }
      const source = image.createImageSource(result.data);
      let avatar: image.PixelMap;
      try { avatar = await source.createPixelMap({ desiredSize: { width: 144, height: 144 } }); }
      finally { await source.release().catch((_failure: Error) => {}); }
      if (!current()) { await avatar.release(); return; }
      const assets: Record<string, image.PixelMap> = {};
      for (const id of Object.keys(this.contactAvatars)) { assets[id] = this.contactAvatars[id]; }
      assets[person.id] = avatar;
      this.contactAvatars = assets;
    } catch (_) {
      if (current()) { this.contactAvatarRefs.delete(person.id); }
    }
  }
  private persistDraft(): void {
    if (!this.conversation) { return; }
    this.draftRevision++;
    const namespace = this.namespace();
    const key = 'draft:' + this.conversation.id;
    const payload = JSON.stringify({ text: this.draft, replyId: this.replyId, editId: this.editId, editVersion: this.editVersion, mentionedUserIds: this.mentionedUserIds.slice(), mentionAll: this.mentionAll });
    this.draftTail = this.draftTail.then(async () => { await this.store.setValue(namespace, key, payload); }).catch((error: Error) => { this.setInfo(error.message, 'raw'); });
  }
  private updateDraft(value: string): void {
    this.draft = value;
    if (value.trim().length > 0) { this.setChatTools(false); }
    this.persistDraft();
  }
  onBackPress(): boolean {
    if (this.regionPicker) { this.regionPicker = false; return true; }
    if (this.identityLayer) {
      if (!this.busy && this.identityLayer !== 'offer') { this.closeIdentity(); }
      return true;
    }
    if (this.suspendedMenuOpen) { this.suspendedMenuOpen = false; return true; }
    if (this.page === 'connect' && this.addAccountFamily) { this.page = 'auth'; return true; }
    if (this.page === 'auth' && this.addAccountFamily) {
      if (this.mode === 'login') {
        this.returnToAccount();
      } else if (!this.busy) {
        this.mode = 'login';
        this.code = '';
        this.authNotice = '';
      }
      return true;
    }
    if (this.verificationPreviewIndex >= 0) { this.verificationPreviewIndex = -1; return true; }
    if (this.exitContactVerification()) { return true; }
    if (this.videoCall) { this.closeVideoCall(); return true; }
    if (this.chatTools) { this.chatTools = false; return true; }
    if (this.recallTarget) { this.closeRecall(); return true; }
    if (this.editingConversations) { this.exitConversationEdit(); return true; }
    if (this.emojiTab) { this.emojiTab = ''; return true; }
    if (this.messageMenuOpen) { this.messageMenuOpen = false; return true; }
    if (this.page === 'friends' || this.page === 'requests') { this.page = 'contacts'; return true; }
    if (this.page === 'profile' || this.page === 'profileQR') { this.page = 'settings'; return true; }
    if (this.page === 'exports') { this.page = 'settings'; return true; }
    if (this.page === 'mentions' || this.page === 'announcement' || this.page === 'forward' || this.page === 'self') { this.page = 'chats'; return true; }
    if (this.conversation) { this.leaveChat(); return true; }
    if (this.page !== 'chats') { this.page = 'chats'; return true; }
    return false;
  }
  private receiptAutomaticCurrent():boolean{const i=this.receiptAutoIdentity;return Boolean(i)&&this.receiptAutoEnabled&&this.foregroundVisible&&this.appVisible&&this.token.length>0&&this.namespace()===i?.namespace&&(this.auth?.currentFamily()??'')===i?.family&&this.deviceId===i?.device&&this.restoreEpoch===i?.epoch&&!['receipts','migration','password','deletion','groupTools','exports'].includes(this.page)&&!this.passwordPaused()&&!this.deletionPaused();}
  private receiptAutomaticFor(i:MigrationIdentity):boolean{return this.receiptAutoEnabled&&Boolean(this.receiptAutoIdentity)&&MigrationStore.samePrincipal(this.receiptAutoIdentity as MigrationIdentity,i);}
  private setReceiptAutomatic(enabled:boolean):void{const service=this.receiptService;if(!enabled){this.receiptAutoEnabled=false;this.receiptAutoIdentity=undefined;this.receiptAutomatic?.stop();this.receiptAutomatic=undefined;return;}if(!service||!this.receiptQualified()){return;}const i=service.principal();if(this.namespace()!==i.namespace||(this.auth?.currentFamily()??'')!==i.family){return;}this.receiptAutomatic?.stop();this.receiptAutomatic=undefined;this.receiptAutoIdentity=i;this.receiptAutoEnabled=true;}
  private async backgroundReceiptService(owned:()=>boolean):Promise<ReceiptService>{
    const original=this.receiptAutoIdentity;if(!original||!owned()||!this.receiptAutomaticCurrent()){MigrationRules.fail('RECEIPT_NOT_ENABLED');}const c=await this.syncData.syncControl(this.syncIdentity());if(!c||c.physical!==original.store){MigrationRules.fail('RECEIPT_STORE_CHANGED');}const i:MigrationIdentity={profile:original.profile,deployment:original.deployment,user:original.user,device:original.device,family:original.family,epoch:original.epoch,namespace:original.namespace,store:original.store,guard:c.guard};const owner=this.authOwner;const connection=this.authConnectionIdentity();const current=():boolean=>owned()&&this.receiptAutomaticCurrent()&&this.authOwner===owner&&this.authConnectionIdentity()===connection&&Boolean(this.receiptAutoIdentity)&&MigrationStore.samePrincipal(this.receiptAutoIdentity as MigrationIdentity,i);
    const files=new ReceiptFiles(getContext(this) as common.UIAbilityContext,i,current);const store=new ReceiptStore(this.store,i,current,files,MigrationNative.codec());await store.open();if(!current()){MigrationRules.fail();}const api=this.api();const ports:ReceiptPorts={identity:i,current:current,codec:MigrationNative.codec(),uuid:()=>util.generateRandomUUID(true),store:store,request:async(path:string,method:string,body:string,physical:string)=>JSON.stringify(await api.receipt<Object>(path,method as http.RequestMethod,body,physical,current)),binary:(path:string,physical:string,limit:number)=>api.migrationBytes(path,physical,limit,current)};return new ReceiptService(ports);
  }
  private offerReceiptAutomatic(raws:string[]):void{
    if(!this.receiptAutomaticCurrent()){return;}if(!this.receiptAutomatic){const ports:ReceiptCoordinatorPorts={enabled:()=>this.receiptAutomaticCurrent(),factory:(owned:()=>boolean)=>this.backgroundReceiptService(owned),cached:async(after:string,limit:number)=>this.store.syncAccess(async(db:relationalStore.RdbStore)=>{const i=this.receiptAutoIdentity;if(!i||!this.receiptAutomaticCurrent()){MigrationRules.fail();}const rows=await db.querySql("SELECT id,payload FROM messages WHERE namespace=? AND id>? AND state NOT IN('pending','frozen') ORDER BY id LIMIT ?",[i.namespace,after,limit]);const candidates:ReceiptCandidate[]=[];let next='';try{while(rows.goToNextRow()){next=rows.getString(0);const m=SyncJSON.parse(rows.getString(1));if(m.get('deleted').value!==true&&m.get('forwarded').value!==true&&m.get('contentUnavailable').value!==true&&m.get('contentVersion').value!==null){const row:ReceiptCandidate={id:MigrationRules.id(next),version:MigrationRules.positive(m.get('contentVersion').string())};candidates.push(row);}}}finally{rows.close();}const result:ReceiptCachePage={rows:candidates,after:next};return result;})};this.receiptAutomatic=new ReceiptCoordinator(ports);}this.receiptAutomatic.offer(raws);
  }
  private r(key:string):string{return ReceiptText.text(this.language,key);}
  private closeReceipt():void{this.receiptLife++;this.receiptService?.clear();this.receiptService=undefined;this.receiptBusy=false;this.receiptArchive=[];this.receiptReport='';this.receiptTarget='';if(this.receiptTimer>=0){clearInterval(this.receiptTimer);this.receiptTimer=-1;}}
  private async openReceipt():Promise<void>{
    this.closeReceipt();this.page='receipts';this.receiptNotice='';this.receiptRows=[];this.receiptProfiles=[];this.receiptContext='';const life=this.receiptLife;
    try{if(this.busy||!this.token||!this.auth?.currentFamily()){MigrationRules.fail();}const c=await this.syncData.syncControl(this.syncIdentity());if(!c||!c.cursor||c.restriction){MigrationRules.fail();}const family=this.auth?.currentFamily()??'';const owner=this.authOwner;const connection=this.authConnectionIdentity();const i:MigrationIdentity={profile:this.profile,deployment:this.deploymentId,user:this.userId,device:this.deviceId,family:family,epoch:this.restoreEpoch,namespace:this.namespace(),store:c.physical,guard:c.guard};const current=():boolean=>this.page==='receipts'&&life===this.receiptLife&&this.foregroundVisible&&this.appVisible&&this.token.length>0&&this.namespace()===i.namespace&&(this.auth?.currentFamily()??'')===family&&this.authOwner===owner&&this.authConnectionIdentity()===connection;
      const files=new ReceiptFiles(getContext(this) as common.UIAbilityContext,i,current);const store=new ReceiptStore(this.store,i,current,files,MigrationNative.codec());await store.open();if(!current()){return;}const api=this.api();const ports:ReceiptPorts={identity:i,current:current,codec:MigrationNative.codec(),uuid:()=>util.generateRandomUUID(true),store:store,request:async(path:string,method:string,body:string,physical:string)=>JSON.stringify(await api.receipt<Object>(path,method as http.RequestMethod,body,physical,current)),binary:(path:string,physical:string,limit:number)=>api.migrationBytes(path,physical,limit,current)};const service=new ReceiptService(ports);this.receiptService=service;await service.reconcile();await this.reloadReceipt(service);if(current()){this.receiptTimer=setInterval(()=>{if(current()&&!this.receiptBusy){this.reloadReceipt(service).catch((_error:Error)=>{if(current()){this.receiptArchive=[];this.receiptNotice=this.m('error');}});}},5000);}
    }catch(_){if(life===this.receiptLife){this.receiptNotice=this.m('connect');}}
  }
  private async reloadReceipt(service:ReceiptService):Promise<void>{const context=await service.context();const rows=await service.rows();let profiles:string[]=[];let report='';try{profiles=await service.profiles();report=await service.measurement()??'';}catch(_){}const archive=await service.archive();await this.drainSyncCleanup();if(this.receiptService===service){this.receiptContext=context;this.receiptRows=rows;this.receiptProfiles=profiles;this.receiptReport=report;this.receiptArchive=archive;}}
  private receiptAction(action:(service:ReceiptService)=>Promise<void>):void{const service=this.receiptService;const life=this.receiptLife;if(!service||this.receiptBusy){return;}this.receiptBusy=true;this.receiptNotice='';action(service).then(async()=>{if(life===this.receiptLife&&service===this.receiptService){await this.reloadReceipt(service);if(!this.receiptNotice){this.receiptNotice=this.m('success');}}}).catch((_error:Error)=>{if(life===this.receiptLife){this.receiptNotice=this.m('error');}}).finally(()=>{if(life===this.receiptLife){this.receiptBusy=false;}});}
  private receiptQualified(objects:boolean=false):boolean{if(!this.receiptContext||!this.receiptReport){return false;}const c=SyncJSON.parse(this.receiptContext);const q=c.get('storage');const local=SyncJSON.parse(this.receiptReport);return q.get('qualified').value===true&&(!objects||q.get('objectQualified').value===true)&&['buildDigest','verificationDigest','storageContract'].every((key:string)=>q.get(key).value===local.get(key).value);}
  private receiptQualification():string{return this.receiptQualified(true)?'qualified_content_and_objects':this.receiptQualified()?'qualified_content':'transport';}
  private receiptTargetText(key:string):string{if(!this.receiptTarget){return '';}const value=SyncJSON.parse(this.receiptTarget).get(key);return typeof value.value==='boolean'?this.r(value.value?'recorded':'pending'):value.value===null?this.r('notComplete'):value.string();}
  private async saveReceiptOriginal(parent:string):Promise<void>{
    const original=this.receiptService?.principal();if(!original){return;}try{const context=getContext(this) as common.UIAbilityContext;const options=new picker.DocumentSaveOptions();options.newFileNames=[MigrationRules.id(parent)+'.bin'];const uris=await new picker.DocumentViewPicker(context).save(options);if(!uris.length){return;}if(uris.length!==1||!uris[0].startsWith('file://')){MigrationRules.fail();}if(!this.receiptService){await this.openReceipt();}const service=this.receiptService;if(!service||!MigrationStore.samePrincipal(original,service.principal())){MigrationRules.fail();}const bytes=await service.objectBytes(parent);try{if(service!==this.receiptService||!this.appVisible||!this.foregroundVisible){MigrationRules.fail();}const file=fs.openSync(uris[0],fs.OpenMode.WRITE_ONLY|fs.OpenMode.TRUNC);try{let offset=0;while(offset<bytes.length){if(service!==this.receiptService||!this.appVisible||!this.foregroundVisible){MigrationRules.fail();}const n=fs.writeSync(file.fd,bytes.buffer.slice(bytes.byteOffset+offset,bytes.byteOffset+bytes.length));if(n<=0){MigrationRules.fail();}offset+=n;}fs.fsyncSync(file.fd);}finally{fs.closeSync(file);}this.receiptNotice=this.m('success');}finally{bytes.fill(0);}}catch(_){this.receiptNotice=this.m('error');}
  }
  private async copyReceiptReport():Promise<void>{const report=this.receiptReport;const life=this.receiptLife;if(!report){return;}await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN,report));if(life===this.receiptLife){this.receiptNotice=this.m('copied');}}
  private m(key:string):string{return MigrationText.text(this.language,key);}
  private closeMigration():void{this.migrationLife++;this.migrationService?.clear();this.migrationService=undefined;this.migrationIdentity=undefined;this.migrationPassword='';this.migrationOTP='';this.migrationCode='';this.migrationHistory=[];this.migrationQualified=[];this.migrationBusy=false;if(this.migrationTimer>=0){clearInterval(this.migrationTimer);this.migrationTimer=-1;}}
  private async openMigration(fresh:boolean=true):Promise<void>{
    this.closeMigration();this.page='migration';if(fresh){this.migrationCandidates=this.rows.filter((row:Message)=>!row.deleted&&!row.contentUnavailable&&!row.forwardUnavailable&&!['pending','frozen'].includes(row.state??'')&&Boolean(row.contentVersion)&&['text','image','audio','video','file'].includes(row.type));this.migrationSelected=[];this.migrationRows=[];this.migrationShown=20;}
    const life=this.migrationLife;this.migrationNotice='';
    try{
      if(this.busy||!this.token||!this.auth?.currentFamily()){throw new Error('MIGRATION_STORE_NOT_READY');}
      const control=await this.syncData.syncControl(this.syncIdentity());if(!control||!control.cursor||control.restriction){throw new Error('MIGRATION_STORE_NOT_READY');}
      const family=this.auth?.currentFamily()??'';const owner=this.authOwner;const connection=this.authConnectionIdentity();
      const i:MigrationIdentity={profile:this.profile,deployment:this.deploymentId,user:this.userId,device:this.deviceId,family:family,epoch:this.restoreEpoch,namespace:this.namespace(),store:control.physical,guard:control.guard};
      const current=():boolean=>this.page==='migration'&&life===this.migrationLife&&this.foregroundVisible&&this.appVisible&&this.token.length>0&&this.namespace()===i.namespace&&(this.auth?.currentFamily()??'')===family&&this.authOwner===owner&&this.authConnectionIdentity()===connection;
      if(!current()){return;}const files=new MigrationFiles(getContext(this) as common.UIAbilityContext,i,current);const store=new MigrationStore(this.store,i,current,files);await store.open();if(!current()){return;}const api=this.api();const receiptFiles=new ReceiptFiles(getContext(this) as common.UIAbilityContext,i,current);const receiptStore=new ReceiptStore(this.store,i,current,receiptFiles,MigrationNative.codec());await receiptStore.open();
      const ports:MigrationPorts={identity:i,current:current,uuid:()=>util.generateRandomUUID(true),store:store,files:files,codec:MigrationNative.codec(),request:async(path:string,method:string,body:string,physical:string)=>JSON.stringify(await api.migration<Object>(path,method as http.RequestMethod,body,physical,current)),source:async(path:string)=>{if(!current()){MigrationRules.fail();}const raw=JSON.stringify(await api.request<Object>(path));if(!current()){MigrationRules.fail();}return raw;},binary:(path:string,physical:string,limit:number)=>api.migrationBytes(path,physical,limit,current),qualifiedSources:()=>receiptStore.migrationSources(),qualifiedSource:(raw:string)=>receiptStore.migrationSource(raw),receiptIntent:(id:string)=>receiptStore.intent(id),receiptRequest:async(path:string,method:string,body:string,physical:string)=>JSON.stringify(await api.receipt<Object>(path,method as http.RequestMethod,body,physical,current))};
      const service=new MigrationService(ports);this.migrationIdentity=i;this.migrationService=service;await service.capability();await this.reloadMigration(service);
      if(current()){this.migrationTimer=setInterval(()=>{if(!this.migrationBusy&&current()){this.reloadMigration(service).catch((_error:Error)=>{if(current()){this.migrationHistory=[];this.migrationNotice=this.m('error');}});}},5000);}
    }catch(_){if(life===this.migrationLife){this.migrationNotice=this.m('connect');}}
  }
  private async reloadMigration(service:MigrationService):Promise<void>{const rows=await service.rows();const qualified=await service.qualifiedSources();await this.drainSyncCleanup();const history=await service.history();if(this.migrationService===service){this.migrationRows=rows;this.migrationHistory=history;this.migrationQualified=qualified.filter((raw:string)=>!this.migrationCandidates.some((item:Message)=>item.id===SyncJSON.parse(raw).get('id').string()));}}
  private migrationAction(action:(service:MigrationService,password:string,otp:string,code:string)=>Promise<void>):void{
    const service=this.migrationService;const life=this.migrationLife;if(!service||this.migrationBusy){return;}const password=this.migrationPassword;const otp=this.migrationOTP;const code=this.migrationCode;this.migrationPassword='';this.migrationOTP='';this.migrationCode='';this.migrationBusy=true;this.migrationNotice='';
    action(service,password,otp,code).then(async()=>{if(life===this.migrationLife&&this.migrationService===service){await this.reloadMigration(service);if(!this.migrationNotice){this.migrationNotice=this.m('success');}}}).catch((_error:Error)=>{if(life===this.migrationLife){this.migrationNotice=this.m('error');}}).finally(()=>{if(life===this.migrationLife){this.migrationBusy=false;}});
  }
  private migrationSelection():string{const rows:Object[]=[];for(const row of this.migrationCandidates.filter((item:Message)=>this.migrationSelected.includes(item.id))){const value:Record<string,Object>={};value['id']=row.id;value['conversationId']=row.conversationId;value['contentVersion']=row.contentVersion??'';value['type']=row.type;value['objectMode']=row.type==='text'?'none':this.migrationFull&&!row.forwarded&&Boolean(row.attachmentId)?'full':'metadata_only';if(row.forwarded){value['forwarded']=true;}else if(row.attachmentId){value['attachmentId']=row.attachmentId;}rows.push(value);}for(const raw of this.migrationQualified){const m=SyncJSON.parse(raw);if(!this.migrationSelected.includes(m.get('id').string())){continue;}const value:Record<string,Object>={};const mode=m.get('type').string()==='text'?'none':this.migrationFull&&m.has('sourceObjectReceiptId')?'full':'metadata_only';for(const key of ['id','conversationId','contentVersion','type','attachmentId','sourceReceiptId','sourceObjectReceiptId']){if(m.has(key)&&(key!=='sourceObjectReceiptId'||mode==='full')){value[key]=m.get(key).value as Object;}}value['objectMode']=mode;rows.push(value);}return JSON.stringify(rows);}
  private migrationField(raw:string,key:string):string{const value=SyncJSON.parse(raw).get(key);return typeof value.value==='string'?value.string():'';}
  private migrationCanSave(raw:string):boolean{const row=SyncJSON.parse(raw);return row.get('objectMode').value==='full'&&row.get('contentUnavailable').value!==true&&!row.get('forwarded').value;}
  private async copyMigrationPair(id:string):Promise<void>{const service=this.migrationService;const life=this.migrationLife;if(!service){return;}try{const proof=service.sharePair(id);await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN,proof));if(life===this.migrationLife){this.migrationNotice=this.m('copied');}}catch(_){if(life===this.migrationLife){this.migrationNotice=this.m('error');}}}
  private async saveMigrationObject(id:string):Promise<void>{
    const original=this.migrationIdentity;if(!original){return;}const context=getContext(this) as common.UIAbilityContext;const options=new picker.DocumentSaveOptions();options.newFileNames=[MigrationRules.id(id)+'.bin'];
    try{const uris=await new picker.DocumentViewPicker(context).save(options);if(!uris.length){return;}if(uris.length!==1||!uris[0].startsWith('file://')){MigrationRules.fail();}if(!this.migrationService){await this.openMigration(false);}const service=this.migrationService;const current=this.migrationIdentity;if(!service||!current||!MigrationStore.samePrincipal(original,current)){MigrationRules.fail();}
      const info=SyncJSON.parse(await service.objectInfo(id));const namespace=info.get('namespace').string();const files=new MigrationFiles(context,{profile:current.profile,deployment:current.deployment,user:current.user,device:current.device,family:current.family,epoch:current.epoch,namespace:namespace,store:current.store,guard:current.guard},()=>this.migrationService===service&&this.foregroundVisible&&this.appVisible);const bytes=new Uint8Array(files.object(info.get('path').string()));
      try{if(await MigrationNative.codec().hash(bytes)!==info.get('sha256').string()||this.migrationService!==service){MigrationRules.fail();}const file=fs.openSync(uris[0],fs.OpenMode.WRITE_ONLY|fs.OpenMode.TRUNC);try{let offset=0;while(offset<bytes.length){if(this.migrationService!==service){MigrationRules.fail();}const n=fs.writeSync(file.fd,bytes.buffer.slice(bytes.byteOffset+offset,bytes.byteOffset+bytes.length));if(n<=0){MigrationRules.fail();}offset+=n;}fs.fsyncSync(file.fd);}finally{fs.closeSync(file);}this.migrationNotice=this.m('success');}finally{bytes.fill(0);}
    }catch(_){this.migrationNotice=this.m('error');}
  }
  private mobile(key: string): string { return MobileText.text(this.language, key); }
  private t(key: string): string { return Strings.text(this.language, key); }
  private s(key: string): string { return SelfText.text(this.language, key); }
  private e(key: string): string { return ExportText.text(this.language, key); }
  private foreground(): string { return this.dark ? '#EAF0EB' : '#18251F'; }
  private surface(): string { return this.dark ? '#121615' : '#FAF9F5'; }
  private bubble(): string { return this.dark ? '#253A31' : '#DCEDE4'; }
  private panel(): string { return this.dark ? '#1C2621' : '#FFFFFF'; }
  private secondaryText(): string { return this.dark ? '#ADBCB3' : '#536B5F'; }
  private accentText(): string { return this.dark ? '#93D9C1' : '#226852'; }
  private separator(): string { return this.dark ? '#394942' : '#DBE2DB'; }
  private fieldColors(): JobsIMFieldColors {
    return {
      text: this.foreground(),
      placeholder: this.secondaryText(),
      fill: this.panel(),
      border: this.dark ? '#64796E' : '#7B8D81'
    };
  }
  private namespace(): string { return Isolation.namespace(this.profile, this.deploymentId, this.userId, false, this.restoreEpoch, this.deviceId, this.sourceContextId); }
  private operationNamespace(): string { return Isolation.namespace(this.profile, this.deploymentId, this.userId, false, this.restoreEpoch, 'account-operations'); }
  private api(): Api { if (this.passwordPaused() || this.deletionPaused()) { throw new Error('ACCOUNT_SECURITY_RESULT_UNKNOWN'); } return new Api(this.base, this.token, this.caPath, this.auth?.hooks()); }
  private passwordChangeMinimum(): number {
    return PasswordRules.minimum(this.registrationMinimum, this.me?.admin === true);
  }
  private p(key: string): string { return PasswordText.text(this.language, key, this.passwordChangeMinimum()); }
  private clearPasswordInput(): void { this.passwordNew = ''; this.passwordConfirm = ''; this.passwordOTP = ''; }
  private passwordPaused(): boolean { const family = this.auth?.currentFamily() ?? ''; return Boolean(family) && this.passwordRows.some((row: PasswordIntent) => row.family === family && PasswordRules.blocked(row)); }
  private passwordRepository(): PasswordStore {
    const identity = this.authConnectionIdentity();
    return new PasswordStore(this.store, this.profile, () => identity === this.authConnectionIdentity(), (row: PasswordIntent) => {
      this.auth?.passwordPause(row.family, PasswordRules.blocked(row));
      const index = this.passwordRows.findIndex((item: PasswordIntent) => item.id === row.id);
      this.passwordRows = index < 0 ? [row, ...this.passwordRows] : this.passwordRows.map((item: PasswordIntent) => item.id === row.id ? row : item);
      if (this.passwordPaused()) { this.stopSync(); this.clearSyncRAM(); this.rows = []; this.conversations = []; }
    });
  }
  private async loadPasswordRows(): Promise<void> { const repository = this.passwordRepository(); await repository.open(); this.passwordRows = await repository.list(); }
  private openPassword(): void { this.clearPasswordInput(); this.passwordShown = 20; this.passwordNotice = ''; this.page = 'password'; this.run(async () => this.loadPasswordRows()); }
  private submitPassword(id: string, retry: boolean): void {
    if (this.passwordBusy) { return; }
    let proof: PasswordProof;
    try { proof = PasswordRules.normalized('', this.passwordNew, this.passwordConfirm, this.passwordOTP, this.passwordChangeMinimum()); }
    catch (_) { this.passwordNotice = this.p('invalid'); return; }
    this.clearPasswordInput(); this.passwordBusy = true; this.passwordNotice = '';
    const life = this.passwordLife; const identity = this.authConnectionIdentity(); const family = this.auth?.currentFamily() ?? ''; const authOwner = this.authOwner;
    const current = (): boolean => this.foregroundVisible && this.appVisible && this.page === 'password' && life === this.passwordLife && identity === this.authConnectionIdentity() && authOwner === this.authOwner && family === (this.auth?.currentFamily() ?? '');
    const ports: PasswordPorts = {
      administrator: this.me?.admin === true,
      profile: this.profile, origin: this.base, deployment: this.deploymentId, epoch: this.restoreEpoch, current: current,
      owner: (): PasswordOwner | undefined => {
        const pair = this.auth?.passwordOwner(); if (!pair) { return undefined; }
        return { user: pair.userId, username: pair.username, device: pair.deviceId, family: pair.familyId, namespace: Isolation.namespace(pair.profile, pair.deployment, pair.userId, false, pair.epoch, pair.deviceId, pair.sourceContextId), token: pair.token };
      },
      uuid: () => util.generateRandomUUID(true), repository: this.passwordRepository(),
      prepare: async () => { await this.api().request<AuthContext>('/auth/context'); },
      bootstrap: async () => { await this.verifySavedCA(); return new Api(this.base, '', this.caPath).request<Bootstrap>('/bootstrap'); },
      request: async (route: string, body: string, token: string) => {
        if (!current()) { throw new Error('PASSWORD_CHANGE_CONTEXT_CHANGED'); }
        return JSON.stringify(await new Api(this.base, token, this.caPath).request<Object>(route, 'POST', body));
      },
      stop: async (row: PasswordIntent) => {
        if (current() && this.auth?.currentFamily() === row.family) { await this.auth.clear(this.auth.stamp()); }
      }
    };
    const service = new PasswordChange(ports);
    service.perform(id, proof, retry).then(async () => { if (identity === this.authConnectionIdentity() && life === this.passwordLife) { await this.loadPasswordRows(); } })
      .catch((error: Error) => { if (current()) { this.passwordNotice = this.p(error.message === 'PASSWORD_CHANGE_INPUT_INVALID' ? 'invalid' : error.message === 'PASSWORD_CHANGE_UNAVAILABLE' ? 'unavailable' : error.message === 'PASSWORD_CHANGE_ORIGINAL_PENDING' ? 'blocked' : 'error'); } })
      .finally(() => { proof.currentPassword = ''; proof.newPassword = ''; proof.otp = ''; if (life === this.passwordLife) { this.passwordBusy = false; } });
  }
  private d(key: string): string { return DeletionText.text(this.language, key); }
  private clearDeletionInput(): void { this.deletionPassword = ''; this.deletionRecovery = ''; this.deletionOTP = ''; }
  private closeDeletion(): void { this.clearDeletionInput(); this.deletionLife++; this.deletionBusy = false; }
  private deletionPaused(): boolean { const family = this.auth?.currentFamily() ?? ''; return Boolean(family) && this.deletionRows.some((row: DeletionIntent) => row.meta.family === family && DeletionRules.blocked(row)); }
  private deletionRepository(): DeletionStore {
    const identity = this.authConnectionIdentity();
    return new DeletionStore(this.store, this.profile, () => identity === this.authConnectionIdentity(), (row: DeletionIntent) => {
      this.auth?.deletionPause(row.meta.family, DeletionRules.blocked(row));
      const at = this.deletionRows.findIndex((item: DeletionIntent) => item.meta.id === row.meta.id);
      this.deletionRows = at < 0 ? [row, ...this.deletionRows] : this.deletionRows.map((item: DeletionIntent) => item.meta.id === row.meta.id ? row : item);
      if (this.deletionPaused()) { this.stopSync(); this.clearSyncRAM(); this.rows = []; this.conversations = []; }
    });
  }
  private async eraseDeletionLocal(row: DeletionIntent): Promise<void> {
    await this.deletionRepository().eraseLocal(row, async (plan: DeletionLocalPlan) => DeletionFiles.clear(getContext(this) as common.UIAbilityContext, plan));
  }
  private async loadDeletionRows(): Promise<void> { const repository = this.deletionRepository(); await repository.open(); this.deletionRows = await repository.list(); }
  private openDeletion(): void { this.clearDeletionInput(); this.deletionShown = 20; this.deletionNotice = ''; this.page = 'deletion'; this.run(async () => this.loadDeletionRows()); }
  private deletionVersion(row: DeletionIntent): string { return row.result ? DeletionRules.result(row.result, row).requestVersion : ''; }
  private deletionUntil(row: DeletionIntent): string { return row.result ? DeletionRules.result(row.result, row).cancelUntil ?? '' : ''; }
  private submitDeletion(id: string, mode: string, version: string = ''): void {
    if (this.deletionBusy || !this.foregroundVisible || !this.appVisible) { return; }
    let password = this.deletionPassword; let recovery = this.deletionRecovery; let otp = this.deletionOTP;
    this.clearDeletionInput(); this.deletionBusy = true; this.deletionNotice = '';
    const life = this.deletionLife; const identity = this.authConnectionIdentity(); const family = this.auth?.currentFamily() ?? ''; const authOwner = this.authOwner;
    const current = (): boolean => this.foregroundVisible && this.appVisible && this.page === 'deletion' && life === this.deletionLife && identity === this.authConnectionIdentity() && authOwner === this.authOwner && family === (this.auth?.currentFamily() ?? '');
    const ports: DeletionPorts = {
      profile: this.profile, origin: this.base, deployment: this.deploymentId, epoch: this.restoreEpoch, current: current,
      owner: (): PasswordOwner | undefined => { const pair = this.auth?.passwordOwner(); if (!pair) { return undefined; } return { user: pair.userId, username: pair.username, device: pair.deviceId, family: pair.familyId, namespace: Isolation.namespace(pair.profile, pair.deployment, pair.userId, false, pair.epoch, pair.deviceId, pair.sourceContextId), token: pair.token }; },
      uuid: () => util.generateRandomUUID(true), repository: this.deletionRepository(),
      prepare: async () => { await this.api().request<AuthContext>('/auth/context'); },
      bootstrap: async () => { await this.verifySavedCA(); return new Api(this.base, '', this.caPath).request<Bootstrap>('/bootstrap'); },
      request: async (route: string, body: string, token: string) => { if (!current()) { throw new Error('DELETION_CONTEXT_CHANGED'); } return JSON.stringify(await new Api(this.base, token, this.caPath).request<Object>(route, 'POST', body)); },
      stop: async (row: DeletionIntent) => { if (!current()) { return; } if (row.state === 'completed') { await this.eraseDeletionLocal(row); } if (this.auth?.currentFamily() === row.meta.family) { await this.auth.clear(this.auth.stamp()); } }
    };
    const service = new Deletion(ports);
    const action = mode === 'query' || mode === 'cancel' ? service.rights(id, password, recovery, otp, mode === 'cancel', version) : service.request(id, password, otp, mode === 'retry');
    action.then(async () => { if (identity === this.authConnectionIdentity() && life === this.deletionLife) { await this.loadDeletionRows(); } })
      .catch((error: Error) => { if (current()) { this.deletionNotice = this.d(error.message === 'DELETION_UNAVAILABLE' ? 'unavailable' : error.message === 'DELETION_ORIGINAL_PENDING' ? 'blocked' : 'error'); } })
      .finally(() => { password = ''; recovery = ''; otp = ''; if (life === this.deletionLife) { this.deletionBusy = false; } });
  }
  private g(key: string): string { return GroupText.text(this.language, key); }
  private groupManager(): boolean { return Boolean(this.groupSnapshot) && GroupRules.manager(this.groupSnapshot); }
  private groupOwner(): boolean { return Boolean(this.groupSnapshot) && SyncJSON.parse(this.groupSnapshot).get('role').string() === 'owner' && !SyncJSON.parse(this.groupSnapshot).get('readOnly').bool(); }
  private groupRecover(): boolean { return Boolean(this.groupSnapshot) && SyncJSON.parse(this.groupSnapshot).get('canRecover').value === true; }
  private groupField(raw: string, key: string): string { const value = SyncJSON.parse(raw).get(key); return value.value === null ? '' : typeof value.value === 'string' ? value.string() : value.raw(); }
  private closeGroupTools(): void { this.groupLife++; this.groupService?.clear(); this.groupService = undefined; this.groupCode = ''; this.groupOTP = ''; this.groupBusy = false; }
  private openGroupTools(id: string): void {
    this.closeGroupTools(); this.groupControlId = id; this.groupSnapshot = ''; this.groupInvites = []; this.groupRequests = []; this.groupOperations = []; this.members = []; this.groupMembersNext = ''; this.groupInvitesNext = ''; this.groupRequestsNext = ''; this.groupShown = 20; this.groupNotice = ''; this.page = 'groupTools';
    const life = this.groupLife; const identity = this.authConnectionIdentity(); const family = this.auth?.currentFamily() ?? ''; const owner = this.authOwner;
    const current = (): boolean => this.page === 'groupTools' && this.foregroundVisible && this.appVisible && life === this.groupLife && identity === this.authConnectionIdentity() && family === (this.auth?.currentFamily() ?? '') && owner === this.authOwner;
    const environment: GroupEnvironment = { profile: this.profile, deployment: this.deploymentId, user: this.userId, epoch: this.restoreEpoch, namespace: this.namespace(), family: family };
    const repository = new GroupStore(this.store, environment, current);
    const ports: GroupPorts = { environment: environment, current: current, uuid: () => util.generateRandomUUID(true), repository: repository,
      codec: { encode: (text: string) => new util.Base64Helper().encodeToStringSync(new util.TextEncoder().encodeInto(text)), decode: (text: string) => util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(new util.Base64Helper().decodeSync(text)) },
      request: async (route: string, method: string, body: string) => { if (!current()) { throw new Error('GROUP_CONTEXT_CHANGED'); } return JSON.stringify(await this.api().request<Object>(route, method as http.RequestMethod, body)); }
    };
    const service = new GroupTools(ports); this.groupService = service;
    this.groupBusy = true;
    repository.open().then(async () => { if (!current()) { return; } this.groupOperations = await service.list(); if (id) { await this.loadGroupControl(service); } })
      .catch((_error: Error) => { if (current()) { this.groupNotice = this.g('error'); } })
      .finally(() => { if (life === this.groupLife) { this.groupBusy = false; } });
  }
  private async loadGroupControl(service: GroupTools): Promise<void> {
    const life = this.groupLife; const snapshot = await service.load(this.groupControlId); if (life !== this.groupLife) { return; } this.groupSnapshot = snapshot;
    const policy = SyncJSON.parse(snapshot).get('policy'); this.groupMuteAll = policy.get('muteAll').bool(); this.groupSlow = String(policy.get('slowSeconds').integer(3600)); this.groupCapacity = String(policy.get('maxMembers').integer(10000));
    await this.loadGroupPage(service, 'members', true);
    if (this.groupManager()) { await this.loadGroupPage(service, 'invites', true); await this.loadGroupPage(service, 'join-requests', true); }
  }
  private async loadGroupPage(service: GroupTools, kind: string, first: boolean): Promise<void> {
    const life = this.groupLife; const cursor = first ? '' : kind === 'members' ? this.groupMembersNext : kind === 'invites' ? this.groupInvitesNext : this.groupRequestsNext;
    if (!first && !cursor) { return; } const page = await service.page(this.groupControlId, kind, cursor); if (life !== this.groupLife) { return; }
    if (kind === 'members') { const incoming = page.items.map((raw: string) => JSON.parse(raw) as GroupMember); const old = first ? [] : this.members; this.members = old.filter((item: GroupMember) => !incoming.some((row: GroupMember) => row.id === item.id)).concat(incoming); this.groupMembersNext = page.next; }
    else if (kind === 'invites') { const old = first ? [] : this.groupInvites; this.groupInvites = old.filter((raw: string) => !page.items.some((row: string) => this.groupField(row, 'id') === this.groupField(raw, 'id'))).concat(page.items); this.groupInvitesNext = page.next; }
    else { const old = first ? [] : this.groupRequests; this.groupRequests = old.filter((raw: string) => !page.items.some((row: string) => this.groupField(row, 'id') === this.groupField(raw, 'id'))).concat(page.items); this.groupRequestsNext = page.next; }
  }
  private groupMore(kind: string): void {
    const service = this.groupService; if (!service || this.groupBusy) { return; } const life = this.groupLife; this.groupBusy = true;
    this.loadGroupPage(service, kind, false).catch((_error: Error) => { if (life === this.groupLife) { this.groupNotice = this.g('error'); } }).finally(() => { if (life === this.groupLife) { this.groupBusy = false; } });
  }
  private stageGroup(action: string, target?: GroupMember, fields: string = '{}', label: string = ''): void {
    if (!this.groupService || this.groupBusy) { return; } const row = this.groupService.prepare(action, target, fields); const life = this.groupLife;
    AlertDialog.show({ title: this.g('confirm'), message: (label || this.g(action)) + (target ? ' · ' + target.displayName : ''), primaryButton: { value: this.g('confirm'), action: () => { if (life === this.groupLife) { this.performGroup(row, true); } } }, secondaryButton: { value: this.t('cancel'), action: () => {} } });
  }
  private joinGroupCode(): void { if (!this.groupService || this.groupBusy) { return; } try { this.performGroup(this.groupService.joining(this.groupCode), true); } catch (_) { this.groupNotice = this.g('error'); } }
  private performGroup(row: GroupIntent, retry: boolean): void {
    const service = this.groupService; if (!service || this.groupBusy) { return; } let code = this.groupCode; let otp = this.groupOTP; const life = this.groupLife; this.groupCode = ''; this.groupOTP = ''; this.groupBusy = true; this.groupNotice = '';
    service.perform(row, retry, code, otp).then(async (result: string | undefined) => {
      if (life !== this.groupLife) { return; } const operations = await service.list(); if (life !== this.groupLife) { return; } this.groupOperations = operations; this.groupNotice = this.g(result && row.kind === 'join' ? this.groupJoinLabel(result) : result ? 'applied' : 'unknown');
      if (result) {
        const rolesChanged = GroupRules.changesRoles(row, this.groupControlId);
        if (rolesChanged) {
          this.groupSnapshot = '';
          this.members = [];
          this.groupMembersNext = '';
        }
        const conversations = (await this.api().request<ConversationList>('/conversations')).items;
        if (life !== this.groupLife) { return; }
        this.conversations = conversations;
        if (this.conversation) {
          this.conversation = this.conversations.find((item: Conversation) => item.id === this.conversation?.id);
        }
        if (rolesChanged) { await this.loadGroupControl(service); }
      }
    }).catch(async (_error: Error) => { if (life === this.groupLife) { this.groupNotice = this.g('error'); try { const operations = await service.list(); if (life === this.groupLife) { this.groupOperations = operations; } } catch (_) {} } })
      .finally(() => { code = ''; otp = ''; if (life === this.groupLife) { this.groupBusy = false; } });
  }
  private groupJoinLabel(raw: string): string { const state = SyncJSON.parse(raw).get('state').string(); return state === 'pending' ? 'joinPending' : state === 'approved' ? 'joinApproved' : state === 'rejected' ? 'joinRejected' : 'applied'; }
  private copyGroupCode(id: string): void {
    const service = this.groupService; if (!service) { return; } const life = this.groupLife;
    try { const code = service.share(id); pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, code)).then(() => { if (life === this.groupLife && service === this.groupService) { this.groupNotice = this.g('copied'); } }).catch((_error: Error) => { if (life === this.groupLife && service === this.groupService) { this.groupNotice = this.g('error'); } }); }
    catch (_) { if (life === this.groupLife) { this.groupNotice = this.g('reloadRequired'); } }
  }
  private async loadGroupMembers(more: boolean): Promise<void> {
    const conversation = this.conversation; if (!conversation) { return; } const cursor = more ? this.groupMembersNext : ''; if (more && !cursor) { return; }
    const identity = this.authConnectionIdentity(); const page = await this.api().request<MemberList>('/conversations/' + conversation.id + '/members?limit=50' + (cursor ? '&after=' + cursor : ''));
    if (identity !== this.authConnectionIdentity() || this.conversation?.id !== conversation.id) { return; } const next = page.nextCursor ?? ''; if (next && (!SyncRules.uuid(next) || next === cursor)) { throw new Error('GROUP_INVALID_CURSOR'); }
    const previous = more ? this.members : []; this.members = previous.filter((old: GroupMember) => !page.items.some((item: GroupMember) => item.id === old.id)).concat(page.items); this.groupMembersNext = next;
  }
  private exportPageChanged(): void {
    this.resetChatPanels();
    if (this.page !== 'chats') { this.exitConversationEdit(); }
    if (this.page !== 'settings') { this.closeAvatarHistory(); }
    if (this.page !== 'profile') { this.cancelAddressLookup(); }
    if (this.page !== 'profileQR') { this.clearProfileCode(); }
    if (this.page !== 'receipts') { this.closeReceipt(); }
    if (this.page !== 'migration') { this.closeMigration(); }
    if (this.page !== 'exports') { this.closeExport(); }
    if (this.page !== 'password') { this.clearPasswordInput(); this.passwordLife++; this.passwordBusy = false; }
    if (this.page !== 'deletion') { this.closeDeletion(); }
    if (this.page !== 'groupTools') { this.closeGroupTools(); }
  }
  private closeExport(): void {
    this.exportLife++; this.exportTransfer++; this.exportService = undefined; this.exportBusy = false; this.exportDownloading = false;
    this.exportFiles?.dispose(); this.exportFiles = undefined; this.exportRows = []; this.exportViews = {}; this.exportSupported = false; this.exportNotice = '';
  }
  private stopExportDownload(): void { this.exportTransfer++; this.exportFiles?.dispose(); this.exportFiles = undefined; this.exportDownloading = false; this.exportNotice = this.e('exportDownloadStopped'); }
  private async openExports(): Promise<void> {
    this.closeExport(); this.page = 'exports'; this.conversation = undefined;
    if (!this.token || !this.auth?.currentFamily()) { this.exportNotice = this.e('exportConnect'); return; }
    await this.runExport(async () => {
      const life = this.exportLife; const namespace = this.namespace(); const stamp = this.auth?.stamp() ?? ''; const family = this.auth?.currentFamily() ?? '';
      const current = (): boolean => this.page === 'exports' && life === this.exportLife && namespace === this.namespace() && stamp === (this.auth?.stamp() ?? '') && this.token.length > 0;
      const physical = await this.store.value('__sync_store__', 'physical'); if (!current() || !SyncRules.uuid(physical)) { throw new Error('EXPORT_STORE_CHANGED'); }
      const api = this.api(); const codec = NativeServices.syncCodec();
      const repository = new ExportStore(this.store, JSON.stringify([namespace, family]), this.restoreEpoch, physical, codec, current); await repository.open();
      const ports: ExportPorts = {
        deployment: this.deploymentId, epoch: this.restoreEpoch, physical: physical, repository: repository, codec: codec, uuid: () => util.generateRandomUUID(true), current: current,
        request: async (route: string, method: string, body: string) => JSON.stringify(await api.request<Object>(route, method as http.RequestMethod, body)),
        download: async (job: string, ticket: string) => {
          const transfer = ++this.exportTransfer; const stillCurrent = (): boolean => current() && transfer === this.exportTransfer && this.foregroundVisible && this.appVisible;
          const files = new ExportFiles(getContext(this) as common.UIAbilityContext, stillCurrent, namespace); this.exportFiles = files;
          return api.dataExport(job, ticket, files, stillCurrent);
        }
      };
      this.exportService = new ExportService(ports); await this.reloadExports();
    });
  }
  private async runExport(action: () => Promise<void>): Promise<void> {
    if (this.exportBusy) { return; } const life = this.exportLife; const namespace = this.namespace(); const stamp = this.auth?.stamp() ?? ''; this.exportBusy = true; this.exportNotice = '';
    try { await action(); }
    catch (error) {
      if (life === this.exportLife && this.page === 'exports' && namespace === this.namespace() && stamp === (this.auth?.stamp() ?? '')) {
        const code = error instanceof ApiFailure ? error.code : (error as Error).message;
        if (this.exportNotice !== this.e('exportDownloadStopped')) { this.exportNotice = this.e(code === 'EXPORT_FILE_LIMIT' ? 'exportLimit' : code === 'EXPORT_CAPABILITY_REQUIRED' ? 'exportRestricted' : code === 'EXPORT_RATE_LIMITED' ? 'exportLimited' : code === 'EXPORT_STORE_CHANGED' ? 'exportStoreNotReady' : code === 'EXPORT_FILE_INVALID' || code === 'EXPORT_FILE_INCOMPLETE' ? 'exportFileInvalid' : code === 'EXPORT_SAVE_FAILED' ? 'exportSaveFailed' : 'exportNotConfirmed'); }
      }
    } finally {
      if (life === this.exportLife && namespace === this.namespace() && stamp === (this.auth?.stamp() ?? '')) {
        try { if (this.exportService) { this.exportRows = await this.exportService.list(); } } catch (_) {}
        if (life === this.exportLife) { this.exportBusy = false; }
      }
    }
  }
  private async reloadExports(): Promise<void> {
    const service = this.exportService; if (!service) { throw new Error('EXPORT_STORE_CHANGED'); }
    this.exportRows = await service.list(); this.exportSupported = await service.capability(false); service.check();
    const views: Record<string, ExportView> = {};
    for (const row of this.exportRows.slice(0, this.exportVisibleCount)) { try { views[row.id] = await service.status(row.id); } catch (_) { service.check(); } }
    service.check(); this.exportViews = views;
  }
  private async exportAction(id: string, action: string): Promise<void> {
    const service = this.exportService; if (!service) { throw new Error('EXPORT_STORE_CHANGED'); }
    const view = action === 'create' ? await service.create() : action === 'cancel' ? await service.cancel(id) : await service.resume(id, action === 'retry'); service.check();
    this.exportRows = await service.list();
    await this.reloadExports();
  }
  private confirmExportCancel(row: ExportIntent): void {
    const service = this.exportService;
    AlertDialog.show({ message: this.e('exportCancelConfirm'), primaryButton: { value: this.e('exportKeep'), action: () => {} }, secondaryButton: { value: this.e('exportConfirmCancel'), action: () => { if (service && this.exportService === service) { this.runExport(async () => this.exportAction(row.id, 'cancel')); } } } });
  }
  private async downloadExport(row: ExportIntent): Promise<void> {
    const service = this.exportService; if (!service) { throw new Error('EXPORT_STORE_CHANGED'); } this.exportDownloading = true;
    try {
      const prepared = await service.delivery(row.id); const files = this.exportFiles; service.check(); if (!files) { throw new Error('EXPORT_CONTEXT_CHANGED'); }
      const saved = await files.save(getContext(this) as common.UIAbilityContext, prepared, async () => service.authorizeSave(row.id, prepared)); service.check();
      this.exportNotice = this.e(saved ? 'exportSaved' : 'exportSaveCancelled');
    } finally { if (this.exportService === service) { this.exportFiles?.dispose(); this.exportFiles = undefined; this.exportDownloading = false; } }
  }
  private syncIdentity(): SyncIdentity { return { namespace: this.namespace(), profile: this.profile, deployment: this.deploymentId, user: this.userId, source: this.sourceContextId, epoch: this.restoreEpoch, device: this.deviceId }; }
  private ensureSync(): SyncEngine {
    const identity = this.syncIdentity(); const auth = this.auth?.stamp() ?? ''; const life = this.syncLife;
    const key = identity.namespace + '|' + auth + '|' + life;
    if (this.synchronizer && this.syncKey === key) { return this.synchronizer; }
    this.synchronizer?.cancel(); this.syncKey = key;
    const api = this.api();
    const ports: SyncEnginePorts = {
      verifyOriginal: (body: string, conversation: string, mid: string) =>
        this.secureChat().verifyOriginal(body, conversation, mid),
      store: this.syncData, codec: NativeServices.syncCodec(), uuid: () => util.generateRandomUUID(true),
      current: () => this.namespace() === identity.namespace && (this.auth?.stamp() ?? '') === auth && this.syncLife === life && this.token.length > 0 && this.foregroundVisible && this.appVisible,
      request: async (path: string, method: string, body: string) => JSON.stringify(await api.request<Object>(path, method as http.RequestMethod, body)),
      cleanup: () => this.drainSyncCleanup(),
      committed: (messages:string[]) => this.offerReceiptAutomatic(messages),
      historyChanged: () => {this.closeMigration();this.migrationHistory=[];this.migrationQualified=[];}
    };
    this.synchronizer = new SyncEngine(identity, ports); return this.synchronizer;
  }
  private ensureSelf(): SelfState {
    const identity = this.syncIdentity(); const auth = this.auth?.stamp() ?? ''; const life = this.syncLife;
    const key = identity.namespace + '|' + auth + '|' + life;
    if (this.selfService && this.selfKey === key) { return this.selfService; }
    const api = this.api(); const ports: SelfPorts = {
      identity: identity, store: this.store, sync: this.syncData, codec: NativeServices.syncCodec(), uuid: () => util.generateRandomUUID(true),
      current: () => identity.namespace === this.namespace() && (this.auth?.stamp() ?? '') === auth && life === this.syncLife && this.token.length > 0 && this.foregroundVisible && this.appVisible,
      request: async (route: string, method: string, body: string) => JSON.stringify(await api.request<Object>(route, method as http.RequestMethod, body)),
      resync: async () => { await this.ensureSync().run(); }
    };
    this.selfKey = key; this.selfService = new SelfState(ports); return this.selfService;
  }
  private async loadSelfMetadata(): Promise<void> {
    const identity = this.syncIdentity(); const control = await this.syncData.syncControl(identity);
    if (identity.namespace !== this.namespace()) { return; }
    this.selfSupported = control?.schema === '2';
    if (!this.selfSupported) { this.selfViews = {}; return; }
    const views = JSON.parse('{}') as Record<string, SelfView>;
    for (const raw of await this.syncData.objects(identity, 'conversation_view')) { const value = SyncJSON.parse(raw); if (value.has('removed') && value.get('removed').bool()) { continue; } const conversation = value.get('conversationId').string(); views[conversation] = SelfRules.view(raw, identity, conversation); }
    const fonts = await this.syncData.objects(identity, 'preferences');
    const drafts: SelfDraftItem[] = [];
    for (const raw of await this.syncData.objects(identity, 'draft')) {
      const value = SyncJSON.parse(raw); if (value.has('removed') && value.get('removed').bool()) { continue; }
      const conversation = value.get('conversationId').string(); const draft = SelfRules.draft(raw, identity, conversation);
      const item: SelfDraftItem = { conversation: conversation, title: this.conversations.find((row: Conversation) => row.id === conversation)?.title ?? conversation.slice(0, 8), writable: draft.writable }; drafts.push(item);
    }
    if (identity.namespace !== this.namespace()) { return; }
    this.selfViews = views;
    this.selfDraftEntries = drafts;
    if (fonts.length) {
      const value = SelfRules.preference(fonts[0], identity); const key = identity.namespace + '|' + value.version + '|' + value.fontPreset;
      this.cloudFont = value.fontPreset;
      if (this.cloudFontKey !== key) { this.cloudFontKey = key; this.fontScale = value.fontPreset === 'small' ? 0.9 : value.fontPreset === 'large' ? 1.2 : 1; }
    }
  }
  private orderSelfConversations(rows: Conversation[]): Conversation[] {
    const visible = rows.filter((row: Conversation) => { const view = this.selfViews[row.id]; return this.selfAll || !view || (!view.hidden && !view.archived); });
    return visible.sort((a: Conversation, b: Conversation) => {
      const first = this.selfViews[a.id]?.pinnedRank ?? null; const second = this.selfViews[b.id]?.pinnedRank ?? null;
      if (first !== null && second === null) { return -1; } if (first === null && second !== null) { return 1; }
      return first !== null && second !== null && first !== second ? first - second : a.id.localeCompare(b.id);
    });
  }
  private selfMuted(conversation: string): boolean { const until = this.selfViews[conversation]?.mutedUntil; return !!until && Date.parse(until) > Date.now(); }
  private async openSelfState(): Promise<void> {
    if (!this.selfSupported) { return; }
    const namespace = this.namespace(); const conversation = this.conversation;
    const service = this.ensureSelf(); this.page = 'self'; this.selfDraft = undefined; this.selfRead = undefined; this.selfView = undefined;
    if (conversation) {
      const view = await service.view(conversation.id); const draft = await service.draft(conversation.id);
      if (namespace !== this.namespace() || this.page !== 'self' || this.conversation?.id !== conversation.id) { return; }
      this.selfView = view; this.selfDraft = draft;
      if (conversation.state !== 'local_only') { const read = await service.read(conversation.id); if (namespace === this.namespace() && this.page === 'self' && this.conversation?.id === conversation.id) { this.selfRead = read; } }
    }
    const operations = await service.operations();
    if (namespace === this.namespace() && this.page === 'self') { this.selfOperations = operations.filter((row: SelfOperation) => row.state !== 'completed').map((row: SelfOperation) => { const item: SelfOperationItem = { id: row.id, kind: row.kind, state: row.state, reason: row.reason ?? '' }; return item; }); }
  }
  private async finishSelf(result: SelfResult): Promise<void> { this.setInfo(result.status, 'selfState'); await this.reload(); if (this.page === 'self') { await this.openSelfState(); } }
  private async openOwnDraft(item: SelfDraftItem): Promise<void> {
    const current = this.conversations.find((row: Conversation) => row.id === item.conversation);
    if (current) { await this.open(current); }
    else {
      const local: Conversation = { id: item.conversation, kind: 'personal-metadata', title: this.s('draft') + ' · ' + item.title, memberIds: [], cursor: '0', readOnly: true, state: 'local_only' };
      this.conversation = local; this.rows = []; this.observedVisible.clear(); this.cloudReplyVersion = ''; this.draftRevision++;
      const raw = await this.store.value(this.namespace(), 'draft:' + local.id); this.draft = raw ? (JSON.parse(raw) as DraftState).text : ''; this.replyId = ''; this.editId = '';
    }
    await this.openSelfState();
  }
  private confirmCloudClear(): void {
    const conversation = this.conversation; const draft = this.selfDraft; if (!conversation || !draft) { return; }
    const namespace = this.namespace();
    AlertDialog.show({ title: this.s('clear'), message: this.s('help'), autoCancel: false,
      primaryButton: { value: this.t('cancel'), action: () => {} },
      secondaryButton: { value: this.t('continue'), action: () => this.run(async () => { if (namespace !== this.namespace() || this.conversation?.id !== conversation.id) { return; } await this.finishSelf(await this.ensureSelf().clearDraft(conversation.id, draft.version)); }) }
    });
  }
  private async changeSelfView(key: string): Promise<void> {
    const conversation = this.conversation; const current = this.selfView; if (!conversation || !current) { return; }
    const changes = JSON.parse('{}') as Record<string, Object | null>;
    if (key === 'hidden') { changes[key] = !current.hidden; }
    else if (key === 'archived') { changes[key] = !current.archived; }
    else if (key === 'manualUnread') { changes[key] = !current.manualUnread; }
    else if (key === 'pinnedRank') { changes[key] = current.pinnedRank === null ? 0 : null; }
    else if (key === 'mutedUntil') { changes[key] = current.mutedUntil && Date.parse(current.mutedUntil) > Date.now() ? null : new Date(Date.now() + 3600000).toISOString(); }
    await this.finishSelf(await this.ensureSelf().changeView(conversation.id, changes, current.version, current.manualUnreadGeneration));
  }
  private async saveCloudDraft(reply: boolean): Promise<void> {
    const conversation = this.conversation; if (!conversation) { return; }
    if (reply && (!this.replyId || !this.cloudReplyVersion)) { throw new Error('SELF_REPLY_RESELECT_REQUIRED'); }
    if (!this.selfDraft) { return; }
    await this.finishSelf(await this.ensureSelf().saveDraft(conversation.id, this.draft, reply ? this.replyId : '', reply ? this.cloudReplyVersion : '', this.selfDraft.version));
  }
  private async adoptCloudDraft(recovery: boolean): Promise<void> {
    const conversation = this.conversation; const shown = this.selfDraft; if (!conversation || !shown) { return; }
    await this.draftTail; const namespace = this.namespace(); const revision = this.draftRevision; const expected = await this.store.value(namespace, 'draft:' + conversation.id);
    const latest = await this.ensureSelf().draft(conversation.id);
    if (namespace !== this.namespace() || this.conversation?.id !== conversation.id || this.draftRevision !== revision) { throw new Error('SELF_LOCAL_INPUT_CHANGED'); }
    if (latest.version !== shown.version || (recovery ? latest.recovery?.operationId !== shown.recovery?.operationId || latest.recovery?.ownedText !== shown.recovery?.ownedText : latest.ownedText !== shown.ownedText)) { this.selfDraft = latest; throw new Error('SELF_DRAFT_REVIEW_REQUIRED'); }
    const replacement = recovery ? latest.recovery?.ownedText : latest.contentState === 'empty' ? '' : latest.ownedText;
    if (replacement === undefined || replacement === null) { throw new Error('SELF_DRAFT_UNAVAILABLE'); }
    await this.ensureSelf().adopt(conversation.id, expected, replacement, () => namespace === this.namespace() && this.conversation?.id === conversation.id && this.draftRevision === revision);
    if (namespace === this.namespace() && this.conversation?.id === conversation.id && this.draftRevision === revision) { this.draftRevision++; this.draft = replacement; this.replyId = ''; this.editId = ''; this.editVersion = ''; this.cloudReplyVersion = ''; this.mentionedUserIds = []; this.mentionAll = false; }
  }
  private observeVisibility(row: Message, visible: boolean, ratio: number): void {
    const conversation = this.conversation;
    if (conversation?.id === row.conversationId && this.isSentMessage(row) && visible && ratio >= 0.5) {
      this.visibleOutgoing.add(row.id);
    } else {
      this.visibleOutgoing.delete(row.id);
    }
    if (!visible || ratio < 0.5 || !conversation || conversation.state === 'local_only' || !this.foregroundVisible || !this.appVisible || !this.selfSupported || row.deleted || row.contentUnavailable || row.forwardUnavailable || row.state !== 'received' || row.senderId === this.userId) { this.observedVisible.delete(row.id); return; }
    this.observedVisible.set(row.id, conversation.membershipGeneration ?? '');
  }
  private async observeDisplayed(): Promise<void> {
    const conversation = this.conversation; if (!conversation || conversation.state === 'local_only') { return; }
    const generation = conversation.membershipGeneration ?? '';
    const ids = this.rows.filter((row: Message) => this.observedVisible.get(row.id) === generation && !row.deleted && !row.contentUnavailable && !row.forwardUnavailable && row.state === 'received').slice(0, 200).map((row: Message) => row.id);
    if (!ids.length) { return; } await this.finishSelf(await this.ensureSelf().observe(conversation.id, ids, generation));
  }
  private clearSyncRAM(): void {
    this.forwardViews.clear();
    this.resetChatVideo();
    this.rows = this.rows.filter((row: Message) => row.state === 'pending' || row.state === 'frozen');
    this.lookupRows = []; this.lookupCursor = ''; this.lookupMore = false;
    this.forwardSource = undefined; this.announcement = undefined; this.announcementCandidate = undefined;
    this.selfDraft = undefined; this.selfRead = undefined; this.observedVisible.clear();
  }
  private async drainSyncCleanup(): Promise<void> {
    for(const item of await ReceiptCleanup.plans(this.store)){ReceiptFiles.eraseOwned(getContext(this) as common.UIAbilityContext,item[0],[item[1]]);await ReceiptCleanup.done(this.store,item[0],item[1]);}
    for (const item of await MigrationStore.cleanups(this.store)) { MigrationFiles.eraseOwned(getContext(this) as common.UIAbilityContext, item[0], [item[1]]); await MigrationStore.cleaned(this.store,item[0],item[1]); }
    const work = await this.syncData.cleanups();
    if (work.length) { this.clearSyncRAM(); }
    for (const item of work) {
      if (item.key === '__notification__') { await NativeServices.clearSyncNotification(); }
      else { NativeServices.removeSyncCache(getContext(this) as common.UIAbilityContext, item.path); }
      await this.syncData.cleaned(item);
    }
  }
  private async showLocalHistory(): Promise<void> {
    const identity = this.syncIdentity();
    const rows = (await this.syncData.retainedConversations(identity)).map((raw: string) => JSON.parse(raw) as Conversation);
    if (identity.namespace !== this.namespace()) { return; }
    this.conversations = rows;
    this.localEntries = true; this.conversation = undefined; this.rows = []; this.page = 'chats';
  }
  private authConnectionIdentity(): string { return [this.base, this.caPath, this.profile, this.deploymentId, this.restoreEpoch].join('|'); }
  private ensureAuth(): AuthCoordinator {
    const identity = this.authConnectionIdentity();
    if (this.auth && this.authIdentity === identity) { return this.auth; }
    const owner = util.generateRandomUUID(true);
    this.authOwner = owner; this.authIdentity = identity;
    const connection: AuthConnection = { base: this.base, caPath: this.caPath, profile: this.profile, deployment: this.deploymentId, epoch: this.restoreEpoch };
    const raw = new Api(connection.base, '', connection.caPath);
    const ports: AuthPorts = {
      current: () => this.authOwner === owner && this.authConnectionIdentity() === identity,
      read: (scope: string, key: string) => this.store.value(scope, key),
      savedBindings: (scope: string) => this.store.savedAuthBindings(scope),
      write: (scope: string, values: AuthStateEntry[]) => this.store.saveAuthState(scope, values),
      commit: (scope: string, oldNamespaces: string[], namespace: string, values: AuthStateEntry[]) => this.store.commitAuthBinding(scope, oldNamespaces, namespace, values),
      freeze: (namespace: string, reason: string) => this.store.freeze(namespace, reason),
      load: (alias: string) => this.secure.load(alias),
      save: (alias: string, value: string) => this.secure.save(alias, value),
      remove: (alias: string) => this.secure.remove(alias),
      bootstrap: async () => { await this.verifySavedCA(); return raw.request<Bootstrap>('/bootstrap'); },
      send: async (path: string, body: string) => {
        if (this.authOwner !== owner || this.authConnectionIdentity() !== identity) { throw new Error('SESSION_SCOPE_CHANGED'); }
        return raw.request<AuthResult>(path, 'POST', body);
      },
      context: (token: string) => new Api(connection.base, token, connection.caPath).request<AuthContext>('/auth/context'),
      logout: async (token: string) => { await new Api(connection.base, token, connection.caPath).request<Object>('/auth/logout', 'POST', '{}'); },
      nonce: () => util.generateRandomUUID(true),
      publish: (pair: CredentialPair | undefined, user: User | undefined) => {
        if (this.authOwner !== owner || this.authConnectionIdentity() !== identity) { return; }
        if (!pair || !user) {
          this.resetSessionView();
          this.addAccountFamily = '';
          if (this.page === 'auth' || this.page === 'settings') { this.page = 'chats'; }
          return;
        }
        const nextAlias = 'JobsIM|' + Isolation.namespace(pair.profile, pair.deployment, pair.userId, false,
          pair.epoch, pair.deviceId, pair.sourceContextId);
        if (this.sessionAlias && this.sessionAlias !== nextAlias) {
          if (this.userId !== pair.userId) {
            const prior = new Api(this.base, this.token, this.caPath);
            const change: PresenceUpdate = { online: false };
            prior.request<Object>('/me/presence', 'PATCH', JSON.stringify(change)).catch((_error: Error) => {});
          }
          this.resetSessionView();
        }
        if(this.receiptAutoIdentity&&this.receiptAutoIdentity.family!==pair.familyId){this.receiptAutomatic?.stop();this.receiptAutomatic=undefined;this.receiptAutoIdentity=undefined;this.receiptAutoEnabled=false;}
        this.token = pair.token; this.userId = pair.userId; this.deviceId = pair.deviceId; this.sourceContextId = pair.sourceContextId;
        this.sessionAlias = nextAlias; this.me = user;
        if (!this.addAccountFamily) { this.username = pair.username; }
      },
      features: (bootstrap: Bootstrap) => { if (this.authOwner === owner) { this.applyFeatures(bootstrap); } }
    };
    this.auth = new AuthCoordinator(connection, ports);
    return this.auth;
  }
  private setInfo(key: string, source: string = 'common'): void {
    this.infoKey = key;
    this.infoSource = source;
  }

  private get info(): string {
    switch (this.infoSource) {
      case 'raw': return KeyWords.failure(this.language,this.infoKey);
      case 'selfState': return SelfText.state(this.language, this.infoKey);
      case 'sync': return SyncText.text(this.language, this.infoKey);
      case 'contact': return ContactRequestText.text(this.language, this.infoKey);
      case 'account': return this.accountText(this.infoKey);
      case 'mobile': return this.mobile(this.infoKey);
      default: return this.t(this.infoKey);
    }
  }

  private async run(action: () => Promise<void>): Promise<void> {
    if (this.busy) { return; }
    const actionNamespace = this.namespace(); const actionToken = this.token;
    this.setInfo('', 'raw'); this.busy = true;
    try { await action(); this.offline = false; }
    catch (error) {
      if ((error as Error).message === 'SESSION_SCOPE_CHANGED' && actionNamespace !== this.namespace()) { return; }
      if ((error as Error).message.includes('E2EE_')) {
        if (actionNamespace === this.namespace()) { this.setInfo((error as Error).message, 'raw'); }
        return;
      }
      hilog.warn(0x0000, 'JobsIM', '%{private}s', (error as Error).message);
      this.offline = true; this.setInfo((error as Error).message, 'raw');
      if (actionNamespace === this.namespace() && this.token && error instanceof ApiFailure &&
        (error.status === 0 || error.status >= 500)) { this.connectionFailed = true; }
      if (actionNamespace === this.namespace() && this.userId && ((error instanceof ApiFailure && (error.status >= 500 || error.code === 'INVALID_RESPONSE' || ['NOT_A_MEMBER', 'HISTORY_NOT_ALLOWED'].includes(error.code))) || this.info.startsWith('SYNC_'))) {
        await this.syncData.syncRestrict(this.syncIdentity(), 'SYNC_UNAVAILABLE', false);
        this.syncRestricted = true; this.clearSyncRAM(); this.setInfo('restricted', 'sync');
      }
      for (const conversation of this.conversations) {
        for (const row of await this.store.list(this.namespace(), conversation.id, false)) { if (row.forwarded) { await this.clearForwardSidecar(row.id); } }
        await this.store.maskForwards(this.namespace(), conversation.id);
      }
      this.rows = this.rows.map((row: Message) => row.forwarded && row.state !== 'pending' && row.state !== 'frozen' ? Rules.unavailableForward(row) : row);
      this.lookupRows = this.lookupRows.map((row: Message) => row.forwarded ? Rules.unavailableForward(row) : row);
      if (!this.auth && this.info.includes('HTTP 401') && actionNamespace === this.namespace() && actionToken === this.token) { await this.clearSession(); }
      if (!this.auth && this.info.includes('RESTORE_EPOCH_CHANGED') && actionNamespace === this.namespace()) { await this.store.freeze(this.namespace()); await this.clearSession(); }
    }
    finally { this.busy = false; }
  }
  private async saveSetting(key: string, value: string): Promise<void> {
    await this.prefs?.put(key, value); await this.prefs?.flush();
  }
  private applyTheme(value: string): void {
    this.theme = Rules.theme(value);
    const context = getContext(this) as common.UIAbilityContext;
    const mode = value === 'dark' ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK : value === 'light' ? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT : ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET;
    context.getApplicationContext().setColorMode(mode);
  }
  private loadServerAddresses(json: string): string[] {
    const result: string[] = [];
    try {
      const addresses = JSON.parse(json) as string[];
      for (const address of addresses) {
        try {
          const origin = DeploymentAddress.connectionDraft(address);
          if (address === origin && !result.includes(origin)) { result.push(origin); }
          if (result.length === 8) { break; }
        } catch (_) {
          // A damaged preference entry has no place in the verified list.
        }
      }
    } catch (_) {
      return [];
    }
    return result;
  }
  private fillConnectionDraft(): void {
    const saved = this.prefs?.getSync('base', '') as string | undefined;
    if (saved && saved.trim().length > 0) {
      this.connectionAddress = saved;
      return;
    }
    this.connectionAddress = this.frontendBuild?.url ?? '';
    this.expectedId = this.frontendBuild?.deploymentId ?? '';
    this.caPem = this.frontendBuild?.caPem ?? '';
    this.caFingerprint = '';
  }
  private openConnectionForm(): void {
    if (this.page === 'connect') { return; }
    this.connectionFormVersion++;
    this.connectionAddressEdited = false;
    this.connectionAddressImportError = false;
    this.fillConnectionDraft();
    this.page = 'connect';
  }
  private editConnectionAddress(value: string): void {
    this.connectionAddressEdited = true;
    this.connectionAddress = value;
    this.connectionAddressImportError = false;
  }
  private async importDeploymentAddress(): Promise<void> {
    if (this.busy || this.importingConnectionAddress) { return; }
    const version = this.connectionFormVersion;
    this.importingConnectionAddress = true;
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const options = new picker.DocumentSelectOptions();
      options.maxSelectNumber = 1;
      options.fileSuffixFilters = ['.json'];
      const selected = await new picker.DocumentViewPicker(context).select(options);
      if (selected.length === 0 || this.page !== 'connect' || version !== this.connectionFormVersion) { return; }
      if (selected.length !== 1) { throw new Error('INVALID_DEPLOYMENT_FILE'); }
      const file = await fs.open(selected[0], fs.OpenMode.READ_ONLY);
      let address: string;
      try {
        const stat = await fs.stat(file.fd);
        if (!stat.isFile() || stat.size <= 0 || stat.size > DeploymentAddress.maxBytes) {
          throw new Error('INVALID_DEPLOYMENT_FILE');
        }
        const bytes = new ArrayBuffer(stat.size);
        if (await fs.read(file.fd, bytes) !== bytes.byteLength || await fs.read(file.fd, new ArrayBuffer(1)) !== 0) {
          throw new Error('INVALID_DEPLOYMENT_FILE');
        }
        const text = util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(new Uint8Array(bytes));
        address = DeploymentAddress.parse(text);
      } finally {
        await fs.close(file);
      }
      if (this.page === 'connect' && version === this.connectionFormVersion) { this.editConnectionAddress(address); }
    } catch (_) {
      if (this.page === 'connect' && version === this.connectionFormVersion) { this.connectionAddressImportError = true; }
    } finally {
      this.importingConnectionAddress = false;
    }
  }
  private async connect(): Promise<void> {
    const base = DeploymentAddress.connectionDraft(this.connectionAddress);
    if (this.expectedId.length === 0) { throw new Error(this.t('expected')); }
    let caPath = '';
    if (this.caPem.length > 0) {
      const encoded = this.caPem.replace(/-----BEGIN CERTIFICATE-----|-----END CERTIFICATE-----|\s/g, '');
      const der = new util.Base64Helper().decodeSync(encoded);
      const digest = cryptoFramework.createMd('SHA256');
      await digest.update({ data: der });
      const result = await digest.digest();
      const actual = Array.from(result.data).map((value: number) => value.toString(16).padStart(2, '0')).join('');
      if (actual !== this.caFingerprint.replace(/:/g, '').toLowerCase()) { throw new Error('CA fingerprint mismatch'); }
      const context = getContext(this) as common.UIAbilityContext;
      caPath = context.filesDir + '/instance-' + util.generateRandomUUID(true) + '.pem';
      const file = fs.openSync(caPath, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      try { fs.writeSync(file.fd, this.caPem); fs.fsyncSync(file.fd); } finally { fs.closeSync(file); }
    }
    const result = await new Api(base, '', caPath).request<Bootstrap>('/bootstrap');
    if (result.deploymentId !== this.expectedId || result.protocolVersion !== '1') { throw new Error('Instance identity or protocol mismatch'); }
    const changed = this.deploymentId !== result.deploymentId || this.base !== base || this.caFingerprint !== (await this.prefs?.get('caFingerprint', '') as string);
    if (this.userId.length > 0) { await this.store.freeze(this.namespace()); }
    if (this.token.length > 0) { try { await this.api().request<Object>('/auth/logout', 'POST', '{}'); } catch (_) {} }
    await this.clearSession();
    if (changed) { this.profile = util.generateRandomUUID(true); }
    if (!/^[1-9][0-9]*$/.test(result.restoreEpoch)) { throw new Error('Invalid restore epoch'); }
    if (this.deploymentId === result.deploymentId && this.restoreEpoch !== result.restoreEpoch) { await this.store.freeze(this.namespace()); }
    this.restoreEpoch = result.restoreEpoch;
    this.clearContactEditor(); this.contactEntries = []; this.base = base; this.deploymentId = result.deploymentId; this.caPath = caPath; this.applyFeatures(result);
    this.chatKeys = undefined; this.registeredKeys = undefined; this.showKeys = false; this.keyDevices = []; this.roomDevices = []; this.localKid = ''; this.token = ''; this.userId = ''; this.conversations = []; this.rows = []; this.conversation = undefined;
    await this.saveSetting('base', base); await this.saveSetting('deploymentId', this.deploymentId); await this.saveSetting('profile', this.profile); await this.saveSetting('restoreEpoch', this.restoreEpoch); await this.saveSetting('caPath', caPath); await this.saveSetting('caFingerprint', this.caFingerprint);
    this.recentServerAddresses = [base, ...this.recentServerAddresses.filter((address: string) => address !== base)].slice(0, 8);
    await this.saveSetting('serverAddressHistory', JSON.stringify(this.recentServerAddresses));
    this.setInfo(result.name + ' · ' + result.deploymentId, 'raw'); this.page = 'chats';
  }
  private async verifyEpoch(): Promise<Bootstrap | undefined> {
    if (this.deploymentId.length === 0) { return undefined; }
    const result = await this.api().request<Bootstrap>('/bootstrap');
    if (result.deploymentId !== this.deploymentId) { throw new Error('Deployment identity changed'); }
    if (!/^[1-9][0-9]*$/.test(result.restoreEpoch)) { throw new Error('Invalid restore epoch'); }
    this.applyFeatures(result);
    if (result.restoreEpoch !== this.restoreEpoch) {
      await this.store.freeze(this.namespace()); await this.clearSession();
      this.restoreEpoch = result.restoreEpoch; await this.saveSetting('restoreEpoch', this.restoreEpoch);
      throw new Error('RESTORE_EPOCH_CHANGED: sign in again; old outbox frozen');
    }
    return result;
  }
  private async authenticate(explicitNew: boolean = false): Promise<void> {
    if (this.deploymentId.length === 0) { this.openConnectionForm(); return; }
    if (this.addAccountFamily && this.username === this.me?.username) { throw new Error('DIFFERENT_ACCOUNT_REQUIRED'); }
    await this.verifyEpoch(); await this.verifySavedCA();
    const auth = this.ensureAuth();
    const requestKey = 'authRequest:' + this.mode + ':' + this.username;
    let requestId = explicitNew ? '' : await this.prefs?.get(requestKey, '') as string;
    if (!requestId) { requestId = util.generateRandomUUID(true); await this.saveSetting(requestKey, requestId); }
    const signingUp = this.mode === 'register';
    try {
      await auth.authenticate(this.mode, this.username, this.password, this.mode === 'login' ? this.code : '', requestId,
        explicitNew, signingUp && this.captchaEnabled ? this.captchaId : '', this.captchaCode);
    }
    catch (error) {
      if (error instanceof ApiFailure && error.code === 'CAPTCHA_INVALID') {
        this.captchaEnabled = true;
        this.contactStatus = 'captchaError';
        await this.refreshCaptcha();
      }
      if (error instanceof ApiFailure && ['CAPTCHA_INVALID', 'INVALID_CREDENTIALS', 'MFA_REQUIRED', 'MFA_INVALID', 'INVALID_USERNAME', 'INVALID_PASSWORD', 'CONTACT_BINDING_CODE_INVALID', 'CONTACT_BINDING_UNAVAILABLE', 'FEATURE_DISABLED', 'USERNAME_TAKEN', 'USERNAME_RESERVED', 'RESERVED_USERNAME'].includes(error.code) && !(await auth.pending(this.username))) { await this.saveSetting(requestKey, ''); }
      throw error as Error;
    }
    await this.saveSetting(requestKey, ''); this.password = ''; this.code = '';
    this.captchaId = ''; this.captchaCode = ''; this.captchaImage = '';
    if (signingUp && (this.mailEnabled || this.smsEnabled) && this.token) { this.identityLayer = 'offer'; }
    this.clearContactEditor(); this.confirmRegistration = ''; this.mode = 'login'; this.addAccountFamily = '';
    this.username = this.me?.username ?? '';
    if (this.page === 'auth') { this.page = 'settings'; }
  }
  private accountText(key: string): string { return AccountText.text(this.language, key); }
  private authVisible(): boolean {
    return this.page === 'auth' || (!this.userId &&
      !['connect', 'settings', 'exports', 'password', 'deletion', 'groupTools', 'migration', 'receipts'].includes(this.page));
  }
  private authFailure(error: Error): string {
    const code = error instanceof ApiFailure ? error.code : error.message;
    if (code === 'DIFFERENT_ACCOUNT_REQUIRED') { return 'different'; }
    if (['INVALID_CREDENTIALS', 'INVALID_PASSWORD', 'INVALID_USERNAME'].includes(code)) { return 'credentials'; }
    if (['MFA_REQUIRED', 'MFA_INVALID'].includes(code)) { return 'otp'; }
    if (['DEPLOYMENT_CHANGED', 'RESTORE_EPOCH_CHANGED', 'AUTH_REFRESH_UNSUPPORTED', 'TRANSPORT_UNKNOWN'].includes(code) ||
      code.includes('Trusted CA') || code.includes('Invalid restore epoch')) { return 'connection'; }
    return 'authFailed';
  }
  private async submitAuth(explicitNew: boolean = false): Promise<void> {
    if (this.mode === 'register') {
      this.firstError = !this.validRegistrationPassword();
      this.confirmError = !!this.confirmationIssue();
      if (this.firstError || this.confirmError) { return; }
    }
    this.authNotice = '';
    const family = this.auth?.currentFamily();
    try {
      await this.authenticate(explicitNew);
    } catch (error) {
      hilog.warn(0x0000, 'JobsIM', '%{private}s', (error as Error).message);
      this.authNotice = error instanceof ApiFailure && error.code === 'CAPTCHA_INVALID' ? '' : this.authFailure(error as Error);
      return;
    }
    if (this.token && family !== this.auth?.currentFamily()) { await this.reload(); }
  }
  private canReturnToAccount(): boolean {
    return !!this.addAccountFamily && !!this.auth?.canReturn(this.addAccountFamily);
  }
  private openAddAccount(): void {
    const family = this.auth?.currentFamily() ?? '';
    if (!this.userId || !family || this.busy) { return; }
    this.accountSheetOpen = false;
    this.addAccountFamily = family;
    this.authNotice = '';
    this.username = ''; this.password = ''; this.code = ''; this.mode = 'login';
    this.page = 'auth';
  }
  private returnToAccount(): void {
    if (this.busy || !this.canReturnToAccount()) { return; }
    this.addAccountFamily = '';
    this.authNotice = '';
    this.username = this.me?.username ?? ''; this.password = ''; this.code = ''; this.mode = 'login';
    this.page = 'settings';
  }
  private async reload(): Promise<void> {
    if (!this.token) { return; }
    this.startPresence();
    const namespace = this.namespace();

    await this.verifyEpoch();
    if (namespace !== this.namespace()) { return; }
    try {
      const key = this.secureChat();
      if (key !== this.registeredKeys) {
        const entry = await key.register(this.api());
        if (namespace !== this.namespace() || this.chatKeys !== key) { return; }
        if (entry.status === 'active') { this.registeredKeys = key; }
        else { this.setInfo(KeyWords.get(this.language,entry.status === 'pending'?7:8),'raw'); }
      }
    } catch (error) { if (namespace === this.namespace()) { this.setInfo((error as Error).message,'raw'); } }
    if (namespace !== this.namespace()) { return; }
    const directory = this.refreshContactDirectory();
    await this.ensureSync().run();
    if (namespace !== this.namespace()) { return; }
    this.connectionFailed = false;
    this.liveEligible = true;
    this.forwardViews.clear(); this.lookupRows = this.lookupRows.map((row: Message) => row.forwarded ? Rules.unavailableForward(row) : row);
    this.syncRestricted = false;
    await this.loadSelfMetadata();
    if (this.localEntries) {
      this.exitConversationEdit();
      const selected = this.conversation;
      this.conversations = (await this.syncData.retainedConversations(this.syncIdentity())).map((raw: string) => JSON.parse(raw) as Conversation);
      if (selected?.state === 'local_only') { this.rows = await this.chatRows(await this.syncData.retained(this.syncIdentity(), selected.id)); }
      return;
    }
    this.conversations = this.orderSelfConversations((await this.syncData.objects(this.syncIdentity(), 'conversation')).map((raw: string) => JSON.parse(raw) as Conversation));
    if (this.editingConversations) {
      const editable = new Set(this.conversations.filter((row: Conversation) => this.canEditConversation(row))
        .map((row: Conversation) => row.id));
      this.selectedConversations = this.selectedConversations.filter((id: string) => editable.has(id));
      if (editable.size === 0) { this.exitConversationEdit(); }
    }
    this.pruneSuspendedChats();
    const selection = this.conversation;
    if (selection) {
      const stamp = this.auth?.stamp();
      const stillSelected = (): boolean => namespace === this.namespace() &&
        stamp === this.auth?.stamp() && this.conversation?.id === selection.id;
      let current = this.conversations.find((row: Conversation) => row.id === selection.id);
      if (!current && Rules.currentGroup(selection)) {
        try {
          const detail = await this.api().request<Conversation>('/conversations/' + encodeURIComponent(selection.id));
          if (!stillSelected()) { return; }
          if (detail.id !== selection.id || !Rules.currentGroup(detail)) {
            throw new Error('SYNC_OBJECT_ID_MISMATCH');
          }
          current = detail;
          if (!this.conversations.some((row: Conversation) => row.id === detail.id)) {
            this.conversations = [detail].concat(this.conversations);
          }
        } catch (error) {
          if (!stillSelected()) { return; }
          if (!(error instanceof ApiFailure) || ![403, 404, 410].includes(error.status)) {
            throw error as Error;
          }
        }
      }
      if (current) {
        const rows = await this.visibleRows(current.id);
        if (stillSelected()) {
          this.conversation = current;
          this.rows = rows;
          await this.readVisibleChat(current, namespace);
        }
      } else if (stillSelected()) {
        this.conversation = undefined;
        this.rows = [];
        this.page = 'chats';
      }
    }
    await directory;
    if (namespace !== this.namespace()) { return; }
    this.startPresence();
    const counts: Record<string, number> = {}; const mentions: Record<string, number> = {};
    for (const row of this.conversations) { counts[row.id] = await this.syncData.unread(this.syncIdentity(), row.id); mentions[row.id] = await this.store.mentionCount(namespace, row.id, false); }
    if (namespace !== this.namespace()) { return; }
    const newlyObserved = Object.keys(counts).some((id: string) => counts[id] > (this.unread[id] ?? 0) && !this.selfMuted(id));
    this.unread = counts; this.mentionUnread = mentions;
    await this.refreshMessageBadge();
    if (newlyObserved && this.notificationsEnabled && namespace === this.namespace()) { await NativeServices.notify(getContext(this) as common.UIAbilityContext, NativeServices.notificationText(this.language)); }
    if (this.conversation) {
      const conversation = this.conversation;
      await this.refreshForwardProjections(conversation);
      if (namespace === this.namespace() && this.conversation?.id === conversation.id) {
        this.rows = await this.visibleRows(conversation.id);
        await this.refreshPeerRead(conversation);
      }
    }
    if (this.page === 'lookup') { await this.refreshLookupForwards(); }
    const me = await this.api().request<User>('/me');
    if (namespace !== this.namespace()) { return; }
    this.me = me;
    if ((this.me.avatarThumbnailURL ?? '') !== this.ownAvatarRef) { await this.loadOwnAvatar(); }
    const scope = this.operationNamespace();
    const avatar = await this.store.value(scope, 'avatar');
    if (scope === this.operationNamespace()) {
      this.avatarPending = Boolean(avatar) && !this.avatarTransfer?.discarded;
      this.reconcileAvatarCancellations(scope).catch(() => {});
    }
  }
  private refreshContactDirectory(force: boolean = false): Promise<void> {
    const namespace = this.namespace();
    const family = this.auth?.currentFamily();
    if (!this.token || !family) { return Promise.resolve(); }
    const scope = namespace + '|' + family;
    if (!force && this.contactDirectoryRead && this.contactDirectoryScope === scope) { return this.contactDirectoryRead; }
    const generation = ++this.contactDirectoryGeneration;
    const current = (): boolean => generation === this.contactDirectoryGeneration &&
      namespace === this.namespace() && family === this.auth?.currentFamily();
    const refresh = async (): Promise<void> => {
      try {
        const contacts = await this.api().request<ContactsResult>('/contacts');
        if (!current()) { return; }
        this.reconcileContactAvatars(contacts.items);
        this.people = contacts.items;
        const revision = this.starredContactRevision;
        const value = await this.store.value(namespace, 'contact-stars');
        if (!current()) { return; }
        if (this.starredContactRevision === revision) {
          this.starredContactIds = value ? JSON.parse(value) as string[] : [];
        }
        this.requests = contacts.requests.filter((row: ContactRequest) => Rules.incoming(row, this.userId));
      } catch (error) {
        if (current()) { hilog.warn(0x0000, 'JobsIM', '%{private}s', (error as Error).message); }
      } finally {
        if (current()) { this.contactDirectoryRead = undefined; }
      }
    };
    const pending = Promise.resolve().then(refresh);
    this.contactDirectoryScope = scope;
    this.contactDirectoryRead = pending;
    return pending;
  }
  // 消息页每次提交新的可见快照时，一并消费该会话的本地角标。手动标记与云端回执仍独立。
  private async readVisibleChat(conversation: Conversation, namespace: string): Promise<void> {
    if (this.conversation?.id !== conversation.id || this.page !== 'chats' || conversation.state === 'local_only' ||
        namespace !== this.namespace() || !this.appVisible || !this.foregroundVisible || this.syncRestricted) { return; }
    const id = conversation.id;
    const identity = this.syncIdentity();
    await this.syncData.readLocal(identity, id);
    if (namespace !== this.namespace()) { return; }
    this.mentionUnread[id] = 0;
    this.unread[id] = 0;
    await this.refreshMessageBadge();
  }

  private async open(conversation: Conversation): Promise<void> {
    this.lookupFocusId = '';
    this.resetChatDrag();
    this.unsuspendChat(conversation.id);
    const changing = this.conversation?.id !== conversation.id;
    if (changing) { this.resetChatPanels(); this.chatVideoMarks = []; }
    this.conversation = conversation;
    if (changing) { this.observedVisible.clear(); this.cloudReplyVersion = ''; this.draftRevision++; }
    if (conversation.state === 'local_only') { this.rows = await this.chatRows(await this.syncData.retained(this.syncIdentity(), conversation.id)); this.historyMore = false; this.draft = ''; return; }
    const namespace = this.namespace();
    if (changing) {
      await this.draftTail;
      const stored = await this.store.value(namespace, 'draft:' + conversation.id, false);
      const draft: DraftState = stored.length > 0 ? JSON.parse(stored) as DraftState : { text: '', replyId: '' };
      this.draft = draft.text; this.replyId = draft.replyId; this.editId = draft.editId ?? ''; this.editVersion = draft.editVersion ?? '';
      this.mentionedUserIds = draft.mentionedUserIds ?? []; this.mentionAll = draft.mentionAll ?? false;
      this.announcement = undefined; this.announcementCandidate = undefined; this.announcementPending = false; this.announcementRejected = false;
    }
    for (const cached of await this.store.list(namespace, conversation.id, false)) { if (cached.forwarded) { await this.clearForwardSidecar(cached.id); } }
    await this.store.maskForwards(namespace, conversation.id);
    const rows = await this.visibleRows(conversation.id);
    if (namespace !== this.namespace() || this.conversation?.id !== conversation.id) { return; }
    this.rows = rows;
    await this.readVisibleChat(conversation, namespace);
    await this.store.setValue(namespace, 'unread:' + conversation.id, '0', false);
    if (changing) { await this.loadChatVideoMarks(namespace, conversation.id); }
    if (namespace !== this.namespace() || this.conversation?.id !== conversation.id) { return; }
    await this.syncConversation(conversation);
  }
  private async syncConversation(conversation: Conversation): Promise<void> {
    const namespace = this.namespace();
    if (conversation.state === 'local_only') { this.rows = await this.chatRows(await this.syncData.retained(this.syncIdentity(), conversation.id)); this.historyMore = false; return; }
    await this.ensureSync().run();
    if (namespace !== this.namespace()) { return; }
    this.forwardViews.clear();
    this.syncRestricted = false;
    this.historyMore = this.synchronizer?.hasMore ?? false;
    await this.refreshForwardProjections(conversation);
    if (this.conversation?.id === conversation.id) {
      const rows = await this.visibleRows(conversation.id);
      if (namespace !== this.namespace() || this.conversation?.id !== conversation.id) { return; }
      this.rows = rows;
      await this.readVisibleChat(conversation, namespace);
      await this.refreshPeerRead(conversation);
    }
  }
  private async visibleRows(conversation: string): Promise<Message[]> {
    const rows = await this.chatRows(await this.store.list(this.namespace(), conversation, false));
    return rows.map((row: Message) => { const projection = this.forwardViews.get(row.id); return projection && projection.version === row.version && projection.contentVersion === row.contentVersion && !row.deleted ? projection : row; });
  }
  private async loadRemainingHistory(): Promise<void> {
    const conversation = this.conversation;
    if (!conversation) { return; }
    await this.syncConversation(conversation);
  }
  private async submit(row: Message, checkOriginal: boolean = true): Promise<void> {
    if (this.sendingMessageIDs.includes(row.clientMsgId)) { return; }
    this.sendingMessageIDs = this.sendingMessageIDs.concat([row.clientMsgId]);
    try {
      await this.submitPendingMessage(row, checkOriginal);
    } finally {
      this.sendingMessageIDs = this.sendingMessageIDs.filter((id: string) => id !== row.clientMsgId);
    }
  }

  private async submitPendingMessage(row: Message, checkOriginal: boolean): Promise<void> {
    if (this.conversation?.state === 'local_only' || row.state !== 'pending' || row.restoreEpoch !== this.restoreEpoch) { return; }
    const namespace = this.namespace();
    const owner = this.auth?.stamp();
    const current = (): boolean => Boolean(owner) && owner === this.auth?.stamp() && namespace === this.namespace();
    const updateRows = async (): Promise<void> => {
      if (!current() || this.conversation?.id !== row.conversationId) { return; }
      const rows = await this.visibleRows(row.conversationId);
      if (current() && this.conversation?.id === row.conversationId) { this.rows = rows; }
    };
    const original = (await this.store.list(namespace, row.conversationId, false)).find((value: Message) => value.id === row.id && value.clientMsgId === row.clientMsgId);
    if (!original || original.state !== 'pending' || !current() ||
        original.senderId !== this.userId || original.restoreEpoch !== this.restoreEpoch ||
        original.conversationId !== row.conversationId || !original.text.startsWith('JIM1.')) { return; }
    await this.secureChat().verifyOriginal(Rules.outgoingBody(original), original.conversationId, original.clientMsgId);
    if (!current()) { return; }
    row = original;
    const bootstrap = await this.verifyEpoch();
    if (!bootstrap || !current()) { return; }
    const synchronizer = this.ensureSync();
    let result: Message;
    try {
      if (checkOriginal || row.sendAttempted) {
        try {
          if (!await synchronizer.resolve(row.clientMsgId)) { throw new Error('SYNC_ORIGINAL_BODY_CHANGED'); }
          await synchronizer.run();
          await updateRows();
          return;
        }
        catch (error) { if (!(error instanceof ApiFailure) || error.status !== 404 || error.code !== 'MESSAGE_RESULT_NOT_FOUND') { throw error as Error; } }
      }
      if (!current()) { return; }
      await this.syncData.ready(this.syncIdentity());
      if (!current()) { return; }
      if (!bootstrap.features?.e2ee_jim1) { throw new Error('E2EE_REQUIRED'); }
      if (!row.sendAdmission || !Rules.admissionSupported(bootstrap, this.deploymentId) ||
          (row.type === 'forward' && bootstrap.features?.forwarding !== true) ||
          (row.mentionAll === true && !Rules.roleAdmissionSupported(bootstrap, this.deploymentId)) ||
          ((row.mentionAll === true || (row.mentionedUserIds?.length ?? 0) > 0) && bootstrap.features?.mentions !== true)) {
        throw new ApiFailure(409, 'SEND_ADMISSION_CHANGED');
      }
      row.sendAttempted = true;
      await this.store.put(namespace, row, false);
      if (!current()) { return; }
      await this.syncData.ready(this.syncIdentity());
      if (!current()) { return; }
      result = await this.api().request<Message>('/conversations/' + row.conversationId + '/messages', http.RequestMethod.POST, Rules.outgoingBody(row));
    } catch (error) {
      if (current() && (Rules.permanentMentionRejection(String(error)) ||
          Rules.permanentForwardRejection(String(error)) ||
          (error instanceof ApiFailure && ['NOT_A_MEMBER', 'HISTORY_NOT_ALLOWED', 'E2EE_ROSTER_CHANGED', 'E2EE_SIGNATURE_INVALID'].includes(error.code)))) {
        row.state = 'frozen'; row.freezeReason = String(error);
        await this.store.put(namespace, row, false);
        await updateRows();
        throw new Error(this.t('admissionChanged'));
      }
      throw error as Error;
    }
    if (!current()) { return; }
    if (!result.deleted && !result.contentUnavailable && result.text !== row.text) { throw new Error('E2EE_SIGNATURE'); }
    if (result.senderId !== row.senderId || result.clientMsgId !== row.clientMsgId || result.conversationId !== row.conversationId) { throw new Error('Original result scope mismatch'); }
    if (!await synchronizer.resolve(row.clientMsgId)) { throw new Error('SYNC_ORIGINAL_BODY_CHANGED'); }
    await synchronizer.run();
    await updateRows();
  }
  private async selectForward(row: Message): Promise<void> {
    const namespace = this.namespace();
    const identity = this.syncIdentity(); const guard = await this.syncData.ready(identity); const life = this.syncLife;
    await this.verifyEpoch();
    if (!this.forwardingSupported) { throw new Error(this.t('featureUnavailable')); }
    const source = await this.api().request<Message>('/messages/' + encodeURIComponent(row.id));
    if (namespace !== this.namespace() || life !== this.syncLife || !await this.syncData.canShow(identity, guard, row.id)) { return; }
    SyncRules.message(JSON.stringify(source));
    if (source.id !== row.id || source.conversationId !== row.conversationId) { throw new Error('SYNC_ROUTE_MISMATCH'); }
    if (Rules.sourceContentVersion(source) !== Rules.sourceContentVersion(row)) {
      await this.store.put(namespace, source, false);
      this.rows = this.rows.map((value: Message) => value.id === source.id ? source : value);
      throw new Error(this.t('forwardSourceUpdated'));
    }
    if (!source.forwardAdmission || !source.contentVersion) { throw new Error(this.t('featureUnavailable')); }
    this.forwardSource = source; this.page = 'forward';
  }
  private async forwardTo(target: Conversation): Promise<void> {
    const source = this.forwardSource;
    if (!source) { return; }
    const namespace = this.namespace();
    const current = await this.api().request<Conversation>('/conversations/' + encodeURIComponent(target.id));
    if (namespace !== this.namespace()) { return; }
    const existing = await this.store.list(namespace, current.id, false);
    if (existing.some((row: Message) => row.type === 'forward' && row.forwardOfId === source.id && row.state === 'pending')) { throw new Error(this.t('pending')); }
    const id = util.generateRandomUUID(true);
    const row = Rules.forwardIntent(source, current, this.userId, this.restoreEpoch, id, new Date().toISOString());
    await this.store.put(namespace, row, false);
    this.page = 'chats'; this.forwardSource = undefined;
    await this.open(current);
    await this.submit(row, false);
  }
  private async refreshForwardProjections(conversation: Conversation): Promise<void> {
    const namespace = this.namespace();
    const identity = this.syncIdentity(); const guard = await this.syncData.ready(identity); const life = this.syncLife;
    const rows = (await this.store.list(namespace, conversation.id, false)).filter((row: Message) => row.forwarded && row.state !== 'pending' && row.state !== 'frozen' && !row.deleted);
    const key = 'forward-review:' + conversation.id;
    const start = rows.length > 0 ? Number(await this.store.value(namespace, key) || '0') % rows.length : 0;
    const batch = rows.slice(start).concat(rows.slice(0, start)).slice(0, 20);
    for (const cached of batch) {
      let projection: Message;
      try {
        projection = await this.api().request<Message>('/messages/' + encodeURIComponent(cached.id));
        if (projection.id !== cached.id || projection.conversationId !== conversation.id) { throw new Error('Forward scope mismatch'); }
      } catch (error) {
        projection = Rules.unavailableForward(cached);
        if (String(error).includes('HTTP 401') || String(error).includes('RESTORE_EPOCH_CHANGED')) { throw error as Error; }
      }
      if (namespace !== this.namespace() || life !== this.syncLife || !await this.syncData.canShow(identity, guard, cached.id)) { this.forwardViews.delete(cached.id); continue; }
      SyncRules.message(JSON.stringify(projection));
      if (projection.forwardUnavailable || projection.deleted || projection.contentUnavailable) { await this.clearForwardSidecar(cached.id); }
      await this.store.put(namespace, projection, false);
      this.forwardViews.set(projection.id, projection);
      this.lookupRows = this.lookupRows.map((row: Message) => row.id === projection.id ? projection : row);
    }
    await this.store.setValue(namespace, key, String(start + batch.length));
  }
  private async refreshLookupForwards(): Promise<void> {
    const namespace = this.namespace();
    const identity = this.syncIdentity(); const guard = await this.syncData.ready(identity); const life = this.syncLife;
    const forwards = this.lookupRows.filter((row: Message) => row.forwarded && !row.deleted);
    const start = forwards.length > 0 ? Number(await this.store.value(namespace, 'lookup-forward-review') || '0') % forwards.length : 0;
    for (const cached of forwards.slice(start).concat(forwards.slice(0, start)).slice(0, 20)) {
      let projection: Message;
      try { projection = await this.api().request<Message>('/messages/' + encodeURIComponent(cached.id)); }
      catch (error) { projection = Rules.unavailableForward(cached); }
      if (namespace !== this.namespace() || this.page !== 'lookup' || life !== this.syncLife || !await this.syncData.canShow(identity, guard, cached.id)) { return; }
      if (projection.id !== cached.id || projection.conversationId !== cached.conversationId) { projection = Rules.unavailableForward(cached); }
      SyncRules.message(JSON.stringify(projection));
      this.lookupRows = this.lookupRows.map((row: Message) => row.id === cached.id ? projection : row);
    }
    await this.store.setValue(namespace, 'lookup-forward-review', String(start + 20));
  }
  private async clearForwardSidecar(id: string): Promise<void> {
    const key = 'forward-sidecar:' + id;
    const path = await this.store.value(this.namespace(), key);
    const prefix = (getContext(this) as common.UIAbilityContext).cacheDir + '/attachment-';
    if (path.startsWith(prefix) && !path.includes('..')) { try { fs.unlinkSync(path); } catch (_) {} }
    await this.store.setValue(this.namespace(), key, '');
  }
  private async submitComposerText(): Promise<void> {
    if (this.sendingText || !this.draft.trim()) { return; }
    const namespace = this.namespace();
    this.sendingText = true;
    this.emojiTab = '';
    try { await this.send(); }
    catch (error) {
      if (namespace === this.namespace()) { this.setInfo((error as Error).message, 'raw'); }
    } finally { this.sendingText = false; }
  }
  private async send(type: string = 'text', attachmentId: string = '', name: string = '', original?: Conversation,
    preserveDraft: boolean = false, clientId: string = '', queued?: () => void): Promise<void> {
    let conversation = original ?? this.conversation;
    const namespace = this.namespace();
    if (!conversation || !Rules.writable(conversation) ||
        (this.draft.length === 0 && attachmentId.length === 0 && name.length === 0)) { return; }
    if (type !== 'text' || attachmentId || (!preserveDraft && this.editId)) { throw new Error(this.t('featureUnavailable')); }
    const stamp = this.auth?.stamp();
    const revision = this.draftRevision;
    if (!conversation.sendAdmission && this.sendAdmissionSupported) {
      const id = conversation.id;
      const detail = await this.api().request<Conversation>('/conversations/' + encodeURIComponent(id));
      if (namespace !== this.namespace() || stamp !== this.auth?.stamp() ||
          this.conversation?.id !== id || (!preserveDraft && revision !== this.draftRevision)) { return; }
      if (detail.id !== id) { throw new Error(this.t('admissionUnsupported')); }
      this.conversation = detail;
      if (!Rules.writable(detail)) { return; }
      conversation = detail;
    }
    const credential = this.auth?.passwordOwner();
    if (!credential || Date.parse(credential.idleExpiresAt) <= Date.now() ||
        Date.parse(credential.absoluteExpiresAt) <= Date.now() ||
        this.passwordPaused() || this.deletionPaused() || !this.sendAdmissionSupported || !conversation.sendAdmission) {
      throw new Error(this.t('admissionUnsupported'));
    }
    await this.syncData.ready(this.syncIdentity());
    await this.draftTail;
    if (namespace !== this.namespace() || stamp !== this.auth?.stamp() ||
        this.conversation?.id !== conversation.id || (!preserveDraft && revision !== this.draftRevision)) { return; }
    if (!preserveDraft && (this.mentionAll || this.mentionedUserIds.length > 0) && !this.mentionsSupported) {
      throw new Error(this.t('featureUnavailable'));
    }
    const id = clientId || util.generateRandomUUID(true);
    const row: Message = { id: id, conversationId: conversation.id, senderId: this.userId, clientMsgId: id, type: type, text: name.length > 0 ? name : this.draft, replyToId: preserveDraft ? '' : this.replyId, attachmentId: attachmentId, createdAt: new Date().toISOString(), version: '1', sequence: '0', deleted: false, pinned: false, favorite: false, reactions: [], state: 'pending', restoreEpoch: this.restoreEpoch, sendAdmission: conversation.sendAdmission, mentionedUserIds: !preserveDraft && this.mentionedUserIds.length > 0 ? this.mentionedUserIds.slice() : undefined, mentionAll: !preserveDraft && this.mentionAll ? true : undefined };
    row.text = await this.secureChat().seal(this.api(),conversation,id,row.text);
    if (namespace !== this.namespace() || stamp !== this.auth?.stamp() ||
        this.conversation?.id !== conversation.id || (!preserveDraft && revision !== this.draftRevision)) { return; }
    await this.store.enqueue(namespace, row, !preserveDraft);
    queued?.();
    if (namespace !== this.namespace() || stamp !== this.auth?.stamp() || this.conversation?.id !== conversation.id) { return; }
    const visible = await this.chatRows([row]);
    if (namespace !== this.namespace() || stamp !== this.auth?.stamp() || this.conversation?.id !== conversation.id) { return; }
    this.rows = this.rows.concat(visible);
    if (!preserveDraft && revision === this.draftRevision) {
      this.draft = ''; this.replyId = ''; this.mentionedUserIds = []; this.mentionAll = false; this.draftRevision++;
    }
    await this.submit(row, false);
  }
  private resetChatPanels(): void {
    this.showKeys = false; this.roomDevices = []; this.verifiedRoom = ''; this.keyDevices = [];
    this.chatTools = false;
    if (this.chatTailTimer >= 0) { clearTimeout(this.chatTailTimer); this.chatTailTimer = -1; }
    this.followChatTail = true;
    this.emojiTab = '';
    this.voiceMode = false;
    this.resetVoice(false);
    this.peerReadIDs = [];
    this.visibleOutgoing.clear();
    this.closeRecall();
    this.audioDurationScope++;
    this.audioDurations = {};
    this.audioDurationLoading.clear();
    this.resetChatVideo();
  }

  private async beginVoice(): Promise<void> {
    const conversation = this.conversation;
    if (!conversation || !Rules.writable(conversation) || this.voiceSession || this.editId) { return; }
    const context = getContext(this) as common.UIAbilityContext;
    const voice = new VoiceHold(context.cacheDir);
    const namespace = this.namespace();
    const current = (): boolean => this.voiceSession === voice && namespace === this.namespace() &&
      this.conversation?.id === conversation.id && this.appVisible && this.foregroundVisible;
    this.voiceSession = voice;
    try {
      const started = await voice.start(context, current, () => this.resetVoice(false));
      if (!started || !current()) {
        await voice.finish(false);
        if (this.voiceSession === voice) { this.voiceSession = undefined; }
        return;
      }
      this.voiceStartedAt = Date.now();
      this.voiceSeconds = 0;
      this.voiceSamples = new Array<number>(24).fill(0);
      this.voiceTimer = setInterval(() => {
        if (current()) { this.sampleVoice(voice); }
      }, 100);
    } catch (_) {
      await voice.finish(false);
      if (this.voiceSession === voice) { this.resetVoice(false); }
    }
  }

  private async sampleVoice(voice: VoiceHold): Promise<void> {
    this.voiceSeconds = Math.floor((Date.now() - this.voiceStartedAt) / 1000);
    if (this.voiceSeconds >= 300) { this.resetVoice(true); return; }
    if (this.voiceMeterBusy) { return; }
    this.voiceMeterBusy = true;
    try {
      const value = await voice.amplitude();
      if (this.voiceSession === voice) {
        this.voiceSamples = this.voiceSamples.slice(1).concat([value]);
      }
    } catch (_) {
      if (this.voiceSession === voice) { this.resetVoice(false); }
    } finally {
      this.voiceMeterBusy = false;
    }
  }

  private resetVoice(send: boolean): void {
    const voice = this.voiceSession;
    const recorded = this.voiceSeconds >= 0;
    const longEnough = recorded && Date.now() - this.voiceStartedAt >= 350;
    this.voiceSession = undefined;
    this.voiceSeconds = -1;
    this.voiceSamples = [];
    if (this.voiceTimer >= 0) { clearInterval(this.voiceTimer); this.voiceTimer = -1; }
    // A recorder still preparing owns its own cleanup when it detects the released gesture.
    if (!voice || !recorded) { return; }
    if (send && longEnough) {
      const conversation = this.conversation;
      const namespace = this.namespace();
      const owner = this.auth?.stamp();
      const recordedDuration = Math.max(1, Math.round((Date.now() - this.voiceStartedAt) / 1000));
      const current = (): boolean => namespace === this.namespace() && owner === this.auth?.stamp() &&
        this.conversation?.id === conversation?.id && this.appVisible && this.foregroundVisible;
      this.run(async () => {
        try {
          await voice.finish(true);
          if (!conversation || !current()) { return; }
          await this.send('text', '', ChatEncryption.file(voice.path, 'voice.m4a', 'audio/mp4'), conversation, true);
        } finally { voice.removeFile(); }
      });
    } else {
      voice.finish(false).catch(() => voice.removeFile());
    }
  }

  private leaveChat(): void {
    this.resetChatDrag();
    this.closeVideoCall();
    this.chatTools = false;
    this.resetChatPanels();
    this.conversation = undefined;
    this.rows = [];
    this.replyId = '';
  }

  private startVideoCall(incoming: boolean = false): void {
    const target = this.conversation;
    const family = this.auth?.currentFamily() ?? '';
    const stamp = this.namespace();
    const origin = this.base;
    if (this.videoCall || !target || !family || !this.canVideoCall() ||
        !/^https:\/\/(\[[0-9a-fA-F:]+\]|[a-zA-Z0-9.-]+)(?::[0-9]+)?$/.test(origin)) { return; }
    this.chatTools = false;
    this.resetChatPanels();
    this.videoCall = new VideoCallBridge(target.id, this.language, incoming, this.api(),
      () => this.canVideoCall() && this.conversation?.id === target.id && this.namespace() === stamp &&
        this.base === origin && this.auth?.currentFamily() === family && !!this.videoCall,
      () => this.closeVideoCall());
  }

  private closeVideoCall(): void {
    this.videoCall?.end();
    this.videoCall = undefined;
  }

  private canVideoCall(): boolean {
    const target = this.conversation;
    return this.videoCallsSupported && this.syncPollEnabled() && !this.offline && this.page === 'chats' &&
      target?.kind === 'direct' && Rules.writable(target);
  }

  private pollVideoCall(now: number): void {
    if (this.videoCall) {
      if (!this.videoCall.isCurrent()) { this.closeVideoCall(); }
      return;
    }
    if (!this.canVideoCall() || this.videoPollBusy || now < this.videoPollAt) { return; }
    const target = this.conversation?.id;
    const stamp = this.namespace();
    const family = this.auth?.currentFamily();
    this.videoPollAt = now + 2200;
    this.videoPollBusy = true;
    this.api().request<ActiveCall>('/calls/active').then((active: ActiveCall) => {
      const call = active.call;
      if (call?.direction !== 'incoming' || call.state !== 'ringing' || call.conversationId !== target ||
          this.conversation?.id !== target || this.namespace() !== stamp || this.auth?.currentFamily() !== family ||
          !this.canVideoCall() || call.id === this.openedIncomingCall || this.videoCall) { return; }
      this.openedIncomingCall = call.id;
      this.startVideoCall(true);
    }).catch(() => {}).finally(() => { this.videoPollBusy = false; });
  }

  private async toggleEmoji(): Promise<void> {
    if (this.emojiTab) { this.emojiTab = ''; return; }
    const namespace = this.namespace();
    const conversationID = this.conversation?.id;
    const family = this.auth?.currentFamily();
    const page = this.page;
    const value = await this.store.value(namespace, 'recent-emoji', false);
    if (namespace !== this.namespace() || family !== this.auth?.currentFamily() ||
        conversationID !== this.conversation?.id || page !== this.page || !this.foregroundVisible || !this.appVisible || this.emojiTab) { return; }
    const entries = value ? JSON.parse(value) as string[] : [];
    this.recentEmoji = entries.filter((entry: string) => this.emojiChoices.includes(entry)).slice(0, 24);
    this.emojiTab = this.recentEmoji.length > 0 ? 'recent' : 'all';
  }

  private async insertEmoji(emoji: string): Promise<void> {
    this.updateDraft(this.draft + emoji);
    this.recentEmoji = [emoji].concat(this.recentEmoji.filter((entry: string) => entry !== emoji)).slice(0, 24);
    await this.store.setValue(this.namespace(), 'recent-emoji', JSON.stringify(this.recentEmoji), false);
  }

  private isSentMessage(row: Message): boolean {
    return row.senderId === this.userId && !row.deleted && row.state !== 'pending' && row.state !== 'frozen' &&
      SyncRules.uuid(row.id);
  }

  private async refreshPeerRead(conversation: Conversation): Promise<void> {
    if (!this.peerReceiptsSupported || conversation.kind !== 'direct' ||
        !Rules.writable(conversation) || !this.foregroundVisible || !this.appVisible ||
        this.conversation?.id !== conversation.id || this.page !== 'chats') {
      this.peerReadIDs = [];
      return;
    }
    const namespace = this.namespace();
    const life = this.syncLife;
    const ids = this.rows.filter((row: Message) => row.conversationId === conversation.id &&
      this.isSentMessage(row) && !row.contentUnavailable && !row.forwardUnavailable && this.visibleOutgoing.has(row.id))
      .slice(-200).map((row: Message) => row.id);
    let confirmed: string[] = [];
    if (ids.length > 0) {
      try {
        const result = await this.api().request<PeerReadReceipts>('/conversations/' + conversation.id + '/read-receipts',
          'POST', JSON.stringify({ messageIds: ids }));
        if (result.readMessageIds.every((id: string) => ids.includes(id))) { confirmed = result.readMessageIds; }
      } catch (_) {}
    }
    if (namespace === this.namespace() && life === this.syncLife && this.conversation?.id === conversation.id &&
        this.foregroundVisible && this.appVisible && this.page === 'chats') {
      this.peerReadIDs = confirmed;
    }
  }

  private secondsLabel(seconds: number): string {
    return Math.floor(seconds / 60).toString() + ':' + (seconds % 60).toString().padStart(2, '0');
  }

  private messageTime(value: string): string {
    const time = new Date(value);
    if (!Number.isFinite(time.getTime())) { return ''; }
    return [time.getHours(), time.getMinutes(), time.getSeconds()]
      .map((part: number) => part.toString().padStart(2, '0')).join(':');
  }

  private recallRemaining(row: Message): number {
    return Math.max(0, Math.ceil((Date.parse(row.createdAt) + 300000 - Date.now()) / 1000)) || 0;
  }

  private confirmRecall(row: Message): void {
    if (!this.isSentMessage(row) || this.conversation?.id !== row.conversationId) { return; }
    this.closeRecall();
    this.recallSeconds = this.recallRemaining(row);
    if (this.recallSeconds === 0) { return; }
    this.emojiTab = '';
    this.recallTarget = row;
    this.recallTimer = setInterval(() => {
      this.recallSeconds = this.recallRemaining(row);
      if (this.recallSeconds === 0 && this.recallTimer >= 0) {
        clearInterval(this.recallTimer);
        this.recallTimer = -1;
      }
    }, 250);
  }

  private closeRecall(): void {
    if (this.recallTimer >= 0) { clearInterval(this.recallTimer); this.recallTimer = -1; }
    this.recallTarget = undefined;
  }

  // ForEach 保持消息 ID 不变，独立更新收藏按钮，避免重新创建正在播放的媒体。
  private refreshFavoriteState(): void {
    const ids = Rules.favoriteIDs(this.rows);
    if (ids.size === this.favoriteIDs.size && Array.from(ids).every((id: string) => this.favoriteIDs.has(id))) { return; }
    this.favoriteIDs = ids;
  }

  private async messageAction(row: Message, action: string): Promise<void> {
    if (this.conversation?.state === 'local_only') { return; }
    if (this.conversation && !Rules.writable(this.conversation) && action !== 'favorite') { return; }
    if (action === 'forward' || action === 'edit') { throw new Error(this.t('featureUnavailable')); }
    if (action === 'reply') { this.replyId = row.id; this.cloudReplyVersion = row.contentVersion ?? ''; this.persistDraft(); return; }
    if (action === 'retry') { await this.submit(row); return; }
    let copy = JSON.parse(JSON.stringify(row)) as Message;
    let method = http.RequestMethod.POST;
    let tail = '';
    if (action === 'pin') { copy.pinned = !copy.pinned; method = copy.pinned ? http.RequestMethod.PUT : http.RequestMethod.DELETE; tail = '/pin'; }
    if (action === 'favorite') { copy.favorite = !this.favoriteIDs.has(row.id); method = copy.favorite ? http.RequestMethod.PUT : http.RequestMethod.DELETE; tail = '/favorite'; }
    if (action === 'retract') {
      if (this.conversation?.id !== row.conversationId || !this.isSentMessage(row) || this.recallRemaining(row) === 0) { return; }
      copy.deleted = true; copy.text = ''; method = http.RequestMethod.DELETE;
    }
    if (action === 'react') {
      const removing = row.reactions.some((reaction: Reaction) => reaction.emoji === '👍' && reaction.userId === this.userId);
      copy.reactions = removing ? row.reactions.filter((reaction: Reaction) => !(reaction.emoji === '👍' && reaction.userId === this.userId)) : row.reactions.concat([{ emoji: '👍', userId: this.userId }]);
      tail = removing ? '/reactions/' + encodeURIComponent('👍') : '/reactions'; method = removing ? http.RequestMethod.DELETE : http.RequestMethod.POST;
    }
    const namespace = this.namespace();
    const identity = this.syncIdentity(); const guard = await this.syncData.ready(identity); const life = this.syncLife;
    copy = await this.api().request<Message>('/messages/' + row.id + tail, method, JSON.stringify({ emoji: '👍' }));
    SyncRules.message(JSON.stringify(copy));
    if (copy.id !== row.id || copy.conversationId !== row.conversationId) { throw new Error('SYNC_ROUTE_MISMATCH'); }
    if (namespace !== this.namespace() || life !== this.syncLife || !await this.syncData.canShow(identity, guard, row.id)) { return; }
    await this.store.put(this.namespace(), copy, false);
    await this.drainSyncCleanup();
    if (namespace !== this.namespace() || this.conversation?.id !== row.conversationId) { return; }
    const visible = await this.visibleRows(row.conversationId);
    if (namespace !== this.namespace() || this.conversation?.id !== row.conversationId) { return; }
    if (action === 'favorite') {
      const index = this.rows.findIndex((item: Message) => item.id === row.id);
      const saved = visible.find((item: Message) => item.id === row.id);
      if (index >= 0 && saved) {
        this.rows[index] = saved;
        return;
      }
    }
    this.rows = visible;
  }
  private async attach(): Promise<void> {
    const conversation = this.conversation;
    const namespace = this.namespace();
    if (!conversation) { return; }
    if (this.conversation && !Rules.writable(this.conversation)) { return; }
    const context = getContext(this) as common.UIAbilityContext;
    const options = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    const uris = await new picker.DocumentViewPicker(context).select(options);
    if (uris.length === 0) { return; }
    if (namespace !== this.namespace() || this.conversation?.id !== conversation.id) { return; }
    await this.send('text', '', ChatEncryption.file(uris[0], '', 'application/octet-stream'), conversation, true);
  }
  private chatVideoFile(id: string): string {
    const context = getContext(this) as common.UIAbilityContext;
    return context.filesDir + '/chat-video-pending-' + id + '.jpg';
  }

  private writeChatVideoFrame(path: string, bytes: ArrayBuffer): void {
    const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try {
      if (fs.writeSync(file.fd, bytes) !== bytes.byteLength) { throw new Error('VIDEO_FRAME_INCOMPLETE'); }
    } finally { fs.closeSync(file); }
  }

  private removeChatVideoFile(path: string): void {
    try { fs.unlinkSync(path); } catch (_) {}
  }

  private async loadChatVideoMarks(namespace: string, conversation: string): Promise<void> {
    const value = await this.store.value(namespace, 'chat-video:' + conversation);
    if (namespace !== this.namespace() || conversation !== this.conversation?.id) { return; }
    const marks = value ? JSON.parse(value) as ChatVideoMark[] : [];
    this.chatVideoMarks = marks.filter((mark: ChatVideoMark) => /^[0-9a-f-]{36}$/i.test(mark.id) &&
      !this.rows.some((row: Message) => row.clientMsgId === mark.id));
  }

  private resetChatVideo(): void {
    this.chatVideoScope++;
    this.chatVideoUpload = undefined;
    this.chatVideoActiveId = '';
    this.chatVideoProgress = 0;
    this.chatVideoPaused = false;
    for (const path of Object.values(this.chatVideoFrames)) { this.removeChatVideoFile(path); }
    this.chatVideoFrames = {};
    this.chatVideoFrameLoading.clear();
  }

  private async chooseChatVideo(): Promise<void> {
    const conversation = this.conversation;
    const namespace = this.namespace();
    const stamp = this.auth?.stamp();
    const family = this.auth?.currentFamily() ?? '';
    if (!conversation || !Rules.writable(conversation) || !stamp || !family ||
        this.chatVideoUpload || this.chatVideoSelecting) { return; }
    const current = (): boolean => namespace === this.namespace() && stamp === this.auth?.stamp() &&
      this.conversation?.id === conversation.id && this.page === 'chats';
    this.chatVideoSelecting = true;
    let job: ChatVideoUpload | undefined;
    try {
      const options = new photoAccessHelper.PhotoSelectOptions();
      options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.VIDEO_TYPE;
      options.maxSelectNumber = 1;
      const selection = await new photoAccessHelper.PhotoViewPicker().select(options);
      if (!current() || selection.photoUris.length === 0) { return; }
      await this.send('text', '', ChatEncryption.file(selection.photoUris[0], 'video.mp4', 'video/mp4'), conversation, true);
    } catch (error) {
      if (!job && current()) { this.setInfo((error as Error).message, 'raw'); }
    } finally {
      this.chatVideoSelecting = false;
      if (this.chatVideoUpload === job) {
        this.chatVideoUpload = undefined;
        this.chatVideoActiveId = '';
        this.chatVideoPaused = false;
      }
    }
  }

  private toggleChatVideoUpload(id: string): void {
    const job = this.chatVideoUpload;
    if (!job || job.id !== id) { return; }
    job.paused = !job.paused;
    this.chatVideoPaused = job.paused;
  }

  private rememberChatAudioDuration(resource: string, duration: number): void {
    if (duration <= 0) { return; }
    const durations = JSON.parse(JSON.stringify(this.audioDurations)) as Record<string, number>;
    durations[resource] = duration;
    this.audioDurations = durations;
  }

  private async loadChatAudioDuration(row: Message): Promise<void> {
    const resource = Rules.forwardPath(row);
    if (!resource || this.conversation?.state === 'local_only' || this.audioDurations[resource] ||
        this.audioDurationLoading.has(resource) || this.audioDurationLoading.size >= 4) { return; }
    const context = getContext(this) as common.UIAbilityContext;
    const path = context.cacheDir + '/chat-audio-metadata-' + util.generateRandomUUID(true);
    const namespace = this.namespace();
    const identity = this.syncIdentity();
    const scope = this.audioDurationScope;
    const life = this.syncLife;
    const current = (): boolean => namespace === this.namespace() && life === this.syncLife &&
      scope === this.audioDurationScope && this.conversation?.id === row.conversationId &&
      this.rows.some((item: Message) => item.id === row.id && Rules.forwardPath(item) === resource);
    this.audioDurationLoading.add(resource);
    try {
      const guard = await this.syncData.ready(identity);
      if (!current()) { return; }
      const result = await this.api().download(resource);
      if (!current() || !result.contentType.startsWith('audio/')) { return; }
      this.writeChatVideoFrame(path, result.data);
      const duration = await audioDuration(path);
      if (current() && await this.syncData.canShow(identity, guard, row.id) && current()) {
        this.rememberChatAudioDuration(resource, duration);
      }
    } catch (_) {} finally {
      this.removeChatVideoFile(path);
      if (scope === this.audioDurationScope) { this.audioDurationLoading.delete(resource); }
    }
  }

  private async loadChatVideoFrame(row: Message): Promise<void> {
    const resource = Rules.forwardPath(row);
    if (!resource || this.conversation?.state === 'local_only' || this.chatVideoFrames[row.id] ||
        this.chatVideoFrameLoading.has(row.id) || this.chatVideoFrameLoading.size >= 4) { return; }
    const namespace = this.namespace();
    const scope = this.chatVideoScope;
    const life = this.syncLife;
    const identity = this.syncIdentity();
    this.chatVideoFrameLoading.add(row.id);
    const context = getContext(this) as common.UIAbilityContext;
    const base = context.cacheDir + '/attachment-video-frame-' + util.generateRandomUUID(true);
    const frame = base + '.jpg';
    const source = base + '.video';
    const current = (): boolean => namespace === this.namespace() && scope === this.chatVideoScope &&
      life === this.syncLife && this.conversation?.id === row.conversationId &&
      this.rows.some((item: Message) => item.id === row.id && Rules.forwardPath(item) === resource);
    try {
      const guard = await this.syncData.ready(identity);
      const transport = this.api();
      let cover: ArrayBuffer | undefined;
      if (!row.forwarded) {
        try {
          const result = await transport.download(resource + '/poster');
          if (result.contentType.split(';')[0] === 'image/jpeg') { cover = result.data; }
        } catch (error) {
          if (!(error instanceof ApiFailure) || error.status !== 404) { return; }
        }
      }
      if (!cover && current()) {
        await transport.downloadChatVideo(resource, source, current);
        cover = await chatVideoPoster(source, fs.statSync(source).size);
      }
      if (!cover || !current() || !await this.syncData.canShow(identity, guard, row.id) || !current()) { return; }
      this.writeChatVideoFrame(frame, cover);
      await this.syncData.rememberSidecar(identity, guard, row.id, frame, true);
      if (!current() || !await this.syncData.canShow(identity, guard, row.id) || !current()) { return; }
      const frames = JSON.parse(JSON.stringify(this.chatVideoFrames)) as Record<string, string>;
      frames[row.id] = frame;
      this.chatVideoFrames = frames;
    } catch (_) {} finally {
      if (scope === this.chatVideoScope) { this.chatVideoFrameLoading.delete(row.id); }
      if (this.chatVideoFrames[row.id] !== frame) { this.removeChatVideoFile(frame); }
      this.removeChatVideoFile(source);
    }
  }

  private async searchPeople(): Promise<void> {
    this.results = (await this.api().request<UserList>('/users?q=' + encodeURIComponent(this.query))).items;
  }
  private async showLookup(kind: string, scoped: boolean = false): Promise<void> {
    this.lookupScope = scoped ? (this.conversation?.id ?? '') : '';
    this.lookupKind = kind; this.lookupRows = []; this.lookupCursor = ''; this.lookupMore = false;
    this.lookupQuery = ''; this.lookupSubmitted = '';
    this.conversation = undefined; this.page = 'lookup';
    if (kind === 'favorites') { await this.loadLookup(); }
  }
  private async loadLookup(append: boolean = false): Promise<void> {
    const namespace = this.namespace();
    const identity = this.syncIdentity(); const guard = await this.syncData.ready(identity); const life = this.syncLife;
    const kind = this.lookupKind;
    const query = append ? this.lookupSubmitted : this.lookupQuery.trim();
    if (kind === 'search' && query.length === 0) { return; }
    let page: LookupPage;
    try {
      if (kind === 'search') {
        const found: Message[] = [];
        for (const room of this.conversations) {
          if (this.lookupScope && this.lookupScope !== room.id) { continue; }
          if (namespace !== this.namespace() || life !== this.syncLife) { return; }
          for (const row of await this.visibleRows(room.id)) {
            if (!row.deleted && !row.contentUnavailable && row.state !== 'pending' && row.state !== 'frozen' &&
                row.text.toLowerCase().includes(query.toLowerCase())) { found.push(row); }
          }
        }
        page = {items:found, cursor:'', hasMore:false};
      } else {
        page = await this.api().request<LookupPage>(Rules.lookupPath(kind, '', this.lookupScope, append ? this.lookupCursor : ''));
        page.items = await this.chatRows(page.items);
      }
      if (!Array.isArray(page.items) || typeof page.cursor !== 'string' || typeof page.hasMore !== 'boolean') { throw new Error('Invalid lookup page'); }
      if (namespace !== this.namespace() || kind !== this.lookupKind) { return; }
      if (identity) {
        const filtered: Message[] = [];
        for (const message of page.items) { SyncRules.message(JSON.stringify(message)); if (this.lookupScope && message.conversationId !== this.lookupScope) { throw new Error('SYNC_OBJECT_ID_MISMATCH'); } if (life !== this.syncLife) { return; } if (await this.syncData.canShow(identity, guard, message.id)) { filtered.push(message); } }
        page.items = filtered;
      }
      const combined = append ? this.lookupRows.concat(page.items) : page.items;
      const unique = new Map<string, Message>();
      combined.forEach((message: Message) => unique.set(message.id, message));
      this.lookupRows = Array.from(unique.values()); this.lookupCursor = page.cursor; this.lookupMore = page.hasMore; this.lookupSubmitted = query;
    } catch (error) {
      if (namespace !== this.namespace()) { return; }
      const reason = (error as Error).message;
      if (reason.includes('HTTP 401') || reason.includes('HTTP 403') || reason.includes('HTTP 404') || reason.includes('HTTP 409')) {
        this.lookupRows = []; this.lookupCursor = ''; this.lookupMore = false;
      }
      throw error as Error;
    }
  }
  private async openLookupSource(candidate: Message): Promise<void> {
    const namespace = this.namespace();
    const identity = this.syncIdentity(); const guard = await this.syncData.ready(identity); const life = this.syncLife;
    try {
      const conversation = await this.api().request<Conversation>('/conversations/' + encodeURIComponent(candidate.conversationId));
      const message = await this.api().request<Message>('/messages/' + encodeURIComponent(candidate.id));
      if (namespace !== this.namespace() || !conversation) { return; }
      if (conversation.id !== candidate.conversationId || message.id !== candidate.id || message.conversationId !== candidate.conversationId) { throw new Error('SYNC_OBJECT_ID_MISMATCH'); }
      if (identity) { SyncRules.message(JSON.stringify(message)); if (life !== this.syncLife || !await this.syncData.canShow(identity, guard, message.id)) { return; } }
      await this.store.put(namespace, message, false);
      if (!this.conversations.some((item: Conversation) => item.id === conversation.id)) { this.conversations = this.conversations.concat([conversation]); }
      this.page = 'chats'; this.query = '';
      await this.open(conversation);
      if (namespace === this.namespace()) { this.lookupFocusId = message.id; }
    } catch (error) {
      if (namespace === this.namespace()) { this.lookupRows = this.lookupRows.filter((message: Message) => message.id !== candidate.id); }
      throw error as Error;
    }
  }
  private async create(retry: boolean = false): Promise<void> {
    const namespace = this.namespace();
    const stamp = this.auth?.stamp();
    const current = (): boolean => namespace === this.namespace() && stamp === this.auth?.stamp();
    let draft: ConversationDraft = { kind: this.newGroup ? 'group' : 'direct', title: this.newTitle, memberIds: this.memberIds.split(',').map((id: string) => id.trim()).filter((id: string) => id.length > 0) };
    const previous = await this.store.value(this.operationNamespace(), 'operation:create-conversation');
    if (retry && previous.length > 0) { draft = JSON.parse((JSON.parse(previous) as PendingOperation).payload) as ConversationDraft; }
    if (!current()) { return; }
    const operation = await this.beginOperation('create-conversation', JSON.stringify(draft));
    if (!current()) { return; }
    const row = await this.api().request<Conversation>('/conversations', 'POST', JSON.stringify({ kind: draft.kind, title: draft.title, memberIds: draft.memberIds, requestId: operation.requestId }));
    if (!current()) { return; }
    await this.finishOperation('create-conversation');
    if (!current()) { return; }
    this.conversations = [row].concat(this.conversations.filter((item: Conversation) => item.id !== row.id));
    this.page = 'chats';
    await this.open(row);
  }
  private async beginOperation(key: string, payload: string): Promise<PendingOperation> {
    const old = await this.store.value(this.operationNamespace(), 'operation:' + key);
    if (old.length > 0) {
      const pending = JSON.parse(old) as PendingOperation;
      if (pending.payload !== payload) { throw new Error(this.t('resolvePending')); }
      return pending;
    }
    const pending: PendingOperation = { requestId: util.generateRandomUUID(true), payload: payload };
    await this.store.setValue(this.operationNamespace(), 'operation:' + key, JSON.stringify(pending));
    return pending;
  }
  private async finishOperation(key: string): Promise<void> {
    await this.store.setValue(this.operationNamespace(), 'operation:' + key, '');
  }
  private confirmChange(label: string, action: () => Promise<void>, detail: string = ''): void {
    const namespace = this.namespace();
    AlertDialog.show({
      title: this.t(label), message: this.t('confirmChange') + (detail.length > 0 ? '\n' + detail : ''),
      primaryButton: { value: this.t('cancel'), action: () => {} },
      secondaryButton: { value: this.t('continue'), action: () => { if (namespace === this.namespace()) { this.run(action); } } }
    });
  }
  private async directConversation(person: User): Promise<void> {
    const owner = this.presenceIdentity();
    let draft: ConversationDraft = { kind: 'direct', title: person.displayName, memberIds: [person.id] };
    const key = 'direct:' + person.id;
    const previous = await this.store.value(this.operationNamespace(), 'operation:' + key);
    if (previous.length > 0) { draft = JSON.parse((JSON.parse(previous) as PendingOperation).payload) as ConversationDraft; }
    const operation = await this.beginOperation(key, JSON.stringify(draft));
    const row = await this.api().request<Conversation>('/conversations', 'POST', JSON.stringify({ kind: draft.kind, title: draft.title, memberIds: draft.memberIds, requestId: operation.requestId }));
    if (!owner || owner !== this.presenceIdentity()) { return; }
    await this.finishOperation(key);
    if (owner !== this.presenceIdentity()) { return; }
    // A contact may create a new chat before the next conversation snapshot arrives.
    if (!this.selfViews[row.id]?.hidden && !this.conversations.some((current: Conversation) => current.id === row.id)) {
      this.conversations = [row].concat(this.conversations);
    }
    this.page = 'chats';
    await this.open(row);
  }
  private async contactAction(peer: string, action: string, profileCode: string = ''): Promise<void> {
    if (peer.length === 0 || peer === this.userId) { throw new Error(this.t('members')); }
    const key = action + ':' + peer;
    const operation = await this.beginOperation(key, JSON.stringify({ userId: peer }));
    if (action === 'add') {
      await this.api().request<Object>('/contacts/requests', 'POST', JSON.stringify({ userId: peer, requestId: operation.requestId,
        profileCode: profileCode || undefined }));
    } else if (action === 'reopen') {
      const result = await this.api().request<ReopenResult>('/contacts/' + encodeURIComponent(peer) + '/reopen', 'POST', JSON.stringify({ requestId: operation.requestId }));
      this.setInfo(result.current ? 'gateOpened' : 'originalOnly');
    } else {
      const path = action === 'deleteContact' ? '/contacts/' : '/blocks/';
      await this.api().request<Object>(path + encodeURIComponent(peer), action === 'block' ? 'PUT' : 'DELETE');
    }
    await this.finishOperation(key);
    if (action === 'block') { this.blockedIds = this.blockedIds.filter((id: string) => id !== peer).concat([peer]); }
    if (action === 'unblock') { this.blockedIds = this.blockedIds.filter((id: string) => id !== peer); }
    await this.store.setValue(this.namespace(), 'blockedIds', JSON.stringify(this.blockedIds));
    this.results = [];
    await this.reload();
  }
  private async requestAction(request: ContactRequest, action: string): Promise<void> {
    if (!Rules.incoming(request, this.userId)) { return; }
    const namespace = this.namespace();
    const family = this.auth?.currentFamily();
    const result = await this.api().request<ContactRequestReceipt>('/contacts/requests/' + encodeURIComponent(request.id) + '/' + action, 'POST', '{}');
    if (namespace !== this.namespace() || family !== this.auth?.currentFamily()) { return; }
    if (result.state !== (action === 'accept' ? 'accepted' : 'rejected')) { throw new Error('CONTACT_REQUEST_RESPONSE_INVALID'); }
    this.requests = this.requests.filter((row: ContactRequest) => row.id !== request.id &&
      (action !== 'accept' || row.requesterId !== request.requesterId));
    await this.refreshContactDirectory(true);
    if (namespace !== this.namespace() || family !== this.auth?.currentFamily()) { return; }
    if (this.page === 'requests' || (this.page === 'friendReview' && this.verificationRequest?.id === request.id)) {
      this.clearContactVerification();
      this.page = this.requests.length === 0 ? 'contacts' : 'requests';
    }
    await this.reload();
  }
  private clearContactVerification(): void {
    this.verificationGeneration += 1;
    this.verificationPreviewIndex = -1;
    this.verificationSources = false;
    this.verificationPerson = undefined;
    this.verificationRequest = undefined;
    this.verificationItems = [];
    this.verificationText = '';
    this.verificationQueued = false;
    this.verificationNotice = '';
    this.verificationDragging = false;
    this.verificationActive.clear();
    for (const file of this.verificationFiles) {
      try { fs.unlinkSync(file); } catch (_) {}
    }
    this.verificationFiles = [];
  }

  private exitContactVerification(): boolean {
    if (this.page !== 'friendVerification' && this.page !== 'friendReview') { return false; }
    if (this.busy) { return true; }
    const composing = this.page === 'friendVerification';
    this.clearContactVerification();
    this.page = composing ? 'friends' : 'requests';
    return true;
  }

  private async openContactVerification(person: User): Promise<void> {
    this.clearContactVerification();
    const namespace = this.namespace();
    const original = await this.store.value(this.operationNamespace(), 'operation:add:' + person.id);
    if (namespace !== this.namespace()) { return; }
    this.verificationPerson = person;
    this.verificationQueued = Boolean(original);
    if (original) {
      const pending = JSON.parse(original) as PendingOperation;
      const text = SyncJSON.parse(pending.payload).get('verificationText');
      this.verificationText = typeof text.value === 'string' ? text.string() : '';
    }
    this.page = 'friendVerification';
  }

  private async chooseVerificationSource(source: JobsMediaSource): Promise<void> {
    this.verificationSources = false;
    if (source === JobsMediaSource.Cancel || this.busy || this.verificationItems.length >= 9) { return; }
    const generation = this.verificationGeneration;
    const namespace = this.namespace();
    try {
      let uris: string[] = [];
      if (source === JobsMediaSource.Camera) {
        const result = await cameraPicker.pick(getContext(this) as common.UIAbilityContext,
          [cameraPicker.PickerMediaType.PHOTO, cameraPicker.PickerMediaType.VIDEO],
          { cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK });
        if (result.resultCode === 0 && result.resultUri) { uris.push(result.resultUri); }
      } else {
        const options = new photoAccessHelper.PhotoSelectOptions();
        options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_VIDEO_TYPE;
        options.maxSelectNumber = 9 - this.verificationItems.length;
        uris = (await new photoAccessHelper.PhotoViewPicker().select(options)).photoUris;
      }
      if (generation !== this.verificationGeneration || namespace !== this.namespace()) { return; }
      const next = this.verificationItems.slice();
      for (const uri of uris) {
        if (next.length === 9 || next.some((item: JobsGridMedia) => item.source === uri)) { continue; }
        const format = verificationFormat(uri);
        next.push({ id: util.generateRandomUUID(true), source: uri, name: 'verification.' + format.extension,
          video: format.mime.startsWith('video/') });
      }
      this.verificationItems = next;
    } catch (_) {
      if (generation === this.verificationGeneration) { this.setInfo('featureUnavailable'); }
    }
  }

  private async sendContactVerification(): Promise<void> {
    const person = this.verificationPerson;
    const family = this.auth?.currentFamily() ?? '';
    if (!person || !family) { return; }
    const namespace = this.namespace();
    const storeNamespace = this.operationNamespace();
    const key = 'add:' + person.id;
    const api = this.api();
    const current = (): boolean => this.namespace() === namespace && this.auth?.currentFamily() === family;
    const previous = await this.store.value(storeNamespace, 'operation:' + key);
    let operation: PendingOperation;
    if (previous) {
      operation = JSON.parse(previous) as PendingOperation;
    } else {
      const ids: string[] = [];
      for (const item of this.verificationItems) {
        if (!current() || typeof item.source !== 'string') { return; }
        const format = verificationFormat(item.source);
        const scope: ContactUploadScope = { requestId: item.id, userId: this.userId, deviceId: this.deviceId,
          familyId: family, restoreEpoch: this.restoreEpoch };
        ids.push(await api.uploadContactVerification(item.source, item.name, format.mime, scope));
      }
      if (!current()) { return; }
      const body: Record<string, Object> = {};
      body['userId'] = person.id;
      if (this.verificationText.trim()) { body['verificationText'] = this.verificationText.trim(); }
      if (ids.length) { body['verificationAttachmentIds'] = ids; }
      operation = await this.beginOperation(key, JSON.stringify(body));
      this.verificationQueued = true;
    }
    if (!current()) { return; }
    const body = JSON.parse(operation.payload) as Record<string, Object>;
    body['requestId'] = operation.requestId;
    let receipt: ContactRequestReceipt;
    try {
      receipt = await api.request<ContactRequestReceipt>('/contacts/requests', 'POST', JSON.stringify(body));
    } catch (error) {
      if (current() && error instanceof ApiFailure && [400, 403, 404, 409, 410, 429].includes(error.status)) {
        await this.store.setValue(storeNamespace, 'operation:' + key, '');
        if (current()) { this.verificationQueued = false; }
      }
      throw error as Error;
    }
    if (!current()) { return; }
    if (receipt.state !== 'accepted' && (receipt.state !== 'pending' || !SyncRules.uuid(receipt.id ?? ''))) {
      throw new Error('CONTACT_REQUEST_RESPONSE_INVALID');
    }
    await this.store.setValue(storeNamespace, 'operation:' + key, '');
    if (!current()) { return; }
    this.verificationQueued = false;
    if (receipt.state === 'accepted') { throw new Error('CONTACT_ALREADY_FRIEND'); }
    this.clearContactVerification();
    this.results = [];
    this.page = 'friends';
    this.setInfo('sent', 'contact');
    await this.refreshContactDirectory(true);
  }
  private async submitContactVerification(): Promise<void> {
    const generation = this.verificationGeneration;
    this.verificationNotice = '';
    try {
      await this.sendContactVerification();
    } catch (error) {
      if (generation !== this.verificationGeneration) { return; }
      hilog.warn(0x0000, 'JobsIM', '%{private}s', (error as Error).message);
      const code = error instanceof ApiFailure ? error.code : (error as Error).message;
      this.verificationNotice = ContactRequestText.failure(this.language, code);
    }
  }

  private reviewContactVerification(request: ContactRequest): void {
    if (!Rules.incoming(request, this.userId)) { return; }
    this.clearContactVerification();
    this.verificationRequest = request;
    const refs = request.verificationAttachments ?? [];
    this.verificationItems = refs.slice(0, 9).map((ref, index: number): JobsGridMedia => {
      return { id: ref.id ?? 'unavailable-' + index, name: ref.name, source: '', video: ref.contentType.startsWith('video/') };
    });
    this.page = 'friendReview';
    this.loadVerificationPhotos(this.verificationGeneration);
  }

  private async loadVerificationPhotos(generation: number): Promise<void> {
    for (let index = 0; generation === this.verificationGeneration && index < this.verificationItems.length; index++) {
      if (!this.verificationItems[index].video) {
        await this.loadVerificationPreview(index, true);
      }
    }
  }

  private async loadVerificationPreview(index: number, quiet: boolean = false): Promise<void> {
    const item = this.verificationItems[index];
    if (!this.verificationRequest || !item || item.source || this.verificationActive.has(item.id) ||
        !/^[0-9a-f-]{36}$/i.test(item.id)) { return; }
    const generation = this.verificationGeneration;
    const namespace = this.namespace();
    this.verificationActive.add(item.id);
    try {
      const result = await this.api().download('/media/contact-verification/' + item.id);
      if (generation !== this.verificationGeneration || namespace !== this.namespace() ||
          !/^(image|video)\//.test(result.contentType)) { return; }
      const directory = (getContext(this) as common.UIAbilityContext).cacheDir;
      const path = directory + '/contact-verification-' + util.generateRandomUUID(true) + this.resourceExtension(result.contentType);
      this.verificationFiles.push(path);
      const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
      try {
        if (fs.writeSync(file.fd, result.data) !== result.data.byteLength) { throw new Error('CONTACT_VERIFICATION_UNAVAILABLE'); }
      } finally {
        fs.closeSync(file);
      }
      const resolved: JobsGridMedia = { id: item.id, name: item.name,
        source: fileUri.getUriFromPath(path), video: result.contentType.startsWith('video/') };
      this.verificationItems = this.verificationItems.map((entry: JobsGridMedia) => entry.id === item.id ? resolved : entry);
    } catch (_) {
      if (!quiet && generation === this.verificationGeneration) { this.setInfo('featureUnavailable'); }
    } finally {
      if (generation === this.verificationGeneration) { this.verificationActive.delete(item.id); }
    }
  }

  private verificationLabels(): JobsGridLabels {
    return { add: this.mobile('contactAddMedia'),
      trash: this.mobile('contactDragDelete'), close: this.t('back'),
      mute: this.mobile('contactMute'), unmute: this.mobile('contactUnmute') };
  }

  @Builder private verificationSourceSheet() {
    JobsMediaSourceSheet({ libraryTitle: this.mobile('contactAlbum'), cameraTitle: this.mobile('contactCamera'),
      cancelTitle: this.t('cancel'), cardColor: this.panel(), labelColor: this.foreground(), separatorColor: this.separator(),
      choose: (source: JobsMediaSource) => { this.chooseVerificationSource(source); } });
  }

  @Builder private verificationPreview() {
    JobsMediaPreview({ items: this.verificationItems, initialIndex: this.verificationPreviewIndex, labels: this.verificationLabels(),
      onPage: (index: number) => { this.loadVerificationPreview(index); },
      onClose: () => this.verificationPreviewIndex = -1 });
  }

  @Builder private contactVerification() {
    Column({ space: 12 }) {
      this.action('back', () => { this.exitContactVerification(); });
      if (this.verificationPerson) {
        Text(this.verificationPerson?.displayName ?? '').fontSize(20).fontColor(this.foreground());
        if (this.verificationQueued) {
          Text(this.t('resolvePending')).fontColor(this.secondaryText());
        } else {
          TextArea({ text: this.verificationText, placeholder: this.mobile('contactVerificationText') })
            .fontColor(this.foreground()).maxLength(500).height(92).enabled(!this.busy)
            .onChange((value: string) => this.verificationText = value);
        }
      } else if (this.verificationRequest) {
        Text(this.verificationRequest?.requester?.displayName ?? this.t('unavailableUser')).fontSize(20).fontColor(this.foreground());
        if (this.verificationRequest?.verificationText) {
          Text(this.verificationRequest?.verificationText ?? '').fontColor(this.foreground());
        }
      }
      if (!this.verificationQueued) {
        JobsMediaGrid({ items: this.verificationItems, editing: Boolean(this.verificationPerson), busy: this.busy,
          labels: this.verificationLabels(), foreground: this.foreground(), surface: this.panel(),
          onAdd: () => this.verificationSources = true,
          onPreview: (index: number) => this.verificationPreviewIndex = index,
          onChange: (items: JobsGridMedia[]) => this.verificationItems = items,
          onDragChange: (dragging: boolean) => this.verificationDragging = dragging });
      }
      if (this.verificationPerson) {
        this.action(this.verificationQueued ? 'retry' : 'send', () => this.run(async () => this.submitContactVerification()));
        if (this.verificationNotice) {
          Text(this.verificationNotice).fontColor(this.foreground()).fontSize(JobsIMTypeSize.Control * this.fontScale);
        }
      }
      if (this.verificationRequest) {
        Row({ space: 8 }) {
          if (this.verificationRequest?.requester) {
            this.action('accept', () => this.decideVerification('accept'));
          }
          this.action('reject', () => this.decideVerification('reject'));
        };
      }
    }.width('100%').padding(20).alignItems(HorizontalAlign.Start)
      .bindSheet(this.verificationSources, this.verificationSourceSheet(), { height: SheetSize.FIT_CONTENT,
        onDisappear: () => this.verificationSources = false })
      .bindContentCover(this.verificationPreviewIndex >= 0, this.verificationPreview(), { onDisappear: () => this.verificationPreviewIndex = -1 });
  }

  private decideVerification(action: string): void {
    const request = this.verificationRequest;
    if (!request) { return; }
    this.run(async () => this.requestAction(request, action));
  }
  private async groupSettings(): Promise<void> {
    if (!this.conversation || this.conversation.kind !== 'group') { return; }
    await this.loadGroupMembers(false);
    this.groupTitle = this.conversation.title;
    this.page = 'group';
  }
  private async groupAction(action: string, member?: GroupMember): Promise<void> {
    const conversation = this.conversation;
    if (!conversation || !Rules.writable(conversation)) { return; }
    if (action === 'remove' || action === 'leave') {
      if (!member) { return; }
      const key = 'remove:' + conversation.id + ':' + member.id;
      const stored = await this.store.value(this.operationNamespace(), 'operation:' + key);
      const operation = stored.length > 0 ? JSON.parse(stored) as PendingOperation : await this.beginOperation(key, JSON.stringify(member));
      const original = JSON.parse(operation.payload) as GroupMember;
      await this.api().request<Object>(Rules.removalPath(conversation.id, original), 'DELETE');
      await this.finishOperation(key);
      if (member.id === this.userId) { this.conversation = undefined; this.rows = []; this.page = 'chats'; await this.reload(); return; }
    } else if (action === 'addMember') {
      await this.api().request<Object>('/conversations/' + conversation.id + '/members', 'POST', JSON.stringify({ userId: this.groupNewMember }));
      this.groupNewMember = '';
    } else {
      if (action !== 'rename') { throw new Error('GROUP_ORIGINAL_PERMISSION_REQUIRED'); }
      await this.api().request<Conversation>('/conversations/' + conversation.id, 'PATCH', JSON.stringify({ title: this.groupTitle }));
      this.groupNewOwner = '';
    }
    this.conversations = (await this.api().request<ConversationList>('/conversations')).items;
    this.conversation = this.conversations.find((row: Conversation) => row.id === conversation.id);
    await this.groupSettings();
  }
  private async verifySavedCA(): Promise<void> {
    if (this.caPath.length === 0) { return; }
    const pem = fs.readTextSync(this.caPath);
    const der = new util.Base64Helper().decodeSync(pem.replace(/-----BEGIN CERTIFICATE-----|-----END CERTIFICATE-----|\s/g, ''));
    const digest = cryptoFramework.createMd('SHA256'); await digest.update({ data: der });
    const actual = Array.from((await digest.digest()).data).map((value: number) => value.toString(16).padStart(2, '0')).join('');
    if (actual !== this.caFingerprint.replace(/:/g, '').toLowerCase()) { throw new Error('Trusted CA changed; reconnect and verify'); }
  }
  private async restoreSession(): Promise<void> {
    if (this.deploymentId.length === 0) { return; }
    await this.verifySavedCA();
    await this.loadPasswordRows();
    await this.loadDeletionRows();
    for (const row of this.deletionRows.filter((item: DeletionIntent) => item.state === 'completed')) { await this.eraseDeletionLocal(row); }
    const raw = await this.prefs?.get('session', '') as string;
    const legacy = raw ? JSON.parse(raw) as SessionPointer : undefined;
    await this.ensureAuth().restore(legacy);
    if (this.token.length > 0) { await this.reload(); }
  }
  private resetSessionView(): void {
    this.clearSuspensions();
    this.dockLeft = false;
    this.dockRatio = 1;
    this.displayedUnread = {};
    this.dismissedManual = {};
    this.resetChatDrag();
    this.avatarTransfer?.stop(false); this.avatarTransfer = undefined; this.avatarUploading = false;
    this.accountSheetOpen = false; this.savedAccounts = [];
    this.connectionFailed = false;
    this.contactDirectoryGeneration++; this.contactDirectoryRead = undefined; this.contactDirectoryScope = '';
    this.clearContactVerification();
    this.closeLiveSync();
    this.liveEligible = false;
    this.sendAdmissionSupported = false;
    this.stopPresence(false);
    this.clearContactAvatars();
    this.receiptAutomatic?.stop();this.receiptAutomatic=undefined;this.receiptAutoIdentity=undefined;this.receiptAutoEnabled=false;
    this.clearPasswordInput(); this.clearDeletionInput();
    this.closeExport();
    this.stopSync(); this.forwardViews.clear(); this.clearSyncRAM(); this.syncRestricted = false; this.localEntries = false;
    this.selfService = undefined; this.selfKey = ''; this.selfSupported = false; this.selfAll = false; this.selfViews = {}; this.selfView = undefined; this.selfOperations = []; this.selfDraftEntries = []; this.cloudFontKey = ''; this.cloudFont = 'standard'; this.cloudReplyVersion = ''; this.draftRevision++;
    this.closeIdentity(); this.sessionAlias = ''; this.sourceContextId = ''; this.chatKeys = undefined; this.registeredKeys = undefined; this.showKeys = false; this.keyDevices = []; this.roomDevices = []; this.localKid = ''; this.token = ''; this.userId = ''; this.deviceId = ''; this.me = undefined;
    this.starredContactRevision++;
    this.starredContactIds = []; this.starredContactsExpanded = true;
    this.conversation = undefined; this.rows = []; this.people = []; this.requests = []; this.results = []; this.conversations = []; this.avatarPath = '';
    this.mentionedUserIds = []; this.mentionAll = false; this.mentionsSupported = false; this.announcementsSupported = false; this.roleAdmissionSupported = false; this.mentionUnread = {}; this.announcement = undefined; this.announcementCandidate = undefined; this.announcementPending = false; this.announcementRejected = false;
    this.resetChatPanels(); this.exitConversationEdit(); this.closeAvatarHistory(); this.clearProfileCode(); this.cancelAddressLookup();
    this.members = []; this.deviceSessions = []; this.reports = []; this.blockedIds = []; this.unread = {}; this.messageBadge = 0; this.badgeGeneration++; this.messageMenuOpen = false; this.codes = [];
    this.draft = ''; this.replyId = ''; this.editId = ''; this.query = ''; this.reportTarget = ''; this.reportReason = ''; this.managedPeer = '';
    this.avatarPending = false; this.historyMore = false; this.ownAvatarRef = '';
  }
  private async clearSession(): Promise<void> {
    const alias = this.sessionAlias;
    if (this.auth) { await this.auth.clear(); }
    else if (alias) { await this.secure.remove(alias); }
    this.resetSessionView(); await this.saveSetting('session', '');
  }
  private async logout(): Promise<void> {
    try {
      if (this.token) { await this.ensureAuth().logout(); }
      else { await this.clearSession(); }
    } finally {
      if (!this.token) {
        this.page = 'chats';
        this.username = ''; this.password = ''; this.code = ''; this.mode = 'login'; this.authNotice = '';
        await this.saveSetting('session', '');
      }
    }
  }
  private async openAccountSheet(): Promise<void> {
    const family = this.auth?.currentFamily() ?? '';
    this.savedAccounts = await this.auth?.savedAccounts() ?? [];
    if (family && family === this.auth?.currentFamily()) { this.accountSheetOpen = true; }
  }
  private async chooseSavedAccount(account: User): Promise<void> {
    if (account.id === this.userId) { this.accountSheetOpen = false; return; }
    try {
      await this.ensureAuth().switchAccount(account.username);
    } catch (error) {
      hilog.warn(0x0000, 'JobsIM', '%{private}s', (error as Error).message);
      this.accountSheetOpen = false;
      this.setInfo('unavailable', 'account');
      return;
    }
    this.accountSheetOpen = false;
    this.page = 'settings';
    await this.reload();
  }
  private confirmAccountChange(account?: User): void {
    if (this.busy || this.accountConfirmationOpen || !this.userId) { return; }
    const current = this.userId;
    const owner = this.auth?.currentFamily();
    const logout = !account || account.id === current;
    const title = logout ? this.t('logout') : this.accountText('remove');
    const close = () => {
      this.accountConfirmationOpen = false;
      if (this.accountSheetOpen) { this.accountScroller.closeAllSwipeActions(); }
    };
    this.accountConfirmationOpen = true;
    AlertDialog.show({
      title: title,
      message: logout ? this.accountText('confirmLogout') : this.accountText('confirmRemove').replace('%s', account?.username ?? ''),
      cancel: close,
      primaryButton: { value: this.t('cancel'), action: close },
      secondaryButton: { value: title, style: DialogButtonStyle.HIGHLIGHT, fontColor: '#FFFFFF', backgroundColor: '#B3261E',
        action: () => {
          close();
          if (current !== this.userId || owner !== this.auth?.currentFamily()) { return; }
          this.run(async () => {
            if (logout) {
              this.accountSheetOpen = false;
              await this.logout();
            } else if (account) {
              await this.ensureAuth().removeSavedAccount(account.username);
              this.savedAccounts = await this.ensureAuth().savedAccounts();
            }
          });
        } }
    });
  }
  private async generateCodes(): Promise<void> {
    const operation = await this.beginOperation('recovery-codes', '{}');
    const result = await this.api().request<Codes>('/auth/recovery-codes', 'POST', JSON.stringify({ password: this.password, requestId: operation.requestId }));
    this.codes = result.codes ?? []; this.password = '';
    await this.finishOperation('recovery-codes');
    this.setInfo(this.codes.length === 0 ? 'codesUnavailable' : 'codes');
  }
  private async revokeSession(device: DeviceSession): Promise<void> {
    await this.api().request<Object>('/auth/sessions/' + encodeURIComponent(device.deviceId), 'DELETE');
    if (device.deviceId === this.deviceId) { await this.store.freeze(this.namespace()); await this.clearSession(); this.page = 'chats'; }
    else { this.deviceSessions = (await this.api().request<SessionList>('/auth/sessions')).items; }
  }
  private resourceExtension(mime: string): string {
    const type = mime.split(';')[0].trim();
    if (type === 'application/pdf') { return '.pdf'; }
    if (type.startsWith('text/')) { return '.txt'; }
    if (type === 'image/jpeg') { return '.jpg'; }
    if (type === 'image/png') { return '.png'; }
    if (type === 'image/gif') { return '.gif'; }
    if (type === 'audio/mp4') { return '.m4a'; }
    if (type === 'audio/mpeg') { return '.mp3'; }
    if (type === 'video/mp4') { return '.mp4'; }
    return '.bin';
  }
  private async openAttachment(row: Message): Promise<void> {
    const resource = Rules.forwardPath(row);
    if (resource.length === 0 || this.conversation?.state === 'local_only') { return; }
    await this.verifyEpoch();
    const namespace = this.namespace();
    const identity = this.syncIdentity(); const guard = await this.syncData.ready(identity); const life = this.syncLife;
    if (row.forwarded) { await this.clearForwardSidecar(row.id); }
    if (namespace !== this.namespace() || life !== this.syncLife || !await this.syncData.canShow(identity, guard, row.id)) { return; }
    const context = getContext(this) as common.UIAbilityContext;
    const base = context.cacheDir + '/attachment-' + util.generateRandomUUID(true);
    let path = base + '.mp4';
    let mime: string;
    const current = (): boolean => namespace === this.namespace() && life === this.syncLife &&
      this.conversation?.id === row.conversationId && this.rows.some((item: Message) =>
        item.id === row.id && Rules.forwardPath(item) === resource);
    try {
      if (row.type === 'video') {
        mime = await this.api().downloadChatVideo(resource, path, current);
      } else {
        const result = await this.api().download(resource);
        if (!current() || !await this.syncData.canShow(identity, guard, row.id)) { return; }
        mime = result.contentType;
        path = base + this.resourceExtension(mime);
        this.writeChatVideoFrame(path, result.data);
      }
      await this.syncData.rememberSidecar(identity, guard, row.id, path);
      if (!current() || !await this.syncData.canShow(identity, guard, row.id)) { throw new Error('SYNC_LOCAL_GUARD_CHANGED'); }
      await NativeServices.openFile(context, path, mime, row.text);
    } catch (error) { this.removeChatVideoFile(path); throw error as Error; }
  }
  private async fileDigest(path: string, job: AvatarTransfer): Promise<string> {
    const file = fs.openSync(path, fs.OpenMode.READ_ONLY);
    const md = cryptoFramework.createMd('SHA256');
    const chunk = new ArrayBuffer(256 * 1024);
    try {
      for (;;) {
        job.check();
        const read = await fs.read(file.fd, chunk);
        if (!read) { break; }
        await md.update({ data: new Uint8Array(chunk, 0, read) });
      }
      return Array.from((await md.digest()).data).map((value: number) => value.toString(16).padStart(2, '0')).join('');
    } finally { fs.closeSync(file); }
  }
  private unlinkAvatar(path: string): void {
    const root = (getContext(this) as common.UIAbilityContext).filesDir + '/avatar-original-';
    if (path.startsWith(root) && !path.slice(root.length).includes('/')) {
      try { fs.unlinkSync(path); } catch (_) {}
    }
  }

  private confirmCancelAvatar(): void {
    const job = this.avatarTransfer;
    if (!job || job.cancelled || job.scope !== this.operationNamespace()) { return; }
    AlertDialog.show({ message: this.mobile('cancelUploadPrompt'), autoCancel: false,
      primaryButton: { value: this.mobile('continueUpload'), action: () => {} },
      secondaryButton: { value: this.mobile('cancelUpload'), action: () => {
        if (this.avatarTransfer === job && job.scope === this.operationNamespace()) {
          job.stop(true); this.avatarUploading = false; this.avatarPending = false;
          this.discardAvatar(job).catch(() => {});
        }
      } }
    });
  }

  private discardAvatar(job: AvatarTransfer): Promise<void> {
    if (job.discardWork) { return job.discardWork; }
    const pending = job.pending;
    if (!pending) { return Promise.resolve(); }
    const cleanup = async (): Promise<void> => {
      await this.store.discardAvatar(job.scope, pending, job.submitted);
      this.unlinkAvatar(pending.path);
      if (job.submitted) { await this.reconcileAvatarCancellations(job.scope); }
    };
    job.discardWork = cleanup();
    return job.discardWork;
  }

  private async reconcileAvatarCancellations(scope: string): Promise<void> {
    const current = (): boolean => scope === this.operationNamespace() && Boolean(this.token);
    if (!current() || this.cancellingAvatars.has(scope)) { return; }
    this.cancellingAvatars.add(scope);
    try {
      for (const id of await this.store.avatarCancellations(scope)) {
        if (!current()) { return; }
        const api = this.api();
        const path = '/me/avatar/operations/' + encodeURIComponent(id);
        let result: AvatarOperation;
        try { result = await api.request<AvatarOperation>(path, 'DELETE'); }
        catch (error) {
          if (!current() || !(error instanceof ApiFailure) || ![404, 405].includes(error.status)) { return; }
          try { result = await api.request<AvatarOperation>(path); }
          catch (lookup) {
            if (!(lookup instanceof ApiFailure) || lookup.status !== 404) { return; }
            // Older servers cannot reserve cancellation; only remove the local retry payload.
            continue;
          }
        }
        if (!current() || result.operationId !== id) { return; }
        if (!['applied', 'cancelled', 'superseded'].includes(result.status)) { continue; }
        if (result.user?.id === this.userId) {
          this.me = result.user;
          if ((this.me.avatarThumbnailURL ?? '') !== this.ownAvatarRef) { await this.loadOwnAvatar(); }
        }
        await this.store.finishAvatarCancellation(scope, id);
      }
    } finally { this.cancellingAvatars.delete(scope); }
  }

  private async chooseAvatar(resume: boolean = false): Promise<void> {
    if (this.avatarTransfer || !this.token) { return; }
    const scope = this.operationNamespace();
    const job = new AvatarTransfer(scope, () => scope === this.operationNamespace());
    this.avatarTransfer = job;
    try {
      const raw = await this.store.value(job.scope, 'avatar');
      job.check();
      if (raw) {
        job.pending = JSON.parse(raw) as AvatarPending;
        job.submitted = true;
        this.avatarUploading = true;
      } else {
        if (resume) { return; }
        const api = this.api();
        const profile = await api.request<User>('/me'); job.check();
        const context = getContext(this) as common.UIAbilityContext;
        const options = new picker.DocumentSelectOptions(); options.maxSelectNumber = 1;
        const selected = await new picker.DocumentViewPicker(context).select(options);
        job.check();
        if (!selected.length) { return; }
        this.avatarUploading = true;
        job.stagedPath = context.filesDir + '/avatar-original-' + util.generateRandomUUID(true);
        await stageAvatar(selected[0], job.stagedPath, job); job.check();
        const digest = await this.fileDigest(job.stagedPath, job); job.check();
        job.pending = { requestId: util.generateRandomUUID(true), path: job.stagedPath,
          expectedVersion: profile.profileVersion ?? '1', sha256: digest };
        await this.store.setValue(job.scope, 'avatar', JSON.stringify(job.pending));
        job.stagedPath = ''; job.check();
        this.avatarPending = true;
      }
      const pending = job.pending;
      if (!pending) { return; }
      if (raw && await this.fileDigest(pending.path, job) !== pending.sha256) { throw new Error('AVATAR_FORMAT'); }
      job.check();
      const api = this.api();
      let operation: AvatarOperation;
      try { operation = await api.request<AvatarOperation>('/me/avatar/operations/' + pending.requestId); }
      catch (error) {
        job.check();
        if (!(error instanceof ApiFailure) || error.status !== 404 || error.code !== 'AVATAR_OPERATION_NOT_FOUND') { throw error as Error; }
        operation = await api.avatar(pending.path, pending.requestId, pending.expectedVersion, job);
      }
      job.check();
      if (operation.status === 'prepared') {
        operation = await api.avatar(pending.path, pending.requestId, pending.expectedVersion, job); job.check();
      }
      if (operation.status === 'prepared') { this.setInfo('pending'); return; }
      const profile = await api.request<User>('/me'); job.check();
      this.me = profile;
      this.setInfo(operation.current ? 'avatarUpdated' : 'originalOnly');
      await this.store.setValue(job.scope, 'avatar', '');
      this.unlinkAvatar(pending.path); job.check(); this.avatarPending = false;
      await this.loadOwnAvatar();
    } catch (error) {
      if (!job.cancelled && this.avatarTransfer === job) {
        this.setInfo(error instanceof ApiFailure && error.status === 0 ? 'chatConnectionRetry' : 'avatarMediaLimit', 'mobile');
      }
    } finally {
      try {
        if (job.stagedPath) { this.unlinkAvatar(job.stagedPath); }
        if (job.discarded) {
          await this.discardAvatar(job);
          if (this.avatarTransfer === job) { this.avatarPending = false; }
        }
      } finally {
        if (this.avatarTransfer === job) { this.avatarTransfer = undefined; this.avatarUploading = false; }
      }
    }
  }
  private async loadOwnAvatar(): Promise<void> {
    this.avatarPath = '';
    const scope = this.operationNamespace();
    const url = this.me?.avatarThumbnailURL;
    if (!url || !url.startsWith('/api/avatars/')) { this.ownAvatarRef = ''; return; }
    const result = await this.api().download(url.substring(4));
    if (scope !== this.operationNamespace() || this.me?.avatarThumbnailURL !== url) { return; }
    const path = (getContext(this) as common.UIAbilityContext).cacheDir + '/own-avatar-' + util.generateRandomUUID(true) + '.jpg';
    const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC);
    try { fs.writeSync(file.fd, result.data); } finally { fs.closeSync(file); }
    await this.store.setValue(this.namespace(), 'own-avatar-sidecar:' + path.slice(path.lastIndexOf('/') + 1), path);
    if (scope === this.operationNamespace() && this.me?.avatarThumbnailURL === url) { this.avatarPath = path; this.ownAvatarRef = url; }
  }
  private ownProfileForm(): void {
    this.addressDraft = this.me?.address ?? '';
    this.signatureDraft = this.me?.signature ?? '';
    this.page = 'profile';
    this.clearContactEditor(); this.contactEntries = []; this.mailDelivery = false; this.phoneDelivery = false;
    this.run(async () => this.verificationAction('list'));
  }

  private cancelAddressLookup(): void {
    this.addressLookup++;
    this.locatingAddress = false;
  }

  private async locateProfileAddress(): Promise<void> {
    if (this.locatingAddress || this.page !== 'profile') { return; }
    this.locatingAddress = true;
    const operation = ++this.addressLookup;
    const namespace = this.namespace();
    const current = (): boolean => this.page === 'profile' && operation === this.addressLookup && namespace === this.namespace();
    try {
      const context = getContext(this) as common.UIAbilityContext;
      const permissions: Permissions[] = ['ohos.permission.APPROXIMATELY_LOCATION', 'ohos.permission.LOCATION'];
      const access = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context, permissions);
      if (!current()) { return; }
      if (!access.authResults.includes(0)) { throw new Error(this.mobile('addressUnavailable')); }
      const location = await geoLocationManager.getCurrentLocation();
      if (!current()) { return; }
      const results = await geoLocationManager.getAddressesFromLocation({
        latitude: location.latitude, longitude: location.longitude, maxItems: 1
      });
      if (!current()) { return; }
      const result = results[0];
      const address = result?.descriptions?.[0] ?? [result?.administrativeArea, result?.locality, result?.subLocality]
        .filter((part: string | undefined) => Boolean(part)).join(' ');
      if (!address) { throw new Error(this.mobile('addressUnavailable')); }
      this.addressDraft = address;
    } catch (_) {
      if (current()) { this.setInfo('addressUnavailable', 'mobile'); }
    } finally {
      if (current()) { this.locatingAddress = false; }
    }
  }

  private async shareChatLocation(): Promise<void> {
    const conversation = this.conversation;
    if (!conversation || !Rules.writable(conversation)) { return; }
    const namespace = this.namespace();
    const stamp = this.auth?.stamp();
    const current = (): boolean => namespace === this.namespace() && stamp === this.auth?.stamp() &&
      this.page === 'chats' && this.conversation?.id === conversation.id && Rules.writable(this.conversation);
    const context = getContext(this) as common.UIAbilityContext;
    const permissions: Permissions[] = ['ohos.permission.APPROXIMATELY_LOCATION', 'ohos.permission.LOCATION'];
    const access = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context, permissions);
    if (!current()) { return; }
    if (!access.authResults.includes(0)) { throw new Error(this.mobile('addressUnavailable')); }
    const location = await geoLocationManager.getCurrentLocation();
    if (!current()) { return; }
    const link = Rules.locationLink(location.latitude, location.longitude);
    if (!link || location.accuracy < 0 || Math.abs(Date.now() - location.timeStamp) > 120000) {
      throw new Error(this.mobile('addressUnavailable'));
    }
    AlertDialog.show({
      title: this.mobile('locate'),
      message: link,
      primaryButton: { value: this.t('cancel'), action: () => {} },
      secondaryButton: { value: this.t('send'), action: () => {
        if (current()) { this.run(async () => this.send('text', '', link, conversation, true)); }
      } }
    });
  }

  private async saveProfileEdits(): Promise<void> {
    if (!this.me || this.page !== 'profile' || this.locatingAddress) { return; }
    const namespace = this.namespace();
    const changes: ProfileEdits = {};
    if (this.addressDraft.trim() !== (this.me.address ?? '')) { changes.address = this.addressDraft.trim(); }
    if (this.signatureDraft !== (this.me.signature ?? '')) { changes.signature = this.signatureDraft; }
    if (changes.address !== undefined || changes.signature !== undefined) {
      const result = await this.api().request<User>('/me', 'PATCH', JSON.stringify(changes));
      if (this.namespace() !== namespace || this.page !== 'profile') { return; }
      this.me = result;
    }
    this.page = 'settings';
  }

  private closeAvatarHistory(): void {
    this.avatarHistoryRequest++;
    this.avatarExpanded = false;
    for (const path of this.avatarHistoryPaths) {
      try { fs.unlinkSync(path); } catch (_) {}
    }
    this.avatarHistoryPaths = [];
  }

  private async expandAvatar(): Promise<void> {
    if (this.avatarExpanded) { return; }
    this.avatarExpanded = true;
    if (!this.token) { return; }
    const namespace = this.namespace();
    const request = ++this.avatarHistoryRequest;
    const current = (): boolean => this.avatarExpanded && this.page === 'settings' && this.appVisible &&
      request === this.avatarHistoryRequest && namespace === this.namespace();
    const history = await this.api().request<AvatarHistory>('/me/avatar/history');
    const context = getContext(this) as common.UIAbilityContext;
    for (const entry of history.items) {
      if (!current()) { return; }
      const url = entry.avatarThumbnailURL;
      if (!url?.startsWith('/api/avatars/') || url === this.ownAvatarRef) { continue; }
      try {
        const result = await this.api().download(url.substring(4));
        if (!current()) { return; }
        const path = context.cacheDir + '/avatar-history-' + util.generateRandomUUID(true);
        const output = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
        try { fs.writeSync(output.fd, result.data); } finally { fs.closeSync(output); }
        this.avatarHistoryPaths = this.avatarHistoryPaths.concat([path]);
      } catch (_) {}
    }
  }

  private clearProfileCode(): void {
    if (this.profileCodeTimer >= 0) { clearTimeout(this.profileCodeTimer); this.profileCodeTimer = -1; }
    const old = this.profileCodeImage;
    this.profileCodeImage = undefined;
    this.profileCodeLink = '';
    this.profileCodeExpiry = 0;
    old?.release().catch(() => {});
  }

  private isProfileCodeCurrent(link: string, namespace: string): boolean {
    return this.page === 'profileQR' && this.profileCodeLink === link && this.profileCodeExpiry > Date.now() &&
      this.namespace() === namespace;
  }

  private async openProfileCode(): Promise<void> {
    if (!this.token || this.profileCodeLoading) { return; }
    this.page = 'profileQR';
    this.profileCodeLoading = true;
    const namespace = this.namespace();
    const current = (): boolean => this.page === 'profileQR' && namespace === this.namespace();
    try {
      const result = await this.api().request<ProfileCode>('/me/profile-code', 'POST', JSON.stringify({ purpose: 'contact' }));
      const expiration = Date.parse(result.expiresAt);
      if (!current()) { return; }
      if (!/^[A-Za-z0-9_-]{1,900}$/.test(result.code) || !Number.isFinite(expiration) || expiration <= Date.now()) {
        throw new Error(this.mobile('qrUnavailable'));
      }
      const link = 'jobsim://profile-code/contact/' + this.deploymentId + '/' + result.code;
      const bitmap = await generateBarcode.createBarcode(link, {
        scanType: scanCore.ScanType.QR_CODE, height: 768, width: 768,
        margin: 4, level: generateBarcode.ErrorCorrectionLevel.LEVEL_H
      });
      if (!current() || expiration <= Date.now()) { await bitmap.release(); return; }
      this.clearProfileCode();
      this.profileCodeLink = link;
      this.profileCodeExpiry = expiration;
      this.profileCodeImage = bitmap;
      this.profileCodeTimer = setTimeout(() => this.clearProfileCode(), expiration - Date.now());
    } finally { this.profileCodeLoading = false; }
  }

  private async copyProfileCode(): Promise<void> {
    if (!this.isProfileCodeCurrent(this.profileCodeLink, this.namespace())) { return; }
    await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, this.profileCodeLink));
    this.setInfo('copied');
  }

  private async saveProfileCode(): Promise<void> {
    const link = this.profileCodeLink;
    const namespace = this.namespace();
    if (this.profileCodeSaving || !this.isProfileCodeCurrent(link, namespace)) { return; }
    this.profileCodeSaving = true;
    const context = getContext(this) as common.UIAbilityContext;
    const path = context.cacheDir + '/jobsim-code-' + util.generateRandomUUID(true) + '.png';
    const packer = image.createImagePacker();
    try {
      const snapshot = await this.getUIContext().getComponentSnapshot().get('own-profile-qr');
      try {
        const file = fs.openSync(path, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
        try { await packer.packToFile(snapshot, file.fd, { format: 'image/png', quality: 100 }); }
        finally { fs.closeSync(file); }
      } finally { await snapshot.release(); }
      if (!this.isProfileCodeCurrent(link, namespace)) { return; }
      const destinations = await photoAccessHelper.getPhotoAccessHelper(context).showAssetsCreationDialog(
        [fileUri.getUriFromPath(path)], [{
          title: 'JobsIM-QR', fileNameExtension: 'png', photoType: photoAccessHelper.PhotoType.IMAGE
        }]);
      if (destinations.length !== 1 || !this.isProfileCodeCurrent(link, namespace)) { return; }
      const destination = fs.openSync(destinations[0], fs.OpenMode.WRITE_ONLY);
      try { fs.copyFileSync(path, destination.fd); } finally { fs.closeSync(destination); }
      this.setInfo('qrSaved', 'mobile');
    } finally {
      this.profileCodeSaving = false;
      await packer.release();
      try { fs.unlinkSync(path); } catch (_) {}
    }
  }

  private async scanProfileCode(): Promise<void> {
    if (this.scanInProgress || !this.token) { return; }
    const context = getContext(this) as common.UIAbilityContext;
    const page = this.page;
    const namespace = this.namespace();
    const current = (): boolean => this.page === page && this.namespace() === namespace;
    this.scanInProgress = true;
    try {
      const result = await scanBarcode.startScanForResult(context, { scanTypes: [scanCore.ScanType.QR_CODE], enableAlbum: true });
      if (!current() || !result?.originalValue) { return; }
      const parts = /^jobsim:\/\/profile-code\/(contact|file)\/([A-Za-z0-9_-]+)\/([A-Za-z0-9_-]{1,900})$/.exec(result.originalValue);
      if (!parts || parts[2] !== this.deploymentId) { throw new Error(this.mobile('qrUnavailable')); }
      const purpose = parts[1];
      const code = parts[3];
      const user = await this.api().request<User>('/me/profile-code/resolve', 'POST', JSON.stringify({ code: code, purpose: purpose }));
      if (!current()) { return; }
      if (purpose === 'contact') {
        this.confirmChange('add', async () => {
          if (current()) { await this.contactAction(user.id, 'add', code); }
        }, user.displayName + ' · @' + user.username);
      } else {
        this.confirmChange('attachment', async () => {
          const options = new picker.DocumentSelectOptions();
          options.maxSelectNumber = 1;
          const paths = await new picker.DocumentViewPicker(context).select(options);
          if (paths.length !== 1 || !current()) { return; }
          const object = await this.api().upload(paths[0]);
          if (current()) {
            await this.api().request<Object>('/media/profile-files', 'POST', JSON.stringify({ code: code, objectId: object.id }));
            this.setInfo('send');
          }
        }, user.displayName + ' · @' + user.username);
      }
    } finally { this.scanInProgress = false; }
  }

  private async showReports(): Promise<void> {
    this.reports = (await this.api().request<ReportList>('/reports')).items;
    this.page = 'reports';
  }
  private async submitReport(retry: boolean = false): Promise<void> {
    let payload: ReportDraft = { targetType: this.reportType, targetId: this.reportTarget, reason: this.reportReason.trim() };
    const prior = await this.store.value(this.operationNamespace(), 'operation:report');
    if (retry && prior.length > 0) {
      payload = JSON.parse((JSON.parse(prior) as PendingOperation).payload) as ReportDraft;
      this.reportType = payload.targetType; this.reportTarget = payload.targetId; this.reportReason = payload.reason;
      this.confirmChange('retryOriginal', async () => this.submitReport(false), payload.targetType + ' · ' + payload.targetId + '\n' + payload.reason);
      return;
    }
    if (!['message', 'user', 'conversation'].includes(payload.targetType) || payload.targetId.length === 0 || payload.reason.length === 0 || Array.from(payload.reason).length > 1000) { throw new Error(this.t('reportReason')); }
    const operation = await this.beginOperation('report', JSON.stringify(payload));
    await this.api().request<Report>('/reports', 'POST', JSON.stringify({ targetType: payload.targetType, targetId: payload.targetId, reason: payload.reason, requestId: operation.requestId }));
    await this.finishOperation('report'); this.reportReason = ''; await this.showReports();
  }
  private contactLabel(key: string): string { return ContactVerification.text(this.language, key); }
  private validationColor(): string { return this.dark ? '#FFAAA5' : '#B42318'; }
  private validRegistrationPassword(): boolean {
    return !ContactVerification.passwordError(this.password, this.registrationMinimum);
  }
  private confirmationIssue(): string {
    return ContactVerification.confirmationError(this.password, this.confirmRegistration, this.registrationMinimum);
  }
  private clearChallenge(): void {
    this.contactRevision++;
    this.contactStatus = ''; this.contactChallenge = ''; this.contactCode = ''; this.simulatedSMS = false;
  }
  private clearContactEditor(): void {
    this.clearChallenge();
    this.regionPicker = false; this.regionQuery = ''; this.phoneRegion = initialPhoneRegion();
    this.contactPrefix = ''; this.contactDomain = ''; this.editingValue = '';
    this.contactKind = this.identityLayer === 'binding' && !this.mailEnabled ? 'phone' : 'email';
    this.updateCountdown();
  }
  private contactValue(): string {
    return this.contactKind === 'phone' ? PhoneDirectory.full(this.phoneRegion, this.contactPrefix) :
      this.contactPrefix.trim() + '@' + this.contactDomain.trim();
  }
  private async verificationAction(action: string, item?: DisplayContact): Promise<void> {
    const layer = this.identityLayer;
    const recover = layer === 'recover';
    let trialSaved = false;
    const client = recover ? new Api(this.base, '', this.caPath) : this.api();
    const stamp = this.authConnectionIdentity() + this.userId;
    const revision = ++this.contactRevision;
    const current = (): boolean => revision === this.contactRevision && stamp === this.authConnectionIdentity() + this.userId &&
      layer === this.identityLayer && (!!layer || this.page === 'profile');
    this.contactStatus = '';
    try {
      if (action === 'save' || action === 'remove') {
        const operation = item ? 'remove' : (this.editingValue ? 'replace' : 'add');
        await client.request<ContactDetail>('/me/profile-contact-details', 'PUT', JSON.stringify({
          operation: operation, kind: item?.kind ?? this.contactKind, value: item?.value ?? this.contactValue(), previousValue: this.editingValue
        }));
      }
      if (action === 'send') {
        this.updateCountdown();
        if (this.remaining > 0 || (recover && !ContactVerification.matches(this.contactValue(), this.recoveryHint))) { return; }
        const sent = recover ?
          await client.request<MailChallengeReceipt>('/auth/contact/send', 'POST', JSON.stringify({
            username: this.username, purpose: 'recover', kind: this.contactKind, value: this.contactValue()
          })) :
          await client.request<MailChallengeReceipt>('/me/contact-bindings/challenges', 'POST',
            JSON.stringify({ kind: this.contactKind, value: this.contactValue() }));
        if (current()) {
          this.beginCountdown(60000);
          this.simulatedSMS = !recover && this.contactKind === 'phone' && sent.simulated === true;
          this.contactCode = '';
          animateTo({ duration: 180 }, () => { this.contactChallenge = sent.challengeId; });
        }
        return;
      }
      if (action === 'verify') {
        const input = JSON.stringify({ challengeId: this.contactChallenge, code: this.contactCode });
        if (recover) {
          const result = await client.request<ProofResponse>('/auth/contact/verify', 'POST', input);
          if (current()) { this.recoveryProof = result.proof; this.contactCode = ''; this.contactChallenge = ''; }
          return;
        }
        const result = await client.request<BindingResult>('/me/contact-bindings/verify', 'POST', input);
        if (!current()) { return; }
        if (this.simulatedSMS || result.simulated) {
          this.clearChallenge();
          trialSaved = true;
        }
      }
      if (!current()) { return; }
      if (action !== 'list') { this.contactEntries = []; }
      const contacts = await client.request<ContactDetail>('/me/profile-contact-details');
      if (!current()) { return; }
      const bound = await client.request<BoundContacts>('/me/contact-bindings');
      if (!current()) { return; }
      this.mailDelivery = bound.delivery.email; this.phoneDelivery = bound.delivery.phone;
      this.contactEntries = ContactVerification.entries('email', contacts.emails, bound.email)
        .concat(ContactVerification.entries('phone', contacts.phones, bound.phone));
      if (layer === 'binding' && action === 'verify') { this.chooseChannel(this.contactKind); }
      else { this.clearContactEditor(); }
      if (trialSaved) { this.contactStatus = 'trialDone'; }
    } catch (error) {
      if (current()) {
        this.contactStatus = 'error';
        if (action === 'send' && error instanceof ApiFailure && error.status === 429) { this.beginCountdown(error.retryAfterMs); }
      }
    }
  }

  private async refreshCaptcha(): Promise<void> {
    const identity = this.authConnectionIdentity();
    const previousId = this.captchaId;
    this.captchaId = ''; this.captchaImage = ''; this.captchaCode = '';
    try {
      const client = new Api(this.base, '', this.caPath);
      const image = await client.request<CaptchaImage>('/auth/captcha', 'POST', JSON.stringify({ previousId: previousId }));
      if (identity !== this.authConnectionIdentity() || this.mode !== 'register' || !this.captchaEnabled) { return; }
      if (!image.captchaId || image.imageBase64.length > 131072 || !image.imageBase64.startsWith('iVBOR')) { throw new Error('CAPTCHA_INVALID'); }
      this.captchaImage = 'data:image/png;base64,' + image.imageBase64;
      this.captchaId = image.captchaId;
    } catch (_) { this.contactStatus = 'captchaError'; }
  }
  private cooldownKey(): string { return this.authConnectionIdentity() + this.contactKind; }
  private updateCountdown(): void {
    this.remaining = ContactVerification.seconds(this.contactDeadlines.get(this.cooldownKey()) ?? 0, Date.now());
    if (this.countdownTimer >= 0) { clearTimeout(this.countdownTimer); this.countdownTimer = -1; }
    if (this.remaining > 0) { this.countdownTimer = setTimeout(() => this.updateCountdown(), 500); }
  }
  private beginCountdown(ms: number): void {
    this.contactDeadlines.set(this.cooldownKey(), Date.now() + ms);
    this.updateCountdown();
  }
  private chooseChannel(kind: string): void {
    this.clearContactEditor();
    this.contactKind = kind;
    this.updateCountdown();
  }
  private closeIdentity(): void {
    this.identityLayer = ''; this.showBindingHelp = false;
    this.clearContactEditor(); this.recoveryProof = ''; this.recoveryHints = []; this.recoveryHint = '';
    this.resetPassword = ''; this.resetRepeat = '';
    this.visitor = undefined; this.guestItems = []; this.guestReady = false; this.guestInput = ''; this.guestPending = '';
    if (this.guestTimer >= 0) { clearTimeout(this.guestTimer); this.guestTimer = -1; }
  }
  private async bindAfterSignup(): Promise<void> {
    this.identityLayer = 'binding';
    this.chooseChannel(this.mailEnabled ? 'email' : 'phone');
    await this.verificationAction('list');
  }
  private async lookupRecovery(): Promise<void> {
    const identity = this.authConnectionIdentity();
    this.contactStatus = '';
    try {
      await this.verifyEpoch();
      if (!this.mailEnabled && !this.smsRecovery) {
        await this.openSupport();
        return;
      }
      if (!/^[A-Za-z0-9_]{3,32}$/.test(this.username)) { this.identityLayer = 'recover'; return; }
      const client = new Api(this.base, '', this.caPath);
      const hints = await client.request<RecoveryOptions>('/auth/contact/options', 'POST', JSON.stringify({ username: this.username }));
      if (identity !== this.authConnectionIdentity()) { return; }
      const allowed: string[] = this.mailEnabled ? hints.email : [];
      this.recoveryHints = allowed.concat(this.smsRecovery ? hints.phone : []).filter((hint: string) => hint.indexOf('*') >= 0);
      if (!this.recoveryHints.length) { await this.openSupport(); return; }
      this.identityLayer = 'recover';
      this.recoveryHint = this.recoveryHints[0];
      this.chooseChannel(this.recoveryHint.includes('@') ? 'email' : 'phone');
    } catch (_) { this.identityLayer = 'recover'; this.contactStatus = 'error'; }
  }
  private async resetByContact(): Promise<void> {
    if (!this.recoveryProof || this.resetPassword.normalize('NFC') !== this.resetRepeat.normalize('NFC')) {
      this.contactStatus = 'mismatch'; return;
    }
    const problem = ContactVerification.passwordError(this.resetPassword, this.registrationMinimum);
    if (problem) { this.contactStatus = problem; return; }
    try {
      await new Api(this.base, '', this.caPath).request<Object>('/auth/contact/reset', 'POST',
        JSON.stringify({ proof: this.recoveryProof, newPassword: this.resetPassword }));
      await this.auth?.recovered(this.username);
      this.closeIdentity();
      await this.selectAuthMode('login');
    } catch (_) { this.contactStatus = 'error'; }
  }
  private async openSupport(): Promise<void> {
    this.closeIdentity(); this.identityLayer = 'guest';
    const client = new Api(this.base, '', this.caPath);
    this.visitor = client;
    try {
      await client.visitor<Object>('', '{}');
      if (client !== this.visitor) { return; }
      this.guestReady = true;
      await this.readSupport(client);
    } catch (_) { if (client === this.visitor) { this.contactStatus = 'error'; } }
  }
  private async readSupport(client: Api): Promise<void> {
    if (this.visitor !== client || !this.isPresenceVisible()) { return; }
    const sequence = ++this.guestSequence;
    if (this.guestTimer >= 0) { clearTimeout(this.guestTimer); this.guestTimer = -1; }
    try {
      const messages = await client.visitor<GuestHistory>('/history');
      if (this.visitor !== client || sequence !== this.guestSequence) { return; }
      this.guestItems = messages.items;
      if (this.guestPending && messages.items.some((item: GuestBubble) => item.clientId === this.guestPending)) {
        this.guestInput = ''; this.guestPending = '';
      }
      this.contactStatus = '';
      this.guestTimer = setTimeout(() => this.readSupport(client), 3500);
    } catch (_) {
      if (this.visitor === client && sequence === this.guestSequence) { this.contactStatus = 'error'; }
    }
  }
  private async submitSupport(): Promise<void> {
    const client = this.visitor;
    if (!client || !this.guestReady || !this.guestInput.trim()) { return; }
    if (!this.guestPending) { this.guestPending = util.generateRandomUUID(true); }
    try {
      await client.visitor<Object>('/messages', JSON.stringify({ clientId: this.guestPending, text: this.guestInput.trim() }));
      if (this.visitor !== client) { return; }
      this.guestInput = ''; this.guestPending = '';
      await this.readSupport(client);
    } catch (_) { if (this.visitor === client) { this.contactStatus = 'error'; } }
  }
  private async selectAuthMode(mode: string): Promise<void> {
    this.authNotice = ''; this.password = ''; this.confirmRegistration = ''; this.code = '';
    this.firstError = false; this.confirmError = false; this.clearContactEditor();
    if (mode === 'recover') {
      if (!this.deploymentId || !this.base.startsWith('https://')) { this.openConnectionForm(); return; }
      await this.lookupRecovery(); return;
    }
    this.mode = mode;
    if (mode === 'register' && this.deploymentId) {
      await this.verifyEpoch();
      if (this.captchaEnabled) { await this.refreshCaptcha(); }
    }
  }

  @Builder private bindingTip() {
    Text(this.contactLabel('bindHelp')).fontColor(this.foreground()).padding(14).constraintSize({ maxWidth: 280 })
  }
  @Builder private identityHeader() {
    Row({ space: 8 }) {
      Text(this.contactLabel(this.identityLayer === 'guest' ? 'guestChat' :
        this.identityLayer === 'binding' ? 'bindTitle' : 'recover'))
        .fontSize(22).fontWeight(FontWeight.Bold).fontColor(this.foreground()).layoutWeight(1)
      if (this.identityLayer === 'binding') {
        Button('?').type(ButtonType.Circle).width(44).height(44).fontSize(22)
          .fontColor('#1551AB').backgroundColor('#DCEAFF').accessibilityText(this.contactLabel('bindHelp'))
          .onClick(() => { this.showBindingHelp = !this.showBindingHelp; })
          .bindPopup(this.showBindingHelp, { builder: this.bindingTip, placement: Placement.Bottom, enableArrow: true,
            popupColor: this.bubble(), onStateChange: (event) => { this.showBindingHelp = event.isVisible; } })
      }
    }.width('100%')
  }
  @Builder private visitorMessages() {
    Text(this.contactLabel('guestWarn')).fontColor(this.secondaryText())
    Scroll(this.guestScroller) {
      Column({ space: 8 }) {
        ForEach(this.guestItems, (item: GuestBubble) => {
          Row() {
            Text(item.text).fontColor(this.foreground()).padding(12).constraintSize({ maxWidth: '88%' })
              .borderRadius(12).backgroundColor(item.own ? this.bubble() : this.panel())
          }.width('100%').justifyContent(item.own ? FlexAlign.End : FlexAlign.Start)
        })
      }.width('100%').onAreaChange((old: Area, current: Area) => {
        if (old.height !== current.height) { this.guestScroller.scrollEdge(Edge.Bottom); }
      })
    }.width('100%').height(Math.max(150, this.screenHeight * 0.42))
    Row({ space: 8 }) {
      TextInput({ text: this.guestInput }).jobsInputStyle(this.fontScale, this.fieldColors())
        .enabled(!this.busy).layoutWeight(1).height(48).maxLength(2000)
        .onChange((value: string) => { this.guestInput = value; this.guestPending = ''; })
      Button(this.t('send')).height(48).enabled(!this.busy && this.guestReady && !!this.guestInput.trim())
        .onClick(() => this.run(async () => this.submitSupport()))
    }.width('100%')
    if (this.contactStatus) {
      Text(this.contactLabel('error')).fontColor(this.validationColor())
      this.action('retry', () => this.run(async () => {
        if (this.guestReady && this.visitor) { await this.readSupport(this.visitor); }
        else { await this.openSupport(); }
      }))
    }
  }
  @Builder private recoveryEntry() {
    if (this.recoveryProof) {
      TextInput({ text: this.resetPassword, placeholder: '🔒 ' + this.p('new') })
        .jobsInputStyle(this.fontScale, this.fieldColors()).height(50).type(InputType.Password)
        .onChange((value: string) => { this.resetPassword = value; this.contactStatus = ''; })
      TextInput({ text: this.resetRepeat, placeholder: '✓ ' + this.p('confirm') })
        .jobsInputStyle(this.fontScale, this.fieldColors()).height(50).type(InputType.Password)
        .onChange((value: string) => { this.resetRepeat = value; this.contactStatus = ''; })
      this.action('save', () => this.run(async () => this.resetByContact()), true)
      if (this.contactStatus) { Text(this.contactLabel(this.contactStatus).replace('{n}', String(this.registrationMinimum))).fontColor(this.validationColor()) }
    } else if (this.recoveryHints.length === 0) {
      TextInput({ text: this.username, placeholder: '👤 ' + this.t('username') }).jobsInputStyle(this.fontScale, this.fieldColors())
        .height(50).enabled(!this.busy).onChange((name: string) => { this.username = name; })
      Button(this.t('continue')).enabled(!this.busy && !!this.username.trim()).height(48)
        .onClick(() => this.run(async () => this.lookupRecovery()))
      if (this.contactStatus) { Text(this.contactLabel(this.contactStatus)).fontColor(this.validationColor()) }
    } else {
      ForEach(this.recoveryHints, (hint: string) => {
        Button(hint).height(46).enabled(!this.busy)
          .backgroundColor(this.recoveryHint === hint ? this.accentText() : this.bubble())
          .fontColor(this.recoveryHint === hint ? this.panel() : this.foreground())
          .onClick(() => { this.recoveryHint = hint; this.chooseChannel(hint.includes('@') ? 'email' : 'phone'); })
      })
      this.contactEditor(false)
    }
    Button(this.contactLabel('guestChat')).height(46).enabled(!this.busy)
      .onClick(() => this.run(async () => this.openSupport()))
  }
  @Builder private identityOverlay() {
    if (this.identityLayer === 'offer') {
      Column() {
        Column({ space: 18 }) {
          Text(this.contactLabel('bindAsk')).fontColor(this.foreground()).fontSize(19).fontWeight(FontWeight.Medium)
          this.action('continue', () => this.run(async () => this.bindAfterSignup()), true)
          this.action('cancel', () => this.closeIdentity())
        }.width('85%').constraintSize({ maxWidth: 420 }).backgroundColor(this.panel()).padding(20).borderRadius(18)
      }.justifyContent(FlexAlign.Center).height('100%').width('100%').backgroundColor('#66000000')
    } else {
      Scroll() {
        Column({ space: 16 }) {
          this.identityHeader()
          if (this.identityLayer === 'guest') { this.visitorMessages() }
          else if (this.identityLayer === 'recover') { this.recoveryEntry() }
          else {
            if (this.mailEnabled && this.smsEnabled) {
              Row({ space: 8 }) {
                ForEach(['email', 'phone'], (kind: string) => {
                  Button(this.contactLabel(kind === 'email' ? 'bindMail' : 'bindPhone')).height(48).layoutWeight(1)
                    .backgroundColor(kind === this.contactKind ? this.accentText() : this.bubble())
                    .fontColor(kind === this.contactKind ? this.panel() : this.foreground())
                    .enabled(!this.busy).onClick(() => this.chooseChannel(kind))
                })
              }.width('100%')
            }
            ForEach(this.contactEntries, (item: DisplayContact) => {
              if (item.kind === this.contactKind && item.verified) {
                Text(item.value + ' ✓ ' + this.contactLabel('verified')).fontColor(this.accentText())
              }
            })
            this.contactEditor(false)
          }
          this.action('back', () => this.closeIdentity())
        }.width('100%').padding({ top: 42, left: 20, right: 20, bottom: 32 })
      }.height('100%').width('100%').backgroundColor(this.surface()).align(Alignment.Top)
    }
  }
  @Builder private imageChallenge() {
    Row({ space: 8 }) {
      TextInput({ placeholder: '▧ ' + this.contactLabel('captcha'), text: this.captchaCode }).height(52).layoutWeight(1)
        .jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Number).maxLength(5).enabled(!!this.captchaId && !this.busy)
        .onChange((value: string) => { this.contactStatus = ''; this.captchaCode = value.replace(/[^0-9]/g, ''); })
      Button() {
        if (this.captchaImage) { Image(this.captchaImage).width('100%').height('100%').objectFit(ImageFit.Contain) }
        else { Text(this.t('retry')).fontColor(this.accentText()) }
      }.type(ButtonType.Normal).width('40%').height(50).backgroundColor(this.bubble()).padding(0)
        .enabled(!this.busy).accessibilityText(this.contactLabel('captcha')).onClick(() => {
          this.contactStatus = ''; this.run(async () => this.refreshCaptcha());
        })
    }.width('100%')
    if (this.contactStatus) { Text(this.contactLabel(this.contactStatus)).fontColor(this.validationColor()) }
  }
  private changePhone(raw: string): void {
    this.clearChallenge();
    const draft = PhoneDirectory.parse(raw, this.phoneRegion);
    this.phoneRegion = draft.region;
    this.contactPrefix = draft.local;
  }
  private regionName(region: PhoneRegion): string {
    if (this.language === 'zh-Hans') { return region.chinese; }
    if (this.regionLanguage !== this.language) {
      this.regionLanguage = this.language;
      this.regionNames.clear();
    }
    const cached = this.regionNames.get(region.iso);
    if (cached) { return cached; }
    let label = region.english;
    try {
      const display = i18n.System.getDisplayCountry(region.iso, this.language, true);
      if (display && display !== region.iso) { label = display; }
    } catch (_) {}
    this.regionNames.set(region.iso, label);
    return label;
  }
  private matchingRegions(): PhoneRegion[] {
    if (this.regionQuery.trim().length === 0) { return PhoneDirectory.regions; }
    return PhoneDirectory.regions.filter((region: PhoneRegion) => region.matches(this.regionQuery, this.regionName(region)));
  }
  private selectRegion(region: PhoneRegion): void {
    this.regionPicker = false;
    if (region.iso === this.phoneRegion.iso || this.busy) { return; }
    // Sharing a dial code does not authorize reuse of the previous challenge.
    this.clearChallenge();
    this.phoneRegion = region;
    this.updateCountdown();
  }
  @Builder private callingCodeSheet() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Text(this.contactLabel('countryTitle')).fontColor(this.foreground()).fontSize(20).fontWeight(FontWeight.Bold).layoutWeight(1)
        Button(this.t('cancel')).height(44).backgroundColor(this.bubble()).fontColor(this.foreground())
          .onClick(() => { this.regionPicker = false; })
      }.width('100%')
      TextInput({ placeholder: this.contactLabel('countrySearch'), text: this.regionQuery })
        .jobsInputStyle(this.fontScale, this.fieldColors()).height(48).width('100%').maxLength(64)
        .cancelButton({ style: CancelButtonStyle.INPUT })
        .onChange((query: string) => {
          this.regionQuery = query;
          this.regionScroller.scrollEdge(Edge.Top);
        })
      if (!this.matchingRegions().length) { Text(this.t('empty')).fontColor(this.secondaryText()).padding(16) }
      List({ scroller: this.regionScroller }) {
        ForEach(this.matchingRegions(), (region: PhoneRegion) => {
          ListItem() {
            Row({ space: 10 }) {
              Text(region.flag).fontSize(24)
              Text(this.regionName(region)).fontSize(16).fontColor(this.foreground()).layoutWeight(1)
              if (region.iso === this.phoneRegion.iso) { Text('✓').fontColor(this.accentText()) }
              Text(region.dial).fontSize(16).fontColor(this.accentText())
            }.width('100%').padding({ top: 13, bottom: 13, left: 4, right: 4 }).constraintSize({ minHeight: 54 })
              .accessibilityText(this.regionName(region) + ' ' + region.dial)
              .onClick(() => this.selectRegion(region))
          }
        }, (region: PhoneRegion) => region.iso + this.language)
      }.width('100%').layoutWeight(1).divider({ strokeWidth: 1, color: this.separator() })
    }.width('100%').height('100%').padding({ top: 6, left: 18, right: 18, bottom: 18 })
  }
  @Builder private phoneEditor() {
    Button(this.phoneRegion.flag + ' ' + this.phoneRegion.dial + ' ▾')
      .height(50).borderRadius(12).padding({ left: 10, right: 10 })
      .fontSize(16).backgroundColor(this.bubble()).fontColor(this.foreground()).enabled(!this.busy)
      .accessibilityText(this.contactLabel('countryTitle') + ' ' + this.regionName(this.phoneRegion) + ' ' + this.phoneRegion.dial)
      .onClick(() => { this.regionQuery = ''; this.regionPicker = true; })
      .bindSheet(this.regionPicker, this.callingCodeSheet(), {
        height: SheetSize.LARGE, showClose: false, backgroundColor: this.panel(),
        onDisappear: () => { this.regionPicker = false; }
      })
    TextInput({ text: this.contactPrefix, placeholder: this.contactLabel('phone') })
      .jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.PhoneNumber)
      .height(50).layoutWeight(1).maxLength(40).enabled(!this.busy)
      .onChange((value: string) => this.changePhone(value))
  }
  private contactAvailable(): boolean {
    return this.contactKind === 'phone' ? this.smsEnabled : this.mailEnabled && this.mailDelivery;
  }
  @Builder private contactEditor(profile: boolean) {
    Column({ space: 9 }) {
      Text(this.contactLabel(profile ? 'contacts' : (this.contactKind === 'email' ? 'bindMail' : 'bindPhone'))).fontColor(this.foreground()).fontWeight(FontWeight.Medium)
      if (profile) {
        ForEach(this.contactEntries, (item: DisplayContact) => {
          Column({ space: 4 }) {
            Text(item.value).width('100%').fontColor(this.foreground()).wordBreak(WordBreak.BREAK_ALL)
            Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
              if (item.verified) { Text('✓ ' + this.contactLabel('verified')).fontColor(this.accentText()) }
              Button(item.verified || (item.kind === 'phone' ? !this.smsEnabled : !this.mailEnabled || !this.mailDelivery)
                ? this.contactLabel('edit') : this.contactLabel('verify') + ' / ' + this.contactLabel('edit'))
                .height(46).enabled(!this.busy).onClick(() => {
                  this.chooseChannel(item.kind); this.editingValue = item.value;
                  if (item.kind === 'phone') { this.changePhone(item.value); }
                  else { this.contactPrefix = item.value.split('@')[0]; this.contactDomain = item.value.split('@')[1] ?? ''; }
                })
              Button(this.contactLabel('remove')).height(46).enabled(!this.busy).onClick(() => {
                AlertDialog.show({ title: this.contactLabel('remove'), message: item.value,
                  primaryButton: { value: this.contactLabel('remove'), action: () => this.run(async () => this.verificationAction('remove', item)) },
                  secondaryButton: { value: this.t('cancel'), action: () => {} } });
              })
            }
          }
        }, (item: DisplayContact) => item.kind + item.value + String(item.verified))
        Row({ space: 8 }) {
          ForEach(['email', 'phone'], (kind: string) => {
            Button(this.contactLabel(kind === 'email' ? 'mail' : 'phone')).height(46).enabled(!this.busy)
              .backgroundColor(this.contactKind === kind ? this.accentText() : this.bubble())
              .fontColor(this.contactKind === kind ? this.panel() : this.foreground())
              .onClick(() => { this.chooseChannel(kind); })
          })
        }
      }
      Row({ space: 6 }) {
        if (this.contactKind === 'phone') { this.phoneEditor() }
        else {
          TextInput({ text: this.contactPrefix, placeholder: this.contactLabel('prefix') })
            .jobsInputStyle(this.fontScale, this.fieldColors()).height(50).layoutWeight(1).enabled(!this.busy)
            .onChange((value: string) => { this.clearChallenge(); this.contactPrefix = value.replace(/@/g, ''); })
          Text('@').fontColor(this.foreground())
          TextInput({ text: this.contactDomain, placeholder: this.contactLabel('domain') })
            .jobsInputStyle(this.fontScale, this.fieldColors()).height(50).layoutWeight(1).enabled(!this.busy)
            .onChange((value: string) => { this.clearChallenge(); this.contactDomain = value.replace(/@/g, ''); })
        }
      }
      if (profile && this.contactValue() !== this.editingValue) {
        Button(this.t('save')).height(46).enabled(!this.busy && this.contactReady()).onClick(() => this.run(async () => this.verificationAction('save')))
      }
      if (this.identityLayer !== 'recover' && !this.contactAvailable()) {
        if (this.contactKind === 'email') { Text(this.contactLabel('unavailable')).fontColor(this.secondaryText()) }
      } else if (!this.editingValue || this.contactValue() === this.editingValue) {
        if (this.identityLayer !== 'recover' && this.contactKind === 'phone' && !this.phoneDelivery) {
          Text(this.contactLabel('trial')).fontColor(this.secondaryText())
        }
        Row({ space: 8 }) {
          if (this.contactChallenge) {
            TextInput({ text: this.contactCode, placeholder: this.contactLabel(this.simulatedSMS ? 'trialCode' : 'code') })
              .jobsInputStyle(this.fontScale, this.fieldColors()).height(48)
              .type(this.simulatedSMS ? InputType.Normal : InputType.Number)
              .maxLength(this.simulatedSMS ? 128 : 6).layoutWeight(1).enabled(!this.busy)
              .onChange((code: string) => { this.contactCode = code; })
          }
          Button(this.remaining > 0 ? this.remaining + 's' : this.contactLabel('otpSend'))
            .height(48).enabled(!this.busy && !this.remaining && this.contactReady() &&
              ContactVerification.matches(this.contactValue(), this.recoveryHint))
            .onClick(() => this.run(async () => this.verificationAction('send')))
        }.width('100%')
        if (this.contactChallenge) {
          Button(this.contactLabel('verify')).height(48).width('100%')
            .enabled(!this.busy && ContactVerification.validCode(this.contactCode, this.simulatedSMS))
            .onClick(() => this.run(async () => this.verificationAction('verify')))
        }
      }
      if (this.editingValue) {
        Button(this.t('cancel')).height(46).enabled(!this.busy).onClick(() => this.clearContactEditor())
      }
      if (this.contactStatus) {
        Text(this.contactLabel(this.contactStatus)).fontColor(this.contactStatus === 'trialDone' ? this.accentText() : this.validationColor())
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
  private contactReady(): boolean {
    if (this.contactKind === 'phone') { return /^\+[1-9][0-9]{6,14}$/.test(this.contactValue()); }
    return this.contactPrefix.trim().length > 0 && this.contactDomain.trim().length > 0;
  }

  private applyFeatures(bootstrap: Bootstrap): void {
    this.registrationMinimum = PasswordRules.minimum(bootstrap.registrationPasswordMinimum);
    this.mailEnabled = bootstrap.features?.email_otp === true;
    this.smsEnabled = bootstrap.features?.sms_otp === true;
    this.smsRecovery = ContactVerification.smsRecovery(this.smsEnabled, bootstrap.features?.sms_recovery === true);
    this.captchaEnabled = bootstrap.features?.registration_captcha === true;
    if (!this.captchaEnabled) { this.captchaCode = ''; this.captchaId = ''; this.captchaImage = ''; }
    this.videoCallsSupported = bootstrap.features?.video_calls === true;
    this.sendAdmissionSupported = Rules.admissionSupported(bootstrap, this.deploymentId);
    this.roleAdmissionSupported = Rules.roleAdmissionSupported(bootstrap, this.deploymentId);
    this.forwardingSupported = bootstrap.features?.forwarding === true;
    this.peerReceiptsSupported = bootstrap.features?.peer_read_receipts === true;
    this.mentionsSupported = bootstrap.features?.mentions === true;
    this.announcementsSupported = bootstrap.features?.announcements === true;
    if (!this.announcementsSupported) { this.announcement = undefined; this.announcementCandidate = undefined; }
  }
  private async refreshMentionProjections(conversation: Conversation): Promise<void> {
    const namespace = this.namespace();
    const key = 'mention-review:' + conversation.id;
    const after = await this.store.value(namespace, key);
    let ids = await this.store.unreadMentionIds(namespace, conversation.id, after);
    if (ids.length === 0 && after.length > 0) { ids = await this.store.unreadMentionIds(namespace, conversation.id, ''); }
    for (const id of ids) {
      try {
        const message = await this.api().request<Message>('/messages/' + encodeURIComponent(id));
        if (namespace !== this.namespace()) { return; }
        if (message.id !== id || message.conversationId !== conversation.id) { throw new Error('Mention source scope mismatch'); }
        await this.store.put(namespace, message, false);
        if (!Rules.mentionUnread(true, message, this.userId, false)) { await this.store.dismissMention(namespace, id); }
      } catch (error) {
        if (namespace !== this.namespace()) { return; }
        if (String(error).includes('HTTP 403') || String(error).includes('HTTP 404')) { await this.store.dismissMention(namespace, id); await this.store.remove(namespace, id, false); }
        else { throw error as Error; }
      }
      await this.store.setValue(namespace, key, id);
    }
  }
  private async selectMentions(): Promise<void> {
    const conversation = this.conversation;
    const namespace = this.namespace();
    if (!conversation || conversation.kind !== 'group' || this.editId.length > 0) { return; }
    await this.verifyEpoch();
    if (!this.mentionsSupported) { throw new Error(this.t('featureUnavailable')); }
    const current = await this.api().request<Conversation>('/conversations/' + encodeURIComponent(conversation.id));
    const members = await this.api().request<MemberList>('/conversations/' + encodeURIComponent(conversation.id) + '/members');
    if (namespace !== this.namespace() || this.conversation?.id !== conversation.id) { return; }
    this.conversation = current; this.members = members.items; this.page = 'mentions';
  }
  private toggleMention(member: GroupMember): void {
    if (this.mentionedUserIds.includes(member.id)) { this.mentionedUserIds = this.mentionedUserIds.filter((id: string) => id !== member.id); }
    else {
      if (this.mentionedUserIds.length >= 20) { this.setInfo('mentionLimit'); return; }
      this.mentionedUserIds = this.mentionedUserIds.concat([member.id]);
    }
    this.mentionAll = false; this.persistDraft();
  }
  private async reconcileMessage(row: Message): Promise<void> {
    const namespace = this.namespace();
    try {
      if (!await this.ensureSync().resolve(row.clientMsgId)) { throw new Error(this.t('originalNotFound')); }
      if (namespace !== this.namespace()) { return; }
      if (this.conversation?.id === row.conversationId) { this.rows = await this.visibleRows(row.conversationId); }
      this.setInfo('originalMessageFound');
    } catch (error) {
      if (error instanceof ApiFailure && error.status === 404 && error.code === 'MESSAGE_RESULT_NOT_FOUND') {
        this.setInfo('originalNotFound'); return;
      }
      throw error as Error;
    }
  }
  private async loadAnnouncement(): Promise<void> {
    const conversation = this.conversation;
    const namespace = this.namespace();
    this.announcement = undefined;
    if (!conversation || conversation.kind !== 'group' || !this.announcementsSupported) { return; }
    const identity = this.syncIdentity(); const guard = await this.syncData.ready(identity); const life = this.syncLife;
    const raw = await this.store.value(this.operationNamespace(), 'announcement:' + conversation.id);
    this.announcementPending = raw.length > 0;
    this.announcementRejected = raw.length > 0 && (JSON.parse(raw) as AnnouncementIntent).rejected === true;
    const result = await this.api().request<Announcement>('/conversations/' + encodeURIComponent(conversation.id) + '/announcement');
    if (namespace !== this.namespace() || this.conversation?.id !== conversation.id) { return; }
    if (result.conversationId !== conversation.id || !/^(0|[1-9][0-9]*)$/.test(result.version)) { throw new Error('Invalid announcement'); }
    // Never keep a source body on an unavailable or expired response.
    if (result.state !== 'active') { result.message = undefined; }
    if (result.message) { SyncRules.message(JSON.stringify(result.message)); if (result.message.conversationId !== conversation.id || life !== this.syncLife || !await this.syncData.canShow(identity, guard, result.message.id)) { result.message = undefined; result.state = 'unavailable'; } }
    if (life !== this.syncLife || namespace !== this.namespace()) { return; }
    this.announcement = result;
  }
  private async showAnnouncement(): Promise<void> {
    this.announcementCandidate = undefined; this.page = 'announcement';
    await this.loadAnnouncement();
  }
  private async stageAnnouncement(row: Message): Promise<void> {
    const conversation = this.conversation;
    const namespace = this.namespace();
    if (!conversation || conversation.kind !== 'group') { return; }
    await this.verifyEpoch();
    if (!this.announcementsSupported) { throw new Error(this.t('featureUnavailable')); }
    const identity = this.syncIdentity(); const guard = await this.syncData.ready(identity); const life = this.syncLife;
    const current = await this.api().request<Conversation>('/conversations/' + encodeURIComponent(conversation.id));
    const source = await this.api().request<Message>('/messages/' + encodeURIComponent(row.id));
    if (namespace !== this.namespace() || this.conversation?.id !== conversation.id) { return; }
    SyncRules.message(JSON.stringify(source));
    if (source.id !== row.id || life !== this.syncLife || !await this.syncData.canShow(identity, guard, source.id)) { return; }
    if (source.conversationId !== conversation.id || current.ownerId !== this.userId || !Rules.writable(current)) { throw new Error(this.t('readOnly')); }
    Rules.sourceContentVersion(source);
    this.conversation = current; this.announcementCandidate = source; this.announcementExpiry = 'never'; this.page = 'announcement';
    await this.loadAnnouncement();
  }
  private confirmAnnouncement(clear: boolean): void {
    const conversation = this.conversation;
    const current = this.announcement;
    if (!conversation || !current || !current.canManage || this.announcementPending || (!clear && !this.announcementCandidate)) { return; }
    const intent = Rules.announcementIntent(conversation, clear ? undefined : this.announcementCandidate, current.version, util.generateRandomUUID(true), clear ? '' : Rules.announcementExpiry(this.announcementExpiry, Date.now()));
    // The confirmation refers to this snapshot, even if polling finds a newer one.
    this.confirmChange(clear ? 'announcementClear' : 'announcementSet', async () => this.publishAnnouncement(intent));
  }
  private async publishAnnouncement(intent: AnnouncementIntent): Promise<void> {
    const conversation = this.conversation;
    const namespace = this.namespace();
    const operationNamespace = this.operationNamespace();
    if (!conversation || conversation.id !== intent.conversationId || this.announcementPending) { return; }
    // Commit the immutable reference request before the first HTTP attempt.
    await this.store.setValue(operationNamespace, 'announcement:' + conversation.id, JSON.stringify(intent));
    if (namespace !== this.namespace()) { return; }
    this.announcementPending = true; this.announcementRejected = false;
    await this.reconcileAnnouncement();
  }
  private async reconcileAnnouncement(): Promise<void> {
    const conversation = this.conversation;
    const namespace = this.namespace();
    const operationNamespace = this.operationNamespace();
    if (!conversation) { return; }
    const key = 'announcement:' + conversation.id;
    const raw = await this.store.value(operationNamespace, key);
    if (raw.length === 0) { return; }
    const intent = JSON.parse(raw) as AnnouncementIntent;
    const payload = JSON.parse(intent.body) as AnnouncementMutation;
    if (intent.conversationId !== conversation.id || !['PUT', 'DELETE'].includes(intent.method) || payload.requestId.length < 8) { throw new Error('Original announcement scope mismatch'); }
    await this.verifyEpoch();
    if (!this.announcementsSupported || namespace !== this.namespace()) { throw new Error(this.t('featureUnavailable')); }
    const path = '/conversations/' + encodeURIComponent(intent.conversationId) + '/announcement';
    let operation: AnnouncementOperation;
    try { operation = await this.api().request<AnnouncementOperation>(path + '/operations/' + encodeURIComponent(payload.requestId)); }
    catch (error) {
      if (!String(error).includes('HTTP 404')) { throw error as Error; }
      if (!this.roleAdmissionSupported) { throw new Error(this.t('featureUnavailable')); }
      intent.rejected = false; this.announcementRejected = false;
      await this.store.setValue(operationNamespace, key, JSON.stringify(intent));
      try { operation = await this.api().request<AnnouncementOperation>(path, intent.method === 'PUT' ? 'PUT' : 'DELETE', intent.body); }
      catch (writeError) {
        if (Rules.announcementRejected(String(writeError))) { intent.rejected = true; await this.store.setValue(operationNamespace, key, JSON.stringify(intent)); this.announcementRejected = true; }
        throw writeError as Error;
      }
    }
    if (namespace !== this.namespace()) { return; }
    if (operation.operationId !== payload.requestId || operation.status !== 'applied') { throw new Error('Original announcement incomplete'); }
    // Even current=true is an original fact; GET is the only current display.
    await this.loadAnnouncement();
    if (namespace !== this.namespace()) { return; }
    await this.store.setValue(operationNamespace, key, '');
    this.announcementPending = false; this.announcementRejected = false; this.announcementCandidate = undefined;
    this.setInfo(operation.current ? 'announcementUpdated' : 'originalOnly');
  }
  private async discardRejectedAnnouncement(): Promise<void> {
    const conversation = this.conversation;
    if (!conversation || !this.announcementRejected) { return; }
    const raw = await this.store.value(this.operationNamespace(), 'announcement:' + conversation.id);
    if (raw.length === 0 || (JSON.parse(raw) as AnnouncementIntent).rejected !== true) { return; }
    await this.store.setValue(this.operationNamespace(), 'announcement:' + conversation.id, '');
    this.announcementPending = false; this.announcementRejected = false; this.announcementCandidate = undefined;
    await this.loadAnnouncement();
  }
  @Builder private sessionsView() {
    Column({ space: 12 }) {
      this.action('back', () => this.page = 'settings')
      Text(this.t('sessions')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      if (this.deviceSessions.length === 0) { this.emptyWith(() => this.run(async () => { this.deviceSessions = (await this.api().request<SessionList>('/auth/sessions')).items; })) }
      ForEach(this.deviceSessions, (device: DeviceSession) => {
        Column({ space: 8 }) {
          Text(device.name + (device.deviceId === this.deviceId ? ' · ' + this.t('currentDevice') : '')).fontColor(this.foreground())
          Text(device.createdAt + ' → ' + device.expiresAt).fontSize(JobsIMTypeSize.Metadata * this.fontScale).fontColor(this.secondaryText())
          this.action('revoke', () => this.confirmChange('revoke', async () => this.revokeSession(device)))
        }.width('100%')
      }, (device: DeviceSession) => device.deviceId)
    }.padding(20)
  }
  @Builder private reportsView() {
    Column({ space: 12 }) {
      this.action('back', () => this.page = 'chats')
      Text(this.t('report')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      Flex({ wrap: FlexWrap.Wrap }) { ForEach(['message', 'user', 'conversation'], (kind: string) => { Button(this.t(kind === 'user' ? 'contacts' : kind === 'conversation' ? 'chats' : 'message')).height(48).backgroundColor(this.reportType === kind ? '#287C66' : this.bubble()).fontColor(this.reportType === kind ? '#FFFFFF' : this.foreground()).onClick(() => { this.reportType = kind; this.reportTarget = ''; }) }) }
      TextInput({ placeholder: this.t('targetId'), text: this.reportTarget }).jobsInputStyle(this.fontScale, this.fieldColors()).onChange((value: string) => this.reportTarget = value)
      TextArea({ placeholder: this.t('reportReason'), text: this.reportReason }).jobsTextAreaStyle(this.fontScale, this.fieldColors()).height(120).onChange((value: string) => this.reportReason = value)
      this.action('report', () => this.run(async () => this.submitReport()))
      this.action('retryOriginal', () => this.run(async () => this.submitReport(true)))
      this.action('myReports', () => this.run(async () => this.showReports()))
      if (this.reports.length === 0) { this.emptyWith(() => this.run(async () => this.showReports())) }
      ForEach(this.reports, (report: Report) => { Column({ space: 6 }) { Text(report.targetType + ' · ' + report.targetId).fontColor(this.foreground()); Text(report.reason).fontColor(this.foreground()); Text(report.state + ' · ' + report.createdAt).fontColor(this.foreground()) }.width('100%').padding(12).backgroundColor(this.bubble()) }, (report: Report) => report.id)
    }.padding(20).width('100%')
  }
  @Builder private action(label: string, handler: () => void, prominent: boolean = false) {
    Button(this.t(label))
      .type(ButtonType.Normal)
      .borderRadius(12)
      .height(48)
      .fontSize(JobsIMTypeSize.Control * this.fontScale)
      .fontWeight(FontWeight.Medium)
      .backgroundColor(prominent ? '#287C66' : this.bubble())
      .fontColor(prominent ? '#FFFFFF' : this.foreground())
      .enabled(!this.busy)
      .onClick(handler)
  }
  @Builder private empty() {
    this.emptyWith(() => this.run(async () => this.reload()))
  }
  @Builder private emptyWith(retry: () => void) {
    Column({ space: 12 }) {
      Text(this.t('empty')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      Text(this.t('emptyHelp'))
        .fontSize(JobsIMTypeSize.Control * this.fontScale)
        .fontColor(this.secondaryText())
        .textAlign(TextAlign.Center)
      this.action('refresh', retry)
    }.width('100%').padding({ top: 28, bottom: 28, left: 16, right: 16 })
  }
  private authReady(): boolean {
    return !this.busy && !!this.username.trim() && !!this.password.trim() &&
      (this.mode !== 'register' || !this.captchaEnabled || (!!this.captchaId && /^[0-9]{5}$/.test(this.captchaCode)));
  }
  @Builder private authentication() {
    Column({ space: 18 }) {
      AuthLogo({ mode: this.mode })
      Text(this.t('welcome')).fontSize(JobsIMTypeSize.Welcome * this.fontScale).fontWeight(FontWeight.Bold).fontColor(this.foreground()).width('100%')
      Text(this.t('connectionHelp')).fontSize(JobsIMTypeSize.Body * this.fontScale).fontColor(this.secondaryText()).width('100%')
      Flex({ wrap: FlexWrap.Wrap }) { ForEach(['login', 'register', 'recover'], (key: string) => { Button(key === 'recover' ? this.contactLabel('recover') : this.t(key)).type(ButtonType.Normal).backgroundColor(this.mode === key ? '#287C66' : this.bubble()).fontColor(this.mode === key ? '#FFFFFF' : this.foreground()).height(48).margin({ right: 8, bottom: 8 }).enabled(!this.busy).onClick(() => { this.run(async () => this.selectAuthMode(key)); }) }) }
      TextInput({ placeholder: '👤 ' + this.t('username'), text: this.username }).jobsInputStyle(this.fontScale, this.fieldColors()).height(52).onChange((value: string) => { this.clearChallenge(); this.username = value; })
      if (this.mode === 'register' && this.firstError) {
        Text(this.contactLabel(ContactVerification.passwordError(this.password, this.registrationMinimum) || 'rule').replace('{n}', String(this.registrationMinimum))).fontColor(this.validationColor()).width('100%')
      }
      TextInput({ placeholder: '🔒 ' + this.t('password'), text: this.password }).jobsInputStyle(this.fontScale, this.fieldColors())
        .type(InputType.Password).height(52).cancelButton({ style: CancelButtonStyle.INPUT })
        .border({ width: this.firstError ? 2 : 1, color: this.firstError ? this.validationColor() : this.fieldColors().border })
        .onChange((value: string) => { this.password = value; this.firstError = false; this.confirmError = false; })
      if (this.mode === 'register') {
        if (this.confirmError) {
          Text(this.contactLabel(this.confirmationIssue() || 'mismatch').replace('{n}', String(this.registrationMinimum)))
            .fontColor(this.validationColor()).width('100%')
        }
        TextInput({ placeholder: '✓ ' + this.p('confirm'), text: this.confirmRegistration }).jobsInputStyle(this.fontScale, this.fieldColors())
          .type(InputType.Password).height(52).cancelButton({ style: CancelButtonStyle.INPUT })
          .border({ width: this.confirmError ? 2 : 1, color: this.confirmError ? this.validationColor() : this.fieldColors().border })
          .onFocus(() => { this.firstError = !this.validRegistrationPassword(); })
          .onChange((value: string) => { this.confirmRegistration = value; this.confirmError = false; })
          .onBlur(() => { this.confirmError = !!this.confirmRegistration && !!this.confirmationIssue(); })
        if (this.captchaEnabled) { this.imageChallenge() }
      }
      if (this.mode === 'login') { TextInput({ placeholder: '🔑 ' + this.t('otp'), text: this.code }).jobsInputStyle(this.fontScale, this.fieldColors()).height(52).onChange((value: string) => this.code = value) }
      Button(this.t(this.mode)).type(ButtonType.Normal).height(48).borderRadius(12).width('100%')
        .enabled(this.authReady()).backgroundColor(this.authReady() ? '#287C66' : this.separator())
        .fontColor(this.authReady() ? '#FFFFFF' : this.secondaryText())
        .onClick(() => this.run(async () => this.submitAuth()))
      if (this.mode === 'login' && this.canReturnToAccount()) {
        Button() {
          Row({ space: 8 }) {
            Path({ width: 18, height: 18, commands: 'M 11 3 L 5 9 L 11 15' })
              .stroke(this.accentText()).strokeWidth(2).fill(Color.Transparent)
            Text(this.accountText('return')).fontSize(JobsIMTypeSize.Control * this.fontScale).fontColor(this.accentText())
          }
        }.type(ButtonType.Normal).constraintSize({ minHeight: 48 }).borderRadius(12).backgroundColor(this.bubble())
          .accessibilityText(this.accountText('return'))
          .enabled(!this.busy).onClick(() => this.returnToAccount())
      }
      if (this.authNotice) {
        Text(this.accountText(this.authNotice)).fontColor(this.foreground()).fontSize(JobsIMTypeSize.Control * this.fontScale)
      }
      if (this.mode === 'login') { this.action('authVerifyAgain', () => this.confirmChange('authVerifyAgain', async () => this.submitAuth(true), this.t('authVerifyExplanation'))) }
      Text(this.t('authUnknownHelp')).fontColor(this.secondaryText()).fontSize(JobsIMTypeSize.Control * this.fontScale)
      this.action('connect', () => this.openConnectionForm())
    }.padding(24).width('100%')
  }
  @Builder private connectionForm() {
    Column({ space: 16 }) {
      Text(this.t('connect')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      Text(this.t('connectionHelp')).fontSize(JobsIMTypeSize.Body * this.fontScale).fontColor(this.secondaryText())
      Row({ space: 8 }) {
        TextInput({ placeholder: this.t('server'), text: this.connectionAddress }).jobsInputStyle(this.fontScale, this.fieldColors())
          .layoutWeight(1).height(52).enabled(!this.importingConnectionAddress)
          .onFocus(() => { if (!this.connectionAddress.length) { this.editConnectionAddress('http://'); } })
          .onChange((value: string) => this.editConnectionAddress(value))
        Button(this.t('clearServerAddress')).type(ButtonType.Normal).height(48)
          .fontSize(JobsIMTypeSize.Control * this.fontScale).backgroundColor(this.bubble()).fontColor(this.foreground())
          .enabled(!this.busy && !this.importingConnectionAddress && this.connectionAddress.length > 0)
          .onClick(() => this.editConnectionAddress(''))
      }.width('100%')
      Button(this.t('importDeploymentAddress')).type(ButtonType.Normal).height(48)
        .fontSize(JobsIMTypeSize.Control * this.fontScale).backgroundColor(this.bubble()).fontColor(this.foreground())
        .enabled(!this.busy && !this.importingConnectionAddress).onClick(() => this.importDeploymentAddress())
      if (this.connectionAddressImportError) {
        Text(this.t('deploymentAddressImportFailed')).fontColor(this.foreground()).fontSize(JobsIMTypeSize.Control * this.fontScale)
      }
      ForEach(this.recentServerAddresses, (address: string) => {
        Button(address).type(ButtonType.Normal).height(48)
          .fontSize(JobsIMTypeSize.Control * this.fontScale).backgroundColor(this.bubble()).fontColor(this.foreground())
          .enabled(!this.busy && !this.importingConnectionAddress)
          .onClick(() => this.editConnectionAddress(address))
      }, (address: string) => address)
      TextInput({ placeholder: this.t('expected'), text: this.expectedId }).jobsInputStyle(this.fontScale, this.fieldColors()).height(52).onChange((value: string) => this.expectedId = value)
      Button(this.t('connect')).type(ButtonType.Normal).borderRadius(10).height(48)
        .fontSize(JobsIMTypeSize.Control * this.fontScale).backgroundColor('#287C66').fontColor('#FFFFFF')
        .enabled(!this.busy && !this.importingConnectionAddress && this.connectionAddress.trim().length > 'http://'.length)
        .onClick(() => this.run(async () => this.connect()))
      Text(this.t('trustHelp')).fontSize(JobsIMTypeSize.Control * this.fontScale).fontColor(this.secondaryText())
      TextArea({ placeholder: this.t('ca') + ' (PEM)', text: this.caPem }).jobsTextAreaStyle(this.fontScale, this.fieldColors()).height(100).onChange((value: string) => this.caPem = value)
      TextInput({ placeholder: this.t('fingerprint'), text: this.caFingerprint }).jobsInputStyle(this.fontScale, this.fieldColors()).height(52).onChange((value: string) => this.caFingerprint = value)
    }.padding(24)
  }
  @Builder private ownAvatarView() {
    if (this.avatarExpanded) {
      Swiper() {
        Image(this.avatarPath ? 'file://' + this.avatarPath : $r('app.media.app_icon'))
          .width('100%').height(224).objectFit(ImageFit.Cover)
          .backgroundColor(this.avatarPath ? this.panel() : '#267961')
        ForEach(this.avatarHistoryPaths, (path: string) => {
          Image('file://' + path).width('100%').height(224).objectFit(ImageFit.Cover)
        }, (path: string) => path)
      }.width('100%').height(224).loop(false).indicator(this.avatarHistoryPaths.length > 0)
        .gesture(PanGesture({ direction: PanDirection.Up, distance: 24 }).onActionEnd(() => this.closeAvatarHistory()))
    } else {
      Image(this.avatarPath ? 'file://' + this.avatarPath : $r('app.media.app_icon'))
        .width(72).height(72).borderRadius(12).clip(true).objectFit(ImageFit.Cover)
        .backgroundColor(this.avatarPath ? this.panel() : '#267961')
        .onClick(() => { this.chooseAvatar(); })
        .gesture(PanGesture({ direction: PanDirection.Down, distance: 24 }).onActionEnd(() => {
          this.expandAvatar().catch(() => {});
        }))
    }
  }

  @Builder private ownProfileView() {
    Column({ space: 14 }) {
      Text(this.mobile('signature') + ' (' + Array.from(this.signatureDraft).length.toString() + '/200)')
        .padding({ left: 14 }).fontColor(this.foreground()).fontWeight(FontWeight.Medium)
      TextArea({ placeholder: this.mobile('signature'), text: this.signatureDraft })
        .jobsTextAreaStyle(this.fontScale, this.fieldColors()).height(100).maxLength(200)
        .onChange((value: string) => { this.signatureDraft = value; })
      Text(this.mobile('address')).padding({ left: 14 }).fontColor(this.foreground()).fontWeight(FontWeight.Medium)
      Stack({ alignContent: Alignment.End }) {
        TextInput({
          placeholder: this.locatingAddress ? '' : this.mobile('address'),
          text: this.locatingAddress ? '' : this.addressDraft
        }).jobsInputStyle(this.fontScale, this.fieldColors()).height(54).width('100%').maxLength(200)
          .enabled(!this.locatingAddress).onChange((value: string) => { if (!this.locatingAddress) { this.addressDraft = value; } })
        if (this.locatingAddress) {
          Row() { LoadingProgress().width(25).height(25).color(this.accentText()) }
            .width('100%').justifyContent(FlexAlign.Center)
        }
      }.width('100%')
      Button(this.mobile('locate')).height(48).enabled(!this.locatingAddress && !this.busy)
        .onClick(() => { this.locateProfileAddress(); })
      Button(this.t('save')).height(48).enabled(!this.locatingAddress && !this.busy)
        .onClick(() => this.run(async () => this.saveProfileEdits()))
      this.contactEditor(true)
    }.padding(20).width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder private ownProfileCodeView() {
    Column({ space: 14 }) {
      if (this.profileCodeImage) {
        Stack() {
          Image(this.profileCodeImage).width(252).height(252).objectFit(ImageFit.Contain)
          Column({ space: 4 }) {
            Image(this.avatarPath ? 'file://' + this.avatarPath : $r('app.media.app_icon'))
              .width(39).height(39).borderRadius(6).objectFit(ImageFit.Cover)
            Text(this.me?.username ?? this.username).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              .fontSize(10).fontColor('#14241C').textAlign(TextAlign.Center).width(64)
          }.width(70).height(70).justifyContent(FlexAlign.Center).backgroundColor('#FFFFFF').borderRadius(6)
        }.id('own-profile-qr').backgroundColor('#FFFFFF').padding(12)
          .accessibilityText(this.mobile('myQR'))
          .gesture(GestureGroup(GestureMode.Exclusive,
            LongPressGesture({ duration: 450 }).onAction(() => this.run(async () => this.saveProfileCode())),
            TapGesture().onAction(() => this.run(async () => this.copyProfileCode()))))
      } else if (!this.busy) {
        Button(this.t('refresh')).height(48).onClick(() => this.run(async () => this.openProfileCode()))
      }
    }.padding(20).width('100%')
  }

  @Builder private settings() {
    Column({ space: 16 }) {
      if (this.token) { this.encryptionPanel() }
      Text(this.t('language')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      ForEach(Strings.languages, (language: string, index: number) => { Button(Strings.names[index]).type(ButtonType.Normal).height(48).width('100%').borderRadius(12).fontSize(JobsIMTypeSize.Body * this.fontScale).backgroundColor(this.language === language ? '#287C66' : this.bubble()).fontColor(this.language === language ? '#FFFFFF' : this.foreground()).onClick(() => { this.language = language; this.saveSetting('language', language); }) })
      Text(this.t('theme')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      Flex({ wrap: FlexWrap.Wrap }) { ForEach(['system', 'light', 'dark'], (theme: string) => { Button(this.t(theme)).height(48).margin(4).type(ButtonType.Normal).borderRadius(12).fontSize(JobsIMTypeSize.Control * this.fontScale).backgroundColor(this.theme === theme ? '#287C66' : this.bubble()).fontColor(this.theme === theme ? '#FFFFFF' : this.foreground()).onClick(() => { this.applyTheme(theme); this.saveSetting('theme', theme); }) }) }
      Text(this.t('font')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      Slider({ value: this.fontScale, min: 0.85, max: 1.3, step: 0.05 }).width('100%').onChange((value: number) => { this.fontScale = value; this.saveSetting('fontScale', String(value)); })
      this.exportButton('exportTitle', () => { this.openExports(); })
      Button(this.r('title')).height(52).width('100%').type(ButtonType.Normal).borderRadius(12).fontSize(JobsIMTypeSize.Body * this.fontScale).backgroundColor(this.panel()).fontColor(this.foreground()).enabled(Boolean(this.userId)&&!this.busy).onClick(()=>this.openReceipt())
      Button(this.m('title')).height(52).width('100%').type(ButtonType.Normal).borderRadius(12).fontSize(JobsIMTypeSize.Body * this.fontScale).backgroundColor(this.panel()).fontColor(this.foreground()).enabled(Boolean(this.userId)&&!this.busy).onClick(()=>this.openMigration())
      Button(this.g('join')).height(52).width('100%').type(ButtonType.Normal).borderRadius(12).fontSize(JobsIMTypeSize.Body * this.fontScale).backgroundColor(this.panel()).fontColor(this.foreground()).enabled(Boolean(this.userId)).onClick(() => this.openGroupTools(''))
      Button(this.d('title')).height(52).width('100%').type(ButtonType.Normal).borderRadius(12).fontSize(JobsIMTypeSize.Body * this.fontScale).backgroundColor(this.panel()).fontColor(this.foreground()).onClick(() => this.openDeletion())
      Button(this.p('title')).height(52).width('100%').type(ButtonType.Normal).borderRadius(12).fontSize(JobsIMTypeSize.Body * this.fontScale).backgroundColor(this.panel()).fontColor(this.foreground()).onClick(() => this.openPassword())
      if (this.selfSupported) { this.selfFontControls(); this.selfButton('title', () => this.run(async () => this.openSelfState())) }
      if (this.token.length > 0) {
        Text(this.me?.displayName ?? this.username).fontSize(JobsIMTypeSize.RowTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
        Row({ space: 6 }) {
          Text('@' + (this.me?.username ?? this.username)).fontColor(this.secondaryText())
          if (this.avatarUploading) {
            Stack() {
              LoadingProgress().width(24).height(24).color(this.foreground())
              Text('↑').fontSize(16).fontColor(this.foreground())
            }.width(44).height(44).accessibilityText(this.mobile('cancelUpload'))
              .onClick(() => this.confirmCancelAvatar())
          }
        }
        this.ownAvatarView()
        Button(this.accountText('switch')).type(ButtonType.Normal).height(48).borderRadius(12)
          .fontSize(JobsIMTypeSize.Control * this.fontScale).fontColor(this.foreground()).backgroundColor(this.bubble())
          .enabled(!this.busy).onClick(() => this.run(async () => this.openAccountSheet()))
          .bindSheet(this.accountSheetOpen, this.accountSwitchSheet(), {
            height: SheetSize.FIT_CONTENT, backgroundColor: this.panel(), showClose: false,
            onDisappear: () => this.accountSheetOpen = false
          })
        Button(this.mobile('signature') + ' · ' + this.mobile('address')).height(48).onClick(() => this.ownProfileForm())
        Button(this.mobile('myQR')).height(48).onClick(() => this.run(async () => this.openProfileCode()))
        this.action('avatar', () => this.chooseAvatar())
        if (this.avatarPending) { this.action('reconcileAvatar', () => this.chooseAvatar(true)) }
        this.action('sessions', () => this.run(async () => { this.deviceSessions = (await this.api().request<SessionList>('/auth/sessions')).items; this.page = 'sessions'; }))
        this.action('myReports', () => this.run(async () => this.showReports()))
        this.action(this.notificationsEnabled ? 'disableNotifications' : 'enableNotifications', () => this.run(async () => {
          if (!this.notificationsEnabled) { await NativeServices.requestNotifications(getContext(this) as common.UIAbilityContext); }
          this.notificationsEnabled = !this.notificationsEnabled;
          await this.prefs?.put('notifications', this.notificationsEnabled); await this.prefs?.flush();
        }))
        TextInput({ placeholder: this.t('password'), text: this.password }).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Password).onChange((value: string) => this.password = value)
        this.action('codes', () => this.run(async () => this.generateCodes()))
        ForEach(this.codes, (value: string) => { Text(value).fontColor(this.foreground()).copyOption(CopyOptions.LocalDevice) })
        this.action('logout', () => this.confirmAccountChange())
      }
    }.padding(20).width('100%').alignItems(HorizontalAlign.Start)
  }
  @Builder private removeAccountAction(account: User) {
    Button(this.accountText('remove')).type(ButtonType.Normal).height(60).padding({ left: 14, right: 14 })
      .backgroundColor('#B3261E').fontColor('#FFFFFF').onClick(() => this.confirmAccountChange(account))
  }
  @Builder private accountSwitchSheet() {
    List({ scroller: this.accountScroller }) {
      ForEach(this.savedAccounts, (account: User) => {
        ListItem() {
          Button() {
            Row({ space: 12 }) {
              Text(Array.from(account.displayName || account.username)[0] ?? '?').width(36).height(36).borderRadius(18)
                .fontColor('#FFFFFF').backgroundColor('#287C66').textAlign(TextAlign.Center)
              Text(account.displayName || account.username).fontColor(this.foreground())
                .fontSize(JobsIMTypeSize.Body * this.fontScale).layoutWeight(1)
            }.width('100%')
          }.type(ButtonType.Normal).width('100%').height(60).backgroundColor(this.panel())
            .onClick(() => this.run(async () => this.chooseSavedAccount(account)))
        }.swipeAction({ end: { builder: () => this.removeAccountAction(account), actionAreaDistance: 56,
          onAction: () => this.confirmAccountChange(account) }, edgeEffect: SwipeEdgeEffect.None })
      }, (account: User) => account.id)
      ListItem() {
        Button(this.accountText('other')).width('100%').height(60).type(ButtonType.Normal)
          .backgroundColor(this.panel()).fontColor(this.accentText()).onClick(() => this.openAddAccount())
      }
    }.width('100%').constraintSize({ maxHeight: '50%' }).divider({ strokeWidth: 1, color: this.separator() })
      .backgroundColor(this.panel()).padding({ left: 16, right: 16, bottom: 16 })
  }
  @Builder private exportButton(key: string, action: () => void, enabled: boolean = true) {
    Button(this.e(key)).height(52).width('100%').type(ButtonType.Normal).backgroundColor(this.bubble()).fontColor(this.foreground()).fontSize(JobsIMTypeSize.Body * this.fontScale).enabled(enabled && !this.exportBusy).onClick(action)
  }
  @Builder private deletionPage() {
    Column({ space: 12 }) {
      Button(this.t('back')).height(48).onClick(() => { this.closeDeletion(); this.page = 'settings'; })
      Text(this.d('title')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground()).width('100%')
      Text(this.d('help')).fontColor(this.foreground()).width('100%')
      if (this.deletionNotice) { Text(this.deletionNotice).fontColor(this.foreground()).width('100%') }
      if (this.deletionBusy) { LoadingProgress().width(28).height(28) }
      TextInput({ placeholder: this.d('current'), text: this.deletionPassword }).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Password).height(52).onChange((value: string) => this.deletionPassword = value)
      TextInput({ placeholder: this.d('recovery'), text: this.deletionRecovery }).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Password).height(52).onChange((value: string) => this.deletionRecovery = value)
      TextInput({ placeholder: this.d('otp'), text: this.deletionOTP }).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Password).height(52).onChange((value: string) => this.deletionOTP = value)
      Button(this.d('submit')).height(52).width('100%').enabled(!this.deletionBusy && Boolean(this.userId) && Boolean(this.deletionPassword) && !this.deletionRecovery).onClick(() => {
        AlertDialog.show({ title: this.d('title'), message: this.d('help'), primaryButton: { value: this.d('submit'), action: () => this.submitDeletion('', 'request') }, secondaryButton: { value: this.t('cancel'), action: () => {} } });
      })
      Text(this.d('requests')).fontColor(this.foreground()).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium)
      Button(this.t('refresh')).height(48).enabled(!this.deletionBusy).onClick(() => this.run(async () => this.loadDeletionRows()))
      if (!this.deletionRows.length) { this.emptyWith(() => this.run(async () => this.loadDeletionRows())) }
      ForEach(this.deletionRows.slice(0, this.deletionShown), (row: DeletionIntent) => {
        Column({ space: 8 }) {
          Text(row.meta.username + ' · ' + row.meta.created).fontColor(this.foreground())
          Text(this.d(row.state)).fontColor(this.foreground())
          if (this.deletionUntil(row)) { Text(this.d('deadline') + ' · ' + this.deletionUntil(row)).fontColor(this.foreground()) }
          if (DeletionRules.cancelFrozen(row)) { Text(this.d('cancelFrozen')).fontColor(this.foreground()) }
          else if (row.cancelState === 'unknown') { Text(this.d('cancelQueryFirst')).fontColor(this.foreground()) }
          if (row.result) {
            Button(this.d('proofQuery')).height(48).width('100%').enabled(!this.deletionBusy && Boolean(this.deletionPassword) !== Boolean(this.deletionRecovery)).onClick(() => this.submitDeletion(row.meta.id, 'query'))
            if (row.state === 'requested' && DeletionRules.cancelReady(row)) { Button(this.d('proofCancel')).height(48).width('100%').enabled(!this.deletionBusy && Boolean(this.deletionPassword) !== Boolean(this.deletionRecovery)).onClick(() => {
              const version = this.deletionVersion(row);
              AlertDialog.show({ title: this.d('title'), message: this.d('confirmCancel'), primaryButton: { value: this.d('proofCancel'), action: () => this.submitDeletion(row.meta.id, 'cancel', version) }, secondaryButton: { value: this.t('cancel'), action: () => {} } });
            }) }
          }
          Button(this.d('check')).height(48).width('100%').enabled(!this.deletionBusy && Boolean(this.deletionPassword) && !this.deletionRecovery).onClick(() => this.submitDeletion(row.meta.id, 'lookup'))
          if (['unsent', 'unknown', 'pending'].includes(row.state)) { Button(this.d('retry')).height(48).width('100%').enabled(!this.deletionBusy && Boolean(this.deletionPassword) && !this.deletionRecovery).onClick(() => this.submitDeletion(row.meta.id, 'retry')) }
        }.width('100%').padding(12).backgroundColor(this.bubble())
      }, (row: DeletionIntent) => row.meta.id)
      if (this.deletionRows.length > this.deletionShown) { Button(this.t('loadMore')).height(48).onClick(() => this.deletionShown += 20) }
    }.padding(20).width('100%')
  }
  @Builder private passwordPage() {
    Column({ space: 12 }) {
      Button(this.t('back')).height(48).onClick(() => { this.clearPasswordInput(); this.passwordLife++; this.passwordBusy = false; this.page = 'settings'; })
      Text(this.p('title')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground()).width('100%')
      Text(this.p('help')).fontColor(this.foreground()).width('100%')
      if (this.passwordNotice) { Text(this.passwordNotice).fontColor(this.foreground()).width('100%') }
      if (this.passwordBusy) { LoadingProgress().width(28).height(28) }
      TextInput({ placeholder: this.p('new'), text: this.passwordNew }).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Password).height(52).onChange((value: string) => this.passwordNew = value)
      TextInput({ placeholder: this.p('confirm'), text: this.passwordConfirm }).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Password).height(52).onChange((value: string) => this.passwordConfirm = value)
      if (this.me?.admin) {
        TextInput({ placeholder: this.p('otp'), text: this.passwordOTP }).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Password).height(52).onChange((value: string) => this.passwordOTP = value)
      }
      Button(this.p('submit')).height(52).width('100%').enabled(!this.passwordBusy && Boolean(this.userId)).onClick(() => {
        AlertDialog.show({ title: this.p('title'), message: this.p('help'), primaryButton: { value: this.p('submit'), action: () => this.submitPassword('', false) }, secondaryButton: { value: this.t('cancel'), action: () => {} } });
      })
      Text(this.p('requests')).fontColor(this.foreground()).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium)
      Button(this.t('refresh')).height(48).enabled(!this.passwordBusy).onClick(() => this.run(async () => this.loadPasswordRows()))
      if (!this.passwordRows.length) { this.emptyWith(() => this.run(async () => this.loadPasswordRows())) }
      ForEach(this.passwordRows.slice(0, this.passwordShown), (row: PasswordIntent) => {
        Column({ space: 8 }) {
          Text(row.username + ' · ' + row.created).fontColor(this.foreground())
          Text(this.p(row.state)).fontColor(this.foreground())
          if (PasswordRules.blocked(row)) { Text(this.p('blocked')).fontColor(this.foreground()) }
          if (row.state === 'changed') { Text(this.p('login')).fontColor(this.foreground()) }
          Button(this.p('check')).height(48).width('100%').enabled(!this.passwordBusy).onClick(() => this.submitPassword(row.id, false))
          if (['unsent', 'unknown', 'pending'].includes(row.state)) { Button(this.p('retry')).height(48).width('100%').enabled(!this.passwordBusy).onClick(() => this.submitPassword(row.id, true)) }
        }.width('100%').padding(12).backgroundColor(this.bubble())
      }, (row: PasswordIntent) => row.id)
      if (this.passwordRows.length > this.passwordShown) { Button(this.t('loadMore')).height(48).onClick(() => this.passwordShown += 20) }
    }.padding(20).width('100%')
  }
  private exportState(view: ExportView | undefined): string {
    if (!view) { return this.e('exportUnknown'); }
    if (view.cleanup === 'source_handoff_pending' || ['revoking', 'cleaning'].includes(view.cleanup)) { return this.e('exportCleanup'); }
    if (Date.parse(view.expires) <= Date.now()) { return this.e('exportExpired'); }
    switch (view.state) {
      case 'requested': return this.e('exportRequested');
      case 'building': return this.e('exportBuilding');
      case 'ready': return this.e('exportReady');
      case 'cancelled': return this.e('exportCancelled');
      case 'expired': return this.e('exportExpired');
      case 'failed': return this.e('exportFailed');
      default: return this.e('exportUnknown');
    }
  }
  @Builder private exportsPage() {
    Column({ space: 16 }) {
      Button(this.t('back')).height(48).onClick(() => { this.page = 'settings'; })
      Text(this.e('exportTitle')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Bold).fontColor(this.foreground()).width('100%')
      Text(this.e('exportSummary')).fontSize(JobsIMTypeSize.Body * this.fontScale).fontColor(this.foreground()).width('100%')
      Text(this.e('exportLimits')).fontSize(JobsIMTypeSize.Control * this.fontScale).fontColor(this.foreground()).width('100%')
      if (this.exportNotice) { Text(this.exportNotice).fontColor(this.foreground()).width('100%') }
      if (this.exportBusy) { LoadingProgress().width(32).height(32).color('#287C66') }
      if (this.exportDownloading) { Button(this.e('exportStopDownload')).height(52).onClick(() => this.stopExportDownload()) }
      this.exportButton('exportCreate', () => this.runExport(async () => this.exportAction('', 'create')), this.exportSupported && this.token.length > 0)
      if (!this.exportSupported) { Text(this.e(!this.token ? 'exportConnect' : 'exportRestricted')).fontColor(this.foreground()).width('100%') }
      Button(this.t('refresh')).height(48).enabled(!this.exportBusy).onClick(() => { if (this.exportService) { this.runExport(async () => this.reloadExports()); } else { this.openExports(); } })
      Text(this.e('exportLocalList')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground()).width('100%')
      Text(this.e('exportLocalOnly')).fontSize(JobsIMTypeSize.Control * this.fontScale).fontColor(this.foreground()).width('100%')
      if (!this.exportRows.length) {
        Column({ space: 16 }) { Image($r('app.media.app_icon')).width(64).height(64); Text(this.e('exportEmpty')).fontColor(this.foreground()); Button(this.t('refresh')).height(48).enabled(!this.exportBusy).onClick(() => { if (this.exportService) { this.runExport(async () => this.reloadExports()); } else { this.openExports(); } }) }.padding(24).width('100%').backgroundColor(this.bubble()).borderRadius(16)
      }
      ForEach(this.exportRows.slice(0, this.exportVisibleCount), (row: ExportIntent) => {
        Column({ space: 12 }) {
          Text(this.exportState(this.exportViews[row.id])).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground()).width('100%')
          Text(row.created + ' · ' + row.id.slice(0, 8)).fontSize(JobsIMTypeSize.Metadata * this.fontScale).fontColor(this.foreground()).width('100%')
          if (this.exportViews[row.id]) { Text(this.e('exportDeadline') + ' ' + this.exportViews[row.id].expires).fontSize(JobsIMTypeSize.Metadata * this.fontScale).fontColor(this.foreground()).width('100%') }
          this.exportButton('exportCheck', () => this.runExport(async () => this.exportAction(row.id, 'check')))
          if (!row.job) { Text(this.e('exportPendingHint')).fontColor(this.foreground()); this.exportButton('exportRetry', () => this.runExport(async () => this.exportAction(row.id, 'retry')), this.exportSupported) }
          if (row.job && (row.cancelBody && this.exportViews[row.id]?.cleanup !== 'cleared' || !['cancelled', 'expired', 'failed'].includes(this.exportViews[row.id]?.state ?? ''))) { this.exportButton(row.cancelBody ? 'exportRetryCancel' : 'exportCancel', () => this.confirmExportCancel(row)) }
          if (this.exportViews[row.id] && ExportRules.ready(this.exportViews[row.id]) && !row.cancelBody) { this.exportButton('exportDownload', () => this.runExport(async () => this.downloadExport(row)), this.exportSupported); Text(this.e('exportDownloadHint')).fontSize(JobsIMTypeSize.Metadata * this.fontScale).fontColor(this.foreground()); Text(this.e('exportLimit')).fontSize(JobsIMTypeSize.Metadata * this.fontScale).fontColor(this.foreground()) }
        }.padding(16).borderRadius(16).backgroundColor(this.bubble()).width('100%')
      }, (row: ExportIntent) => row.id)
      if (this.exportVisibleCount < this.exportRows.length) { this.exportButton('exportMore', () => this.runExport(async () => { this.exportVisibleCount += 20; await this.reloadExports(); })) }
    }.padding(20).width('100%')
  }
  private canEditConversation(row: Conversation): boolean {
    return row.state !== 'local_only' && this.selfViews[row.id]?.hidden !== true;
  }

  private exitConversationEdit(): void {
    this.editingConversations = false;
    this.selectedConversations = [];
  }

  private toggleConversationSelection(id: string): void {
    this.selectedConversations = this.selectedConversations.includes(id)
      ? this.selectedConversations.filter((selected: string) => selected !== id)
      : this.selectedConversations.concat([id]);
  }

  private async hideSelectedConversations(): Promise<void> {
    if (!this.editingConversations || this.selectedConversations.length === 0 || !this.selfSupported) { return; }
    const namespace = this.namespace();
    const selected = this.selectedConversations.slice();
    const service = this.ensureSelf();
    try {
      for (const id of selected) {
        if (this.page !== 'chats' || namespace !== this.namespace()) { return; }
        const current = await service.view(id);
        if (!current.hidden) {
          const changes = JSON.parse('{"hidden":true}') as Record<string, Object | null>;
          const result = await service.changeView(id, changes, current.version, current.manualUnreadGeneration);
          if (result.status !== 'applied') { this.setInfo('pending', 'selfState'); break; }
        }
      }
    } finally {
      this.exitConversationEdit();
      if (this.page === 'chats' && namespace === this.namespace()) { await this.reload(); }
    }
  }

  @Builder private chats() {
    Column({ space: 12 }) {
      Row({ space: 12 }) { Text(this.t('chats')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground()).layoutWeight(1); this.action('newChat', () => this.page = 'new', true) }.width('100%')
      this.action('refresh', () => this.run(async () => { this.localEntries = false; await this.reload(); }))
      if (this.selfSupported) { this.selfButton('all', () => this.run(async () => { this.selfAll = !this.selfAll; await this.reload(); })) }
      if (this.syncRestricted) { Text(SyncText.text(this.language, 'restricted')).fontColor(this.foreground()).width('100%') }
      if (this.token.length > 0) { Button(SyncText.text(this.language, 'local')).height(48).onClick(() => this.run(async () => this.showLocalHistory())) }
      if (this.localEntries) { Text(SyncText.text(this.language, 'localOnly')).fontColor(this.foreground()).width('100%') }
      Flex({ wrap: FlexWrap.Wrap }) { this.action('savedMessages', () => this.run(async () => this.showLookup('favorites'))); this.action('searchMessages', () => this.run(async () => this.showLookup('search'))) }
      if (this.conversations.length === 0) { this.empty() }
      ForEach(this.conversations, (row: Conversation) => {
        Row({ space: 14 }) {
          if (this.editingConversations && this.canEditConversation(row)) {
            Text(this.selectedConversations.includes(row.id) ? '●' : '○')
              .fontColor(this.accentText()).fontSize(20).width(26).accessibilityText(row.title)
          }
          Text(row.title.slice(0, 1))
            .fontSize(JobsIMTypeSize.SectionTitle * this.fontScale)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.accentText())
            .width(48)
            .height(48)
            .textAlign(TextAlign.Center)
            .backgroundColor(this.bubble())
            .borderRadius(12)
          Column({ space: 4 }) {
            Text(row.title + (this.manualBadge(row.id) ? ' ●' : '') + ((this.displayedUnread[row.id] ?? 0) > 0 ? ' · ' + String(this.displayedUnread[row.id]) : ''))
              .fontSize(JobsIMTypeSize.RowTitle * this.fontScale)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.foreground())
              .width('100%')
            Text(this.t(row.kind === 'group' ? 'group' : 'private') + (this.manualBadge(row.id) ? ' · ' + this.s('manual') : '') + ((this.mentionUnread[row.id] ?? 0) > 0 ? ' · ' + this.t('mentionUnread') + ' ' + String(this.mentionUnread[row.id]) : ''))
              .fontSize(JobsIMTypeSize.Metadata * this.fontScale)
              .fontColor(this.secondaryText())
              .width('100%')
          }.layoutWeight(1)
        }
        .width('100%')
        .padding({ top: 12, bottom: 12 })
        .borderWidth({ bottom: 1 })
        .borderColor(this.separator())
        .onClick(() => {
          if (this.editingConversations) {
            if (this.canEditConversation(row)) { this.toggleConversationSelection(row.id); }
          } else {
            this.run(async () => this.open(row));
          }
        })
      }, (row: Conversation) => row.id)
    }.padding(20).width('100%')
  }
  @Builder private contactAvatar(person: User) {
    Stack({ alignContent: Alignment.BottomEnd }) {
      if (this.contactAvatars[person.id]) {
        Image(this.contactAvatars[person.id]).width(44).height(44).objectFit(ImageFit.Cover).borderRadius(9)
          .opacity(this.contactPresence[person.id] === false ? 0.55 : 1)
      } else {
        Image($r('app.media.app_icon')).width(44).height(44).objectFit(ImageFit.Cover).borderRadius(9)
      }
      if (this.contactPresence[person.id] !== undefined) {
        Circle().width(12).height(12).fill(this.presenceColor(this.contactPresence[person.id]))
          .stroke(this.panel()).strokeWidth(1.5)
          .accessibilityText(PresenceText.text(this.language, this.contactPresence[person.id]))
      }
    }.width(44).height(44).onVisibleAreaChange([0.5], (visible: boolean, ratio: number) => {
      if (visible && ratio >= 0.5) { this.loadContactAvatar(person); }
    })
  }
  @Builder private requestInbox() {
    Column({ space: 16 }) {
      Text(this.t('requests')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      if (this.requests.length === 0) { this.empty() }
      ForEach(this.requests, (request: ContactRequest) => {
        Column({ space: 8 }) {
          Text(request.requester?.displayName ?? this.t('unavailableUser')).fontSize(JobsIMTypeSize.RowTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
          Text(request.requester?.username ?? request.requesterId).fontSize(JobsIMTypeSize.Metadata * this.fontScale).fontColor(this.secondaryText())
          if (request.verificationText || (request.verificationAttachments?.length ?? 0) > 0) {
            Button(this.mobile('reviewContactRequest')).onClick(() => this.reviewContactVerification(request));
          } else { Row({ space: 8 }) {
            if (request.requester) { this.action('accept', () => this.run(async () => this.requestAction(request, 'accept'))) }
            this.action('reject', () => this.run(async () => this.requestAction(request, 'reject')))
          } }
        }.width('100%').padding(14).alignItems(HorizontalAlign.Start).backgroundColor(this.panel()).borderRadius(14)
      }, (request: ContactRequest) => request.id)
    }.width('100%').padding(20)
  }
  private pendingApplicantCount(): number {
    return Rules.incomingRequesterCount(this.requests, this.userId);
  }

  private contactGroups(): Conversation[] {
    return this.conversations.filter((row: Conversation) => Rules.currentGroup(row) &&
      !this.selfViews[row.id]?.hidden && !this.selfViews[row.id]?.archived);
  }

  @Builder private groupConversations() {
    Column({ space: 12 }) {
      this.action('back', () => { this.page = 'contacts'; })
      Text(this.t('group')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale)
        .fontWeight(FontWeight.Medium).fontColor(this.foreground()).width('100%')
      if (this.contactGroups().length === 0) {
        this.emptyWith(() => this.run(async () => this.reload()))
      }
      ForEach(this.contactGroups(), (row: Conversation) => {
        Button(row.title || this.t('group')).height(48).width('100%')
          .backgroundColor(this.panel()).fontColor(this.foreground())
          .onClick(() => {
            this.page = 'chats';
            this.run(async () => this.open(row));
          })
      }, (row: Conversation) => row.id)
    }.padding(20).width('100%')
  }

  private contactRows(starred: boolean): User[] {
    return Rules.contactDirectoryRows(this.people, this.starredContactIds, this.userId, starred);
  }

  private confirmContactStar(person: User): void {
    const namespace = this.namespace();
    const stamp = this.auth?.stamp();
    const enabled = !this.starredContactIds.includes(person.id);
    const label = this.mobile(enabled ? 'addContactStar' : 'removeContactStar');
    AlertDialog.show({ message: person.displayName,
      secondaryButton: { value: this.t('cancel'), action: () => {} },
      primaryButton: { value: label, action: () => {
        if (!stamp || namespace !== this.namespace() || stamp !== this.auth?.stamp() ||
            !this.people.some((item: User) => item.id === person.id)) { return; }
        this.run(async () => {
          const current = (): boolean => namespace === this.namespace() && stamp === this.auth?.stamp();
          const before = this.starredContactIds;
          const remaining = before.filter((id: string) => id !== person.id);
          const updated = enabled ? remaining.concat([person.id]) : remaining;
          const revision = ++this.starredContactRevision;
          await this.store.setValue(namespace, 'contact-stars', JSON.stringify(updated));
          if (current() && revision === this.starredContactRevision) {
            this.starredContactIds = updated;
            if (enabled) { this.starredContactsExpanded = true; }
          }
        });
      } }
    });
  }

  @Builder private contactRow(person: User) {
    Column({ space: 8 }) {
      Row({ space: 12 }) {
        this.contactAvatar(person)
        Text(person.displayName + ' · @' + person.username).fontSize(JobsIMTypeSize.RowTitle * this.fontScale)
          .fontWeight(FontWeight.Medium).fontColor(this.foreground()).layoutWeight(1)
      }.width('100%').gesture(LongPressGesture().onAction(() => this.confirmContactStar(person)))
      Flex({ wrap: FlexWrap.Wrap }) {
        this.action('newChat', () => this.run(async () => this.directConversation(person)))
        this.action('report', () => { this.reportType = 'user'; this.reportTarget = person.id; this.reportReason = ''; this.page = 'reports'; })
        this.action('deleteContact', () => this.confirmChange('deleteContact', async () => this.contactAction(person.id, 'deleteContact')))
        this.action('block', () => this.confirmChange('block', async () => this.contactAction(person.id, 'block')))
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
      .padding({ top: 4, bottom: 12 }).borderWidth({ bottom: 1 }).borderColor(this.separator())
  }

  @Builder private contacts() {
    Column({ space: 16 }) {
      this.action('refresh', () => this.run(async () => this.reload()))
      Button(this.mobile('newFriends') + (this.pendingApplicantCount() > 0 ? ' · ' + this.pendingApplicantCount() : ''))
        .height(48).fontColor(this.pendingApplicantCount() > 0 ? this.accentText() : this.secondaryText())
        .onClick(() => { this.page = 'requests'; this.refreshContactDirectory(true); })
      Button(this.t('group') + ' · ' + this.contactGroups().length)
        .height(48).fontColor(this.contactGroups().length > 0 ? this.accentText() : this.secondaryText())
        .onClick(() => { this.page = 'groupConversations'; this.run(async () => this.reload()); })
      Text(this.t('contacts')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale)
        .fontWeight(FontWeight.Medium).fontColor(this.foreground())
      Row({ space: 10 }) {
        Text(this.contactRows(true).length ? '★' : '☆').fontSize(22)
          .fontColor(this.contactRows(true).length ? this.accentText() : this.secondaryText())
        Text(this.mobile('starredContacts')).fontWeight(FontWeight.Medium).fontColor(this.foreground()).layoutWeight(1)
        Text(this.starredContactsExpanded ? '⌄' : '›').fontColor(this.secondaryText())
      }.width('100%').height(48).padding({ left: 10, right: 10 }).borderRadius(10).backgroundColor(this.panel())
        .accessibilityGroup(true).onClick(() => { this.starredContactsExpanded = !this.starredContactsExpanded; })
      if (this.starredContactsExpanded) {
        ForEach(this.contactRows(true), (person: User) => { this.contactRow(person); }, (person: User) => person.id)
      }
      if (this.me) {
        Row({ space: 12 }) {
          Image(this.avatarPath ? 'file://' + this.avatarPath : $r('app.media.app_icon'))
            .width(44).height(44).objectFit(ImageFit.Cover).borderRadius(9)
          Text(this.me.displayName + ' · @' + this.me.username).fontSize(JobsIMTypeSize.RowTitle * this.fontScale)
            .fontWeight(FontWeight.Medium).fontColor(this.foreground()).layoutWeight(1)
        }.width('100%').padding({ top: 4, bottom: 12 }).onClick(() => this.ownProfileForm())
      }
      if (this.people.length === 0) { this.empty() }
      ForEach(this.contactRows(false), (person: User) => { this.contactRow(person); }, (person: User) => person.id)
      Button(this.mobile('friends')).height(48).onClick(() => {
        this.query = '';
        this.results = [];
        this.page = 'friends';
      })
      Text(this.t('localBlocks')).fontColor(this.foreground())
      ForEach(this.blockedIds, (id: string) => {
        Row() { Text(id).layoutWeight(1).fontColor(this.foreground()); this.action('unblock', () => this.run(async () => this.contactAction(id, 'unblock'))) }
      })
      TextInput({ placeholder: this.t('peerId'), text: this.managedPeer }).jobsInputStyle(this.fontScale, this.fieldColors()).onChange((value: string) => this.managedPeer = value)
      Flex({ wrap: FlexWrap.Wrap }) {
        this.action('unblock', () => this.run(async () => this.contactAction(this.managedPeer, 'unblock')))
        this.action('reopen', () => this.run(async () => this.contactAction(this.managedPeer, 'reopen')))
      }
      Text(this.t('reopenHelp')).fontSize(JobsIMTypeSize.Control * this.fontScale).fontColor(this.secondaryText())
    }.padding(20).width('100%').alignItems(HorizontalAlign.Start)
  }
  @Builder private addFriendsView() {
    Column({ space: 14 }) {
      TextInput({ placeholder: this.t('search'), text: this.query }).jobsInputStyle(this.fontScale, this.fieldColors())
        .height(52).onChange((value: string) => this.query = value)
      this.action('search', () => this.run(async () => this.searchPeople()))
      ForEach(this.results, (person: User) => {
        Row({ space: 12 }) {
          Text(person.displayName + ' · @' + person.username).layoutWeight(1).fontColor(this.foreground())
          this.action('add', () => this.run(async () => this.openContactVerification(person)))
        }.width('100%')
      }, (person: User) => person.id)
    }.padding(20).width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder private receiptButton(key:string,handler:()=>void){Button(this.r(key)).height(48).width('100%').type(ButtonType.Normal).backgroundColor(this.bubble()).fontColor(this.foreground()).enabled(!this.receiptBusy&&Boolean(this.receiptService)).onClick(handler)}
  @Builder private receiptPage(){
    Column({space:12}){
      Button(this.m('back')).height(48).onClick(()=>this.page='settings')
      Text(this.r('title')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground()).width('100%')
      Text(this.r('help')).fontColor(this.foreground())
      if(this.receiptBusy){LoadingProgress().width(32).height(32)}
      if(this.receiptNotice){Text(this.receiptNotice).fontColor(this.foreground())}
      Text(this.r(this.receiptQualification())).fontColor(this.foreground())
      Button(this.m('reload')).height(48).width('100%').enabled(!this.receiptBusy).onClick(()=>{if(this.receiptService){this.receiptAction(async(service:ReceiptService)=>this.reloadReceipt(service));}else{this.openReceipt();}})
      this.receiptButton('verify',()=>this.receiptAction(async(service:ReceiptService)=>{const result=SyncJSON.parse(await service.measure(true));if(this.receiptService===service&&result.get('restartRequired').value===true){this.receiptNotice=this.r('restart');}}))
      if(!this.receiptReport){Text(this.r('notVerified')).fontColor(this.foreground())}else{this.receiptButton('report',()=>this.copyReceiptReport())}
      Row(){Checkbox().select(this.receiptService?this.receiptAutomaticFor(this.receiptService.principal()):false).enabled(!this.receiptBusy&&this.receiptQualified()).onChange((value:boolean)=>this.setReceiptAutomatic(value));Text(this.r('automatic')).fontColor(this.foreground()).layoutWeight(1)}.width('100%')
      Text(this.r('automaticHelp')).fontColor(this.foreground())
      Text(this.r('profiles')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      if(!this.receiptProfiles.length){this.emptyWith(()=>this.openReceipt())}
      ForEach(this.receiptProfiles,(raw:string)=>{Column({space:6}){Text(SyncJSON.parse(raw).get('id').string()).fontColor(this.foreground());this.receiptButton('declare',()=>this.receiptAction(async(service:ReceiptService)=>{const row=await service.declaration(SyncJSON.parse(raw).get('id').string());await service.resume(row.id,true);}));}.width('100%').padding(12).backgroundColor(this.bubble())},(raw:string)=>SyncJSON.parse(raw).get('id').string())
      Text(this.r('saveBody')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      if(!this.rows.length){this.emptyWith(()=>this.openReceipt())}
      ForEach(this.rows.filter((row:Message)=>!row.deleted&&!row.forwarded&&!['pending','frozen'].includes(row.state??'')).slice(0,this.receiptShown),(row:Message)=>{Column(){Text(row.text||this.m('metadata')).fontColor(this.foreground());Button(this.r('saveBody')).height(48).enabled(!this.receiptBusy&&this.receiptQualified()).onClick(()=>this.receiptAction(async(service:ReceiptService)=>{await service.content(row.id,row.contentVersion??'');}));}.width('100%')},(row:Message)=>row.id)
      Text(this.m('operations')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      if(!this.receiptRows.length){this.emptyWith(()=>this.openReceipt())}
      ForEach(this.receiptRows.slice(0,this.receiptShown),(row:ReceiptIntent)=>{Column({space:6}){Text(this.r(row.kind==='message_content'?'content':row.kind==='object_received'?'object':'storage')+' · '+this.r(row.state)).fontColor(this.foreground());if(row.message){Text(row.message).fontColor(this.foreground())}if(row.state!=='retired'){Button(this.m('check')).height(48).enabled(!this.receiptBusy).onClick(()=>this.receiptAction(async(service:ReceiptService)=>{await service.resume(row.id,false);}));if(row.state!=='recorded'){Button(this.m('retry')).height(48).enabled(!this.receiptBusy).onClick(()=>this.receiptAction(async(service:ReceiptService)=>{await service.resume(row.id,true);}));}}if(row.kind==='message_content'&&row.state==='recorded'){Button(this.r('saveObject')).height(48).enabled(!this.receiptBusy&&this.receiptQualified(true)).onClick(()=>this.receiptAction(async(service:ReceiptService)=>{await service.objectOriginal(row.id);}));}if(row.kind!=='storage'&&row.state!=='retired'){this.receiptButton('target',()=>this.receiptAction(async(service:ReceiptService)=>{const raw=await service.targets(row.id);if(this.receiptService===service){this.receiptTarget=raw;}}));}}.width('100%').padding(12).backgroundColor(this.bubble())},(row:ReceiptIntent)=>row.identity.namespace+row.id)
      if(this.receiptTarget){Text(this.r('contentRecorded')+' · '+this.receiptTargetText('contentRecorded')).fontColor(this.foreground());Text(this.r('objectRecorded')+' · '+this.receiptTargetText('objectRecorded')).fontColor(this.foreground());Text(this.r('rangeTime')+' · '+this.receiptTargetText('contentCompleteAt')).fontColor(this.foreground())}
      Text(this.m('archive')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      if(!this.receiptArchive.length){this.emptyWith(()=>this.openReceipt())}
      ForEach(this.receiptArchive.slice(0,this.receiptShown),(raw:string)=>{Column(){Text(SyncJSON.parse(raw).get('text').string()).fontColor(this.foreground()).width('100%');if(SyncJSON.parse(raw).has('sourceObjectReceiptId')){Button(this.m('original')).height(48).enabled(!this.receiptBusy).onClick(()=>this.saveReceiptOriginal(SyncJSON.parse(raw).get('sourceReceiptId').string()))}}.width('100%')},(raw:string)=>SyncJSON.parse(raw).get('id').string())
      if(this.rows.length>this.receiptShown||this.receiptRows.length>this.receiptShown||this.receiptArchive.length>this.receiptShown){Button(this.m('more')).height(48).onClick(()=>this.receiptShown+=20)}
    }.padding(20).width('100%')
  }
  @Builder private migrationButton(key:string,handler:()=>void){Button(this.m(key)).height(48).width('100%').type(ButtonType.Normal).backgroundColor(this.bubble()).fontColor(this.foreground()).enabled(!this.migrationBusy&&Boolean(this.migrationService)).onClick(handler)}
  @Builder private migrationPage(){
    Column({space:12}){
      Button(this.m('back')).height(48).onClick(()=>this.page='settings')
      Text(this.m('title')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground()).width('100%')
      Text(this.m('help')).fontColor(this.foreground())
      if(this.migrationBusy){LoadingProgress().width(32).height(32)}
      if(this.migrationNotice){Text(this.migrationNotice).fontColor(this.foreground())}
      Button(this.m('reload')).height(48).width('100%').enabled(!this.migrationBusy).onClick(()=>{if(this.migrationService){this.migrationAction(async(service:MigrationService,_p:string,_o:string,_c:string)=>this.reloadMigration(service));}else{this.openMigration(false);}})
      TextInput({placeholder:this.m('password'),text:this.migrationPassword}).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Password).onChange((value:string)=>this.migrationPassword=value)
      TextInput({placeholder:this.m('otp'),text:this.migrationOTP}).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Password).onChange((value:string)=>this.migrationOTP=value)
      this.migrationButton('pair',()=>this.migrationAction(async(service:MigrationService,p:string,o:string,_c:string)=>{const row=await service.stage('pairing');await service.pair(row.id,p,o,true);}))
      Text(this.m('source')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      TextInput({placeholder:this.m('code'),text:this.migrationCode}).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Password).onChange((value:string)=>this.migrationCode=value)
      Toggle({type:ToggleType.Checkbox,isOn:this.migrationFull}).onChange((value:boolean)=>this.migrationFull=value)
      Text(this.m('full')).fontColor(this.foreground())
      if(!this.migrationCandidates.length&&!this.migrationQualified.length){this.emptyWith(()=>this.openMigration())}
      ForEach(this.migrationCandidates.slice(0,this.migrationShown),(row:Message)=>{Row(){Checkbox().select(this.migrationSelected.includes(row.id)).onChange((checked:boolean)=>this.migrationSelected=checked?this.migrationSelected.concat([row.id]):this.migrationSelected.filter((id:string)=>id!==row.id));Text(row.text||this.m('metadata')).fontColor(this.foreground()).layoutWeight(1)}.width('100%')},(row:Message)=>row.id)
      ForEach(this.migrationQualified.slice(0,this.migrationShown),(raw:string)=>{Row(){Checkbox().select(this.migrationSelected.includes(SyncJSON.parse(raw).get('id').string())).onChange((checked:boolean)=>{const id=SyncJSON.parse(raw).get('id').string();this.migrationSelected=checked?this.migrationSelected.concat([id]):this.migrationSelected.filter((item:string)=>item!==id);});Text(SyncJSON.parse(raw).get('text').string()).fontColor(this.foreground()).layoutWeight(1)}.width('100%')},(raw:string)=>SyncJSON.parse(raw).get('id').string())
      this.migrationButton('send',()=>{const selection=this.migrationSelection();this.migrationAction(async(service:MigrationService,p:string,o:string,c:string)=>{const row=await service.stage('create',selection);const result=await service.create(row.id,c,p,o,true);if(result&&this.migrationService===service){this.migrationID=result.id;}});})
      Text(this.m('target')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      TextInput({placeholder:this.m('package'),text:this.migrationID}).jobsInputStyle(this.fontScale, this.fieldColors()).onChange((value:string)=>this.migrationID=value)
      this.migrationButton('install',()=>{const id=this.migrationID;this.migrationAction(async(service:MigrationService,p:string,o:string,_c:string)=>{if(!await service.install(id,p,o)&&this.migrationService===service){this.migrationNotice=this.m('local');}});})
      Text(this.m('operations')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      if(!this.migrationRows.length){this.emptyWith(()=>this.openMigration(false))}
      ForEach(this.migrationRows.slice(0,this.migrationShown),(row:MigrationIntent)=>{Column({space:6}){Text(this.m(row.kind)+' · '+this.m(row.state)).fontColor(this.foreground());Text(row.created).fontColor(this.foreground());if(row.migration){Text(row.migration).fontColor(this.foreground()).copyOption(CopyOptions.LocalDevice)}
        this.migrationButton('check',()=>this.migrationAction(async(service:MigrationService,_p:string,_o:string,_c:string)=>{await service.checkOriginal(row.id);}))
        if(row.kind==='pairing'){this.migrationButton('copy',()=>this.copyMigrationPair(row.id))}
        if(row.kind!=='target'&&['unsent','unknown'].includes(row.state)){this.migrationButton('retry',()=>this.migrationAction(async(service:MigrationService,p:string,o:string,c:string)=>{if(row.kind==='pairing'){await service.pair(row.id,p,o,true);}else{await service.create(row.id,c,p,o,true);}}))}
        if(row.migration&&row.state!=='retired'){this.migrationButton('cancel',()=>this.migrationAction(async(service:MigrationService,_p:string,_o:string,_c:string)=>{await service.cancel(row.migration);}))}
      }.width('100%').padding(12).backgroundColor(this.bubble())},(row:MigrationIntent)=>row.identity.namespace+row.id)
      Text(this.m('archive')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      if(!this.migrationHistory.length){this.emptyWith(()=>this.openMigration(false))}
      ForEach(this.migrationHistory.slice(0,this.migrationShown),(raw:string)=>{Column({space:6}){Text(this.migrationField(raw,'createdAt')).fontColor(this.foreground());Text(SyncJSON.parse(raw).get('contentUnavailable').value===true?this.m('unavailable'):this.migrationField(raw,'text')).fontColor(this.foreground()).copyOption(CopyOptions.LocalDevice);if(this.migrationCanSave(raw)){this.migrationButton('original',()=>this.saveMigrationObject(this.migrationField(raw,'id')))}else if(this.migrationField(raw,'type')!=='text'){Text(this.m('metadata')).fontColor(this.foreground())}}.width('100%').padding(12).backgroundColor(this.bubble())},(raw:string)=>this.migrationField(raw,'id'))
      if(this.migrationQualified.length>this.migrationShown||this.migrationRows.length>this.migrationShown||this.migrationCandidates.length>this.migrationShown||this.migrationHistory.length>this.migrationShown){Button(this.m('more')).height(48).onClick(()=>this.migrationShown+=20)}
    }.padding(20).width('100%')
  }
  @Builder private groupMemberHeading(member: GroupMember) {
    Row({ space: 8 }) {
      Stack({ alignContent: Alignment.TopEnd }) {
        Row() {
          this.contactAvatar(member)
        }.width('100%').padding({ top: 10 })
        if (GroupText.roleBadge(this.language, member.role)) {
          Text(GroupText.roleBadge(this.language, member.role))
            .fontColor(this.dark ? '#FF8995' : '#A52C40').fontWeight(FontWeight.Medium)
            .maxLines(1).minFontSize(9).maxFontSize(11 * this.fontScale)
            .constraintSize({ maxWidth: 68, minHeight: 18 }).padding({ left: 3, right: 3 })
            .backgroundColor(this.panel()).borderRadius(4)
        }
      }.width(68).height(54)
      Text(member.state === 'tombstoned' ? this.t('unavailableUser') : member.displayName)
        .layoutWeight(1).fontColor(this.foreground())
    }.width('100%')
  }

  @Builder private groupToolsPage() {
    Column({ space: 12 }) {
      Button(this.t('back')).height(48).onClick(() => { this.closeGroupTools(); this.page = this.groupControlId ? 'group' : 'settings'; })
      Text(this.g('title')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground()).width('100%')
      Text(this.g('help')).fontColor(this.foreground())
      Text(this.g('privileged')).fontColor(this.foreground()).width('100%')
      if (this.groupNotice) { Text(this.groupNotice).fontColor(this.foreground()).width('100%') }
      if (this.groupBusy) { LoadingProgress().width(28).height(28) }
      Button(this.t('refresh')).height(48).enabled(!this.groupBusy).onClick(() => this.openGroupTools(this.groupControlId))
      TextInput({ placeholder: this.g('code'), text: this.groupCode }).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Password).height(52).onChange((value: string) => this.groupCode = value)
      Button(this.g('join')).height(48).width('100%').enabled(!this.groupBusy && Boolean(this.groupCode)).onClick(() => this.joinGroupCode())
      if (this.groupOwner()) {
        Text(this.g('settings')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
        Row({ space: 10 }) { Toggle({ type: ToggleType.Switch, isOn: this.groupMuteAll }).onChange((value: boolean) => this.groupMuteAll = value); Text(this.g('muteAll')).fontColor(this.foreground()) }.width('100%')
        TextInput({ placeholder: this.g('slow'), text: this.groupSlow }).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Number).height(52).onChange((value: string) => this.groupSlow = value)
        TextInput({ placeholder: this.g('capacity'), text: this.groupCapacity }).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Number).height(52).onChange((value: string) => this.groupCapacity = value)
        Button(this.g('save')).height(48).enabled(!this.groupBusy && /^[0-9]+$/.test(this.groupSlow) && Number(this.groupSlow) <= 3600 && /^[0-9]+$/.test(this.groupCapacity) && Number(this.groupCapacity) >= 2 && Number(this.groupCapacity) <= 10000).onClick(() => this.stageGroup('settings', undefined, JSON.stringify({ muteAll: this.groupMuteAll, slowSeconds: Number(this.groupSlow), maxMembers: Number(this.groupCapacity) }), this.g('save')))
        Button(this.g('dissolve')).height(48).enabled(!this.groupBusy).onClick(() => this.stageGroup('dissolve'))
      }
      if (this.groupRecover()) { TextInput({ placeholder: this.t('otp'), text: this.groupOTP }).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Password).height(52).onChange((value: string) => this.groupOTP = value) }
      if (this.groupControlId) { Text(this.t('membersList')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground()) }
      if (this.groupControlId && !this.members.length) { this.emptyWith(() => this.openGroupTools(this.groupControlId)) }
      ForEach(this.members, (member: GroupMember) => {
        Column({ space: 8 }) {
          this.groupMemberHeading(member)
          if (member.state !== 'tombstoned') { Text(member.username).fontColor(this.foreground()) }
          if (this.groupOwner() && member.id !== this.userId) {
            Button(this.t('transfer')).height(48).enabled(!this.groupBusy).onClick(() => this.stageGroup('transfer', member))
            Button(this.g(member.role === 'admin' ? 'makeMember' : 'makeAdmin')).height(48).enabled(!this.groupBusy).onClick(() => this.stageGroup('role', member, JSON.stringify({ role: member.role === 'admin' ? 'member' : 'admin' }), this.g(member.role === 'admin' ? 'makeMember' : 'makeAdmin')))
          }
          if (this.groupManager() && member.role !== 'owner' && (this.groupOwner() || member.role !== 'admin')) {
            Button(this.g('mute')).height(48).enabled(!this.groupBusy).onClick(() => this.stageGroup('mute', member, JSON.stringify({ mutedUntil: new Date(Date.now() + 3600000).toISOString() }), this.g('mute')))
            Button(this.g('unmute')).height(48).enabled(!this.groupBusy).onClick(() => this.stageGroup('mute', member, JSON.stringify({ mutedUntil: '' }), this.g('unmute')))
          }
          if (this.groupRecover() && member.state !== 'tombstoned' && member.state !== 'banned') { Button(this.g('recover')).height(48).enabled(!this.groupBusy && /^[0-9]{6}$/.test(this.groupOTP)).onClick(() => this.stageGroup('recover', member)) }
        }.width('100%').padding(12).backgroundColor(this.bubble())
      }, (member: GroupMember) => GroupRules.memberKey(member))
      if (this.groupMembersNext) { Button(this.t('loadMore')).height(48).enabled(!this.groupBusy).onClick(() => this.groupMore('members')) }
      if (this.groupManager()) {
        Text(this.g('invites')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
        TextInput({ placeholder: this.g('uses'), text: this.groupUses }).jobsInputStyle(this.fontScale, this.fieldColors()).type(InputType.Number).height(52).onChange((value: string) => this.groupUses = value)
        Row({ space: 10 }) { Toggle({ type: ToggleType.Switch, isOn: this.groupApproval }).onChange((value: boolean) => this.groupApproval = value); Text(this.g('approval')).fontColor(this.foreground()) }.width('100%')
        Text(this.g('expires')).fontColor(this.foreground())
        Button(this.g('invite')).height(48).enabled(!this.groupBusy && /^[0-9]+$/.test(this.groupUses) && Number(this.groupUses) >= 1 && Number(this.groupUses) <= 10000).onClick(() => this.stageGroup('invite', undefined, JSON.stringify({ maxUses: Number(this.groupUses), approvalRequired: this.groupApproval, expiresAt: new Date(Date.now() + 86400000).toISOString() })))
        if (!this.groupInvites.length) { this.emptyWith(() => this.openGroupTools(this.groupControlId)) }
        ForEach(this.groupInvites, (raw: string) => {
          Column({ space: 8 }) {
            Text(this.groupField(raw, 'expiresAt') + ' · ' + this.groupField(raw, 'uses') + '/' + this.groupField(raw, 'maxUses')).fontColor(this.foreground())
            if (!this.groupField(raw, 'revokedAt')) { Button(this.g('copy')).height(48).enabled(!this.groupBusy).onClick(() => this.copyGroupCode(this.groupField(raw, 'id'))); Button(this.g('revoke')).height(48).enabled(!this.groupBusy).onClick(() => this.stageGroup('revoke', undefined, JSON.stringify({ id: this.groupField(raw, 'id') }))) }
          }.width('100%').padding(12).backgroundColor(this.bubble())
        }, (raw: string) => this.groupField(raw, 'id'))
        if (this.groupInvitesNext) { Button(this.t('loadMore')).height(48).enabled(!this.groupBusy).onClick(() => this.groupMore('invites')) }
        Text(this.g('requests')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
        if (!this.groupRequests.length) { this.emptyWith(() => this.openGroupTools(this.groupControlId)) }
        ForEach(this.groupRequests, (raw: string) => {
          Column({ space: 8 }) {
            Text((this.groupField(raw, 'displayName') || this.groupField(raw, 'username') || this.t('unavailableUser')) + ' · ' + this.groupField(raw, 'username') + ' · ' + this.g(this.groupJoinLabel(raw))).fontColor(this.foreground())
            if (this.groupField(raw, 'state') === 'pending') {
              Button(this.g('approve')).height(48).enabled(!this.groupBusy).onClick(() => this.stageGroup('decide', undefined, JSON.stringify({ id: this.groupField(raw, 'id'), approve: true }), this.g('approve')))
              Button(this.g('reject')).height(48).enabled(!this.groupBusy).onClick(() => this.stageGroup('decide', undefined, JSON.stringify({ id: this.groupField(raw, 'id'), approve: false }), this.g('reject')))
            }
          }.width('100%').padding(12).backgroundColor(this.bubble())
        }, (raw: string) => this.groupField(raw, 'id'))
        if (this.groupRequestsNext) { Button(this.t('loadMore')).height(48).enabled(!this.groupBusy).onClick(() => this.groupMore('join-requests')) }
      }
      Text(this.g('operations')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      if (!this.groupOperations.some((row: GroupIntent) => !this.groupControlId || row.conversation === this.groupControlId)) { this.emptyWith(() => this.openGroupTools(this.groupControlId)) }
      ForEach(this.groupOperations.filter((row: GroupIntent) => !this.groupControlId || row.conversation === this.groupControlId).slice(0, this.groupShown), (row: GroupIntent) => {
        Column({ space: 8 }) {
          Text(this.g(row.kind === 'governance' ? 'title' : row.kind === 'decide' ? 'requests' : row.kind) + ' · ' + this.g(row.kind === 'join' && row.state === 'applied' ? this.groupJoinLabel(row.result) : row.state)).fontColor(this.foreground())
          Text(row.created).fontColor(this.foreground())
          Button(this.g('check')).height(48).enabled(!this.groupBusy).onClick(() => this.performGroup(row, false))
          if (row.state !== 'applied') { Button(this.g('retry')).height(48).enabled(!this.groupBusy).onClick(() => this.performGroup(row, true)) }
        }.width('100%').padding(12).backgroundColor(this.bubble())
      }, (row: GroupIntent) => row.namespace + ':' + row.id)
      if (this.groupOperations.length > this.groupShown) { Button(this.t('loadMore')).height(48).onClick(() => this.groupShown += 20) }
    }.padding(20).width('100%')
  }
  @Builder private groupView() {
    Column({ space: 12 }) {
      Button(this.g('title')).height(52).width('100%').onClick(() => this.openGroupTools(this.conversation?.id ?? ''))
      this.action('back', () => this.page = 'chats')
      Text(this.conversation?.title ?? '').fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      if (this.conversation?.state === 'local_only') { Text(SyncText.text(this.language, 'localOnly')).fontColor(this.foreground()).width('100%') }
      if (this.conversation && Rules.writable(this.conversation)) {
        TextInput({ placeholder: this.t('title'), text: this.groupTitle }).jobsInputStyle(this.fontScale, this.fieldColors()).onChange((value: string) => this.groupTitle = value)
        this.action('rename', () => this.run(async () => this.groupAction('rename')))
        TextInput({ placeholder: this.t('peerId'), text: this.groupNewMember }).jobsInputStyle(this.fontScale, this.fieldColors()).onChange((value: string) => this.groupNewMember = value)
        ForEach(this.people, (person: User) => { if (!this.members.some((member: GroupMember) => member.id === person.id)) { Button(this.t('addMember') + ' · ' + person.displayName).height(48).backgroundColor(this.bubble()).fontColor(this.foreground()).onClick(() => { this.groupNewMember = person.id; this.run(async () => this.groupAction('addMember')); }) } }, (person: User) => person.id)
        this.action('addMember', () => this.run(async () => this.groupAction('addMember')))
        if (this.conversation.ownerId === this.userId) {
          TextInput({ placeholder: this.t('newOwner'), text: this.groupNewOwner }).jobsInputStyle(this.fontScale, this.fieldColors()).onChange((value: string) => this.groupNewOwner = value)
          this.action('transfer', () => this.openGroupTools(this.conversation?.id ?? ''))
        }
      }
      if (this.members.length === 0) { this.emptyWith(() => this.run(async () => this.groupSettings())) }
      ForEach(this.members, (member: GroupMember) => {
        Column({ space: 8 }) {
          this.groupMemberHeading(member)
          Text(member.id).fontSize(JobsIMTypeSize.Metadata * this.fontScale).fontColor(this.foreground()).copyOption(CopyOptions.LocalDevice)
          if (this.conversation && Rules.writable(this.conversation)) {
            if (member.id === this.userId && this.conversation.ownerId !== this.userId) { this.action('leave', () => this.confirmChange('leave', async () => this.groupAction('leave', member))) }
            if (this.conversation.ownerId === this.userId && member.id !== this.userId) { this.action('transfer', () => this.openGroupTools(this.conversation?.id ?? '')); this.action('remove', () => this.confirmChange('remove', async () => this.groupAction('remove', member))) }
          }
        }
      }, (member: GroupMember) => GroupRules.memberKey(member))
      if (this.groupMembersNext) { Button(this.t('loadMore')).height(48).onClick(() => this.run(async () => this.loadGroupMembers(true))) }
    }.padding(20).width('100%')
  }
  @Builder private createForm() {
    Column({ space: 16 }) {
      TextInput({ placeholder: this.t('title'), text: this.newTitle }).jobsInputStyle(this.fontScale, this.fieldColors()).height(52).onChange((value: string) => this.newTitle = value)
      TextInput({ placeholder: this.t('members'), text: this.memberIds }).jobsInputStyle(this.fontScale, this.fieldColors()).height(52).onChange((value: string) => this.memberIds = value)
      ForEach(this.people, (person: User) => {
        Button(person.displayName + (this.memberIds.split(',').includes(person.id) ? ' ✓' : '')).height(48).backgroundColor(this.memberIds.split(',').includes(person.id) ? '#287C66' : this.bubble()).fontColor(this.memberIds.split(',').includes(person.id) ? '#FFFFFF' : this.foreground()).onClick(() => {
          const selected = this.memberIds.split(',').filter((id: string) => id.length > 0 && id !== person.id);
          if (!this.memberIds.split(',').includes(person.id)) { selected.push(person.id); }
          this.memberIds = selected.join(',');
        })
      }, (person: User) => person.id)
      Row() { Text(this.t('group')).fontColor(this.foreground()).layoutWeight(1); Toggle({ type: ToggleType.Switch, isOn: this.newGroup }).onChange((value: boolean) => this.newGroup = value) }
      this.action('create', () => this.run(async () => this.create()), true)
      this.action('retryOriginal', () => this.run(async () => this.create(true)))
    }.padding(24)
  }
  @Builder private uploadVideoBubble(mark: ChatVideoMark) {
    Stack({ alignContent: Alignment.Center }) {
      Image(fileUri.getUriFromPath(this.chatVideoFile(mark.id))).width('100%').height('100%').objectFit(ImageFit.Cover)
      if (mark.id === this.chatVideoActiveId) {
        Stack({ alignContent: Alignment.Center }) {
          Progress({ value: this.chatVideoProgress, total: 100, type: ProgressType.Ring })
            .width(54).height(54).color('#FFFFFF').backgroundColor('#687776').style({ strokeWidth: 4 })
          Text(this.chatVideoProgress.toString() + '%').fontSize(12 * this.fontScale).fontColor('#FFFFFF')
        }.width(54).height(54)
          .accessibilityText(this.mobile(this.chatVideoPaused ? 'continueUpload' : 'pauseVideoUpload'))
          .onClick(() => this.toggleChatVideoUpload(mark.id))
      } else {
        Stack({ alignContent: Alignment.BottomStart }) {
          Text('!').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#FFFFFF').textAlign(TextAlign.Center)
            .width(24).height(24).backgroundColor('#A62B40').borderRadius(12)
            .accessibilityText(this.mobile('videoUploadFailed'))
        }.width('100%').height('100%').padding(8).hitTestBehavior(HitTestMode.None)
      }
    }.width(212).height(164).borderRadius(12).clip(true).backgroundColor(this.bubble()).alignSelf(ItemAlign.End)
  }

  @Builder private messageBubble(row: Message) {
    Column({ space: 6 }) {
      if (row.encryptedAttachment) { this.action('openAttachment', () => this.run(async () => this.saveEncryptedFile(row))) }
      if (row.senderId !== this.userId) {
        Text(row.senderId.slice(0, 12)).fontSize(JobsIMTypeSize.Metadata * this.fontScale).fontColor(this.accentText())
      }
      if (row.type === 'video' && this.conversation?.state !== 'local_only' && !row.deleted &&
          !row.contentUnavailable && !row.forwardUnavailable && Rules.forwardPath(row).length > 0) {
        Stack({ alignContent: Alignment.Center }) {
          if (this.chatVideoFrames[row.id]) {
            Image(fileUri.getUriFromPath(this.chatVideoFrames[row.id])).width('100%').height('100%').objectFit(ImageFit.Cover)
          }
          Button('▶').type(ButtonType.Circle).width(44).height(44).fontColor('#142520').backgroundColor('#FFFFFF')
            .accessibilityText(this.t('openAttachment')).onClick(() => this.run(async () => this.openAttachment(row)))
        }.width(212).height(164).borderRadius(12).clip(true).backgroundColor(this.bubble())
          .onVisibleAreaChange([0.2], (visible: boolean, ratio: number) => {
            if (visible && ratio >= 0.2) { this.loadChatVideoFrame(row); }
          })
      }
      if (row.type === 'audio' && this.conversation?.state !== 'local_only' && !row.deleted &&
          !row.contentUnavailable && !row.forwardUnavailable && Rules.forwardPath(row).length > 0) {
        Row({ space: 8 }) {
          Button('▶').type(ButtonType.Circle).width(44).height(44).fontColor('#142520').backgroundColor('#FFFFFF')
            .accessibilityText(this.t('openAttachment')).onClick(() => this.run(async () => this.openAttachment(row)))
          Text(this.audioDurations[Rules.forwardPath(row)] ? this.secondsLabel(this.audioDurations[Rules.forwardPath(row)]) : '—:——')
            .fontSize(JobsIMTypeSize.Metadata * this.fontScale).fontColor(this.secondaryText())
        }.onVisibleAreaChange([0.25], (visible: boolean, ratio: number) => {
          if (visible && ratio >= 0.25) { this.loadChatAudioDuration(row); }
        })
      } else {
      Text((row.contentUnavailable || row.forwardUnavailable) ? this.t('contentUnavailable') :
        (row.deleted ? this.t('retracted') : (row.type === 'forward' && row.state === 'pending' ? this.t('forwardPending') : row.text)))
        .fontSize(JobsIMTypeSize.RowTitle * this.fontScale)
        .fontColor(this.foreground())
        .copyOption(CopyOptions.LocalDevice)
      }
      Row({ space: 5 }) {
        Text(this.messageTime(row.createdAt)).fontSize(JobsIMTypeSize.Metadata * this.fontScale)
          .fontColor(this.secondaryText()).maxLines(1)
        if (this.isSentMessage(row)) {
          Text(this.peerReadIDs.includes(row.id) ? '✓✓' : '✓')
            .fontSize(JobsIMTypeSize.Metadata * this.fontScale)
            .fontColor(this.peerReadIDs.includes(row.id) ? this.accentText() : this.secondaryText())
            .accessibilityText(this.mobile(this.peerReadIDs.includes(row.id) ? 'peerRead' : 'peerUnread'))
        }
      }.alignSelf(ItemAlign.End)
    }
    .constraintSize({ maxWidth: '80%' })
    .alignItems(HorizontalAlign.Start)
    .padding({ top: 10, bottom: 10, left: 13, right: 13 })
    .backgroundColor(row.senderId === this.userId ? this.bubble() : this.panel())
    .borderRadius(14)
    .onClick(() => { this.emojiTab = ''; })
  }

  @Builder private emojiPanel() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        if (this.recentEmoji.length > 0) {
          Button(this.mobile('recent')).type(ButtonType.Normal).layoutWeight(1).height(44)
            .backgroundColor(this.emojiTab === 'recent' ? this.bubble() : this.panel()).fontColor(this.foreground())
            .onClick(() => { this.emojiTab = 'recent'; })
        }
        Button(this.mobile('all')).type(ButtonType.Normal).layoutWeight(1).height(44)
          .backgroundColor(this.emojiTab === 'all' ? this.bubble() : this.panel()).fontColor(this.foreground())
          .onClick(() => { this.emojiTab = 'all'; })
      }.width('100%')
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(this.emojiTab === 'recent' ? this.recentEmoji : this.emojiChoices, (emoji: string) => {
          Button(emoji).type(ButtonType.Normal).width(48).height(44).fontSize(22).backgroundColor(this.panel())
            .onClick(() => { this.insertEmoji(emoji).catch(() => {}); })
        }, (emoji: string) => emoji)
      }
    }.width('100%').padding(10).backgroundColor(this.panel()).borderRadius(12)
  }

  @Builder private recallConfirmation() {
    Stack() {
      Column().width('100%').height('100%').backgroundColor('#99000000').onClick(() => this.closeRecall())
      Column({ space: 16 }) {
        Text(this.mobile(this.recallTarget?.type === 'audio' ? 'recallVoice' : 'recallMessage'))
          .fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
        Button(this.t('retract') + ' · ' + this.secondsLabel(this.recallSeconds))
          .type(ButtonType.Normal).width('100%').height(48)
          .backgroundColor(this.recallSeconds > 0 ? '#A62B40' : this.bubble())
          .fontColor(this.recallSeconds > 0 ? '#FFFFFF' : this.secondaryText())
          .enabled(this.recallSeconds > 0).onClick(() => {
            const row = this.recallTarget;
            if (!row || !this.isSentMessage(row) || this.conversation?.id !== row.conversationId ||
                this.recallRemaining(row) === 0) { return; }
            this.closeRecall();
            this.run(async () => this.messageAction(row, 'retract'));
          })
        Button(this.t('cancel')).type(ButtonType.Normal).width('100%').height(48)
          .backgroundColor(Color.Transparent).fontColor(this.foreground())
          .onClick(() => this.closeRecall())
      }.padding(20).width('86%').constraintSize({ maxWidth: 480 }).backgroundColor(this.panel()).borderRadius(20)
    }.width('100%').height('100%')
  }

  private setChatTools(open: boolean): void {
    if (this.chatTools === open) { return; }
    if (open) {
      this.emojiTab = '';
      this.getUIContext().getFocusController().clearFocus();
    }
    this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseOut }, () => { this.chatTools = open; });
  }

  private preserveChatTail(): void {
    if (!this.followChatTail || this.chatTailTimer >= 0) { return; }
    const conversation = this.conversation?.id;
    this.chatTailTimer = setTimeout(() => {
      this.chatTailTimer = -1;
      if (this.followChatTail && this.page === 'chats' && this.conversation?.id === conversation) {
        this.chatTimelineScroller.scrollEdge(Edge.Bottom);
      }
    }, 0);
  }

  private showsChatMentions(): boolean {
    return this.conversation?.kind === 'group' && this.mentionsSupported && this.editId.length === 0;
  }

  private chatToolsHeight(): number {
    return this.showsChatMentions() || this.canVideoCall() ? 112 : 60;
  }

  @Builder private chatTool(label: string, enabled: boolean, action: () => void) {
    Button(label).type(ButtonType.Normal).height(48).layoutWeight(1).borderRadius(10)
      .fontSize(JobsIMTypeSize.Control * this.fontScale).labelStyle({ maxLines: 2 })
      .backgroundColor(this.bubble()).fontColor(this.accentText()).enabled(enabled).onClick(action)
  }

  @Builder private chatToolPanel() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column({ space: 4 }) {
        Row({ space: 6 }) {
          this.chatTool(this.t('attachment'), true, () => { this.setChatTools(false); this.run(async () => this.attach()); })
          this.chatTool(this.mobile('albumVideo'), !this.chatVideoActiveId, () => {
            this.setChatTools(false);
            this.chooseChatVideo();
          })
          this.chatTool(this.mobile('locate'), true, () => {
            this.setChatTools(false);
            this.run(async () => this.shareChatLocation());
          })
        }.width('100%')
        if (this.showsChatMentions() || this.canVideoCall()) {
          Row({ space: 6 }) {
            if (this.showsChatMentions()) {
              this.chatTool(this.t('mentions'), true, () => this.run(async () => this.selectMentions()))
            }
            if (this.canVideoCall()) {
              this.chatTool(this.mobile('videoCallTitle'), true, () => this.startVideoCall())
            }
          }.width('100%')
        }
      }.width('100%').height(this.chatToolsHeight()).padding({ top: 6, bottom: 6, left: 12, right: 12 })
        .backgroundColor(this.panel()).position({ x: 0, y: 0 })
        .translate({ y: this.chatTools ? 0 : this.chatToolsHeight() })
    }.width('100%').height(this.chatTools ? this.chatToolsHeight() : 0).clip(true)
      .accessibilityLevel(this.chatTools ? 'auto' : 'no-hide-descendants')
      .hitTestBehavior(this.chatTools ? HitTestMode.Default : HitTestMode.None)
  }

  @Builder private conversationView() {
    Column() {
      Row({ space: 10 }) {
          this.action('back', () => this.leaveChat())
          Column({ space: 2 }) {
            Text(this.conversation?.title ?? '').fontSize(JobsIMTypeSize.PageTitle * this.fontScale)
              .fontWeight(FontWeight.Medium).fontColor(this.foreground()).maxLines(1)
            if (this.chatPeerPresence() !== undefined) {
              Text(PresenceText.text(this.language, this.chatPeerPresence() === true))
                .fontSize(JobsIMTypeSize.Metadata * this.fontScale)
                .fontColor(this.presenceColor(this.chatPeerPresence() === true))
            }
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          this.action('refresh', () => this.run(async () => this.reload()))
      }.width('100%').padding({ left: 12, right: 12, top: 6, bottom: 6 }).backgroundColor(this.panel())
      Scroll(this.chatTimelineScroller) {
      Column({ space: 12 }) {
        if (this.conversation) { this.encryptionPanel(this.conversation) }
        if (this.conversation) { this.action('report', () => { this.reportType = 'conversation'; this.reportTarget = this.conversation?.id ?? ''; this.reportReason = ''; this.page = 'reports'; }) }
        if (this.conversation?.kind === 'group') { this.action('groupSettings', () => this.run(async () => this.groupSettings())) }
        if (this.conversation?.kind === 'group' && this.announcementsSupported) { this.action('announcement', () => this.run(async () => this.showAnnouncement())) }
        Button(this.m('title')).height(48).enabled(!this.busy).onClick(()=>this.openMigration())
        this.action('searchMessages', () => this.run(async () => this.showLookup('search', true)))
        if (this.lookupFocusId.length > 0) { this.action('showConversation', () => this.lookupFocusId = '') }
        TextInput({ placeholder: this.t('search'), text: this.query }).jobsInputStyle(this.fontScale, this.fieldColors()).onChange((value: string) => this.query = value)
        if (this.historyMore) { this.action('loadHistory', () => this.run(async () => this.loadRemainingHistory())) }
        if (this.selfSupported) { this.selfButton('title', () => this.run(async () => this.openSelfState())); if (this.conversation?.state !== 'local_only') { this.selfButton('observe', () => this.run(async () => this.observeDisplayed())) } }
        ForEach(this.rows.filter((row: Message) => this.lookupFocusId.length > 0 ? row.id === this.lookupFocusId : this.query.length === 0 || row.text.includes(this.query)), (row: Message) => {
          Column({ space: 8 }) {
            this.messageBubble(row)
            if (!(row.contentUnavailable || row.forwardUnavailable) && row.type !== 'text' && row.type !== 'video' && row.type !== 'audio') {
              Text(this.t('attachment') + ' · ' + row.type).fontSize(JobsIMTypeSize.Metadata * this.fontScale).fontColor(this.secondaryText())
              if (this.conversation?.state !== 'local_only' && !row.deleted && Rules.forwardPath(row).length > 0) { this.action('openAttachment', () => this.run(async () => this.openAttachment(row))) }
            }
            if (!row.deleted) { this.action('report', () => { this.reportType = 'message'; this.reportTarget = row.id; this.reportReason = ''; this.page = 'reports'; }) }
            if (!row.deleted && !(row.contentUnavailable || row.forwardUnavailable) && row.reactions.length > 0) { Text(row.reactions.map((reaction: Reaction) => reaction.emoji).join(' ')).fontColor(this.foreground()) }
            if (row.mentionedMe && !row.deleted && !(row.contentUnavailable || row.forwardUnavailable)) { Text(this.t('mentionedYou')).fontColor(this.accentText()) }
            if (row.pinned) { Text(this.t('pin')).fontColor(this.accentText()) }
            if (this.conversation?.state !== 'local_only' && !row.deleted && !(row.contentUnavailable || row.forwardUnavailable)) {
              Flex({ wrap: FlexWrap.Wrap }) {
                ForEach(this.conversation && Rules.writable(this.conversation) ? ['reply', 'react', 'pin', 'favorite'] : ['favorite'], (action: string) => {
                  Button((action === 'favorite' ? (this.favoriteIDs.has(row.id) ? '★ ' : '☆ ') : '') + this.t(action))
                    .height(48).type(ButtonType.Normal).borderRadius(10).fontSize(JobsIMTypeSize.Control * this.fontScale)
                    .backgroundColor(action === 'favorite' && this.favoriteIDs.has(row.id) ? this.bubble() : this.panel())
                    .fontColor(this.accentText())
                    .onClick(() => this.run(async () => this.messageAction(row, action)))
                })
                if (row.senderId === this.userId && this.conversation && Rules.writable(this.conversation)) {
                  ForEach(['retract'], (action: string) => {
                    Button(this.t(action)).height(48).type(ButtonType.Normal).borderRadius(10)
                      .fontSize(JobsIMTypeSize.Control * this.fontScale).backgroundColor(this.panel()).fontColor(this.accentText())
                      .onClick(() => {
                        if (action === 'retract') { this.confirmRecall(row); }
                        else { this.run(async () => this.messageAction(row, action)); }
                      })
                  })
                }
              }
            }
            if (this.conversation?.kind === 'group' && this.conversation.ownerId === this.userId && Rules.writable(this.conversation) && this.announcementsSupported && !row.deleted && !(row.contentUnavailable || row.forwardUnavailable) && row.state !== 'pending' && row.state !== 'frozen') { this.action('announcementSet', () => this.run(async () => this.stageAnnouncement(row))) }
            if (this.conversation?.state !== 'local_only' && !row.deleted && !(row.contentUnavailable || row.forwardUnavailable) && row.state !== 'pending' && row.state !== 'frozen' && this.forwardingSupported) { this.action('forward', () => this.run(async () => this.selectForward(row))) }
            if (row.forwarded) { Text(this.t('forwarded')).fontColor(this.foreground()) }
            if (row.forwardUnavailable && !row.deleted && row.senderId === this.userId) { this.action('retract', () => this.confirmRecall(row)) }
            if (row.state === 'pending' && !this.sendingMessageIDs.includes(row.clientMsgId)) {
              Button(this.mobile('resendMessage')).type(ButtonType.Normal).height(48)
                .backgroundColor(Color.Transparent).fontColor(this.dark ? '#FF8995' : '#A52C40')
                .onClick(() => this.run(async () => this.submit(row)))
            }
            if ((row.state === 'pending' || row.state === 'frozen')) {
              if (row.state === 'frozen') { Text(this.t('admissionChanged')).fontColor(this.foreground()) }
              this.action('checkResult', () => this.run(async () => this.reconcileMessage(row)))
            }
          }.padding({ top: 8, bottom: 8 }).alignItems(row.senderId === this.userId ? HorizontalAlign.End : HorizontalAlign.Start).width('100%').onVisibleAreaChange([0.5], (visible: boolean, ratio: number) => this.observeVisibility(row, visible, ratio))
        }, (row: Message) => row.id)
        ForEach(this.chatVideoMarks, (mark: ChatVideoMark) => { this.uploadVideoBubble(mark); }, (mark: ChatVideoMark) => mark.id)
      }.width('100%').padding(12).onAreaChange(() => this.preserveChatTail())
        .onClick(() => { this.emojiTab = ''; this.setChatTools(false); })
      }.width('100%').layoutWeight(1).align(Alignment.Top)
        .onAreaChange(() => this.preserveChatTail())
        .onScrollStop(() => { this.followChatTail = this.chatTimelineScroller.isAtEnd(); })
      if (this.editId.length > 0) { Row() { Text(this.t('edit') + ' · ' + this.editId.slice(0, 8)).fontColor(this.foreground()); this.action('cancel', () => { this.editId = ''; this.editVersion = ''; this.persistDraft(); }) } }
      if (this.replyId.length > 0) { Text(this.t('reply') + ' · ' + this.replyId.slice(0, 8)).fontColor(this.foreground()).onClick(() => { this.replyId = ''; this.persistDraft(); }) }
      if (this.conversation && Rules.writable(this.conversation)) {
      if (this.mentionAll || this.mentionedUserIds.length > 0) { Row({ space: 8 }) { Text(this.mentionAll ? this.t('mentionAll') : this.t('mentions') + ' · ' + String(this.mentionedUserIds.length)).fontColor(this.foreground()); this.action('mentionClear', () => { this.mentionedUserIds = []; this.mentionAll = false; this.persistDraft(); }) } }
      if (this.voiceSeconds >= 0) {
        Row({ space: 8 }) {
          Text(this.secondsLabel(this.voiceSeconds)).fontColor(this.accentText())
          ForEach(this.voiceSamples, (sample: number) => {
            Column().width(3).height(3 + 26 * sample).borderRadius(2).backgroundColor(this.accentText())
          }, (sample: number, index: number) => index.toString() + ':' + sample.toString())
        }.height(44).padding(8).backgroundColor(this.panel()).accessibilityText(this.mobile('recording'))
      }
      Row({ space: 6 }) {
        Button(this.voiceMode ? '⌨' : '🎙').type(ButtonType.Normal).width(44).height(48)
          .accessibilityText(this.mobile(this.voiceMode ? 'message' : 'hold'))
          .enabled(!this.editId).onClick(() => {
            this.emojiTab = '';
            this.setChatTools(false);
            this.resetVoice(false);
            this.voiceMode = !this.voiceMode;
          })
        if (this.voiceMode) {
          Button(this.mobile('hold')).height(48).layoutWeight(1).enabled(!this.busy)
            .gesture(LongPressGesture({ duration: 300 })
              .onAction(() => { this.beginVoice(); })
              .onActionEnd(() => this.resetVoice(true))
              .onActionCancel(() => this.resetVoice(false)))
        } else {
          TextInput({ placeholder: this.t('message'), text: this.draft }).jobsInputStyle(this.fontScale, this.fieldColors())
            .height(48).layoutWeight(1).onFocus(() => { this.emojiTab = ''; this.setChatTools(false); })
            .onChange((value: string) => this.updateDraft(value))
        }
        Button('☺').type(ButtonType.Normal).width(44).height(48).accessibilityText(this.mobile('emoji')).onClick(() => {
          this.setChatTools(false);
          this.resetVoice(false);
          this.voiceMode = false;
          this.toggleEmoji().catch(() => {});
        })
        if (!this.voiceMode && this.draft.trim().length > 0) {
          Button(this.t('send')).type(ButtonType.Normal).height(48).borderRadius(12)
            .fontColor('#FFFFFF').backgroundColor('#287C66').enabled(!this.sendingText)
            .onClick(() => this.submitComposerText())
        } else {
          Button('+').type(ButtonType.Normal).width(44).height(48).fontSize(24).accessibilityText(this.t('attachment'))
            .onClick(() => this.setChatTools(!this.chatTools))
        }
      }.width('100%').padding({ left: 12, right: 12, top: 8, bottom: 8 }).backgroundColor(this.panel())
      this.chatToolPanel()
      if (this.emojiTab) { this.emojiPanel() }
      }
    }.width('100%').height('100%')
  }
  @Builder private mentionsView() {
    Column({ space: 12 }) {
      this.action('back', () => this.page = 'chats')
      Text(this.t('mentions')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      Text(this.t('mentionHelp')).fontColor(this.foreground()).width('100%')
      if ((this.conversation?.ownerId === this.userId && Rules.writable(this.conversation) && this.roleAdmissionSupported) || this.mentionAll) {
        Row({ space: 12 }) { Text(this.t('mentionAll')).fontColor(this.foreground()).layoutWeight(1); Toggle({ type: ToggleType.Switch, isOn: this.mentionAll }).onChange((value: boolean) => { if (value && !this.roleAdmissionSupported) { return; } this.mentionAll = value; if (value) { this.mentionedUserIds = []; } this.persistDraft(); }) }.width('100%')
      }
      if (this.members.filter((member: GroupMember) => member.id !== this.userId && member.state !== 'tombstoned').length === 0) { this.emptyWith(() => this.run(async () => this.selectMentions())) }
      ForEach(this.members, (member: GroupMember) => {
        if (member.id !== this.userId && member.state !== 'tombstoned') {
          Button(member.displayName + (this.mentionedUserIds.includes(member.id) ? ' · ' + this.t('selected') : '')).type(ButtonType.Normal).width('100%').constraintSize({ minHeight: 48 }).padding(12).backgroundColor(this.mentionedUserIds.includes(member.id) ? '#287C66' : this.bubble()).fontColor(this.mentionedUserIds.includes(member.id) ? '#FFFFFF' : this.foreground()).enabled(!this.busy).onClick(() => this.toggleMention(member))
        }
      }, (member: GroupMember) => member.id + ':' + member.membershipGeneration)
      this.action('mentionClear', () => { this.mentionedUserIds = []; this.mentionAll = false; this.persistDraft(); })
      this.action('save', () => {
        const conversation = this.conversation;
        if (!conversation) { return; }
        try { Rules.selectedMentions(this.mentionedUserIds, this.mentionAll, this.members, conversation, this.userId); this.persistDraft(); this.page = 'chats'; }
        catch (_) { this.setInfo('mentionLimit'); }
      })
    }.padding(20).width('100%')
  }
  @Builder private announcementView() {
    Column({ space: 12 }) {
      this.action('back', () => this.page = 'chats')
      Text(this.t('announcement')).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      this.action('refresh', () => this.run(async () => this.loadAnnouncement()))
      if (!this.announcement) { this.emptyWith(() => this.run(async () => this.loadAnnouncement())) }
      if (this.announcement) {
        if (this.announcement.state === 'active' && this.announcement.message) {
          Text(this.announcement.message.text).fontSize(JobsIMTypeSize.RowTitle * this.fontScale).fontColor(this.foreground()).width('100%')
          this.action('showConversation', () => this.run(async () => { const message = this.announcement?.message; if (message) { await this.openLookupSource(message); } }))
        } else {
          Text(this.t(this.announcement.state === 'expired' ? 'announcementExpired' : this.announcement.state === 'unavailable' ? 'announcementUnavailable' : 'announcementEmpty')).fontColor(this.foreground()).width('100%').padding(16)
        }
        if (this.announcement.expiresAt) { Text(this.t('announcementExpiry') + ' · ' + this.announcement.expiresAt).fontColor(this.foreground()) }
        if (this.announcementPending) {
          Text(this.t('announcementPending')).fontColor(this.foreground()).width('100%')
          this.action('announcementReconcile', () => this.run(async () => this.reconcileAnnouncement()))
          if (this.announcementRejected) { this.action('discardRejected', () => this.confirmChange('discardRejected', async () => this.discardRejectedAnnouncement())) }
        } else if (this.announcement.canManage) {
          if (this.announcementCandidate) {
            Text(this.t('announcementSource')).fontColor(this.foreground()).width('100%')
            Text(this.announcementCandidate.text).fontSize(JobsIMTypeSize.RowTitle * this.fontScale).fontColor(this.foreground()).width('100%')
            Text(this.t('announcementExpiry')).fontColor(this.foreground()).width('100%')
            Select([{ value: this.t('expiryNever') }, { value: this.t('expiryHour') }, { value: this.t('expiryDay') }, { value: this.t('expiryWeek') }]).selected(['never', 'hour', 'day', 'week'].indexOf(this.announcementExpiry)).value(this.t(this.announcementExpiry === 'hour' ? 'expiryHour' : this.announcementExpiry === 'day' ? 'expiryDay' : this.announcementExpiry === 'week' ? 'expiryWeek' : 'expiryNever')).onSelect((index: number) => this.announcementExpiry = ['never', 'hour', 'day', 'week'][index]).width('100%').height(48)
            this.action('announcementSet', () => this.confirmAnnouncement(false))
          } else { Text(this.t('announcementHelp')).fontColor(this.foreground()).width('100%') }
          if (this.announcement.state !== 'empty') { this.action('announcementClear', () => this.confirmAnnouncement(true)) }
        }
      }
    }.padding(20).width('100%')
  }
  @Builder private forwardView() {
    Column({ space: 12 }) {
      this.action('back', () => { this.page = 'chats'; this.forwardSource = undefined; })
      Text(this.t('forward')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
      if (this.conversations.length === 0) { this.emptyWith(() => this.run(async () => this.reload())) }
      ForEach(this.conversations, (conversation: Conversation) => { Button(conversation.title || conversation.id).height(52).type(ButtonType.Normal).backgroundColor(this.bubble()).fontColor(this.foreground()).enabled(Rules.writable(conversation)).onClick(() => this.run(async () => this.forwardTo(conversation))) }, (conversation: Conversation) => conversation.id)
    }.padding(20).width('100%')
  }
  @Builder private lookupView() {
    Column({ space: 12 }) {
      Row() { this.action('back', () => this.page = 'chats'); Text(this.t(this.lookupKind === 'favorites' ? 'savedMessages' : 'searchMessages')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground()) }
      if (this.lookupKind === 'search') { TextInput({ placeholder: this.t('searchMessages'), text: this.lookupQuery }).jobsInputStyle(this.fontScale, this.fieldColors()).onChange((value: string) => this.lookupQuery = value); this.action('search', () => this.run(async () => this.loadLookup())) }
      this.action('refresh', () => this.run(async () => this.loadLookup()))
      if (this.lookupRows.length === 0) { this.emptyWith(() => this.run(async () => this.loadLookup())) }
      ForEach(this.lookupRows, (message: Message) => { Button() { Column({ space: 6 }) { Text((message.contentUnavailable || message.forwardUnavailable) ? this.t('contentUnavailable') : message.deleted ? this.t('retracted') : message.text).fontColor(this.foreground()).fontSize(JobsIMTypeSize.RowTitle * this.fontScale); Text(message.createdAt).fontColor(this.secondaryText()).fontSize(JobsIMTypeSize.Metadata * this.fontScale) }.width('100%').padding(12) }.type(ButtonType.Normal).backgroundColor(this.bubble()).onClick(() => this.run(async () => this.openLookupSource(message))) }, (message: Message) => message.id)
      if (this.lookupMore) { this.action('loadMore', () => this.run(async () => this.loadLookup(true))) }
    }.padding(20).width('100%')
  }
  @Builder private selfButton(key: string, action: () => void) {
    Button(this.s(key)).height(48).fontSize(JobsIMTypeSize.Body * this.fontScale).type(ButtonType.Normal).backgroundColor(this.bubble()).fontColor(this.foreground()).onClick(action)
  }
  @Builder private selfFontControls() {
    Text(this.s('font')).fontColor(this.foreground()).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium)
    Flex({ wrap: FlexWrap.Wrap }) {
      ForEach(['small', 'standard', 'large'], (preset: string) => {
        Button(this.s(preset)).height(48).fontSize(JobsIMTypeSize.Body * this.fontScale).type(ButtonType.Normal).backgroundColor(this.cloudFont === preset ? '#287C66' : this.bubble()).fontColor(this.cloudFont === preset ? '#FFFFFF' : this.foreground()).onClick(() => this.run(async () => this.finishSelf(await this.ensureSelf().font(preset))))
      })
    }
  }
  @Builder private selfPage() {
    Column({ space: 14 }) {
      this.action('back', () => this.page = 'chats')
      Text(this.s('title')).fontColor(this.foreground()).fontSize(JobsIMTypeSize.PageTitle * this.fontScale).fontWeight(FontWeight.Medium)
      this.action('refresh', () => this.run(async () => { await this.reload(); await this.openSelfState(); }))
      this.selfFontControls()
      Text(this.s('help')).fontColor(this.foreground()).fontSize(JobsIMTypeSize.Control * this.fontScale)
      if (this.conversation) {
        Text(this.conversation.title).fontColor(this.foreground()).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium)
        if (this.selfView) {
          Text(this.s('views')).fontColor(this.foreground())
          Flex({ wrap: FlexWrap.Wrap }) {
            this.selfButton('pin', () => this.run(async () => this.changeSelfView('pinnedRank')))
            this.selfButton('hidden', () => this.run(async () => this.changeSelfView('hidden')))
            this.selfButton('archived', () => this.run(async () => this.changeSelfView('archived')))
            this.selfButton('manual', () => this.run(async () => this.changeSelfView('manualUnread')))
            this.selfButton(this.selfView.mutedUntil && Date.parse(this.selfView.mutedUntil) > Date.now() ? 'unmute' : 'mute', () => this.run(async () => this.changeSelfView('mutedUntil')))
          }
          Text(this.s('hidden') + ' ' + (this.selfView.hidden ? '●' : '○') + ' · ' + this.s('archived') + ' ' + (this.selfView.archived ? '●' : '○') + ' · ' + this.s('manual') + ' ' + (this.selfView.manualUnread ? '●' : '○')).fontColor(this.foreground())
        }
        if (this.selfRead) { Text(this.s('read') + ' · ' + this.selfRead.unreadCount + ' · ' + this.selfRead.readPoint.epoch + ':' + this.selfRead.readPoint.sequence).fontColor(this.foreground()) }
        if (this.selfDraft) {
          Text(this.s('draft')).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium).fontColor(this.foreground())
          if (!this.selfDraft.writable) { Text(this.s('readonly')).fontColor(this.foreground()) }
          Text(this.selfDraft.contentState === 'unavailable' ? this.t('contentUnavailable') : (this.selfDraft.ownedText ?? '')).fontColor(this.foreground()).copyOption(CopyOptions.LocalDevice)
          if (this.selfDraft.reply) { Text(this.t('reply') + ' · ' + this.selfDraft.reply.messageId.slice(0, 8)).fontColor(this.foreground()) }
          if (this.selfDraft.replyState === 'unavailable') { Text(this.t('contentUnavailable')).fontColor(this.foreground()) }
          TextArea({ placeholder: this.t('message'), text: this.draft }).jobsTextAreaStyle(this.fontScale, this.fieldColors()).height(112).onChange((value: string) => this.updateDraft(value))
          if (this.selfDraft.writable) { this.selfButton('save', () => this.run(async () => this.saveCloudDraft(false))); if (this.replyId && this.cloudReplyVersion) { this.selfButton('saveReply', () => this.run(async () => this.saveCloudDraft(true))) } }
          this.selfButton('clear', () => this.confirmCloudClear())
          if (this.selfDraft.contentState !== 'unavailable') { this.selfButton('adopt', () => this.run(async () => this.adoptCloudDraft(false))) }
          if (this.selfDraft.recovery) { Text(this.selfDraft.recovery.ownedText).fontColor(this.foreground()); this.selfButton('recovery', () => this.run(async () => this.adoptCloudDraft(true))) }
        } else { this.emptyWith(() => this.run(async () => this.openSelfState())) }
      } else {
        Text(this.s('draft')).fontColor(this.foreground())
        if (!this.selfDraftEntries.length) { this.emptyWith(() => this.run(async () => { await this.reload(); await this.openSelfState(); })) }
        ForEach(this.selfDraftEntries, (item: SelfDraftItem) => { Button(item.title).height(48).width('100%').type(ButtonType.Normal).backgroundColor(this.bubble()).fontColor(this.foreground()).onClick(() => this.run(async () => this.openOwnDraft(item))) }, (item: SelfDraftItem) => item.conversation)
      }
      Text(this.s('operations')).fontColor(this.foreground()).fontSize(JobsIMTypeSize.SectionTitle * this.fontScale).fontWeight(FontWeight.Medium)
      if (!this.selfOperations.length) { this.emptyWith(() => this.run(async () => this.openSelfState())) }
      ForEach(this.selfOperations, (item: SelfOperationItem) => {
        Column({ space: 8 }) { Text(this.s(item.kind === 'font' ? 'font' : item.kind === 'view' ? 'views' : item.kind === 'read' ? 'read' : 'draft') + ' · ' + SelfText.state(this.language, item.state) + ' · ' + item.id.slice(0, 8)).fontColor(this.foreground()); if (item.reason) { Text(item.reason).fontColor(this.foreground()) } if (item.state === 'pending') { this.selfButton('continue', () => this.run(async () => this.finishSelf(await this.ensureSelf().perform(item.id, true)))) } }.width('100%').padding(12)
      }, (item: SelfOperationItem) => item.id)
    }.padding(20).width('100%')
  }
  private showsChatConnectionRetry(): boolean {
    return this.page === 'chats' && !!this.conversation && this.connectionFailed;
  }

  private onChatMotion = (event: sensor.LinearAccelerometerResponse): void => {
    if (!this.listeningForShake || !this.foregroundVisible || !this.appVisible) { return; }
    if (this.shake.sample(event.x, event.y, event.z, Date.now())) {
      this.clearSuspensions();
      vibrator.startVibration({ type: 'time', duration: 25 }, { usage: 'touch' }).catch(() => {});
    }
  };

  private stopShakeListener(): void {
    if (!this.listeningForShake) { return; }
    this.listeningForShake = false;
    this.shake.reset();
    try {
      sensor.off(sensor.SensorId.LINEAR_ACCELEROMETER, this.onChatMotion);
    } catch (_) {}
  }

  private updateShakeListener(): void {
    if (!this.suspendedChats.length || !this.foregroundVisible || !this.appVisible || !this.token) {
      this.stopShakeListener();
      return;
    }
    if (this.listeningForShake) { return; }
    try {
      sensor.on(sensor.SensorId.LINEAR_ACCELEROMETER, this.onChatMotion, { interval: 40000000 });
      this.listeningForShake = true;
    } catch (_) {
      // 无传感器时仍可从列表逐条移除。
    }
  }

  private clearSuspensions(): void {
    this.suspendedMenuOpen = false;
    this.draggingDock = false;
    this.suspendedChats = [];
    this.stopShakeListener();
  }

  private unsuspendChat(id: string): void {
    if (!this.suspendedChats.includes(id)) { return; }
    this.suspendedChats = ChatSuspension.remove(this.suspendedChats, id);
    if (this.suspendedChats.length < 2) { this.suspendedMenuOpen = false; }
    this.updateShakeListener();
  }

  private pruneSuspendedChats(): void {
    for (const id of this.suspendedChats) {
      if (this.selfViews[id]?.hidden || !this.conversations.some((row: Conversation) => row.id === id && Rules.writable(row))) {
        this.unsuspendChat(id);
      }
    }
  }

  private resetChatDrag(): void {
    this.suspensionGeneration++;
    this.dragFromEdge = false;
    this.chatOffset = 0;
    this.collapsingChat = false;
  }

  private beginChatDrag(event: GestureEvent): void {
    const finger = event.fingerList[0];
    this.dragFromEdge = !!finger && ChatSuspension.fromEdge(finger.localX - event.offsetX);
    this.dragChat(event);
  }

  private endChatDrag(event: GestureEvent): void {
    if (this.collapsingChat) { return; }
    if (this.dragFromEdge && this.chatOffset > 0 && ChatSuspension.back(event.offsetX, event.offsetY, this.chatWidth)) {
      this.leaveChat();
    } else { this.resetChatDrag(); }
  }

  private dragChat(event: GestureEvent): void {
    const conversation = this.conversation;
    if (!this.dragFromEdge || !conversation || !Rules.writable(conversation) || this.selfViews[conversation.id]?.hidden ||
        this.collapsingChat || this.page !== 'chats' || !this.token || this.syncRestricted ||
        this.localEntries || this.videoCall || this.voiceSession || this.recallTarget || this.chatWidth <= 0 ||
        Math.abs(event.offsetY) > Math.abs(event.offsetX) || !this.appVisible || !this.foregroundVisible) { return; }
    this.chatOffset = Math.max(0, event.offsetX);
    if (!ChatSuspension.threshold(event.offsetX, event.offsetY, this.chatWidth)) { return; }
    const generation = ++this.suspensionGeneration;
    const namespace = this.namespace();
    const finish = (): void => {
      if (generation !== this.suspensionGeneration) { return; }
      if (namespace === this.namespace() && this.conversation?.id === conversation.id && this.page === 'chats') {
        this.suspendedChats = ChatSuspension.add(this.suspendedChats, conversation.id);
        this.leaveChat();
        this.updateShakeListener();
      } else { this.resetChatDrag(); }
    };
    vibrator.startVibration({ type: 'time', duration: 25 }, { usage: 'touch' }).catch(() => {});
    const context = this.getUIContext().getHostContext();
    try {
      if (context && Number(settings.getValueSync(context, settings.display.ANIMATOR_DURATION_SCALE, '1')) > 0) {
        this.getUIContext().animateTo({ duration: 220, curve: Curve.EaseOut, onFinish: finish }, () => {
          this.collapsingChat = true;
        });
        return;
      }
    } catch (_) {}
    finish();
  }

  private resumeChat(id: string): void {
    if (this.busy || this.localEntries || this.syncRestricted || !this.token) { return; }
    this.suspendedMenuOpen = false;
    const conversation = this.conversations.find((row: Conversation) => row.id === id);
    if (!conversation) { this.unsuspendChat(id); return; }
    this.selectHomePage('chats');
    this.run(async () => this.open(conversation));
  }

  private suspendedContact(id: string): User | undefined {
    const room = this.conversations.find((row: Conversation) => row.id === id);
    if (room?.kind !== 'direct') { return undefined; }
    const peer = room.memberIds.find((member: string) => member !== this.userId);
    return this.people.find((user: User) => user.id === peer);
  }

  @Builder private suspendedMenu() {
    Column() {
      Text(this.mobile('suspendedChats')).fontSize(JobsIMTypeSize.Metadata * this.fontScale)
        .fontColor(this.secondaryText()).padding(10)
      List() {
        ForEach(this.suspendedChats, (id: string) => {
          ListItem() {
            Row({ space: 8 }) {
              if (this.suspendedContact(id)) {
                this.contactAvatar(this.suspendedContact(id)!)
              } else {
                Image($r('app.media.app_icon')).height(44).width(44).objectFit(ImageFit.Cover).borderRadius(9)
              }
              Text(this.conversations.find((row: Conversation) => row.id === id)?.title ?? '')
                .layoutWeight(1).fontColor(this.foreground()).maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
              Button('×').type(ButtonType.Circle).width(44).height(44)
                .fontColor(this.accentText()).backgroundColor(Color.Transparent)
                .accessibilityText(this.mobile('unsuspendChat')).onClick(() => this.unsuspendChat(id))
            }.width('100%').height(52).padding({left: 14, right: 4})
              .onClick(() => this.resumeChat(id))
              .gesture(PanGesture({ direction: PanDirection.Left, distance: 12 })
                .onActionEnd((event: GestureEvent) => {
                  if (event.offsetX <= -60) { this.unsuspendChat(id); }
                }))
          }
        }, (id: string) => id)
      }.width('100%').height(Math.min(this.suspendedChats.length, 5) * 52)
        .divider({ strokeWidth: 1, color: this.separator() })
    }.width(216).backgroundColor(this.panel()).borderRadius(14).clip(true)
  }

  private moveDock(event: GestureEvent): void {
    this.dockMoved = true;
    this.suspendedMenuOpen = false;
    this.draggingDock = true;
    this.dockDragX = ChatSuspension.limit(ChatSuspension.dockX(this.screenWidth, this.dockLeft) + event.offsetX,
      12, this.screenWidth - 64);
    this.dockDragY = ChatSuspension.limit(ChatSuspension.dockY(this.screenHeight, this.dockRatio) + event.offsetY,
      44, this.screenHeight - 146);
  }

  private snapDock(): void {
    this.dockLeft = this.dockDragX + 26 < this.screenWidth / 2;
    if (this.screenHeight > 190) { this.dockRatio = (this.dockDragY - 44) / (this.screenHeight - 190); }
    this.draggingDock = false;
  }

  @Builder private suspendedButton() {
    Stack({ alignContent: Alignment.TopEnd }) {
      Button() {
        Path({ width: 30, height: 30, commands: 'M 5 4 H 25 Q 29 4 29 8 V 20 Q 29 24 25 24 H 13 L 6 29 V 24 H 5 Q 1 24 1 20 V 8 Q 1 4 5 4 Z' })
          .fill(Color.Transparent).stroke(this.accentText()).strokeWidth(1.8)
      }.type(ButtonType.Circle).width(52).height(52).backgroundColor(this.bubble())
        .shadow({ radius: 12, offsetY: 3, color: '#37000000' })
        .accessibilityText(this.mobile('suspendedChats') + ' ' + this.suspendedChats.length)
        .onTouch((event: TouchEvent) => { if (event.type === TouchType.Down) { this.dockMoved = false; } })
        .onClick(() => {
          if (this.dockMoved || this.draggingDock) { return; }
          if (this.suspendedChats.length === 1) { this.resumeChat(this.suspendedChats[0]); }
          else { this.suspendedMenuOpen = !this.suspendedMenuOpen; }
        })
      if (this.suspendedChats.length > 1) {
        Text(this.suspendedChats.length > 99 ? '99+' : String(this.suspendedChats.length))
          .fontColor(Color.White).fontSize(12).fontWeight(FontWeight.Bold)
          .height(this.suspendedChats.length < 10 ? 22 : 28).width(this.suspendedChats.length < 10 ? 22 : 28)
          .textAlign(TextAlign.Center).backgroundColor('#D7192C').borderRadius(14)
          .translate({ x: 4, y: -4 }).hitTestBehavior(HitTestMode.None)
      }
    }.width(52).height(52)
      .position({ x: this.draggingDock ? this.dockDragX : ChatSuspension.dockX(this.screenWidth, this.dockLeft),
        y: this.draggingDock ? this.dockDragY : ChatSuspension.dockY(this.screenHeight, this.dockRatio) })
      .priorityGesture(PanGesture({ direction: PanDirection.All, distance: 8 })
        .onActionStart((event: GestureEvent) => this.moveDock(event))
        .onActionUpdate((event: GestureEvent) => this.moveDock(event))
        .onActionEnd(() => this.snapDock())
        .onActionCancel(() => { this.draggingDock = false; }))
      .bindPopup(this.suspendedMenuOpen, { builder: this.suspendedMenu,
        placement: this.dockLeft ? Placement.RightBottom : Placement.LeftBottom,
        enableArrow: false, popupColor: this.panel(),
        onStateChange: (event) => { this.suspendedMenuOpen = event.isVisible; } })
  }

  private manualBadge(id: string): boolean {
    const view = this.selfViews[id];
    return view?.manualUnread === true && view.manualUnreadGeneration !== this.dismissedManual[id];
  }

  private async refreshMessageBadge(): Promise<void> {
    const identity = this.syncIdentity();
    const generation = ++this.badgeGeneration;
    const badges = await this.syncData.messageBadges(identity);
    if (generation !== this.badgeGeneration || identity.namespace !== this.namespace()) { return; }
    this.displayedUnread = badges.counts;
    this.dismissedManual = badges.manual;
    let count = 0;
    for (const chat of this.conversations) {
      if (this.selfViews[chat.id]?.hidden || chat.state === 'local_only') { continue; }
      count += Math.max(badges.counts[chat.id] ?? 0, this.manualBadge(chat.id) ? 1 : 0);
    }
    this.messageBadge = count;
  }
  private async acknowledgeMessageBadge(): Promise<void> {
    this.messageMenuOpen = false;
    const identity = this.syncIdentity();
    const manual: Record<string, string> = {};
    for (const id of Object.keys(this.selfViews)) {
      if (this.selfViews[id].manualUnread) { manual[id] = this.selfViews[id].manualUnreadGeneration; }
    }
    await this.syncData.acknowledgeMessageBadge(identity, manual);
    if (identity.namespace === this.namespace()) { await this.refreshMessageBadge(); }
  }
  private showMessageMenu(): void {
    if (!this.userId || this.messageMenuOpen) { return; }
    vibrator.startVibration({ type: 'time', duration: 25 }, { usage: 'touch' }).catch(() => {});
    playTabTick(getContext(this) as common.UIAbilityContext).catch(() => {});
    this.messageMenuOpen = true;
  }
  private selectHomePage(page: string): void {
    this.clearContactVerification();
    this.leaveChat();
    this.page = page;
    if (page === 'contacts') { this.refreshContactDirectory(); }
  }
  @Builder private messageMenu() {
    Button(this.mobile('allRead')).type(ButtonType.Normal).height(48).borderRadius(12)
      .fontColor(this.foreground()).backgroundColor(this.panel())
      .onClick(() => this.acknowledgeMessageBadge().catch(() => {}))
  }
  @Builder private homeTabContent(page: string, count: number) {
    Stack({ alignContent: Alignment.TopEnd }) {
      Text(page === 'chats' ? this.mobile('messagesTab') : this.t(page)).height(56).width('100%').textAlign(TextAlign.Center)
        .fontColor(this.page === page ? this.accentText() : this.secondaryText())
        .fontSize(JobsIMTypeSize.Control * this.fontScale)
      if (count > 0) {
        Text(String(count)).height(20).constraintSize({ minWidth: 20 }).padding({ left: 5, right: 5 })
          .textAlign(TextAlign.Center).fontSize(12).fontWeight(FontWeight.Bold)
          .fontColor(Color.White).backgroundColor('#B42330').borderRadius(10).margin({ right: 5, top: 2 })
      }
    }.width('100%').height(56).borderRadius(12)
      .backgroundColor(this.page === page ? this.bubble() : this.surface())
  }

  build() {
    Stack() {
    Column() {
      Row({ space: 12 }) {
        if (this.page === 'chats' && !this.conversation && this.selfSupported &&
            this.conversations.some((row: Conversation) => this.canEditConversation(row))) {
          if (this.editingConversations) {
            this.action('cancel', () => this.exitConversationEdit())
          } else {
            this.action('edit', () => { this.editingConversations = true; })
          }
        }
        if (this.page === 'friends' || this.page === 'requests') { this.action('back', () => { this.page = 'contacts'; }) }
        if (this.page === 'profile' || this.page === 'profileQR') { this.action('back', () => { this.page = 'settings'; }) }
        Text(this.page === 'requests' ? this.mobile('newFriends') : this.page === 'friends' ? this.mobile('friends') : this.page === 'profileQR' ? this.mobile('myQR') :
          this.page === 'profile' ? (this.me?.displayName ?? this.username) : 'JobsIM')
          .fontSize(JobsIMTypeSize.SectionTitle * this.fontScale)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.foreground())
          .layoutWeight(1)
        if (this.page === 'chats' && this.editingConversations) {
          Button(this.s('hidden')).height(48).enabled(!this.busy && this.selectedConversations.length > 0)
            .onClick(() => this.confirmChange('edit', async () => this.hideSelectedConversations()))
        } else if (this.page === 'friends' || this.page === 'profileQR') {
          Button() {
            Path({ width: 24, height: 24,
              commands: 'M 8 2 H 2 V 8 M 16 2 H 22 V 8 M 22 16 V 22 H 16 M 8 22 H 2 V 16 M 5 12 H 19' })
              .stroke(this.accentText()).strokeWidth(2).fill(Color.Transparent)
          }.height(48).width(48).type(ButtonType.Normal)
            .backgroundColor(this.bubble()).fontColor(this.accentText()).accessibilityText(this.mobile('scan'))
            .enabled(!this.busy).onClick(() => this.run(async () => this.scanProfileCode()))
        } else if (this.page !== 'profile') { Button(this.t('connect'))
          .height(48)
          .type(ButtonType.Normal)
          .borderRadius(12)
          .fontSize(JobsIMTypeSize.Control * this.fontScale)
          .backgroundColor(this.bubble())
          .fontColor(this.foreground())
          .onClick(() => this.openConnectionForm()) }
      }
      .padding({ left: 20, right: 20, top: 8, bottom: 8 })
      .width('100%')
      .borderWidth({ bottom: this.page === 'friends' ? 0 : 1 })
      .borderColor(this.separator())
      if (this.busy && !(this.page === 'chats' && this.conversation)) { LoadingProgress().width(28).height(28).color('#287C66') }
      if (this.showsChatConnectionRetry()) {
        Button(this.mobile('chatConnectionRetry')).type(ButtonType.Normal).width('100%').constraintSize({ minHeight: 48 })
          .fontSize(JobsIMTypeSize.Control * this.fontScale).fontColor(this.accentText()).backgroundColor(this.bubble())
          .labelStyle({ maxLines: 2 })
          .enabled(!this.busy).onClick(() => this.run(async () => this.reload()))
      } else if (!this.authVisible()) {
        if (this.offline) { Text(this.t('offline')).fontSize(JobsIMTypeSize.Metadata * this.fontScale).fontColor(this.secondaryText()).padding({ left: 20, right: 20, top: 8, bottom: 8 }).width('100%').backgroundColor(this.bubble()) }
        if (this.info.length > 0) { Text(this.info).fontSize(JobsIMTypeSize.Metadata * this.fontScale).fontColor(this.foreground()).padding(8).width('100%') }
      }
      Stack() {
        if (this.page === 'chats' && this.conversation) {
          if (this.chatOffset > 0 || this.collapsingChat) {
            Scroll() { this.chats() }
              .width('100%').height('100%').align(Alignment.Top)
              .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants')
          }
          Stack() {
            ChatPattern({ dark: this.dark })
            this.conversationView()
          }.width('100%').height('100%')
            .onAreaChange((_: Area, area: Area) => {
              this.chatWidth = Number(area.width);
              this.chatHeight = Number(area.height);
            })
            .borderRadius(this.collapsingChat ? 100 : 0).clip(true)
            .scale({ x: this.collapsingChat ? 52 / Math.max(52, this.chatWidth) : 1,
              y: this.collapsingChat ? 52 / Math.max(52, this.chatHeight) : 1 })
            .translate({ x: this.collapsingChat ? ChatSuspension.dockX(this.screenWidth, this.dockLeft) + 26 - this.chatWidth / 2 : this.chatOffset,
              y: this.collapsingChat ? ChatSuspension.dockY(this.screenHeight, this.dockRatio) + 26 - this.chatHeight / 2 - 24 : 0 })
            .gesture(PanGesture({ direction: PanDirection.Right, distance: 12 })
              .onActionStart((event: GestureEvent) => this.beginChatDrag(event))
              .onActionUpdate((event: GestureEvent) => this.dragChat(event))
              .onActionEnd((event: GestureEvent) => this.endChatDrag(event))
              .onActionCancel(() => { if (!this.collapsingChat) { this.resetChatDrag(); } }))
        } else {
        Scroll() { Column() {
        if (this.page === 'connect') { this.connectionForm() }
        else if (this.page === 'settings') { this.settings() }
        else if (this.page === 'exports') { this.exportsPage() }
        else if (this.page === 'password') { this.passwordPage() }
        else if (this.page === 'deletion') { this.deletionPage() }
        else if (this.page === 'groupTools') { this.groupToolsPage() }
        else if (this.page === 'migration') { this.migrationPage() }
        else if(this.page==='receipts'){this.receiptPage()}
        else if (this.authVisible()) { this.authentication() }
        else if (this.page === 'sessions') { this.sessionsView() }
        else if (this.page === 'reports') { this.reportsView() }
        else if (this.page === 'profile') { this.ownProfileView() }
        else if (this.page === 'profileQR') { this.ownProfileCodeView() }
        else if (this.page === 'group') { this.groupView() }
        else if (this.page === 'lookup') { this.lookupView() }
        else if (this.page === 'forward') { this.forwardView() }
        else if (this.page === 'mentions') { this.mentionsView() }
        else if (this.page === 'announcement') { this.announcementView() }
        else if (this.page === 'self') { this.selfPage() }
        else if (this.page === 'contacts') { this.contacts() }
        else if (this.page === 'groupConversations') { this.groupConversations() }
        else if (this.page === 'requests') { this.requestInbox() }
        else if (this.page === 'friendVerification' || this.page === 'friendReview') { this.contactVerification() }
        else if (this.page === 'friends') { this.addFriendsView() }
        else if (this.page === 'new') { this.createForm() }
        else { this.chats() }
        }.width('100%') }.height('100%').width('100%').align(Alignment.Top)
          .scrollBar(this.page === 'settings' ? BarState.Off : BarState.Auto)
          .enableScrollInteraction(!this.verificationDragging)
        }
      }.layoutWeight(1).width('100%')
      if (!this.addAccountFamily) {
      Row({ space: 4 }) {
        ForEach(['contacts', 'chats', 'settings'], (page: string) => {
          if (page === 'chats') {
            Button() { this.homeTabContent(page, this.messageBadge) }.type(ButtonType.Normal)
              .padding(0).height(56).layoutWeight(1).backgroundColor(this.surface())
              .accessibilityText(this.mobile('messagesTab') + ' ' + this.messageBadge)
              .onClick(() => { if (!this.messageMenuOpen) { this.selectHomePage(page); } })
              .gesture(LongPressGesture({ repeat: false, duration: 450 }).onAction(() => this.showMessageMenu()))
              .bindPopup(this.messageMenuOpen, { builder: this.messageMenu, placement: Placement.Top, enableArrow: true,
                onStateChange: (event) => { this.messageMenuOpen = event.isVisible; } })
          } else {
            Button() { this.homeTabContent(page, page === 'contacts' ? this.pendingApplicantCount() : 0) }
              .type(ButtonType.Normal).padding(0).height(56).layoutWeight(1).backgroundColor(this.surface())
              .accessibilityText(this.t(page) + (page === 'contacts' && this.pendingApplicantCount() > 0 ? ' ' + this.pendingApplicantCount() : ''))
              .onClick(() => this.selectHomePage(page))
          }
        })
      }
      .width('100%')
      .padding({ top: 6, left: 12, right: 12 })
      .borderWidth({ top: 1 })
      .borderColor(this.separator())
      }
    }.height('100%').width('100%').backgroundColor(this.surface()).padding({ top: 24, bottom: 16 })
    if (this.suspendedChats.length > 0 && this.token && !this.localEntries && !this.addAccountFamily &&
        !this.syncRestricted && !this.authVisible() && !this.videoCall && !this.recallTarget &&
        !this.deletionPaused() && !this.passwordPaused()) { this.suspendedButton() }
    if (this.identityLayer) { this.identityOverlay() }
    if (this.recallTarget) { this.recallConfirmation() }
    if (this.videoCall) {
      VideoCall({ bridge: this.videoCall, titleText: this.mobile('videoCallTitle'), closeText: this.t('back'), errorText: this.t('featureUnavailable') })
    }
    }.width('100%').height('100%')
      .onAreaChange((_: Area, area: Area) => {
        this.screenWidth = Number(area.width);
        this.screenHeight = Number(area.height);
      })
  }
}
