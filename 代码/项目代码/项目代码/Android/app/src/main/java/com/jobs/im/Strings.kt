package com.jobs.im

object Strings {
    val languages =
        linkedMapOf(
            "zh-Hans" to "简体中文",
            "zh-Hant" to "繁體中文",
            "bo" to "བོད་ཡིག",
            "en" to "English",
            "ja" to "日本語",
            "fr" to "Français",
            "es" to "Español",
            "de" to "Deutsch",
            "ru" to "Русский",
            "ko" to "한국어",
        )
    private val keys =
        "chats|contacts|settings|connect|login|register|recover|username|password|code|continue|offline|refresh|search|empty|emptyHelp|send|message|back|newChat|group|title|members|create|reply|edit|retract|react|pin|favorite|retry|cancel|save|language|theme|system|light|dark|font|small|normal|large|logout|server|expected|verified|attachment|retracted|pending|codes|clear|trust|ca|fingerprint|trustHelp|close|add|newPassword|connectionHelp|welcome|private|status|copied|forward|clearServerAddress|importDeploymentAddress|deploymentAddressImportFailed"
            .split('|')
    private val translations =
        mapOf(
                "zh-Hans" to
                    "消息|联系人|设置|连接服务器|登录|注册|恢复账号|用户名|密码|恢复码|继续|离线，正式待发已保留|重新加载|搜索|这里还没有内容|重新加载，或开始新的会话|发送|输入消息|返回|发起聊天|群聊|名称|成员 ID，以逗号分隔|创建|回复|编辑|撤回|回应|置顶|收藏|重试|取消|保存|语言|主题|跟随系统|白天|黑夜|字号|小|标准|大|退出登录|服务地址|部署实例 ID|已核对实例|附件|消息已撤回|待确认|生成恢复码|清空|核对并信任|导入本地 CA|证书指纹|请与可信部署终端核对指纹；仅信任此实例|关闭|添加好友|新密码|先核对服务器身份，再输入账号密码|让对话自然发生|自己的服务器，自己的联系|连接状态|已复制|转发|清除|导入部署地址|无法导入地址。请选择含有效 HTTPS 地址的 connection.json。",
                "zh-Hant" to
                    "訊息|聯絡人|設定|連接伺服器|登入|註冊|恢復帳號|使用者名稱|密碼|恢復碼|繼續|離線，正式待發已保留|重新載入|搜尋|這裡還沒有內容|重新載入，或開始新的會話|傳送|輸入訊息|返回|發起聊天|群組|名稱|成員 ID，以逗號分隔|建立|回覆|編輯|收回|回應|置頂|收藏|重試|取消|儲存|語言|主題|跟隨系統|日間|夜間|字級|小|標準|大|登出|服務位址|部署實例 ID|已核對實例|附件|訊息已收回|待確認|產生恢復碼|清空|核對並信任|匯入本機 CA|憑證指紋|請與可信部署終端核對指紋；僅信任此實例|關閉|新增好友|新密碼|先核對伺服器身分，再輸入帳號密碼|讓對話自然發生|自己的伺服器，自己的聯絡|連線狀態|已複製|轉寄|清除|匯入部署位址|無法匯入位址。請選擇含有效 HTTPS 位址的 connection.json。",
                "en" to
                    "Chats|Contacts|Settings|Connect server|Sign in|Create account|Recover account|Username|Password|Recovery code|Continue|Offline. Your live outbox is preserved|Reload|Search|Nothing here yet|Reload or start a conversation|Send|Write a message|Back|New chat|Group|Name|Member IDs, comma separated|Create|Reply|Edit|Retract|React|Pin|Save|Retry|Cancel|Save|Language|Theme|System|Light|Dark|Text size|Small|Standard|Large|Sign out|Server address|Deployment ID|Verified instance|Attachment|Message retracted|Unconfirmed|Generate recovery codes|Clear|Verify and trust|Import local CA|Certificate fingerprint|Compare with your trusted deployment terminal; trust applies only to this instance|Close|Add contact|New password|Verify the server before entering your credentials|Room for conversation|Your server. Your connections.|Connection status|Copied|Forward|Clear|Import deployment address|Could not import the address. Choose a connection.json with a valid HTTPS address.",
                "ja" to
                    "チャット|連絡先|設定|サーバー接続|ログイン|アカウント作成|アカウント復旧|ユーザー名|パスワード|復旧コード|続行|オフライン。送信待ちは保持されます|再読込|検索|まだありません|再読込または会話を開始|送信|メッセージを入力|戻る|新しい会話|グループ|名前|メンバーIDをカンマで区切る|作成|返信|編集|撤回|反応|固定|保存|再試行|キャンセル|保存|言語|テーマ|システム|ライト|ダーク|文字サイズ|小|標準|大|ログアウト|サーバーURL|配置ID|確認済みサーバー|添付|撤回されたメッセージ|未確認|復旧コード生成|クリア|確認して信頼|ローカルCAを取込|証明書の指紋|信頼できる配置端末と指紋を比較。このサーバーだけに適用|閉じる|連絡先を追加|新パスワード|認証情報の入力前にサーバーを確認|会話が生まれる場所|自分のサーバー、自分のつながり|接続状態|コピー済み|転送|クリア|デプロイ先アドレスを読み込む|アドレスを読み込めません。有効な HTTPS アドレスを含む connection.json を選択してください。",
                "fr" to
                    "Discussions|Contacts|Réglages|Connecter un serveur|Connexion|Créer un compte|Récupérer le compte|Identifiant|Mot de passe|Code de récupération|Continuer|Hors ligne. La file réelle est conservée|Actualiser|Rechercher|Aucun contenu|Actualisez ou démarrez une discussion|Envoyer|Écrire un message|Retour|Nouvelle discussion|Groupe|Nom|Identifiants séparés par des virgules|Créer|Répondre|Modifier|Retirer|Réagir|Épingler|Enregistrer|Réessayer|Annuler|Enregistrer|Langue|Thème|Système|Clair|Sombre|Taille du texte|Petite|Normale|Grande|Déconnexion|Adresse du serveur|ID du déploiement|Instance vérifiée|Pièce jointe|Message retiré|Non confirmé|Créer les codes de récupération|Effacer|Vérifier et approuver|Importer une AC locale|Empreinte du certificat|Comparez avec le terminal de déploiement fiable ; confiance limitée à cette instance|Fermer|Ajouter un contact|Nouveau mot de passe|Vérifiez le serveur avant de saisir vos identifiants|Place à la conversation|Votre serveur. Vos liens.|État de connexion|Copié|Transférer|Effacer|Importer l’adresse de déploiement|Impossible d’importer l’adresse. Choisissez un fichier connection.json contenant une adresse HTTPS valide.",
                "es" to
                    "Chats|Contactos|Ajustes|Conectar servidor|Iniciar sesión|Crear cuenta|Recuperar cuenta|Usuario|Contraseña|Código de recuperación|Continuar|Sin conexión. La cola real se conserva|Actualizar|Buscar|Sin contenido|Actualiza o inicia una conversación|Enviar|Escribe un mensaje|Volver|Nuevo chat|Grupo|Nombre|IDs separados por comas|Crear|Responder|Editar|Retirar|Reaccionar|Fijar|Guardar|Reintentar|Cancelar|Guardar|Idioma|Tema|Sistema|Claro|Oscuro|Tamaño de texto|Pequeño|Normal|Grande|Cerrar sesión|Dirección del servidor|ID de despliegue|Instancia verificada|Adjunto|Mensaje retirado|Sin confirmar|Generar códigos de recuperación|Borrar|Verificar y confiar|Importar CA local|Huella del certificado|Compara con el terminal fiable; confianza solo para esta instancia|Cerrar|Añadir contacto|Nueva contraseña|Verifica el servidor antes de introducir credenciales|Un lugar para conversar|Tu servidor. Tus conexiones.|Estado de conexión|Copiado|Reenviar|Borrar|Importar dirección de despliegue|No se pudo importar la dirección. Elige un archivo connection.json con una dirección HTTPS válida.",
                "de" to
                    "Chats|Kontakte|Einstellungen|Server verbinden|Anmelden|Konto erstellen|Konto wiederherstellen|Benutzername|Passwort|Wiederherstellungscode|Weiter|Offline. Der echte Postausgang bleibt erhalten|Neu laden|Suchen|Noch keine Inhalte|Neu laden oder Gespräch beginnen|Senden|Nachricht schreiben|Zurück|Neuer Chat|Gruppe|Name|Mitglieds-IDs durch Kommas trennen|Erstellen|Antworten|Bearbeiten|Zurückziehen|Reagieren|Anheften|Speichern|Wiederholen|Abbrechen|Speichern|Sprache|Design|System|Hell|Dunkel|Textgröße|Klein|Standard|Groß|Abmelden|Serveradresse|Bereitstellungs-ID|Geprüfte Instanz|Anhang|Nachricht zurückgezogen|Unbestätigt|Wiederherstellungscodes erzeugen|Leeren|Prüfen und vertrauen|Lokale CA importieren|Zertifikatsfingerabdruck|Mit dem vertrauenswürdigen Bereitstellungsterminal vergleichen; nur für diese Instanz|Schließen|Kontakt hinzufügen|Neues Passwort|Server vor der Eingabe der Zugangsdaten prüfen|Raum für Gespräche|Ihr Server. Ihre Kontakte.|Verbindungsstatus|Kopiert|Weiterleiten|Leeren|Bereitstellungsadresse importieren|Die Adresse konnte nicht importiert werden. Wähle eine connection.json mit gültiger HTTPS-Adresse.",
                "ru" to
                    "Чаты|Контакты|Настройки|Подключить сервер|Войти|Создать аккаунт|Восстановить аккаунт|Имя пользователя|Пароль|Код восстановления|Продолжить|Нет сети. Реальная очередь сохранена|Обновить|Поиск|Пока пусто|Обновите или начните разговор|Отправить|Написать сообщение|Назад|Новый чат|Группа|Название|ID участников через запятую|Создать|Ответить|Изменить|Отозвать|Реакция|Закрепить|Сохранить|Повторить|Отмена|Сохранить|Язык|Тема|Системная|Светлая|Тёмная|Размер текста|Малый|Обычный|Большой|Выйти|Адрес сервера|ID развёртывания|Проверенный экземпляр|Вложение|Сообщение отозвано|Не подтверждено|Создать коды восстановления|Очистить|Проверить и доверять|Импорт локального CA|Отпечаток сертификата|Сверьте с доверенным терминалом; доверие только этому экземпляру|Закрыть|Добавить контакт|Новый пароль|Проверьте сервер до ввода учётных данных|Место для разговора|Ваш сервер. Ваши контакты.|Состояние подключения|Скопировано|Переслать|Очистить|Импортировать адрес развёртывания|Не удалось импортировать адрес. Выберите connection.json с допустимым адресом HTTPS.",
                "ko" to
                    "채팅|연락처|설정|서버 연결|로그인|계정 만들기|계정 복구|사용자 이름|비밀번호|복구 코드|계속|오프라인. 실제 전송 대기열은 보존됩니다|새로고침|검색|아직 내용이 없습니다|새로고침하거나 대화를 시작하세요|보내기|메시지 입력|뒤로|새 채팅|그룹|이름|쉼표로 구분한 구성원 ID|만들기|답장|편집|회수|반응|고정|저장|재시도|취소|저장|언어|테마|시스템|밝게|어둡게|글자 크기|작게|표준|크게|로그아웃|서버 주소|배포 ID|확인된 인스턴스|첨부|회수된 메시지|미확인|복구 코드 생성|지우기|확인 후 신뢰|로컬 CA 가져오기|인증서 지문|신뢰할 수 있는 배포 터미널과 비교하세요. 이 인스턴스에만 적용됩니다|닫기|연락처 추가|새 비밀번호|자격 증명을 입력하기 전에 서버를 확인하세요|대화를 위한 공간|내 서버. 내 연결.|연결 상태|복사됨|전달|지우기|배포 주소 가져오기|주소를 가져올 수 없습니다. 유효한 HTTPS 주소가 포함된 connection.json을 선택하세요.",
                "bo" to
                    "ཁ་བརྡ།|འབྲེལ་མི།|སྒྲིག་འགོད།|ཞབས་ཞུ་སྦྲེལ།|ནང་འཇུག|ཐོ་འགོད།|རྩིས་ཁྲ་སླར་གསོ།|སྤྱོད་མིའི་མིང་།|གསང་ཨང་།|སླར་གསོའི་ཨང་།|མུ་མཐུད།|དྲ་མེད། སྐུར་རྒྱུ་ཉར་ཡོད།|ཡང་བསྐྱར་འཇུག|འཚོལ།|ད་དུང་མེད།|ཡང་བསྐྱར་འཇུག་ཡང་ན་ཁ་བརྡ་གསར་པ།|སྐུར།|འཕྲིན་ཡིག་འབྲི།|ཕྱིར་ལོག|ཁ་བརྡ་གསར་པ།|ཚོགས་པ།|མིང་།|ཚོགས་མིའི་ID|གསར་བཟོ།|ལན།|བཟོ་བཅོས།|ཕྱིར་འཐེན།|ལན་སྤྲོད།|རྩེར་འཇོག|ཉར།|ཡང་བསྐྱར།|མེད་པར་བཟོ།|ཉར།|སྐད་ཡིག|བརྗོད་གཞི།|མ་ལག་བསྟུན།|ཉིན།|མཚན།|ཡིག་གཟུགས་ཆེ་ཆུང་།|ཆུང་།|ཚད་ལྡན།|ཆེ།|ཕྱིར་ཐོན།|ཞབས་ཞུའི་དྲ་གནས།|བཀོད་སྒྲིག་ID|བདེན་དཔང་ཟིན།|ཟུར་སྣོན།|འཕྲིན་ཕྱིར་འཐེན་ཟིན།|ངེས་མེད།|སླར་གསོའི་ཨང་གསར་བཟོ།|གཙང་སེལ།|བདེན་དཔང་དང་ཡིད་ཆེས།|རང་སའི་CA་ནང་འདྲེན།|དཔང་ཡིག་མཛུབ་རྟགས།|ཡིད་ཆེས་བཀོད་སྒྲིག་འཕྲུལ་ཆས་དང་བསྡུར།|ཁ་རྒྱག|འབྲེལ་མི་སྣོན།|གསང་ཨང་གསར་པ།|ཞབས་ཞུ་བདེན་དཔང་བྱས་ནས་གསང་ཨང་འཇུག|ཁ་བརྡའི་གནས།|རང་གི་ཞབས་ཞུ། རང་གི་འབྲེལ་མི།|སྦྲེལ་མཐུད་གནས་ཚུལ།|འདྲ་བཤུས་ཟིན།|བརྒྱུད་སྐུར།|གཙང་སེལ།|བཀོད་སྒྲིག་དྲ་གནས་ནང་འདྲེན།|དྲ་གནས་ནང་འདྲེན་མ་ཐུབ། HTTPS དྲ་གནས་ཡོད་པའི་ connection.json འདེམས།",
            )
            .mapValues { it.value.split('|') }

