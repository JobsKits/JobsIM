package com.jobs.im

import android.util.JsonReader
import android.util.JsonToken
import java.io.InputStream
import java.net.URI

internal object DeploymentAddressImport {
    private const val maxBytes = 64 * 1024

    fun read(input: InputStream): String {
        val text = MigrationProtocol.utf8(readLimited(input, maxBytes))
        return JsonReader(text.reader()).use { reader ->
            var address: String? = null
            reader.beginObject()
            while (reader.hasNext()) {
                if (reader.nextName() == "url") {
                    require(address == null && reader.peek() == JsonToken.STRING)
                    address = reader.nextString()
                } else {
                    reader.skipValue()
                }
            }
            reader.endObject()
            require(reader.peek() == JsonToken.END_DOCUMENT)
            origin(requireNotNull(address))
        }
    }

    fun origin(raw: String): String {
        val uri = URI.create(raw.trim())
        val host = requireNotNull(uri.host)
        require(uri.scheme.equals("https", ignoreCase = true) && host.isNotBlank() && '%' !in host)
        require(uri.rawUserInfo == null && uri.rawQuery == null && uri.rawFragment == null)
        require(uri.rawPath == "" || uri.rawPath == "/")
        require(uri.port in 1..65535 || (uri.port == -1 && uri.rawAuthority == host))
        return "https://${uri.rawAuthority}"
    }

    fun connectionDraft(raw: String): String {
        val draft = raw.trim()
        val tls = if (draft.startsWith("http://", ignoreCase = true)) {
            "https://" + draft.substring("http://".length)
        } else {
            draft
        }
        val uri = URI(origin(tls))
        val port = if (uri.port < 0) "" else ":${uri.port}"
        return "https://${uri.host.lowercase()}$port"
    }
}
