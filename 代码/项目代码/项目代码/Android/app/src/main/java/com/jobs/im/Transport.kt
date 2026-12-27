package com.jobs.im

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.net.URL
import java.security.KeyStore
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.SSLContext
import javax.net.ssl.TrustManagerFactory
import javax.net.ssl.X509TrustManager
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.json.JSONObject

class TokenVault(private val context: Context) {
    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        return (store.getKey("JobsIM.session", null) as? SecretKey)
            ?: KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").run {
                init(
                    KeyGenParameterSpec.Builder(
                            "JobsIM.session",
                            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
                        )
                        .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                        .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                        .build()
                )
                generateKey()
            }
    }

    private fun writeEncrypted(profile: String, plaintext: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        cipher.updateAAD(profile.toByteArray())
        val bytes = cipher.iv + cipher.doFinal(plaintext.toByteArray())
        val file =
            android.util.AtomicFile(
                java.io.File(context.noBackupFilesDir, Isolation.digest(profile) + ".session")
            )
        var stream: java.io.FileOutputStream? = null
        try {
            stream = file.startWrite()
            stream.write(bytes)
            stream.fd.sync()
            file.finishWrite(stream)
        } catch (error: Exception) {
            stream?.let { file.failWrite(it) }
            throw error
        }
    }

    fun save(profile: String, token: String) = writeEncrypted(profile, token)

    fun saveSession(session: NativeSession, commitId: String) =
        writeEncrypted(
            session.binding.profile,
            session.stored().put("commitId", commitId).toString(),
        )

    fun savedCommit(binding: SessionBinding): String =
        decrypt(binding.profile)
            ?.let {
                if (!it.startsWith("{")) "" else JSONObject(it).optString("commitId")
            }
            .orEmpty()

    private fun decrypt(profile: String): String? {
        val file =
            android.util.AtomicFile(
                java.io.File(context.noBackupFilesDir, Isolation.digest(profile) + ".session")
            )
        val bytes =
            try {
                file.openRead().use { readLimited(it, 128 * 1024) }
            } catch (_: java.io.FileNotFoundException) {
                return null
            }
        require(bytes.size > 28 && bytes.size <= 128 * 1024)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes.copyOfRange(0, 12)))
        cipher.updateAAD(profile.toByteArray())
        return String(cipher.doFinal(bytes.copyOfRange(12, bytes.size)))
    }

    fun loadLegacy(profile: String): String? = decrypt(profile)?.takeUnless { it.startsWith("{") }

    fun load(profile: String): String? =
        decrypt(profile)?.let {
            if (it.startsWith("{")) JSONObject(it).getString("token") else it
        }

    fun loadSession(binding: SessionBinding): NativeSession? =
        decrypt(binding.profile)?.let {
            if (!it.startsWith("{")) null else NativeSession.restore(JSONObject(it), binding)
        }

    fun clear(profile: String) {
        android.util
            .AtomicFile(
                java.io.File(context.noBackupFilesDir, Isolation.digest(profile) + ".session")
            )
            .delete()
    }
    // A login restores the live account explicitly; cached ciphertext is never used across
    // profiles.
}

class ApiFailure(val status: Int, val code: String, retryAfter: String? = null) : Exception("HTTP $status $code") {
    val retryAfterMs = retryAfter?.let { header ->
        val seconds = header.toLongOrNull()
        val wait = if (seconds != null) seconds.coerceIn(0, Int.MAX_VALUE.toLong()) * 1000L else runCatching {
            java.time.ZonedDateTime.parse(header, java.time.format.DateTimeFormatter.RFC_1123_DATE_TIME)
                .toInstant().toEpochMilli() - System.currentTimeMillis()
        }.getOrNull()
        wait?.coerceAtLeast(1000L)
    } ?: 30_000L
}

internal class InstanceTrust(ca: ByteArray) {
    val manager: X509TrustManager
    val factory: javax.net.ssl.SSLSocketFactory

    init {
        val certificate =
            CertificateFactory.getInstance("X.509").generateCertificate(ca.inputStream())
                as X509Certificate
        certificate.checkValidity()
        val keys =
            KeyStore.getInstance(KeyStore.getDefaultType()).apply {
                load(null)
                setCertificateEntry("instance-ca", certificate)
            }
        val managers =
            TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm()).apply {
                init(keys)
            }.trustManagers
        manager = managers.filterIsInstance<X509TrustManager>().single()
        factory = SSLContext.getInstance("TLS")
            .apply { init(null, arrayOf(manager), null) }
            .socketFactory
    }
}