    private val mediaKeys = listOf(
        "contactVerificationText", "contactAddMedia", "contactAlbum", "contactCamera", "contactPhoto",
        "contactVideo", "contactDragDelete", "videoCallTitle", "videoCallUnavailable",
    )
    private val media = mapOf(
        "zh-Hans" to "好友申请留言|添加图片或视频|相册|相机|照片|视频|拖动到此处进行删除|视频通话|请检查设备的 WebView 和实例的 HTTPS 证书。",
        "zh-Hant" to "好友申請留言|新增圖片或影片|相簿|相機|照片|影片|拖曳至此處移除|視訊通話|請檢查裝置的 WebView 和執行個體的 HTTPS 憑證。",
        "bo" to "གྲོགས་པོའི་རེ་ཞུའི་འཕྲིན།|པར་རམ་བརྙན་ཐུང་སྣོན།|པར་དེབ།|པར་ཆས།|པར།|བརྙན་ཐུང་།|འདིར་འདྲུད་ནས་སུབ།|བརྙན་ལམ་ཁ་པར།|སྒྲིག་ཆས་ཀྱི་ WebView དང་ཞབས་ཞུ་ཆས་ཀྱི་ HTTPS ལག་ཁྱེར་ལ་ཞིབ་བཤེར་བྱོས།",
        "en" to "Friend request message|Add photo or video|Photo library|Camera|Photo|Video|Drag here to remove|Video call|Check the device WebView and the server HTTPS certificate.",
        "ja" to "友だち申請メッセージ|写真や動画を追加|写真ライブラリ|カメラ|写真|動画|ここにドラッグして削除|ビデオ通話|端末の WebView とサーバーの HTTPS 証明書を確認してください。",
        "fr" to "Message de demande d’amitié|Ajouter une photo ou une vidéo|Photothèque|Appareil photo|Photo|Vidéo|Déposer ici pour supprimer|Appel vidéo|Vérifiez la WebView de l’appareil et le certificat HTTPS du serveur.",
        "es" to "Mensaje de solicitud de amistad|Añadir foto o vídeo|Galería|Cámara|Foto|Vídeo|Arrastra aquí para eliminar|Videollamada|Revisa el WebView del dispositivo y el certificado HTTPS del servidor.",
        "de" to "Nachricht zur Freundschaftsanfrage|Foto oder Video hinzufügen|Fotomediathek|Kamera|Foto|Video|Zum Entfernen hierher ziehen|Videoanruf|Prüfe die WebView des Geräts und das HTTPS-Zertifikat des Servers.",
        "ru" to "Сообщение к заявке в друзья|Добавить фото или видео|Галерея|Камера|Фото|Видео|Перетащите сюда для удаления|Видеозвонок|Проверьте WebView устройства и HTTPS-сертификат сервера.",
        "ko" to "친구 요청 메시지|사진 또는 동영상 추가|사진 보관함|카메라|사진|동영상|여기로 드래그하여 삭제|영상 통화|기기의 WebView와 서버의 HTTPS 인증서를 확인하세요.",
    ).mapValues { it.value.split('|') }

