// MobileChatText.kt
// JobsIM
// Created by Jobs on 2026年11月29日，星期日.

package com.jobs.im

internal object MobileChatText {
    private val keys = "emoji allEmoji recentEmoji read unread recallVoice recallMessage remaining done allRead newFriends cancelUpload continueUpload stopUpload avatarVideoLimit avatarFormat shareLocation resendMessage albumVideo pauseUpload uploadInterrupted starredFriends starContact unstarContact".split(' ')
    private val texts = mapOf(
        "zh-Hans" to "表情|所有表情|最近使用|已读|未读|是否撤回此条语音？|是否撤回此条消息？|剩余撤回时间|完成|全部已读|新的朋友|是否取消上传？|继续上传|取消上传|视频头像最长 60 秒，宽和高均不能超过 720 像素。|请选择 JPEG、PNG、GIF 图片或 MP4 视频。|位置|重新发送|相册视频|暂停上传|上传中断|星标朋友|设为星标朋友|取消星标",
        "zh-Hant" to "表情|所有表情|最近使用|已讀|未讀|是否收回這則語音？|是否收回這則訊息？|剩餘收回時間|完成|全部已讀|新的朋友|是否取消上傳？|繼續上傳|取消上傳|影片頭像最長 60 秒，寬高均不得超過 720 像素。|請選擇 JPEG、PNG、GIF 圖片或 MP4 影片。|位置|重新傳送|相簿影片|暫停上傳|上傳中斷|星標朋友|設為星標朋友|取消星標",
        "en" to "Emoji|All emoji|Recently used|Read|Unread|Retract this voice message?|Retract this message?|Time left to retract|Done|Mark all as read|New friends|Cancel this upload?|Continue uploading|Cancel upload|Choose a video up to 60 seconds and 720 × 720 pixels.|Choose a JPEG, PNG, GIF or MP4 avatar.|Location|Resend|Album video|Pause upload|Upload interrupted|Starred friends|Star contact|Remove star",
        "fr" to "Émojis|Tous les émojis|Utilisés récemment|Lu|Non lu|Retirer ce message vocal ?|Retirer ce message ?|Temps restant pour le retrait|Terminé|Tout marquer comme lu|Nouveaux amis|Annuler cet envoi ?|Continuer l’envoi|Annuler l’envoi|Choisissez une vidéo de 60 secondes et 720 × 720 pixels maximum.|Choisissez un avatar JPEG, PNG, GIF ou MP4.|Position|Renvoyer|Vidéo de la galerie|Mettre l’envoi en pause|Envoi interrompu|Amis favoris|Ajouter aux favoris|Retirer des favoris",
        "es" to "Emojis|Todos los emojis|Usados recientemente|Leído|No leído|¿Retirar este mensaje de voz?|¿Retirar este mensaje?|Tiempo restante para retirar|Listo|Marcar todo como leído|Nuevos amigos|¿Cancelar la subida?|Continuar subiendo|Cancelar subida|Elige un vídeo de hasta 60 segundos y 720 × 720 píxeles.|Elige un avatar JPEG, PNG, GIF o MP4.|Ubicación|Reenviar|Vídeo de la galería|Pausar la subida|Subida interrumpida|Amigos favoritos|Marcar como favorito|Quitar de favoritos",
        "de" to "Emojis|Alle Emojis|Kürzlich verwendet|Gelesen|Ungelesen|Diese Sprachnachricht zurückziehen?|Diese Nachricht zurückziehen?|Verbleibende Zeit zum Zurückziehen|Fertig|Alle als gelesen markieren|Neue Freunde|Upload abbrechen?|Weiter hochladen|Upload abbrechen|Wähle ein Video mit höchstens 60 Sekunden und 720 × 720 Pixeln.|Wähle einen Avatar im Format JPEG, PNG, GIF oder MP4.|Standort|Erneut senden|Video aus der Galerie|Upload pausieren|Upload unterbrochen|Favorisierte Kontakte|Als Favorit markieren|Favorit entfernen",
        "ru" to "Эмодзи|Все эмодзи|Недавние|Прочитано|Не прочитано|Отозвать это голосовое сообщение?|Отозвать это сообщение?|Осталось времени на отзыв|Готово|Отметить всё прочитанным|Новые друзья|Отменить загрузку?|Продолжить загрузку|Отменить загрузку|Выберите видео до 60 секунд и 720 × 720 пикселей.|Выберите аватар JPEG, PNG, GIF или MP4.|Местоположение|Отправить снова|Видео из галереи|Приостановить загрузку|Загрузка прервана|Избранные друзья|Добавить в избранное|Убрать из избранного",
        "ja" to "絵文字|すべての絵文字|最近使った項目|既読|未読|この音声メッセージを取り消しますか？|このメッセージを取り消しますか？|取り消し可能な残り時間|完了|すべて既読にする|新しい友だち|アップロードを中止しますか？|アップロードを続ける|アップロードを中止|60 秒以内、縦横 720 ピクセル以内の動画を選択してください。|JPEG、PNG、GIF または MP4 を選択してください。|位置情報|再送信|アルバムの動画|アップロードを一時停止|アップロード中断|お気に入りの友だち|お気に入りに追加|お気に入りから外す",
        "ko" to "이모지|모든 이모지|최근 사용|읽음|읽지 않음|이 음성 메시지를 회수할까요?|이 메시지를 회수할까요?|회수 가능 시간|완료|모두 읽음으로 표시|새 친구|업로드를 취소할까요?|업로드 계속|업로드 취소|60초 이하, 가로와 세로 720픽셀 이하의 동영상을 선택하세요.|JPEG, PNG, GIF 또는 MP4를 선택하세요.|위치|다시 보내기|앨범 동영상|업로드 일시 정지|업로드가 중단됨|즐겨찾는 친구|즐겨찾기에 추가|즐겨찾기 해제",
        "bo" to "མཚོན་རྟགས།|མཚོན་རྟགས་ཚང་མ།|ཉེ་ཆར་སྤྱད་པ།|བཀླགས་ཟིན།|བཀླགས་མེད།|སྐད་འཕྲིན་འདི་ཕྱིར་འཐེན་ནམ།|འཕྲིན་འདི་ཕྱིར་འཐེན་ནམ།|ཕྱིར་འཐེན་དུས་ཚོད་ལྷག་མ།|ཚར་སོང་།|ཚང་མ་བཀླགས་ཟིན།|གྲོགས་པོ་གསར་པ།|ཡར་སྐུར་མཚམས་འཇོག་གམ།|ཡར་སྐུར་མུ་མཐུད།|ཡར་སྐུར་མཚམས་འཇོག|སྐར་ཆ་ 60 དང་པར་རྒྱུ་ 720 × 720 ལས་མི་བརྒལ་བའི་བརྙན་ཐུང་འདེམས།|JPEG, PNG, GIF ཡང་ན་ MP4 འདེམས།|གནས་ཡུལ།|ཡང་བསྐྱར་གཏོང་།|པར་དེབ་བརྙན་ཐུང་།|ཡར་སྐུད་གནས་སྐབས་མཚམས་འཇོག|ཡར་སྐུད་མཚམས་ཆད།|སྐར་རྟགས་ཅན་གྱི་གྲོགས་པོ།|སྐར་རྟགས་རྒྱག|སྐར་རྟགས་འདོར།",
    ).mapValues { it.value.split('|') }

    fun text(language: String, key: String): String =
        texts.getOrDefault(language, texts.getValue("en"))[keys.indexOf(key)]
}
