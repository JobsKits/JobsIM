// Created by Jobs on 2026年12月23日，星期三.

const keys = [
  "membershipTitle", "membershipLevel", "membershipMax", "membershipSearch", "membershipLimit", "membershipInherited",
  "membershipDescription", "membershipUsers", "membershipUserId", "membershipExpiry", "membershipMigration",
  "membershipHistory", "membershipRestore", "membershipKeep", "membershipCurrent", "membershipPreview",
  "membershipAffected", "membershipPublish", "membershipInvalid", "membershipConflict", "membershipExpired",
  "membershipBaseWarning", "membershipRefreshFailed", "membershipDisabled",
  "membershipDiscard", "membershipUserError", "membershipPublished", "membershipPreviewNote", "membershipBase",
  "membershipReset", "membershipRecheck", "membershipDate", "membershipChange", "membershipNoUsers",
];
const rows: Record<string, string[]> = {
  "zh-CN": [
    "免费会员管理", "等级", "最高等级", "搜索", "每页上限", "继承自等级",
    "基础上限为每页 100 条。勾选后可提高到 101～200 条，更高等级自动继承。", "用户分配", "用户 ID", "到期时间（本地，留空为长期）", "请为超出新上限的每位用户选择目标等级。",
    "发布历史", "载入为草稿", "仅载入等级和额度，保留当前用户分配。", "当前版本", "预览变更",
    "受影响的显式分配", "确认发布", "请核对名称、每页上限和用户分配。高等级上限不能低于上一级。", "版本已变更。请重新加载，再编辑。", "请重新预览后发布。",
    "所有默认及到期用户都将使用新的 0 级。", "已发布，但刷新失败。请重新加载以查看当前版本。", "以下功能已停用",
    "放弃未发布的修改？", "请填写尚未分配的用户 ID。", "已发布版本", "预览有效期为 10 分钟。发布后，新请求按新额度处理。", "基础额度",
    "恢复继承", "发布结果尚未确认，请核对原请求。", "请选择未来的到期时间，或留空。", "更改等级", "未分配或已到期的用户使用等级 0。",
  ],
  "zh-TW": [
    "免費會員管理", "等級", "最高等級", "搜尋", "每頁上限", "繼承自等級",
    "基本上限為每頁 100 筆。勾選後可提高至 101～200 筆，更高等級自動繼承。", "使用者分配", "使用者 ID", "到期時間（本地，留空為長期）", "請為超出新上限的每位使用者選擇目標等級。",
    "發佈歷史", "載入為草稿", "僅載入等級與額度，保留目前使用者分配。", "目前版本", "預覽變更",
    "受影響的明確分配", "確認發佈", "請核對名稱、每頁上限與使用者分配。高等級上限不得低於上一級。", "版本已變更。請重新載入後再編輯。", "請重新預覽後發佈。",
    "所有預設及到期使用者都將採用新的 0 級。", "已發佈，但重新整理失敗。請重新載入以檢視目前版本。", "以下功能已停用",
    "放棄未發佈的修改？", "請填寫尚未分配的使用者 ID。", "已發佈版本", "預覽有效期為 10 分鐘。發佈後，新請求使用新額度。", "基本額度",
    "恢復繼承", "尚未確認發佈結果，請核對原請求。", "請選擇未來的到期時間，或留空。", "變更等級", "未分配或已到期的使用者使用等級 0。",
  ],
  en: [
    "Free membership", "Level", "Highest level", "Search", "Rows per page", "Inherited from level",
    "The default is 100 rows per page. Select a limit of 101–200 to extend it for this level and all higher levels.", "User assignments", "User ID", "Local expiry (blank for no expiry)", "Choose a new level for each user above the new maximum.",
    "Publication history", "Load as draft", "Load levels and limits only. Keep current user assignments.", "Current version", "Preview changes",
    "Explicit assignments affected", "Confirm and publish", "Check names, limits and assignments. Limits cannot decrease at higher levels.", "The version changed. Reload before editing.", "Preview again before publishing.",
    "All users without an assignment or with an expired membership will use the new level 0.", "Published, but refresh failed. Reload to see the current version.", "Disabled features",
    "Discard unpublished changes?", "Enter a user ID that has no assignment.", "Published version", "The preview expires in 10 minutes. New requests use the new limits once published.", "Default limit",
    "Use inherited limit", "Publication is unconfirmed. Check the original request.", "Choose a future expiry or leave it blank.", "Change level", "Unassigned users and users whose membership expired use level 0.",
  ],
  ja: [
    "無料会員管理", "レベル", "最高レベル", "検索", "ページあたりの上限", "継承元レベル",
    "初期値は 1 ページ 100 件です。チェックして 101～200 件に増やすと、上位レベルにも適用されます。", "ユーザー割り当て", "ユーザー ID", "有効期限（現地時刻、空欄は無期限）", "新しい上限を超えた全員のレベルを指定してください。",
    "公開履歴", "下書きに読み込む", "レベルと上限だけを読み込み、現在の割り当ては維持します。", "現在のバージョン", "変更をプレビュー",
    "影響を受ける個別の割り当て", "確認して公開", "名前、上限、割り当てを確認してください。上位レベルの上限は下げられません。", "バージョンが変わりました。再読み込みしてください。", "公開前にもう一度プレビューしてください。",
    "未割り当てまたは期限切れのユーザー全員に、新しいレベル 0 が適用されます。", "公開しましたが、更新に失敗しました。再読み込みして現在のバージョンを確認してください。", "無効な機能",
    "未公開の変更を破棄しますか？", "未割り当てのユーザー ID を入力してください。", "公開済みバージョン", "プレビューは 10 分間有効です。公開後のリクエストには新しい上限が適用されます。", "初期上限",
    "継承に戻す", "公開結果は未確認です。元のリクエストを確認してください。", "将来の日時を選ぶか空欄にしてください。", "レベルを変更", "未割り当てまたは期限切れの場合はレベル 0 になります。",
  ],
  fr: [
    "Adhésion gratuite", "Niveau", "Niveau maximal", "Recherche", "Lignes par page", "Hérité du niveau",
    "La limite par défaut est de 100 lignes par page. Cochez pour autoriser 101 à 200 lignes à ce niveau et aux niveaux supérieurs.", "Attribution des niveaux", "ID utilisateur", "Expiration locale (vide pour une durée illimitée)", "Attribuez un niveau à chaque utilisateur dépassant la nouvelle limite.",
    "Historique des publications", "Charger en brouillon", "Seuls les niveaux et limites sont chargés. Les attributions actuelles sont conservées.", "Version actuelle", "Aperçu des modifications",
    "Attributions explicites concernées", "Confirmer et publier", "Vérifiez les noms, les limites et les attributions. Une limite ne peut pas baisser à un niveau supérieur.", "La version a changé. Rechargez avant de modifier.", "Actualisez l’aperçu avant de publier.",
    "Le nouveau niveau 0 s’appliquera à toutes les personnes sans attribution ou dont l’adhésion a expiré.", "Publication réussie, mais actualisation impossible. Rechargez pour voir la version actuelle.", "Fonctions désactivées",
    "Abandonner les modifications non publiées ?", "Saisissez un ID utilisateur sans attribution.", "Version publiée", "L’aperçu expire dans 10 minutes. Les nouvelles limites s’appliquent aux requêtes après publication.", "Limite par défaut",
    "Rétablir l’héritage", "Publication non confirmée. Vérifiez la demande initiale.", "Choisissez une date future ou laissez le champ vide.", "Changer de niveau", "Sans attribution ou après expiration, le niveau 0 s’applique.",
  ],
  es: [
    "Membresía gratuita", "Nivel", "Nivel máximo", "Búsqueda", "Filas por página", "Heredado del nivel",
    "El límite inicial es de 100 filas por página. Marca para ampliarlo a 101–200 en este nivel y los superiores.", "Asignaciones de usuarios", "ID de usuario", "Vencimiento local (vacío si no vence)", "Elige un nivel para cada usuario que supere el nuevo máximo.",
    "Historial de publicaciones", "Cargar como borrador", "Solo se cargan niveles y límites. Se conservan las asignaciones actuales.", "Versión actual", "Vista previa de los cambios",
    "Asignaciones explícitas afectadas", "Confirmar y publicar", "Revisa nombres, límites y asignaciones. Los límites no pueden reducirse en niveles superiores.", "La versión cambió. Vuelve a cargar antes de editar.", "Actualiza la vista previa antes de publicar.",
    "El nuevo nivel 0 se aplicará a todas las personas sin asignación o con membresía vencida.", "Se publicó, pero no se pudo actualizar la vista. Vuelve a cargar la versión actual.", "Funciones desactivadas",
    "¿Descartar los cambios sin publicar?", "Introduce un ID de usuario sin asignar.", "Versión publicada", "La vista previa caduca en 10 minutos. Los nuevos límites se aplicarán a las solicitudes tras la publicación.", "Límite inicial",
    "Restaurar límite heredado", "Publicación sin confirmar. Comprueba la solicitud original.", "Elige una fecha futura o deja el campo vacío.", "Cambiar nivel", "Los usuarios sin asignación o con membresía vencida usan el nivel 0.",
  ],
  de: [
    "Kostenlose Mitgliedschaft", "Stufe", "Höchste Stufe", "Suche", "Zeilen pro Seite", "Übernommen von Stufe",
    "Standard sind 100 Zeilen pro Seite. Aktivieren Sie 101–200 Zeilen für diese und alle höheren Stufen.", "Benutzerzuweisungen", "Benutzer-ID", "Lokales Ablaufdatum (leer für unbegrenzt)", "Wählen Sie für alle Benutzer über dem neuen Maximum eine Stufe.",
    "Veröffentlichungen", "Als Entwurf laden", "Nur Stufen und Grenzen laden. Aktuelle Zuweisungen bleiben erhalten.", "Aktuelle Version", "Änderungen prüfen",
    "Betroffene explizite Zuweisungen", "Bestätigen und veröffentlichen", "Prüfen Sie Namen, Grenzen und Zuweisungen. Grenzen dürfen bei höheren Stufen nicht sinken.", "Die Version hat sich geändert. Vor dem Bearbeiten neu laden.", "Prüfen Sie die Vorschau erneut.",
    "Für alle Benutzer ohne Zuweisung oder mit abgelaufener Mitgliedschaft gilt die neue Stufe 0.", "Veröffentlicht, aber die Ansicht konnte nicht aktualisiert werden. Laden Sie die aktuelle Version neu.", "Deaktivierte Funktionen",
    "Unveröffentlichte Änderungen verwerfen?", "Geben Sie eine noch nicht zugewiesene Benutzer-ID ein.", "Veröffentlichte Version", "Die Vorschau gilt 10 Minuten. Nach Veröffentlichung gelten die Grenzen für neue Anfragen.", "Standardgrenze",
    "Geerbte Grenze verwenden", "Veröffentlichung unbestätigt. Prüfen Sie die ursprüngliche Anfrage.", "Wählen Sie einen zukünftigen Zeitpunkt oder lassen Sie das Feld leer.", "Stufe ändern", "Ohne Zuweisung oder nach Ablauf gilt Stufe 0.",
  ],
  ru: [
    "Бесплатное членство", "Уровень", "Максимальный уровень", "Поиск", "Строк на странице", "Унаследовано от уровня",
    "По умолчанию 100 строк на странице. Отметьте, чтобы увеличить до 101–200 для этого и всех следующих уровней.", "Назначения", "ID пользователя", "Местное время окончания (пусто для бессрочного)", "Укажите новый уровень каждому пользователю выше нового максимума.",
    "История публикаций", "Загрузить как черновик", "Загружаются только уровни и лимиты. Текущие назначения сохранятся.", "Текущая версия", "Проверить изменения",
    "Затронуто явных назначений", "Подтвердить и опубликовать", "Проверьте названия, лимиты и назначения. На следующем уровне лимит не может быть ниже.", "Версия изменилась. Обновите страницу перед правкой.", "Ещё раз проверьте изменения перед публикацией.",
    "Для всех пользователей без назначения или с истёкшим сроком членства будет действовать новый уровень 0.", "Версия опубликована, но обновить данные не удалось. Перезагрузите страницу.", "Отключённые функции",
    "Отменить неопубликованные изменения?", "Введите ID пользователя без назначения.", "Опубликована версия", "Просмотр действителен 10 минут. Новые лимиты действуют для запросов после публикации.", "Базовый лимит",
    "Вернуть наследование", "Публикация не подтверждена. Проверьте исходный запрос.", "Укажите время в будущем или оставьте поле пустым.", "Изменить уровень", "При отсутствии назначения или после истечения срока действует уровень 0.",
  ],
  ko: [
    "무료 회원 관리", "등급", "최고 등급", "검색", "페이지당 한도", "상속한 등급",
    "기본 한도는 페이지당 100개입니다. 선택하면 이 등급과 상위 등급의 한도를 101~200개로 늘릴 수 있습니다.", "사용자 할당", "사용자 ID", "만료 시각(현지 시간, 비우면 무기한)", "새 한도를 초과한 사용자마다 등급을 선택하세요.",
    "게시 기록", "초안으로 불러오기", "등급과 한도만 불러옵니다. 현재 사용자 할당은 유지됩니다.", "현재 버전", "변경 미리 보기",
    "영향받는 개별 할당", "확인 후 게시", "이름, 한도와 할당을 확인하세요. 상위 등급의 한도는 낮출 수 없습니다.", "버전이 변경되었습니다. 다시 불러온 후 편집하세요.", "게시 전에 다시 미리 보세요.",
    "등급이 할당되지 않았거나 만료된 모든 사용자에게 새 0등급이 적용됩니다.", "게시했지만 새로 고침에 실패했습니다. 현재 버전을 다시 불러오세요.", "사용 중지된 기능",
    "게시하지 않은 변경 사항을 버릴까요?", "아직 할당되지 않은 사용자 ID를 입력하세요.", "게시 버전", "미리 보기는 10분간 유효합니다. 게시 후 새 요청에 새 한도가 적용됩니다.", "기본 한도",
    "상속 복원", "게시 결과가 확인되지 않았습니다. 원래 요청을 확인하세요.", "미래 시각을 선택하거나 비워 두세요.", "등급 변경", "할당되지 않았거나 만료된 사용자는 0등급입니다.",
  ],
  bo: [
    "རིན་མེད་ཚོགས་མི་དོ་དམ།", "རིམ་པ།", "རིམ་པ་མཐོ་ཤོས།", "འཚོལ་བ།", "ཤོག་ངོས་རེའི་ཚད།", "རིམ་པ་འདི་ནས་བརྒྱུད།",
    "ཤོག་ངོས་རེའི་ཚད་སྔོན་སྒྲིག་ 100 ཡིན། འདེམས་རྟགས་བཀོད་ན་རིམ་པ་འདི་དང་གོང་མ་ཚང་མར་ 101–200 བར་སྤར་ཆོག", "སྤྱོད་མཁན་བགོ་འགྲེམ།", "སྤྱོད་མཁན་ ID", "དུས་ཚད། ས་གནས་དུས་ཚོད། སྟོང་པར་བཞག་ན་དུས་བཀག་མེད།", "ཚད་གསར་པ་ལས་བརྒལ་བའི་སྤྱོད་མཁན་རེར་རིམ་པ་གསར་པ་འདེམས།",
    "ཁྱབ་བསྒྲགས་ལོ་རྒྱུས།", "ཟིན་བྲིས་སུ་འདྲེན།", "རིམ་པ་དང་ཚད་ཁོ་ན་བླངས་ཏེ་ད་ལྟའི་བགོ་འགྲེམ་ཉར།", "ད་ལྟའི་པར་གཞི།", "འགྱུར་བ་སྔོན་ལྟ།",
    "ཤུགས་རྐྱེན་ཐེབས་པའི་དམིགས་བསལ་བགོ་འགྲེམ།", "གཏན་འཁེལ་དང་ཁྱབ་བསྒྲགས།", "མིང་དང་ཚད། བགོ་འགྲེམ་བཅས་བསྐྱར་བཤེར་བྱེད། གོང་མའི་རིམ་པའི་ཚད་ཆུང་དུ་གཏོང་མི་ཆོག", "པར་གཞི་འགྱུར་འདུག བསྐྱར་འདྲེན་བྱས་ནས་བཟོ་བཅོས་བྱེད།", "ཁྱབ་བསྒྲགས་སྔོན་ལྟ་ཡང་བསྐྱར་བྱེད།",
    "རིམ་པ་མ་བགོས་པ་དང་དུས་ཚད་ཡོལ་བའི་སྤྱོད་མཁན་ཚང་མར་རིམ་པ་ 0 གསར་པ་སྤྱོད་རྒྱུ་ཡིན།", "ཁྱབ་བསྒྲགས་བྱས་ཀྱང་གསར་བརྗེ་མ་ཐུབ། ད་ལྟའི་པར་གཞི་བསྐྱར་འདྲེན་བྱོས།", "སྤྱོད་མཚམས་བཞག་པའི་ནུས་པ།",
    "ཁྱབ་བསྒྲགས་མ་བྱས་པའི་འགྱུར་བ་དོར་རམ།", "ད་དུང་བགོ་མ་བགོ་བྱས་མེད་པའི་སྤྱོད་མཁན་ ID འབྲི།", "ཁྱབ་བསྒྲགས་ཟིན་པའི་པར་གཞི།", "སྔོན་ལྟར་སྐར་མ་ 10 ཡོད། དེ་ནས་རེ་ཞུ་གསར་པར་ཚད་གསར་པ་སྤྱོད།", "ཚད་སྔོན་སྒྲིག",
    "བརྒྱུད་ལེན་བསྐྱར་སྒྲིག", "ཁྱབ་བསྒྲགས་ཀྱི་འབྲས་མ་གསལ། རེ་ཞུ་སྔོན་མ་བསྐྱར་བཤེར་བྱེད།", "མ་འོངས་དུས་ཚོད་འདེམས་སམ་སྟོང་པར་ཞོག", "རིམ་པ་བརྗེ།", "མ་བགོས་པའམ་དུས་ཚད་ཡོལ་ན་རིམ་པ་ 0 ཡིན།",
  ],
};
export const adminMembershipLabels: Record<string, Record<string, string>> =
  Object.fromEntries(Object.entries(rows).map(([locale, row]) => {
    if (row.length !== keys.length) throw new Error("Membership language mismatch: " + locale);
    return [locale, Object.fromEntries(keys.map((key, index) => [key, row[index]]))];
  }));
