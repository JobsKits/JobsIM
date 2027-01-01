// PhoneContactField.kt
// JobsIM
// Created by Jobs on 2026年12月26日，星期六.

package com.jobs.im

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.ArrowDropDown
import androidx.compose.material.icons.filled.Check
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Search
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties

@Composable
internal fun PhoneContactField(
    model: ChatModel,
    value: String,
    onRegionChange: () -> Unit,
    update: (String) -> Unit,
) {
    val iso = LocalConfiguration.current.locales[0]?.country.orEmpty()
    var draft by remember { mutableStateOf(PhoneDirectory.parse(value, PhoneDirectory.initial(iso))) }
    var showPicker by remember { mutableStateOf(false) }
    val country = draft.region
    val description = country.name(model.language) + " " + country.dial

    LaunchedEffect(value) {
        if (value != draft.full) draft = PhoneDirectory.parse(value, draft.region)
    }
    fun change(next: PhoneDraft) {
        if (draft.region != next.region) onRegionChange()
        draft = next
        update(next.full)
    }

    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        OutlinedButton(
            onClick = { showPicker = true },
            enabled = !model.contactBusy,
            modifier = Modifier.heightIn(min = 56.dp).semantics { contentDescription = description },
            shape = MaterialTheme.shapes.small,
            contentPadding = PaddingValues(horizontal = 10.dp),
        ) {
            Text(country.flag + " " + country.dial)
            Icon(Icons.Default.ArrowDropDown, null)
        }
        OutlinedTextField(
            draft.local,
            { change(PhoneDirectory.parse(it.take(40), country)) },
            label = { Text(ContactSecurityText.text(model.language, "contactPhone")) },
            enabled = !model.contactBusy,
            singleLine = true,
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Phone),
            modifier = Modifier.weight(1f),
        )
    }
    if (showPicker) {
        CountryCodePicker(model.language, country, dismiss = { showPicker = false }) { selected ->
            showPicker = false
            if (selected != country) change(draft.copy(region = selected))
        }
    }
}

@Composable
private fun CountryCodePicker(
    language: String,
    current: PhoneRegion,
    dismiss: () -> Unit,
    select: (PhoneRegion) -> Unit,
) {
    fun t(key: String) = ContactSecurityText.text(language, key)
    var query by remember { mutableStateOf("") }
    val names = remember(language) { PhoneDirectory.regions.associateWith { it.name(language) } }
    val rows = remember(query, names) {
        PhoneDirectory.regions.filter { it.matches(query, names.getValue(it)) }
    }
    val state = rememberLazyListState()
    LaunchedEffect(query) { state.scrollToItem(0) }
    Dialog(onDismissRequest = dismiss, properties = DialogProperties(usePlatformDefaultWidth = false)) {
        Surface(Modifier.fillMaxSize()) {
            Column(Modifier.safeDrawingPadding().imePadding().padding(horizontal = 20.dp)) {
                Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                    Text(t("countryTitle"), Modifier.weight(1f), style = MaterialTheme.typography.titleLarge)
                    IconButton(onClick = dismiss) { Icon(Icons.Default.Close, t("close")) }
                }
                OutlinedTextField(
                    query, { query = it.take(64) }, Modifier.fillMaxWidth(), singleLine = true,
                    placeholder = { Text(t("countrySearch")) },
                    leadingIcon = { Icon(Icons.Default.Search, null) },
                    trailingIcon = if (query.isNotEmpty()) {
                        { IconButton(onClick = { query = "" }) { Icon(Icons.Default.Close, t("clear")) } }
                    } else null,
                )
                if (rows.isEmpty()) Text(t("empty"), Modifier.padding(vertical = 20.dp))
                LazyColumn(Modifier.fillMaxWidth().weight(1f), state = state) {
                    items(rows, key = { it.iso }) { row ->
                        val active = row == current
                        Row(
                            Modifier.fillMaxWidth().heightIn(min = 56.dp).clickable { select(row) }
                                .padding(vertical = 10.dp, horizontal = 4.dp),
                            horizontalArrangement = Arrangement.spacedBy(10.dp),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Text(row.flag, style = MaterialTheme.typography.titleLarge)
                            Text(names.getValue(row), Modifier.weight(1f), style = MaterialTheme.typography.bodyLarge)
                            if (active) Icon(Icons.Default.Check, null, tint = MaterialTheme.colorScheme.primary)
                            Text(row.dial, color = MaterialTheme.colorScheme.primary)
                        }
                        HorizontalDivider()
                    }
                }
            }
        }
    }
}
