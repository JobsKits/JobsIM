export const languages = {
  'zh-Hans': '🇨🇳 简体中文', 'zh-Hant': '🇨🇳 繁體中文', bo: '🇨🇳 བོད་ཡིག',
  en: '🇬🇧 English', ja: '🇯🇵 日本語', fr: '🇫🇷 Français', es: '🇪🇸 Español',
  de: '🇩🇪 Deutsch', ru: '🇷🇺 Русский', ko: '🇰🇷 한국어'
}

export function preferred(list) {
  for (const tag of list) {
    const {language, script, region} = new Intl.Locale(tag)
    if (language === 'zh') return (script ? script === 'Hant' : ['TW','HK','MO'].includes(region)) ? 'zh-Hant' : 'zh-Hans'
    if (Object.hasOwn(languages, language)) return language
  }
  return 'en'
}

const keys = [
  'quick versions results product one three summary',
  'note job receipt model steps copy copied manual comment',
  'limits core engine format platform bridge state local pending sim compile tabs site',
  'theme language system light dark glass top bottom',
  'refresh empty offline current scope preview',
  'impl first send rate rows errors failure short report plain warm cold attempts'
].join(' ').split(' ')

const labels = {
  'zh-Hans': [
    '快速接入|数据库与版本|压测对比|跨端移动数据库原型|一次提交|三份记录|离线保存笔记时，把正文、待同步任务和回执写入同一个 SQLite 事务。重开后，用原操作 ID 核对结果。',
    '笔记|待同步任务|回执|切换当前记录，左右方向键旋转模型|通过 C ABI 传入 UTF-8 请求。先打开测试库，再提交批次。每次调用都要检查结果并释放返回值，最后关闭库。|复制|已复制|请手动复制|检查并复制结果',
    '原型使用明文测试库。请勿写入真实用户数据。|共享核心|随包引擎|库格式|平台|桥接|验证范围|本地原型|真机待验证|arm64 模拟器通过|arm64 交叉编译通过|Chrome 159 跨标签页通过|本站只保存主题和语言偏好，读取公开测评文件。无聊天库访问。',
    '主题|语言|跟随系统|白天|黑夜|液态玻璃|回到顶部|到底部',
    '检查更新|尚未测评|更新失败，请检查网络或报告完整性。|已核对批次|首屏与补拉时入队耗时越低越好，持续写入吞吐量越高越好。只比较同一设备和配置下的结果。|离线预览。请通过 HTTPS 查看正式报告。',
    '实现|首屏|补拉时入队|持续写入中位数|条|错误率|正确性未通过|成功样本不足 20 个|原始报告|明文|热启动|冷启动|每项样本'
  ],
  'zh-Hant': [
    '快速接入|資料庫與版本|壓測比較|跨平台行動資料庫原型|一次提交|三筆紀錄|離線儲存筆記時，將本文、待同步工作和回執寫入同一個 SQLite 交易。重新開啟後，用原操作 ID 核對結果。',
    '筆記|待同步工作|回執|切換紀錄，左右方向鍵旋轉模型|透過 C ABI 傳入 UTF-8 請求。開啟測試資料庫後提交批次。每次呼叫都要檢查結果並釋放回傳值，最後關閉資料庫。|複製|已複製|請手動複製|檢查並複製結果',
    '原型使用明文測試資料庫。請勿寫入真實使用者資料。|共享核心|內建引擎|資料庫格式|平台|橋接|驗證範圍|本地原型|實機待驗證|arm64 模擬器通過|arm64 交叉編譯通過|Chrome 159 跨分頁通過|本站只儲存主題和語言偏好，讀取公開測評檔案，不存取聊天資料庫。',
    '主題|語言|跟隨系統|白天|黑夜|液態玻璃|回到頂部|到底部',
    '檢查更新|尚未測評|更新失敗，請檢查網路或報告完整性。|已核對批次|首屏與補拉時入列耗時愈低愈好，持續寫入吞吐量愈高愈好。只比較同一裝置和設定的結果。|離線預覽。請透過 HTTPS 查看正式報告。',
    '實作|首屏|補拉時入列|持續寫入中位數|筆|錯誤率|正確性未通過|成功樣本不足 20 個|原始報告|明文|熱啟動|冷啟動|各項樣本'
  ],
  en: [
    'Quick start|Database versions|Benchmarks|Cross-platform mobile database prototype|One commit|Three records|Save a note offline with its sync task and receipt in a single SQLite transaction. Reopen the database and check the original operation ID.',
    'Note|Sync task|Receipt|Select the next record. Use arrow keys to rotate.|Send UTF-8 requests via the C ABI. Open a test database and submit a batch. Check and free each result, then close the database.|Copy|Copied|Copy manually|Check and copy the result',
    'This prototype stores test data in plain text. Keep real user data out.|Shared core|Bundled engine|File format|Platform|Bridge|Verification|Local prototype|Device tests pending|arm64 simulator passed|arm64 cross-build passed|Cross-tab tests passed in Chrome 159|This site stores only theme and language preferences. It reads public reports and has no access to chats.',
    'Theme|Language|System|Light|Dark|Liquid glass|Back to top|Go to bottom',
    'Check for updates|No benchmarks yet|Update failed. Check connection and report integrity.|Verified batch|Lower times are better for the first page and for enqueueing during catch-up. Higher throughput is better. Compare only identical devices and settings.|Offline preview. Use HTTPS to view published reports.',
    'Implementation|First page|Enqueue during sync|Median throughput|rows|Error rate|Correctness check failed|Under 20 successful samples|Raw report|Plain text|Warm|Cold|Attempts per metric'
  ],
  bo: [
    'མགྱོགས་མྱུར་སྦྲེལ།|གཞི་གྲངས་མཛོད་དང་པར་གཞི།|ཚོད་ལྟ་བསྡུར་བ།|འགུལ་བདེའི་གཞི་གྲངས་མཛོད་ཚོད་ལྟ།|ཐེངས་གཅིག་ཕུལ།|ཟིན་ཐོ་གསུམ།|དྲ་མེད་སྐབས་ཟིན་བྲིས་དང་དུས་མཉམ་ལས་ཀ འབྱོར་འཛིན་བཅས་ SQLite ནང་མཉམ་དུ་ཉར། ཡང་བསྐྱར་ཁ་ཕྱེ་ནས་སྔར་གྱི་ ID ཡིས་ཞིབ་བཤེར་བྱོས།',
    'ཟིན་བྲིས།|དུས་མཉམ་ལས་ཀ|འབྱོར་འཛིན།|ཟིན་ཐོ་བརྗེ་བ། མདའ་རྟགས་ཀྱིས་སྐོར།|C ABI བརྒྱུད་ UTF-8 རེ་ཞུ་གཏོང་། ཚོད་ལྟའི་མཛོད་ཁ་ཕྱེ་ནས་མཉམ་དུ་ཕུལ། མཇུག་འབྲས་རེ་རེ་ཞིབ་བཤེར་དང་གློད་རྗེས་མཛོད་ཁ་རྒྱག|འདྲ་བཤུས།|བཤུས་ཟིན།|ལག་བཤུས་བྱོས།|ཞིབ་བཤེར་དང་འདྲ་བཤུས་བྱོས།',
    'ཚོད་ལྟའི་མཛོད་ལ་གསང་སྡོམ་མེད། སྤྱོད་མཁན་གྱི་དངོས་གྲངས་མ་འབྲི།|ཐུན་མོང་སྙིང་པོ།|ནང་འཇུག་འཕྲུལ་ཆས།|མཛོད་རྣམ་གཞག|སྟེགས་བུ།|སྦྲེལ་ཟམ།|ཞིབ་བཤེར།|རང་སའི་དཔེ།|འཕྲུལ་ཆས་ལ་ཚོད་ལྟ་བྱ་རྒྱུ།|arm64 ལད་ཟློས་ཚོད་ལྟ་འཕྲོད།|arm64 སྒྲིག་སྒྱུར་ལེགས་གྲུབ།|Chrome 159 ཤོག་བྱང་བར་གྱི་ཚོད་ལྟ་འཕྲོད།|དྲ་ཚིགས་འདིས་ཚོན་དང་སྐད་ཡིག་འདེམས་ཚུལ་ཁོ་ན་ཉར། སྤྱི་བསྒྲགས་སྙན་ཞུ་ཀློག་གི་ཡོད། གླེང་མོལ་མཛོད་མི་ཀློག',
    'བརྗོད་གཞི།|སྐད་ཡིག|མ་ལག་རྗེས་འབྲང་།|ཉིན།|མཚན།|གཤེར་ཤེལ།|རྩེར་ལོག|མཐིལ་ལ་འགྲོ།',
    'གསར་བསྒྱུར་བཤེར།|ད་དུང་ཚོད་ལྟ་མ་བྱས།|གསར་བསྒྱུར་མ་ཐུབ། དྲ་བ་དང་སྙན་ཞུ་བཤེར།|ཞིབ་བཤེར་ཚར་བའི་སྐོར།|ཤོག་ངོས་དང་པོ་དང་རུ་སྒྲིག་དུས་ཐུང་ན་བཟང་། འབྲི་ཚད་མཐོ་ན་བཟང་། ཆ་རྐྱེན་གཅིག་པར་བསྡུར།|དྲ་མེད་སྔོན་ལྟ། HTTPS བརྒྱུད་སྙན་ཞུ་ཀློག',
    'ལག་ལེན།|ཤོག་ངོས་དང་པོ།|རུ་སྒྲིག|འབྲི་ཚད་དབུས་མ།|ཐིག|ནོར་ཚད།|དག་ཆ་མ་འཕྲོད།|ལེགས་གྲུབ་དཔེ་ 20 ལས་ཉུང་།|མ་ཡིག|གསང་སྡོམ་མེད།|དྲོན་པོ།|གྲང་མོ།|དཔེ་གྲངས།'
  ],
  ja: [
    '使い始める|データベースとバージョン|性能比較|モバイルデータベース試作版|一度のコミット|三つの記録|オフラインでメモ、同期タスク、受領記録を一つの SQLite トランザクションに保存します。再起動後は元の操作 ID で結果を確認できます。',
    'メモ|同期タスク|受領記録|次の記録を選択。左右キーで回転。|C ABI に UTF-8 のリクエストを渡します。テスト用 DB を開き、一括書き込みを行います。結果を毎回確認して解放し、最後に DB を閉じます。|コピー|コピー済み|手動でコピー|結果を確認してコピー',
    '試作版は平文で保存します。実際のユーザーデータは使用しないでください。|共通コア|同梱エンジン|ファイル形式|対象|ブリッジ|検証範囲|ローカル試作版|実機未検証|arm64 シミュレーターで確認済み|arm64 クロスコンパイル済み|Chrome 159 の複数タブで確認済み|このサイトが保存するのはテーマと言語の設定だけです。公開レポートを読み込み、チャットにはアクセスしません。',
    'テーマ|言語|システム|ライト|ダーク|リキッドガラス|先頭へ|末尾へ',
    '更新を確認|未測定|更新に失敗しました。接続とレポートを確認してください。|確認済みバッチ|初期表示と同期中のキュー追加は短いほど、書き込み速度は高いほど良好です。同じ端末と設定でのみ比較します。|オフラインプレビュー。公開レポートは HTTPS で確認してください。',
    '実装|初期表示|同期中の追加|書き込み中央値|件|エラー率|整合性エラー|成功サンプルが20件未満|元レポート|平文|ウォーム|コールド|項目別試行数'
  ],
  fr: [
    'Démarrage|Base et versions|Mesures|Prototype de base mobile multiplateforme|Un seul commit|Trois entrées|Hors ligne, une transaction SQLite enregistre la note, la tâche de synchronisation et le reçu. À la réouverture, vérifiez le résultat avec l’identifiant initial.',
    'Note|Synchronisation|Reçu|Passer à l’entrée suivante. Les flèches font pivoter le modèle.|Envoyez des requêtes UTF-8 via l’ABI C. Ouvrez une base de test et écrivez un lot. Vérifiez et libérez chaque résultat avant de fermer la base.|Copier|Copié|Copie manuelle|Vérifier et copier le résultat',
    'Ce prototype stocke en clair. N’utilisez aucune donnée réelle.|Noyau partagé|Moteur intégré|Format|Plateforme|Interface|Vérification|Prototype local|Test sur appareil en attente|Test sur simulateur arm64 réussi|Compilation croisée arm64 réussie|Test entre onglets réussi dans Chrome 159|Le site mémorise uniquement la langue et le thème. Il lit les rapports publics et n’accède pas aux conversations.',
    'Thème|Langue|Système|Clair|Sombre|Verre liquide|Haut de page|Bas de page',
    'Actualiser|Aucun résultat publié|Échec de la mise à jour. Vérifiez la connexion et le rapport.|Lot vérifié|Privilégiez des délais courts pour l’affichage et la mise en file pendant la synchronisation et un débit élevé. Comparez à appareil et configuration identiques.|Aperçu hors ligne. Consultez les rapports via HTTPS.',
    'Implémentation|Affichage|Mise en file|Débit médian|lignes|Taux d’erreur|Échec des contrôles|Moins de 20 succès|Rapport brut|En clair|À chaud|À froid|Essais par mesure'
  ],
  es: [
    'Inicio rápido|Base y versiones|Rendimiento|Prototipo de base de datos móvil multiplataforma|Un solo commit|Tres registros|Sin conexión, guarda la nota, la tarea de sincronización y el recibo en una transacción SQLite. Al volver a abrir, verifica la operación con su ID original.',
    'Nota|Sincronización|Recibo|Siguiente registro. Usa las flechas para girar.|Envía solicitudes UTF-8 mediante la ABI de C. Abre una base de prueba y escribe un lote. Comprueba y libera cada resultado antes de cerrar la base.|Copiar|Copiado|Copia manual|Comprobar y copiar el resultado',
    'El prototipo usa texto sin cifrar. Evita los datos reales.|Núcleo compartido|Motor incluido|Formato|Plataforma|Puente|Verificación|Prototipo local|Prueba en dispositivo pendiente|Simulador arm64 verificado|Compilación cruzada arm64 verificada|Prueba entre pestañas superada en Chrome 159|El sitio solo guarda las preferencias de idioma y tema. Lee informes públicos sin acceso a chats.',
    'Tema|Idioma|Sistema|Claro|Oscuro|Vidrio líquido|Ir al inicio|Ir al final',
    'Actualizar|Sin mediciones|Error de actualización. Verifica la conexión y el informe.|Lote verificado|Menos tiempo de carga y de espera en la cola durante la sincronización es mejor. Se prefiere un mayor rendimiento. Compara solo en equipos y ajustes idénticos.|Vista sin conexión. Consulta los informes por HTTPS.',
    'Implementación|Carga inicial|Cola durante la sincronización|Mediana de escritura|filas|Tasa de error|Validación fallida|Menos de 20 muestras válidas|Informe original|Sin cifrar|En caliente|En frío|Intentos por métrica'
  ],
  de: [
    'Schnellstart|Datenbank und Versionen|Leistungsvergleich|Prototyp einer mobilen Datenbank für mehrere Plattformen|Ein Commit|Drei Einträge|Notiz, Synchronisierungsauftrag und Beleg gemeinsam in einer SQLite-Transaktion offline speichern. Nach dem Neustart das Ergebnis mit der ursprünglichen Vorgangs-ID prüfen.',
    'Notiz|Synchronisierung|Beleg|Nächster Eintrag. Mit den Pfeiltasten drehen.|UTF-8-Anfragen über die C-ABI senden. Testdatenbank öffnen und einen Stapel schreiben. Jedes Ergebnis prüfen und freigeben, danach die Datenbank schließen.|Kopieren|Kopiert|Manuell kopieren|Ergebnis prüfen und kopieren',
    'Dieser Prototyp speichert im Klartext. Keine echten Nutzerdaten verwenden.|Gemeinsamer Kern|Mitgelieferte Engine|Dateiformat|Plattform|Anbindung|Prüfung|Lokaler Prototyp|Gerätetest ausstehend|arm64-Simulatortest bestanden|Kreuzkompilierung für arm64 bestanden|Tabübergreifender Test in Chrome 159 bestanden|Die Website speichert nur Sprache und Design. Sie liest öffentliche Berichte und hat keinen Zugriff auf Chats.',
    'Design|Sprache|System|Hell|Dunkel|Flüssigglas|Nach oben|Nach unten',
    'Aktualisieren|Noch keine Messung|Aktualisierung fehlgeschlagen. Verbindung und Bericht prüfen.|Geprüfte Messreihe|Für die erste Seite und das Einreihen während der Synchronisierung sind kurze Zeiten besser, beim Durchsatz hohe Werte. Nur identische Geräte und Einstellungen vergleichen.|Offline-Vorschau. Berichte über HTTPS aufrufen.',
    'Umsetzung|Erste Seite|Einreihen|Medianer Durchsatz|Zeilen|Fehlerquote|Korrektheitsprüfung fehlgeschlagen|Unter 20 erfolgreiche Versuche|Rohdaten|Klartext|Warmstart|Kaltstart|Versuche je Messgröße'
  ],
  ru: [
    'Быстрый старт|База и версии|Сравнение|Прототип кроссплатформенной мобильной базы данных|Один коммит|Три записи|Сохраните заметку, задачу синхронизации и квитанцию в одной транзакции SQLite без сети. После перезапуска проверьте результат по исходному ID операции.',
    'Заметка|Синхронизация|Квитанция|Следующая запись. Стрелки поворачивают модель.|Передавайте запросы UTF-8 через C ABI. Откройте тестовую базу и запишите пакет. Проверьте и освободите каждый результат, затем закройте базу.|Копировать|Скопировано|Скопировать вручную|Проверить и скопировать результат',
    'Прототип хранит данные без шифрования. Не используйте реальные данные.|Общее ядро|Встроенный движок|Формат файла|Платформа|Интерфейс|Проверка|Локальный прототип|На устройстве не проверено|Проверено на симуляторе arm64|Кросс-сборка arm64 прошла|Тест между вкладками в Chrome 159 прошёл|Сайт сохраняет только язык и тему. Он читает открытые отчёты без доступа к чатам.',
    'Тема|Язык|Системная|Светлая|Тёмная|Жидкое стекло|В начало|В конец',
    'Обновить|Измерений пока нет|Ошибка обновления. Проверьте подключение и отчёт.|Проверенная серия|Для первой страницы и добавления в очередь при синхронизации лучше меньшее время, для скорости записи — большее значение. Сравнивайте на одном устройстве при одинаковых настройках.|Автономный просмотр. Для отчётов нужен HTTPS.',
    'Реализация|Первая страница|Очередь|Медиана записи|строк|Доля ошибок|Проверка не пройдена|Менее 20 успешных попыток|Исходный отчёт|Без шифрования|Горячий старт|Холодный старт|Попыток на метрику'
  ],
  ko: [
    '빠른 시작|데이터베이스 및 버전|성능 비교|크로스 플랫폼 모바일 데이터베이스 시제품|한 번의 커밋|세 개의 기록|오프라인에서 메모와 동기화 작업, 영수증을 하나의 SQLite 트랜잭션에 저장합니다. 다시 열 때 처음 사용한 작업 ID로 결과를 확인합니다.',
    '메모|동기화 작업|영수증|다음 기록 선택. 방향키로 회전합니다.|C ABI로 UTF-8 요청을 보냅니다. 테스트 데이터베이스를 열고 일괄 저장합니다. 각 결과를 확인하고 해제한 후 데이터베이스를 닫습니다.|복사|복사됨|직접 복사|결과 확인 및 복사',
    '시제품은 평문으로 저장합니다. 실제 사용자 데이터를 사용하지 마세요.|공유 코어|내장 엔진|파일 형식|플랫폼|브리지|검증 범위|로컬 시제품|실기기 검증 전|arm64 시뮬레이터 통과|arm64 교차 컴파일 통과|Chrome 159 탭 간 테스트 통과|이 사이트는 언어와 테마 설정만 저장하며 공개 보고서를 읽습니다. 채팅 데이터에는 접근하지 않습니다.',
    '테마|언어|시스템 설정|밝게|어둡게|리퀴드 글라스|맨 위로|맨 아래로',
    '업데이트 확인|측정 결과 없음|업데이트 실패. 연결과 보고서를 확인하세요.|검증된 배치|첫 화면과 동기화 중 대기열 추가 시간은 짧을수록, 쓰기 처리량은 높을수록 좋습니다. 동일한 기기 및 설정에서만 비교하세요.|오프라인 미리보기입니다. HTTPS에서 보고서를 확인하세요.',
    '구현|첫 화면|동기화 중 추가|쓰기 중앙값|행|오류율|정확성 검증 실패|성공 표본 20개 미만|원본 보고서|평문|웜 스타트|콜드 스타트|항목별 시도 횟수'
  ]
}

export function dictionary(language) {
  const values = labels[language].join('|').split('|')
  if (values.length !== keys.length || values.includes('')) throw Error('Incomplete labels for ' + language)
  return Object.fromEntries(keys.map((key, i) => [key, values[i]]))
}