open class Api(private val base: String, private val token: String = "", ca: ByteArray? = null) {
    private val factory = ca?.let { InstanceTrust(it).factory }

    open suspend fun request(
        path: String,
        method: String = "GET",
        data: JSONObject? = null,
    ): JSONObject =
        withContext(Dispatchers.IO) {
            val connection = URL(base + "/api" + path).openConnection() as HttpsURLConnection
            try {
                connection.instanceFollowRedirects = false
                connection.connectTimeout = 3500
                connection.readTimeout = 5000
                connection.requestMethod = method
                factory?.let { connection.sslSocketFactory = it }
                connection.setRequestProperty("Accept", "application/json")
                if (token.isNotBlank())
                    connection.setRequestProperty("Authorization", "Bearer $token")
                if (data != null) {
                    connection.doOutput = true
                    connection.setRequestProperty("Content-Type", "application/json")
                    connection.outputStream.use { it.write(data.toString().toByteArray()) }
                }
                val code = connection.responseCode
                if (code !in 200..299) {
                    val errorBody =
                        connection.errorStream?.bufferedReader()?.use { it.readText() }.orEmpty()
                    val errorCode = runCatching {
                        JSONObject(errorBody).optJSONObject("error")?.optString("code")
                    }
                        .getOrNull()
                        .orEmpty()
                    throw ApiFailure(code, errorCode, connection.getHeaderField("Retry-After"))
                }
                val body = connection.inputStream.bufferedReader().use { it.readText() }
                if (body.isBlank()) JSONObject() else JSONObject(body)
            } finally {
                connection.disconnect()
            }
        }