    private val contactRequestKeys = "contactQueuedDraft|contactRetryQueued|contactRecipientPending|contactAlreadyFriends|contactRateLimit|contactRequestConflict|contactRequestNetwork".split('|')
    private val contactRequests = mapOf(
        "zh-Hans" to "上一条申请的结果尚未确认。请先重试原申请。|重试原申请|对方还有一条待处理的好友申请。请等待对方处理。|双方已经是好友。|申请过于频繁。请稍后再试。|申请内容与原请求冲突。请核对后重新提交。|无法确认好友申请结果。请检查网络连接。",
        "zh-Hant" to "上一筆申請的結果尚未確認。請先重試原申請。|重試原申請|對方還有一筆待處理的好友申請。請等候對方處理。|雙方已經是好友。|申請過於頻繁。請稍後再試。|申請內容與原請求衝突。請核對後重新送出。|無法確認好友申請結果。請檢查網路連線。",
        "bo" to "སྔོན་མའི་རེ་ཞུའི་འབྲས་བུ་ད་དུང་གཏན་འཁེལ་མེད། སྔོན་མའི་རེ་ཞུ་བསྐྱར་ཚོད་ལྟ་བྱོས།|སྔོན་མའི་རེ་ཞུ་བསྐྱར་ཚོད་ལྟ་བྱོས།|གྲོགས་པོའི་རེ་ཞུ་ཞིག་སྒུག་བཞིན་ཡོད།|ཁྱེད་རང་ཚོ་གྲོགས་པོ་ཡིན།|རེ་ཞུ་མང་པོ་བཏང་འདུག ཕྱིས་སུ་ཚོད་ལྟ་བྱོས།|རེ་ཞུའི་ནང་དོན་མི་མཐུན། བཤེར་ནས་བསྐྱར་དུ་གཏོང་།|རེ་ཞུའི་འབྲས་བུ་གཏན་འཁེལ་བྱེད་མ་ཐུབ། དྲ་སྦྲེལ་བཤེར་རོགས།",
        "en" to "The previous request’s outcome is unconfirmed. Retry the original request first.|Retry original request|A friend request is already waiting for the recipient to respond.|You are already friends.|Too many friend requests. Try again shortly.|The request differs from the original. Review it and submit again.|The friend request outcome could not be confirmed. Check your connection.",
        "de" to "Das Ergebnis der vorherigen Anfrage ist unbestätigt. Wiederholen Sie zuerst die ursprüngliche Anfrage.|Ursprüngliche Anfrage wiederholen|Eine Freundschaftsanfrage wartet bereits auf die Antwort des Empfängers.|Sie sind bereits befreundet.|Zu viele Freundschaftsanfragen. Versuchen Sie es später erneut.|Die Anfrage weicht vom Original ab. Prüfen Sie sie und senden Sie sie erneut.|Das Ergebnis konnte nicht bestätigt werden. Prüfen Sie Ihre Verbindung.",
        "fr" to "Le résultat de la demande précédente reste à confirmer. Réessayez d’abord la demande d’origine.|Réessayer la demande d’origine|Une demande d’ami attend déjà la réponse du destinataire.|Vous êtes déjà amis.|Trop de demandes d’ami. Réessayez dans un instant.|La demande diffère de l’originale. Vérifiez-la et renvoyez-la.|Impossible de confirmer le résultat. Vérifiez votre connexion.",
        "es" to "El resultado de la solicitud anterior está sin confirmar. Reintenta primero la solicitud original.|Reintentar solicitud original|Ya hay una solicitud de amistad esperando respuesta.|Ya sois amigos.|Demasiadas solicitudes de amistad. Inténtalo en unos instantes.|La solicitud difiere de la original. Revísala y vuelve a enviarla.|No se pudo confirmar el resultado. Comprueba la conexión.",
        "ru" to "Результат предыдущей заявки ещё не подтверждён. Сначала повторите исходную заявку.|Повторить исходную заявку|Получатель ещё не ответил на предыдущую заявку в друзья.|Вы уже друзья.|Слишком много заявок. Повторите попытку позже.|Заявка отличается от исходной. Проверьте её и отправьте снова.|Не удалось подтвердить результат. Проверьте подключение.",
        "ko" to "이전 요청의 결과가 아직 확인되지 않았습니다. 먼저 원래 요청을 다시 시도하세요.|원래 요청 다시 시도|이미 상대방의 응답을 기다리는 친구 요청이 있습니다.|이미 친구입니다.|친구 요청이 너무 많습니다. 잠시 후 다시 시도하세요.|요청 내용이 원래 요청과 다릅니다. 확인 후 다시 제출하세요.|결과를 확인하지 못했습니다. 네트워크 연결을 확인하세요.",
        "ja" to "前回の申請結果が未確認です。先に元の申請を再試行してください。|元の申請を再試行|相手の返答を待っている友達申請があります。|すでに友達です。|友達申請が多すぎます。しばらくしてから再試行してください。|元の申請と内容が異なります。確認して再送信してください。|結果を確認できませんでした。接続を確認してください。",
    ).mapValues { it.value.split('|') }

