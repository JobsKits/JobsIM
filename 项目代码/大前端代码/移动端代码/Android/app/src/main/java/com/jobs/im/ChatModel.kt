package com.jobs.im

import android.app.Application
import android.content.Context
import android.net.Uri
import android.os.SystemClock
import androidx.compose.runtime.*
import androidx.compose.runtime.snapshots.Snapshot
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import java.io.File
import java.math.BigInteger
import java.time.Instant
import java.util.UUID
import kotlin.random.Random
import kotlinx.coroutines.*
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import org.json.JSONArray
import org.json.JSONObject

internal object MobileSettings {
    val themes = listOf("system", "light", "dark")

    fun language(value: String?) = value?.takeIf { it in Strings.languages } ?: "zh-Hans"

    fun theme(value: String?) = value?.takeIf { it in themes } ?: "system"

    fun isDark(theme: String, systemDark: Boolean) = when (theme) {
        "dark" -> true
        "light" -> false
        else -> systemDark
    }
}

internal data class SavedAccount(
    val binding: SessionBinding,
    val userId: String,
    val username: String,
    val visible: Boolean = true,
)

class ChatModel(app: Application, private val makeApi: (String, String, ByteArray?) -> Api) :
    AndroidViewModel(app) {
    constructor(app: Application) : this(app, { base, token, ca -> Api(base, token, ca) })

    val preferences = app.getSharedPreferences("JobsIM.settings", 0)
    var language by mutableStateOf(MobileSettings.language(preferences.getString("language", null)))
    var theme by mutableStateOf(MobileSettings.theme(preferences.getString("theme", null)))
    var font by mutableFloatStateOf(preferences.getFloat("font", 1f))
    var url by mutableStateOf(preferences.getString("url", "https://localhost:9443")!!)
    var deployment by mutableStateOf(preferences.getString("deployment", "")!!)
    var restoreEpoch by mutableStateOf(preferences.getString("restoreEpoch", "1")!!)
    var profile by mutableStateOf(preferences.getString("profile", UUID.randomUUID().toString())!!)
    var token by mutableStateOf("")
    var userId by mutableStateOf("")
    var username by mutableStateOf("")
    var me by mutableStateOf<Person?>(null)
    var offline by mutableStateOf(false)
    private var connectionFailure by mutableStateOf(false)
    val chatConnectionFailed get() = offline && connectionFailure
    var busy by mutableStateOf(false)
    internal var errorKey by mutableStateOf("")
    val error: String
        get() = when (val key = errorKey) {
            "" -> ""
            "E2EE_PENDING" -> chatLabel(language, "pending")
            "E2EE_REVOKED" -> chatLabel(language, "revoked")
            "E2EE_CHANGED", "E2EE_ROSTER_CHANGED" -> chatLabel(language, "changed")
            "E2EE_REQUIRED" -> chatLabel(language, "failure")
            "E2EE_MISSING", "E2EE_KEYS_MISSING" -> chatLabel(language, "missing")
            "E2EE_FILE_LIMIT" -> chatLabel(language, "file")
            "E2EE_TEXT_LIMIT" -> chatLabel(language, "text")
            "avatarVideoLimit", "avatarFormat" -> MobileChatText.text(language, key)
            "savedAccountUnavailable" -> MobileProfileText.text(language, key)
            else -> Strings.text(language, key)
        }
    var errorCode by mutableStateOf("")
    internal var infoKey by mutableStateOf("")
    val info: String
        get() = when (val key = infoKey) {
            "" -> ""
            "voiceUploadSaved" -> VoiceUploadText.text(language, "saved")
            else -> Strings.text(language, key)
        }
    private var authenticationMessageKey by mutableStateOf("")
    private var authenticationNoticeKey by mutableStateOf("")
    val authenticationMessage: String
        get() = when (val key = authenticationMessageKey) {
            "" -> ""
            "accountAlreadyActive" -> MobileProfileText.text(language, key)
            "captchaError" -> ContactSecurityText.text(language, key)
            else -> Strings.text(language, key)
        }
    val authenticationNotice: String
        get() = if (authenticationNoticeKey.isBlank()) "" else Strings.text(language, authenticationNoticeKey)
    private var addAccountProfile by mutableStateOf<String?>(null)
    val addingAccount get() = addAccountProfile != null && userId.isNotBlank() && token.isNotBlank()
    private var accountRecords by mutableStateOf(loadSavedAccounts())
    internal val savedAccounts get() = accountRecords.filter { it.visible && it.binding == sessionBinding().copy(profile = it.binding.profile) }
    var selected by mutableStateOf<Conversation?>(null)
    private var parkedIds by mutableStateOf(emptyList<String>())
    internal val parkedChats: List<Conversation>
        get() = if (parkedIds.isEmpty()) emptyList() else
            ChatParkingRules.available(parkedIds, conversations.filter { selfState.views[it.id]?.opt("hidden") != true })
    var reply by mutableStateOf<MessageRow?>(null)
    var draft by mutableStateOf("")
    var draftReady by mutableStateOf(false)
        private set

    var draftMentionIds by mutableStateOf<List<String>>(emptyList())
        private set

    var draftMentionAll by mutableStateOf(false)
        private set

    private var pendingAvatar by mutableStateOf<LocalOperation?>(null)
    val avatarPending get() = pendingAvatar != null
    internal val pendingAvatarForCancellation get() = pendingAvatar?.takeUnless { JSONObject(it.payload).optBoolean("cancelRequested") }?.requestId
    internal var avatarUpload by mutableStateOf<Job?>(null)
        private set
    private var explicitlyCancelledAvatar: Job? = null

    var pendingReport by mutableStateOf<LocalOperation?>(null)
    var alertsEnabled by mutableStateOf(preferences.getBoolean("alerts", false))

    fun setAlerts(value: Boolean) {
        alertsEnabled = value
        preferences.edit().putBoolean("alerts", value).apply()
    }

    var foreground by mutableStateOf(true)
    var recoveryCodes by mutableStateOf<List<String>>(emptyList())
    var caBytes: ByteArray? =
        preferences.getString("ca", null)?.let {
            android.util.Base64.decode(it, android.util.Base64.DEFAULT)
        }
    val conversations = mutableStateListOf<Conversation>()
    private var contactGroupDirectory by mutableStateOf<List<Conversation>?>(null)
    private var contactGroupRead = 0L
    val contactGroups: List<Conversation>
        get() = (contactGroupDirectory ?: conversations).filter { chat ->
            val view = selfState.views[chat.id]
            chat.kind == "group" && view?.opt("hidden") != true && view?.opt("archived") != true
        }
    val people = mutableStateListOf<Person>()
    val contacts = mutableStateListOf<Person>()
    private var contactStars by mutableStateOf<Pair<String, Set<String>>?>(null)
    private fun contactStarsKey(scope: String) = "contactStars:" + Isolation.digest(scope)

    internal val starredContacts: List<Person>
        get() {
            val scope = namespace
            val stored = contactStars?.takeIf { it.first == scope }?.second
                ?: preferences.getStringSet(contactStarsKey(scope), emptySet()).orEmpty()
            return contacts.filter { it.id in stored && it.id != userId }
        }

    internal fun setContactStar(id: String, value: Boolean, expectedScope: String) {
        val scope = namespace
        if (scope != expectedScope || userId.isBlank() || id == userId || contacts.none { it.id == id }) return
        val old = preferences.getStringSet(contactStarsKey(scope), emptySet()).orEmpty()
        val updated = if (value) old + id else old - id
        preferences.edit().putStringSet(contactStarsKey(scope), updated).apply()
        contactStars = scope to updated
    }
    val contactPresence = mutableStateMapOf<String, Boolean>()
    private val presenceUpdates = Mutex()
    private var presencePoll: Job? = null
    private var presenceOwner = ""
    private var presenceTargets = emptyList<String>()
    val requests = mutableStateListOf<ContactRequest>()
    val pendingRequesterCount: Int
        get() = requests.map { it.requesterId }.distinct().size
    val members = mutableStateListOf<Person>()
    var membersNext by mutableStateOf(""); private set
    val devices = mutableStateListOf<DeviceSession>()
    val reports = mutableStateListOf<ReportRecord>()
    val messages = mutableStateListOf<MessageRow>()
    val unread = mutableStateMapOf<String, Int>()
    val features = mutableStateMapOf<String, Boolean>()
    val profiles = mutableStateMapOf<String, Person>()
    val relationships = mutableStateMapOf<String, Relationship>()
    private val liveDb = ChatDatabase.open(app, false)
    private val syncStore = SyncStore(liveDb)
    private val syncEngine = NativeSyncEngine(liveDb)
    val selfState = SelfStateModel(liveDb, { syncIdentity() }, { api() }) { font = it }
    val personalExports = PersonalExportModel(app, viewModelScope, liveDb, { syncIdentity() }, { api() })
    var selfObservationRevision by mutableLongStateOf(0)
        private set
    var showArchived by mutableStateOf(false)
    var showHidden by mutableStateOf(false)
    private var syncReady = false
    private var visibilityEpoch = 0L
    private var syncLifecycle = 0L
    private val vault = TokenVault(app)
    private val chatVault = TokenVault(app, "JobsIM.E2EE.v1")
    private var encryption: EncryptedChat? = null
    private var enrolled = false
    internal var chatInspection by mutableStateOf<ChatInspection?>(null)
        private set
    private data class OpenText(val wire: String, val sender: String, val conversation: String, val mid: String,
        val text: String, val filename: String?)
    private val opened = mutableStateMapOf<String, OpenText>()
    private fun encryptedChat(): EncryptedChat {
        require(deployment.isNotBlank() && userId.isNotBlank()) { "E2EE_REQUIRED" }
        return encryption ?: EncryptedChat(chatVault, deployment, userId).also { encryption = it }
    }

    private suspend fun enrollChat(stamp: Int) {
        if (enrolled || userId.isBlank() || features["e2ee_jim1"] != true) return
        try {
            val status = encryptedChat().enroll(api()).status
            requireCurrent(stamp)
            enrolled = status == "active"
            if (!enrolled) errorKey = "E2EE_" + status.uppercase()
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            requireCurrent(stamp)
            errorKey = "E2EE_REQUIRED"
        }
    }

    internal fun inspectChat(target: ChatDevice? = null, action: String = "", verified: ChatRoster? = null) = job {
        val stamp = generation
        val current = selected
        chatInspection = null
        verifyEpoch()
        requireCurrent(stamp)
        require(features["e2ee_jim1"] == true) { "E2EE_REQUIRED" }
        val chat = encryptedChat()
        val transport = api()
        if (target != null) chat.authorize(transport, target, action)
        if (verified != null) {
            chat.confirm(transport, checkNotNull(current), verified)
            infoKey = "saved"
        }
        val preview = chat.inspect(transport, current)
        requireCurrent(stamp)
        if (current?.id != selected?.id) return@job
        chatInspection = preview
        enrolled = preview.local.status == "active"
        if (current != null) refreshVisible(current, namespace, stamp)
    }

    private fun decrypted(row: MessageRow): OpenText? =
        opened[row.key]?.takeIf {
            row.namespace == namespace && !row.retracted && !row.contentUnavailable && !row.forwardUnavailable &&
                it.wire == row.text && it.sender == row.senderId && it.conversation == row.conversationId &&
                it.mid == row.clientMsgId && row.type == "text" && !row.forwarded && row.attachmentId.isEmpty()
        }

    internal fun displayText(row: MessageRow): String {
        if (row.retracted || row.contentUnavailable || row.forwardUnavailable || row.namespace != namespace) return ""
        if (row.text.startsWith("JIM1.")) return decrypted(row)?.text ?: chatLabel(language, "locked")
        return chatLabel(language, "legacy") + "\n" + row.text
    }

    internal fun chatFilename(row: MessageRow) = decrypted(row)?.filename

    internal fun saveEncryptedFile(row: MessageRow, uri: Uri) = job {
        val stamp = generation
        require(chatFilename(row) != null && liveDb.messages().one(namespace, row.id) == row)
        requireCurrent(stamp)
        val file = checkNotNull(encryptedChat().open(api(), row).file)
        requireCurrent(stamp)
        require(chatFilename(row) == file.name && selected?.id == row.conversationId)
        withContext(Dispatchers.IO) {
            getApplication<Application>().contentResolver.openOutputStream(uri)?.use { it.write(file.bytes) }
                ?: error("OUTPUT_UNAVAILABLE")
        }
        requireCurrent(stamp)
        infoKey = "saved"
    }

    private suspend fun openRows(rows: List<MessageRow>) {
        val stamp = generation
        val ns = namespace
        val lifecycle = syncLifecycle
        val transport = api()
        for (row in rows) {
            if (row.namespace != ns || row.retracted || row.contentUnavailable || row.forwardUnavailable) {
                opened.remove(row.key)
                continue
            }
            if (!row.text.startsWith("JIM1.") || decrypted(row) != null) continue
            try {
                val result = encryptedChat().open(transport, row)
                requireCurrent(stamp)
                if (ns != namespace || lifecycle != syncLifecycle) return
                opened[row.key] = OpenText(row.text, row.senderId, row.conversationId, row.clientMsgId, result.text, result.file?.name)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                requireCurrent(stamp)
                // An unknown or invalid row remains locked. Never render the wire as a fallback.
            }
        }
    }

    private suspend fun localSearch(query: String, filter: String): List<MessageRow> {
        val stamp = generation
        val ns = namespace
        val lifecycle = syncLifecycle
        val conversationsInView = conversations.map { it.id }.toSet()
        val rows = liveDb.messages().all(ns).filter {
            it.conversationId in conversationsInView && (filter.isEmpty() || filter == it.conversationId) &&
                it.state == "received" && !it.forwarded && !it.contentUnavailable && !it.retracted && !it.forwardUnavailable
        }
        requireCurrent(stamp)
        openRows(rows)
        requireCurrent(stamp)
        if (lifecycle != syncLifecycle || ns != namespace) return emptyList()
        return rows.filter {
            val value = if (it.text.startsWith("JIM1.")) decrypted(it)?.text else it.text
            value?.contains(query, ignoreCase = true) == true
        }.sortedByDescending { it.createdAt }
    }

    private val notifications = LocalAlerts(app)
    private var authDigest = ""
    private var authRequestId = ""
    private val sessionMarkers = NonSecretSessionState(app)
    var pendingAuthentication by mutableStateOf<InitialAuthIntent?>(null)
        private set
    var verificationRequired by mutableStateOf(false)
        private set
    var linkedAuthenticationRequired by mutableStateOf(false)
        private set
    private var nativeDevice = ""
    private var nativeSource = ""
    private var generation = 0
    private val chatAlbumUploads = ChatAlbumUploadQueue(
        app, viewModelScope, ::mayUploadChatAlbum, ::api, ::enqueueChatAlbum,
        { owner, id -> liveDb.messages().one(owner.owner.namespace, id) },
        { errorKey = "failure" },
    )
    internal val chatAlbumVideos get() = chatAlbumOwner()?.let(chatAlbumUploads::visible).orEmpty()
    internal val canSelectAlbumVideo get() = chatAlbumOwner() != null

    private val chatVoiceDurations = ChatVoiceDurations()
    private val voiceUploadQueue = VoiceUploadQueue(app)
    private var voiceUploadWork: Job? = null
    val voiceUploadEntries = mutableStateListOf<VoiceUploadEntry>()
    var voiceUploadProblem by mutableStateOf("")
        private set
    private fun sessionBinding() = SessionBinding(profile, url, deployment, restoreEpoch)
    private fun ownerTag(): String = "$generation|$profile|$url|$deployment|$restoreEpoch|${passwordChanges.blocked(sessions.session?.familyId.orEmpty())}|${ownDeletions.blocked(sessions.session?.familyId.orEmpty())}"
    private var sessions: SessionCoordinator = newSessionCoordinator()
    private fun newSessionCoordinator() = SessionCoordinator(
        vault, sessionMarkers, { liveDb.messages() },
        { binding, credential -> makeApi(binding.origin, credential, caBytes?.copyOf()) },
        { ownerTag() },
    )
    val passwordChanges: OwnPasswordModel = OwnPasswordModel(liveDb, viewModelScope,
        { PasswordEnvironment(profile, url, deployment, restoreEpoch, "$generation|$profile|$url|$deployment|$restoreEpoch") },
        { sessions.session?.let { PasswordOwner(it.userId, it.username, it.deviceId, it.familyId, namespace, it.token) } },
        { credential -> makeApi(url, credential, caBytes?.copyOf()) },
        { original ->
            val active = sessions.session
            if (active != null && active.familyId == original.family && active.deviceId == original.device && active.userId == original.user) {
                try { sessions.clearKnown(active) }
                finally { clearIdentity(); loadAuthenticationState() }
            }
        }, { api().request("/auth/context"); Unit }, { passwordChangeMinimum })
    val ownDeletions: OwnDeletionModel = OwnDeletionModel(liveDb, viewModelScope,
        { PasswordEnvironment(profile, url, deployment, restoreEpoch, "$generation|$profile|$url|$deployment|$restoreEpoch") },
        { sessions.session?.let { PasswordOwner(it.userId, it.username, it.deviceId, it.familyId, namespace, it.token) } },
        { credential -> makeApi(url, credential, caBytes?.copyOf()) },
        { original ->
            if (original.state == "completed") OwnDeletionCleanup.erase(getApplication(), liveDb, original)
            val active = sessions.session
            if (active != null && active.familyId == original.meta.family && active.deviceId == original.meta.device && active.userId == original.meta.user) {
                try { sessions.clearKnown(active) }
                finally { clearIdentity(); loadAuthenticationState() }
            }
        }, { api().request("/auth/context"); Unit })
    val groupTools: GroupTools = GroupTools(liveDb, viewModelScope,
        { GroupEnvironment(profile, deployment, userId, restoreEpoch, namespace, ownerTag(), sessions.session?.familyId.orEmpty()) }, { api() }, { reload() })
    var migrationsVisible by mutableStateOf(false)
    var migrationReadRevision by mutableLongStateOf(0L)
        private set
    suspend fun migrationService(visible:()->Boolean):MigrationService {
        migrationsVisible=true
        withTimeout(30000){while(polling||busy){delay(25)}}
        val native=sessions.session?:error("MIGRATION_NATIVE_SESSION_REQUIRED")
        val tag=ownerTag();val ns=namespace;val family=native.familyId;val readRevision=migrationReadRevision
        require(foreground&&visible()&&syncReady)
        val control=liveDb.syncRecords().one("$ns|sync-control")?.let{JSONObject(it.payload)}?:error("MIGRATION_STORE_NOT_READY")
        val identity=MigrationIdentity(profile,deployment,userId,native.deviceId,family,restoreEpoch,ns,control.getString("storeGeneration"),control.getString("guardGeneration"))
        val current={visible()&&migrationsVisible&&foreground&&ownerTag()==tag&&namespace==ns&&sessions.session?.familyId==family&&migrationReadRevision==readRevision}
        val store=MigrationStore(getApplication(),liveDb);store.binding(identity,current)
        return MigrationService(store,identity,{api()},current,ReceiptStore(getApplication(),liveDb,identity,current))
    }
    suspend fun receiptService(visible:()->Boolean):ReceiptService {
        val capture=migrationService(visible);val i=capture.identity;capture.clear();val tag=ownerTag()
        return ReceiptService(getApplication(),liveDb,i,{api()}){visible()&&migrationsVisible&&foreground&&ownerTag()==tag&&namespace==i.namespace&&sessions.session?.familyId==i.family}
    }
    var receiptAutoEnabled by mutableStateOf(false)
        private set
    private var receiptAutoIdentity:MigrationIdentity?=null
    private val receiptAutomatic=ReceiptCoordinator(viewModelScope,{receiptAutomaticCurrent()},
        {owned->backgroundReceiptService(owned)},
        {after,limit->val i=receiptAutoIdentity?:error("RECEIPT_NOT_ENABLED");liveDb.messages().receiptCandidates(i.namespace,after,limit).map{ReceiptCandidate(it.id,it.contentVersion)}})
    private fun receiptAutomaticCurrent():Boolean {
        val i=receiptAutoIdentity?:return false
        return receiptAutoEnabled&&foreground&&!migrationsVisible&&namespace==i.namespace&&profile==i.profile&&deployment==i.deployment&&restoreEpoch==i.epoch&&sessions.session?.familyId==i.family&&sessions.session?.deviceId==i.device&&!passwordChanges.blocked(i.family)&&!ownDeletions.blocked(i.family)
    }
    fun receiptAutomaticFor(i:MigrationIdentity?):Boolean=receiptAutoEnabled&&i!=null&&receiptAutoIdentity?.let{MigrationStore.samePrincipal(it,i)}==true
    fun setReceiptAutomatic(enabled:Boolean,i:MigrationIdentity){
        if(!enabled){receiptAutoEnabled=false;receiptAutoIdentity=null;receiptAutomatic.stop();return}
        require(foreground&&namespace==i.namespace&&sessions.session?.familyId==i.family&&sessions.session?.deviceId==i.device)
        receiptAutomatic.stop();receiptAutoIdentity=i;receiptAutoEnabled=true
    }
    private suspend fun backgroundReceiptService(owned:()->Boolean):ReceiptService {
        val original=receiptAutoIdentity?:error("RECEIPT_NOT_ENABLED");require(receiptAutomaticCurrent()&&owned());val tag=ownerTag()
        val c=liveDb.syncRecords().one("${original.namespace}|sync-control")?.let{JSONObject(it.payload)}?:error("RECEIPT_STORE_NOT_READY")
        require(c.opt("storeGeneration")==original.store);val i=original.copy(guard=c.getString("guardGeneration"))
        return ReceiptService(getApplication(),liveDb,i,{api()}){owned()&&receiptAutomaticCurrent()&&ownerTag()==tag&&receiptAutoIdentity?.let{MigrationStore.samePrincipal(it,i)}==true}
    }
    private var polling = false
    private var foregroundPoll: Job? = null
    private var liveSync: LiveSync? = null
    private val foregroundPull = Mutex()
    private var notifySince = System.currentTimeMillis()
    private var peopleQuery = ""
    private var draftRevision = 0L
    private val synchronization = Mutex()
    private val verifiedForwards = mutableMapOf<String, MessageRow>()
    private var projectionRevision = 0L
    private val forwardProjectionRequests = mutableMapOf<String, Long>()
    val missingForwardResults = mutableStateListOf<String>()
    var forwardSource by mutableStateOf<MessageRow?>(null)
        private set

    var forwardNeedsReselect by mutableStateOf(false)
        private set

    val discovery =
        MessageDiscovery(
            viewModelScope,
            { "$generation|$namespace|$syncLifecycle" },
            { api() },
            { namespace },
            { restoreEpoch },
            { verifyEpoch() },
            { rows -> clearDerivedForwards(rows, generation) },
            ::localSearch,
            ::openRows,
        )
    val announcement =
        AnnouncementModel(
            viewModelScope,
            { "$generation|$namespace|$syncLifecycle" },
            { api() },
            { liveDb.messages() },
            { namespace },
            { restoreEpoch },
            { userId },
            {
                verifyEpoch()
                features["role_admission"] == true
            },
        )
    var focusRequest by mutableStateOf("")
        private set

    var focusedMessage by mutableStateOf("")
        private set

    private val namespace
        get() = Isolation.namespace(profile, deployment, userId, false, restoreEpoch, nativeSource, nativeDevice)

    val storageNamespace get() = namespace

    private fun videoConversation(id: String): Boolean =
        (selected?.takeIf { it.id == id } ?: conversations.firstOrNull { it.id == id })?.let {
            it.kind == "direct" && !it.readOnly && it.sendAdmission.isNotBlank()
        } == true

    internal fun videoCallEligible(conversation: Conversation): Boolean =
        foreground && syncReady && features["video_calls"] == true &&
            syncIdentity()?.let { !passwordChanges.blocked(it.family) && !ownDeletions.blocked(it.family) } == true &&
            videoConversation(conversation.id)

    internal suspend fun incomingVideoCall(): Pair<String, Conversation>? {
        val stamp = generation
        if (!foreground || !syncReady || features["video_calls"] != true || syncIdentity() == null) return null
        val call = api().request("/calls/active").optJSONObject("call") ?: return null
        requireCurrent(stamp)
        if (call.optString("direction") != "incoming" || call.optString("state") != "ringing") return null
        val id = SyncWire.id(call.opt("id"))
        val conversation = (conversations + listOfNotNull(selected)).firstOrNull {
            it.id == call.optString("conversationId") && videoCallEligible(it)
        } ?: return null
        return id to conversation
    }

    internal fun videoCallTransport(conversation: Conversation): VideoCallTransport {
        require(videoCallEligible(conversation))
        val stamp = generation
        val tag = ownerTag()
        val transport = api()
        fun current() = generation == stamp && ownerTag() == tag && syncReady && features["video_calls"] == true &&
            videoConversation(conversation.id)
        return VideoCallTransport(url, caBytes?.copyOf(), conversation.id, language, { foreground && current() },
            request = { path, method, body ->
                check(foreground && current())
                transport.request(path, method, body).also { check(foreground && current()) }
            },
            end = { callId, action ->
                if (current()) viewModelScope.launch {
                    runCatching { transport.request("/calls/$callId/$action", "POST", JSONObject()) }
                }
            }
        )
    }

    internal var bindingOffer by mutableStateOf("")
    internal val codeCooldown = mutableStateMapOf<String, Long>()
    internal fun visitorChat() = VisitorConversation(url, caBytes?.copyOf())

    var registrationProofRevision by mutableIntStateOf(0)
        private set
    var registrationPasswordMinimum by mutableIntStateOf(15)
        private set

    internal val passwordChangeMinimum: Int
        get() = OwnPasswordRules.minimum(registrationPasswordMinimum, me?.administrator == true)

    private var contactRequests by mutableIntStateOf(0)
    internal val contactBusy get() = contactRequests > 0

    private suspend fun <T> contactOperation(action: suspend () -> T): T {
        contactRequests++
        return try { action() } finally { contactRequests-- }
    }

    internal suspend fun contactFeatures() = contactOperation {
        if (deployment.isNotBlank()) verifyEpoch()
    }

    internal suspend fun contactRequest(path: String, body: JSONObject? = null): JSONObject {
        val stamp = generation
        val tag = ownerTag()
        val guest = path.startsWith("/auth/contact/") || path == "/auth/captcha"
        val delivery = if (guest) makeApi(url, "", caBytes?.copyOf()) else api()
        val method = when {
            body == null -> "GET"
            path == "/me/profile-contact-details" -> "PUT"
            else -> "POST"
        }
        val result = contactOperation { delivery.request(path, method, body) }
        requireCurrent(stamp)
        require(ownerTag() == tag)
        return result
    }

    private fun api(): Api {
        val stamp = generation
        val ns = namespace
        return SyncGuardApi(url, sessionTransport(), { generation == stamp && namespace == ns }) {
            syncStore.projectionGuard(ns) ?: if (requiresDurableSync())
                LocalProjectionGuard("SYNC_UNREGISTERED", false) else null
        }
    }

    private fun sessionTransport(): Api {
        check(!passwordChanges.blocked(sessions.session?.familyId.orEmpty()) && !ownDeletions.blocked(sessions.session?.familyId.orEmpty())) { "ACCOUNT_SECURITY_RESULT_UNKNOWN" }
        val native = sessions.session
        return if (native != null) {
            val trustedCa = caBytes?.copyOf()
            val authenticated = SessionApi(native.binding, sessions,
                { credential -> makeApi(native.binding.origin, credential, trustedCa) },
                { failure -> showFailure(failure) }, trustedCa)
            if (features["auth_refresh"] == false) LegacyReadOnlyApi(url, authenticated, trustedCa)
                else authenticated
        } else {
            val raw = makeApi(url, token, caBytes)
            if (token.isNotBlank()) LegacyReadOnlyApi(url, raw, caBytes) else raw
        }
    }

    private fun syncIdentity(): SyncIdentity? {
        val native = sessions.session ?: return null
        if (native.userId != userId || native.deviceId != nativeDevice) return null
        return SyncIdentity(namespace, profile, deployment, userId, restoreEpoch, nativeDevice, native.familyId)
    }

    private suspend fun requiresDurableSync(): Boolean =
        features["authoritative_sync"] == true || syncIdentity()?.let { syncEngine.responsibility(it) } == true

    private fun restrictCloud() {
        opened.clear()
        chatInspection = null
        parkedIds = emptyList()
        chatVoiceDurations.clear()
        chatAlbumUploads.display(null)
        resetPresence()
        selfState.reset()
        syncReady = false
        syncLifecycle++
        clearForwardApprovals()
        clearForwardSelection()
        discovery.reset()
        announcement.reset()
        selected = null
        reply = null
        messages.clear()
        conversations.clear()
        contactGroupDirectory = null
        contactGroupRead++
        members.clear()
        contacts.clear()
        people.clear()
        requests.clear()
        profiles.clear()
        relationships.clear()
        unread.clear()
        focusRequest = ""
        focusedMessage = ""
        notifications.clear()
    }

    private fun loadAuthenticationState(target: String = addAccountProfile ?: profile) {
        pendingAuthentication = sessionMarkers.intent(target)
        verificationRequired = sessionMarkers.unknownFamily(target).isNotBlank()
        linkedAuthenticationRequired = verificationRequired || pendingAuthentication != null
    }

    private fun loadSavedAccounts(): List<SavedAccount> {
        val entries = runCatching { JSONArray(preferences.getString("savedAccounts", "[]")) }
            .getOrElse { return emptyList() }
        return (0 until entries.length()).mapNotNull { index ->
            val entry = entries.optJSONObject(index) ?: return@mapNotNull null
            runCatching {
                SavedAccount(
                    SessionBinding(entry.getString("profile"), entry.getString("origin"),
                        entry.getString("deployment"), entry.getString("epoch")),
                    entry.getString("userId"), entry.getString("username"), entry.optBoolean("visible", true),
                )
            }.getOrNull()
        }
    }

    private fun saveAccounts(records: List<SavedAccount>) {
        val entries = records.map { entry ->
            JSONObject().put("profile", entry.binding.profile).put("origin", entry.binding.origin)
                .put("deployment", entry.binding.deployment).put("epoch", entry.binding.epoch)
                .put("userId", entry.userId).put("username", entry.username).put("visible", entry.visible)
        }
        preferences.edit().putString("profile", profile).putString("savedAccounts", JSONArray(entries).toString()).apply()
        accountRecords = records
    }

    private fun rememberAccount() {
        if (userId.isBlank() || username.isBlank()) return
        val account = SavedAccount(sessionBinding(), userId, username)
        val records = listOf(account) + accountRecords.filterNot {
            it.binding == account.binding || it.userId == userId &&
                it.binding == account.binding.copy(profile = it.binding.profile)
        }
        if (records != accountRecords) saveAccounts(records)
    }

    private fun addAccountKey() = "addAccountProfile.$profile"

    internal fun beginAddAccount() {
        if (busy || userId.isBlank() || token.isBlank()) return
        addAccountProfile = preferences.getString(addAccountKey(), null) ?: UUID.randomUUID().toString()
        clearAuthenticationFeedback()
        loadAuthenticationState()
    }

    internal fun returnToAccount() {
        if (busy || !addingAccount) return
        addAccountProfile = null
        clearAuthenticationFeedback()
        loadAuthenticationState()
    }

    internal fun clearAuthenticationFeedback() {
        authenticationMessageKey = ""
        authenticationNoticeKey = ""
    }

    private fun showAuthenticationFailure(error: Exception) {
        if (error is CancellationException) return
        loadAuthenticationState()
        val reason = (error as? ApiFailure)?.code ?: error.message.orEmpty()
        errorCode = if (error is SessionVerificationRequired) error.reason else reason
        authenticationMessageKey = when {
            error is SessionVerificationRequired -> "verifySession"
            reason.startsWith("MFA_") -> "otpRequired"
            reason == "INVALID_USERNAME" || reason == "INVALID_CREDENTIALS" -> "authFailed"
            reason == "CURRENT_ACCOUNT" -> "accountAlreadyActive"
            else -> "failure"
        }
    }


    private fun requireCurrent(stamp: Int) {
        if (stamp != generation) throw CancellationException("CONTEXT_CHANGED")
    }

    private fun showFailure(e: Exception) {
        if (e is CancellationException) return
        connectionFailure = e is java.net.SocketException || e is java.net.SocketTimeoutException ||
            e is java.net.UnknownHostException || e is javax.net.ssl.SSLException
        if (e is SessionVerificationRequired) {
            clearIdentity()
            loadAuthenticationState()
            verificationRequired = true
            errorCode = e.reason
            errorKey = "verifySession"
            return
        }
        offline = e is java.io.IOException || e is org.json.JSONException
        errorCode = if (e is ApiFailure) e.code else e.message.orEmpty()
        val label =
            when {
                errorCode.startsWith("MFA_") -> "otpRequired"
                errorCode == "INVALID_CREDENTIALS" -> "authFailed"
                errorCode.startsWith("SYNC_") -> "cloudUnavailable"
                e is ApiFailure && e.status == 401 -> "sessionExpired"
                errorCode in
                    listOf(
                        "SEND_ADMISSION_CHANGED",
                        "QUALIFICATION_CHANGED",
                        "MENTION_FORBIDDEN",
                        "MENTION_ALL_FORBIDDEN",
                        "MENTION_MEMBER_REQUIRED",
                    ) -> "cloudUnavailable"
                e is ApiFailure && e.status == 403 -> "cloudUnavailable"
                e is ApiFailure && e.status == 413 -> "attachmentLimit"
                errorCode == "CONTACT_DRAFT_PENDING" -> "contactQueuedDraft"
                else -> "failure"
            }
        errorKey = when (errorCode) {
            "AVATAR_VIDEO_LIMIT" -> "avatarVideoLimit"
            "AVATAR_FORMAT", "INVALID_AVATAR_VIDEO" -> "avatarFormat"
            "ATTACHMENT_LIMIT", "AVATAR_UPLOAD_LIMIT" -> "attachmentLimit"
            else -> if (errorCode.startsWith("E2EE_")) errorCode.takeIf { it in setOf(
                "E2EE_PENDING", "E2EE_REVOKED", "E2EE_CHANGED", "E2EE_ROSTER_CHANGED", "E2EE_MISSING",
                "E2EE_KEYS_MISSING", "E2EE_FILE_LIMIT", "E2EE_TEXT_LIMIT"
            ) } ?: "E2EE_REQUIRED" else label
        }
        if (e is ApiFailure && e.status == 401 && token.isNotBlank() && sessions.session == null) {
            val binding = sessionBinding()
            val original = token
            clearIdentity()
            viewModelScope.launch { sessions.clearLegacy(binding, original) }
        }
    }

    private fun job(onFailure: (Exception) -> Unit = ::showFailure, block: suspend () -> Unit): Job {
        if (busy) return viewModelScope.launch {}
        busy = true
        errorKey = ""
        return viewModelScope.launch {
            try {
                block()
                offline = false
                connectionFailure = false
            } catch (e: Exception) {
                onFailure(e)
            } finally {
                busy = false
            }
        }
    }

    init {
        viewModelScope.launch {
            kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
                val cache = getApplication<Application>().cacheDir
                cache.listFiles { _, name -> name.startsWith("contact-verification-") }?.forEach(File::delete)
                File(cache, "Attachments").listFiles { _, name -> name.startsWith("contact-draft-") }?.forEach(File::delete)
            }
            runCatching { drainGlobalCleanup() }.onFailure { if (it is Exception) showFailure(it) }
            loadAuthenticationState()
            if (deployment.isNotBlank())
                runCatching { restoreSession() }.onFailure { if (it is Exception) showFailure(it) }
            startForegroundPolling(immediately = false)
        }
    }

    private fun startForegroundPolling(immediately: Boolean = true) {
        if (!foreground || foregroundPoll?.isActive == true) return
        foregroundPoll = viewModelScope.launch {
            var nextPoll = SystemClock.elapsedRealtime() + if (immediately) 0 else 3000
            var retryAt = 0L
            var failedUpgrades = 0
            var socketOwner: NativeSession? = null
            try {
                while (isActive) {
                    val now = SystemClock.elapsedRealtime()
                    val owner = sessions.session?.takeIf {
                        syncReady && features["authoritative_sync"] == true &&
                            it.binding == sessionBinding() && it.userId == userId &&
                            !passwordChanges.blocked(it.familyId) && !ownDeletions.blocked(it.familyId)
                    }
                    if (socketOwner !== owner) {
                        stopLiveSync()
                        socketOwner = owner
                        retryAt = 0
                        failedUpgrades = 0
                    }
                    if (liveSync?.ended == true) {
                        stopLiveSync()
                        nextPoll = minOf(nextPoll, now)
                        val cap = minOf(30_000L, 1000L shl failedUpgrades.coerceAtMost(5))
                        retryAt = now + Random.nextLong(500L, cap + 1)
                        failedUpgrades++
                    }
                    if (owner != null && liveSync == null && now >= retryAt) {
                        liveSync = runCatching {
                            val socket = LiveSync(owner.binding.origin, caBytes?.copyOf())
                            try {
                                socket.open(owner.token)
                                socket
                            } catch (error: Exception) {
                                socket.close()
                                throw error
                            }
                        }.getOrNull()
                        if (liveSync == null) retryAt = now + 30_000
                    }
                    if (now >= nextPoll) {
                        val ran = pollForegroundSession()
                        val interval = when {
                            !ran && busy -> 500L
                            liveSync?.connected == true -> 30_000L
                            else -> 3000L
                        }
                        nextPoll = SystemClock.elapsedRealtime() + interval
                    }
                    val wait = (nextPoll - SystemClock.elapsedRealtime()).coerceIn(1L, 1000L)
                    val live = liveSync
                    if (live == null) {
                        delay(wait)
                    } else if (live.awaitWake(wait) && live === liveSync && sessions.session === owner) {
                        failedUpgrades = 0
                        nextPoll = 0
                    }
                }
            } finally {
                if (foregroundPoll === coroutineContext[Job]) stopLiveSync()
            }
        }
    }

    private fun stopLiveSync() {
        liveSync?.close()
        liveSync = null
    }

    private suspend fun pollForegroundSession() = foregroundPull.withLock {
        val family = sessions.session?.familyId.orEmpty()
        if (!foreground || busy || polling || migrationsVisible || token.isBlank() ||
            passwordChanges.blocked(family) || ownDeletions.blocked(family)
        ) return@withLock false

        polling = true
        val stamp = generation
        try {
            reload()
            if (stamp == generation && foreground) {
                if (connectionFailure) {
                    errorKey = ""
                    errorCode = ""
                }
                offline = false
                connectionFailure = false
            }
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            if (stamp == generation && foreground) showFailure(e)
        } finally {
            polling = false
        }
        true
    }

    private fun clearIdentity(forgetSession: Boolean = true) {
        encryption = null
        opened.clear()
        enrolled = false
        chatInspection = null
        bindingOffer = ""
        parkedIds = emptyList()
        chatVoiceDurations.clear()
        chatAlbumUploads.display(null)
        stopLiveSync()
        avatarUpload?.cancel()
        resetPresence()
        receiptAutomatic.stop();receiptAutoEnabled=false;receiptAutoIdentity=null
        voiceUploadWork?.cancel()
        voiceUploadEntries.clear()
        voiceUploadProblem = ""
        val oldVoiceProfile = profile
        val oldVoiceDeployment = deployment
        val oldVoiceUser = userId
        if (oldVoiceUser.isNotBlank() && oldVoiceDeployment.isNotBlank()) viewModelScope.launch {
            try { voiceUploadQueue.freezeAccount(oldVoiceProfile, oldVoiceDeployment, oldVoiceUser) }
            catch (_: Exception) { voiceUploadProblem = "VOICE_QUEUE_RECOVERY_REQUIRED" }
        }
        personalExports.reset()
        selfState.reset()
        font = preferences.getFloat("font", 1f)
        showArchived = false; showHidden = false
        syncReady = false
        syncLifecycle++
        if (forgetSession) sessions.forgetMemory()
        nativeDevice = ""
        nativeSource = ""
        clearForwardSelection()
        clearForwardApprovals()
        forwardProjectionRequests.clear()
        missingForwardResults.clear()
        discovery.reset()
        announcement.reset()
        focusRequest = ""
        focusedMessage = ""
        notifications.clear()
        peopleQuery = ""
        notifySince = System.currentTimeMillis()
        generation++
        contactGroupDirectory = null
        contactGroupRead++
        addAccountProfile = null
        clearAuthenticationFeedback()
        infoKey = ""
        recoveryCodes = emptyList()
        token = ""
        userId = ""
        username = ""
        me = null
        selected = null
        reply = null
        draft = ""
        draftReady = false
        draftMentionIds = emptyList()
        draftMentionAll = false
        messages.clear()
        conversations.clear()
        contacts.clear()
        people.clear()
        requests.clear()
        members.clear()
        devices.clear()
        reports.clear()
        unread.clear()
        profiles.clear()
        relationships.clear()
        features.clear()
        pendingAvatar = null
        pendingReport = null
    }

    fun setting(key: String, value: String) {
        val selected = when (key) {
            "language" -> MobileSettings.language(value).also { language = it }
            "theme" -> MobileSettings.theme(value).also { theme = it }
            else -> value
        }
        preferences.edit().putString(key, selected).apply()
    }

    fun fontScale(value: Float) {
        if (selfState.enabled) {
            selfJob { selfState.setFont(when (value) { .85f -> "small"; 1.2f -> "large"; else -> "standard" }) }
            return
        }
        font = value
        preferences.edit().putFloat("font", value).apply()
    }

    fun listedConversations(): List<Conversation> = conversations.filter {
        val view = selfState.views[it.id]
        (showArchived || view?.opt("archived") != true) && (showHidden || view?.opt("hidden") != true)
    }.sortedWith(compareBy<Conversation> { selfState.views[it.id]?.takeUnless { v -> v.isNull("pinnedRank") }?.optInt("pinnedRank") ?: Int.MAX_VALUE }.thenBy { it.title })

    internal fun unreadCount(conversation: String): Int {
        val read = selfState.reads[conversation]
        return if (selfState.enabled && read?.opt("countStatus") == "exact_current_source")
            read.optString("unreadCount").toLongOrNull()?.coerceIn(0, Int.MAX_VALUE.toLong())?.toInt() ?: 0
        else unread[conversation] ?: 0
    }

    internal fun messageTabCounts(): Map<String, Int> = conversations.asSequence()
        .filter { it.kind != "self" && !it.readOnly && selfState.views[it.id]?.opt("hidden") != true }
        .associate { it.id to unreadCount(it.id) }

    internal fun tabUnreadAfterDismissal() = liveDb.messages().tabUnreadAfterDismissal(namespace, userId)

    internal fun manualUnreadGeneration(id: String): String? = selfState.views[id]
        ?.takeIf { it.opt("manualUnread") == true }?.optString("manualUnreadGeneration")

    internal fun dismissMessageTabUnread() {
        val ns = namespace
        val user = userId
        val all = messageTabCounts()
        val manual = all.keys.mapNotNull { id -> manualUnreadGeneration(id)?.let { id to it } }.toMap()
        val counts = all.filter { (id, count) -> count > 0 || id in manual }
        viewModelScope.launch { liveDb.messages().dismissMessageTabUnread(ns, counts, user, manual) }
    }

    fun unreadDescription(conversation: String): String {
        val read = selfState.reads[conversation]
        if (selfState.enabled && read?.opt("countStatus") == "exact_current_source")
            return " · " + Strings.text(language, "serverUnread") + ": " + read.getString("unreadCount")
        val count = unread[conversation] ?: 0
        return if (count > 0) " · " + (if (selfState.enabled) Strings.text(language, "localUnread") + ": " else "") + count else ""
    }

    private fun selfJob(block: suspend () -> Unit): Job {
        val stamp = generation; val ns = namespace
        return job {
            requireCurrent(stamp)
            if (ns != namespace) throw CancellationException("SELF_STATE_CONTEXT_CHANGED")
            block()
        }
    }

    fun refreshSelf(conversation: String? = selected?.id) = selfJob { selfState.refresh(conversation) }
    fun changeView(conversation: String, changes: JSONObject) = selfJob { selfState.changeView(conversation, changes) }
    fun recoverSelf(intent: SelfIntent, retry: Boolean = false) = selfJob { selfState.recover(intent, retry) }
    fun archiveRejectedSelf(intent: SelfIntent) = selfJob { selfState.archiveRejected(intent) }
    fun saveCloudDraft(clear: Boolean = false) {
        val conversation = selected ?: return
        val text = draft
        val source = reply
        selfJob { selfState.saveDraft(conversation.id, text, source, clear) }
    }

    fun loadCloudDraft(recovery: Boolean = false) = selfJob {
        val conversation = selected ?: return@selfJob
        val ns = namespace
        val stamp = generation
        val revision = draftRevision
        selfState.refresh(conversation.id)
        requireCurrent(stamp)
        if (ns != namespace || selected?.id != conversation.id || revision != draftRevision) throw SyncFailure("DRAFT_LOCAL_INPUT_CHANGED")
        val cloud = selfState.drafts[conversation.id] ?: throw SyncFailure("DRAFT_UNAVAILABLE")
        val text = if (recovery) cloud.optJSONObject("recovery")?.optString("ownedText")
            else cloud.opt("ownedText") as? String
        if (text == null) throw SyncFailure("DRAFT_UNAVAILABLE")
        var reference: MessageRow? = null
        if (!recovery && cloud.opt("replyState") == "available") cloud.optJSONObject("reply")?.let {
            val source = try { api().request("/messages/${it.getString("messageId")}") }
                catch (error: ApiFailure) { if (error.status in setOf(403, 404)) null else throw error }
            requireCurrent(stamp)
            if (source != null && source.opt("id") == it.opt("messageId") && source.opt("conversationId") == conversation.id &&
                source.opt("contentVersion") == it.opt("sourceVersion") && source.opt("deleted") != true &&
                source.opt("contentUnavailable") != true && source.opt("forwardUnavailable") != true) reference = message(source, ns, restoreEpoch)
        }
        requireCurrent(stamp)
        if (ns != namespace || selected?.id != conversation.id || revision != draftRevision) throw SyncFailure("DRAFT_LOCAL_INPUT_CHANGED")
        reply = reference
        draftMentionIds = emptyList(); draftMentionAll = false
        updateDraft(text)
    }

    fun copyIndependentDraft(conversation: String) = selfJob {
        val stamp = generation; val ns = namespace
        val text = selfState.independentDraftText(conversation) ?: throw SyncFailure("DRAFT_UNAVAILABLE")
        requireCurrent(stamp)
        if (ns != namespace) throw CancellationException("SELF_STATE_CONTEXT_CHANGED")
        val clipboard = getApplication<Application>().getSystemService(Context.CLIPBOARD_SERVICE) as android.content.ClipboardManager
        clipboard.setPrimaryClip(android.content.ClipData.newPlainText(Strings.text(language, "cloudDraft"), text))
        infoKey = "copied"
    }

    suspend fun observeVisible(conversationId: String, keys: Set<String>) {
        val conversation = selected?.takeIf { it.id == conversationId } ?: return
        if (!foreground || !syncReady || !selfState.enabled) return
        val stamp = generation
        val ns = namespace
        val ids = visibleReadIds(messages, ns, conversationId, keys)
        if (ids.isEmpty()) return
        // A visible page may disappear before the server confirms its read. Keep that request alive.
        viewModelScope.launch {
            try {
                selfState.observe(conversation, ids)
                val count = liveDb.messages().state(ns, conversationId)?.unread ?: 0
                if (generation == stamp && namespace == ns && syncReady) unread[conversationId] = count
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                if (generation == stamp && namespace == ns) showFailure(error)
            }
        }.join()
    }

    internal fun serverAddressHistory(): List<String> = runCatching {
        val history = JSONArray(preferences.getString("serverAddressHistory", "[]"))
        buildList {
            for (index in 0 until history.length()) {
                val address = history.optString(index)
                val origin = runCatching { DeploymentAddressImport.connectionDraft(address) }.getOrNull()
                if (address == origin && address !in this) add(address)
                if (size == 8) break
            }
        }
    }.getOrDefault(emptyList())

    fun connect(address: String, expected: String, ca: ByteArray?, fromAuthentication: Boolean = false,
        confirmed: () -> Unit) = job(onFailure = if (fromAuthentication) ::showAuthenticationFailure else ::showFailure) {
        if (fromAuthentication) clearAuthenticationFeedback()
        val base = DeploymentAddressImport.connectionDraft(address)
        val result = Api(base, ca = ca).request("/bootstrap")
        val identity = result.getString("deploymentId")
        require(expected.isNotBlank() && expected == identity) { "DEPLOYMENT_MISMATCH" }
        require(result.optInt("protocolVersion", 1) == 1) { "PROTOCOL_UNSUPPORTED" }
        val changed = base != url || identity != deployment || !(caBytes contentEquals ca)
        if (changed) {
            clearIdentity()
            profile = UUID.randomUUID().toString()
        }
        val next = result.optString("restoreEpoch", "1")
        require(next.matches(Regex("[1-9][0-9]*")))
        if (!changed && restoreEpoch != next) rotateEpoch(next) else restoreEpoch = next
        url = base
        deployment = identity
        registrationPasswordMinimum = OwnPasswordRules.minimum(result.opt("registrationPasswordMinimum"))
        caBytes = ca
        preferences
            .edit()
            .putString("url", base)
            .putString("serverAddressHistory", JSONArray((listOf(base) + serverAddressHistory()).distinct().take(8)).toString())
            .putString("deployment", identity)
            .putString("profile", profile)
            .putString("restoreEpoch", restoreEpoch)
            .putString(
                "ca",
                ca?.let { android.util.Base64.encodeToString(it, android.util.Base64.NO_WRAP) },
            )
            .apply()
        loadAuthenticationState()
        if (fromAuthentication) authenticationNoticeKey = "verified"
        else infoKey = "verified"
        confirmed()
    }

    private fun publishSession(session: NativeSession, coordinator: SessionCoordinator = sessions) {
        if (coordinator !== sessions) sessions.forgetMemory()
        clearIdentity(forgetSession = false)
        sessions = coordinator
        profile = session.binding.profile
        nativeDevice = session.deviceId
        nativeSource = session.sourceContextId
        token = session.token
        userId = session.userId
        username = session.username
        verificationRequired = false
        pendingAuthentication = null
        linkedAuthenticationRequired = false
        rememberAccount()
    }

    private fun publishLegacy(binding: SessionBinding, credential: String, user: JSONObject) {
        clearIdentity()
        profile = binding.profile
        token = credential
        userId = user.getString("id")
        username = user.getString("username")
        loadAuthenticationState()
        rememberAccount()
    }

    private fun validateNativeContext(context: JSONObject, active: NativeSession) {
        require(context.getString("restoreEpoch") == active.binding.epoch &&
            context.getString("familyId") == active.familyId &&
            context.getString("deviceId") == active.deviceId &&
            context.getString("sourceContextId") == active.sourceContextId &&
            context.getString("refreshGeneration") == active.refreshGeneration &&
            context.getJSONObject("user").getString("id") == active.userId)
    }

    private fun applySecurityRows(passwordRows: List<OwnPasswordIntent>, deletionRows: List<OwnDeletionIntent>) {
        passwordChanges.rows.clear()
        passwordChanges.rows.addAll(passwordRows)
        ownDeletions.rows.clear()
        ownDeletions.rows.addAll(deletionRows)
    }

    private suspend fun restoreSession() {
        passwordChanges.load()
        ownDeletions.load()
        ownDeletions.rows.filter { it.state == "completed" }.forEach { OwnDeletionCleanup.erase(getApplication(), liveDb, it) }
        val stamp = generation
        val binding = sessionBinding()
        val trustedCa = caBytes?.copyOf()
        val boot = makeApi(binding.origin, "", trustedCa).request("/bootstrap")
        requireCurrent(stamp)
        require(boot.getString("deploymentId") == binding.deployment)
        if (boot.getString("restoreEpoch") != binding.epoch) {
            rotateEpoch(boot.getString("restoreEpoch"))
            error("RESTORE_EPOCH_CHANGED")
        }
        registrationPasswordMinimum = OwnPasswordRules.minimum(boot.opt("registrationPasswordMinimum"))
        val caps = boot.optJSONObject("features")
        caps?.keys()?.forEach { features[it] = caps.optBoolean(it) }
        features["cloud_drafts"] = false
        features["forwarding"] = false
        loadAuthenticationState()
        if (features["auth_refresh"] == true) {
            val restored = sessions.restore(binding, ownerTag())
            if (restored == null) {
                if (vault.loadLegacy(profile) != null) verificationRequired = true
                return
            }
            if (ownDeletions.blocked(restored.familyId)) {
                if (ownDeletions.rows.any { it.meta.family == restored.familyId && it.state !in setOf("unknown", "pending") }) {
                    try { sessions.clearKnown(restored) } finally { clearIdentity() }
                    return
                }
                publishSession(restored); restrictCloud(); return
            }
            if (passwordChanges.blocked(restored.familyId)) {
                if (passwordChanges.rows.any { it.family == restored.familyId && it.state == "changed" }) {
                    try { sessions.clearKnown(restored) } finally { clearIdentity() }
                    return
                }
                publishSession(restored)
                restrictCloud()
                return
            }
            val context = api().request("/auth/context")
            requireCurrent(stamp)
            val active = sessions.capture()?.let { sessions.requireCurrent(it) }
                ?: error("SESSION_NOT_ACTIVE")
            validateNativeContext(context, active)
            publishSession(active)
        } else {
            val saved = vault.loadLegacy(profile) ?: return
            val transport = makeApi(url, saved, trustedCa)
            val context = transport.request("/auth/context")
            requireCurrent(stamp)
            require(context.getString("restoreEpoch") == restoreEpoch)
            publishLegacy(binding, saved, context.getJSONObject("user"))
        }
        me = person(api().request("/me"))
        reload()
    }

    fun authenticate(
        mode: String, name: String, password: String, code: String = "", otp: String = "",
        replaceUnknown: Boolean = false,
        captchaId: String = "", captchaCode: String = "",
    ) = job(onFailure = ::showAuthenticationFailure) {
        clearAuthenticationFeedback()
        require(deployment.isNotBlank()) { "VERIFY_SERVER_FIRST" }
        require(name.matches(Regex("[A-Za-z0-9_]{3,32}"))) { "INVALID_USERNAME" }
        val source = addAccountProfile?.let { addAccountKey() }
        if (source != null && mode != "recover") {
            require(!username.equals(name, ignoreCase = true)) { "CURRENT_ACCOUNT" }
        }
        verifyEpoch()
        val stamp = generation
        val tag = ownerTag()
        val target = addAccountProfile?.let { staged ->
            if (mode != "recover" && !linkedAuthenticationRequired) {
                accountRecords.firstOrNull { account ->
                    account.binding == sessionBinding().copy(profile = account.binding.profile) &&
                        account.username.equals(name, ignoreCase = true)
                }?.binding?.profile ?: staged
            } else staged
        } ?: profile
        val binding = sessionBinding().copy(profile = target)
        val coordinator = if (target == profile) sessions else newSessionCoordinator()
        val native = features["auth_refresh"] == true
        if (!native) require(sessionMarkers.intent(target) == null &&
            sessionMarkers.unknownFamily(target).isBlank() && vault.loadSession(binding) == null) {
            "AUTH_REFRESH_UNSUPPORTED"
        }
        val anonymous = makeApi(url, "", caBytes?.copyOf())
        if (mode == "recover") {
            require(sessionMarkers.intent(target) == null) { "AUTH_INTENT_PENDING" }
            anonymous.request("/auth/recover", "POST", JSONObject().put("username", name)
                .put("password", password).put("code", code)
                .put("requestId", UUID.randomUUID().toString()).put("deviceName", "JobsIM Android"))
            requireCurrent(stamp)
            authenticationNoticeKey = "login"
            return@job
        }
        require(mode in listOf("login", "register", "reauthenticate"))
        val targetPasswordRows = if (target == profile) null else passwordChanges.savedRows(target, url, deployment)
        val targetDeletionRows = if (target == profile) null else ownDeletions.savedRows(target, url, deployment)
        requireCurrent(stamp)
        if (source != null) {
            addAccountProfile = target
            preferences.edit().putString(source, target).apply()
        }
        var intent: InitialAuthIntent? = null
        if (native) {
            val original = sessionMarkers.intent(target)
            val family = sessionMarkers.unknownFamily(target)
            intent = when {
                replaceUnknown -> {
                    require(original != null || family.isNotBlank()) { "AUTH_PREVIOUS_REQUIRED" }
                    val chain = sessionMarkers.unresolvedRequestIds(target)
                    require(chain.size <= 1 || features["auth_retirement_chain"] == true) {
                        "AUTHENTICATION_CHAIN_VERIFICATION_REQUIRED"
                    }
                    require(original == null || original.username == name) { "AUTH_INTENT_CONFLICT" }
                    InitialAuthIntent(UUID.randomUUID().toString(), "reauthenticate", name,
                        family, original?.requestId.orEmpty(), previousRequestIds = chain)
                }
                original != null -> {
                    require(original.username == name) { "AUTH_INTENT_CONFLICT" }
                    require(!original.deliveryExpired) { "DELIVERY_EXPIRED" }
                    original
                }
                family.isNotBlank() -> error("AUTH_VERIFICATION_REQUIRED")
                else -> InitialAuthIntent(UUID.randomUUID().toString(), mode, name)
            }
            coordinator.prepareInitial(binding, intent, tag)
            loadAuthenticationState()
        } else {
            val digest = Isolation.digest(target + "\u0000" + mode + "\u0000" + name + "\u0000" + password + "\u0000" + otp)
            if (authDigest != digest) { authDigest = digest; authRequestId = UUID.randomUUID().toString() }
        }
        val purpose = intent?.purpose ?: mode
        // Publishing the new session clears the old identity and its feature map.
        val offerAfterSignup = purpose == "register" && ContactRules.offer(features)
        val requestId = intent?.requestId ?: authRequestId
        val payload = JSONObject().put("username", name).put("password", password)
            .put("requestId", requestId).put("deviceName", "JobsIM Android")
        if (otp.isNotBlank()) payload.put("otp", otp)
        if (purpose == "register" && captchaId.isNotEmpty()) {
            payload.put("captchaId", captchaId).put("captchaCode", captchaCode)
        }
        intent?.previousFamilyId?.takeIf { it.isNotBlank() }?.let { payload.put("previousFamilyId", it) }
        intent?.previousRequestId?.takeIf { it.isNotBlank() }?.let { payload.put("previousRequestId", it) }
        intent?.previousRequestIds?.takeIf { it.isNotEmpty() }?.let { payload.put("previousRequestIds", JSONArray(it)) }
        if (intent != null && intent.previousRequestIds.size > 1)
            require(features["auth_retirement_chain"] == true) { "AUTHENTICATION_CHAIN_VERIFICATION_REQUIRED" }
        val result = try {
            anonymous.request("/auth/$purpose", "POST", payload)
        } catch (failure: ApiFailure) {
            requireCurrent(stamp)
            if (native && failure.code == "DELIVERY_EXPIRED") sessionMarkers.expired(target)
            if (purpose == "register" && failure.code == "CAPTCHA_INVALID") {
                if (native) sessionMarkers.rejectRegistration(target, requestId) else authDigest = ""
                features["registration_captcha"] = true
                registrationProofRevision++
                loadAuthenticationState()
                authenticationMessageKey = "captchaError"
                return@job
            }
            loadAuthenticationState()
            throw failure
        }
        requireCurrent(stamp)
        if (native) {
            val delivered = NativeSession.delivery(result, binding)
            val committed = coordinator.commitInitial(delivered, requestId, tag)
            publishSession(committed, coordinator)
        } else {
            require(result.optString("restoreEpoch", restoreEpoch) == restoreEpoch)
            val saved = result.getString("token")
            coordinator.commitLegacy(binding, saved, tag)
            requireCurrent(stamp)
            publishLegacy(binding, saved, result.getJSONObject("user"))
        }
        if (targetPasswordRows != null && targetDeletionRows != null) {
            applySecurityRows(targetPasswordRows, targetDeletionRows)
        }
        if (source != null) preferences.edit().remove(source).apply()
        if (offerAfterSignup) bindingOffer = storageNamespace
        authDigest = ""
        authRequestId = ""
        try {
            me = person(api().request("/me"))
            reload()
        } catch (error: Exception) {
            showFailure(error)
        }
    }


    private suspend fun rotateEpoch(next: String) {
        sessions.invalidateEpoch(sessionBinding(), token, ownerTag())
        clearIdentity()
        restoreEpoch = next
        preferences.edit().putString("restoreEpoch", next).apply()
    }

    private suspend fun verifyEpoch() {
        if (deployment.isBlank()) return
        val stamp = generation
        val result = makeApi(url, "", caBytes?.copyOf()).request("/bootstrap")
        requireCurrent(stamp)
        require(result.getString("deploymentId") == deployment) { "DEPLOYMENT_MISMATCH" }
        val next = result.optString("restoreEpoch", "1")
        require(next.matches(Regex("[1-9][0-9]*")))
        if (next != restoreEpoch) {
            rotateEpoch(next)
            throw IllegalStateException("RESTORE_EPOCH_CHANGED")
        }
        registrationPasswordMinimum = OwnPasswordRules.minimum(result.opt("registrationPasswordMinimum"))
        val caps = result.optJSONObject("features")
        features.clear()
        caps?.keys()?.forEach { features[it] = caps.optBoolean(it) }
        features["cloud_drafts"] = false
        features["forwarding"] = false
    }

    suspend fun reload() {
        val stamp = generation
        drainGlobalCleanup()
        requireCurrent(stamp)
        verifyEpoch()
        requireCurrent(stamp)
        enrollChat(stamp)
        requireCurrent(stamp)
        if (requiresDurableSync()) {
            reloadAuthoritative(stamp)
            startPresencePolling()
            return
        }
        val transport = api()
        val array = transport.request("/conversations").optJSONArray("items") ?: JSONArray()
        val next = mutableListOf<Conversation>()
        for (i in 0 until array.length()) {
            val value = array.getJSONObject(i)
            val ids = value.optJSONArray("memberIds") ?: JSONArray()
            var title = value.optString("title")
            val kind = value.optString("kind", "direct")
            if (title.isBlank()) {
                val peers =
                    transport
                        .request("/conversations/${value.getString("id")}/members")
                        .optJSONArray("items") ?: JSONArray()
                val users = (0 until peers.length()).map { person(peers.getJSONObject(it)) }
                title =
                    users.firstOrNull { it.id != userId }?.name
                        ?: Strings.text(language, if (kind == "self") "private" else "group")
            }
            next.add(
                Conversation(
                    value.getString("id"),
                    title,
                    kind,
                    value.optString("ownerId"),
                    (0 until ids.length()).map { ids.getString(it) },
                    value.optBoolean("readOnly"),
                    value.optString("membershipGeneration"),
                    value.optString("sendAdmission"),
                    value.optString("roleGeneration"),
                )
            )
        }
        requireCurrent(stamp)
        conversations.clear()
        conversations.addAll(next)
        parkedIds = parkedChats.map { it.id }
        val oldSelection = selected
        if (oldSelection != null) {
            val listed = next.find { it.id == oldSelection.id }
            if (listed != null) {
                completeComposerMetadata(listed, transport, stamp)
            } else {
                try {
                    val current =
                        conversation(
                            transport.request("/conversations/${oldSelection.id}"),
                            oldSelection.title,
                        )
                    requireCurrent(stamp)
                    if (selected?.id == oldSelection.id) {
                        selected = current
                        if (conversations.none { it.id == current.id }) conversations.add(current)
                        if (next.none { it.id == current.id }) next.add(current)
                    }
                } catch (e: ApiFailure) {
                    requireCurrent(stamp)
                    if (e.status in listOf(403, 404) && selected?.id == oldSelection.id)
                        closeConversation()
                    else throw e
                }
            }
        }
        val ns = namespace
        val avatar = liveDb.messages().operation(ns, "avatar")
        val report = liveDb.messages().operation(ns, "report")
        requireCurrent(stamp)
        pendingAvatar = avatar
        pendingReport = report
        refreshContacts(transport, stamp)
        profiles.clear()
        contacts.forEach { profiles[it.id] = it }
        selected?.let {
            val peers =
                transport.request("/conversations/${it.id}/members").optJSONArray("items")
                    ?: JSONArray()
            requireCurrent(stamp)
            for (i in 0 until peers.length()) {
                val user = person(peers.getJSONObject(i))
                profiles[user.id] = user
            }
        }
        for (conversation in next) {
            requireCurrent(stamp)
            syncConversation(conversation, transport, stamp)
        }
        selected?.let {
            refreshForwardProjections(it, stamp)
            refreshVisible(it, namespace, stamp)
        }
        val states = liveDb.messages().states(namespace)
        requireCurrent(stamp)
        unread.clear()
        states.forEach { unread[it.conversationId] = it.unread }
    }

    private suspend fun reloadAuthoritative(stamp: Int) {
        val identity = syncIdentity() ?: run {
            restrictCloud()
            throw SyncFailure("SYNC_NATIVE_SESSION_REQUIRED")
        }
        val capture = sessions.capture() ?: throw CancellationException("SESSION_CHANGED")
        val ns = namespace
        val oldSelection = selected?.id
        val wasReady = syncReady
        val visibility = visibilityEpoch
        val current = {
            generation == stamp && namespace == ns && visibilityEpoch == visibility &&
                runCatching { sessions.requireCurrent(capture) }.isSuccess
        }
        if (!syncReady) restrictCloud()
        val result = try {
            syncEngine.run(identity, api(), if (foreground) oldSelection else null, current, intermediate = { page ->
                applySyncPage(page, identity, stamp, oldSelection, wasReady, current)
            }) {
                if (current()) restrictCloud()
            }
        } catch (failure: Exception) {
            if (current() && (failure is ApiFailure && failure.code == "STORE_GENERATION_CHANGED" ||
                    failure is SyncFailure && failure.reason == "SYNC_STORE_INVALID"))
                sessions.reject(capture, "STORE_GENERATION_CHANGED")
            throw failure
        }
        applySyncPage(result, identity, stamp, oldSelection, wasReady, current)
    }

    private suspend fun applySyncPage(
        result: SyncInstall, identity: SyncIdentity, stamp: Int, oldSelection: String?,
        wasReady: Boolean, current: () -> Boolean,
    ) {
        if (!current()) throw CancellationException("SYNC_CONTEXT_CHANGED")
        val ns = identity.namespace
        syncReady = !result.more
        if(result.globalIds.isNotEmpty()||result.messages.isNotEmpty())migrationReadRevision++
        syncLifecycle++
        receiptAutomatic.offer(result.messages.filter{!it.retracted&&!it.forwarded&&!it.contentUnavailable&&it.state !in setOf("pending","frozen")&&it.contentVersion.isNotEmpty()}.map{ReceiptCandidate(it.id,it.contentVersion)})
        selfState.activate(features["sync_self_state"] == true, features["cloud_drafts"] == true)
        if (!current()) throw CancellationException("SYNC_CONTEXT_CHANGED")
        selfObservationRevision++
        val available = result.objects.filter { it.opt("state") == "available" }
        val next = available.filter { it.getJSONObject("ref").opt("kind") == "conversation" }
            .map { conversation(it.getJSONObject("value"), Strings.text(language, "private")) }
        conversations.clear()
        conversations.addAll(next)
        parkedIds = parkedChats.map { it.id }
        val blocked = available.firstOrNull { it.getJSONObject("ref").opt("kind") == "relationship" }
            ?.optJSONObject("value")?.optJSONArray("items") ?: JSONArray()
        val blockedIds = (0 until blocked.length()).map { blocked.getJSONObject(it).getString("peerId") }.toSet()
        val directory = available.firstOrNull { it.getJSONObject("ref").opt("kind") == "contacts" }
            ?.optJSONObject("value")?.optJSONArray("items") ?: JSONArray()
        contacts.clear()
        relationships.clear()
        for (index in 0 until directory.length()) {
            val item = directory.getJSONObject(index)
            val peer = item.getString("peerId")
            val friend = item.optString("state") == "friend"
            relationships[peer] = Relationship(peer in blockedIds, friend, item.optString("inboundGate"))
            if (friend) contacts.add(profiles[peer] ?: Person(peer, peer, ""))
        }
        requests.clear()
        available.filter { it.getJSONObject("ref").opt("kind") == "contact_request" }.forEach {
            val item = it.getJSONObject("value")
            if (item.opt("state") == "pending" && item.opt("recipientId") == userId) {
                val requester = item.getString("requesterId")
                val known = profiles[requester]
                requests.add(ContactRequest(item.getString("id"), requester, known?.name ?: requester, known?.username.orEmpty()))
            }
        }
        if (peopleQuery.isBlank()) { people.clear(); people.addAll(contacts) }
        available.firstOrNull { it.getJSONObject("ref").opt("kind") == "profile" }?.optJSONObject("value")?.let {
            if (it.opt("id") == userId) {
                val currentProfile = person(it)
                me = currentProfile
                profiles[userId] = currentProfile
            }
        }
        val states = liveDb.messages().states(ns)
        if (!current()) throw CancellationException("SYNC_CONTEXT_CHANGED")
        unread.clear()
        states.forEach { unread[it.conversationId] = it.unread }
        if (result.globalIds.isNotEmpty()) {
            notifications.clear()
            clearForwardApprovals()
            clearForwardSelection()
            discovery.reset()
            announcement.reset()
            if (reply?.forwarded == true) reply = null
            val holders = liveDb.messages().forwardHolders("live|${identity.profile}|${identity.deployment}|${identity.user}|")
            if (!current()) throw CancellationException("SYNC_CONTEXT_CHANGED")
            holders.forEach {
                clearForwardSidecar(it.namespace, it.id)
            }
        }
        result.messages.filter { it.forwardUnavailable || it.contentUnavailable || it.retracted }.forEach {
            verifiedForwards.remove(it.id)
            clearForwardSidecar(ns, it.id)
            if (reply?.id == it.id) reply = null
        }
        for (id in result.globalIds) {
            verifiedForwards.remove(id)
            forwardProjectionRequests[id] = ++projectionRevision
            val holders = liveDb.messages().across("live|${identity.profile}|${identity.deployment}|${identity.user}|", id)
            if (!current()) throw CancellationException("SYNC_CONTEXT_CHANGED")
            holders.forEach { clearForwardSidecar(it.namespace, id) }
            discovery.invalidate(id)
            if (reply?.id == id) reply = null
            if (forwardSource?.id == id) clearForwardSelection()
        }
        drainGlobalCleanup()
        if (!current()) throw CancellationException("SYNC_CONTEXT_CHANGED")
        val chosen = next.firstOrNull { it.id == oldSelection }
        if (oldSelection != null && selected?.id == oldSelection && chosen == null) closeConversation()
        if (chosen != null && selected?.id == oldSelection) {
            if (!result.more) {
                completeComposerMetadata(chosen, api(), stamp)
                refreshForwardProjections(chosen, stamp)
            }
            refreshVisible(chosen, ns, stamp)
        }
        if (!current()) throw CancellationException("SYNC_CONTEXT_CHANGED")
        if (wasReady) result.newIncoming.filter { it.createdAt >= notifySince && it.conversationId != selected?.id && !selfState.isMuted(it.conversationId) }.forEach {
            val title = next.firstOrNull { conversation -> conversation.id == it.conversationId }?.title ?: return@forEach
            notifications.deliver(ns, namespace, it, title, language)
        }
        val avatarOperation = liveDb.messages().operation(ns, "avatar")
        val reportOperation = liveDb.messages().operation(ns, "report")
        if (!current()) throw CancellationException("SYNC_CONTEXT_CHANGED")
        pendingAvatar = avatarOperation
        pendingReport = reportOperation
    }

    private suspend fun refreshContacts(transport: Api = api(), stamp: Int = generation) {
        val result = transport.request("/contacts")
        val users = result.optJSONArray("items") ?: JSONArray()
        val inbox = result.optJSONArray("requests") ?: JSONArray()
        requireCurrent(stamp)
        contacts.clear()
        contacts.addAll((0 until users.length()).map { person(users.getJSONObject(it)) })
        requests.clear()
        requests.addAll(pendingContactRequests(inbox).map { (_, request) -> request })
        if (peopleQuery.isBlank()) {
            people.clear()
            people.addAll(contacts)
        }
        startPresencePolling()
    }

    private fun pendingContactRequests(inbox: JSONArray): List<Pair<JSONObject, ContactRequest>> =
        (0 until inbox.length()).mapNotNull { index ->
            val record = inbox.optJSONObject(index) ?: return@mapNotNull null
            if (record.optString("state") != "pending" || record.optString("recipientId") != userId) {
                return@mapNotNull null
            }
            val who = record.optJSONObject("requester")
            val username = who?.optString("username").orEmpty()
            val name = who?.optString("displayName").orEmpty().ifBlank { username }
                .ifBlank { Strings.text(language, "unavailable") }
            record to ContactRequest(record.getString("id"), record.getString("requesterId"), name, username)
        }

    private suspend fun syncConversation(conversation: Conversation, transport: Api, stamp: Int) =
        synchronization.withLock {
            requireCurrent(stamp)
            val ns = namespace
            var cursor = liveDb.messages().state(ns, conversation.id)?.cursor ?: "$restoreEpoch:0"
            repeat(10) {
                val page =
                    transport.request(
                        "/conversations/${conversation.id}/messages?after=" +
                            java.net.URLEncoder.encode(cursor, "UTF-8") +
                            "&limit=200"
                    )
                requireCurrent(stamp)
                val items = page.optJSONArray("items") ?: JSONArray()
                val next = page.getString("cursor")
                val rows =
                    (0 until items.length()).map {
                        message(items.getJSONObject(it), ns, restoreEpoch)
                    }
                val visible = foreground && selected?.id == conversation.id
                val fresh =
                    liveDb
                        .messages()
                        .page(ns, conversation.id, restoreEpoch, next, rows, userId, visible)
                if (!visible)
                    fresh
                        .filter { it.createdAt >= notifySince }
                        .forEach {
                            notifications.deliver(ns, namespace, it, conversation.title, language)
                        }
                if (next == cursor || items.length() < 200) return@withLock
                cursor = next
            }
        }

    fun refresh() = job { reload() }

    fun open(conversation: Conversation) = job {
        selectConversation(conversation)
        loadMessages(conversation, loadDraft = true)
    }

    private fun selectConversation(conversation: Conversation) {
        removeParkedChat(conversation.id)
        clearForwardApprovals()
        announcement.reset()
        Snapshot.withMutableSnapshot {
            selected = conversation
            messages.clear()
            reply = null
            draft = ""
            draftReady = false
            draftMentionIds = emptyList()
            draftMentionAll = false
            members.clear()
            focusRequest = ""
            focusedMessage = ""
        }
    }

    internal fun parkedPeer(chat: Conversation): Person? {
        if (chat.kind != "direct") return null
        val peer = chat.memberIds.firstOrNull { it != userId } ?: return null
        return contacts.firstOrNull { it.id == peer } ?: profiles[peer] ?: Person(peer, chat.title, "")
    }

    internal fun canParkConversation(id: String): Boolean {
        val chat = selected ?: return false
        return chat.id == id && userId.isNotBlank() && !addingAccount && ChatParkingRules.canPark(chat) &&
            selfState.views[id]?.opt("hidden") != true && conversations.any { it.id == id && ChatParkingRules.canPark(it) }
    }

    internal fun parkConversation(id: String) {
        if (!canParkConversation(id)) return
        parkedIds = ChatParkingRules.park(parkedIds, id)
        closeConversation()
    }

    internal fun removeParkedChat(id: String) {
        parkedIds = parkedIds - id
    }

    internal fun clearParkedChats() {
        parkedIds = emptyList()
    }

    fun closeConversation() {
        chatAlbumUploads.display(null)
        voiceUploadWork?.cancel()
        clearForwardApprovals()
        announcement.reset()
        selected = null
        messages.clear()
        reply = null
        draft = ""
        draftReady = false
        draftMentionIds = emptyList()
        draftMentionAll = false
        focusRequest = ""
        focusedMessage = ""
    }

    fun onForeground(value: Boolean) {
        if (foreground == value) return
        foreground = value
        visibilityEpoch++
        if (!value) {
            chatAlbumUploads.interrupt()
            val owner = presenceIdentity()
            resetPresence()
            if (owner != null) viewModelScope.launch { updatePresence(owner, false) }
            foregroundPoll?.cancel()
            foregroundPoll = null
            stopLiveSync()
            receiptAutomatic.stop()
            voiceUploadWork?.cancel()
        }
        clearForwardApprovals()
        for (i in messages.indices) if (messages[i].forwarded)
            messages[i] = Forwarding.hidden(messages[i])
        if (value) {
            startPresencePolling()
            startForegroundPolling()
        }
    }

    private fun presenceIdentity(): String? =
        if (token.isBlank() || userId.isBlank()) null else "$generation|$namespace"

    private fun resetPresence() {
        presencePoll?.cancel()
        presencePoll = null
        presenceOwner = ""
        presenceTargets = emptyList()
        contactPresence.clear()
    }

    private suspend fun updatePresence(owner: String, online: Boolean) = presenceUpdates.withLock {
        if (presenceIdentity() != owner || foreground != online) return@withLock
        try {
            api().request("/me/presence", "PATCH", JSONObject().put("online", online))
        } catch (failure: CancellationException) {
            throw failure
        } catch (_: Exception) {
            // Presence is best effort, leaving the foreground lease to expire.
        }
    }

    private fun startPresencePolling() {
        if (!foreground) return
        val owner = presenceIdentity() ?: return
        val targets = (listOf(userId) + contacts.map { it.id }).distinct().sorted()
        if (presencePoll?.isActive == true && presenceOwner == owner && presenceTargets == targets) return
        presencePoll?.cancel()
        if (presenceOwner != owner) contactPresence.clear()
        else contactPresence.keys.retainAll(targets.toSet())
        presenceOwner = owner
        presenceTargets = targets
        presencePoll = viewModelScope.launch {
            while (isActive && foreground && presenceIdentity() == owner) {
                updatePresence(owner, true)
                try {
                    val values = mutableMapOf<String, Boolean>()
                    for (batch in targets.chunked(100)) {
                        if (!foreground || presenceIdentity() != owner) return@launch
                        val result = api().request("/contacts/presence", "POST", JSONObject().put("userIds", JSONArray(batch)))
                        val items = result.getJSONArray("items")
                        for (index in 0 until items.length()) {
                            val item = items.getJSONObject(index)
                            val id = item.getString("userId")
                            val online = item.opt("online")
                            if (id in batch && online is Boolean) values[id] = online
                        }
                    }
                    if (foreground && presenceIdentity() == owner) {
                        contactPresence.clear()
                        contactPresence.putAll(values)
                    }
                } catch (failure: CancellationException) {
                    throw failure
                } catch (_: Exception) {
                    if (foreground && presenceIdentity() == owner) contactPresence.clear()
                }
                delay(30_000)
            }
        }
    }

    fun conversationPresence(conversation: Conversation?): Boolean? {
        if (conversation?.kind != "direct" || conversation.readOnly) return null
        return conversation.memberIds.firstOrNull { it != userId }?.let { contactPresence[it] }
    }

    suspend fun peerReadReceipts(conversation: Conversation, messageIds: List<String>): Set<String> {
        if (!foreground || conversation.kind != "direct" || features["peer_read_receipts"] != true ||
            selected != conversation || conversation.readOnly || messageIds.isEmpty()) return emptySet()
        val stamp = generation
        val ns = namespace
        val ids = messageIds.toSet()
        return try {
            val result = api().request("/conversations/${conversation.id}/read-receipts", "POST",
                JSONObject().put("messageIds", JSONArray(messageIds)))
            requireCurrent(stamp)
            if (namespace != ns || !foreground || selected != conversation) return emptySet()
            val read = result.getJSONArray("readMessageIds")
            buildSet {
                for (index in 0 until read.length()) {
                    read.getString(index).takeIf { it in ids }?.let(::add)
                }
            }
        } catch (failure: CancellationException) {
            throw failure
        } catch (_: Exception) {
            emptySet()
        }
    }

    suspend fun peerReadSharing(conversation: Conversation, enabled: Boolean? = null): Boolean? {
        if (!foreground || conversation.kind != "direct" || features["peer_read_receipts"] != true ||
            selected != conversation || conversation.readOnly) return null
        val stamp = generation
        val ns = namespace
        val path = "/conversations/${conversation.id}/read-sharing"
        val result = if (enabled == null) api().request(path)
            else api().request(path, "PUT", JSONObject().put("enabled", enabled))
        requireCurrent(stamp)
        if (namespace != ns || selected != conversation) return null
        return result.getBoolean("enabled")
    }

    fun consumeFocus(id: String) {
        if (focusRequest == id) focusRequest = ""
    }

    fun openSource(row: MessageRow, ready: () -> Unit = {}) = job {
        require(row.namespace == namespace)
        val stamp = generation
        val ns = namespace
        verifyEpoch()
        requireCurrent(stamp)
        var conversationAuthorized = false
        try {
            val transport = api()
            val currentConversation =
                conversation(
                    transport.request("/conversations/${row.conversationId}"),
                    Strings.text(language, "private"),
                )
            conversationAuthorized = true
            val current = message(transport.request("/messages/${row.id}"), ns, restoreEpoch)
            requireCurrent(stamp)
            require(current.id == row.id && current.conversationId == currentConversation.id)
            synchronization.withLock {
                requireCurrent(stamp)
                val cursor =
                    liveDb.messages().state(ns, row.conversationId)?.cursor ?: "$restoreEpoch:0"
                liveDb
                    .messages()
                    .page(
                        ns,
                        row.conversationId,
                        restoreEpoch,
                        cursor,
                        listOf(current),
                        userId,
                        true,
                    )
            }
            requireCurrent(stamp)
            selectConversation(currentConversation)
            if (conversations.none { it.id == currentConversation.id })
                conversations.add(currentConversation)
            focusRequest = current.id
            focusedMessage = current.id
            loadMessages(currentConversation, loadDraft = true)
            ready()
        } catch (e: ApiFailure) {
            if (generation == stamp && e.status in listOf(401, 403, 404, 409)) {
                val affected =
                    discovery.items.filter {
                        if (!conversationAuthorized || e.status == 403)
                            it.conversationId == row.conversationId
                        else it.id == row.id
                    } + row
                clearDerivedForwards(affected, stamp)
                if (!conversationAuthorized || e.status == 403)
                    discovery.invalidateConversation(row.conversationId, row.id)
                else discovery.invalidate(row.id)
            }
            throw e
        }
    }

    private suspend fun refreshVisible(conversation: Conversation, ns: String, stamp: Int) {
        val loaded = liveDb.messages().list(ns, conversation.id)
        if (generation != stamp || namespace != ns || selected?.id != conversation.id) return
        // Room can suspend while another refresh completes. Commit one merged snapshot on Main.
        val combined =
            (messages.toList() + loaded)
                .filter { it.namespace == ns && it.conversationId == conversation.id }
                .groupBy { it.key }
                .values
                .map { versions ->
                    versions.reduce { old, row ->
                        when {
                            old.retracted -> old
                            row.retracted -> row
                            BigInteger(old.version) > BigInteger(row.version) -> old
                            old.version == row.version &&
                                old.contentUnavailable &&
                                !row.forwarded -> old
                            old.version == row.version &&
                                old.state == "frozen" &&
                                row.state == "pending" -> old
                            else -> row
                        }
                    }
                }
        val next = combined.sortedWith(messageOrder)
        Snapshot.withMutableSnapshot {
            messages.clear()
            messages.addAll(
                next.map { row ->
                    if (row.forwarded && !row.retracted && !row.contentUnavailable)
                        verifiedForwards[row.id]?.takeIf { !it.retracted && it.version == row.version }
                            ?: Forwarding.hidden(row)
                    else row
                }
            )
        }
        openRows(next)
    }

    private suspend fun clearDerivedForwards(rows: List<MessageRow>, stamp: Int) {
        val ns = namespace
        val affected = rows.filter { it.namespace == ns && it.forwarded }.distinctBy { it.id }
        synchronization.withLock {
            requireCurrent(stamp)
            for (row in affected) {
                clearForwardSidecar(ns, row.id)
                verifiedForwards.remove(row.id)
                forwardProjectionRequests[row.id] = ++projectionRevision
                val stored = liveDb.messages().one(ns, row.id) ?: continue
                requireCurrent(stamp)
                val cursor =
                    liveDb.messages().state(ns, row.conversationId)?.cursor ?: "$restoreEpoch:0"
                liveDb
                    .messages()
                    .page(
                        ns,
                        row.conversationId,
                        restoreEpoch,
                        cursor,
                        listOf(Forwarding.hidden(stored)),
                        userId,
                        false,
                    )
            }
        }
        requireCurrent(stamp)
        selected?.let { refreshVisible(it, ns, stamp) }
    }

    private fun clearForwardApprovals() {
        verifiedForwards.clear()
        forwardProjectionRequests.keys.toList().forEach { id ->
            forwardProjectionRequests[id] = ++projectionRevision
        }
    }

    private fun clearForwardSidecar(ns: String, id: String): Boolean {
        return SyncMediaCleanup.remove(getApplication<Application>().cacheDir, ns, id)
    }

    private suspend fun drainGlobalCleanup() {
        val stamp = generation
        // Verified local cleanup is independent of the active login, so a profile switch cannot strand it.
        MigrationStore(getApplication(),liveDb).drainCleanup(profile,deployment)
        ReceiptStore.drain(getApplication(),liveDb)
        val plans = syncStore.pendingCleanup()
        requireCurrent(stamp)
        if (plans.isEmpty()) return
        notifications.clear()
        val currentScope = "live|$profile|$deployment|$userId|personal"
        val currentIds = plans.filter { it.scope == currentScope }.map { it.id }.toSet()
        if (currentIds.isNotEmpty()) {
            clearForwardApprovals()
            clearForwardSelection()
            discovery.reset()
            announcement.reset()
            messages.removeAll { it.id in currentIds }
            for (index in messages.indices) if (messages[index].forwarded) messages[index] = Forwarding.hidden(messages[index])
            if (reply?.id in currentIds || reply?.forwarded == true) reply = null
        }
        SyncMediaCleanup(liveDb, getApplication<Application>().cacheDir, voiceUploadQueue).drain(plans)
    }

    private suspend fun refreshForwardProjections(conversation: Conversation, stamp: Int) {
        val ns = namespace
        val cached = liveDb.messages().list(ns, conversation.id).filter { it.forwarded && !it.retracted }
        requireCurrent(stamp)
        verifiedForwards.keys.removeAll(cached.map { it.id }.toSet())
        val revisions = cached.associate { it.id to ++projectionRevision }
        forwardProjectionRequests.putAll(revisions)
        refreshVisible(conversation, ns, stamp)
        for (old in cached) {
            val revision = revisions.getValue(old.id)
            if (forwardProjectionRequests[old.id] != revision) continue
            val current =
                try {
                    val result = message(api().request("/messages/${old.id}"), ns, restoreEpoch)
                    requireCurrent(stamp)
                    require(result.id == old.id && result.conversationId == old.conversationId)
                    result
                } catch (e: Exception) {
                    if (e is CancellationException) throw e
                    requireCurrent(stamp)
                    Forwarding.hidden(old)
                }
            if (forwardProjectionRequests[old.id] != revision) continue
            if (current.forwardUnavailable || current.contentUnavailable || current.retracted)
                clearForwardSidecar(ns, current.id)
            synchronization.withLock {
                requireCurrent(stamp)
                val cursor =
                    liveDb.messages().state(ns, conversation.id)?.cursor ?: "$restoreEpoch:0"
                liveDb
                    .messages()
                    .page(
                        ns,
                        conversation.id,
                        restoreEpoch,
                        cursor,
                        listOf(current),
                        userId,
                        foreground && selected?.id == conversation.id,
                    )
                val stored = liveDb.messages().one(ns, old.id)
                requireCurrent(stamp)
                if (forwardProjectionRequests[old.id] == revision && stored?.retracted != true &&
                    (stored == null || BigInteger(current.version) >= BigInteger(stored.version)))
                    verifiedForwards[current.id] = current
            }
        }
    }

    private suspend fun completeComposerMetadata(summary: Conversation, transport: Api, stamp: Int) {
        if (selected?.id != summary.id) return
        selected = summary
        if (summary.readOnly || summary.sendAdmission.isNotBlank() || features["send_admission"] != true) return
        // A list projection can omit the grant. Only the current conversation endpoint may supply it.
        val detail = conversation(transport.request("/conversations/" + summary.id), summary.title)
        requireCurrent(stamp)
        if (detail.id == summary.id && selected == summary) {
            selected = detail
            val index = conversations.indexOfFirst { it.id == detail.id }
            if (index >= 0) conversations[index] = detail
        }
    }

    private suspend fun loadMessages(conversation: Conversation, loadDraft: Boolean = false) {
        val ns = namespace
        val stamp = generation
        refreshVisible(conversation, ns, stamp)
        if (loadDraft) {
            val savedDraft = liveDb.messages().state(ns, conversation.id)
            if (namespace != ns || generation != stamp || selected?.id != conversation.id) return
            draft = savedDraft?.draft.orEmpty()
            draftRevision = savedDraft?.revision ?: 0
            val mentions =
                savedDraft?.draftMentions?.let { runCatching { JSONArray(it) }.getOrNull() }
                    ?: JSONArray()
            draftMentionIds = (0 until mentions.length()).map { mentions.getString(it) }
            draftMentionAll = savedDraft?.draftMentionAll ?: false
            draftReady = true
        }
        if (requiresDurableSync() && !syncReady) throw SyncFailure("SYNC_NOT_READY")
        val transport = api()
        if (loadDraft) completeComposerMetadata(conversation, transport, stamp)
        val peers =
            transport.request("/conversations/${conversation.id}/members").optJSONArray("items")
                ?: JSONArray()
        requireCurrent(stamp)
        for (i in 0 until peers.length()) {
            val user = person(peers.getJSONObject(i))
            profiles[user.id] = user
        }
        if (!requiresDurableSync()) syncConversation(conversation, transport, stamp)
        refreshForwardProjections(conversation, stamp)
        if (namespace != ns || generation != stamp || selected?.id != conversation.id) return
        refreshVisible(conversation, ns, stamp)
        if (selfState.enabled) {
            selfState.refresh(conversation.id)
            if (namespace == ns && generation == stamp) selfObservationRevision++
        }
        val count =
            if (foreground && !selfState.enabled) {
                liveDb.messages().markRead(ns, conversation.id)
                0
            } else {
                liveDb.messages().state(ns, conversation.id)?.unread ?: 0
            }
        if (namespace == ns && generation == stamp && selected?.id == conversation.id)
            unread[conversation.id] = count
    }

    fun updateDraft(value: String) {
        if (!draftReady) return
        draft = value
        val revision = ++draftRevision
        val ns = namespace
        val conversation = selected ?: return
        val database = liveDb
        val epoch = restoreEpoch
        val mentions = JSONArray(draftMentionIds).toString()
        val mentionAll = draftMentionAll
        viewModelScope.launch(start = CoroutineStart.UNDISPATCHED) {
            database
                .messages()
                .saveDraft(ns, conversation.id, epoch, value, revision, mentions, mentionAll)
        }
    }

    fun setDraftMentions(ids: List<String>, all: Boolean) {
        val group = selected ?: return
        if (!draftReady || group.kind != "group" || group.readOnly) return
        require(ids.distinct().size == ids.size && ids.size <= 20 && (!all || ids.isEmpty()))
        require(!all || group.ownerId == userId)
        require(!all || (features["role_admission"] == true && group.roleGeneration.isNotBlank()))
        require(ids.all { id -> members.any { it.id == id && it.state == "active" } })
        draftMentionIds = ids.toList()
        draftMentionAll = all
        updateDraft(draft)
    }

    fun send(
        text: String,
        type: String = "text",
        attachment: String = "",
        usesDraft: Boolean = true,
        expectedConversationId: String? = null,
    ): Job {
        val revision = if (usesDraft) draftRevision else -1
        val mentionIds = if (usesDraft) draftMentionIds.toList() else emptyList()
        val mentionAll = usesDraft && draftMentionAll
        return job {
            val stamp = generation
            val conversation = selected ?: return@job
            if (expectedConversationId != null && conversation.id != expectedConversationId) return@job
            require(!conversation.readOnly) { "READ_ONLY" }
            require(conversation.sendAdmission.isNotBlank()) { "SEND_ADMISSION_CHANGED" }
            require(type == "text" && attachment.isEmpty() && canSendChatText(text)) { "E2EE_REQUIRED" }
            val now = Instant.now()
            val session = sessions.session
            require(session == null || !passwordChanges.blocked(session.familyId) &&
                !ownDeletions.blocked(session.familyId)) { "SEND_ADMISSION_CHANGED" }
            val cachedAdmission = session != null && syncIdentity() != null && syncReady &&
                session.binding == sessionBinding() &&
                now.isBefore(Instant.parse(session.idleExpiresAt)) &&
                now.isBefore(Instant.parse(session.absoluteExpiresAt)) &&
                !passwordChanges.blocked(session.familyId) && !ownDeletions.blocked(session.familyId) &&
                features["send_admission"] == true && syncStore.projectionGuard(namespace)?.ready == true
            if (!cachedAdmission) verifyEpoch()
            requireCurrent(stamp)
            require(selected == conversation && features["send_admission"] == true) { "SEND_ADMISSION_CHANGED" }
            require(features["authoritative_sync"] != true || cachedAdmission) { "SYNC_NOT_READY" }
            require(
                !mentionAll ||
                    (features["role_admission"] == true && conversation.roleGeneration.isNotBlank())
            ) {
                "QUALIFICATION_CHANGED"
            }
            val ns = namespace
            val id = UUID.randomUUID().toString()
            val originalReply = if (usesDraft) reply?.id.orEmpty() else ""
            require(features["e2ee_jim1"] == true) { "E2EE_REQUIRED" }
            val wire = encryptedChat().seal(api(), conversation, id, text)
            requireSendBoundary(ns, stamp)
            require(selected == conversation && namespace == ns)
            val row =
                MessageRow(
                    "$ns|$id",
                    ns,
                    conversation.id,
                    id,
                    id,
                    userId,
                    "text",
                    wire,
                    "",
                    originalReply,
                    "pending",
                    restoreEpoch = restoreEpoch,
                    membershipGeneration = conversation.membershipGeneration,
                    sendAdmission = conversation.sendAdmission,
                    mentionedUserIds = JSONArray(mentionIds).toString(),
                    mentionAll = mentionAll,
                )
            liveDb.messages().enqueue(row, revision)
            requireCurrent(stamp)
            if (usesDraft && draftRevision == revision) {
                draft = ""
                draftMentionIds = emptyList()
                draftMentionAll = false
            }
            if (usesDraft) reply = null
            refreshVisible(conversation, ns, stamp)
            submit(row, checkOriginal = false)
        }
    }

    private suspend fun submit(row: MessageRow, checkOriginal: Boolean = true) {
        require(row.type == "text" && row.text.startsWith("JIM1.") && row.attachmentId.isEmpty()) { "E2EE_REQUIRED" }
        require(Isolation.mayTransmit(row, namespace, false, restoreEpoch))
        val stamp = generation
        val ns = namespace
        val persisted = liveDb.messages().one(ns, row.id)
        requireCurrent(stamp)
        require(persisted == row && persisted.state == "pending") { "OUTBOX_FROZEN_OR_CHANGED" }
        verifyEpoch()
        requireCurrent(stamp)
        require(features["e2ee_jim1"] == true) { "E2EE_REQUIRED" }
        val result =
            try {
                val unavailable = features["send_admission"] != true ||
                    (row.mentionAll && features["role_admission"] != true)
                val existing = if (checkOriginal || unavailable) lookupOriginal(row) else null
                requireCurrent(stamp)
                require(liveDb.messages().one(ns, row.id) == row) { "OUTBOX_FROZEN_OR_CHANGED" }
                requireCurrent(stamp)
                existing ?: run {
                    if (unavailable) throw ApiFailure(409, "SEND_ADMISSION_CHANGED")
                    requireSendBoundary(ns, stamp)
                    api().request("/conversations/${row.conversationId}/messages", "POST", originalMessageBody(row))
                }
            } catch (e: ApiFailure) {
                requireCurrent(stamp)
                val hasMentions = row.mentionAll || JSONArray(row.mentionedUserIds).length() > 0
                val mentionRejected =
                    hasMentions &&
                        e.code in
                            listOf(
                                "INVALID_MENTIONS",
                                "MENTION_MEMBER_REQUIRED",
                                "MENTION_FORBIDDEN",
                                "MENTION_ALL_FORBIDDEN",
                                "FEATURE_DISABLED",
                            )
                if (
                    e.code in listOf("SEND_ADMISSION_CHANGED", "QUALIFICATION_CHANGED", "NOT_A_MEMBER", "HISTORY_NOT_ALLOWED") ||
                        mentionRejected
                ) {
                    liveDb.messages().freeze(ns, row.id)
                    selected?.let { refreshVisible(it, ns, stamp) }
                }
                throw e
            }
        requireCurrent(stamp)
        installOriginalResult(row, result, stamp)
    }

    private suspend fun requireSendBoundary(ns: String, stamp: Int) {
        if (requiresDurableSync()) require(syncReady && syncStore.projectionGuard(ns)?.ready == true) { "SYNC_NOT_READY" }
        requireCurrent(stamp)
    }

    private suspend fun lookupOriginal(row: MessageRow): JSONObject? =
        try {
            api().request("/conversations/${row.conversationId}/message-results", "POST", originalMessageBody(row))
        } catch (error: ApiFailure) {
            if (error.status != 404 || error.code != "MESSAGE_RESULT_NOT_FOUND") throw error
            null
        }

    fun reconcileMessage(row: MessageRow) = job {
        val stamp = generation
        require(row.type == "text" && row.text.startsWith("JIM1.") && row.attachmentId.isEmpty() &&
            features["e2ee_jim1"] == true) { "E2EE_REQUIRED" }
        require(row.namespace == namespace && row.restoreEpoch == restoreEpoch &&
            row.senderId == userId && row.state in setOf("pending", "frozen"))
        verifyEpoch()
        requireCurrent(stamp)
        require(liveDb.messages().one(namespace, row.id) == row) { "OUTBOX_FROZEN_OR_CHANGED" }
        requireCurrent(stamp)
        val result = lookupOriginal(row)
        requireCurrent(stamp)
        if (result == null) infoKey = if (row.state == "pending") "forwardUnknown" else "cloudUnavailable"
        else {
            installOriginalResult(row, result, stamp)
            infoKey = "saved"
        }
    }

    private suspend fun installOriginalResult(row: MessageRow, result: JSONObject, stamp: Int) {
        val ns = namespace
        val committed = result.optJSONObject("message") ?: result
        SyncProtocol.requireCommittedMessage(committed, row.clientMsgId, row.conversationId, userId)
        val accepted = message(committed, ns, restoreEpoch)
        require(accepted.retracted || accepted.contentUnavailable || (accepted.type == "text" &&
            accepted.text == row.text && accepted.attachmentId.isEmpty())) { "E2EE_INVALID" }
        acceptOriginalResult(row, accepted, stamp)
        selected?.let { loadMessages(it) }
    }

    private suspend fun acceptOriginalResult(original: MessageRow, accepted: MessageRow, stamp: Int) =
        synchronization.withLock {
            requireCurrent(stamp)
            val ns = original.namespace
            require(ns == namespace && accepted.namespace == ns && accepted.senderId == userId &&
                accepted.conversationId == original.conversationId && accepted.clientMsgId == original.clientMsgId) {
                "OUTBOX_RESULT_INVALID"
            }
            liveDb.withTransaction {
                requireCurrent(stamp)
                val cursor = liveDb.messages().state(ns, original.conversationId)?.cursor ?: "$restoreEpoch:0"
                // The exact request result is proof; a history page with the same client ID is not.
                liveDb.messages().page(ns, original.conversationId, restoreEpoch, cursor, listOf(accepted), userId, true)
                val pending = liveDb.messages().one(ns, original.id)
                if (pending != null && pending.state in setOf("pending", "frozen") &&
                    pending.senderId == userId && pending.conversationId == original.conversationId &&
                    SyncWire.same(originalMessageBody(pending), originalMessageBody(original)))
                    liveDb.messages().remove(ns, original.id)
                requireCurrent(stamp)
            }
            if (accepted.retracted) drainGlobalCleanup()
            requireCurrent(stamp)
        }

    fun clearForwardSelection() {
        forwardSource = null
        forwardNeedsReselect = false
    }

    fun prepareForward(seen: MessageRow) = job {
        require(seen.namespace == namespace)
        val stamp = generation
        val ns = namespace
        clearForwardSelection()
        verifyEpoch()
        require(features["forwarding"] == true && features["send_admission"] == true) {
            "FORWARD_PROTOCOL_REQUIRED"
        }
        val current =
            try {
                message(api().request("/messages/${seen.id}"), ns, restoreEpoch)
            } catch (e: ApiFailure) {
                requireCurrent(stamp)
                if (e.status in listOf(403, 404)) {
                    synchronization.withLock {
                        requireCurrent(stamp)
                        val cursor =
                            liveDb.messages().state(ns, seen.conversationId)?.cursor
                                ?: "$restoreEpoch:0"
                        liveDb
                            .messages()
                            .page(
                                ns,
                                seen.conversationId,
                                restoreEpoch,
                                cursor,
                                listOf(
                                    seen.copy(
                                        text = "",
                                        attachmentId = "",
                                        attachmentURL = "",
                                        forwardAdmission = "",
                                        contentUnavailable = true,
                                    )
                                ),
                                userId,
                                true,
                            )
                    }
                    discovery.invalidate(seen.id)
                    selected?.let { refreshVisible(it, ns, stamp) }
                }
                throw e
            }
        requireCurrent(stamp)
        require(current.id == seen.id && current.conversationId == seen.conversationId)
        synchronization.withLock {
            requireCurrent(stamp)
            val cursor =
                liveDb.messages().state(ns, seen.conversationId)?.cursor ?: "$restoreEpoch:0"
            liveDb
                .messages()
                .page(ns, seen.conversationId, restoreEpoch, cursor, listOf(current), userId, true)
        }
        selected?.let { refreshVisible(it, ns, stamp) }
        require(
            !current.retracted &&
                !current.contentUnavailable &&
                !current.forwardUnavailable &&
                current.forwardAdmission.isNotBlank()
        ) {
            "FORWARD_SOURCE_UNAVAILABLE"
        }
        forwardSource = current
        forwardNeedsReselect = current.contentVersion != seen.contentVersion
    }

    fun acceptUpdatedForwardSource() {
        // This explicit selection is a new intent; it never mutates an existing Outbox body.
        forwardNeedsReselect = false
    }

    fun sendForward(source: MessageRow, target: Conversation) = job {
        require(
            source.namespace == namespace &&
                source == forwardSource &&
                !forwardNeedsReselect
        )
        val stamp = generation
        verifyEpoch()
        requireCurrent(stamp)
        require(features["forwarding"] == true && features["send_admission"] == true) {
            "FORWARD_PROTOCOL_REQUIRED"
        }
        val destination = conversation(api().request("/conversations/${target.id}"), target.title)
        requireCurrent(stamp)
        require(
            destination.id == target.id &&
                !destination.readOnly &&
                destination.sendAdmission.isNotBlank()
        ) {
            "SEND_ADMISSION_CHANGED"
        }
        val ns = namespace
        val id = UUID.randomUUID().toString()
        val body =
            JSONObject()
                .put("clientMsgId", id)
                .put("type", "forward")
                .put("forwardOfId", source.id)
                .put("forwardSourceVersion", source.contentVersion)
                .put("forwardAdmission", source.forwardAdmission)
                .put("restoreEpoch", restoreEpoch)
                .put("sendAdmission", destination.sendAdmission)
        val row =
            MessageRow(
                "$ns|$id",
                ns,
                destination.id,
                id,
                id,
                userId,
                type = "forward",
                text = "",
                state = "pending",
                restoreEpoch = restoreEpoch,
                membershipGeneration = destination.membershipGeneration,
                sendAdmission = destination.sendAdmission,
                forwardPayload = body.toString(),
            )
        liveDb.messages().enqueue(row)
        requireCurrent(stamp)
        clearForwardSelection()
        if (conversations.none { it.id == destination.id }) conversations.add(destination)
        selected?.let { refreshVisible(it, ns, stamp) }
        submitForward(row, explicitCreate = true)
    }

    private suspend fun submitForward(row: MessageRow, explicitCreate: Boolean) {
        require(Isolation.mayTransmit(row, namespace, false, restoreEpoch))
        val ns = namespace
        val stamp = generation
        require(liveDb.messages().one(ns, row.id) == row && row.state == "pending") {
            "OUTBOX_FROZEN_OR_CHANGED"
        }
        requireCurrent(stamp)
        val body =
            try {
                Forwarding.payload(row)
            } catch (e: Exception) {
                liveDb.messages().freeze(ns, row.id)
                throw e
            }
        verifyEpoch()
        requireCurrent(stamp)
        require(features["send_admission"] == true) { "SEND_ADMISSION_UNSUPPORTED" }
        val transport = api()
        val result =
            try {
                try {
                    transport.request(
                        "/conversations/${row.conversationId}/message-results",
                        "POST",
                        body,
                    )
                } catch (e: ApiFailure) {
                    requireCurrent(stamp)
                    if (e.status != 404 || e.code != "MESSAGE_RESULT_NOT_FOUND") throw e
                    if (!explicitCreate) {
                        if (!missingForwardResults.contains(row.id))
                            missingForwardResults.add(row.id)
                        selected?.let { refreshVisible(it, ns, stamp) }
                        infoKey = "forwardUnknown"
                        return
                    }
                    require(features["forwarding"] == true) { "FORWARD_PROTOCOL_REQUIRED" }
                    require(liveDb.messages().one(ns, row.id) == row) { "OUTBOX_FROZEN_OR_CHANGED" }
                    requireCurrent(stamp)
                    requireSendBoundary(ns, stamp)
                    transport.request("/conversations/${row.conversationId}/messages", "POST", body)
                }
            } catch (e: ApiFailure) {
                requireCurrent(stamp)
                if (e.code in Forwarding.permanentErrors) {
                    liveDb.messages().freeze(ns, row.id)
                    missingForwardResults.remove(row.id)
                    selected?.let { refreshVisible(it, ns, stamp) }
                }
                throw e
            }
        requireCurrent(stamp)
        val committed = result.optJSONObject("message") ?: result
        SyncProtocol.requireCommittedMessage(committed, row.clientMsgId, row.conversationId, userId)
        val accepted = message(committed, ns, restoreEpoch)
        acceptOriginalResult(row, accepted, stamp)
        missingForwardResults.remove(row.id)
        selected?.let { loadMessages(it) }
        infoKey = "saved"
    }

    fun retryOriginalForward(row: MessageRow) = job {
        require(row.id in missingForwardResults) { "FORWARD_CHECK_REQUIRED" }
        submitForward(row, explicitCreate = true)
    }

    fun retry(row: MessageRow) = job { submit(row) }

    private val savingFavorites = mutableStateMapOf<String, Unit>()

    internal fun isSavingFavorite(row: MessageRow) = row.key in savingFavorites

    private fun messageAction(row: MessageRow, action: String, block: suspend () -> Unit): Job {
        if (action != "favorite") return job(block = block)
        if (busy || isSavingFavorite(row)) return viewModelScope.launch {}
        val stamp = generation
        savingFavorites[row.key] = Unit
        return viewModelScope.launch {
            try {
                block()
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                if (stamp == generation) showFailure(error)
            } finally {
                savingFavorites.remove(row.key)
            }
        }
    }

    fun action(row: MessageRow, action: String, value: String = "") = messageAction(row, action) {
        require(row.namespace == namespace)
        require((!row.contentUnavailable && !row.forwardUnavailable) || action == "retract") {
            "CONTENT_UNAVAILABLE"
        }
        require(action != "edit") { "E2EE_REQUIRED" }
        val active =
            when (action) {
                "pin" -> !row.pinned
                "favorite" -> !row.favorite
                else -> row.reaction.isEmpty()
            }
        val method =
            if (action == "retract" || !active) "DELETE"
            else if (action == "pin" || action == "favorite") "PUT" else "POST"
        val tail =
            when (action) {
                "pin" -> "/pin"
                "favorite" -> "/favorite"
                "reaction" -> if (active) "/reactions" else "/reactions/%F0%9F%91%8D"
                else -> ""
            }
        val payload =
            when (action) {
                "reaction" -> if (active) JSONObject().put("emoji", "👍") else null
                else -> null
            }
        val stamp = generation
        val ns = namespace
        val response = api().request("/messages/${row.id}$tail", method, payload)
        requireCurrent(stamp)
        val body = response.optJSONObject("message") ?: response
        SyncProtocol.requireCommittedMessage(body, row.clientMsgId, row.conversationId, row.senderId)
        val current = message(body, ns, restoreEpoch)
        require(current.id == row.id)
        synchronization.withLock {
            requireCurrent(stamp)
            val cursor = liveDb.messages().state(ns, row.conversationId)?.cursor ?: "$restoreEpoch:0"
            liveDb.messages().page(ns, row.conversationId, restoreEpoch, cursor, listOf(current), userId,
                action != "favorite" && foreground && selected?.id == row.conversationId)
        }
        if (current.retracted) drainGlobalCleanup()
        requireCurrent(stamp)
        if (action == "favorite" && !current.retracted) {
            val stored = liveDb.messages().one(ns, current.id) ?: return@messageAction
            requireCurrent(stamp)
            if (selected?.id != row.conversationId || stored.retracted || stored.contentUnavailable) return@messageAction
            val index = messages.indexOfFirst { it.key == stored.key }
            if (index < 0) return@messageAction
            val visible = messages[index]
            if (visible.retracted || visible.contentUnavailable || BigInteger(visible.version) > BigInteger(stored.version)) return@messageAction
            if (current.forwarded && stored.version == current.version) verifiedForwards[current.id] = current
            messages[index] = if (current.forwarded && stored.version == current.version) current else stored
        } else {
            selected?.let { loadMessages(it) }
        }
    }

    fun findPeople(query: String) = job {
        peopleQuery = query
        val stamp = generation
        val array =
            api()
                .request("/users?q=" + java.net.URLEncoder.encode(query, "UTF-8"))
                .optJSONArray("items") ?: JSONArray()
        requireCurrent(stamp)
        people.clear()
        people.addAll((0 until array.length()).map { person(array.getJSONObject(it)) })
    }

    fun addContact(
        id: String,
        profileCode: String? = null,
        verificationText: String = "",
        media: List<com.jobs.mediagrid.JobsMediaItem> = emptyList(),
        retryQueued: Boolean = false,
        onSent: () -> Unit = {},
    ) = job(onFailure = ::showContactSubmissionFailure) {
        val stamp = generation
        val ns = namespace
        val text = verificationText.trim()
        check(text.codePointCount(0, text.length) <= 500 && '\u0000' !in text)
        check(media.size <= com.jobs.mediagrid.JobsMediaGrid.LIMIT)
        val purpose = "contact-" + id
        val queued = liveDb.messages().operation(ns, purpose)?.takeIf { it.restoreEpoch == restoreEpoch }
        if (retryQueued && queued == null) return@job
        check(retryQueued || queued == null) { "CONTACT_DRAFT_PENDING" }
        val op = queued ?: run {
            val payload = JSONObject().put("userId", id)
            if (profileCode != null) payload.put("profileCode", profileCode)
            if (text.isNotBlank()) payload.put("verificationText", text)
            if (media.isNotEmpty()) {
                val attachments = JSONArray()
                for (item in media) {
                    attachments.put(uploadContactVerification(item, stamp))
                }
                payload.put("verificationAttachmentIds", attachments)
            }
            requireCurrent(stamp)
            LocalOperation(
                ns + "|" + purpose,
                ns,
                purpose,
                UUID.randomUUID().toString(),
                payload.toString(),
                restoreEpoch = restoreEpoch,
            ).also { liveDb.messages().putOperation(it) }
        }
        requireCurrent(stamp)
        try {
            val receipt = api().request(
                "/contacts/requests",
                "POST",
                JSONObject(op.payload).put("requestId", op.requestId).apply {
                    remove("_localDraft")
                },
            )
            requireCurrent(stamp)
            if (receipt.optString("state") == "accepted") {
                throw ApiFailure(409, "CONTACT_ALREADY_FRIEND")
            }
            check(receipt.optString("state") == "pending" &&
                runCatching { UUID.fromString(receipt.optString("id")) }.isSuccess) {
                "CONTACT_REQUEST_RESPONSE_INVALID"
            }
        } catch (failure: ApiFailure) {
            requireCurrent(stamp)
            if (failure.status in setOf(400, 403, 404, 409, 410)) {
                liveDb.messages().clearOperation(ns, purpose, op.requestId)
            }
            throw failure
        }
        requireCurrent(stamp)
        liveDb.messages().clearOperation(ns, purpose, op.requestId)
        infoKey = "requestSent"
        onSent()
    }

    internal suspend fun hasQueuedContactRequest(user: String): Boolean {
        val ns = namespace
        val epoch = restoreEpoch
        val queued = liveDb.messages().operation(ns, "contact-" + user)
        return ns == namespace && epoch == restoreEpoch && queued?.restoreEpoch == epoch
    }

    private fun showContactSubmissionFailure(failure: Exception) {
        showFailure(failure)
        if (failure is CancellationException || failure is SessionVerificationRequired) return
        val label = when (errorCode) {
            "CONTACT_REQUEST_PENDING" -> "contactRecipientPending"
            "CONTACT_ALREADY_FRIEND" -> "contactAlreadyFriends"
            "CONTACT_RATE_LIMITED", "RATE_LIMITED" -> "contactRateLimit"
            "IDEMPOTENCY_CONFLICT", "CONTACT_VERIFICATION_ALREADY_USED", "REQUEST_STALE" -> "contactRequestConflict"
            else -> if (failure is java.io.IOException) "contactRequestNetwork" else return
        }
        errorKey = label
    }

    private suspend fun uploadContactVerification(item: com.jobs.mediagrid.JobsMediaItem, stamp: Int): String {
        val source = checkNotNull(item.source)
        val owner = checkNotNull(sessions.session)
        val context = getApplication<Application>()
        val (name, mime, bytes) = readAsset(context, source, (if (item.video) 64 else 20) * 1024 * 1024)
        val objectId = try {
            requireCurrent(stamp)
            check(sessions.session?.familyId == owner.familyId)
            check(if (item.video) mime.startsWith("video/") else mime.startsWith("image/"))
            val sha = java.security.MessageDigest.getInstance("SHA-256").digest(bytes)
                .joinToString("") { "%02x".format(it.toInt() and 255) }
            val response = api().upload(name, mime, bytes, "/media/contact-verification", mapOf(
                "requestId" to item.id, "userId" to owner.userId, "deviceId" to owner.deviceId,
                "familyId" to owner.familyId, "restoreEpoch" to restoreEpoch, "name" to name,
                "size" to bytes.size.toString(), "sha256" to sha,
            ))
            requireCurrent(stamp)
            check(sessions.session?.familyId == owner.familyId)
            check(response.optString("protocol") == "stable-upload-v1" &&
                response.optString("uploadState") == "committed" && response.optString("requestId") == item.id &&
                response.optString("size") == bytes.size.toString() && response.optString("sha256").equals(sha, ignoreCase = true))
            UUID.fromString(response.getString("id")).toString()
        } finally {
            bytes.fill(0)
        }
        if (item.video) publishContactPoster(context, source, objectId, stamp)
        return objectId
    }

    private suspend fun publishContactPoster(context: Context, uri: Uri, objectId: String, stamp: Int) {
        val jpeg = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
            val retriever = android.media.MediaMetadataRetriever()
            try {
                retriever.setDataSource(context, uri)
                val width = retriever.extractMetadata(android.media.MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)?.toIntOrNull()
                    ?: return@withContext null
                val height = retriever.extractMetadata(android.media.MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)?.toIntOrNull()
                    ?: return@withContext null
                val ratio = minOf(1f, 360f / maxOf(width, height))
                val bitmap = if (android.os.Build.VERSION.SDK_INT >= 27) retriever.getScaledFrameAtTime(
                    0, android.media.MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                    (width * ratio).toInt().coerceAtLeast(1), (height * ratio).toInt().coerceAtLeast(1),
                ) else null
                bitmap ?: return@withContext null
                try {
                    val output = java.io.ByteArrayOutputStream()
                    if (!bitmap.compress(android.graphics.Bitmap.CompressFormat.JPEG, 77, output) ||
                        output.size() > 128 * 1024) null
                    else android.util.Base64.encodeToString(output.toByteArray(), android.util.Base64.NO_WRAP)
                } finally {
                    bitmap.recycle()
                }
            } catch (_: RuntimeException) {
                null
            } finally {
                runCatching { retriever.release() }
            }
        } ?: return
        requireCurrent(stamp)
        try {
            api().request("/media/contact-verification/$objectId/poster", "PUT", JSONObject().put("jpeg", jpeg))
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            // The attachment remains valid when the optional poster is unavailable.
        }
        requireCurrent(stamp)
    }

    internal suspend fun incomingContactInbox(): List<ContactInboxEntry> {
        val stamp = generation
        val ns = namespace
        val result = sessionTransport().request("/contacts").optJSONArray("requests") ?: JSONArray()
        requireCurrent(stamp)
        if (namespace != ns) throw CancellationException("CONTEXT_CHANGED")
        val incoming = pendingContactRequests(result)
        requests.clear()
        requests.addAll(incoming.map { it.second })
        return incoming.map { (record, request) ->
            ContactInboxEntry(request, contactVerification(record))
        }
    }

    internal suspend fun contactVerificationFile(requestId: String, attachment: ContactAttachment, thumbnail: Boolean): File? {
        val stamp = generation
        check(UUID.fromString(attachment.id).toString() == attachment.id)
        if (requests.none { it.id == requestId }) return null
        val poster = thumbnail && attachment.video
        val path = "/media/contact-verification/" + attachment.id + if (poster) "/poster" else ""
        val limit = if (poster) 128 * 1024 else (if (attachment.video) 64 else 20) * 1024 * 1024
        val bytes = api().download(path, limit).first
        var destination: File? = null
        try {
            requireCurrent(stamp)
            if (requests.none { it.id == requestId }) return null
            val cache = getApplication<Application>().cacheDir
            val suffix = if (poster) ".jpg" else android.webkit.MimeTypeMap.getSingleton()
                .getExtensionFromMimeType(attachment.contentType)?.let { ".$it" } ?: ".media"
            return kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
                File.createTempFile("contact-verification-", suffix, cache).also {
                    destination = it
                    it.writeBytes(bytes)
                }
            }.also { requireCurrent(stamp) }
        } catch (error: Throwable) {
            destination?.delete()
            throw error
        } finally {
            bytes.fill(0)
        }
    }

    fun resolveRequest(id: String, accept: Boolean, onResolved: () -> Unit = {}) = job {
        val stamp = generation
        api()
            .request(
                "/contacts/requests/$id/" + if (accept) "accept" else "reject",
                "POST",
                JSONObject(),
            )
        requireCurrent(stamp)
        requests.removeAll { it.id == id }
        try {
            refreshContacts()
        } finally {
            if (generation == stamp) onResolved()
        }
    }

    fun relationship(id: String, action: String) = job {
        val stamp = generation
        when (action) {
            "remove" -> api().request("/contacts/$id", "DELETE")
            "block" -> api().request("/blocks/$id", "PUT")
            "unblock" -> api().request("/blocks/$id", "DELETE")
            "reopen" -> {
                val ns = namespace
                val purpose = "reopen-$id"
                val op =
                    liveDb.messages().operation(ns, purpose)
                        ?: LocalOperation(
                                "$ns|$purpose",
                                ns,
                                purpose,
                                UUID.randomUUID().toString(),
                                "{}",
                                restoreEpoch = restoreEpoch,
                            )
                            .also { liveDb.messages().putOperation(it) }
                requireCurrent(stamp)
                api()
                    .request(
                        "/contacts/$id/reopen",
                        "POST",
                        JSONObject().put("requestId", op.requestId),
                    )
                requireCurrent(stamp)
                liveDb.messages().clearOperation(ns, purpose, op.requestId)
            }
        }
        requireCurrent(stamp)
        refreshContacts()
        refreshRelationship(id, stamp)
        infoKey = "saved"
    }

    private suspend fun refreshRelationship(id: String, stamp: Int) {
        val value = api().request("/contacts/$id/relationship")
        requireCurrent(stamp)
        require(value.getString("peerId") == id)
        relationships[id] =
            Relationship(
                value.getBoolean("blockedByMe"),
                value.getBoolean("friend"),
                value.getString("inboundGate"),
            )
    }

    fun loadRelationship(id: String) = job {
        refreshRelationship(id, generation)
    }

    fun refreshContactGroups() = viewModelScope.launch {
        val stamp = generation
        val ns = namespace
        val read = ++contactGroupRead
        if (userId.isBlank()) return@launch
        try {
            val current = mutableListOf<Conversation>()
            val transport = api()
            var cursor = ""
            do {
                val page = transport.request("/conversations/groups?limit=100&after=$cursor")
                requireCurrent(stamp)
                if (namespace != ns || read != contactGroupRead) return@launch
                val items = page.getJSONArray("items")
                for (index in 0 until items.length()) {
                    val value = items.getJSONObject(index)
                    require(value.optString("kind") == "group")
                    SyncWire.id(value.getString("id"))
                    current.add(conversation(value, Strings.text(language, "group")))
                }
                val next = page.getString("nextCursor")
                if (next.isNotEmpty()) {
                    SyncWire.id(next)
                    require(next > cursor)
                }
                cursor = next
            } while (cursor.isNotEmpty())
            contactGroupDirectory = current
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            // Keep the current authorized projection when the separate directory read is unavailable.
        }
    }

    fun create(title: String, members: List<String>, group: Boolean) = job {
        val stamp = generation
        val result =
                api()
                    .request(
                        "/conversations",
                        "POST",
                        JSONObject()
                            .put("kind", if (group) "group" else "direct")
                            .put("title", title)
                            .put("memberIds", JSONArray(members))
                            .put("requestId", UUID.randomUUID().toString()),
                    )
        requireCurrent(stamp)
        val id = result.getString("id")
        val confirmed = conversation(result, title)
        if (!group) {
            reload()
            requireCurrent(stamp)
            if (conversations.none { it.id == id }) conversations.add(0, confirmed)
            selectConversation(conversations.first { it.id == id })
            loadMessages(selected!!, loadDraft = true)
            return@job
        }
        require(confirmed.kind == "group" && confirmed.ownerId == userId && confirmed.sendAdmission.isNotBlank())
        try {
            reload()
        } finally {
            requireCurrent(stamp)
            contactGroupRead++
            contactGroupDirectory = listOf(confirmed) + (contactGroupDirectory ?: conversations).filter { it.kind == "group" && it.id != id }
            selectConversation(conversations.find { it.id == id } ?: confirmed)
        }
        loadMessages(selected!!, loadDraft = true)
    }

    fun loadMembers(more: Boolean = false, refreshRoles: Boolean = false) = job {
        val conversation = selected ?: return@job
        val stamp = generation
        if (refreshRoles && !more && conversation.kind == "group") {
            // Returning from governance must not expose earlier roles if the fresh read fails.
            members.clear()
            membersNext = ""
        }
        val cursor = if (more) membersNext else ""
        if (more && cursor.isEmpty()) return@job
        if (cursor.isNotEmpty()) SyncWire.id(cursor)
        val response =
            api().request("/conversations/${conversation.id}/members?limit=50" + if (cursor.isNotEmpty()) "&after=$cursor" else "")
        requireCurrent(stamp)
        if (selected?.id != conversation.id) return@job
        val next = response.optString("nextCursor")
        if (next.isNotEmpty()) SyncWire.id(next)
        require(next.isEmpty() || next != cursor)
        val items=response.getJSONArray("items"); require(items.length() <= 50)
        if (!more) members.clear()
        for (i in 0 until items.length()) { val row=person(items.getJSONObject(i));members.removeAll { it.id==row.id };members.add(row) }
        membersNext=next
    }

    fun groupChange(action: String, value: String = "", member: Person? = null) = job {
        val conversation = selected ?: return@job
        require(!conversation.readOnly) { "READ_ONLY" }
        val stamp = generation
        when (action) {
            "rename" ->
                api()
                    .request(
                        "/conversations/${conversation.id}",
                        "PATCH",
                        JSONObject().put("title", value),
                    )
            "transfer" -> error("GROUP_ORIGINAL_PERMISSION_REQUIRED")
            "add" ->
                api()
                    .request(
                        "/conversations/${conversation.id}/members",
                        "POST",
                        JSONObject().put("userId", value),
                    )
            "remove",
            "leave" -> {
                val who = member ?: members.find { it.id == userId } ?: error("MEMBERSHIP_REQUIRED")
                require(who.membershipGeneration.isNotBlank())
                api()
                    .request(
                        "/conversations/${conversation.id}/members/${who.id}?membershipGeneration=${who.membershipGeneration}",
                        "DELETE",
                    )
            }
        }
        requireCurrent(stamp)
        if (action == "leave") closeConversation()
        reload()
        if (selected != null) {
            val page = api().request("/conversations/${conversation.id}/members?limit=50")
            val items = page.getJSONArray("items")
            membersNext = page.optString("nextCursor")
            requireCurrent(stamp)
            members.clear()
            members.addAll((0 until items.length()).map { person(items.getJSONObject(it)) })
        }
    }

    fun voiceRecordingOwner(): VoiceRecordingOwner? {
        val conversation = selected ?: return null
        if (!foreground || conversation.readOnly || features["media"] != true || conversation.sendAdmission.isBlank() ||
            passwordChanges.blocked(sessions.session?.familyId.orEmpty()) ||
            ownDeletions.blocked(sessions.session?.familyId.orEmpty())) return null
        return VoiceRecordingOwner(namespace, conversation.id,
            ownerTag() + "|" + sessions.session?.familyId.orEmpty(),
            conversation.sendAdmission, conversation.membershipGeneration)
    }

    fun stableVoiceUploadOwner(): VoiceUploadOwner? {
        val native = sessions.session ?: return null
        if (native.userId != userId || native.deviceId != nativeDevice ||
            native.binding != sessionBinding()) return null
        return VoiceUploadOwner(namespace, profile, url, deployment, userId, native.deviceId, native.familyId, restoreEpoch)
    }

    fun mayResumeVoiceUpload(intent: VoiceUploadIntent): Boolean {
        val conversation = selected ?: return false
        return foreground && !intent.frozen && stableVoiceUploadOwner() == intent.source.owner &&
            conversation.id == intent.source.conversation && !conversation.readOnly &&
            conversation.sendAdmission == intent.source.admission && conversation.membershipGeneration == intent.source.membership &&
            features["media"] == true && !passwordChanges.blocked(sessions.session?.familyId.orEmpty()) &&
            !ownDeletions.blocked(sessions.session?.familyId.orEmpty())
    }

    private suspend fun loadVoiceUploads() {
        val listing = voiceUploadQueue.list()
        val owner = stableVoiceUploadOwner()
        voiceUploadEntries.clear()
        if (owner != null) voiceUploadEntries.addAll(listing.entries.filter { entry ->
            val stored = entry.intent?.source?.owner
            stored != null && stored.profile == owner.profile && stored.origin == owner.origin &&
                stored.deployment == owner.deployment && stored.user == owner.user
        })
        if (owner != null && (listing.unrecognized > 0 || listing.entries.any { it.problem.isNotEmpty() }))
            voiceUploadProblem = "VOICE_QUEUE_RECOVERY_REQUIRED"
    }

    fun reloadVoiceUploads() = job { voiceUploadProblem = ""; loadVoiceUploads() }

    fun cancelUnsubmittedVoiceUpload(id: String) = job {
        voiceUploadQueue.cancelUnsubmitted(id, checkNotNull(stableVoiceUploadOwner()))
        loadVoiceUploads()
    }

    private fun voiceUploadCoordinator(stamp: Int) = VoiceUploadCoordinator(voiceUploadQueue,
        { stableVoiceUploadOwner() }, { mayResumeVoiceUpload(it) }, { api() },
        local = { intent ->
            requireCurrent(stamp)
            liveDb.messages().one(intent.source.owner.namespace, intent.clientMsgId)
        },
        enqueue = { intent ->
            val row = intent.row()
            var outbound = row
            liveDb.withTransaction {
                requireCurrent(stamp)
                check(mayResumeVoiceUpload(intent)) { "VOICE_QUEUE_ORIGINAL_CHAT_REQUIRED" }
                voiceUploadQueue.assertNetworkAllowed(intent.requestId, intent.source.owner)
                val old = liveDb.messages().one(row.namespace, row.id)
                check(old == null || VoiceUploadRules.sameMessage(intent, old)) { "VOICE_QUEUE_OUTBOX_CHANGED" }
                if (old == null) liveDb.messages().enqueue(row)
                else outbound = old
                requireCurrent(stamp)
                check(mayResumeVoiceUpload(intent)) { "VOICE_QUEUE_ORIGINAL_CHAT_REQUIRED" }
                voiceUploadQueue.assertNetworkAllowed(intent.requestId, intent.source.owner)
            }
            chatVoiceDurations.remember(outbound, intent.durationMillis)
            outbound
        },
        accept = { intent, accepted ->
            requireCurrent(stamp)
            acceptOriginalResult(intent.row(), accepted, stamp)
        },
        submit = { row ->
            requireCurrent(stamp)
            submit(row)
        })

    fun actVoiceUpload(id: String, retryOriginal: Boolean): Job {
        voiceUploadWork?.cancel()
        val work = job {
            voiceUploadProblem = ""
            try { voiceUploadCoordinator(generation).act(id, retryOriginal) }
            catch (failure: Exception) { voiceUploadProblem = "VOICE_TASK_UNCONFIRMED"; throw failure }
            finally { loadVoiceUploads() }
        }
        voiceUploadWork = work
        return work
    }

    fun saveVoiceRecording(recording: VoiceRecordingUpload, durationMillis: Long, saved: () -> Unit, failed: () -> Unit): Job {
        voiceUploadWork?.cancel()
        val work = job {
            voiceUploadProblem = ""
            var durable = false
            try {
                val original = checkNotNull(voiceRecordingOwner())
                check(recording.lease.permits(original)) { "VOICE_CONTEXT_CHANGED" }
                val conversation = checkNotNull(selected)
                val replyId = reply?.id.orEmpty()
                val stamp = generation
                require(durationMillis > 0)
                val (name, mime, bytes) = VoiceRecordingFiles.read(getApplication<Application>(), recording)
                requireCurrent(stamp)
                check(recording.lease.permits(voiceRecordingOwner())) { "VOICE_CONTEXT_CHANGED" }
                enqueueAttachment(conversation, ChatFile(name, mime, bytes), replyId) {
                    durable = true
                    saved()
                }
            } catch (failure: Exception) {
                voiceUploadProblem = "VOICE_TASK_UNCONFIRMED"
                if (!durable) failed()
                throw failure
            } finally { loadVoiceUploads() }
        }
        voiceUploadWork = work
        return work
    }

    internal fun chatAlbumOwner(): ChatAlbumOwner? {
        val conversation = selected ?: return null
        val owner = stableVoiceUploadOwner() ?: return null
        val context = ChatAlbumOwner(owner, conversation)
        return context.takeIf(::mayUploadChatAlbum)
    }

    private fun mayUploadChatAlbum(owner: ChatAlbumOwner): Boolean {
        val active = selected ?: return false
        return foreground && stableVoiceUploadOwner() == owner.owner &&
            active.id == owner.conversation.id && !active.readOnly &&
            active.sendAdmission.isNotBlank() && active.sendAdmission == owner.conversation.sendAdmission &&
            active.membershipGeneration == owner.conversation.membershipGeneration &&
            features["media"] == true && features["send_admission"] == true &&
            !passwordChanges.blocked(owner.owner.family) && !ownDeletions.blocked(owner.owner.family)
    }

    internal fun refreshChatAlbum() {
        chatAlbumUploads.display(chatAlbumOwner())
    }

    internal fun selectAlbumVideo(uri: Uri, owner: ChatAlbumOwner) {
        if (mayUploadChatAlbum(owner)) upload(getApplication<Application>(), uri)
    }

    internal fun toggleAlbumVideo(video: ChatAlbumVideo) = chatAlbumUploads.toggle(video)

    private suspend fun enqueueChatAlbum(video: ChatAlbumVideo, owner: ChatAlbumOwner, attachment: String) {
        val stamp = generation
        val ns = owner.owner.namespace
        val conversation = owner.conversation
        check(mayUploadChatAlbum(owner))
        val row = MessageRow(
            "$ns|${video.id}", ns, conversation.id, video.id, video.id, owner.owner.user,
            "video", video.name, attachment, "", "pending",
            restoreEpoch = owner.owner.epoch,
            membershipGeneration = conversation.membershipGeneration,
            sendAdmission = conversation.sendAdmission,
        )
        liveDb.withTransaction {
            check(mayUploadChatAlbum(owner))
            val old = liveDb.messages().one(ns, row.id)
            check(old == null || old.clientMsgId == row.clientMsgId &&
                old.attachmentId == row.attachmentId && old.conversationId == row.conversationId)
            if (old == null) liveDb.messages().enqueue(row)
            check(mayUploadChatAlbum(owner))
        }
        refreshVisible(conversation, ns, stamp)
        viewModelScope.launch {
            try {
                submit(row)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (failure: Exception) {
                showFailure(failure)
            }
        }
    }

    fun upload(context: Context, uri: Uri) = job {
        val conversation = checkNotNull(selected)
        val stamp = generation
        val replyId = reply?.id.orEmpty()
        val (name, mime, bytes) = try {
            readAsset(context, uri, chatFileLimit)
        } catch (error: IllegalArgumentException) {
            if (error.message == "ATTACHMENT_LIMIT") error("E2EE_FILE_LIMIT")
            throw error
        }
        requireCurrent(stamp)
        enqueueAttachment(conversation, ChatFile(name, mime, bytes), replyId)
    }

    private suspend fun enqueueAttachment(conversation: Conversation, file: ChatFile, replyId: String,
        saved: () -> Unit = {}) {
        val stamp = generation
        val ns = namespace
        require(selected == conversation && !conversation.readOnly && conversation.sendAdmission.isNotBlank())
        verifyEpoch()
        requireCurrent(stamp)
        require(features["media"] == true && features["e2ee_jim1"] == true) { "E2EE_REQUIRED" }
        val id = UUID.randomUUID().toString()
        val wire = encryptedChat().seal(api(), conversation, id, "", file)
        requireSendBoundary(ns, stamp)
        require(selected == conversation && namespace == ns)
        val row = MessageRow(
            "$ns|$id", ns, conversation.id, id, id, userId, "text", wire, "", replyId, "pending",
            restoreEpoch = restoreEpoch, membershipGeneration = conversation.membershipGeneration,
            sendAdmission = conversation.sendAdmission,
        )
        liveDb.messages().enqueue(row)
        saved()
        requireCurrent(stamp)
        if (reply?.id == replyId) reply = null
        refreshVisible(conversation, ns, stamp)
        submit(row, checkOriginal = false)
    }

    fun download(row: MessageRow, ready: (File, String) -> Unit) = job {
        require(row.namespace == namespace)
        require(!row.retracted && !row.contentUnavailable && !row.forwardUnavailable)
        val stamp = generation
        verifyEpoch()
        requireCurrent(stamp)
        val ns = namespace
        val storageGuard = syncStore.projectionGuard(ns)
        val revision = ++projectionRevision
        if (row.forwarded) {
            forwardProjectionRequests[row.id] = revision
            verifiedForwards.remove(row.id)
            clearForwardSidecar(namespace, row.id)
            selected?.let { refreshVisible(it, namespace, stamp) }
        }
        val current =
            if (row.forwarded) {
                val projected =
                    try {
                        message(api().request("/messages/${row.id}"), namespace, restoreEpoch)
                    } catch (e: Exception) {
                        if (e is CancellationException) throw e
                        requireCurrent(stamp)
                        clearDerivedForwards(listOf(row), stamp)
                        throw e
                    }
                projected.also {
                    requireCurrent(stamp)
                    require(it.id == row.id && it.conversationId == row.conversationId)
                    require(forwardProjectionRequests[row.id] == revision) {
                        "FORWARD_QUALIFICATION_UNAVAILABLE"
                    }
                    synchronization.withLock {
                        requireCurrent(stamp)
                        val cursor =
                            liveDb.messages().state(namespace, row.conversationId)?.cursor
                                ?: "$restoreEpoch:0"
                        liveDb
                            .messages()
                            .page(
                                namespace,
                                row.conversationId,
                                restoreEpoch,
                                cursor,
                                listOf(it),
                                userId,
                                true,
                            )
                    }
                    require(forwardProjectionRequests[row.id] == revision) {
                        "FORWARD_QUALIFICATION_UNAVAILABLE"
                    }
                    verifiedForwards[it.id] = it
                    selected?.let { selected -> refreshVisible(selected, namespace, stamp) }
                }
            } else row
        require(!current.retracted && !current.contentUnavailable && !current.forwardUnavailable)
        val path =
            if (current.forwarded) Forwarding.attachmentPath(url, current.id, current.attachmentURL)
            else {
                require(current.attachmentId.isNotBlank())
                "/media/" + current.attachmentId
            }
        val dir = File(getApplication<Application>().cacheDir, "Attachments/" + Isolation.digest(ns)).apply { mkdirs() }
        val file = File(dir, Isolation.digest(row.id) + ".bin")
        val mime =
            try {
                if (current.type == "video") {
                    api().downloadChatMedia(path, file, ChatMediaKind.Video)
                } else {
                    val (bytes, mime) = api().download(path)
                    requireCurrent(stamp)
                    file.outputStream().use { it.write(bytes) }
                    mime
                }
            } catch (e: Exception) {
                if (e is CancellationException) throw e
                requireCurrent(stamp)
                if (row.forwarded) clearDerivedForwards(listOf(current), stamp)
                throw e
            }
        val stored = liveDb.messages().one(ns, row.id)
        if (generation != stamp || namespace != ns || syncStore.projectionGuard(ns) != storageGuard || stored?.retracted == true) {
            file.delete()
            throw CancellationException("SYNC_LOCAL_RESTRICTION_CHANGED")
        }
        ready(file, mime)
    }

    internal suspend fun chatVoiceDuration(row: MessageRow): Long? {
        val ns = namespace
        val stamp = generation
        if (row.namespace != ns || row.type !in setOf("audio", "voice") || row.forwarded ||
            row.retracted || row.forwardUnavailable || row.contentUnavailable ||
            selected?.id != row.conversationId || !runCatching { SyncWire.id(row.attachmentId) }.isSuccess
        ) return null
        val guard = syncStore.projectionGuard(ns)
        if (guard?.ready == false) return null
        suspend fun current(): Boolean {
            val stored = liveDb.messages().one(ns, row.id) ?: return false
            return namespace == ns && generation == stamp && selected?.id == row.conversationId &&
                syncStore.projectionGuard(ns) == guard && stored.conversationId == row.conversationId &&
                stored.attachmentId == row.attachmentId && !stored.retracted && !stored.contentUnavailable &&
                !stored.forwardUnavailable && !stored.forwarded
        }
        if (!current()) return null
        val duration = chatVoiceDurations.cached(row) ?: findRecordedVoiceDuration(row) ?:
            if (row.state == "received") {
                chatVoiceDurations.fromAttachment(api(), row, getApplication<Application>().cacheDir, ::current)
            } else null
        if (duration == null || !current()) return null
        chatVoiceDurations.remember(row, duration)
        return duration
    }

    private suspend fun findRecordedVoiceDuration(row: MessageRow): Long? {
        val owner = stableVoiceUploadOwner() ?: return null
        if (row.senderId != owner.user || !row.text.startsWith("voice-") || !row.text.endsWith(".m4a"))
            return null
        val id = row.text.removePrefix("voice-").removeSuffix(".m4a")
        val intent = try {
            voiceUploadQueue.get(SyncWire.id(id))
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            return null
        }
        return intent.durationMillis.takeIf {
            !intent.frozen && intent.source.owner == owner && intent.clientMsgId == row.clientMsgId &&
                intent.source.conversation == row.conversationId && intent.objectId == row.attachmentId
        }
    }

    internal suspend fun chatVideoPoster(row: MessageRow): android.graphics.Bitmap? {
        val ns = namespace
        val stamp = generation
        if (row.namespace != ns || row.type != "video" || row.forwarded || row.retracted ||
            row.forwardUnavailable || row.contentUnavailable ||
            !runCatching { SyncWire.id(row.attachmentId) }.isSuccess
        ) return null
        val guard = syncStore.projectionGuard(ns)
        val path = "/media/" + row.attachmentId
        val transport = api()
        val local = chatAlbumOwner()?.takeIf {
            row.conversationId == it.conversation.id && row.senderId == it.owner.user &&
                runCatching { SyncWire.id(row.clientMsgId) }.isSuccess
        }?.let { chatAlbumUploads.localPoster(it, row.clientMsgId) }
        val poster = kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
            local?.takeIf { it.isFile }?.let {
                android.graphics.BitmapFactory.decodeFile(it.path)?.let { bitmap -> return@withContext bitmap }
            }
            if (row.state != "received") return@withContext null
            try {
                val (bytes, mime) = transport.download("$path/poster", 512 * 1024)
                if (mime.substringBefore(';') == "image/jpeg") {
                    android.graphics.BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                } else null
            } catch (error: ApiFailure) {
                if (error.status != 404) throw error
                // Videos sent by earlier clients do not have an uploaded poster.
                val file = File.createTempFile("chat-video-frame-", ".video", getApplication<Application>().cacheDir)
                try {
                    transport.downloadChatMedia(path, file, ChatMediaKind.Video)
                    videoFirstFrame(file)
                } finally {
                    file.delete()
                }
            }
        }
        val stored = liveDb.messages().one(ns, row.id)
        if (namespace != ns || generation != stamp || syncStore.projectionGuard(ns) != guard ||
            guard?.ready == false || stored?.attachmentId != row.attachmentId || stored.retracted || stored.contentUnavailable
        ) return null
        return poster
    }

    suspend fun image(path: String): ByteArray? {
        if (token.isBlank()) return null
        val stamp = generation
        val result = api().download(path, 2 * 1024 * 1024).first
        requireCurrent(stamp)
        return result
    }

    fun updateProfile(name: String? = null, signature: String? = null, address: String? = null) = job {
        val stamp = generation
        val body = JSONObject()
        name?.let { body.put("displayName", it) }
        signature?.let { body.put("signature", it) }
        address?.let { body.put("address", it) }
        val user = api().request("/me", "PATCH", body)
        requireCurrent(stamp)
        me = person(user)
        infoKey = "saved"
    }

    suspend fun avatarFrames(): List<String> {
        if (token.isBlank() || features["avatars"] != true) return emptyList()
        val stamp = generation
        val items = api().request("/me/avatar/history").getJSONArray("items")
        requireCurrent(stamp)
        return List(items.length()) { items.getJSONObject(it) }
            .map { item ->
                item.optString("avatarURL").takeIf { item.optString("contentType").startsWith("image/") }
                    ?: item.optString("avatarThumbnailURL")
            }.filter(String::isNotBlank).distinct()
    }

    internal suspend fun issueProfileQR(): ProfileQR {
        val stamp = generation
        val instance = deployment
        val result = api().request("/me/profile-code", "POST", JSONObject().put("purpose", "contact"))
        requireCurrent(stamp)
        val link = "jobsim://profile-code/contact/$instance/" + result.getString("code")
        require(ProfileQR.token(link, instance) != null)
        return ProfileQR(link, java.time.Instant.parse(result.getString("expiresAt")).toEpochMilli())
    }

    fun resolveProfileQR(link: String, show: (Person) -> Unit) = job {
        val stamp = generation
        val code = requireNotNull(ProfileQR.token(link, deployment)) { "PROFILE_CODE_UNAVAILABLE" }
        val result = api().request("/me/profile-code/resolve", "POST",
            JSONObject().put("purpose", "contact").put("code", code))
        requireCurrent(stamp)
        show(person(result))
    }

    internal fun cancelAvatarUpload(expected: Job) {
        if (avatarUpload !== expected || !expected.isActive) return
        explicitlyCancelledAvatar = expected
        expected.cancel()
    }

    fun publishAvatar(context: Context, uri: Uri? = null) = job {
        require(features["avatars"] == true)
        val flight = currentCoroutineContext().job
        val ns = namespace
        val stamp = generation
        var source: File? = null
        var requestId: String? = null
        var recorded = false
        var submitted = false
        val transport = api()
        try {
            var op = liveDb.messages().operation(ns, "avatar")
            requireCurrent(stamp)
            if (op != null && JSONObject(op.payload).optBoolean("cancelRequested")) {
                reconcileAvatarCancellation(op, transport, stamp)
                return@job
            }
            submitted = op != null
            avatarUpload = flight
            if (op == null) {
                requireNotNull(uri)
                val id = UUID.randomUUID().toString()
                val dir = File(context.noBackupFilesDir, "AvatarSources/" + Isolation.digest(ns))
                val file = File(dir, id)
                requestId = id
                source = file
                val mime = stageAvatarSource(context, uri, file)
                requireCurrent(stamp)
                val payload = JSONObject()
                    .put("name", "avatar." + mime.substringAfter('/'))
                    .put("mime", mime)
                    .put("expectedVersion", me?.profileVersion ?: "1")
                op = LocalOperation("$ns|avatar", ns, "avatar", id, payload.toString(),
                    file.absolutePath, restoreEpoch)
                liveDb.messages().putOperation(op)
            }
            recorded = true
            requireCurrent(stamp)
            pendingAvatar = op
            require(op.restoreEpoch == restoreEpoch)
            requestId = op.requestId
            val file = File(op.filePath)
            source = file
            val payload = JSONObject(op.payload)
            val bytes = withContext(Dispatchers.IO) { file.readBytes() }
            val result = try {
                submitted = true
                transport.upload(payload.getString("name"), payload.getString("mime"), bytes, "/me/avatar",
                    mapOf("requestId" to op.requestId, "expectedVersion" to payload.getString("expectedVersion")))
            } finally {
                bytes.fill(0)
            }
            requireCurrent(stamp)
            if (result.optString("status") in listOf("applied", "cancelled", "superseded")) {
                val user = api().request("/me")
                requireCurrent(stamp)
                me = person(user)
                liveDb.messages().clearOperation(ns, "avatar", op.requestId)
                pendingAvatar = null
                file.delete()
                infoKey = "saved"
            } else infoKey = "pending"
        } catch (failure: Exception) {
            currentCoroutineContext().ensureActive()
            throw failure
        } finally {
            try {
                if (flight === explicitlyCancelledAvatar) {
                    val id = requestId
                    withContext(NonCancellable) {
                        val store = liveDb.messages()
                        val original = if (id == null) null else store.operation(ns, "avatar")?.takeIf { it.requestId == id }
                        if (submitted && original != null) {
                            val cancellation = JSONObject(original.payload).put("cancelRequested", true).toString()
                            store.markAvatarCancellation(ns, original.requestId, cancellation)
                            source?.delete()
                            if (stamp == generation) {
                                pendingAvatar = original.copy(payload = cancellation)
                                reconcileAvatarCancellation(original, transport, stamp)
                            }
                        } else {
                            if (id != null) store.clearOperation(ns, "avatar", id)
                            source?.delete()
                            if (stamp == generation) pendingAvatar = null
                        }
                    }
                } else if (!recorded && requestId != null) {
                    // A Room insert may have committed just before coroutine cancellation.
                    withContext(NonCancellable) {
                        if (liveDb.messages().operation(ns, "avatar")?.requestId != requestId) source?.delete()
                    }
                }
            } finally {
                if (explicitlyCancelledAvatar === flight) explicitlyCancelledAvatar = null
                if (avatarUpload === flight) avatarUpload = null
            }
        }
    }

    internal fun cancelPendingAvatar(id: String) = job {
        val ns = namespace
        val stamp = generation
        val original = liveDb.messages().operation(ns, "avatar") ?: return@job
        requireCurrent(stamp)
        if (original.requestId != id || original.restoreEpoch != restoreEpoch) return@job
        val cancellation = JSONObject(original.payload).put("cancelRequested", true).toString()
        liveDb.messages().markAvatarCancellation(ns, id, cancellation)
        requireCurrent(stamp)
        pendingAvatar = original.copy(payload = cancellation)
        reconcileAvatarCancellation(original, api(), stamp)
    }

    private suspend fun reconcileAvatarCancellation(op: LocalOperation, transport: Api, stamp: Int) {
        requireCurrent(stamp)
        require(namespace == op.namespace && restoreEpoch == op.restoreEpoch)
        if (op.filePath.isNotBlank()) File(op.filePath).delete()
        val path = "/me/avatar/operations/" + op.requestId
        val result = try {
            transport.request(path, "DELETE")
        } catch (failure: ApiFailure) {
            if (failure.status !in listOf(404, 405)) throw failure
            try {
                transport.request(path)
            } catch (absent: ApiFailure) {
                if (absent.status != 404) throw absent
                null
            }
        }
        requireCurrent(stamp)
        if (result != null) {
            require(result.optString("operationId") == op.requestId)
            if (result.optString("status") !in listOf("cancelled", "superseded", "applied")) {
                infoKey = "pending"
                return
            }
            result.optJSONObject("user")?.let {
                val currentUser = person(it)
                if (currentUser.id == userId) me = currentUser
            }
        }
        liveDb.messages().clearOperation(op.namespace, "avatar", op.requestId)
        requireCurrent(stamp)
        pendingAvatar = null
    }

    fun inspectAvatar() = job {
        val ns = namespace
        val stamp = generation
        val op = liveDb.messages().operation(ns, "avatar") ?: return@job
        if (JSONObject(op.payload).optBoolean("cancelRequested")) {
            reconcileAvatarCancellation(op, api(), stamp)
            return@job
        }
        val result = api().request("/me/avatar/operations/" + op.requestId)
        requireCurrent(stamp)
        if (result.optString("status") in listOf("applied", "cancelled", "superseded")) {
            val user = api().request("/me")
            requireCurrent(stamp)
            me = person(user)
            liveDb.messages().clearOperation(ns, "avatar", op.requestId)
            pendingAvatar = null
            File(op.filePath).delete()
        }
    }

    fun loadReports() = job {
        val stamp = generation
        val a = api().request("/reports").optJSONArray("items") ?: JSONArray()
        requireCurrent(stamp)
        reports.clear()
        for (i in 0 until a.length()) {
            val r = a.getJSONObject(i)
            reports.add(
                ReportRecord(
                    r.getString("id"),
                    r.getString("targetId"),
                    r.getString("state"),
                    r.getString("reason"),
                )
            )
        }
    }

    fun report(type: String, target: String, reason: String) = job {
        require(features["reports"] == true)
        require(reason.isNotBlank() && reason.codePointCount(0, reason.length) <= 1000)
        val ns = namespace
        val stamp = generation
        var op = liveDb.messages().operation(ns, "report")
        val payload =
            JSONObject().put("targetType", type).put("targetId", target).put("reason", reason)
        if (op == null) {
            op =
                LocalOperation(
                    ns + "|report",
                    ns,
                    "report",
                    UUID.randomUUID().toString(),
                    payload.toString(),
                    restoreEpoch = restoreEpoch,
                )
            liveDb.messages().putOperation(op)
            pendingReport = op
        } else
            require(JSONObject(op.payload).toString() == payload.toString()) {
                "ORIGINAL_REPORT_PENDING"
            }
        api().request("/reports", "POST", JSONObject(op.payload).put("requestId", op.requestId))
        requireCurrent(stamp)
        liveDb.messages().clearOperation(ns, "report", op.requestId)
        pendingReport = null
        infoKey = "saved"
    }

    fun codes(password: String) = job {
        val stamp = generation
        val a =
            api()
                .request(
                    "/auth/recovery-codes",
                    "POST",
                    JSONObject()
                        .put("password", password)
                        .put("requestId", UUID.randomUUID().toString()),
                )
                .optJSONArray("codes") ?: JSONArray()
        requireCurrent(stamp)
        recoveryCodes = (0 until a.length()).map { a.getString(it) }
    }

    fun loadDevices() = job {
        val stamp = generation
        val a = api().request("/auth/sessions").optJSONArray("items") ?: JSONArray()
        requireCurrent(stamp)
        devices.clear()
        for (i in 0 until a.length()) {
            val d = a.getJSONObject(i)
            devices.add(
                DeviceSession(
                    d.optString("deviceId", d.optString("id")),
                    d.optString("deviceName", d.optString("name")),
                )
            )
        }
    }

    fun revokeDevice(id: String) = job {
        val stamp = generation
        val current = sessions.session
        val ownDevice = current?.deviceId ?: api().request("/auth/context").getString("deviceId")
        requireCurrent(stamp)
        api().request("/auth/sessions/$id", "DELETE")
        requireCurrent(stamp)
        if (ownDevice == id) {
            if (current != null) sessions.clearKnown(current) else sessions.clearLegacy(sessionBinding(), token)
            clearIdentity()
        } else devices.removeAll { it.id == id }
    }

    internal fun removeSavedAccount(account: SavedAccount) {
        if (busy || account.binding == sessionBinding() || account !in savedAccounts) return
        saveAccounts(accountRecords.map { if (it == account) it.copy(visible = false) else it })
    }

    internal fun switchSavedAccount(account: SavedAccount) = job(onFailure = { failure ->
        if (failure !is CancellationException) {
            errorCode = (failure as? ApiFailure)?.code ?: failure.message.orEmpty()
            errorKey = if (failure is SessionVerificationRequired || failure is ApiFailure && failure.status == 401 ||
                errorCode == "SAVED_ACCOUNT_UNAVAILABLE" || errorCode == "SESSION_BINDING_CHANGED") {
                "savedAccountUnavailable"
            } else "failure"
        }
    }) {
        if (account.binding == sessionBinding() || account !in savedAccounts || userId.isBlank())
            return@job
        val stamp = generation
        val binding = account.binding
        verifyEpoch()
        requireCurrent(stamp)
        val tag = ownerTag()
        val trustedCa = caBytes?.copyOf()
        val targetPasswordRows = passwordChanges.savedRows(binding.profile, binding.origin, binding.deployment)
        val targetDeletionRows = ownDeletions.savedRows(binding.profile, binding.origin, binding.deployment)
        requireCurrent(stamp)
        if (features["auth_refresh"] == true) {
            val coordinator = newSessionCoordinator()
            try {
                val candidate = coordinator.restore(binding, tag) ?: error("SAVED_ACCOUNT_UNAVAILABLE")
                require(candidate.userId == account.userId &&
                    targetPasswordRows.none { it.family == candidate.familyId && OwnPasswordRules.blocked(it) } &&
                    targetDeletionRows.none { it.meta.family == candidate.familyId && OwnDeletionRules.blocked(it) }
                ) { "SAVED_ACCOUNT_UNAVAILABLE" }
                val transport = SessionApi(binding, coordinator,
                    { credential -> makeApi(binding.origin, credential, trustedCa) }, { throw it }, trustedCa)
                val context = transport.request("/auth/context")
                requireCurrent(stamp)
                val active = coordinator.capture()?.let(coordinator::requireCurrent) ?: error("SAVED_ACCOUNT_UNAVAILABLE")
                validateNativeContext(context, active)
                publishSession(active, coordinator)
            } finally {
                if (sessions !== coordinator) coordinator.forgetMemory()
            }
        } else {
            val credential = withContext(Dispatchers.IO) { vault.loadLegacy(binding.profile) }
                ?: error("SAVED_ACCOUNT_UNAVAILABLE")
            val context = makeApi(binding.origin, credential, trustedCa).request("/auth/context")
            requireCurrent(stamp)
            val user = context.getJSONObject("user")
            require(context.getString("restoreEpoch") == binding.epoch && user.getString("id") == account.userId) {
                "SAVED_ACCOUNT_UNAVAILABLE"
            }
            publishLegacy(binding, credential, user)
        }
        applySecurityRows(targetPasswordRows, targetDeletionRows)
        try {
            me = person(api().request("/me"))
            reload()
        } catch (failure: Exception) {
            showFailure(failure)
        }
    }

    fun logout(removeSavedEntry: Boolean = false) = job {
        val stamp = generation
        val binding = sessionBinding()
        val current = sessions.session
        if (token.isNotBlank()) api().request("/auth/logout", "POST", JSONObject())
        requireCurrent(stamp)
        if (current != null) sessions.clearKnown(current) else sessions.clearLegacy(binding, token)
        if (removeSavedEntry) saveAccounts(accountRecords.map {
            if (it.binding == binding) it.copy(visible = false) else it
        })
        clearIdentity()
        loadAuthenticationState()
    }

    override fun onCleared() {
        personalExports.reset()
        sessions.forgetMemory()
        liveDb.close()
        super.onCleared()
    }
}
