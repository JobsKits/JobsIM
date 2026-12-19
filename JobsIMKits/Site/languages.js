const languages = {
  "zh-Hans":"🇨🇳 简体中文", "zh-Hant":"🇨🇳 繁體中文", bo:"🇨🇳 བོད་ཡིག", en:"🇬🇧 English",
  ja:"🇯🇵 日本語", fr:"🇫🇷 Français", es:"🇪🇸 Español", de:"🇩🇪 Deutsch", ru:"🇷🇺 Русский", ko:"🇰🇷 한국어"
};
const labels = [
  "headline sub start docs", "direct group demo local type send question reply team ask agree",
  "guide copy copied target platforms voice", "voiceTarget voiceHost voiceUse",
  "theme language system light dark glass"
].join(" ").split(" ");
const phrases = {
  "zh-Hans": [
    "把聊天嵌进你的应用|在订单页联系顾问，在项目里开个聊天室。你的应用决定谁能加入，消息由你部署的 JobsIM 服务传递。|快速接入|开发文档",
    "单聊|聊天室|本地演示|消息仅留在当前页面，刷新即清空。|试发一条消息|发送|这次的封面选哪张？|就用这张，明天见！|徒步小队|周末一起去看日出吗？|我带上相机！",
    "把 Web 目录放到应用的同源站点。切换上方聊天模式，查看对应的挂载代码。|复制|已复制|由应用实现目标解析函数，返回已授权的会话及读写方法。退出页面时调用 dispose()。|选择开发平台|Web 单聊语音接入",
    "语音默认关闭。用 resolvePrivateChat 获取已授权的单聊会话，在 resolveTarget 返回的对象中加入 voiceCall。聊天室会忽略这项配置。|应用实现 hostChat，随请求带上会话和业务对象标识。宿主后端每次核对双方身份、权限与通话时长，调用 /api/host-chat 并原样返回响应。服务凭据只保存在后端。|双方用支持 WebRTC 的浏览器通过 HTTPS 打开同一会话，拨打或接听时允许使用麦克风。首次接听后连续计时，重拨沿用剩余时间。切换会话或离开时调用 chat.dispose()。",
    "主题|语言|跟随系统|白天|黑夜|液态玻璃"
  ],
  "zh-Hant": [
    "把聊天嵌入你的應用程式|在訂單頁聯絡顧問，為專案開個聊天室。你的應用程式決定誰能加入，訊息由你部署的 JobsIM 服務傳遞。|快速接入|開發文件",
    "私聊|聊天室|本機示範|訊息只留在這個頁面，重新整理即清除。|試送一則訊息|傳送|這次的封面選哪張？|就用這張，明天見！|健行小隊|週末一起去看日出嗎？|我帶相機！",
    "將 Web 目錄放到應用程式的同源網站。切換上方聊天模式，即可查看對應的掛載程式碼。|複製|已複製|應用程式實作目標解析函式，傳回已授權的對話和讀寫方法。離開頁面時呼叫 dispose()。|選擇開發平台|Web 私聊語音接入",
    "語音預設關閉。用 resolvePrivateChat 取得已授權的私聊對話，在 resolveTarget 傳回的物件中加入 voiceCall。聊天室會忽略此設定。|由應用程式實作 hostChat，並附上對話及業務物件識別碼。宿主後端每次核對雙方身分、權限與通話時長，呼叫 /api/host-chat 並原樣傳回回應。服務憑證僅存於後端。|雙方使用支援 WebRTC 的瀏覽器透過 HTTPS 開啟同一對話，撥打或接聽時允許使用麥克風。首次接聽後持續計時，重撥沿用剩餘時間。切換對話或離開時呼叫 chat.dispose()。",
    "主題|語言|跟隨系統|淺色|深色|液態玻璃"
  ],
  bo: [
    "ཁྱེད་ཀྱི་མཉེན་ཆས་ནང་གླེང་མོལ་སྣོན།|མངག་ཐོའི་ཤོག་ངོས་ནས་སློབ་སྟོན་པར་འབྲེལ་བ་བྱེད་ཐུབ། མཉེན་ཆས་ཀྱིས་ཞུགས་མཁན་འདེམས་ཤིང་། JobsIM ཞབས་ཞུས་འཕྲིན་ཡིག་སྐྱེལ།|མྱུར་མཐུད།|གསར་སྤེལ་ཡིག་ཆ།",
    "སྒེར་གླེང་།|གླེང་ཁང་།|དཔེ་སྟོན།|ཤོག་ངོས་བསྐྱར་གསོ་བྱས་ན་འཕྲིན་ཡིག་བསུབ་འགྲོ།|འཕྲིན་ཡིག་ཚོད་ལྟ་བྱོས།|སྐུར།|མདུན་ཤོག་ལ་པར་གང་འདེམས།|འདི་བྱེད། སང་ཉིན་མཇལ།|རི་འཛེག་ཚོགས་པ།|གཟའ་མཇུག་ལ་ཉི་ཤར་ལྟ་རུ་འགྲོའམ།|ངས་པར་ཆས་འཁྱེར་ཡོང་།",
    "Web ཡིག་ཁུག་ཁུངས་གཅིག་པའི་དྲ་ཚིགས་སུ་ཞོག གླེང་མོལ་བརྗེས་ནས་ཨང་རྟགས་ལ་གཟིགས།|འདྲ་བཤུས།|འདྲ་བཤུས་ཟིན།|མཉེན་ཆས་ཀྱིས་དབང་སྤྲད་པའི་གླེང་མོལ་དང་ཀློག་འབྲིའི་བྱེད་ཐབས་སྤྲོད། ཕྱིར་འཐོན་སྐབས་ dispose() འབོད།|སྟེགས་བུ་འདེམས།|Web སྒེར་གླེང་སྒྲ་འབྲེལ།",
    "སྒྲ་འབྲེལ་ཐོག་མར་སྒོ་བརྒྱབ་ཡོད། resolvePrivateChat ཡིས་དབང་སྤྲད་པའི་སྒེར་གླེང་ལེན། resolveTarget ཡིས་ཕྱིར་སྤྲོད་པའི་དངོས་བོར་ voiceCall སྣོན། གླེང་ཁང་ལ་སྒྲིག་འདི་མི་འཇུག|མཉེན་ཆས་ཀྱིས་ hostChat བཟོས་ནས་གླེང་མོལ་དང་ལས་སྒོའི་ངོ་རྟགས་སྐུར། རྒྱབ་ཕྱོགས་ཀྱིས་ཐེངས་རེར་ཕྱོགས་གཉིས་ཀྱི་ཐོབ་ཐང་དང་དབང་ཚད། དུས་ཚད་བཅས་ཞིབ་བཤེར་བྱས་ནས་ /api/host-chat འབོད་ཅིང་ལན་སོར་བཞག་གིས་སྐུར། ཞབས་ཞུའི་དཔང་རྟགས་རྒྱབ་ཕྱོགས་ཁོ་ནར་ཉར།|ཕྱོགས་གཉིས་ཀས་ WebRTC རྒྱབ་སྐྱོར་བྱེད་པའི་བཤར་ཆས་ནས་ HTTPS བརྒྱུད་དེ་གླེང་མོལ་གཅིག་ཁ་ཕྱེ། ཁ་པར་གཏོང་ལེན་སྐབས་སྒྲ་ལེན་ཆས་ལ་ཆོག་མཆན་སྤྲོད། ཐོག་མར་བླངས་རྗེས་དུས་ཚོད་མུ་མཐུད་རྩི། བསྐྱར་འབོད་སྐབས་ལྷག་མ་སྤྱོད། གླེང་མོལ་བརྗེས་སམ་ཕྱིར་ཐོན་སྐབས་ chat.dispose() འབོད།",
    "བརྗོད་གཞི།|སྐད་ཡིག|མ་ལག་ལྟར།|ཉིན་མོ།|མཚན་མོ།|གཤེར་གཟུགས་ཤེལ།"
  ],
  en: [
    "Bring chat into your app|Connect a customer with an advisor or open a room for a project. Your app controls access. Your JobsIM server delivers the messages.|Quick start|Developer guide",
    "Direct|Chat room|Local demo|Messages stay on this page until you reload.|Try a message|Send|Which shot should we use for the cover?|This one! See you tomorrow.|Hiking crew|Sunrise hike this weekend?|I’ll bring my camera!",
    "Serve the Web folder from your app’s origin. Switch modes above to see the matching code.|Copy|Copied|Implement the resolver to return an authorized conversation and its read and write methods. Call dispose() when leaving the page.|Choose a platform|Voice calls in Web direct chats",
    "Voice is off by default. Use resolvePrivateChat to get an authorized direct chat. Add voiceCall to the object returned by resolveTarget. Chat rooms ignore this option.|Implement hostChat in your app and include the conversation and business object IDs. On each request, your server verifies both participants, access and the time limit, calls /api/host-chat and relays the response unchanged. Keep credentials on the server.|Both parties open the same chat over HTTPS in a WebRTC browser and allow microphone access when calling or answering. The timer runs continuously from the first answer. Redialing uses the remaining time. Call chat.dispose() on switching chats or leaving.",
    "Theme|Language|System|Light|Dark|Liquid Glass"
  ],
  ja: [
    "アプリにチャットを組み込む|注文画面での個別相談やプロジェクトのグループチャットに。参加者はアプリが管理し、自社運用の JobsIM がメッセージを届けます。|はじめに|開発ガイド",
    "個別|チャットルーム|ローカルデモ|メッセージはこのページにのみ残り、再読み込みで消えます。|メッセージを試す|送信|表紙の写真はどれにする？|これにしよう。また明日！|山歩き仲間|週末に朝日を見に行かない？|カメラを持っていくよ！",
    "Web フォルダをアプリと同じオリジンに配置します。上でモードを切り替えるとコードが変わります。|コピー|コピー済み|認可済みの会話と読み書きメソッドを返す関数を実装し、画面を離れるときに dispose() を呼び出します。|開発環境を選ぶ|Web 個別チャットの音声通話",
    "音声通話は初期設定では無効です。resolvePrivateChat で認可済みの個別チャットを取得し、resolveTarget の戻り値に voiceCall を追加します。チャットルームでは無視されます。|アプリに hostChat を実装し、会話と業務対象の ID を渡します。サーバー側で毎回、両者の本人確認、権限、通話時間の上限を確認し、/api/host-chat を呼び出して応答をそのまま返します。認証情報はサーバー側だけに保存します。|両者が WebRTC 対応ブラウザーで HTTPS 経由で同じ会話を開き、発信時または応答時にマイクを許可します。最初の応答から計時が続き、再発信時も残り時間が適用されます。会話の切り替え時や退出時に chat.dispose() を呼び出します。",
    "テーマ|言語|システム|ライト|ダーク|リキッドガラス"
  ],
  fr: [
    "Intégrez le chat à votre appli|Mettez un client en relation avec un conseiller ou ouvrez un salon par projet. Votre appli gère les accès, votre serveur JobsIM transmet les messages.|Démarrage|Documentation",
    "En privé|Salon|Démo locale|Les messages disparaissent au rechargement de la page.|Essayez un message|Envoyer|Quelle photo pour la couverture ?|Celle-ci ! À demain.|Club de rando|Un lever de soleil ce week-end ?|Je prends mon appareil !",
    "Servez le dossier Web depuis la même origine que votre appli. Changez de mode pour voir le code correspondant.|Copier|Copié|La fonction de résolution renvoie une conversation autorisée et ses méthodes de lecture et d’écriture. Appelez dispose() en quittant la page.|Choisir une plateforme|Appels vocaux privés sur le Web",
    "Les appels sont désactivés par défaut. Utilisez resolvePrivateChat pour obtenir une conversation privée autorisée. Ajoutez voiceCall à l’objet renvoyé par resolveTarget. Les salons ignorent cette option.|Implémentez hostChat dans l’appli avec les identifiants de la conversation et de l’objet métier. À chaque requête, le serveur vérifie les deux identités, les droits et la durée autorisée, appelle /api/host-chat et relaie la réponse telle quelle. Gardez les secrets sur le serveur.|Les deux participants ouvrent la même conversation via HTTPS dans un navigateur WebRTC et autorisent le micro au moment d’appeler ou de répondre. Le décompte commence dès la première réponse et continue entre les appels. Appelez chat.dispose() avant de changer de conversation ou de quitter la page.",
    "Thème|Langue|Système|Clair|Sombre|Verre liquide"
  ],
  es: [
    "Integra el chat en tu aplicación|Conecta a un cliente con su asesor o abre una sala para el equipo. Tu aplicación controla el acceso y tu servidor JobsIM entrega los mensajes.|Inicio rápido|Documentación",
    "Privado|Sala|Demo local|Los mensajes se borran al recargar la página.|Prueba un mensaje|Enviar|¿Qué foto ponemos en la portada?|¡Esta! Hasta mañana.|Senderistas|¿Vemos el amanecer este fin de semana?|¡Llevo mi cámara!",
    "Sirve la carpeta Web desde el mismo origen que tu aplicación. Cambia de modo para ver el código correspondiente.|Copiar|Copiado|La función de resolución devuelve una conversación autorizada y sus métodos de lectura y escritura. Llama a dispose() al salir de la página.|Elige una plataforma|Llamadas privadas en la web",
    "La voz está desactivada por defecto. Usa resolvePrivateChat para obtener un chat privado autorizado y añade voiceCall al objeto que devuelve resolveTarget. Las salas ignoran esta opción.|Implementa hostChat en tu aplicación e incluye los identificadores del chat y del objeto de negocio. El servidor verifica en cada solicitud ambas identidades, los permisos y el tiempo autorizado. Llama a /api/host-chat y devuelve la respuesta sin cambios. Guarda las credenciales solo en el servidor.|Ambas personas abren el mismo chat por HTTPS en un navegador con WebRTC y permiten el uso del micrófono al llamar o responder. El tiempo corre desde la primera respuesta, incluso entre llamadas. Llama a chat.dispose() al cambiar de chat o salir.",
    "Tema|Idioma|Sistema|Claro|Oscuro|Cristal líquido"
  ],
  de: [
    "Chat für deine App|Verbinde Kunden mit ihrer Beratung oder öffne einen Projektraum. Deine App regelt den Zugang, dein JobsIM-Server stellt Nachrichten zu.|Schnellstart|Dokumentation",
    "Direktchat|Chatraum|Lokale Demo|Beim Neuladen werden alle Nachrichten gelöscht.|Nachricht ausprobieren|Senden|Welches Foto nehmen wir fürs Cover?|Das hier! Bis morgen.|Wandergruppe|Am Wochenende zum Sonnenaufgang wandern?|Ich bringe die Kamera mit!",
    "Stelle den Web-Ordner auf dem Ursprung deiner App bereit. Wähle oben einen Chattyp für das passende Beispiel.|Kopieren|Kopiert|Die Funktion liefert den autorisierten Chat mit Lese- und Schreibmethoden. Rufe beim Verlassen der Seite dispose() auf.|Plattform wählen|Sprachanrufe im Web-Direktchat",
    "Sprachanrufe sind standardmäßig deaktiviert. Lade den autorisierten Direktchat mit resolvePrivateChat und ergänze das von resolveTarget zurückgegebene Objekt um voiceCall. Chaträume ignorieren diese Option.|Implementiere hostChat in deiner App und übergib die IDs für Chat und Geschäftsobjekt. Dein Server prüft bei jeder Anfrage beide Identitäten, Berechtigungen und Zeitlimit. Er ruft /api/host-chat auf und leitet die Antwort unverändert weiter. Zugangsdaten bleiben auf dem Server.|Beide öffnen denselben Chat über HTTPS in einem WebRTC-Browser und erlauben beim Anrufen oder Annehmen den Mikrofonzugriff. Die Zeit läuft ab der ersten Annahme auch zwischen Anrufen weiter. Rufe beim Wechseln oder Verlassen des Chats chat.dispose() auf.",
    "Design|Sprache|System|Hell|Dunkel|Flüssigglas"
  ],
  ru: [
    "Добавьте чат в приложение|Свяжите клиента с консультантом или откройте чат для проекта. Приложение управляет доступом, а ваш сервер JobsIM доставляет сообщения.|Быстрый старт|Документация",
    "Личный чат|Группа|Локальное демо|Сообщения исчезнут при обновлении страницы.|Введите сообщение|Отправить|Какое фото взять на обложку?|Это! До завтра.|Туристы|Встретим рассвет в выходные?|Я возьму камеру!",
    "Разместите папку Web на том же источнике, что и приложение. Смените режим чата выше, чтобы увидеть нужный код.|Копировать|Скопировано|Функция возвращает разрешённый чат и методы чтения и записи. При уходе со страницы вызовите dispose().|Выберите платформу|Голосовые вызовы в личном веб-чате",
    "Звонки по умолчанию отключены. Получите разрешённый личный чат через resolvePrivateChat и добавьте voiceCall в объект, который возвращает resolveTarget. Групповые чаты игнорируют эту настройку.|Реализуйте в приложении hostChat и передавайте идентификаторы чата и бизнес-объекта. При каждом запросе сервер проверяет личности обоих участников, права и лимит времени, вызывает /api/host-chat и передаёт ответ без изменений. Храните ключи доступа только на сервере.|Оба участника открывают один чат по HTTPS в браузере с WebRTC и разрешают доступ к микрофону при звонке или ответе. Отсчёт идёт непрерывно с первого ответа, в том числе между звонками. При смене чата или выходе вызовите chat.dispose().",
    "Тема|Язык|Системный|Светлая|Тёмная|Жидкое стекло"
  ],
  ko: [
    "앱에 채팅을 더하세요|주문 화면에서 상담을 연결하고 프로젝트 채팅방을 열어 보세요. 앱이 참여 권한을 관리하고 직접 운영하는 JobsIM 서버가 메시지를 전달합니다.|빠른 시작|개발 문서",
    "개인 채팅|채팅방|로컬 데모|메시지는 이 페이지에만 남고 새로고침하면 지워집니다.|메시지를 입력해 보세요|보내기|표지 사진은 뭘로 할까?|이걸로 하자! 내일 봐.|등산 모임|주말에 일출 보러 갈까?|카메라 가져갈게!",
    "앱과 같은 출처에 Web 폴더를 배포하세요. 위에서 대화 유형을 바꾸면 해당 코드가 표시됩니다.|복사|복사됨|권한이 있는 대화와 읽기 및 쓰기 메서드를 반환하는 함수를 구현하세요. 페이지를 나갈 때 dispose()를 호출하세요.|개발 플랫폼 선택|웹 개인 채팅 음성 통화",
    "음성 통화는 기본적으로 꺼져 있습니다. resolvePrivateChat으로 승인된 개인 채팅을 가져와 resolveTarget이 반환하는 객체에 voiceCall을 추가하세요. 채팅방은 이 설정을 무시합니다.|앱에 hostChat을 구현하고 채팅 ID와 업무 대상 ID를 전달하세요. 서버는 요청마다 두 사용자의 신원, 권한, 허용 시간을 확인하고 /api/host-chat을 호출한 후 응답을 그대로 전달합니다. 인증 정보는 서버에만 보관하세요.|두 사용자 모두 WebRTC를 지원하는 브라우저에서 HTTPS로 같은 채팅을 열고 전화를 걸거나 받을 때 마이크 사용을 허용하세요. 처음 받은 시점부터 시간이 계속 흐르며 다시 걸어도 남은 시간만 쓸 수 있습니다. 채팅을 바꾸거나 나갈 때 chat.dispose()를 호출하세요.",
    "테마|언어|시스템 설정|라이트|다크|리퀴드 글래스"
  ]
};