    open suspend fun migration(path: String, method: String, data: JSONObject?, store: String, current: () -> Boolean = { true }): JSONObject = withContext(Dispatchers.IO) { coroutineScope {
        require(path.matches(Regex("/sync/(migration-capabilities|migration-pairings|migration-pairing-results|migration-results|migrations(?:/[0-9a-f-]{36}(?:/(?:key|validate|installed|cancel))?)?)")))
        SyncWire.id(store)
        val connection=URL(base+"/api"+path).openConnection() as HttpsURLConnection
        val watch=launch(Dispatchers.IO){while(isActive){delay(100);if(!current()){connection.disconnect();break}}}
        try {
            require(current());connection.instanceFollowRedirects=false;connection.connectTimeout=3500;connection.readTimeout=120000;connection.requestMethod=method
            factory?.let{connection.sslSocketFactory=it};connection.setRequestProperty("Authorization","Bearer $token");connection.setRequestProperty("X-JobsIM-Store-Generation",store);connection.setRequestProperty("Accept","application/json");connection.setRequestProperty("Cache-Control","no-store")
            if(data!=null){connection.doOutput=true;connection.setRequestProperty("Content-Type","application/json");val bytes=data.toString().toByteArray();try{require(bytes.size<=MigrationProtocol.limit);connection.outputStream.use{it.write(bytes)}}finally{bytes.fill(0)}}
            val status=connection.responseCode
            if(status !in 200..299){val bytes=connection.errorStream?.use{readLimited(it,64*1024)};throw ApiFailure(status,bytes?.let{runCatching{JSONObject(String(it)).getJSONObject("error").getString("code")}.getOrDefault("MIGRATION_UNKNOWN")}.orEmpty())}
            val bytes=connection.inputStream.use{readLimited(it,4*1024*1024)};JSONObject(MigrationProtocol.utf8(bytes))
        }finally{watch.cancel();connection.disconnect()}
    } }
    open suspend fun receipt(path: String, method: String, data: JSONObject?, store: String, current: () -> Boolean = { true }): JSONObject = withContext(Dispatchers.IO) { coroutineScope {
        require(path.matches(Regex("/sync/(receipt-context(?:\\?schemaVersion=[12])?|receipt-profiles\\?schemaVersion=[12]&buildDigest=[0-9a-f]{64}|receipt-targets/[0-9a-f-]{36}(?:\\?schemaVersion=[12](?:&qualificationId=[0-9a-f-]{36})?)?|storage(?:-results)?|receipt-challenges|receipts|receipt-results|object-receipt-challenges|object-receipts|object-receipt-results)")))
        SyncWire.id(store)
        val connection=URL(base+"/api"+path).openConnection() as HttpsURLConnection
        val watch=launch(Dispatchers.IO){while(isActive){delay(100);if(!current()){connection.disconnect();break}}}
        try {
            require(current());connection.instanceFollowRedirects=false;connection.connectTimeout=3500;connection.readTimeout=120000;connection.requestMethod=method
            factory?.let{connection.sslSocketFactory=it};connection.setRequestProperty("Authorization","Bearer $token");connection.setRequestProperty("X-JobsIM-Store-Generation",store);connection.setRequestProperty("Accept","application/json");connection.setRequestProperty("Cache-Control","no-store")
            if(data!=null){connection.doOutput=true;connection.setRequestProperty("Content-Type","application/json");val bytes=data.toString().toByteArray();try{require(bytes.size<=32*1024);connection.outputStream.use{it.write(bytes)}}finally{bytes.fill(0)}}
            val status=connection.responseCode
            if(status !in 200..299){val bytes=connection.errorStream?.use{readLimited(it,64*1024)};throw ApiFailure(status,bytes?.let{runCatching{JSONObject(String(it)).getJSONObject("error").getString("code")}.getOrDefault("RECEIPT_UNKNOWN")}.orEmpty())}
            val bytes=connection.inputStream.use{readLimited(it,4*1024*1024)};JSONObject(MigrationProtocol.utf8(bytes))
        }finally{watch.cancel();connection.disconnect()}
    } }
    open suspend fun migrationBytes(path: String, store: String, limit: Int, current: () -> Boolean = { true }): ByteArray = withContext(Dispatchers.IO) { coroutineScope {
        SyncWire.id(store);require(limit in 1..(MigrationProtocol.limit+4096));require(path.matches(Regex("/sync/migrations/[0-9a-f-]{36}/capsule|/media/[0-9a-f-]{36}|/messages/[0-9a-f-]{36}/attachment")))
        val connection=URL(base+"/api"+path).openConnection() as HttpsURLConnection
        val watch=launch(Dispatchers.IO){while(isActive){delay(100);if(!current()){connection.disconnect();break}}}
        try{
            require(current());connection.instanceFollowRedirects=false;connection.connectTimeout=3500;connection.readTimeout=120000;factory?.let{connection.sslSocketFactory=it};connection.setRequestProperty("Authorization","Bearer $token");connection.setRequestProperty("X-JobsIM-Store-Generation",store);connection.setRequestProperty("Cache-Control","no-store")
            val status=connection.responseCode;if(status!=200){val error=connection.errorStream?.use{readLimited(it,64*1024)};throw ApiFailure(status,error?.let{runCatching{JSONObject(String(it)).getJSONObject("error").getString("code")}.getOrDefault("MIGRATION_DOWNLOAD_UNKNOWN")}.orEmpty())};val rawLength=connection.getHeaderField("Content-Length");val length=rawLength?.toLongOrNull();require(rawLength==null||length!=null&&length>=0);require(length==null||length<=limit)
            val runtime=Runtime.getRuntime();val budget=((runtime.maxMemory()-(runtime.totalMemory()-runtime.freeMemory())-8*1024*1024)/6).coerceAtMost(limit.toLong()).toInt();require(budget>0&&(length==null||length<=budget)){"MIGRATION_MEMORY_LIMIT"}
            connection.inputStream.use{readLimited(it,budget)}.also{bytes->try{require(current()&&(length==null||bytes.size.toLong()==length))}catch(e:Throwable){bytes.fill(0);throw e}}
        }finally{watch.cancel();connection.disconnect()}
    } }

