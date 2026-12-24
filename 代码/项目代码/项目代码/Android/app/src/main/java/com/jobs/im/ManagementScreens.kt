package com.jobs.im

import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Face
import androidx.compose.material.icons.filled.KeyboardArrowDown
import androidx.compose.material.icons.filled.KeyboardArrowUp
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Star
import androidx.compose.material.icons.outlined.Star
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

@Composable
fun ContactsPanel(
    model: ChatModel,
    showingInbox: Boolean,
    showInbox: (Boolean) -> Unit,
    showingGroups: Boolean,
    showGroups: (Boolean) -> Unit,
    onPerson: (Person) -> Unit,
) {
    androidx.activity.compose.BackHandler(showingInbox || showingGroups) {
        showInbox(false)
        showGroups(false)
    }
    fun t(key: String) = Strings.text(model.language, key)
    val account = model.storageNamespace
    var query by remember(account) { mutableStateOf("") }
    var showsStarred by remember(account) { mutableStateOf(true) }
    val list = key(account, showingInbox, showingGroups) { rememberLazyListState() }
    val scroll = rememberCoroutineScope()
    val normalRoster = !showingInbox && !showingGroups && query.isBlank()
    val starred = model.starredContacts
    val starredIds = starred.mapTo(HashSet()) { it.id }
    val sections = if (normalRoster) ContactAlphabet.groups(model.contacts.filter {
        it.id != model.userId && it.id !in starredIds
    }) else emptyMap()
    val own = model.me?.takeIf { it.id == model.userId }
    val letterPositions = buildMap {
        var position = (if (showsStarred) starred.size else 0) + (if (own != null) 1 else 0)
        for ((letter, contacts) in sections) {
            put(letter, position)
            position += 1 + contacts.size
        }
    }
    var selectedForRequest by remember(account) { mutableStateOf<Person?>(null) }
    var inboxRevision by remember(account) { mutableIntStateOf(0) }
    var inbox by remember(account) { mutableStateOf<List<ContactInboxEntry>?>(null) }
    val projectedIds = model.requests.map { it.id }
    LaunchedEffect(account, model.foreground, showingGroups) {
        if (model.foreground) {
            model.refreshContactGroups()
        }
    }
    LaunchedEffect(account, model.foreground, projectedIds, inboxRevision) {
        if (model.foreground) {
            try {
                inbox = model.incomingContactInbox()
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                // Keep the latest inbox for this identity until the next refresh succeeds.
            }
        }
    }
    val displayedRequests = model.requests.toList()
    val verification = inbox?.associate { it.request.id to it.verification }.orEmpty()
    fun resolve(request: ContactRequest, accept: Boolean) {
        model.resolveRequest(request.id, accept) {
            inbox = inbox?.filterNot { it.request.id == request.id }
            if (model.requests.isEmpty()) showInbox(false)
            inboxRevision++
        }
    }
    selectedForRequest?.let { person -> ContactRequestComposer(person, model) { selectedForRequest = null } }
    Column(Modifier.fillMaxSize()) {
        if (!showingInbox && !showingGroups) {
            OutlinedTextField(
                query,
                { query = it },
                label = { Text(t("search")) },
                modifier = Modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 12.dp),
                singleLine = true,
            )
            Row(Modifier.padding(horizontal = 8.dp, vertical = 4.dp)) {
                TextButton(onClick = { model.findPeople(query) }, enabled = !model.busy) {
                    Text(t("search"))
                }
                TextButton(onClick = {
                    model.refresh()
                    inboxRevision++
                }, enabled = !model.busy) { Text(t("refresh")) }
            }
            ListItem(headlineContent = { Text(MobileChatText.text(model.language, "newFriends")) },
                leadingContent = {
                    Icon(Icons.Default.Person, null, tint = if (model.pendingRequesterCount > 0)
                        MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline)
                },
                trailingContent = { if (model.pendingRequesterCount > 0) Badge { Text(model.pendingRequesterCount.toString()) } },
                modifier = Modifier.clickable { showInbox(true); inboxRevision++ })
            ListItem(
                headlineContent = { Text(t("group")) },
                leadingContent = {
                    Icon(Icons.Default.Face, null, tint = if (model.contactGroups.isNotEmpty())
                        MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.outline)
                },
                trailingContent = { Text(model.contactGroups.size.toString()) },
                modifier = Modifier.clickable { showGroups(true) },
            )
            if (normalRoster) ListItem(
                headlineContent = { Text(MobileChatText.text(model.language, "starredFriends")) },
                leadingContent = {
                    Icon(if (starred.isEmpty()) Icons.Outlined.Star else Icons.Default.Star, null,
                        tint = if (starred.isEmpty()) MaterialTheme.colorScheme.outline
                        else MaterialTheme.colorScheme.tertiary)
                },
                trailingContent = {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(starred.size.toString())
                        Icon(if (showsStarred) Icons.Default.KeyboardArrowUp else Icons.Default.KeyboardArrowDown, null)
                    }
                },
                modifier = Modifier.clickable {
                    showsStarred = !showsStarred
                    if (showsStarred) list.requestScrollToItem(0)
                },
            )
        }
        Box(Modifier.weight(1f).fillMaxWidth()) {
            LazyColumn(
                state = list,
                contentPadding = PaddingValues(end = if (letterPositions.isEmpty()) 0.dp else 30.dp, bottom = 12.dp),
                modifier = Modifier.fillMaxSize(),
            ) {
                if (showingInbox) {
                    items(displayedRequests, key = { "request-" + it.id }) { request ->
                        ListItem(
                            headlineContent = { Text(request.name, style = MaterialTheme.typography.titleMedium) },
                            supportingContent = {
                                Column {
                                    Text(request.username)
                                    verification[request.id]?.let { details ->
                                        if (details.text.isNotBlank()) Text(details.text)
                                    }
                                }
                            },
                            trailingContent = {
                                Row {
                                    TextButton(
                                        onClick = { resolve(request, true) },
                                        enabled = !model.busy,
                                    ) {
                                        Text(t("accept"))
                                    }
                                    TextButton(
                                        onClick = { resolve(request, false) },
                                        enabled = !model.busy,
                                    ) {
                                        Text(t("reject"))
                                    }
                                }
                            },
                        )
                        verification[request.id]?.let { details ->
                            if (details.attachments.isNotEmpty()) {
                                Column(Modifier.padding(start = 16.dp, end = 16.dp, bottom = 12.dp)) {
                                    IncomingContactGrid(request.id, details, model)
                                }
                            }
                        }
                    }
                } else if (showingGroups) {
                    items(model.contactGroups, key = { it.id }) { group ->
                        ListItem(
                            headlineContent = { Text(group.title) },
                            modifier = Modifier.clickable(enabled = !model.busy) { model.open(group) },
                        )
                    }
                } else if (normalRoster) {
                    if (showsStarred) items(starred, key = { "star/" + it.id }) { person ->
                        ContactRosterRow(person, model, online = model.contactPresence[person.id],
                            onOpen = { onPerson(person) }, starred = true, onStar = {
                                model.setContactStar(person.id, false, account)
                            })
                    }
                    own?.let { person ->
                        item(key = "own/" + person.id) {
                            ContactRosterRow(person, model, onOpen = { onPerson(person) })
                        }
                    }
                    for ((letter, contacts) in sections) {
                        item(key = "letter/$letter") {
                            Text(letter, Modifier.padding(start = 16.dp, top = 8.dp, bottom = 4.dp),
                                style = MaterialTheme.typography.labelMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                        items(contacts, key = { it.id }) { person ->
                            ContactRosterRow(person, model, online = model.contactPresence[person.id],
                                onOpen = { onPerson(person) }, onStar = {
                                    model.setContactStar(person.id, true, account)
                                    showsStarred = true
                                    list.requestScrollToItem(0)
                                })
                        }
                    }
                } else items(model.people, key = { it.id }) { person ->
                    val friend = model.contacts.any { it.id == person.id } && person.id != model.userId
                    ContactRosterRow(person, model, online = model.contactPresence[person.id],
                        onOpen = { onPerson(person) }, starred = person.id in starredIds,
                        onStar = if (friend) {
                            { model.setContactStar(person.id, person.id !in starredIds, account) }
                        } else null,
                        onAdd = if (!friend && person.id != model.userId) {
                            { selectedForRequest = person }
                        } else null)
                }
            }
            if (letterPositions.isNotEmpty()) {
                Column(Modifier.align(Alignment.CenterEnd).width(28.dp).fillMaxHeight()
                    .verticalScroll(rememberScrollState()), verticalArrangement = Arrangement.Center) {
                    for ((letter, position) in letterPositions) {
                        Box(Modifier.fillMaxWidth().height(23.dp)
                            .clickable { scroll.launch { list.scrollToItem(position) } },
                            contentAlignment = Alignment.Center) {
                            Text(letter, style = MaterialTheme.typography.labelSmall,
                                color = MaterialTheme.colorScheme.onSurfaceVariant)
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun ContactRosterRow(
    person: Person,
    model: ChatModel,
    onOpen: () -> Unit,
    online: Boolean? = null,
    starred: Boolean = false,
    onStar: (() -> Unit)? = null,
    onAdd: (() -> Unit)? = null,
) {
    var menu by remember(person.id) { mutableStateOf(false) }
    val starAction = MobileChatText.text(model.language, if (starred) "unstarContact" else "starContact")
    Box {
        ListItem(
            headlineContent = { Text(person.name, style = MaterialTheme.typography.titleMedium) },
            supportingContent = { Text("@" + person.username) },
            leadingContent = { ProfileAvatar(person, model, presence = online) },
            modifier = Modifier.combinedClickable(onClick = onOpen, onLongClickLabel = onStar?.let { starAction },
                onLongClick = onStar?.let { { menu = true } }),
            trailingContent = onAdd?.let {
                { TextButton(onClick = onAdd, enabled = !model.busy) {
                    Text(Strings.text(model.language, "add"))
                } }
            },
        )
        if (onStar != null) DropdownMenu(expanded = menu, onDismissRequest = { menu = false }) {
            DropdownMenuItem(text = { Text(starAction) }, onClick = {
                menu = false
                onStar()
            })
        }
    }
    HorizontalDivider(
        Modifier.padding(start = 76.dp, end = 16.dp),
        color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.55f),
    )
}

@Composable
fun PersonDialog(person: Person, model: ChatModel, profileCode: String? = null, onDismiss: () -> Unit) {
    fun t(key: String) = Strings.text(model.language, key)
    val relationship = model.relationships[person.id]
    LaunchedEffect(person.id) { model.loadRelationship(person.id) }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(person.name) },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                Text(
                    "@" + person.username,
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                TextButton(
                    onClick = {
                        model.create(person.name, listOf(person.id), false)
                        onDismiss()
                    },
                    enabled = !model.busy,
                ) {
                    Text(t("newChat"))
                }
                val actions =
                    if (relationship == null) emptyList()
                    else
                        buildList {
                            if (relationship.friend) add("remove")
                            add(if (relationship.blockedByMe) "unblock" else "block")
                            if (relationship.inboundGate == "denied" && !relationship.blockedByMe)
                                add("reopen")
                        }
                actions.forEach { action ->
                    TextButton(
                        onClick = { model.relationship(person.id, action) },
                        enabled = !model.busy,
                    ) {
                        Text(t(action))
                    }
                }
                TextButton(
                    onClick = { model.loadRelationship(person.id) },
                    enabled = !model.busy,
                ) {
                    Text(t("refresh"))
                }
                ReportForm("user", person.id, model)
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text(t("close")) } },
    )
}

@Composable
fun GroupDialog(model: ChatModel, onDismiss: () -> Unit) {
    val conversation = model.selected ?: return
    fun t(key: String) = Strings.text(model.language, key)
    var name by remember(conversation.id) { mutableStateOf(conversation.title) }
    var memberId by remember(conversation.id) { mutableStateOf("") }
    var announcement by remember(conversation.id) { mutableStateOf(false) }
    var governance by remember(conversation.id) { mutableStateOf(false) }
    if (governance) GroupScreen(model, conversation.id) { governance = false }
    LaunchedEffect(conversation.id, governance) {
        if (!governance) model.loadMembers(refreshRoles = true)
    }
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(conversation.title) },
        text = {
            LazyColumn(modifier = Modifier.fillMaxWidth().heightIn(max = 520.dp)) {
                if (conversation.readOnly) item { Text(t("readOnly")) }
                if (conversation.kind == "direct" && !conversation.readOnly &&
                    model.features["peer_read_receipts"] == true
                ) item { ReadSharingSetting(model, conversation) }
                if (conversation.kind=="group") item { TextButton(onClick={governance=true},enabled=!model.busy){Text(GroupText.text(model.language,"title"))} }
                if (
                    conversation.kind == "group" &&
                        model.features["announcements"] == true
                )
                    item {
                        TextButton(onClick = { announcement = true }, enabled = !model.busy) {
                            Text(t("announcement"))
                        }
                    }
                if (
                    conversation.kind == "group" &&
                        conversation.ownerId == model.userId &&
                        !conversation.readOnly
                ) {
                    item {
                        OutlinedTextField(name, { name = it }, label = { Text(t("title")) })
                        TextButton(
                            onClick = { model.groupChange("rename", name) },
                            enabled = name.isNotBlank() && !model.busy,
                        ) {
                            Text(t("rename"))
                        }
                    }
                    item {
                        OutlinedTextField(
                            memberId,
                            { memberId = it },
                            label = { Text(t("addMember")) },
                        )
                        TextButton(
                            onClick = { model.groupChange("add", memberId) },
                            enabled = memberId.isNotBlank() && !model.busy,
                        ) {
                            Text(t("addMember"))
                        }
                    }
                }
                items(model.members, key = { it.id }) { person ->
                    Column {
                        ListItem(
                            headlineContent = { Text(person.name) },
                            supportingContent = { Text(person.username) },
                            leadingContent = {
                                if (conversation.kind == "group") GroupMemberAvatar(model, person, conversation.ownerId)
                                else ProfileAvatar(person, model)
                            },
                        )
                        if (
                            conversation.kind == "group" &&
                                conversation.ownerId == model.userId &&
                                person.id != model.userId &&
                                !conversation.readOnly
                        )
                            Row {
                                TextButton(
                                    onClick = { governance = true },
                                    enabled = !model.busy,
                                ) {
                                    Text(t("transfer"))
                                }
                                TextButton(
                                    onClick = { model.groupChange("remove", member = person) },
                                    enabled = !model.busy,
                                ) {
                                    Text(t("removeMember"))
                                }
                            }
                    }
                }
                if (model.members.isEmpty()) item { EmptyPanel(model) { model.loadMembers() } }
                if (model.membersNext.isNotEmpty()) item { TextButton(onClick={model.loadMembers(true)},enabled=!model.busy){Text(t("loadMore"))} }
                if (
                    conversation.kind == "group" &&
                        conversation.ownerId != model.userId &&
                        !conversation.readOnly
                )
                    item {
                        TextButton(
                            onClick = {
                                model.groupChange("leave")
                                onDismiss()
                            },
                            enabled = !model.busy,
                        ) {
                            Text(t("leave"))
                        }
                    }
                item { ReportForm("conversation", conversation.id, model) }
            }
        },
        confirmButton = { TextButton(onClick = onDismiss) { Text(t("close")) } },
    )
    if (announcement)
        AnnouncementDialog(model) {
            announcement = false
            model.announcement.reset()
            onDismiss()
        }
}

@Composable
fun ReportForm(type: String, target: String, model: ChatModel) {
    if (model.features["reports"] != true) return
    val pending = model.pendingReport
    val original = pending?.let { org.json.JSONObject(it.payload) }
    val same =
        original == null ||
            (original.optString("targetId") == target && original.optString("targetType") == type)
    var reason by
        remember(type, target, pending?.requestId) {
            mutableStateOf(if (same) original?.optString("reason").orEmpty() else "")
        }
    OutlinedTextField(
        reason,
        { reason = it },
        label = { Text(Strings.text(model.language, "reportReason")) },
        maxLines = 4,
        enabled = pending == null,
        modifier = Modifier.fillMaxWidth(),
    )
    TextButton(
        onClick = { model.report(type, target, reason) },
        enabled = reason.isNotBlank() && same && !model.busy,
    ) {
        Text(Strings.text(model.language, "report"))
    }
}

@Composable
fun AccountTools(model: ChatModel, openQR: () -> Unit) {
    fun t(key: String) = Strings.text(model.language, key)
    var panel by remember { mutableStateOf("") }
    var name by remember(model.me?.name) { mutableStateOf(model.me?.name.orEmpty()) }
    val context = LocalContext.current
    val avatar =
        rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
            uri?.let { model.publishAvatar(context, it) }
        }
    val permission =
        rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            model.setAlerts(granted)
        }
    Column(verticalArrangement = Arrangement.spacedBy(8.dp), modifier = Modifier.fillMaxWidth()) {
        if (model.token.isNotBlank()) {
            val account = model.me ?: Person(model.userId, model.username, model.username)
            AccountAvatar(account, model) { avatar.launch(avatarMimeTypes) }
            val upload = model.avatarUpload
            val queued = model.pendingAvatarForCancellation
            val cancelAvailable = upload?.isActive == true || (queued != null && !model.busy)
            var confirm by remember(upload, queued) { mutableStateOf(false) }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Text("@" + account.username)
                if (cancelAvailable) IconButton(onClick = { confirm = true }) {
                    Box(contentAlignment = Alignment.Center) {
                        CircularProgressIndicator(Modifier.size(26.dp), strokeWidth = 2.dp)
                        Icon(Icons.Default.KeyboardArrowUp,
                            MobileChatText.text(model.language, "stopUpload"), Modifier.size(20.dp))
                    }
                }
            }
            if (confirm && cancelAvailable) AlertDialog(
                onDismissRequest = { confirm = false },
                title = { Text(MobileChatText.text(model.language, "cancelUpload")) },
                dismissButton = { TextButton(onClick = { confirm = false }) {
                    Text(MobileChatText.text(model.language, "continueUpload"))
                } },
                confirmButton = { TextButton(onClick = {
                    confirm = false
                    if (upload != null) model.cancelAvatarUpload(upload)
                    else if (queued != null) model.cancelPendingAvatar(queued)
                }) { Text(MobileChatText.text(model.language, "stopUpload")) } },
            )
            TextButton(onClick = openQR, enabled = !model.busy) {
                Text(MobileProfileText.text(model.language, "myProfileQRCode"))
            }
            AccountDetailsEditors(account, model)
            OutlinedTextField(
                name,
                { name = it },
                label = { Text(t("displayName")) },
                modifier = Modifier.fillMaxWidth(),
            )
            TextButton(
                onClick = { model.updateProfile(name) },
                enabled = name.isNotBlank() && !model.busy,
            ) {
                Text(t("save"))
            }
            if (model.features["avatars"] == true) {
                TextButton(
                    onClick = { avatar.launch(avatarMimeTypes) },
                    enabled = !model.busy,
                ) {
                    Text(t("avatar"))
                }
                if (model.avatarPending)
                    Row {
                        TextButton(onClick = { model.inspectAvatar() }, enabled = !model.busy) {
                            Text(t("refresh"))
                        }
                        TextButton(
                            onClick = { model.publishAvatar(context) },
                            enabled = !model.busy,
                        ) {
                            Text(t("retryAvatar"))
                        }
                    }
            }
            TextButton(
                onClick = {
                    model.loadDevices()
                    panel = "devices"
                },
                enabled = !model.busy,
            ) {
                Text(t("devices"))
            }
            TextButton(
                onClick = {
                    model.loadReports()
                    panel = "reports"
                },
                enabled = !model.busy,
            ) {
                Text(t("myReports"))
            }
        }
        Text(t("privacyNotice"), style = MaterialTheme.typography.bodySmall)
        val enabled = model.alertsEnabled
        Row(verticalAlignment = Alignment.CenterVertically) {
            Switch(
                enabled,
                { value ->
                    if (value && android.os.Build.VERSION.SDK_INT >= 33)
                        permission.launch(android.Manifest.permission.POST_NOTIFICATIONS)
                    else model.setAlerts(value)
                },
            )
            Text(t("alerts"))
        }
    }
    if (panel.isNotEmpty())
        AlertDialog(
            onDismissRequest = { panel = "" },
            title = { Text(t(if (panel == "devices") "devices" else "myReports")) },
            text = {
                LazyColumn(Modifier.heightIn(max = 460.dp)) {
                    if (panel == "devices") {
                        items(model.devices, key = { it.id }) { device ->
                            ListItem(
                                headlineContent = { Text(device.name) },
                                supportingContent = { Text(device.id.take(12)) },
                                trailingContent = {
                                    TextButton(
                                        onClick = { model.revokeDevice(device.id) },
                                        enabled = !model.busy,
                                    ) {
                                        Text(t("revoke"))
                                    }
                                },
                            )
                        }
                        if (model.devices.isEmpty())
                            item { EmptyPanel(model) { model.loadDevices() } }
                    } else {
                        model.pendingReport?.let { pending ->
                            item {
                                val original = org.json.JSONObject(pending.payload)
                                Text(t("pending"))
                                ReportForm(
                                    original.getString("targetType"),
                                    original.getString("targetId"),
                                    model,
                                )
                            }
                        }
                        items(model.reports, key = { it.id }) { report ->
                            ListItem(
                                headlineContent = { Text(report.reason) },
                                supportingContent = {
                                    Text(t(if (report.state == "open") "pending" else report.state))
                                },
                            )
                        }
                        if (model.reports.isEmpty())
                            item { EmptyPanel(model) { model.loadReports() } }
                    }
                }
            },
            confirmButton = { TextButton(onClick = { panel = "" }) { Text(t("close")) } },
        )
}

