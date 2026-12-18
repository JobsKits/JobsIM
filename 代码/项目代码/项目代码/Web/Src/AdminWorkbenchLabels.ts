// Created by Jobs on 2026年12月18日，星期五.

const keys = "workbench|collapseMenu|expandMenu|deskQuick|deskSearch|deskUsers|deskOnline|deskOffline|deskMonitor|deskUpdated|deskUnavailable|deskNoMatch|deskHealthy|deskOverloaded|deskFailed|deskUnknown|deskLatency|deskHttp|deskTimeout|deskDatabase|deskPool|deskStream|deskSlow|deskFilter|deskAll|deskAlerts|deskClear|deskPolling".split("|");
const rows = {
  "zh-CN": "工作台|收起菜单|展开菜单|快捷入口|搜索后台功能或服务|注册人数|在线|离线|微服务监控|更新于|暂时无法获取数据|未找到匹配项|正常|超载|故障|未知|响应|服务响应异常|探测超时|数据库异常|连接池繁忙|消息流异常|响应缓慢|服务筛选|全部|告警|清除搜索|每 5 秒刷新",
  "zh-TW": "工作台|收合選單|展開選單|快速入口|搜尋後台功能或服務|註冊人數|線上|離線|微服務監控|更新於|暫時無法取得資料|找不到相符項目|正常|超載|故障|未知|回應|服務回應異常|探測逾時|資料庫異常|連線池忙碌|訊息流異常|回應緩慢|篩選服務|全部|警示|清除搜尋|每 5 秒更新",
  "en": "Dashboard|Collapse menu|Expand menu|Shortcuts|Search tools or services|Registered users|Online|Offline|Service health|Updated|Data unavailable|No matches|Healthy|Overloaded|Failed|Unknown|Response|Service error|Probe timeout|Database error|Pool busy|Stream error|Slow response|Filter services|All|Alerts|Clear search|Every 5 seconds",
  "ja": "ダッシュボード|メニューを閉じる|メニューを開く|ショートカット|機能やサービスを検索|登録者数|オンライン|オフライン|サービス監視|更新|データを取得できません|該当なし|正常|過負荷|障害|不明|応答|応答エラー|タイムアウト|データベース障害|接続プールの混雑|ストリーム障害|応答遅延|サービスの絞り込み|すべて|警告|検索をクリア|5 秒ごとに更新",
  "fr": "Tableau de bord|Réduire le menu|Ouvrir le menu|Raccourcis|Rechercher un outil ou un service|Comptes inscrits|En ligne|Hors ligne|État des services|Mise à jour|Données indisponibles|Aucun résultat|Normal|Surcharge|Échec|Inconnu|Réponse|Erreur du service|Délai dépassé|Erreur de base|Pool saturé|Erreur de flux|Réponse lente|Filtrer les services|Tous|Alertes|Effacer la recherche|Toutes les 5 s",
  "es": "Panel|Contraer menú|Abrir menú|Accesos rápidos|Buscar funciones o servicios|Usuarios registrados|En línea|Sin conexión|Estado de servicios|Actualizado|Datos no disponibles|Sin resultados|Normal|Sobrecarga|Fallo|Desconocido|Respuesta|Error de servicio|Tiempo agotado|Error de base de datos|Conexiones ocupadas|Error de flujo|Respuesta lenta|Filtrar servicios|Todos|Alertas|Borrar búsqueda|Cada 5 s",
  "de": "Übersicht|Menü einklappen|Menü ausklappen|Schnellzugriff|Funktionen oder Dienste suchen|Registrierte Nutzer|Online|Offline|Dienststatus|Aktualisiert|Daten nicht verfügbar|Keine Treffer|Normal|Überlastet|Ausfall|Unbekannt|Antwort|Dienstfehler|Zeitüberschreitung|Datenbankfehler|Pool ausgelastet|Streamfehler|Langsame Antwort|Dienste filtern|Alle|Warnungen|Suche löschen|Alle 5 Sekunden",
  "ru": "Обзор|Свернуть меню|Развернуть меню|Быстрый доступ|Найти функцию или службу|Зарегистрировано|В сети|Не в сети|Состояние служб|Обновлено|Данные недоступны|Совпадений нет|В норме|Перегрузка|Сбой|Неизвестно|Отклик|Ошибка службы|Время истекло|Ошибка базы|Пул занят|Ошибка потока|Медленный ответ|Фильтр служб|Все|Оповещения|Очистить поиск|Каждые 5 с",
  "ko": "대시보드|메뉴 접기|메뉴 펼치기|바로가기|기능 또는 서비스 검색|가입자 수|온라인|오프라인|서비스 모니터링|업데이트|데이터 사용 불가|검색 결과 없음|정상|과부하|오류|알 수 없음|응답|서비스 오류|시간 초과|데이터베이스 오류|연결 풀 사용 중|스트림 오류|응답 지연|서비스 필터|전체|경고|검색 지우기|5초마다 갱신",
  "bo": "ལས་སྟེགས།|དཀར་ཆག་བསྡུ།|དཀར་ཆག་འགྲེམ།|མྱུར་འཇུག|བྱེད་ནུས་དང་ཞབས་ཞུ་འཚོལ།|ཐོ་འགོད་མི་གྲངས།|དྲ་ཐོག|དྲ་བྲལ།|ཞབས་ཞུ་ལྟ་ཞིབ།|གསར་སྒྱུར།|གཞི་གྲངས་མི་འདུག|རྙེད་མ་སོང་།|རྒྱུན་ལྡན།|ཁུར་ལྕི།|སྐྱོན།|མི་ཤེས།|ལན།|སྦྲེལ་མི་ཐུབ།|དུས་ཚོད་ཡོལ།|གཞི་མཛོད་ནོར།|སྦྲེལ་མཐུད་བྲེལ།|རྒྱུན་ནོར།|ལན་དལ།|ཞབས་ཞུ་འདེམས།|ཚང་མ།|ཉེན་བརྡ།|འཚོལ་བ་སུབ།|སྐར་ཆ་༥ རེར།"
};

export const workbenchLabels: Record<string, Record<string, string>> = Object.fromEntries(
  Object.entries(rows).map(([locale, row]) => {
    const values = row.split("|");
    return [locale, Object.fromEntries(keys.map((key, index) => [key, values[index]]))];
  }),
);
