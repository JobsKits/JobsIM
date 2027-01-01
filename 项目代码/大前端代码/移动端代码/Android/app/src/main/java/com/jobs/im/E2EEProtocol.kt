// Created by Jobs on 2026年12月31日，星期四.
package com.jobs.im

import java.math.BigInteger
import java.security.Key
import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.MessageDigest
import java.security.PrivateKey
import java.security.SecureRandom
import java.security.Signature
import java.security.interfaces.RSAPublicKey
import java.security.spec.MGF1ParameterSpec
import java.security.spec.PKCS8EncodedKeySpec
import java.security.spec.X509EncodedKeySpec
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.OAEPParameterSpec
import javax.crypto.spec.PSource
import javax.crypto.spec.SecretKeySpec
import org.json.JSONArray
import org.json.JSONObject

internal const val chatFileLimit = 256 * 1024
internal const val chatWireLimit = 900 * 1024
private const val fileMagic = "\u0000JIMFILE1."
private val protectedHeader = """{"alg":"RSA-OAEP-256","enc":"A256GCM"}""".toByteArray().encoded()
private val keyFormat = Regex("[a-zA-Z0-9_-]{43}")
private val userFormat = Regex("[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}")

internal fun ByteArray.encoded(): String = Base64.getUrlEncoder().withoutPadding().encodeToString(this)
private fun String.decoded(size: Int? = null): ByteArray {
    require(isNotEmpty())
    val bytes = Base64.getUrlDecoder().decode(this)
    require((size == null || bytes.size == size) && bytes.encoded() == this)
    return bytes
}
private fun String.unpacked() = JSONObject(decoded().decodeToString(throwOnInvalidSequence = true))
private fun JSONObject.packed() = toString().toByteArray().encoded()
private fun String.fingerprint() = MessageDigest.getInstance("SHA-256").digest(decoded()).encoded()
private fun String.rsaPublic(): RSAPublicKey {
    require(length < 512)
    val key = KeyFactory.getInstance("RSA").generatePublic(X509EncodedKeySpec(decoded())) as RSAPublicKey
    require(key.modulus.bitLength() == 2048 && key.publicExponent == BigInteger.valueOf(65537))
    return key
}
private fun PrivateKey.sign(text: String): String =
    Signature.getInstance("SHA256withRSA").run {
        initSign(this@sign)
        update(text.toByteArray())
        sign().encoded()
    }

private fun RSAPublicKey.verifySignature(text: String, proof: String) {
    Signature.getInstance("SHA256withRSA").run {
        initVerify(this@verifySignature)
        update(text.toByteArray())
        require(verify(proof.decoded(256)))
    }
}

// The Android provider default for the MGF1 digest may differ from the OAEP digest.
private fun wrap(mode: Int, key: Key, input: ByteArray): ByteArray =
    Cipher.getInstance("RSA/ECB/OAEPWithSHA-256AndMGF1Padding").run {
        init(mode, key, OAEPParameterSpec("SHA-256", "MGF1", MGF1ParameterSpec.SHA256, PSource.PSpecified.DEFAULT))
        doFinal(input)
    }

private fun crypt(mode: Int, raw: ByteArray, iv: ByteArray, input: ByteArray): ByteArray =
    Cipher.getInstance("AES/GCM/NoPadding").run {
        require(raw.size == 32 && iv.size == 12)
        init(mode, SecretKeySpec(raw, "AES"), GCMParameterSpec(128, iv))
        updateAAD(protectedHeader.toByteArray())
        doFinal(input)
    }

internal class ChatDevice(val value: JSONObject) {
    val user = value.getString("userId")
    val kid = value.getString("kid")
    val status = value.getString("status")
    val encryption = value.getString("encryptionKey")
    private val signing = value.getString("signingKey")
    val encrypt = encryption.rsaPublic()
    val verify = signing.rsaPublic()
    val pin = kid + "." + encryption.fingerprint()

    init {
        require(userFormat.matches(user) && keyFormat.matches(kid) && encryption != signing)
        require(status in setOf("active", "pending", "revoked") && signing.fingerprint() == kid)
        verify.verifySignature("JobsIM-device-v1\n$user\n$encryption\n$signing", value.getString("proof"))
    }
}

internal data class ChatFile(val name: String, val mime: String, val bytes: ByteArray, val caption: String = "") {
    init {
        require(name.length in 1..255 && mime.length <= 200)
        require(!Regex("[\\x00-\\x1f\\x7f/\\\\\\u202a-\\u202e\\u2066-\\u2069]").containsMatchIn(name))
        require(bytes.size in 1..chatFileLimit) { "E2EE_FILE_LIMIT" }
    }

    override fun toString() = "ChatFile(redacted)"

    fun body() = fileMagic + JSONObject().put("name", name).put("mime", mime)
        .put("data", bytes.encoded()).put("caption", caption).toString()
}

internal class OpenedChat(val text: String, val file: ChatFile? = null)