@Composable
fun EmptyPanel(model: ChatModel, reload: () -> Unit = { model.refresh() }) {
    Column(
        Modifier.fillMaxWidth().padding(28.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(Strings.text(model.language, "empty"), style = MaterialTheme.typography.titleMedium)
        Text(
            Strings.text(model.language, "emptyHelp"),
            Modifier.padding(top = 4.dp),
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = TextAlign.Center,
        )
        TextButton(onClick = reload, enabled = !model.busy) {
            Text(Strings.text(model.language, "refresh"))
        }
    }
}


@Composable
private fun ReadSharingSetting(model: ChatModel, conversation: Conversation) {
    val scope = rememberCoroutineScope()
    var value by remember(conversation) { mutableStateOf<Boolean?>(null) }
    var mutating by remember(conversation) { mutableStateOf(false) }
    var failed by remember(conversation) { mutableStateOf(false) }
    fun update(enabled: Boolean?) {
        if (mutating) return
        mutating = true
        failed = false
        scope.launch {
            try {
                value = model.peerReadSharing(conversation, enabled)
            } catch (failure: CancellationException) {
                throw failure
            } catch (_: Exception) {
                failed = true
            } finally {
                mutating = false
            }
        }
    }
    LaunchedEffect(conversation) { update(null) }
    val title = MobileProfileText.text(model.language, "readSharing")
    ListItem(
        headlineContent = { Text(title) },
        supportingContent = { Text(MobileProfileText.text(model.language, "readSharingDetail")) },
        trailingContent = {
            Switch(value == true, { update(it) }, enabled = value != null && !mutating)
        },
    )
    if (failed) TextButton(onClick = { update(null) }) { Text(Strings.text(model.language, "retry")) }
}
