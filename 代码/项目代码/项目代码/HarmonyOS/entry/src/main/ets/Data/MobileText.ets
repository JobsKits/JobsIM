// MobileText.ets
// JobsIM
// Created by Jobs on 2026年11月29日，星期日.

import { Strings } from './Strings';

export class MobileText {
  private static keys: string[] = [
    'friends', 'emoji', 'recent', 'all', 'hold', 'recording', 'recallVoice', 'recallMessage', 'remaining',
    'peerRead', 'peerUnread', 'myQR', 'scan', 'qrSaved', 'qrUnavailable', 'address', 'locate', 'signature', 'addressUnavailable'
  ];

  private static values: Record<string, string[]> = {
    'zh-Hans': ['添加朋友', '表情', '最近使用', '所有表情', '按住说话', '录音中', '是否撤回此条语音？', '是否撤回此条消息？', '剩余时间', '对方已读', '对方未读', '我的二维码', '扫描二维码', '已保存到相册', '二维码已失效或不可用', '我的地址', '获取当前位置', '个性签名', '无法获取地址'],
    'zh-Hant': ['加入好友', '表情', '最近使用', '所有表情', '按住說話', '錄音中', '是否收回這則語音？', '是否收回這則訊息？', '剩餘時間', '對方已讀', '對方未讀', '我的 QR 碼', '掃描 QR 碼', '已儲存到相簿', 'QR 碼已失效或無法使用', '我的地址', '取得目前位置', '個人簽名', '無法取得地址'],
    'bo': ['གྲོགས་པོ་སྣོན།', 'མཚོན་རྟགས།', 'ཉེ་ཆར་སྤྱད་པ།', 'མཚོན་རྟགས་ཚང་མ།', 'མནན་ནས་སྐད་ཆ་ཤོད།', 'སྒྲ་ཕབ་བཞིན་པ།', 'སྒྲ་འཕྲིན་འདི་ཕྱིར་ལེན་ནམ།', 'འཕྲིན་འདི་ཕྱིར་ལེན་ནམ།', 'ལྷག་མའི་དུས།', 'བཀླགས་ཟིན།', 'བཀླགས་མེད།', 'ངའི་ QR ཨང་།', 'QR ཨང་བཤེར།', 'པར་མཛོད་དུ་ཉར་ཟིན།', 'QR ཨང་མི་འདུག', 'ངའི་ཁ་བྱང་།', 'གནས་ས་ལེན།', 'རང་གི་མིང་རྟགས།', 'ཁ་བྱང་ལེན་མ་ཐུབ།'],
    'en': ['Add friends', 'Emoji', 'Recently used', 'All emoji', 'Hold to speak', 'Recording', 'Recall this voice message?', 'Recall this message?', 'Time remaining', 'Read by recipient', 'Unread by recipient', 'My QR code', 'Scan QR code', 'Saved to Photos', 'QR code expired or unavailable', 'My address', 'Get current location', 'Signature', 'Could not get the address'],
    'ja': ['友だちを追加', '絵文字', '最近使ったもの', 'すべての絵文字', '長押しして録音', '録音中', 'この音声メッセージを取り消しますか？', 'このメッセージを取り消しますか？', '残り時間', '既読', '未読', 'マイQRコード', 'QRコードを読み取る', '写真に保存しました', 'QRコードが期限切れか利用できません', '自分の住所', '現在地を取得', '署名', '住所を取得できませんでした'],
    'fr': ['Ajouter des amis', 'Emoji', 'Utilisés récemment', 'Tous les emoji', 'Maintenir pour parler', 'Enregistrement', 'Retirer ce message vocal ?', 'Retirer ce message ?', 'Temps restant', 'Lu', 'Non lu', 'Mon code QR', 'Scanner un code QR', 'Enregistré dans Photos', 'Code QR expiré ou indisponible', 'Mon adresse', 'Localiser', 'Signature', 'Adresse introuvable'],
    'es': ['Añadir amigos', 'Emoji', 'Recientes', 'Todos los emojis', 'Mantén pulsado para hablar', 'Grabando', '¿Retirar este mensaje de voz?', '¿Retirar este mensaje?', 'Tiempo restante', 'Leído', 'Sin leer', 'Mi código QR', 'Escanear código QR', 'Guardado en Fotos', 'Código QR caducado o no disponible', 'Mi dirección', 'Obtener ubicación actual', 'Firma', 'No se pudo obtener la dirección'],
    'de': ['Freunde hinzufügen', 'Emoji', 'Zuletzt verwendet', 'Alle Emojis', 'Zum Sprechen halten', 'Aufnahme läuft', 'Diese Sprachnachricht zurückrufen?', 'Diese Nachricht zurückrufen?', 'Verbleibende Zeit', 'Gelesen', 'Ungelesen', 'Mein QR-Code', 'QR-Code scannen', 'In Fotos gespeichert', 'QR-Code abgelaufen oder nicht verfügbar', 'Meine Adresse', 'Aktuellen Standort abrufen', 'Signatur', 'Adresse konnte nicht ermittelt werden'],
    'ru': ['Добавить друзей', 'Эмодзи', 'Недавние', 'Все эмодзи', 'Удерживайте для записи', 'Запись', 'Отозвать это голосовое сообщение?', 'Отозвать это сообщение?', 'Оставшееся время', 'Прочитано', 'Не прочитано', 'Мой QR-код', 'Сканировать QR-код', 'Сохранено в Фото', 'QR-код истёк или недоступен', 'Мой адрес', 'Определить местоположение', 'Подпись', 'Не удалось определить адрес'],
    'ko': ['친구 추가', '이모지', '최근 사용', '모든 이모지', '길게 눌러 말하기', '녹음 중', '이 음성 메시지를 회수할까요?', '이 메시지를 회수할까요?', '남은 시간', '읽음', '읽지 않음', '내 QR 코드', 'QR 코드 스캔', '사진에 저장됨', 'QR 코드가 만료되었거나 사용할 수 없습니다', '내 주소', '현재 위치 가져오기', '서명', '주소를 가져올 수 없습니다']
  };

  static text(language: string, key: string): string {
    const index = MobileText.keys.indexOf(key);
    return MobileText.values[language]?.[index] ?? MobileText.values['en'][index] ?? Strings.text(language, key);
  }
}
