package com.jobs.im

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.CancellationException

internal suspend fun loadAvatar(model: ChatModel, path: String): Bitmap? {
    if (path.isBlank()) return null
    return try {
        model.image(path)?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
    } catch (failure: CancellationException) {
        throw failure
    } catch (_: Exception) {
        null
    }
}

@Composable
private fun AvatarSource(person: Person, model: ChatModel, dim: Boolean = false) {
    val bitmap by produceState<Bitmap?>(null, person.avatar, model.storageNamespace) {
        value = null
        value = loadAvatar(model, person.avatar)
    }
    val image = bitmap
    if (image != null) Image(image.asImageBitmap(), person.name, Modifier.fillMaxSize().alpha(if (dim) .55f else 1f), contentScale = ContentScale.Crop)
    else Image(painterResource(R.drawable.jobsim_default_avatar), person.name, Modifier.fillMaxSize(), contentScale = ContentScale.Crop)
}

@Composable
fun ProfileAvatar(person: Person, model: ChatModel, modifier: Modifier = Modifier, presence: Boolean? = null) {
    Box(modifier.size(44.dp)) {
        Surface(shape = MaterialTheme.shapes.small, modifier = Modifier.fillMaxSize()) {
            AvatarSource(person, model, dim = presence == false)
        }
        if (presence != null) {
            val label = PresenceText.text(model.language, presence)
            Box(
                Modifier.align(Alignment.BottomEnd)
                    .size(12.dp)
                    .background(presenceColor(presence), CircleShape)
                    .border(1.5.dp, MaterialTheme.colorScheme.surface, CircleShape)
                    .semantics { contentDescription = label },
            )
        }
    }
}

@Composable
internal fun presenceColor(online: Boolean): Color {
    val colors = MaterialTheme.colorScheme
    if (!online) return colors.onSurfaceVariant
    return if (colors.surface.luminance() < .5f) Color(0xFF4DE691) else Color(0xFF1B7745)
}

@Composable
internal fun AccountAvatar(person: Person, model: ChatModel, onPick: () -> Unit) {
    var expanded by remember(model.storageNamespace) { mutableStateOf(false) }
    val pull = Modifier.clickable(enabled = model.features["avatars"] == true && !model.busy,
        onClickLabel = Strings.text(model.language, "avatar"), onClick = onPick).pointerInput(expanded) {
        var movement = 0f
        val threshold = 30.dp.toPx()
        detectVerticalDragGestures(
            onDragStart = { movement = 0f },
            onVerticalDrag = { change, amount -> change.consume(); movement += amount },
            onDragEnd = {
                if (movement > threshold && !expanded) expanded = true
                if (movement < -threshold && expanded) expanded = false
            },
        )
    }
    if (!expanded) {
        ProfileAvatar(person, model, pull)
        return
    }
    val history by produceState(emptyList<String>(), model.storageNamespace, person.profileVersion) {
        value = try {
            model.avatarFrames()
        } catch (failure: CancellationException) {
            throw failure
        } catch (_: Exception) {
            emptyList()
        }
    }
    val frames = history.ifEmpty { listOf(person.avatar) }
    val pager = rememberPagerState { frames.size }
    HorizontalPager(pager, modifier = Modifier.fillMaxWidth().aspectRatio(1.5f).then(pull)) { page ->
        AvatarSource(person.copy(avatar = frames[page]), model)
    }
}
