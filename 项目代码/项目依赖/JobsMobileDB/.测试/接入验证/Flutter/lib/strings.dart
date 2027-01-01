import 'dart:ui';

// 作用：独立示例只读取设备语言，无需依赖靶场工程。
const databaseStrings = <String, List<String>>{
  'jmdb.count': [
    '消息',
    '訊息',
    'འཕྲིན་ཐུང་།',
    'Messages',
    'メッセージ',
    'Messages',
    'Mensajes',
    'Nachrichten',
    'Сообщения',
    '메시지',
  ],
  'jmdb.pending': [
    '待发',
    '待傳',
    'སྐུར་རྒྱུ།',
    'Queued',
    '送信待ち',
    'En attente',
    'En cola',
    'Ausstehend',
    'В очереди',
    '대기',
  ],
  'jmdb.sent': [
    '已发送',
    '已傳送',
    'བསྐུར་ཟིན།',
    'Sent',
    '送信済み',
    'Envoyés',
    'Enviados',
    'Gesendet',
    'Отправлено',
    '보냄',
  ],
  'jmdb.seed': [
    '生成 1,000 条',
    '產生 1,000 筆',
    '༡༠༠༠ བཟོ།',
    'Seed 1,000',
    '1,000 件作成',
    'Créer 1 000',
    'Crear 1.000',
    '1.000 erstellen',
    'Создать 1 000',
    '1,000개 생성',
  ],
  'jmdb.send': [
    '离线发送',
    '離線傳送',
    'དྲ་མེད་སྐུར།',
    'Send offline',
    'オフライン送信',
    'Envoi hors ligne',
    'Enviar sin red',
    'Offline senden',
    'Без сети',
    '오프라인 전송',
  ],
  'jmdb.reopen': [
    '重开数据库',
    '重開資料庫',
    'ཡང་བསྐྱར་ཁ་འབྱེད།',
    'Reopen',
    '再度開く',
    'Rouvrir',
    'Reabrir',
    'Neu öffnen',
    'Открыть снова',
    '다시 열기',
  ],
  'jmdb.ack': [
    '确认两次',
    '確認兩次',
    'ཐེངས་གཉིས་ངོས་ལེན།',
    'Confirm twice',
    '2 回確認',
    'Confirmer 2 fois',
    'Confirmar 2 veces',
    '2× bestätigen',
    'Подтвердить 2 раза',
    '두 번 확인',
  ],
  'jmdb.verified': [
    '已核对',
    '已核對',
    'ཞིབ་བཤེར་ཟིན།',
    'Verified',
    '検証済み',
    'Vérifié',
    'Verificado',
    'Geprüft',
    'Проверено',
    '검증됨',
  ],
  'jmdb.page': [
    '读取',
    '讀取',
    'ཀློག',
    'Read',
    '読込',
    'Lecture',
    'Lectura',
    'Lesen',
    'Чтение',
    '읽기',
  ],
  'jmdb.demo': [
    '明文样例',
    '明文範例',
    'གསང་མེད་དཔེ་མཚོན།',
    'Plaintext demo',
    '平文デモ',
    'Démo en clair',
    'Demo sin cifrar',
    'Klartext-Demo',
    'Без шифрования',
    '평문 데모',
  ],
  'jmdb.retry': [
    '重试',
    '重試',
    'བསྐྱར་ཚོད།',
    'Retry',
    '再試行',
    'Réessayer',
    'Reintentar',
    'Erneut versuchen',
    'Повторить',
    '다시 시도',
  ],
};

String Function(String) labelsFor(List<Locale> locales) {
  const codes = [
    'zh',
    'zh-Hant',
    'bo',
    'en',
    'ja',
    'fr',
    'es',
    'de',
    'ru',
    'ko',
  ];
  var index = codes.indexOf('en');
  for (final locale in locales) {
    if (!codes.contains(locale.languageCode)) continue;
    index = codes.indexOf(locale.languageCode);
    if (locale.languageCode == 'zh' &&
        (locale.scriptCode == 'Hant' ||
            {'HK', 'TW', 'MO'}.contains(locale.countryCode))) {
      index = 1;
    }
    break;
  }
  return (key) => databaseStrings['jmdb.$key']![index];
}
