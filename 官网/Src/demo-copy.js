// 文本输入、会话与操作沿用客户端词表。这里只保存官网场景和引导。
const keys = [
  "local", "phone", "pc", "web", "latest", "all", "readSharing", "pinned", "basic", "standard", "advanced", "reset", "disconnect", "restore",
  "greeting", "answer", "fly", "empty", "devices", "mic", "camera", "speaker", "builtin", "weak",
  "level", "pageSize", "reveal", "expired", "arrived", "waiting", "command", "history",
];
const copy = {
  "zh-CN": [
    "本地模拟 · 消息仅在本页，刷新即清空", "移动端", "PC 端", "Web 端", "回到最新消息", "全部", "分享已读状态", "已置顶", "输入消息，或点「＋」选择照片、视频和文件。切换终端回复。", "开发中 · 在 Web 里切换通话设备，或调整免费会员的收藏分页。", "规划预览 · 点开私密消息，5 秒后两端隐藏。仅演示界面，无加密或安全删除。", "重置", "模拟断网", "恢复连接",
    "到家了吗？", "刚到，路上看到了晚霞。", "放飞纸飞机", "输入第一条消息，开始聊天", "通话设备", "麦克风", "摄像头", "扬声器", "内置", "网络连接不稳定", "免费等级", "每页条数", "查看一次", "已过期", "收到新消息", "恢复连接后再打开", "可用命令", "会话记录",
  ],
  "zh-TW": [
    "本機模擬 · 僅保留在本頁，重新整理即清空", "行動端", "PC 端", "Web 端", "回到最新訊息", "全部", "分享已讀狀態", "已置頂", "輸入訊息，或點「＋」選擇相片、影片和檔案。切換裝置回覆。", "開發中 · 切換 Web 通話裝置，或調整免費會員收藏分頁。", "規劃預覽 · 私密訊息開啟 5 秒後雙端隱藏。僅模擬介面，無加密或安全刪除。", "重設", "模擬斷線", "重新連線",
    "到家了嗎？", "剛到，路上看到了晚霞。", "放飛紙飛機", "輸入第一則訊息，開始聊天", "通話裝置", "麥克風", "相機", "揚聲器", "內建", "網路連線不穩定", "免費等級", "每頁筆數", "查看一次", "已過期", "收到新訊息", "重新連線後再開啟", "可用指令", "對話記錄",
  ],
  en: [
    "Local simulation · Reload to clear", "Mobile", "PC", "Web", "Jump to latest", "All", "Share read receipts", "Pinned", "Type a message or use + to select photos, videos and files. Switch devices to reply.", "In development · Switch call devices on Web or change the page size for saved items.", "Concept · Both views hide a private message 5 seconds after opening. No encryption or secure deletion.", "Reset", "Go offline", "Reconnect",
    "Home yet?", "Just got in. What a sunset!", "Fly the paper plane", "Type a message to start chatting", "Call devices", "Microphone", "Camera", "Speakers", "Built-in", "Unstable connection", "Free level", "Items per page", "View once", "Expired", "New message", "Reconnect to open", "Available commands", "Chat history",
  ],
  ja: [
    "ローカル体験 · 再読み込みで消去", "モバイル", "PC", "Web", "最新のメッセージへ", "すべて", "既読を共有", "固定済み", "入力するか「＋」で写真、動画、ファイルを選び、別の端末で返信できます。", "開発中 · Web で通話機器の切替やお気に入りの表示件数を変更できます。", "構想段階 · 開封の5秒後に両方で非表示。暗号化や安全な削除は行いません。", "リセット", "切断を試す", "再接続",
    "もう帰った？", "今着いたよ。夕焼けがきれい！", "紙飛行機を飛ばす", "メッセージを入力して会話を開始", "通話デバイス", "マイク", "カメラ", "スピーカー", "内蔵", "接続が不安定です", "無料レベル", "1ページの件数", "一度だけ見る", "期限切れ", "新着メッセージ", "再接続して開く", "使用可能なコマンド", "会話履歴",
  ],
  fr: [
    "Simulation locale · Actualiser pour effacer", "Mobile", "PC", "Web", "Dernier message", "Tout", "Partager les accusés de lecture", "Épinglé", "Écrivez ou utilisez + pour choisir des photos, vidéos et fichiers. Changez d’appareil pour répondre.", "En développement · Changez de périphérique Web ou ajustez la pagination des favoris.", "Projet · Le message privé disparaît des deux vues 5 s après ouverture. Sans chiffrement ni effacement sécurisé.", "Réinitialiser", "Déconnecter", "Reconnecter",
    "Tu es rentré ?", "Oui, quel coucher de soleil !", "Faire voler l’avion en papier", "Écrivez votre premier message", "Appareils d’appel", "Micro", "Caméra", "Haut-parleurs", "Intégré", "Connexion instable", "Niveau gratuit", "Éléments par page", "Voir une fois", "Expiré", "Nouveau message", "Reconnectez-vous pour ouvrir", "Commandes disponibles", "Historique",
  ],
  es: [
    "Simulación local · Recarga para borrar", "Móvil", "PC", "Web", "Ir al último mensaje", "Todo", "Compartir confirmaciones de lectura", "Fijado", "Escribe o usa + para elegir fotos, vídeos y archivos. Cambia de dispositivo para responder.", "En desarrollo · Cambia los dispositivos de llamada en Web o la paginación de favoritos.", "Propuesta · El mensaje privado se oculta en ambos lados 5 s después de abrirlo. Sin cifrado ni borrado seguro.", "Reiniciar", "Desconectar", "Reconectar",
    "¿En casa?", "Sí, ¡qué puesta de sol!", "Lanzar el avión de papel", "Escribe tu primer mensaje", "Dispositivos de llamada", "Micrófono", "Cámara", "Altavoces", "Integrado", "Conexión inestable", "Nivel gratuito", "Elementos por página", "Ver una vez", "Caducado", "Nuevo mensaje", "Vuelve a conectar para abrir", "Comandos disponibles", "Historial",
  ],
  de: [
    "Lokale Simulation · Neuladen löscht alles", "Mobil", "PC", "Web", "Zur neuesten Nachricht", "Alle", "Lesebestätigungen teilen", "Angeheftet", "Schreib eine Nachricht oder wähle über + Fotos, Videos und Dateien aus. Antworte auf einem anderen Gerät.", "In Entwicklung · Im Web Anrufgeräte wechseln oder Seitengröße der Favoriten einstellen.", "Entwurf · Beide Ansichten blenden private Nachrichten 5 s nach Öffnen aus. Keine Verschlüsselung oder sichere Löschung.", "Zurücksetzen", "Offline testen", "Verbinden",
    "Schon zu Hause?", "Ja, der Himmel war so schön!", "Papierflieger starten", "Schreib deine erste Nachricht", "Anrufgeräte", "Mikrofon", "Kamera", "Lautsprecher", "Integriert", "Instabile Verbindung", "Kostenlose Stufe", "Einträge pro Seite", "Einmal ansehen", "Abgelaufen", "Neue Nachricht", "Zum Öffnen verbinden", "Verfügbare Befehle", "Chatverlauf",
  ],
  ru: [
    "Локальная модель · Обновите для очистки", "Телефон", "ПК", "Веб", "К последнему сообщению", "Все", "Отчёты о прочтении", "Закреплено", "Введите сообщение или нажмите + для выбора фото, видео и файлов. Ответьте с другого устройства.", "В разработке · Смените устройства звонка в Web или размер страницы избранного.", "Концепция · Через 5 с после открытия сообщение скрывается у обоих. Без шифрования и надёжного удаления.", "Сбросить", "Отключить сеть", "Подключиться",
    "Ты дома?", "Да, какой закат!", "Запустить бумажный самолётик", "Напишите первое сообщение", "Устройства звонка", "Микрофон", "Камера", "Динамики", "Встроенный", "Нестабильное соединение", "Бесплатный уровень", "Записей на странице", "Открыть один раз", "Срок истёк", "Новое сообщение", "Подключитесь для открытия", "Доступные команды", "История чата",
  ],
  ko: [
    "로컬 시뮬레이션 · 새로고침하면 초기화", "모바일", "PC", "웹", "최신 메시지로 이동", "전체", "읽음 상태 공유", "고정됨", "메시지를 입력하거나 +로 사진, 동영상, 파일을 선택하세요. 다른 기기에서 답장할 수 있습니다.", "개발 중 · 웹 통화 기기를 바꾸거나 즐겨찾기 페이지 크기를 조정하세요.", "기획안 · 열면 5초 후 양쪽에서 숨겨집니다. 암호화와 안전 삭제는 제공하지 않습니다.", "초기화", "연결 끊기", "다시 연결",
    "집에 왔어?", "응, 노을이 정말 예뻤어!", "종이비행기 날리기", "첫 메시지를 입력해 대화를 시작하세요", "통화 장치", "마이크", "카메라", "스피커", "내장", "연결이 불안정합니다", "무료 등급", "페이지당 항목 수", "한 번 보기", "만료됨", "새 메시지", "연결 후 열기", "사용 가능한 명령", "대화 기록",
  ],
  bo: [
    "ས་གནས་ཚོད་ལྟ། བསྐྱར་འཇུག་བྱས་ན་སེལ།", "ཁ་པར།", "PC", "Web", "འཕྲིན་ཐུང་གསར་ཤོས།", "ཚང་མ།", "བཀླགས་པ་བརྡ་སྤྲོད།", "རྩེར་བཞག", "འཕྲིན་ཐུང་བྲིས། + མནན་ནས་པར་དང་བརྙན། ཡིག་ཆ་འདེམས།", "གསར་སྤེལ་བཞིན་པ། Web འབྲེལ་མཐུད་ཡོ་བྱད་དང་ཉར་ཚགས་ཤོག་གྲངས་བརྗེ།", "འཆར་གཞི། ཁ་ཕྱེ་ནས་སྐར་ཆ་༥ རྗེས་གཉིས་ཀར་སྦེད། གསང་སྡོམ་དང་བདེ་འཇགས་སུབ་པ་མེད།", "བསྐྱར་སྒྲིག", "དྲ་ལམ་གཅོད།", "བསྐྱར་མཐུད།",
    "ཁྱིམ་དུ་སླེབས་སམ།", "སླེབས་སོང་། དགོང་མདོག་མཛེས།", "ཤོག་བྱ་འཕུར་དུ་འཇུག", "འཕྲིན་ཐུང་དང་པོ་བྲིས་རོགས།", "ཁ་པར་ཡོ་བྱད།", "སྒྲ་ལེན་ཆས།", "པར་ཆས།", "སྒྲ་སྒམ།", "ནང་བཅུག", "དྲ་ལམ་མི་བརྟན།", "རིན་མེད་རིམ་པ།", "ཤོག་རེའི་གྲངས།", "ཐེངས་གཅིག་ལྟ།", "དུས་ཚོད་ཡོལ།", "འཕྲིན་གསར།", "བསྐྱར་མཐུད་རྗེས་ཁ་ཕྱེ།", "བཀོལ་བར་རུང་བའི་བཀའ།", "འཕྲིན་ལོ་རྒྱུས།",
  ],
};
export function demoCopy(lang, client = JOBSIM_DEMO_LABELS) {
  const labels = copy[lang] ?? [];
  if (keys.length !== labels.length) throw new Error("Missing demo copy: " + lang);
  return { ...client[lang], ...Object.fromEntries(keys.map((k, i) => [k, labels[i]])) };
}