internal class ChatKeys private constructor(
    val device: ChatDevice,
    private val decrypt: PrivateKey,
    private val sign: PrivateKey,
) {
    companion object {
        fun create(user: String): ChatKeys {
            require(userFormat.matches(user))
            val generator = KeyPairGenerator.getInstance("RSA").apply { initialize(2048) }
            val box = generator.generateKeyPair()
            val author = generator.generateKeyPair()
            val encryption = box.public.encoded.encoded()
            val signing = author.public.encoded.encoded()
            val proof = author.private.sign("JobsIM-device-v1\n$user\n$encryption\n$signing")
            val value = JSONObject().put("userId", user).put("kid", signing.fingerprint())
                .put("encryptionKey", encryption).put("signingKey", signing).put("proof", proof)
                .put("status", "active")
            return ChatKeys(ChatDevice(value), box.private, author.private)
        }

        fun restore(encoded: String): ChatKeys {
            val data = JSONObject(encoded)
            fun key(name: String) = KeyFactory.getInstance("RSA")
                .generatePrivate(PKCS8EncodedKeySpec(data.getString(name).decoded()))
            return ChatKeys(ChatDevice(data.getJSONObject("device")), key("decrypt"), key("sign"))
        }
    }

    // This representation goes directly to the local Keystore-protected vault.
    fun store() = JSONObject().put("device", device.value).put("decrypt", decrypt.encoded.encoded())
        .put("sign", sign.encoded.encoded()).toString()

    fun registration() = JSONObject().put("signingKey", device.value.getString("signingKey"))
        .put("encryptionKey", device.encryption).put("proof", device.value.getString("proof"))

    fun authorize(target: ChatDevice, action: String): JSONObject {
        require(action in setOf("approve", "revoke") && target.user == device.user && target.kid != device.kid)
        val input = listOf("JobsIM-authorize-v1", device.user, device.kid, target.kid, action, target.encryption)
        return JSONObject().put("kid", device.kid).put("target", target.kid).put("action", action)
            .put("proof", sign.sign(input.joinToString("\n")))
    }

    fun seal(cid: String, mid: String, devices: List<ChatDevice>, text: String, file: ChatFile? = null): String {
        require(devices.all { it.status == "active" } && devices.any { it.user == device.user && it.pin == device.pin })
        require(devices.distinctBy { it.kid }.size == devices.size && !text.startsWith('\u0000'))
        val bytes = (file?.body() ?: text).encodeToByteArray(throwOnInvalidSequence = true)
        require(bytes.size in 1..(if (file == null) 16384 else 384 * 1024)) { "E2EE_TEXT_LIMIT" }
        val header = JSONObject().put("typ", "JIM1").put("alg", "RS256").put("kid", device.kid)
            .put("cid", cid).put("mid", mid).put("uid", device.user).packed()
        val random = SecureRandom()
        val key = ByteArray(32).also(random::nextBytes)
        val iv = ByteArray(12).also(random::nextBytes)
        try {
            val data = crypt(Cipher.ENCRYPT_MODE, key, iv, bytes)
            val recipients = JSONArray()
            for (peer in devices) {
                val wrapped = wrap(Cipher.ENCRYPT_MODE, peer.encrypt, key)
                recipients.put(JSONObject().put("header", JSONObject().put("kid", peer.kid))
                    .put("encrypted_key", wrapped.encoded()))
            }
            val body = JSONObject().put("protected", protectedHeader).put("recipients", recipients)
                .put("iv", iv.encoded()).put("ciphertext", data.copyOfRange(0, data.size - 16).encoded())
                .put("tag", data.copyOfRange(data.size - 16, data.size).encoded()).packed()
            val value = "$header.$body"
            val wire = "JIM1." + value + "." + sign.sign(value)
            require(wire.length <= chatWireLimit) { "E2EE_TEXT_LIMIT" }
            return wire
        } finally {
            key.fill(0)
            bytes.fill(0)
        }
    }

    suspend fun open(cid: String, mid: String, uid: String, wire: String, resolve: suspend (String) -> ChatDevice): OpenedChat {
        require(wire.length <= chatWireLimit)
        val parts = wire.split('.', limit = 5)
        require(parts.size == 4 && parts[0] == "JIM1" && parts[1].length <= 2048)
        val header = parts[1].unpacked()
        val kid = header.getString("kid")
        require(header.length() == 6 && header.opt("alg") == "RS256" && header.opt("typ") == "JIM1")
        require(keyFormat.matches(kid) && header.opt("cid") == cid && header.opt("uid") == uid && header.opt("mid") == mid)
        val signer = resolve(kid)
        require(signer.kid == kid && signer.user == uid)
        signer.verify.verifySignature(parts[1] + "." + parts[2], parts[3])
        val body = parts[2].unpacked()
        require(body.length() == 5 && body.opt("protected") == protectedHeader)
        val recipients = body.getJSONArray("recipients")
        val wrapped = mutableMapOf<String, ByteArray>()
        for (i in 0 until recipients.length()) {
            val item = recipients.getJSONObject(i)
            val target = item.getJSONObject("header").getString("kid")
            require(keyFormat.matches(target) && !wrapped.containsKey(target))
            wrapped[target] = item.getString("encrypted_key").decoded(256)
        }
        require(kid in wrapped && device.kid in wrapped)
        val raw = wrap(Cipher.DECRYPT_MODE, decrypt, wrapped.getValue(device.kid))
        val bytes = try {
            val data = body.getString("ciphertext").decoded()
            require(data.size <= 384 * 1024)
            crypt(Cipher.DECRYPT_MODE, raw, body.getString("iv").decoded(12), data + body.getString("tag").decoded(16))
        } finally {
            raw.fill(0)
        }
        val text = try { bytes.decodeToString(throwOnInvalidSequence = true) } finally { bytes.fill(0) }
        if (text.startsWith(fileMagic)) {
            val value = JSONObject(text.removePrefix(fileMagic))
            val file = ChatFile(value.getString("name"), value.getString("mime"), value.getString("data").decoded(), value.getString("caption"))
            return OpenedChat(listOf(file.name, file.caption).filter { it.isNotBlank() }.joinToString("\n"), file)
        }
        require(!text.startsWith('\u0000') && bytes.size in 1..16384)
        return OpenedChat(text)
    }
}
