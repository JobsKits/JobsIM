// MobileProfileText.kt
// JobsIM
// Created by Jobs on 2026年11月29日，星期日.

package com.jobs.im

internal object MobileProfileText {
    private val keys = "addFriend profileAddress profileSignature profileSignaturePlaceholder locationPermissionRequired locationUnavailable profileLocateAddress myProfileQRCode profileQRContact profileQRScan profileQRCopy profileQRCopied profileQRTimeRemaining profileQRUnavailable profileQRInvalid contactVerificationPhotoLibrary contactVerificationCamera readSharing readSharingDetail".split(' ')
    private val texts = mapOf(
        "zh-Hans" to "添加朋友|我的地址|个性签名|说点什么吧...|请允许 JobsIM 在使用期间访问位置。|暂时无法获取所在城市或区县。|使用当前位置|我的二维码|添加我为联系人|扫描二维码|复制二维码链接|二维码链接已复制|剩余有效时间 %@|二维码暂不可用|二维码无效、已过期或不属于当前服务器|从手机相册选择|相机|已读回执|开启后，对方能看到你是否读过本会话中的消息，包括开启前已读的消息。可随时关闭。",
        "zh-Hant" to "加入朋友|我的地址|個人簽名|說點什麼吧...|請允許 JobsIM 在使用期間取用位置。|暫時無法取得所在城市或區縣。|使用目前位置|我的二維碼|將我加入聯絡人|掃描二維碼|複製二維碼連結|已複製二維碼連結|剩餘有效時間 %@|二維碼暫不可用|二維碼無效、已到期或不屬於目前的伺服器|從手機相簿選擇|相機|已讀回執|開啟後，對方能看到你是否讀過本對話中的訊息，包括開啟前已讀的訊息。可隨時關閉。",
        "bo" to "གྲོགས་པོ་སྣོན།|ངའི་ཁ་བྱང་།|སྒེར་གྱི་མཚན་རྟགས།|གང་ཞིག་བྲིས་དང་...|JobsIM སྤྱོད་སྐབས་ས་གནས་ཀྱི་ཆོག་མཆན་སྤྲོད།|གྲོང་ཁྱེར་རམ་རྫོང་རྙེད་མ་ཐུབ།|ད་ལྟའི་གནས་ས་སྤྱོད།|ངའི་ QR ཨང་།|ང་འབྲེལ་གཏུག་ཏུ་སྣོན།|QR ཨང་བཤེར།|QR སྦྲེལ་ཐག་འདྲ་བཤུས།|QR སྦྲེལ་ཐག་འདྲ་བཤུས་བྱས།|ནུས་ལྡན་ལྷག་མ་ %@|QR ཨང་གནས་སྐབས་སྤྱོད་མི་ཐུབ།|QR ཨང་འདི་མི་འགྲིག|པར་མཛོད་ནས་འདེམས།|པར་ཆས།|ཀློག་ཟིན་པའི་བརྡ།|ཁ་ཕྱེ་ན། ཕ་རོལ་པོས་གླེང་མོལ་འདིར་ཁྱེད་ཀྱིས་ཀློག་ཟིན་པའི་འཕྲིན་ཐུང་མཐོང་ཐུབ། སྔོན་ནས་ཀློག་ཡོད་པའང་ཚུད། ག་དུས་ཡིན་ཀྱང་ཁ་རྒྱག་ཐུབ།",
        "en" to "Add Friend|My address|Signature|Say something...|Allow JobsIM to access your location while using the app.|Your city or county is unavailable.|Use current location|My QR codes|Add me as a contact|Scan QR code|Copy QR link|QR link copied|Expires in %@|QR code temporarily unavailable|QR code is invalid or for another server|Choose from Photos|Camera|Read receipts|Let this person see which messages you have read in this chat, including messages read before you turn sharing on. You can turn it off at any time.",
        "de" to "Freund hinzufügen|Meine Adresse|Signatur|Schreib etwas …|Erlaube JobsIM den Standortzugriff bei Verwendung der App.|Stadt oder Landkreis konnte nicht ermittelt werden.|Aktuellen Standort verwenden|Meine QR-Codes|Mich als Kontakt hinzufügen|QR-Code scannen|QR-Link kopieren|QR-Link kopiert|Noch %@ gültig|QR-Code vorübergehend nicht verfügbar|Ungültiger QR-Code oder fremder Server|Aus der Fotomediathek wählen|Kamera|Lesebestätigungen|Diese Person kann sehen, welche Nachrichten Sie in diesem Chat gelesen haben, auch vor dem Einschalten. Sie können die Freigabe jederzeit beenden.",
        "fr" to "Ajouter un ami|Mon adresse|Signature|Dites quelque chose…|Autorisez JobsIM à accéder à votre position pendant l’utilisation de l’app.|Votre ville ou département est indisponible.|Utiliser la position actuelle|Mes codes QR|M’ajouter aux contacts|Scanner un code QR|Copier le lien QR|Lien QR copié|Expire dans %@|Code QR temporairement indisponible|Code QR invalide ou lié à un autre serveur|Choisir dans la photothèque|Appareil photo|Confirmations de lecture|Autorisez cette personne à voir quels messages vous avez lus dans cette conversation, y compris avant l’activation. Vous pouvez arrêter le partage à tout moment.",
        "es" to "Añadir amigo|Mi dirección|Firma|Di algo…|Permite a JobsIM acceder a tu ubicación mientras usas la app.|No se pudo determinar tu ciudad o municipio.|Usar la ubicación actual|Mis códigos QR|Añadirme a contactos|Escanear código QR|Copiar enlace QR|Enlace QR copiado|Caduca en %@|Código QR no disponible por ahora|Código QR inválido o de otro servidor|Elegir de la fototeca|Cámara|Confirmaciones de lectura|Esta persona podrá ver qué mensajes has leído en este chat, incluidos los que leíste antes de activar el permiso. Puedes desactivarlo en cualquier momento.",
        "ru" to "Добавить друга|Мой адрес|Подпись|Напишите что-нибудь…|Разрешите JobsIM доступ к геопозиции при использовании приложения.|Не удалось определить город или район.|Использовать текущее местоположение|Мои QR-коды|Добавить меня в контакты|Сканировать QR-код|Копировать QR-ссылку|QR-ссылка скопирована|Действует ещё %@|QR-код временно недоступен|Недействительный QR-код или другой сервер|Выбрать из медиатеки|Камера|Отчёты о прочтении|Собеседник сможет увидеть, какие сообщения вы прочитали в этом чате, в том числе до включения этой функции. Её можно отключить в любое время.",
        "ko" to "친구 추가|내 주소|상태 메시지|무언가 적어 보세요...|앱 사용 중 JobsIM의 위치 접근을 허용하세요.|현재 시·군·구를 확인할 수 없습니다.|현재 위치 사용|내 QR 코드|나를 연락처에 추가|QR 코드 스캔|QR 링크 복사|QR 링크를 복사했습니다|남은 유효 시간 %@|QR 코드를 일시적으로 사용할 수 없습니다|잘못되었거나 다른 서버의 QR 코드입니다|사진 보관함에서 선택|카메라|읽음 확인|이 채팅에서 읽은 메시지를 상대방이 볼 수 있습니다. 공유 전에 읽은 메시지도 포함되며 언제든 끌 수 있습니다.",
        "ja" to "友達を追加|自分の住所|ひとこと|何か書いてみましょう...|アプリの使用中に JobsIM の位置情報へのアクセスを許可してください。|現在地の市区町村を取得できません。|現在地を使う|自分のQRコード|連絡先に追加する|QRコードを読み取る|QRリンクをコピー|QRリンクをコピーしました|有効期限まで %@|現在QRコードを使用できません|無効または別のサーバーのQRコードです|写真ライブラリから選択|カメラ|既読通知|このチャットで読んだメッセージが相手に伝わります。有効にする前に読んだメッセージも含まれます。いつでも無効にできます。",
    ).mapValues { it.value.split('|') }

