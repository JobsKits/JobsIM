package com.jobs.im

internal object PresenceText {
    private val labels = mapOf(
        "zh-Hans" to ("在线" to "离线"),
        "zh-Hant" to ("在線" to "離線"),
        "bo" to ("དྲ་ཐོག" to "དྲ་ཕྱི།"),
        "en" to ("Online" to "Offline"),
        "de" to ("Online" to "Offline"),
        "fr" to ("En ligne" to "Hors ligne"),
        "es" to ("En línea" to "Sin conexión"),
        "ja" to ("オンライン" to "オフライン"),
        "ko" to ("온라인" to "오프라인"),
        "ru" to ("В сети" to "Не в сети"),
    )

    fun text(language: String, online: Boolean): String {
        val pair = labels[language] ?: labels.getValue("en")
        return if (online) pair.first else pair.second
    }
}
