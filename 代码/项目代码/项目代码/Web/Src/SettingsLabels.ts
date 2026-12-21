const keys = [
  "settingsAppearance", "settingsBasic", "settingsPrivacy", "settingsAccount", "settingsSecurity",
  "settingsStorage", "settingsTools", "settingsConnection", "settingsTheme", "settingsLanguage",
  "notificationPreview", "settingsDone", "usernameDiscovery", "groupInviteConfirmation",
  "groupInvitations", "groupInvitationsEmpty", "groupInvitationUnavailable", "settingsRecovery",
] as const;

const rows: Record<string, string> = {
  "zh-CN": "外观与通知|基础设置|隐私|账号管理|账号与安全|存储与数据|数据工具|连接与帮助|主题切换|语言切换|通知预览|完成|允许通过用户名发现我|入群确认|待确认的群邀请|暂无待确认的群邀请|此邀请已失效或不可用|恢复材料",
  "zh-TW": "外觀與通知|基本設定|隱私|帳號管理|帳號與安全|儲存與資料|資料工具|連線與說明|主題切換|語言切換|通知預覽|完成|允許透過使用者名稱找到我|入群確認|待確認的群組邀請|目前沒有待確認的群組邀請|此邀請已失效或無法使用|復原資料",
  bo: "རྣམ་པ་དང་བརྡ་ཐོ།|གཞི་རྩའི་སྒྲིག་སྟངས།|སྒེར་གསང་།|རྩིས་ཐོ་དོ་དམ།|རྩིས་ཐོ་དང་བདེ་འཇགས།|གསོག་ཉར་དང་གཞི་གྲངས།|གཞི་གྲངས་ལག་ཆ།|སྦྲེལ་མཐུད་དང་རོགས་རམ།|རྣམ་པ་བརྗེ་བ།|སྐད་ཡིག་བརྗེ་བ།|བརྡ་ཐོ་སྔོན་ལྟ།|ཚར་བ།|སྤྱོད་མཁན་མིང་གིས་ང་རྙེད་པར་ཆོག|ཚོགས་པར་ཞུགས་པའི་ངོས་ལེན།|ངོས་ལེན་སྒུག་པའི་གདན་ཞུ།|ངོས་ལེན་སྒུག་པའི་གདན་ཞུ་མེད།|གདན་ཞུ་འདི་སྤྱོད་མི་ཐུབ།|སོར་ཆུད་རྒྱུ་ཆ།",
  en: "Appearance & notifications|General|Privacy|Account|Account & security|Storage & data|Data tools|Connection & help|Theme|Language|Notification previews|Done|Find me by username|Confirm group invitations|Pending group invitations|No pending group invitations|This invitation is no longer available|Recovery materials",
  ja: "外観と通知|基本設定|プライバシー|アカウント管理|アカウントとセキュリティ|ストレージとデータ|データツール|接続とヘルプ|テーマ切り替え|言語切り替え|通知のプレビュー|完了|ユーザー名での検索を許可|グループ招待を確認|確認待ちのグループ招待|確認待ちのグループ招待はありません|この招待は利用できません|復旧情報",
  fr: "Apparence et notifications|Général|Confidentialité|Compte|Compte et sécurité|Stockage et données|Outils de données|Connexion et aide|Thème|Langue|Aperçu des notifications|Terminé|Me trouver par identifiant|Confirmer les invitations de groupe|Invitations de groupe en attente|Aucune invitation de groupe en attente|Cette invitation n’est plus disponible|Éléments de récupération",
  es: "Apariencia y notificaciones|General|Privacidad|Cuenta|Cuenta y seguridad|Almacenamiento y datos|Herramientas de datos|Conexión y ayuda|Tema|Idioma|Vista previa de notificaciones|Listo|Encontrarme por nombre de usuario|Confirmar invitaciones a grupos|Invitaciones a grupos pendientes|No hay invitaciones a grupos pendientes|Esta invitación ya no está disponible|Material de recuperación",
  de: "Darstellung und Mitteilungen|Allgemein|Datenschutz|Konto|Konto und Sicherheit|Speicher und Daten|Datenwerkzeuge|Verbindung und Hilfe|Design|Sprache|Mitteilungsvorschau|Fertig|Über meinen Benutzernamen finden|Gruppeneinladungen bestätigen|Ausstehende Gruppeneinladungen|Keine ausstehenden Gruppeneinladungen|Diese Einladung ist nicht mehr verfügbar|Wiederherstellungsinformationen",
  ru: "Оформление и уведомления|Основные|Конфиденциальность|Аккаунт|Аккаунт и безопасность|Хранилище и данные|Управление данными|Подключение и помощь|Тема|Язык|Предпросмотр уведомлений|Готово|Находить меня по имени пользователя|Подтверждать приглашения в группы|Ожидающие приглашения в группы|Нет ожидающих приглашений в группы|Это приглашение больше недоступно|Данные для восстановления",
  ko: "화면 및 알림|일반|개인정보 보호|계정 관리|계정 및 보안|저장 공간 및 데이터|데이터 도구|연결 및 도움말|테마 전환|언어 전환|알림 미리보기|완료|사용자 이름으로 나를 찾기|그룹 초대 확인|확인 대기 중인 그룹 초대|확인 대기 중인 그룹 초대가 없습니다|이 초대는 더 이상 사용할 수 없습니다|복구 자료",
};

const labels = Object.fromEntries(Object.entries(rows).map(([locale, row]) => {
  const values = row.split("|");
  if (values.length !== keys.length) throw Error("Incomplete settings translations: " + locale);
  return [locale, Object.fromEntries(keys.map((key, index) => [key, values[index]]))];
})) as Record<string, Record<string, string>>;

export function settingsLabel(locale: string, key: string): string | undefined {
  return labels[locale]?.[key] ?? labels.en[key];
}