    private val accountKeys = "switchAccount loginOtherAccount returnToApp currentAccount confirmLogout confirmRemoveAccount savedAccountUnavailable accountAlreadyActive".split(' ')
    private val accountTexts = mapOf(
        "zh-Hans" to "切换账号|登录其他账号|返回应用|当前账号|确定退出当前账号吗？|是否删除 %@？|此账号的会话不可用，请通过「登录其他账号」重新登录。|此账号已登录。",
        "zh-Hant" to "切換帳號|登入其他帳號|返回應用程式|目前帳號|確定登出目前帳號嗎？|是否移除 %@？|此帳號的工作階段無法使用，請透過「登入其他帳號」重新登入。|此帳號已登入。",
        "bo" to "རྩིས་ཁྲ་བརྗེ།|རྩིས་ཁྲ་གཞན་ལ་ནང་འཇུག|མཉེན་ཆས་སུ་ཕྱིར་ལོག|ད་ལྟའི་རྩིས་ཁྲ།|ད་ལྟའི་རྩིས་ཁྲ་ནས་ཕྱིར་ཐོན་ནམ།|%@ སུབ་བམ།|རྩིས་ཁྲ་འདི་སྤྱོད་མི་ཐུབ། བསྐྱར་དུ་ནང་འཇུག་བྱོས།|རྩིས་ཁྲ་འདི་ནང་དུ་འཛུལ་ཟིན།",
        "en" to "Switch account|Sign in to another account|Back to app|Current account|Sign out of the current account?|Remove %@?|This session is unavailable. Sign in again using ‘Sign in to another account’.|You are already signed in to this account.",
        "de" to "Konto wechseln|Bei einem anderen Konto anmelden|Zurück zur App|Aktuelles Konto|Vom aktuellen Konto abmelden?|%@ entfernen?|Diese Sitzung ist nicht verfügbar. Melden Sie sich über „Bei einem anderen Konto anmelden“ erneut an.|Sie sind bereits bei diesem Konto angemeldet.",
        "fr" to "Changer de compte|Se connecter à un autre compte|Retour à l’application|Compte actuel|Se déconnecter du compte actuel ?|Retirer %@ ?|Cette session est indisponible. Reconnectez-vous via « Se connecter à un autre compte ».|Vous êtes déjà connecté à ce compte.",
        "es" to "Cambiar de cuenta|Iniciar sesión con otra cuenta|Volver a la aplicación|Cuenta actual|¿Cerrar sesión en la cuenta actual?|¿Quitar a %@?|Esta sesión no está disponible. Usa «Iniciar sesión con otra cuenta» para volver a entrar.|Ya has iniciado sesión en esta cuenta.",
        "ru" to "Сменить аккаунт|Войти в другой аккаунт|Вернуться в приложение|Текущий аккаунт|Выйти из текущего аккаунта?|Удалить %@?|Этот сеанс недоступен. Войдите заново через «Войти в другой аккаунт».|Вы уже вошли в этот аккаунт.",
        "ko" to "계정 전환|다른 계정으로 로그인|앱으로 돌아가기|현재 계정|현재 계정에서 로그아웃할까요?|%@ 계정을 제거할까요?|이 세션을 사용할 수 없습니다. ‘다른 계정으로 로그인’에서 다시 로그인하세요.|이미 이 계정에 로그인했습니다.",
        "ja" to "アカウントを切り替える|別のアカウントにログイン|アプリに戻る|現在のアカウント|現在のアカウントからログアウトしますか？|%@ を削除しますか？|このセッションは利用できません。「別のアカウントにログイン」から再度ログインしてください。|このアカウントには既にログインしています。",
    ).mapValues { it.value.split('|') }

    fun text(language: String, key: String): String {
        val accountIndex = accountKeys.indexOf(key)
        if (accountIndex >= 0) return accountTexts.getOrDefault(language, accountTexts.getValue("en"))[accountIndex]
        return texts.getOrDefault(language, texts.getValue("en"))[keys.indexOf(key)]
    }
}
