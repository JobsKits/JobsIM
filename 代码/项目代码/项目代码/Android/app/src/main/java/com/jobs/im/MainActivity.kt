package com.jobs.im

import android.animation.ValueAnimator
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.keyframes
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.Send
import androidx.compose.material.icons.filled.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.core.view.WindowCompat
import androidx.lifecycle.viewmodel.compose.viewModel
import kotlin.math.roundToInt
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent { JobsIM() }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun JobsIM(model: ChatModel = viewModel()) {
    val dark = MobileSettings.isDark(model.theme, isSystemInDarkTheme())
    val colors =
        if (dark)
            darkColorScheme(
                primary = Color(0xFF83CFB6),
                onPrimary = Color(0xFF102B20),
                primaryContainer = Color(0xFF253A31),
                onPrimaryContainer = Color(0xFFEAF0EB),
                onSecondaryContainer = Color(0xFFEAF0EB),
                secondary = Color(0xFF83CFB6),
                onSecondary = Color(0xFF102B20),
                secondaryContainer = Color(0xFF253A31),
                surfaceContainer = Color(0xFF1A241F),
                surfaceContainerHigh = Color(0xFF233129),
                surfaceContainerHighest = Color(0xFF2D3C33),
                surfaceContainerLow = Color(0xFF171F1A),
                surfaceContainerLowest = Color(0xFF0E1410),
                background = Color(0xFF121615),
                surface = Color(0xFF1A201D),
                onSurface = Color(0xFFEAF0EB),
                onSurfaceVariant = Color(0xFFBFCBC3),
                outline = Color(0xFF8D9A91),
                outlineVariant = Color(0xFF46554B),
            )
        else
            lightColorScheme(
                primary = Color(0xFF246F5B),
                onPrimary = Color.White,
                primaryContainer = Color(0xFFDCEDE4),
                onPrimaryContainer = Color(0xFF18251F),
                onSecondaryContainer = Color(0xFF18251F),
                background = Color(0xFFFAF9F5),
                surface = Color(0xFFFAF9F5),
                onSurface = Color(0xFF18251F),
                onSurfaceVariant = Color(0xFF46564C),
                outline = Color(0xFF728277),
                outlineVariant = Color(0xFFC3CEC4),
                secondaryContainer = Color(0xFFDCEDE4),
                surfaceContainer = Color(0xFFF0F2EB),
                surfaceContainerHigh = Color(0xFFEEF1E9),
                surfaceContainerHighest = Color(0xFFE7ECE3),
                surfaceContainerLow = Color(0xFFF4F5EF),
                surfaceContainerLowest = Color(0xFFFFFFFF),
                secondary = Color(0xFF246F5B),
                onSecondary = Color.White,
            )
    val activity = LocalContext.current as? ComponentActivity
    SideEffect {
        activity?.let {
            WindowCompat.getInsetsController(it.window, it.window.decorView).apply {
                isAppearanceLightStatusBars = !dark
                isAppearanceLightNavigationBars = !dark
            }
        }
    }
    DisposableEffect(activity) {
        val observer =
            androidx.lifecycle.LifecycleEventObserver { _, event ->
                if (event == androidx.lifecycle.Lifecycle.Event.ON_START) model.onForeground(true)
                else if (event == androidx.lifecycle.Lifecycle.Event.ON_STOP)
                    model.onForeground(false)
            }
        activity?.lifecycle?.addObserver(observer)
        onDispose { activity?.lifecycle?.removeObserver(observer) }
    }
    val density = LocalDensity.current
    CompositionLocalProvider(
        LocalDensity provides Density(density.density, density.fontScale * model.font)
    ) {
        MaterialTheme(
            colorScheme = colors,
            typography = jobsIMTypography,
            shapes = Shapes(small = RoundedCornerShape(10.dp)),
        ) {
            Surface(Modifier.fillMaxSize()) { Home(model) }
            RegistrationBinding(model)
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Home(model: ChatModel) {
    fun t(key: String) = Strings.text(model.language, key)
    var tab by remember { mutableIntStateOf(0) }
    val dock = remember(model.storageNamespace) { ChatDock() }
    val dismissed by key(model.storageNamespace, model.userId) {
        remember { model.tabUnreadAfterDismissal() }.collectAsState(initial = null)
    }
    val cursors = remember(dismissed) { dismissed?.associateBy { it.conversationId } }
    fun badge(id: String, raw: Int) = if (cursors == null) 0 else cursors[id]?.remaining(raw) ?: raw
    fun manual(id: String): Boolean {
        val generation = model.manualUnreadGeneration(id) ?: return false
        return cursors != null && cursors[id]?.manualGeneration != generation
    }
    LaunchedEffect(model.userId) { if (model.userId.isBlank()) tab = 0 }
    val authenticationVisible = model.addingAccount || model.userId.isBlank() && tab != 2
    val settingsList = rememberLazyListState()
    var requestInbox by remember(model.storageNamespace) { mutableStateOf(false) }
    var groupDirectoryOpen by remember(model.storageNamespace) { mutableStateOf(false) }
    var profileQR by remember(model.storageNamespace) { mutableStateOf(false) }
    var scanner by remember(model.storageNamespace) { mutableStateOf(false) }
    var connection by remember { mutableStateOf(false) }
    var newChat by remember { mutableStateOf(false) }
    var query by remember { mutableStateOf("") }
    val input = model.draft
    var person by remember(model.storageNamespace) { mutableStateOf<Person?>(null) }
    var scannedCode by remember(model.storageNamespace) { mutableStateOf<String?>(null) }
    var details by remember { mutableStateOf(false) }
    var migrationHistory by remember { mutableStateOf(false) }
    var edit by remember { mutableStateOf<MessageRow?>(null) }
    var editing by remember { mutableStateOf("") }
    var lookup by remember { mutableStateOf<String?>(null) }
    var mentions by remember { mutableStateOf(false) }
    var shareLocation by remember(model.storageNamespace, model.selected?.id) { mutableStateOf(false) }
    var announcementSource by remember { mutableStateOf<MessageRow?>(null) }
    val selected = model.selected
    val messageList = remember(model.storageNamespace, selected?.id) { LazyListState() }
    var positioned by remember(messageList) { mutableStateOf(false) }
    var albumPickerOwner by remember { mutableStateOf<ChatAlbumOwner?>(null) }
    var pickedAlbum by remember { mutableStateOf<Pair<android.net.Uri, ChatAlbumOwner>?>(null) }
    val album = rememberLauncherForActivityResult(ActivityResultContracts.PickVisualMedia()) { uri ->
        val owner = albumPickerOwner
        albumPickerOwner = null
        if (uri != null && owner != null) pickedAlbum = uri to owner
    }
    LaunchedEffect(pickedAlbum, model.foreground) {
        val selection = pickedAlbum
        if (selection != null && model.foreground) {
            pickedAlbum = null
            model.selectAlbumVideo(selection.first, selection.second)
        }
    }
    val canRetryChatConnection = !authenticationVisible && selected != null && model.chatConnectionFailed
    val listedChats = if (selected == null && tab == 0) model.listedConversations() else emptyList()
    val canEditChats = listedChats.isNotEmpty() && model.selfState.enabled
    var editingChats by remember(model.storageNamespace) { mutableStateOf(false) }
    var chatToChange by remember(model.storageNamespace) { mutableStateOf<Conversation?>(null) }
    LaunchedEffect(canEditChats) {
        if (!canEditChats) {
            editingChats = false
            chatToChange = null
        }
    }
    val visibleMessages = model.messages.filter { query.isBlank() || it.text.contains(query, true) }
    LaunchedEffect(messageList) {
        if (selected == null) return@LaunchedEffect
        val last = snapshotFlow { model.messages.lastIndex }.first { it >= 0 }
        if (query.isBlank() && model.focusRequest.isEmpty() && model.focusedMessage.isEmpty()) {
            messageList.scrollToItem(last)
        }
        positioned = true
    }
    val albumVideos = model.chatAlbumVideos.filter { query.isBlank() || it.name.contains(query, true) }
    val albumTail = albumVideos.lastOrNull()?.id
    LaunchedEffect(model.storageNamespace, selected?.id, selected?.sendAdmission,
        selected?.membershipGeneration, model.foreground, model.features["media"]) {
        model.refreshChatAlbum()
    }
    LaunchedEffect(selected?.id, albumTail) {
        if (albumTail != null) messageList.scrollToItem(visibleMessages.size + albumVideos.lastIndex)
    }
    val displayedMessageKeys by remember(messageList) {
        derivedStateOf { messageList.layoutInfo.visibleItemsInfo.map { it.key }.toSet() }
    }
    val receiptIds = visibleMessages.filter {
        it.key in displayedMessageKeys && it.senderId == model.userId && it.state == "received" && !it.retracted
    }.map { it.id }.distinct().take(200)
    val readIds by produceState(emptySet<String>(), model.storageNamespace, selected, receiptIds, model.foreground) {
        value = emptySet()
        if (selected != null && model.foreground && receiptIds.isNotEmpty()) {
            while (true) {
                value = model.peerReadReceipts(selected, receiptIds)
                kotlinx.coroutines.delay(5000)
            }
        }
    }
    val focusManager = LocalFocusManager.current
    val keyboard = LocalSoftwareKeyboardController.current
    var emojiOpen by remember(model.storageNamespace, selected?.id) { mutableStateOf(false) }
    var toolsOpen by remember(model.storageNamespace, selected?.id) { mutableStateOf(false) }
    var videoCall by remember(model.storageNamespace, selected?.id) { mutableStateOf<VideoCallTarget?>(null) }
    var shownIncoming by remember(model.storageNamespace) { mutableStateOf("") }
    val callSupported = remember { videoWebViewSupported() }
    val canCall = callSupported && selected?.let(model::videoCallEligible) == true
    val recentEmoji = rememberRecentEmoji(model)
    BackHandler(enabled = emojiOpen) { emojiOpen = false }
    BackHandler(enabled = toolsOpen) { toolsOpen = false }
    LaunchedEffect(model.foreground) {
        if (!model.foreground) {
            emojiOpen = false
            toolsOpen = false
            videoCall = null
        }
    }
    LaunchedEffect(model.storageNamespace, model.foreground, model.features["video_calls"], videoCall) {
        if (callSupported && model.foreground && model.features["video_calls"] == true && videoCall == null) {
            while (true) {
                val incoming = try {
                    model.incomingVideoCall()
                } catch (error: Exception) {
                    if (error is CancellationException) throw error
                    null
                }
                if (incoming != null && incoming.first != shownIncoming) {
                    shownIncoming = incoming.first
                    emojiOpen = false
                    toolsOpen = false
                    videoCall = VideoCallTarget(incoming.second, incoming.first)
                    break
                }
                delay(3000)
            }
        }
    }
    LaunchedEffect(messageList, positioned, model.foreground, model.selfObservationRevision, model.selfState.enabled) {
        if (!positioned || !model.foreground || !model.selfState.enabled || selected == null) return@LaunchedEffect
        snapshotFlow {
            val layout = messageList.layoutInfo
            layout.visibleItemsInfo.filter {
                it.offset < layout.viewportEndOffset && it.offset + it.size > layout.viewportStartOffset
            }.map { it.key.toString() }.toSet()
        }.collect { keys ->
            model.observeVisible(selected.id, keys)
        }
    }
    LaunchedEffect(model.focusRequest) { if (model.focusRequest.isNotEmpty()) query = "" }
    LaunchedEffect(model.focusRequest, visibleMessages.map { it.key }) {
        val target = model.focusRequest
        val index = visibleMessages.indexOfFirst { it.id == target }
        if (target.isNotEmpty() && index >= 0) {
            messageList.scrollToItem(index)
            model.consumeFocus(target)
        }
    }
    BackHandler(enabled = selected != null && !emojiOpen && !toolsOpen) { model.closeConversation() }
    BackHandler(enabled = canEditChats && editingChats) { editingChats = false }
    BackHandler(enabled = model.addingAccount) { model.returnToAccount() }
    val openConnection = {
        if (authenticationVisible) model.clearAuthenticationFeedback()
        connection = true
    }
    Scaffold(
        modifier = chatParkingGesture(model, dock, (tab == 0 || tab == 1) && !authenticationVisible && videoCall == null),
        topBar = {
            TopAppBar(
                colors =
                    TopAppBarDefaults.topAppBarColors(
                        containerColor = MaterialTheme.colorScheme.surface,
                        scrolledContainerColor = MaterialTheme.colorScheme.surface,
                        titleContentColor = MaterialTheme.colorScheme.onSurface,
                        navigationIconContentColor = MaterialTheme.colorScheme.onSurface,
                        actionIconContentColor = MaterialTheme.colorScheme.primary,
                    ),
                title = {
                    Column {
                        Text(
                            selected?.title ?: when {
                                authenticationVisible -> t("login")
                                tab == 1 && requestInbox -> t("requests")
                                tab == 1 && groupDirectoryOpen -> t("group")
                                tab == 1 -> t("contacts")
                                tab == 2 -> t("settings")
                                else -> "JobsIM"
                            },
                            style = MaterialTheme.typography.titleLarge,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                        val presence = model.conversationPresence(selected)
                        Text(
                            if (presence != null) PresenceText.text(model.language, presence)
                            else if (model.deployment.isBlank()) t("private") else model.url,
                            style = MaterialTheme.typography.labelMedium,
                            color = if (presence != null) presenceColor(presence) else MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                        )
                    }
                },
                navigationIcon = {
                    if (selected != null)
                        IconButton(onClick = { model.closeConversation() }) {
                            Icon(Icons.AutoMirrored.Filled.ArrowBack, t("back"))
                        }
                    else if (tab == 1 && (requestInbox || groupDirectoryOpen))
                        IconButton(onClick = {
                            requestInbox = false
                            groupDirectoryOpen = false
                        }) {
                            Icon(Icons.AutoMirrored.Filled.ArrowBack, t("contacts"))
                        }
                    else if (canEditChats)
                        TextButton(onClick = { editingChats = !editingChats }, enabled = !model.busy) {
                            Text(if (editingChats) MobileChatText.text(model.language, "done") else t("edit"))
                        }
                },
                actions = {
                    val friendScreen = tab == 1 && selected == null && model.userId.isNotBlank()
                    if (friendScreen) {
                        ScanQRButton(model.language) { scanner = true }
                    } else {
                        if (!authenticationVisible && model.userId.isNotBlank()) {
                            IconButton(onClick = { lookup = "search" }, enabled = !model.busy) {
                                Icon(Icons.Default.Search, t("search"))
                            }
                            IconButton(onClick = { lookup = "favorites" }, enabled = !model.busy) {
                                Icon(Icons.Default.Favorite, t("favoritesList"))
                            }
                        }
                        if (selected != null)
                            TextButton(onClick = { migrationHistory = true }, enabled = !model.busy) {
                                Text(MigrationText.text(model.language, "title"))
                            }
                        if (selected != null)
                            TextButton(onClick = { details = true }, enabled = !model.busy) {
                                Text(t("details"))
                            }
                        else
                            TextButton(onClick = openConnection, enabled = !model.busy) {
                                Text(t("connect"))
                            }
                    }
                },
            )
        },
        bottomBar = {
            if (selected == null && !model.addingAccount) Column {
                HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.5f))
                NavigationBar(
                    containerColor = MaterialTheme.colorScheme.surfaceContainer,
                    contentColor = MaterialTheme.colorScheme.onSurface,
                ) {
                    val count = model.messageTabCounts().entries.sumOf { (id, raw) ->
                        maxOf(badge(id, raw), if (manual(id)) 1 else 0).toLong()
                    }
                    MobileNavigationItems(model, tab, count) {
                        tab = it
                        requestInbox = false
                        groupDirectoryOpen = false
                    }
                }
            }
        },
        floatingActionButton = {
            if (!authenticationVisible && selected == null && tab == 0 && model.userId.isNotBlank())
                FloatingActionButton(onClick = { newChat = true }) {
                    Icon(Icons.Default.Add, t("newChat"))
                }
        },
    ) { padding ->
        Column(Modifier.padding(padding).fillMaxSize().imePadding()) {
            if (model.busy) LinearProgressIndicator(Modifier.fillMaxWidth())
            if (canRetryChatConnection) {
                Surface(
                    onClick = { model.refresh() },
                    enabled = !model.busy,
                    modifier = Modifier.fillMaxWidth(),
                    color = MaterialTheme.colorScheme.secondaryContainer,
                    contentColor = MaterialTheme.colorScheme.onSecondaryContainer,
                ) {
                    Text(
                        t(if (model.busy) "chatReconnecting" else "chatConnectionRetry"),
                        Modifier.heightIn(min = 44.dp).padding(horizontal = 16.dp, vertical = 12.dp),
                        style = MaterialTheme.typography.bodySmall,
                    )
                }
            } else if (!authenticationVisible && model.offline) {
                Surface(
                    color = MaterialTheme.colorScheme.secondaryContainer,
                    contentColor = MaterialTheme.colorScheme.onSecondaryContainer,
                ) {
                    Text(
                        t("offline"),
                        Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp),
                        style = MaterialTheme.typography.bodySmall,
                    )
                }
            }
            if (!authenticationVisible && !canRetryChatConnection && model.error.isNotEmpty())
                Text(
                    model.error,
                    Modifier.padding(horizontal = 20.dp, vertical = 8.dp),
                    color = MaterialTheme.colorScheme.error,
                    style = MaterialTheme.typography.bodySmall,
                )
            if (!authenticationVisible && model.info.isNotEmpty())
                Text(
                    model.info,
                    Modifier.padding(horizontal = 20.dp, vertical = 4.dp),
                    style = MaterialTheme.typography.bodySmall,
                )
            when {
                authenticationVisible -> Authentication(model, onConnect = openConnection)
                tab == 2 && selected == null -> Settings(model, settingsList) { profileQR = true }
                selected != null -> {
                    SelfStateActions(model, selected)
                    OutlinedTextField(
                        query,
                        { query = it },
                        label = { Text(t("search")) },
                        modifier =
                            Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 8.dp),
                        leadingIcon = { Icon(Icons.Default.Search, null) },
                        singleLine = true,
                    )
                    LazyColumn(
                        Modifier.weight(1f).fillMaxWidth().chatWallpaper {
                            emojiOpen = false
                            focusManager.clearFocus()
                        },
                        state = messageList,
                        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 12.dp),
                        verticalArrangement = Arrangement.spacedBy(10.dp),
                    ) {
                        items(visibleMessages, key = { it.key }) { message ->
                            MessageBubble(
                                message,
                                model,
                                highlighted = model.focusedMessage == message.id,
                                peerRead = message.id in readIds,
                                onInteraction = { emojiOpen = false },
                                onAnnouncement = { announcementSource = it },
                                onEdit = {
                                    edit = message
                                    editing = message.text
                                },
                            )
                        }
                        items(albumVideos, key = { "album/" + it.id }) { video ->
                            ChatAlbumBubble(video, model.language) { model.toggleAlbumVideo(video) }
                        }
                    }
                    if (model.reply != null)
                        Row(
                            Modifier.padding(horizontal = 16.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(
                                t("reply") +
                                    ": " +
                                    (if (model.reply!!.contentUnavailable) t("unavailable")
                                    else model.reply!!.text.take(60)),
                                Modifier.weight(1f),
                                style = MaterialTheme.typography.labelMedium,
                            )
                            IconButton(onClick = { model.reply = null }) {
                                Icon(Icons.Default.Close, t("cancel"))
                            }
                        }
                    HorizontalDivider(color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.5f))
                    val attachmentContext = LocalContext.current
                    val attachment = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
                        uri?.let { model.upload(attachmentContext, it) }
                    }
                    val canAttach = !model.busy && !selected.readOnly &&
                        selected.sendAdmission.isNotBlank() && model.features["media"] == true
                    val canShareLocation = !model.busy && !selected.readOnly && selected.sendAdmission.isNotBlank()
                    Row(
                        Modifier.fillMaxWidth()
                            .background(MaterialTheme.colorScheme.surfaceContainerLow)
                            .padding(horizontal = 10.dp, vertical = 8.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        VoiceRecordingComposer(model) {
                            emojiOpen = false
                            toolsOpen = false
                        }
                        OutlinedTextField(
                            input,
                            { updated ->
                                model.updateDraft(updated)
                                if (selected.kind == "group" && model.features["mentions"] == true &&
                                    !selected.readOnly && !model.busy && updated == input + "@" &&
                                    (input.isEmpty() || input.last().isWhitespace())
                                ) {
                                    mentions = true
                                }
                            },
                            label = { Text(t("message")) },
                            supportingText = if (selected.kind == "group" &&
                                (model.draftMentionAll || model.draftMentionIds.isNotEmpty())
                            ) {
                                {
                                    Text(if (model.draftMentionAll) t("mentionAll") else
                                        model.draftMentionIds.joinToString { id ->
                                            "@" + (model.profiles[id]?.name ?: t("unavailable"))
                                        })
                                }
                            } else null,
                            modifier = Modifier.weight(1f).onFocusChanged {
                                if (it.isFocused) {
                                    emojiOpen = false
                                    toolsOpen = false
                                }
                            },
                            enabled = model.draftReady && !selected.readOnly,
                            maxLines = 5,
                        )
                        IconButton(
                            onClick = {
                                val open = !emojiOpen
                                toolsOpen = false
                                if (open) {
                                    keyboard?.hide()
                                    focusManager.clearFocus()
                                }
                                emojiOpen = open
                            },
                            enabled = model.draftReady && !selected.readOnly,
                        ) {
                            Text("☺", style = MaterialTheme.typography.titleLarge, color = MaterialTheme.colorScheme.primary,
                                modifier = Modifier.semantics { contentDescription = MobileChatText.text(model.language, "emoji") })
                        }
                        if (canSendChatText(input)) {
                            IconButton(
                                onClick = {
                                    emojiOpen = false
                                    toolsOpen = false
                                    model.send(input)
                                },
                                enabled = model.draftReady && !model.busy && !selected.readOnly &&
                                    selected.sendAdmission.isNotBlank(),
                            ) {
                                Icon(Icons.AutoMirrored.Filled.Send, t("send"))
                            }
                        } else {
                            IconButton(
                                onClick = {
                                    emojiOpen = false
                                    keyboard?.hide()
                                    focusManager.clearFocus()
                                    toolsOpen = !toolsOpen
                                },
                                enabled = canAttach || canCall || canShareLocation,
                            ) {
                                Icon(Icons.Default.Add, t("attachment"))
                            }
                        }
                    }
                    if (emojiOpen) EmojiPanel(model.language, recentEmoji.values) { emoji ->
                        model.updateDraft(model.draft + emoji)
                        recentEmoji.add(emoji)
                    }
                    val toolsExpansion by animateFloatAsState(
                        targetValue = if (toolsOpen) 1f else 0f,
                        animationSpec = tween(durationMillis = 180),
                        label = "chatToolsExpansion",
                    )
                    Row(
                        Modifier.fillMaxWidth()
                            .clipToBounds()
                            .layout { measurable, constraints ->
                                val panel = measurable.measure(constraints.copy(minHeight = 0))
                                val visibleHeight = (panel.height * toolsExpansion).roundToInt()
                                    .coerceIn(constraints.minHeight, constraints.maxHeight)
                                layout(panel.width, visibleHeight) { panel.placeRelative(0, 0) }
                            }
                            .then(if (toolsOpen) Modifier else Modifier.clearAndSetSemantics { hideFromAccessibility() })
                            .horizontalScroll(rememberScrollState(), enabled = toolsOpen)
                            .padding(horizontal = 10.dp),
                        horizontalArrangement = Arrangement.spacedBy(8.dp),
                    ) {
                        TextButton(onClick = {
                            toolsOpen = false
                            model.chatAlbumOwner()?.let { owner ->
                                albumPickerOwner = owner
                                album.launch(PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.VideoOnly))
                            }
                        }, enabled = toolsOpen && canAttach && model.canSelectAlbumVideo) {
                            Text(MobileChatText.text(model.language, "albumVideo"))
                        }
                        TextButton(onClick = {
                            toolsOpen = false
                            shareLocation = true
                        }, enabled = toolsOpen && canShareLocation) {
                            Text(MobileChatText.text(model.language, "shareLocation"))
                        }
                        TextButton(onClick = {
                            toolsOpen = false
                            attachment.launch(arrayOf("*/*"))
                        }, enabled = toolsOpen && canAttach) { Text(t("attachment")) }
                        if (canCall) TextButton(onClick = {
                            toolsOpen = false
                            videoCall = VideoCallTarget(selected)
                        }, enabled = toolsOpen) { Text(videoCallTitle(model.language)) }
                    }
                }
                tab == 1 -> ContactsPanel(model, requestInbox, { requestInbox = it },
                    groupDirectoryOpen, { groupDirectoryOpen = it }) {
                    scannedCode = null
                    person = it
                }
                else -> {
                    Row(
                        Modifier.fillMaxWidth().padding(start = 16.dp, end = 12.dp, top = 12.dp, bottom = 4.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        Text(
                            t("chats"),
                            style = MaterialTheme.typography.headlineMedium,
                            modifier = Modifier.weight(1f),
                        )
                        IconButton(onClick = { model.refresh() }, enabled = !model.busy) {
                            Icon(Icons.Default.Refresh, t("refresh"))
                        }
                    }
                    LazyColumn(
                        Modifier.fillMaxSize(),
                        contentPadding = PaddingValues(bottom = 88.dp),
                    ) {
                        if (model.selfState.enabled) item {
                            Column(Modifier.padding(horizontal = 20.dp)) {
                                FilterChip(model.showArchived, { model.showArchived = !model.showArchived }, label = { Text(t("showArchived")) })
                                FilterChip(model.showHidden, { model.showHidden = !model.showHidden }, label = { Text(t("showHidden")) })
                            }
                        }
                        if (listedChats.isEmpty()) item { Empty(model) }
                        items(listedChats, key = { it.id }) { c ->
                            val unread = badge(c.id, model.unreadCount(c.id))
                            ListItem(
                                headlineContent = {
                                    Text(c.title, style = MaterialTheme.typography.titleMedium)
                                },
                                supportingContent = {
                                    Text(
                                        (if (c.kind == "group") t("group") else t("private")) +
                                            (if (manual(c.id)) " · " + t("manualUnread") else ""),
                                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                                    )
                                },
                                leadingContent = { Avatar(c.title) },
                                overlineContent = if (unread > 0) {
                                    { Badge { Text(unread.toString()) } }
                                } else null,
                                trailingContent = if (editingChats && canEditChats) {
                                    {
                                        val hidden = model.selfState.views[c.id]?.optBoolean("hidden") == true
                                        TextButton(onClick = { chatToChange = c }, enabled = !model.busy) {
                                            Text(t(if (hidden) "showChat" else "hideChat"))
                                        }
                                    }
                                } else null,
                                modifier = Modifier.clickable(enabled = !model.busy && !editingChats) { model.open(c) },
                            )
                            HorizontalDivider(
                                Modifier.padding(start = 76.dp, end = 16.dp),
                                color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.55f),
                            )
                        }
                    }
                }
            }
        }
    }
    if (!authenticationVisible && videoCall == null) {
        ParkedChatButton(model, dock) { chat ->
            query = ""
            tab = 0
            model.open(chat)
        }
    }
    videoCall?.takeIf { model.videoCallEligible(it.conversation) }?.let { target ->
        VideoCallScreen(model, target) { videoCall = null }
    }
    chatToChange?.takeIf { canEditChats && editingChats }?.let { chat ->
        val hidden = model.selfState.views[chat.id]?.optBoolean("hidden") == true
        val label = t(if (hidden) "showChat" else "hideChat")
        AlertDialog(
            onDismissRequest = { chatToChange = null },
            title = { Text(label) },
            text = { Text(chat.title) },
            confirmButton = {
                Button(onClick = {
                    model.changeView(chat.id, org.json.JSONObject().put("hidden", !hidden))
                    chatToChange = null
                }, enabled = !model.busy) { Text(label) }
            },
            dismissButton = { TextButton(onClick = { chatToChange = null }) { Text(t("cancel")) } },
        )
    }
    if (profileQR) ProfileQRDialog(model, onScan = { scanner = true }) { profileQR = false }
    if (scanner) ProfileQRScanner(model, onDismiss = { scanner = false }) { result, code ->
        scanner = false
        profileQR = false
        scannedCode = code
        person = result
    }
    person?.let { target ->
        PersonDialog(target, model, profileCode = scannedCode) {
            person = null
            scannedCode = null
        }
    }
    if (details && model.selected != null) GroupDialog(model) { details = false }
    if (migrationHistory) MigrationScreen(model) { migrationHistory = false }
    LaunchedEffect(model.selected?.id) { details = false }
    if (connection) ConnectionDialog(model, authenticationVisible) { connection = false }
    if (newChat) {
        var name by remember { mutableStateOf("") }
        var members by remember { mutableStateOf("") }
        var group by remember { mutableStateOf(true) }
        AlertDialog(
            onDismissRequest = { newChat = false },
            title = { Text(t("newChat")) },
            text = {
                Column {
                    OutlinedTextField(name, { name = it }, label = { Text(t("title")) })
                    OutlinedTextField(members, { members = it }, label = { Text(t("members")) })
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Checkbox(group, { group = it })
                        Text(t("group"))
                    }
                }
            },
            confirmButton = {
                TextButton(
                    onClick = {
                        model.create(
                            name,
                            members.split(',').map { it.trim() }.filter { it.isNotBlank() },
                            group,
                        )
                        newChat = false
                    },
                    enabled = name.isNotBlank() && !model.busy,
                ) {
                    Text(t("create"))
                }
            },
            dismissButton = { TextButton(onClick = { newChat = false }) { Text(t("cancel")) } },
        )
    }
    if (edit != null)
        AlertDialog(
            onDismissRequest = { edit = null },
            title = { Text(t("edit")) },
            text = { OutlinedTextField(editing, { editing = it }) },
            confirmButton = {
                TextButton(
                    onClick = {
                        model.action(edit!!, "edit", editing)
                        edit = null
                    }
                ) {
                    Text(t("save"))
                }
            },
            dismissButton = { TextButton(onClick = { edit = null }) { Text(t("cancel")) } },
        )
    lookup?.let { kind ->
        DiscoveryDialog(kind, model) {
            lookup = null
            model.discovery.reset()
        }
    }
    if (mentions && selected?.kind == "group") MentionsDialog(model) { mentions = false }
    if (shareLocation && selected != null) ChatLocationDialog(model, selected) { shareLocation = false }
    if (model.forwardSource != null) ForwardDialog(model)
    announcementSource?.let { source ->
        if (selected?.id == source.conversationId)
            AnnouncementDialog(model, source) {
                announcementSource = null
                model.announcement.reset()
            }
    }
    if (model.recoveryCodes.isNotEmpty())
        AlertDialog(
            onDismissRequest = { model.recoveryCodes = emptyList() },
            title = { Text(t("codes")) },
            text = {
                Column(Modifier.verticalScroll(rememberScrollState())) {
                    model.recoveryCodes.forEach { Text(it, Modifier.padding(8.dp)) }
                }
            },
            confirmButton = {
                TextButton(onClick = { model.recoveryCodes = emptyList() }) { Text(t("close")) }
            },
        )
}

