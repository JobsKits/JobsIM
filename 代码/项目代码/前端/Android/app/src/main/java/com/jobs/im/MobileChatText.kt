// MobileChatText.kt
// JobsIM
// Created by Jobs on 2026年11月29日，星期日.

package com.jobs.im

internal object MobileChatText {
    private val keys = "emoji allEmoji recentEmoji read unread recallVoice recallMessage remaining done".split(' ')
    private val texts = mapOf(
        "zh-Hans" to "表情|所有表情|最近使用|已读|未读|是否撤回此条语音？|是否撤回此条消息？|剩余撤回时间|完成",
        "zh-Hant" to "表情|所有表情|最近使用|已讀|未讀|是否收回這則語音？|是否收回這則訊息？|剩餘收回時間|完成",
        "en" to "Emoji|All emoji|Recently used|Read|Unread|Retract this voice message?|Retract this message?|Time left to retract|Done",
        "fr" to "Émojis|Tous les émojis|Utilisés récemment|Lu|Non lu|Retirer ce message vocal ?|Retirer ce message ?|Temps restant pour le retrait|Terminé",
        "es" to "Emojis|Todos los emojis|Usados recientemente|Leído|No leído|¿Retirar este mensaje de voz?|¿Retirar este mensaje?|Tiempo restante para retirar|Listo",
        "de" to "Emojis|Alle Emojis|Kürzlich verwendet|Gelesen|Ungelesen|Diese Sprachnachricht zurückziehen?|Diese Nachricht zurückziehen?|Verbleibende Zeit zum Zurückziehen|Fertig",
        "ru" to "Эмодзи|Все эмодзи|Недавние|Прочитано|Не прочитано|Отозвать это голосовое сообщение?|Отозвать это сообщение?|Осталось времени на отзыв|Готово",
        "ja" to "絵文字|すべての絵文字|最近使った項目|既読|未読|この音声メッセージを取り消しますか？|このメッセージを取り消しますか？|取り消し可能な残り時間|完了",
        "ko" to "이모지|모든 이모지|최근 사용|읽음|읽지 않음|이 음성 메시지를 회수할까요?|이 메시지를 회수할까요?|회수 가능 시간|완료",
        "bo" to "མཚོན་རྟགས།|མཚོན་རྟགས་ཚང་མ།|ཉེ་ཆར་སྤྱད་པ།|བཀླགས་ཟིན།|བཀླགས་མེད།|སྐད་འཕྲིན་འདི་ཕྱིར་འཐེན་ནམ།|འཕྲིན་འདི་ཕྱིར་འཐེན་ནམ།|ཕྱིར་འཐེན་དུས་ཚོད་ལྷག་མ།|ཚར་སོང་།",
    ).mapValues { it.value.split('|') }

    fun text(language: String, key: String): String =
        texts.getOrDefault(language, texts.getValue("en"))[keys.indexOf(key)]
}
