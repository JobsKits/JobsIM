// Created by Jobs on 2026年12月30日，星期三.

import { supportLogLabels } from "./SupportLogLabels";

const fields = [
  "scene|login|send|upload|sync|account|rate|server|request|authorize|rpc",
  "last5|last30|last360|today|previous|next|moreFilters|client|version|user|ident",
  "star|unstar|saved|history|remove|none|interval|pause|resetFilters|lookup|userSearch",
  "total|users|services|comparison|groups|records|count|latest|rank|collecting|partial|trend|bars|line",
  "nearby|timeline|gateway|origin|network|report|copyTrace|copyReply|copied|copyFail|related|current",
  "ops|tickets|alerts|create|resolve|resolved|ack|acked|threshold|save|updated|missing|monitor",
  "analysis|fallback|cause|reply|replyAuth|replyRate|replyServer|replyClient|note|session|invalidExtra",
  "http413|replyUpload|http404|replyForbidden|replyOffline|find",
];

const rows: Record<string, string[]> = {
  "zh-CN": [
    "业务场景|登录失败|消息发送失败|上传失败|同步异常|账号异常|请求过多|服务异常|业务请求|身份校验|服务调用",
    "近 5 分钟|近 30 分钟|近 6 小时|今天|上一时段|下一时段|更多筛选|客户端|版本|用户|用户 ID、用户名、昵称或完整国际手机号",
    "收藏查询|取消收藏|我的查询|最近查询|移除|暂无记录|自动刷新|暂停|清除筛选|排查码、诊断码、状态码、服务或业务场景|按用户查",
    "异常总数|涉及用户|异常服务|上一时段|故障汇总|逐条记录|次数|最近发生|服务排行|采集正常|数据可能不完整|异常趋势|柱状图|折线图",
    "前后 5 分钟|请求时间线|网关|业务服务|网络异常|客户端自报|复制排查码|复制回复|已复制|无法复制，请手动选择文本|相邻操作|当前请求",
    "工单与告警|技术工单|异常告警|提交工单|标为已解决|已解决|确认告警|已确认|各服务 5 分钟内的 5xx 告警阈值，0 为关闭|保存|已更新|记录已过期或不可用|查看服务监控",
    "AI 辅助分析|本地规则建议|可能原因|建议回复|请重新登录后重试，如仍有问题，请提供排查码。|操作较频繁，请稍候再试。|服务暂时不可用，请稍后重试。如仍有问题，请提供排查码。|请检查操作内容及应用版本，重试后仍有问题请提供排查码。|仅供参考，请核实后再处理。|仅本页保留|请检查客户端版本或用户条件。",
    "请求内容过大|文件过大，请压缩文件或选择更小的文件后重新上传。|资源不存在或已移除|访问受限，请核实当前账号是否有权限。|请检查网络连接，恢复后再试。|快速搜索",
  ],
  "zh-TW": [
    "業務情境|登入失敗|訊息傳送失敗|上傳失敗|同步異常|帳號異常|請求過多|服務異常|業務請求|身分驗證|服務呼叫",
    "近 5 分鐘|近 30 分鐘|近 6 小時|今天|上一時段|下一時段|更多篩選|用戶端|版本|使用者|使用者 ID、帳號、暱稱或完整國際手機號碼",
    "收藏查詢|取消收藏|我的查詢|最近查詢|移除|暫無紀錄|自動重新整理|暫停|清除篩選|排查碼、診斷碼、狀態碼、服務或業務情境|依使用者查詢",
    "異常總數|涉及使用者|異常服務|上一時段|故障彙總|逐筆紀錄|次數|最近發生|服務排行|收集正常|資料可能不完整|異常趨勢|長條圖|折線圖",
    "前後 5 分鐘|請求時間軸|閘道|業務服務|網路異常|用戶端回報|複製排查碼|複製回覆|已複製|無法複製，請手動選取文字|相鄰操作|目前請求",
    "工單與警示|技術工單|異常警示|提交工單|標為已解決|已解決|確認警示|已確認|各服務 5 分鐘內的 5xx 警示門檻，0 為關閉|儲存|已更新|紀錄已過期或無法使用|查看服務監控",
    "AI 輔助分析|本機規則建議|可能原因|建議回覆|請重新登入，若問題持續請提供排查碼。|操作頻繁，請稍後再試。|服務暫時無法使用，請稍後重試。若問題持續請提供排查碼。|請確認操作內容與應用程式版本。若問題持續請提供排查碼。|僅供參考，請先核實。|僅保留於此頁|請檢查版本或使用者條件。",
    "請求內容過大|檔案過大，請壓縮或選擇較小的檔案再上傳。|資源不存在或已移除|存取受限，請確認目前帳號的權限。|請檢查網路連線，恢復後再試。|快速搜尋",
  ],
  en: [
    "Scenario|Sign-in failed|Message failed|Upload failed|Sync issue|Account issue|Too many requests|Service error|Request|Access check|Service call",
    "Last 5 minutes|Last 30 minutes|Last 6 hours|Today|Previous period|Next period|More filters|Client|Version|User|User ID, username, nickname or full international phone number",
    "Save search|Unsave|My searches|Recent searches|Remove|No records|Auto-refresh|Pause|Clear filters|Trace ID, diagnostic code, HTTP status, service or scenario|Find user",
    "Total errors|Users affected|Services affected|Previous period|Grouped issues|Events|Count|Last seen|Top services|Collecting|Data may be incomplete|Error trend|Bars|Line",
    "±5 minutes|Request timeline|Gateway|Service|Network error|Client report|Copy trace ID|Copy reply|Copied|Select and copy the text manually|Nearby activity|This request",
    "Tickets & alerts|Support tickets|Alerts|Create ticket|Resolve|Resolved|Acknowledge|Acknowledged|5xx alerts per service over 5 minutes. Set 0 to disable.|Save|Updated|Record expired or unavailable|Service monitor",
    "AI analysis|Local guidance|Possible cause|Suggested reply|Please sign in again. If the issue continues, send us the trace ID.|Please wait a moment and try again.|The service is temporarily unavailable. Please retry later and share the trace ID if the issue persists.|Check the input and app version. If the issue persists, share the trace ID.|Verify this suggestion before acting.|This page only|Check the client version or user filter.",
    "Request too large|Compress the file or choose a smaller one before uploading again.|Resource missing or removed|Access is restricted. Check your account permissions.|Check your connection and retry when online.|Quick search",
  ],
  ja: [
    "操作|ログイン失敗|送信失敗|アップロード失敗|同期エラー|アカウント異常|リクエスト過多|サービス異常|リクエスト|認証確認|サービス呼び出し",
    "直近 5 分|直近 30 分|直近 6 時間|今日|前の期間|次の期間|詳細条件|クライアント|バージョン|ユーザー|ユーザー ID、アカウント名、ニックネーム、国番号付き電話番号",
    "検索を保存|保存を解除|保存済み検索|検索履歴|削除|記録なし|自動更新|停止|条件をクリア|トレース ID、診断コード、ステータス、サービス、操作|ユーザー検索",
    "異常件数|対象ユーザー|対象サービス|前の期間|障害の集計|個別記録|件数|最終発生|サービス別|収集中|データ欠落の可能性|異常の推移|棒グラフ|折れ線",
    "前後 5 分|処理の時系列|ゲートウェイ|サービス|通信障害|クライアント報告|トレース ID をコピー|返信をコピー|コピーしました|手動でコピーしてください|前後の操作|このリクエスト",
    "チケットと通知|サポートチケット|アラート|チケット作成|解決済みにする|解決済み|確認|確認済み|サービス別に 5 分間の 5xx 件数を設定。0 で無効。|保存|更新しました|期限切れか利用できません|サービス監視",
    "AI 分析|ルールに基づく案内|考えられる原因|返信例|再ログイン後も問題が続く場合はトレース ID をお知らせください。|少し待って再試行してください。|現在サービスを利用できません。再試行後も問題が続く場合はトレース ID をお知らせください。|入力内容とアプリのバージョンをご確認のうえ、改善しない場合はトレース ID をお知らせください。|内容を確認してから対処してください。|このページのみ|バージョンまたはユーザー条件を確認してください。",
    "リクエストが大きすぎます|ファイルを圧縮するか、小さいファイルを選んで再度アップロードしてください。|対象が存在しないか削除されました|アクセスが制限されています。アカウントの権限を確認してください。|ネットワーク接続を確認し、復旧後に再試行してください。|クイック検索",
  ],
  fr: [
    "Situation|Échec de connexion|Échec d’envoi|Échec du transfert|Erreur de synchro|Erreur de compte|Trop de requêtes|Panne du service|Requête|Authentification|Appel de service",
    "5 dernières minutes|30 dernières minutes|6 dernières heures|Aujourd’hui|Période précédente|Période suivante|Plus de filtres|Client|Version|Utilisateur|ID, identifiant, surnom ou téléphone international",
    "Enregistrer la recherche|Retirer des favoris|Mes recherches|Recherches récentes|Retirer|Aucun élément|Actualisation auto|Pause|Effacer les filtres|Trace, diagnostic, statut HTTP, service ou situation|Chercher un utilisateur",
    "Total des erreurs|Utilisateurs touchés|Services touchés|Période précédente|Incidents groupés|Événements|Nombre|Dernier cas|Services en tête|Collecte active|Données potentiellement incomplètes|Tendance|Barres|Courbe",
    "±5 minutes|Chronologie|Passerelle|Service|Erreur réseau|Signalement client|Copier l’ID de trace|Copier la réponse|Copié|Copiez le texte manuellement|Activité proche|Cette requête",
    "Tickets et alertes|Tickets|Alertes|Créer un ticket|Résoudre|Résolu|Acquitter|Acquittée|Seuil 5xx par service sur 5 minutes. 0 désactive les alertes.|Enregistrer|Mis à jour|Élément expiré ou indisponible|Suivi des services",
    "Analyse IA|Conseils locaux|Cause possible|Réponse proposée|Reconnectez-vous. Si le problème persiste, indiquez l’ID de trace.|Réessayez dans un instant.|Service momentanément indisponible. Réessayez plus tard et indiquez l’ID de trace si nécessaire.|Vérifiez la saisie et la version. Si le problème persiste, indiquez l’ID de trace.|À vérifier avant toute action.|Sur cette page uniquement|Vérifiez la version ou le filtre utilisateur.",
    "Requête trop volumineuse|Compressez le fichier ou choisissez-en un plus petit avant de réessayer.|Ressource absente ou supprimée|Accès limité. Vérifiez les droits de votre compte.|Vérifiez la connexion puis réessayez une fois en ligne.|Recherche rapide",
  ],
  es: [
    "Situación|Error de acceso|Error de envío|Error de carga|Error de sincronización|Error de cuenta|Demasiadas solicitudes|Error de servicio|Solicitud|Autorización|Llamada al servicio",
    "Últimos 5 minutos|Últimos 30 minutos|Últimas 6 horas|Hoy|Intervalo anterior|Intervalo siguiente|Más filtros|Cliente|Versión|Usuario|ID, usuario, apodo o teléfono internacional",
    "Guardar búsqueda|Quitar de favoritos|Mis búsquedas|Recientes|Quitar|Sin registros|Actualización auto.|Pausa|Borrar filtros|ID de rastreo, diagnóstico, estado, servicio o situación|Buscar usuario",
    "Total de errores|Usuarios afectados|Servicios afectados|Intervalo anterior|Incidentes agrupados|Eventos|Cantidad|Último evento|Servicios principales|Recopilando|Puede que falten datos|Tendencia|Barras|Línea",
    "±5 minutos|Cronología|Puerta de enlace|Servicio|Fallo de red|Informe del cliente|Copiar ID de rastreo|Copiar respuesta|Copiado|Copia el texto manualmente|Actividad cercana|Solicitud actual",
    "Tickets y alertas|Tickets de soporte|Alertas|Crear ticket|Resolver|Resuelto|Confirmar|Confirmada|Umbral 5xx por servicio en 5 minutos. 0 desactiva las alertas.|Guardar|Actualizado|Registro caducado o no disponible|Monitor de servicios",
    "Análisis de IA|Ayuda local|Posible causa|Respuesta sugerida|Vuelve a iniciar sesión. Si persiste el problema, envía el ID de rastreo.|Espera un momento y vuelve a intentarlo.|Servicio no disponible. Reinténtalo más tarde y envía el ID de rastreo si el problema persiste.|Revisa los datos y la versión. Si persiste el problema, envía el ID de rastreo.|Verifica la sugerencia antes de actuar.|Solo esta página|Revisa la versión o el usuario.",
    "Solicitud demasiado grande|Comprima el archivo o elija uno más pequeño y vuelva a subirlo.|Recurso ausente o eliminado|Acceso restringido. Compruebe los permisos de su cuenta.|Compruebe la conexión y vuelva a intentarlo cuando esté en línea.|Búsqueda rápida",
  ],
  de: [
    "Vorgang|Anmeldung fehlgeschlagen|Sendefehler|Upload fehlgeschlagen|Synchronisationsfehler|Kontoproblem|Zu viele Anfragen|Dienstfehler|Anfrage|Berechtigung|Dienstaufruf",
    "Letzte 5 Minuten|Letzte 30 Minuten|Letzte 6 Stunden|Heute|Vorheriger Zeitraum|Nächster Zeitraum|Mehr Filter|Client|Version|Benutzer|ID, Benutzername, Spitzname oder internationale Rufnummer",
    "Suche speichern|Entfernen|Meine Suchen|Letzte Suchen|Löschen|Keine Einträge|Auto-Aktualisierung|Pause|Filter löschen|Trace-ID, Diagnosecode, Status, Dienst oder Vorgang|Benutzer suchen",
    "Fehler gesamt|Betroffene Benutzer|Betroffene Dienste|Vorheriger Zeitraum|Fehlergruppen|Ereignisse|Anzahl|Letztes Auftreten|Häufigste Dienste|Erfassung aktiv|Daten evtl. unvollständig|Fehlerverlauf|Balken|Linie",
    "±5 Minuten|Zeitlicher Ablauf|Gateway|Dienst|Netzwerkfehler|Clientmeldung|Trace-ID kopieren|Antwort kopieren|Kopiert|Text manuell kopieren|Zeitnahe Vorgänge|Diese Anfrage",
    "Tickets und Alarme|Supporttickets|Alarme|Ticket erstellen|Lösen|Gelöst|Bestätigen|Bestätigt|5xx-Grenzwert pro Dienst in 5 Minuten. 0 schaltet Alarme aus.|Speichern|Aktualisiert|Eintrag nicht verfügbar|Dienstüberwachung",
    "KI-Analyse|Lokale Hinweise|Mögliche Ursache|Antwortvorschlag|Bitte erneut anmelden. Bei weiteren Problemen die Trace-ID angeben.|Bitte kurz warten und erneut versuchen.|Dienst derzeit nicht verfügbar. Bitte später versuchen und ggf. die Trace-ID senden.|Eingabe und Version prüfen. Bei weiteren Problemen die Trace-ID senden.|Hinweise vorab prüfen.|Nur auf dieser Seite|Version oder Benutzerfilter prüfen.",
    "Anfrage zu groß|Komprimieren Sie die Datei oder laden Sie eine kleinere Datei hoch.|Ressource fehlt oder wurde entfernt|Zugriff beschränkt. Prüfen Sie Ihre Kontoberechtigungen.|Überprüfen Sie Ihre Verbindung und versuchen Sie es erneut.|Schnellsuche",
  ],
  ru: [
    "Сценарий|Ошибка входа|Ошибка отправки|Ошибка загрузки|Сбой синхронизации|Проблема с аккаунтом|Много запросов|Сбой сервиса|Запрос|Авторизация|Вызов сервиса",
    "Последние 5 минут|Последние 30 минут|Последние 6 часов|Сегодня|Предыдущий период|Следующий период|Ещё фильтры|Клиент|Версия|Пользователь|ID, имя пользователя, псевдоним или международный номер",
    "Сохранить поиск|Убрать из избранного|Мои запросы|Недавние запросы|Удалить|Нет записей|Автообновление|Пауза|Сбросить фильтры|ID трассировки, диагностика, статус, сервис или сценарий|Найти пользователя",
    "Всего ошибок|Пользователи|Сервисы|Предыдущий период|Сводка сбоев|События|Количество|Последний случай|По сервисам|Сбор активен|Данные могут быть неполными|Динамика|Столбцы|Линия",
    "±5 минут|Хронология|Шлюз|Сервис|Ошибка сети|Отчёт клиента|Копировать ID|Копировать ответ|Скопировано|Скопируйте вручную|Соседние события|Этот запрос",
    "Заявки и оповещения|Заявки|Оповещения|Создать заявку|Решить|Решено|Подтвердить|Подтверждено|Порог 5xx для сервиса за 5 минут. 0 отключает оповещения.|Сохранить|Обновлено|Запись недоступна|Мониторинг",
    "Анализ ИИ|Локальные рекомендации|Возможная причина|Вариант ответа|Войдите повторно. Если ошибка осталась, пришлите ID трассировки.|Подождите немного и повторите попытку.|Сервис временно недоступен. Попробуйте позже и при необходимости пришлите ID трассировки.|Проверьте данные и версию приложения. Если ошибка осталась, пришлите ID трассировки.|Проверьте рекомендации перед применением.|Только на этой странице|Проверьте версию или фильтр пользователя.",
    "Слишком большой запрос|Сожмите файл или выберите файл меньшего размера и загрузите снова.|Ресурс отсутствует или удалён|Доступ ограничен. Проверьте права своей учётной записи.|Проверьте подключение и повторите попытку после восстановления связи.|Быстрый поиск",
  ],
  ko: [
    "상황|로그인 실패|메시지 전송 실패|업로드 실패|동기화 오류|계정 오류|요청 초과|서비스 오류|요청|권한 확인|서비스 호출",
    "최근 5분|최근 30분|최근 6시간|오늘|이전 기간|다음 기간|추가 필터|클라이언트|버전|사용자|사용자 ID, 계정명, 별명 또는 국제 전화번호",
    "검색 저장|저장 해제|내 검색|최근 검색|삭제|기록 없음|자동 새로고침|일시 정지|필터 초기화|추적 ID, 진단 코드, 상태, 서비스 또는 상황|사용자 검색",
    "전체 오류|영향받은 사용자|영향받은 서비스|이전 기간|오류 요약|개별 기록|횟수|최근 발생|서비스 순위|수집 중|데이터가 누락될 수 있음|오류 추이|막대|선",
    "전후 5분|요청 타임라인|게이트웨이|서비스|네트워크 오류|클라이언트 보고|추적 ID 복사|답변 복사|복사됨|직접 복사하세요|인접 작업|현재 요청",
    "티켓 및 알림|지원 티켓|오류 알림|티켓 생성|해결 처리|해결됨|확인|확인됨|서비스별 5분 동안의 5xx 알림 기준. 0이면 해제됩니다.|저장|업데이트됨|기록을 사용할 수 없음|서비스 모니터링",
    "AI 분석|로컬 규칙 안내|가능한 원인|답변 예시|다시 로그인해 주세요. 문제가 계속되면 추적 ID를 알려주세요.|잠시 후 다시 시도해 주세요.|일시적으로 이용할 수 없습니다. 나중에 재시도 후 문제가 계속되면 추적 ID를 알려주세요.|입력 내용과 앱 버전을 확인하고 문제가 계속되면 추적 ID를 알려주세요.|확인 후 처리하세요.|이 페이지에서만 유지|버전이나 사용자 조건을 확인하세요.",
    "요청 크기 초과|파일을 압축하거나 더 작은 파일을 선택해 다시 업로드하세요.|대상이 없거나 삭제됨|접근이 제한되었습니다. 계정 권한을 확인하세요.|인터넷 연결이 복구되면 다시 시도하세요.|빠른 검색",
  ],
  bo: [
    "ལས་སྒོ།|ནང་འཛུལ་ཕམ།|འཕྲིན་གཏོང་ཕམ།|ཡར་སྐྱེལ་ཕམ།|མཉམ་སྒྲིག་ནོར།|རྩིས་ཐོ་ནོར།|རེ་ཞུ་མང་དྲགས།|ཞབས་ཞུ་ནོར།|རེ་ཞུ།|དབང་ཆ་ཞིབ་བཤེར།|ཞབས་ཞུ་འབོད་པ།",
    "སྐར་མ་ 5 ནང་།|སྐར་མ་ 30 ནང་།|ཆུ་ཚོད་ 6 ནང་།|དེ་རིང་།|སྔ་མ།|རྗེས་མ།|འདེམས་སྒྲུག་གཞན།|སྤྱོད་མཁན་ཕྱོགས།|པར་གཞི།|སྤྱོད་མཁན།|ID མིང་ངམ་རྒྱལ་སྤྱིའི་ཁ་པར་ཨང་།",
    "འཚོལ་ཞིབ་ཉར།|ཉར་བ་མེད་པ་བཟོ།|ངའི་འཚོལ་ཞིབ།|ཉེ་བའི་འཚོལ་ཞིབ།|བསུབ།|ཐོ་མེད།|རང་འགུལ་གསར་བརྗེ།|མཚམས་འཇོག|འདེམས་སྒྲུག་བསུབ།|ID བརྟག་དཔྱད་ཨང་དང་ཞབས་ཞུ།|སྤྱོད་མཁན་འཚོལ།",
    "ནོར་བ་བསྡོམས།|སྤྱོད་མཁན།|ཞབས་ཞུ།|སྔ་མ།|སྐྱོན་བསྡོམས།|ཟིན་ཐོ།|ཐེངས།|མཐའ་མ།|ཞབས་ཞུ་རིམ་པ།|སྡུད་བཞིན་པ།|གཞི་གྲངས་མི་ཚང་།|སྐྱོན་གྱི་འཕེལ་ཚུལ།|ཀ་ཐིག|ཐིག་རིས།",
    "སྔ་རྗེས་སྐར་མ་ 5|རེ་ཞུའི་རིམ་པ།|སྒོ་འཕར།|ཞབས་ཞུ།|དྲ་རྒྱའི་སྐྱོན།|སྤྱོད་མཁན་གྱི་སྙན་ཞུ།|ID འདྲ་བཤུས།|ལན་འདྲ་བཤུས།|འདྲ་བཤུས་ཟིན།|ལག་པས་འདྲ་བཤུས་གནང་།|ཉེ་བའི་བྱ་བ།|ད་ལྟའི་རེ་ཞུ།",
    "ལས་ཐོ་དང་བརྡ་གཏོང་།|ལས་ཐོ།|ཉེན་བརྡ།|ལས་ཐོ་བཟོ།|ཐག་གཅོད།|ཐག་བཅད་ཟིན།|ངོས་ལེན།|ངོས་ལེན་ཟིན།|ཞབས་ཞུ་རེ་། སྐར་མ་ 5 ནང་ 5xx གྲངས། 0 ནི་ཁ་བརྒྱབ་པ།|ཉར།|གསར་བརྗེ་ཟིན།|ཐོ་མེད།|ཞབས་ཞུ་ལྟ་ཞིབ།",
    "AI དབྱེ་ཞིབ།|ས་གནས་ཀྱི་གྲོས་འགོ།|རྒྱུ་མཚན།|ལན་གྲོས།|སླར་ནང་འཛུལ་གནང་། སྐྱོན་ཡོད་ན་ ID གནང་།|ཅུང་སྒུག་ནས་སླར་ཚོད་གནང་།|ཞབས་ཞུ་གནས་སྐབས་སྤྱོད་མི་ཐུབ། སྐྱོན་ཡོད་ན་ ID གནང་།|ནང་དོན་དང་པར་གཞི་ཞིབ་བཤེར་གནང་། སྐྱོན་ཡོད་ན་ ID གནང་།|ཞིབ་བཤེར་བྱས་ནས་བྱས་དགོས།|འདིར་མ་གཏོགས་མི་ཉར།|པར་གཞི་དང་སྤྱོད་མཁན་ཞིབ་བཤེར་གནང་།",
    "རེ་ཞུ་ཆེ་དྲགས།|ཡིག་ཆ་ཆུང་དུ་བཏང་ནས་ཡང་བསྐྱར་ཡར་སྐྱེལ་བྱོས།|དགོས་པའི་ཆ་འཕྲིན་མི་འདུག|རྩིས་ཐོའི་དབང་ཆ་ཞིབ་བཤེར་བྱོས།|དྲ་རྒྱ་སླར་གསོ་བྱས་རྗེས་ཡང་བསྐྱར་ཚོད་ལྟ་བྱོས།|མྱུར་འཚོལ།",
  ],
};

export function logWords(locale: string): Record<string, string> {
  const labels = { ...(supportLogLabels[locale] ?? supportLogLabels.en) };
  const text = rows[locale] ?? rows.en;
  fields.forEach((group, index) => {
    const values = text[index].split("|");
    group.split("|").forEach((key, i) => { labels[key] = values[i]; });
  });
  return labels;
}