    private val chatConnection = mapOf(
        "zh-Hans" to ("连接失败，点我重试" to "正在重新连接…"),
        "zh-Hant" to ("連線失敗，點我重試" to "正在重新連線…"),
        "bo" to ("དྲ་སྦྲེལ་མ་ཐུབ། མནན་ནས་བསྐྱར་ཚོད་ལྟ་བྱོས།" to "བསྐྱར་དུ་སྦྲེལ་བཞིན…"),
        "en" to ("Connection failed. Tap to retry." to "Reconnecting…"),
        "ja" to ("接続できませんでした。タップして再試行" to "再接続中…"),
        "fr" to ("Connexion échouée. Touchez pour réessayer." to "Reconnexion…"),
        "es" to ("Falló la conexión. Toca para reintentar." to "Volviendo a conectar…"),
        "de" to ("Verbindung fehlgeschlagen. Zum Wiederholen tippen." to "Verbindung wird wiederhergestellt…"),
        "ru" to ("Не удалось подключиться. Нажмите, чтобы повторить." to "Повторное подключение…"),
        "ko" to ("연결하지 못했습니다. 눌러서 다시 시도하세요." to "다시 연결하는 중…"),
    )

    fun text(language: String, key: String): String {
        if (key == "chatConnectionRetry" || key == "chatReconnecting") {
            val copy = chatConnection.getOrDefault(language, chatConnection.getValue("en"))
            return if (key == "chatConnectionRetry") copy.first else copy.second
        }
        val contactIndex = contactRequestKeys.indexOf(key)
        if (contactIndex >= 0) return contactRequests.getOrDefault(language, contactRequests.getValue("en"))[contactIndex]
        val mediaIndex = mediaKeys.indexOf(key)
        if (mediaIndex >= 0) return media.getOrDefault(language, media.getValue("en"))[mediaIndex]
        PersonalExportStrings.text(language, key)?.let { return it }
        SelfStateStrings.text(language, key)?.let { return it }
        SessionStrings.text(language, key)?.let { return it }
        FeatureStrings.text(language, key)?.let {
            return it
        }
        ExtraStrings.text(language, key)?.let {
            return it
        }
        val index = keys.indexOf(key)
        return translations[language]?.getOrNull(index)
            ?: translations.getValue("en").getOrNull(index)
            ?: key
    }

    fun complete(): Boolean =
        languages.keys.all { translations[it]?.size == keys.size } &&
            languages.keys.all { contactRequests[it]?.size == contactRequestKeys.size } &&
            languages.keys.all { media[it]?.size == mediaKeys.size && media.getValue(it).none(String::isBlank) } &&
            languages.keys.all { it in chatConnection } &&
            ExtraStrings.complete() &&
            FeatureStrings.complete() && SessionStrings.complete() && SelfStateStrings.complete() && PersonalExportStrings.complete()
}