    open suspend fun upload(
        name: String,
        mime: String,
        bytes: ByteArray,
        path: String = "/media",
        fields: Map<String, String> = emptyMap(),
    ): JSONObject =
        withContext(Dispatchers.IO) {
            val boundary = "JobsIM" + java.util.UUID.randomUUID().toString()
            val connection = URL(base + "/api" + path).openConnection() as HttpsURLConnection
            val disconnectOnCancel = if (path == "/me/avatar") launch(start = CoroutineStart.UNDISPATCHED) {
                try {
                    awaitCancellation()
                } finally {
                    connection.disconnect()
                }
            } else null
            try {
                connection.instanceFollowRedirects = false
                connection.connectTimeout = 3500
                connection.readTimeout = 30000
                connection.requestMethod = "POST"
                connection.doOutput = true
                if (disconnectOnCancel != null) connection.setChunkedStreamingMode(32 * 1024)
                factory?.let { connection.sslSocketFactory = it }
                connection.setRequestProperty("Authorization", "Bearer $token")
                connection.setRequestProperty(
                    "Content-Type",
                    "multipart/form-data; boundary=$boundary",
                )
                val safeName =
                    name.replace("\\", "_").replace("\"", "_").replace("\r", "_").replace("\n", "_")
                connection.outputStream.use { output ->
                    fields.forEach { (key, value) ->
                        require(key.matches(Regex("[A-Za-z]+")))
                        output.write(
                            ("--$boundary\r\nContent-Disposition: form-data; name=\"$key\"\r\n\r\n$value\r\n")
                                .toByteArray()
                        )
                    }
                    output.write(
                        ("--$boundary\r\nContent-Disposition: form-data; name=\"file\"; filename=\"$safeName\"\r\nContent-Type: $mime\r\n\r\n")
                            .toByteArray()
                    )
                    var offset = 0
                    while (offset < bytes.size) {
                        ensureActive()
                        val length = minOf(32 * 1024, bytes.size - offset)
                        output.write(bytes, offset, length)
                        offset += length
                    }
                    output.write("\r\n--$boundary--\r\n".toByteArray())
                }
                if (connection.responseCode !in 200..299) {
                    val body =
                        connection.errorStream?.bufferedReader()?.use { it.readText() }.orEmpty()
                    throw ApiFailure(
                        connection.responseCode,
                        runCatching { JSONObject(body).getJSONObject("error").getString("code") }
                            .getOrDefault("UPLOAD_FAILED"),
                    )
                }
                JSONObject(connection.inputStream.bufferedReader().use { it.readText() })
            } finally {
                disconnectOnCancel?.cancel()
                connection.disconnect()
            }
        }

    open suspend fun download(
        path: String,
        limit: Int = 64 * 1024 * 1024,
    ): Pair<ByteArray, String> =
        withContext(Dispatchers.IO) {
            require(path.startsWith("/") && !path.startsWith("//") && !path.contains(".."))
            val connection =
                URL(base + "/api" + path.removePrefix("/api")).openConnection()
                    as HttpsURLConnection
            try {
                connection.instanceFollowRedirects = false
                connection.connectTimeout = 3500
                connection.readTimeout = 30000
                factory?.let { connection.sslSocketFactory = it }
                connection.setRequestProperty("Authorization", "Bearer $token")
                if (connection.responseCode !in 200..299) {
                    val body =
                        connection.errorStream?.bufferedReader()?.use { it.readText() }.orEmpty()
                    throw ApiFailure(
                        connection.responseCode,
                        runCatching { JSONObject(body).getJSONObject("error").getString("code") }
                            .getOrDefault("DOWNLOAD_DENIED"),
                    )
                }
                val output = java.io.ByteArrayOutputStream()
                connection.inputStream.use { input ->
                    val buffer = ByteArray(8192)
                    while (true) {
                        val n = input.read(buffer)
                        if (n < 0) break
                        require(output.size() + n <= limit) { "DOWNLOAD_LIMIT" }
                        output.write(buffer, 0, n)
                    }
                }
                output.toByteArray() to (connection.contentType ?: "application/octet-stream")
            } finally {
                connection.disconnect()
            }
        }