@Composable
internal fun Avatar(name: String) {
    Surface(
        color = MaterialTheme.colorScheme.secondaryContainer,
        shape = MaterialTheme.shapes.small,
        modifier = Modifier.size(44.dp),
    ) {
        Box(contentAlignment = Alignment.Center) {
            Text(name.take(1).uppercase(), style = MaterialTheme.typography.titleMedium)
        }
    }
}

@Composable
private fun Empty(model: ChatModel) {
    Column(
        Modifier.fillMaxWidth().padding(horizontal = 28.dp, vertical = 36.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(Strings.text(model.language, "empty"), style = MaterialTheme.typography.titleMedium)
        Spacer(Modifier.height(4.dp))
        Text(
            Strings.text(model.language, "emptyHelp"),
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
        TextButton(onClick = { model.refresh() }, enabled = !model.busy) {
            Text(Strings.text(model.language, "refresh"))
        }
    }
}

@Composable
private fun ChatAlbumBubble(video: ChatAlbumVideo, language: String, onToggle: () -> Unit) {
    val frame by produceState<android.graphics.Bitmap?>(null, video.poster) {
        value = withContext(Dispatchers.IO) {
            android.graphics.BitmapFactory.decodeFile(video.poster.path)
        }
    }
    val description = MobileChatText.text(language, when (video.phase) {
        ChatAlbumPhase.Paused -> "continueUpload"
        ChatAlbumPhase.Interrupted -> "uploadInterrupted"
        else -> "pauseUpload"
    })
    Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.CenterEnd) {
        Box(Modifier.widthIn(max = 300.dp).fillMaxWidth(0.78f).height(168.dp)
            .clip(MaterialTheme.shapes.medium).background(MaterialTheme.colorScheme.surfaceContainer)) {
            frame?.let {
                Image(it.asImageBitmap(), video.name, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
            }
            if (video.phase == ChatAlbumPhase.Interrupted) {
                Box(Modifier.align(Alignment.BottomStart).padding(8.dp).size(28.dp)
                    .background(MaterialTheme.colorScheme.error, CircleShape)
                    .semantics { contentDescription = description }, contentAlignment = Alignment.Center) {
                    Text("!", color = Color.White, style = MaterialTheme.typography.titleMedium)
                }
            } else {
                Box(Modifier.align(Alignment.Center).size(64.dp).clip(CircleShape)
                    .background(Color.Black.copy(alpha = 0.62f))
                    .clickable(enabled = video.phase != ChatAlbumPhase.Preparing,
                        onClickLabel = description, onClick = onToggle), contentAlignment = Alignment.Center) {
                    CircularProgressIndicator(progress = { video.fraction },
                        modifier = Modifier.fillMaxSize().padding(3.dp), color = Color.White,
                        trackColor = Color.Gray, strokeWidth = 3.dp)
                    Text("${(video.fraction * 100).toInt()}%", color = Color.White,
                        style = MaterialTheme.typography.labelMedium)
                }
            }
        }
    }
}

@Composable
private fun MessageBubble(
    row: MessageRow,
    model: ChatModel,
    highlighted: Boolean = false,
    peerRead: Boolean = false,
    onInteraction: () -> Unit,
    onAnnouncement: ((MessageRow) -> Unit)? = null,
    onEdit: () -> Unit,
) {
    fun t(key: String) = Strings.text(model.language, key)
    var expanded by remember { mutableStateOf(false) }
    var report by remember { mutableStateOf(false) }
    var confirmRecall by remember { mutableStateOf(false) }
    val outgoing = row.senderId == model.userId
    val canRecall = outgoing && !row.retracted && row.state == "received"
    val media = remember(row) { row.copy(favorite = false) }
    val poster by produceState<android.graphics.Bitmap?>(null, media, model.storageNamespace) {
        value = try {
            model.chatVideoPoster(row)
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            null
        }
    }
    val voiceDuration by produceState<Long?>(null, media, model.storageNamespace) {
        value = try {
            model.chatVoiceDuration(row)
        } catch (cancelled: CancellationException) {
            throw cancelled
        } catch (_: Exception) {
            null
        }
    }
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var exportedFile by remember { mutableStateOf<java.io.File?>(null) }
    val saveFile =
        rememberLauncherForActivityResult(ActivityResultContracts.StartActivityForResult()) { result
            ->
            val uri = result.data?.data
            val file = exportedFile
            val current = model.storageNamespace
            if (
                result.resultCode == android.app.Activity.RESULT_OK &&
                    uri != null &&
                    file != null &&
                    current == row.namespace
            ) {
                scope.launch {
                    try {
                        kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) {
                            context.contentResolver.openOutputStream(uri)?.use { output ->
                                file.inputStream().use { it.copyTo(output) }
                            } ?: error("OUTPUT_UNAVAILABLE")
                        }
                        model.infoKey = "saved"
                    } catch (_: Exception) {
                        model.errorKey = "failure"
                    }
                }
            }
        }

    Column(
        Modifier.fillMaxWidth(),
        horizontalAlignment = if (row.senderId == model.userId) Alignment.End else Alignment.Start,
    ) {
        Surface(
            border =
                if (highlighted) BorderStroke(1.dp, MaterialTheme.colorScheme.primary) else null,
            color =
                if (row.senderId == model.userId) MaterialTheme.colorScheme.secondaryContainer
                else MaterialTheme.colorScheme.surfaceContainer,
            shape = MaterialTheme.shapes.medium,
            modifier = Modifier.fillMaxWidth(0.82f).wrapContentWidth(
                if (outgoing) Alignment.End else Alignment.Start
            ).widthIn(max = 340.dp).clickable {
                onInteraction()
                expanded = !expanded
            },
        ) {
            Column(Modifier.padding(horizontal = 12.dp, vertical = 10.dp)) {
                if (highlighted)
                    Text(
                        t("originalMessage"),
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.primary,
                    )
                if (!outgoing)
                    Text(
                        model.profiles[row.senderId]?.name ?: row.senderId.take(8),
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.primary,
                    )
                if (
                    row.mentionedMe &&
                        !row.retracted &&
                        !row.contentUnavailable &&
                        !row.forwardUnavailable
                )
                    Text(
                        t("mentionedYou"),
                        style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.primary,
                    )
                if (!row.retracted && !row.contentUnavailable && !row.forwardUnavailable) {
                    val ids = runCatching { org.json.JSONArray(row.mentionedUserIds) }.getOrNull()
                    val targets =
                        ids?.let { values ->
                                (0 until values.length())
                                    .map { values.optString(it) }
                                    .filter { it.isNotEmpty() }
                            }
                            .orEmpty()
                    if (row.mentionAll || targets.isNotEmpty())
                        Text(
                            if (row.mentionAll) "@all · " + t("mentionAll")
                            else
                                targets.joinToString { id ->
                                    "@" +
                                        (if (id == model.userId) model.me?.name
                                            else model.profiles[id]?.name)
                                            .orEmpty()
                                            .ifBlank { t("unavailable") }
                                },
                            style = MaterialTheme.typography.labelSmall,
                            color = MaterialTheme.colorScheme.primary,
                        )
                }
                if (row.replyToId.isNotBlank())
                    Text(
                        t("reply") + " · " + row.replyToId.take(8),
                        style = MaterialTheme.typography.labelSmall,
                    )
                if (row.forwarded)
                    Text(
                        t("forwarded"),
                        style = MaterialTheme.typography.labelSmall,
                        color = MaterialTheme.colorScheme.primary,
                    )
                poster?.let { bitmap ->
                    Image(bitmap.asImageBitmap(), contentDescription = t("open"),
                        modifier = Modifier.widthIn(max = 230.dp).heightIn(max = 160.dp),
                        contentScale = ContentScale.Fit)
                }
                Text(
                    if (row.retracted) t("retracted")
                    else if (row.forwardUnavailable) t("forwardUnavailable")
                    else if (row.contentUnavailable) t("contentUnavailable")
                    else if (row.type == "forward") t("forward")
                    else row.text.ifBlank { t("attachment") + " · " + row.type },
                    modifier = Modifier.padding(top = 2.dp),
                    style = MaterialTheme.typography.bodyLarge,
                )
                voiceDuration?.takeUnless {
                    row.retracted || row.contentUnavailable || row.forwardUnavailable
                }?.let { milliseconds ->
                    Text(durationClock(milliseconds), style = MaterialTheme.typography.labelMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
                if (row.pinned || row.favorite || row.reaction.isNotEmpty())
                    Text(
                        listOfNotNull(
                                if (row.pinned) t("pin") else null,
                                if (row.favorite) t("favorite") else null,
                                if (row.reaction.isNotEmpty()) t("react") else null,
                            )
                            .joinToString(" · "),
                        style = MaterialTheme.typography.labelSmall,
                    )
                if (row.state == "pending")
                    Column(Modifier.align(Alignment.End)) {
                        TextButton(onClick = { model.retry(row) }, enabled = !model.busy) {
                            Text(
                                if (row.type == "forward") t("forwardCheck")
                                else MobileChatText.text(model.language, "resendMessage"),
                                color = if (row.type == "forward") MaterialTheme.colorScheme.primary
                                    else MaterialTheme.colorScheme.error,
                            )
                        }
                        if (row.type == "forward" && row.id in model.missingForwardResults)
                            TextButton(
                                onClick = { model.retryOriginalForward(row) },
                                enabled = !model.busy,
                            ) {
                                Text(t("forwardRetry"))
                            }
                    }
                if (row.state == "frozen")
                    Text(t("cloudUnavailable"), style = MaterialTheme.typography.labelSmall)
                if (row.type != "forward" && row.state in setOf("pending", "frozen"))
                    TextButton(onClick = { model.reconcileMessage(row) }, enabled = !model.busy) {
                        Text(t("forwardCheck"))
                    }
                MessageFooter(row, model.language, outgoing && row.state == "received" && !row.retracted,
                    peerRead, Modifier.align(Alignment.End).padding(top = 2.dp))
            }
        }
        if (
            (row.contentUnavailable || row.forwardUnavailable) &&
                canRecall
        )
            TextButton(onClick = { confirmRecall = true }, enabled = !model.busy) {
                Text(t("retract"))
            }
        if (
            (row.attachmentId.isNotBlank() || row.attachmentURL.isNotBlank()) &&
                !row.retracted &&
                !row.contentUnavailable &&
                !row.forwardUnavailable
        ) {
            val context = LocalContext.current
            TextButton(
                onClick = {
                    model.download(row) { file, mime ->
                        val uri =
                            androidx.core.content.FileProvider.getUriForFile(
                                context,
                                context.packageName + ".files",
                                file,
                            )
                        val intent =
                            android.content
                                .Intent(android.content.Intent.ACTION_VIEW)
                                .setDataAndType(uri, mime)
                                .addFlags(android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        try {
                            context.startActivity(intent)
                        } catch (_: android.content.ActivityNotFoundException) {
                            model.infoKey = "download"
                        }
                    }
                },
                enabled = !model.busy,
            ) {
                Text(t("open"))
            }
        }
        if (
            (row.attachmentId.isNotBlank() || row.attachmentURL.isNotBlank()) &&
                !row.retracted &&
                !row.contentUnavailable &&
                !row.forwardUnavailable
        )
            TextButton(
                onClick = {
                    model.download(row) { file, mime ->
                        exportedFile = file
                        saveFile.launch(
                            android.content
                                .Intent(android.content.Intent.ACTION_CREATE_DOCUMENT)
                                .addCategory(android.content.Intent.CATEGORY_OPENABLE)
                                .setType(mime.substringBefore(';'))
                                .putExtra(android.content.Intent.EXTRA_TITLE, row.text.take(120))
                        )
                    }
                },
                enabled = !model.busy,
            ) {
                Text(t("download"))
            }
        if (
            expanded &&
                row.state == "received" &&
                !row.retracted &&
                !row.contentUnavailable &&
                !row.forwardUnavailable
        )
            Column {
                Row {
                    TextButton(onClick = { model.reply = row }) { Text(t("reply")) }
                    TextButton(onClick = { model.action(row, "reaction") }, enabled = !model.busy) {
                        Text(t("react"))
                    }
                    TextButton(onClick = { model.action(row, "favorite") }, enabled = !model.busy && !model.isSavingFavorite(row)) {
                        Text(t("favorite"))
                    }
                }
                Row {
                    if (row.senderId == model.userId) {
                        if (!row.forwarded)
                            TextButton(onClick = onEdit, enabled = row.state != "pending") {
                                Text(t("edit"))
                            }
                        TextButton(
                            onClick = { confirmRecall = true },
                            enabled = canRecall && !model.busy,
                        ) {
                            Text(t("retract"))
                        }
                    }
                    TextButton(onClick = { model.action(row, "pin") }, enabled = !model.busy) {
                        Text(t("pin"))
                    }
                    TextButton(onClick = { report = true }, enabled = !model.busy) {
                        Text(t("report"))
                    }
                }
                if (
                    model.features["forwarding"] == true &&
                        model.features["send_admission"] == true
                )
                    TextButton(onClick = { model.prepareForward(row) }, enabled = !model.busy) {
                        Text(t("forward"))
                    }
                if (
                    model.features["announcements"] == true &&
                        model.features["role_admission"] == true &&
                        model.selected?.kind == "group" &&
                        model.selected?.ownerId == model.userId &&
                        model.selected?.readOnly == false
                ) {
                    TextButton(
                        onClick = { onAnnouncement?.invoke(row) },
                        enabled = !model.busy && onAnnouncement != null,
                    ) {
                        Text(t("publishAnnouncement"))
                    }
                }
            }
        if (confirmRecall && canRecall)
            RecallDialog(row, model.language, model.busy, onDismiss = { confirmRecall = false }) {
                confirmRecall = false
                model.action(row, "retract")
            }
        if (report)
            AlertDialog(
                onDismissRequest = { report = false },
                title = { Text(t("report")) },
                text = { ReportForm("message", row.id, model) },
                confirmButton = { TextButton(onClick = { report = false }) { Text(t("close")) } },
            )
    }
}

@Composable
private fun AuthenticationLogo(mode: String, modifier: Modifier) {
    val flight = remember(mode) {
        Animatable(if (mode == "recover" || !ValueAnimator.areAnimatorsEnabled()) 0f else -1f)
    }
    LaunchedEffect(flight) {
        if (flight.value != 0f) {
            flight.animateTo(0f, keyframes {
                durationMillis = 850
                -1f at 0 using FastOutSlowInEasing
                0.5f at 550 using FastOutSlowInEasing
            })
        }
    }
    Image(
        painter = painterResource(R.drawable.jobsim_logo),
        contentDescription = null,
        modifier = modifier.size(44.dp).graphicsLayer {
            val phase = flight.value
            translationX = 12.dp.toPx() * phase
            translationY = -8.dp.toPx() * phase
            rotationZ = 8f * phase
            scaleX = 1f + phase * (if (phase < 0f) 0.99f else 0.2f)
            scaleY = scaleX
        },
    )
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Authentication(model: ChatModel, onConnect: () -> Unit) {
    fun t(key: String) = Strings.text(model.language, key)
    var mode by remember(model.profile) { mutableStateOf("login") }
    var name by remember(model.profile) { mutableStateOf(model.pendingAuthentication?.username.orEmpty()) }
    var password by remember(model.profile, mode) { mutableStateOf("") }
    var confirmation by remember(model.profile, mode) { mutableStateOf("") }
    var attempts by remember(model.profile, mode) { mutableIntStateOf(0) }
    val captcha = remember(model.profile, model.deployment, mode, model.registrationProofRevision) { RegistrationCaptcha() }
    LaunchedEffect(model.profile, model.deployment, mode) {
        if (mode == "register") runCatching { model.contactFeatures() }
    }
    var otp by remember(model.profile, mode) { mutableStateOf("") }
    val pending = model.pendingAuthentication
    val switchingBlocked = model.busy || model.contactBusy
    fun resumeAuthentication() {
        pending?.let { name = it.username }
        mode = ContactRules.returnMode(pending?.purpose)
    }
    LaunchedEffect(pending?.requestId) {
        if (pending != null && mode != "recover") resumeAuthentication()
    }
    androidx.activity.compose.BackHandler(enabled = mode == "recover") {
        if (!switchingBlocked) resumeAuthentication()
    }
    Column(
        Modifier.fillMaxSize()
            .wrapContentWidth(Alignment.CenterHorizontally)
            .widthIn(max = 480.dp)
            .fillMaxWidth()
            .verticalScroll(rememberScrollState())
            .padding(horizontal = 24.dp, vertical = 24.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        AuthenticationLogo(mode, Modifier.align(Alignment.CenterHorizontally))
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            Text(t("welcome"), style = MaterialTheme.typography.headlineLarge)
            Text(
                t("connectionHelp"),
                style = MaterialTheme.typography.bodyMedium,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            listOf("login", "register", "recover").forEach { key ->
                FilterChip(
                    selected = mode == key,
                    onClick = {
                        mode = key
                        model.clearAuthenticationFeedback()
                    },
                    enabled = ContactRules.canSwitch(key, pending != null, model.linkedAuthenticationRequired, switchingBlocked),
                    label = { Text(t(key)) },
                )
            }
        }
        if (mode != "recover" && (pending != null || model.verificationRequired)) {
            Surface(color = MaterialTheme.colorScheme.secondaryContainer,
                shape = MaterialTheme.shapes.medium) {
                Text(t(if (pending != null) "authUnknown" else "verifySession"), Modifier.padding(16.dp))
            }
        }
        if (mode == "recover") {
            key(model.profile, model.deployment) {
                RecoveryContacts(model, name, ::resumeAuthentication)
            }
            TextButton(onClick = ::resumeAuthentication, enabled = !switchingBlocked) { Text(t("back")) }
            if (!model.linkedAuthenticationRequired && pending == null) {
                TextButton(onClick = onConnect, enabled = !switchingBlocked) { Text(t("connect")) }
            }
            return@Column
        }
        OutlinedTextField(
            name,
            { name = it },
            enabled = pending == null,
            label = { Text(t("username")) },
            leadingIcon = placeholderIcon(name, "username"),
            singleLine = true,
            modifier = Modifier.fillMaxWidth(),
        )
        if (mode == "register") {
            ContactPasswordPair(model, model.registrationPasswordMinimum, password, { password = it },
                confirmation, { confirmation = it }, attempts)
            if (model.features["registration_captcha"] == true) CaptchaField(model, captcha)
        } else {
            OutlinedTextField(
                password,
                { password = it },
                leadingIcon = placeholderIcon(password, "password"),
                label = { Text(t("password")) },
                visualTransformation = PasswordVisualTransformation(),
                singleLine = true,
                modifier = Modifier.fillMaxWidth(),
            )
            OutlinedTextField(
                otp,
                { otp = it },
                leadingIcon = placeholderIcon(otp, "otp"),
                label = { Text(t("otp")) },
                singleLine = true,
                modifier = Modifier.fillMaxWidth(),
            )
        }
        Button(
            onClick = {
                attempts++
                if (mode != "register" || (ContactRules.problem(password, model.registrationPasswordMinimum).isEmpty() &&
                    ContactRules.same(password, confirmation))) {
                    model.authenticate(mode, name, password, otp = if (mode == "register") "" else otp,
                        captchaId = captcha.id, captchaCode = captcha.answer)
                }
            },
            enabled =
                !model.busy &&
                    name.isNotBlank() &&
                    password.isNotBlank() &&
                    (mode != "register" || model.features["registration_captcha"] != true || captcha.ready()) &&
                    model.deployment.isNotBlank() &&
                    pending?.deliveryExpired != true &&
                    (!model.linkedAuthenticationRequired || pending != null),
            modifier = Modifier.fillMaxWidth().heightIn(min = 50.dp),
        ) {
            Text(t(if (pending != null) "authRetryOriginal" else if (model.addingAccount) mode else "continue"))
        }
        if (model.addingAccount && mode == "login") {
            TextButton(
                onClick = model::returnToAccount,
                enabled = !model.busy,
                modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp),
            ) {
                Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = null, modifier = Modifier.size(18.dp))
                Spacer(Modifier.width(8.dp))
                Text(MobileProfileText.text(model.language, "returnToApp"))
            }
        }
        if (model.authenticationMessage.isNotEmpty()) {
            Text(model.authenticationMessage, color = MaterialTheme.colorScheme.error,
                style = MaterialTheme.typography.bodySmall)
        }
        if (model.authenticationNotice.isNotEmpty()) {
            Text(model.authenticationNotice, style = MaterialTheme.typography.bodySmall)
        }
        if (model.linkedAuthenticationRequired) {
            Text(t("authProofHelp"), style = MaterialTheme.typography.bodySmall)
            OutlinedButton(
                onClick = { model.authenticate("reauthenticate", name, password, otp = otp, replaceUnknown = true) },
                enabled = !model.busy && name.isNotBlank() && password.isNotBlank() && model.deployment.isNotBlank(),
                modifier = Modifier.fillMaxWidth().heightIn(min = 50.dp),
            ) { Text(t("authVerifyNew")) }
        }
        OutlinedButton(
            onClick = onConnect,
            modifier = Modifier.fillMaxWidth().heightIn(min = 50.dp),
        ) {
            Text(t("connect"))
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Settings(model: ChatModel, listState: LazyListState, openQR: () -> Unit) {
    fun t(key: String) = Strings.text(model.language, key)
    var password by remember { mutableStateOf("") }
    var exports by remember { mutableStateOf(false) }
    var passwordChange by remember { mutableStateOf(false) }
    var accountDeletion by remember { mutableStateOf(false) }
    var groupJoin by remember { mutableStateOf(false) }
    var migration by remember { mutableStateOf(false) }
    var receipts by remember { mutableStateOf(false) }
    if (exports) PersonalExportScreen(model) { exports = false }
    if (passwordChange) OwnPasswordScreen(model) { passwordChange = false }
    if (accountDeletion) OwnDeletionScreen(model) { accountDeletion = false }
    if (groupJoin) GroupScreen(model) { groupJoin = false }
    if (migration) MigrationScreen(model) { migration = false }
    if (receipts) ReceiptScreen(model) { receipts = false }
    LazyColumn(
        state = listState,
        contentPadding = PaddingValues(horizontal = 16.dp, vertical = 16.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp),
    ) {
        item {
            var expanded by remember { mutableStateOf(false) }
            Text(t("language"), Modifier.padding(bottom = 6.dp), style = MaterialTheme.typography.titleMedium)
            Box {
                OutlinedButton(
                    onClick = { expanded = true },
                    modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp),
                ) {
                    Text(
                        Strings.languages[model.language].orEmpty(),
                        modifier = Modifier.weight(1f),
                    )
                    Icon(
                        Icons.Default.ArrowDropDown,
                        null,
                        modifier = Modifier.padding(start = 16.dp),
                    )
                }
                DropdownMenu(
                    expanded = expanded,
                    onDismissRequest = { expanded = false },
                    modifier = Modifier.widthIn(min = 240.dp, max = 300.dp),
                ) {
                    Strings.languages.forEach { (key, name) ->
                        DropdownMenuItem(
                            text = { Text(name) },
                            onClick = {
                                model.setting("language", key)
                                expanded = false
                            },
                            modifier =
                                Modifier.background(
                                    if (model.language == key)
                                        MaterialTheme.colorScheme.secondaryContainer
                                    else MaterialTheme.colorScheme.surface
                                ),
                        )
                    }
                }
            }
        }
        item {
            HorizontalDivider(
                Modifier.padding(bottom = 12.dp),
                color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.55f),
            )
            Text(t("theme"), style = MaterialTheme.typography.titleMedium)
            FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                MobileSettings.themes.forEach { key ->
                    FilterChip(
                        model.theme == key,
                        { model.setting("theme", key) },
                        label = { Text(t(key)) },
                    )
                }
            }
        }
        item {
            Text(t("font"), style = MaterialTheme.typography.titleMedium)
            FlowRow(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                listOf("small" to .85f, "normal" to 1f, "large" to 1.2f).forEach { (key, value) ->
                    FilterChip(
                        model.font == value,
                        { model.fontScale(value) },
                        label = { Text(t(key)) },
                    )
                }
            }
            SelfStateActions(model)
        }
        item { AccountTools(model, openQR) }
        if (model.userId.isNotBlank()) item { SavedAccountActions(model) }
        item { OutlinedButton(onClick = { receipts = true }, enabled = model.userId.isNotEmpty(), modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) { Text(ReceiptText.text(model.language, "title")) } }
        item { OutlinedButton(onClick = { migration = true }, enabled = model.userId.isNotEmpty(), modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) { Text(MigrationText.text(model.language, "title")) } }
        item { OutlinedButton(onClick={groupJoin=true},enabled=model.userId.isNotEmpty(),modifier=Modifier.fillMaxWidth().heightIn(min=48.dp)){Text(GroupText.text(model.language,"join"))} }
        item {
            OutlinedButton(onClick = { accountDeletion = true }, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) { Text(OwnDeletionText.text(model.language, "title")) }
        }
        item {
            OutlinedButton(onClick = { passwordChange = true }, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) { Text(OwnPasswordText.text(model.language, "title")) }
        }
        item {
            OutlinedButton(onClick = { exports = true }, modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) { Text(t("exportTitle")) }
        }
        if (model.token.isNotBlank())
            item {
                OutlinedTextField(
                    password,
                    { password = it },
                    label = { Text(t("password")) },
                    visualTransformation = PasswordVisualTransformation(),
                    modifier = Modifier.fillMaxWidth(),
                )
                TextButton(
                    onClick = {
                        model.codes(password)
                        password = ""
                    },
                    enabled = password.isNotEmpty() && !model.busy,
                ) {
                    Text(t("codes"))
                }
            }
        item {
            Text(model.url, style = MaterialTheme.typography.bodyMedium)
            Text(model.deployment, style = MaterialTheme.typography.labelSmall)
        }
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun SavedAccountActions(model: ChatModel) {
    fun t(key: String) = MobileProfileText.text(model.language, key)
    var sheetOpen by remember(model.storageNamespace) { mutableStateOf(false) }
    var logoutRequested by remember(model.storageNamespace) { mutableStateOf(false) }
    var accountToRemove by remember(model.storageNamespace) { mutableStateOf<SavedAccount?>(null) }
    val matchingActive = accountToRemove?.binding?.profile == model.profile
    val logout = logoutRequested || matchingActive
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        OutlinedButton(onClick = { sheetOpen = true }, enabled = !model.busy,
            modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) {
            Text(t("switchAccount"))
        }
        OutlinedButton(onClick = { logoutRequested = true }, enabled = !model.busy,
            modifier = Modifier.fillMaxWidth().heightIn(min = 48.dp)) {
            Text(Strings.text(model.language, "logout"))
        }
    }
    if (sheetOpen) {
        ModalBottomSheet(onDismissRequest = { sheetOpen = false }) {
            LazyColumn(contentPadding = PaddingValues(bottom = 16.dp)) {
                items(model.savedAccounts, key = { it.binding.profile }) { account ->
                    val active = account.binding.profile == model.profile
                    val displayName = if (active) model.me?.name ?: account.username else account.username
                    val state = rememberSwipeToDismissBoxState()
                    val removeLabel = Strings.text(model.language, "remove")
                    LaunchedEffect(state.settledValue) {
                        if (state.settledValue == SwipeToDismissBoxValue.EndToStart) {
                            accountToRemove = account
                            state.reset()
                        }
                    }
                    SwipeToDismissBox(
                        state = state,
                        enableDismissFromStartToEnd = false,
                        enableDismissFromEndToStart = !model.busy,
                        backgroundContent = {
                            Box(Modifier.fillMaxSize().background(MaterialTheme.colorScheme.errorContainer)
                                .padding(horizontal = 24.dp), contentAlignment = Alignment.CenterEnd) {
                                Text(removeLabel, color = MaterialTheme.colorScheme.onErrorContainer)
                            }
                        },
                    ) {
                        ListItem(
                            headlineContent = { Text(displayName) },
                            supportingContent = if (active) ({ Text(t("currentAccount")) }) else null,
                            modifier = Modifier
                                .clickable(enabled = !model.busy) {
                                    sheetOpen = false
                                    if (!active) model.switchSavedAccount(account)
                                }
                                .semantics {
                                    if (!model.busy) customActions = listOf(CustomAccessibilityAction(removeLabel) {
                                        accountToRemove = account
                                        true
                                    })
                                },
                        )
                    }
                }
                item {
                    ListItem(
                        headlineContent = { Text(t("loginOtherAccount")) },
                        modifier = Modifier.clickable(enabled = !model.busy) {
                            sheetOpen = false
                            model.beginAddAccount()
                        },
                    )
                }
            }
        }
    }
    if (logoutRequested || accountToRemove != null) {
        val cancel = {
            logoutRequested = false
            accountToRemove = null
        }
        val title = Strings.text(model.language, if (logout) "logout" else "remove")
        AlertDialog(
            onDismissRequest = cancel,
            title = { Text(title) },
            text = {
                val detail = if (logout) t("confirmLogout")
                    else t("confirmRemoveAccount").replace("%@", accountToRemove?.username.orEmpty())
                Text(detail)
            },
            confirmButton = {
                Button(
                    onClick = {
                        val account = accountToRemove
                        cancel()
                        if (logout) {
                            sheetOpen = false
                            model.logout(removeSavedEntry = account != null)
                        } else if (account != null) model.removeSavedAccount(account)
                    },
                    enabled = !model.busy,
                    colors = ButtonDefaults.buttonColors(containerColor = MaterialTheme.colorScheme.error,
                        contentColor = MaterialTheme.colorScheme.onError),
                ) { Text(title) }
            },
            dismissButton = { TextButton(onClick = cancel) { Text(Strings.text(model.language, "cancel")) } },
        )
    }
}

@Composable
private fun ConnectionDialog(model: ChatModel, fromAuthentication: Boolean, onDismiss: () -> Unit) {
    fun t(key: String) = Strings.text(model.language, key)
    val savedAddress = model.preferences.getString("url", null).orEmpty()
    val useBuildAddress = savedAddress.isBlank() && BuildConfig.JOBSIM_DEPLOYMENT_URL.isNotEmpty()
    var address by remember {
        mutableStateOf(if (useBuildAddress) BuildConfig.JOBSIM_DEPLOYMENT_URL else savedAddress)
    }
    var expected by remember {
        mutableStateOf(if (useBuildAddress) BuildConfig.JOBSIM_DEPLOYMENT_ID else model.deployment)
    }
    var ca by remember {
        val builtCertificate = BuildConfig.JOBSIM_DEBUG_CA.takeIf { useBuildAddress && it.isNotEmpty() }
        mutableStateOf(builtCertificate?.let { java.util.Base64.getDecoder().decode(it) } ?: model.caBytes)
    }
    var trust by remember { mutableStateOf(false) }
    val addressHistory = remember { model.serverAddressHistory() }
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    var importingAddress by remember { mutableStateOf(false) }
    var addressImportError by remember { mutableStateOf(false) }
    var certificateImportError by remember { mutableStateOf(false) }
    val addressPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
        if (uri != null && !model.busy && !importingAddress) {
            importingAddress = true
            addressImportError = false
            scope.launch {
                try {
                    val imported = withContext(Dispatchers.IO) {
                        val input = requireNotNull(context.contentResolver.openInputStream(uri))
                        input.use { DeploymentAddressImport.read(it) }
                    }
                    address = imported
                } catch (cancelled: CancellationException) {
                    throw cancelled
                } catch (_: Exception) {
                    addressImportError = true
                } finally {
                    importingAddress = false
                }
            }
        }
    }
    val picker =
        rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
            uri?.let {
                certificateImportError = false
                try {
                    ca =
                        context.contentResolver.openInputStream(it)?.use { stream ->
                            readLimited(stream, 65536)
                        }
                } catch (_: Exception) {
                    ca = null
                    certificateImportError = true
                }
                trust = false
            }
        }
    val fingerprint =
        remember(ca) {
            ca?.let { bytes ->
                try {
                    val certificate =
                        java.security.cert.CertificateFactory.getInstance("X.509")
                            .generateCertificate(bytes.inputStream())
                    java.security.MessageDigest.getInstance("SHA-256")
                        .digest(certificate.encoded)
                        .joinToString(":") { "%02X".format(it) }
                } catch (_: Exception) {
                    Strings.text(model.language, "failure")
                }
            }
        }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(t("connect")) },
        text = {
            Column(
                Modifier.verticalScroll(rememberScrollState()),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(t("connectionHelp"))
                val connectionError = if (fromAuthentication) model.authenticationMessage else model.error
                if (certificateImportError || connectionError.isNotEmpty()) {
                    Text(if (certificateImportError) t("failure") else connectionError,
                        color = MaterialTheme.colorScheme.error)
                }
                Row(
                    Modifier.fillMaxWidth(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    OutlinedTextField(
                        address,
                        {
                            address = it
                            addressImportError = false
                        },
                        label = { Text(t("server")) },
                        modifier = Modifier.weight(1f).onFocusChanged { focus ->
                            if (focus.isFocused && address.isEmpty()) address = "http://"
                        },
                        singleLine = true,
                        enabled = !importingAddress,
                    )
                    TextButton(
                        onClick = { address = "" },
                        enabled = !model.busy && !importingAddress && address.isNotEmpty(),
                    ) {
                        Text(t("clearServerAddress"))
                    }
                }
                TextButton(
                    onClick = {
                        addressPicker.launch(arrayOf("application/json", "text/plain", "application/octet-stream"))
                    },
                    enabled = !model.busy && !importingAddress,
                ) {
                    Text(t("importDeploymentAddress"))
                }
                if (addressImportError) {
                    Text(t("deploymentAddressImportFailed"), color = MaterialTheme.colorScheme.error)
                }
                addressHistory.forEach { previousAddress ->
                    TextButton(
                        onClick = {
                            address = previousAddress
                            addressImportError = false
                        },
                        enabled = !model.busy && !importingAddress,
                    ) {
                        Text(previousAddress)
                    }
                }
                OutlinedTextField(
                    expected,
                    { expected = it },
                    label = { Text(t("expected")) },
                    singleLine = true,
                )
                TextButton(
                    onClick = {
                        picker.launch(
                            arrayOf(
                                "application/x-x509-ca-cert",
                                "application/pkix-cert",
                                "application/octet-stream",
                            )
                        )
                    }
                ) {
                    Text(t("ca"))
                }
                if (ca != null) {
                    Text(
                        t("fingerprint") + "\n" + fingerprint,
                        style = MaterialTheme.typography.bodySmall,
                    )
                    Text(t("trustHelp"), style = MaterialTheme.typography.bodySmall)
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Checkbox(trust, { trust = it })
                        Text(t("trust"))
                    }
                    TextButton(
                        onClick = {
                            ca = null
                            trust = false
                        }
                    ) {
                        Text(t("clear"))
                    }
                }
            }
        },
        confirmButton = {
            TextButton(
                onClick = { model.connect(address, expected, ca, fromAuthentication, onDismiss) },
                enabled = !model.busy && !importingAddress && address.trim().length > "http://".length &&
                    expected.isNotBlank() && (ca == null || trust),
            ) {
                Text(t("connect"))
            }
        },
        dismissButton = { TextButton(onClick = onDismiss) { Text(t("cancel")) } },
    )
}