    internal open suspend fun videoUpload(
        target: ChatVideoUploadTarget,
        family: String,
        body: ByteArray? = null,
    ): JSONObject = withContext(Dispatchers.IO) {
        require(token.isNotBlank())
        SyncWire.id(family)
        require((body?.size ?: 0) in target.bodySize)
        val url = URL(base + "/api" + target.path)
        val connection = url.openConnection() as HttpsURLConnection
        val disconnectOnCancel = launch(start = CoroutineStart.UNDISPATCHED) {
            try {
                awaitCancellation()
            } finally {
                connection.disconnect()
            }
        }
        try {
            connection.instanceFollowRedirects = false
            connection.useCaches = false
            connection.connectTimeout = 3500
            connection.readTimeout = 30_000
            connection.requestMethod = target.method
            factory?.let { connection.sslSocketFactory = it }
            connection.setRequestProperty("Authorization", "Bearer $token")
            connection.setRequestProperty("X-JobsIM-Auth-Family", family)
            connection.setRequestProperty("Accept", "application/json")
            connection.setRequestProperty("Cache-Control", "no-store")
            if (body != null) {
                connection.doOutput = true
                connection.setFixedLengthStreamingMode(body.size)
                connection.setRequestProperty("Content-Type", target.contentType)
                connection.outputStream.use { it.write(body) }
            }
            val status = connection.responseCode
            if (status !in 200..299) {
                val bytes = connection.errorStream?.use { readLimited(it, 16 * 1024) }
                val code = runCatching {
                    JSONObject(bytes?.decodeToString().orEmpty()).getJSONObject("error").getString("code")
                }.getOrDefault("VIDEO_UPLOAD_UNCONFIRMED")
                throw ApiFailure(status, code)
            }
            JSONObject(connection.inputStream.use { readLimited(it, 16 * 1024) }.decodeToString())
        } finally {
            disconnectOnCancel.cancel()
            connection.disconnect()
        }
    }

    internal open suspend fun downloadChatMedia(
        path: String,
        file: java.io.File,
        kind: ChatMediaKind,
    ): String = withContext(Dispatchers.IO) {
        require(path.startsWith("/") && !path.startsWith("//") && !path.contains(".."))
        val connection = URL(base + "/api" + path.removePrefix("/api")).openConnection() as HttpsURLConnection
        val disconnectOnCancel = launch(start = CoroutineStart.UNDISPATCHED) {
            try {
                awaitCancellation()
            } finally {
                connection.disconnect()
            }
        }
        try {
            connection.instanceFollowRedirects = false
            connection.connectTimeout = 3500
            connection.readTimeout = 30000
            factory?.let { connection.sslSocketFactory = it }
            connection.setRequestProperty("Authorization", "Bearer $token")
            val status = connection.responseCode
            if (status !in 200..299) {
                val bytes = connection.errorStream?.use { readLimited(it, 16 * 1024) }
                val code = runCatching {
                    JSONObject(bytes?.decodeToString().orEmpty()).getJSONObject("error").getString("code")
                }.getOrDefault("DOWNLOAD_DENIED")
                throw ApiFailure(status, code)
            }
            val mime = connection.contentType.orEmpty()
            require(mime.startsWith(kind.mimePrefix))
            val length = connection.getHeaderField("Content-Length")?.toLongOrNull()
            require(length == null || length in 1..kind.maxBytes) { "DOWNLOAD_LIMIT" }
            file.outputStream().buffered().use { output ->
                connection.inputStream.use { input ->
                    val buffer = ByteArray(64 * 1024)
                    var remaining = kind.maxBytes
                    while (true) {
                        ensureActive()
                        val bytes = input.read(buffer)
                        if (bytes < 0) break
                        require(bytes.toLong() <= remaining) { "DOWNLOAD_LIMIT" }
                        output.write(buffer, 0, bytes)
                        remaining -= bytes
                    }
                }
            }
            mime
        } catch (failure: Exception) {
            file.delete()
            throw failure
        } finally {
            disconnectOnCancel.cancel()
            connection.disconnect()
        }
    }

    open suspend fun downloadExport(
        path: String,
        downloadToken: String,
        directory: java.io.File,
        current: () -> Boolean,
        progress: (Long, Long?) -> Unit,
    ): PersonalExportFile {
        require(path.matches(Regex("/me/data-exports/[0-9a-f-]{36}/download")))
        require(downloadToken.matches(Regex("[A-Za-z0-9_-]{16,256}")))
        val connection = URL(base + "/api" + path).openConnection() as HttpsURLConnection
        connection.instanceFollowRedirects = false
        connection.useCaches = false
        connection.connectTimeout = 3500
        connection.readTimeout = 30000
        factory?.let { connection.sslSocketFactory = it }
        connection.setRequestProperty("Accept", "application/zip")
        connection.setRequestProperty("Accept-Encoding", "identity")
        connection.setRequestProperty("Cache-Control", "no-store")
        connection.setRequestProperty("Authorization", "Bearer $token")
        connection.setRequestProperty("X-JobsIM-Download-Token", downloadToken)
        return streamPersonalExport(connection, directory, current, progress)
    }
}
