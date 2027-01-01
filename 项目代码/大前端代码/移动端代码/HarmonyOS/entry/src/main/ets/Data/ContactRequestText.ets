// ContactRequestText.ets
// JobsIM
// Created by Jobs on 2026年12月12日，星期六.

export class ContactRequestText {
  private static keys: string[] = ['rate', 'pending', 'friend', 'conflict', 'network', 'retry', 'notAllowed', 'sent'];
  private static values: Record<string, string[]> = {
    'zh-Hans': [
      "好友申请发送过于频繁，请稍后重试。",
      "对方还有一条待处理的好友申请，请等待对方处理。",
      "你们已经是好友，可从联系人列表发起聊天。",
      "申请内容与原请求不一致，请检查后重新发送。",
      "连接异常，请检查网络后重试。",
      "好友申请未完成，请稍后重试。",
      "当前无法向对方发出好友申请。",
      "发送成功",
    ],
    'zh-Hant': [
      "好友申請傳送過於頻繁，請稍後重試。",
      "對方還有一筆待處理的好友申請，請等待對方處理。",
      "你們已經是好友，可從聯絡人列表開始聊天。",
      "申請內容與原請求不一致，請檢查後重新傳送。",
      "連線異常，請檢查網路後重試。",
      "好友申請未完成，請稍後重試。",
      "目前無法向對方發出好友申請。",
      "傳送成功",
    ],
    'bo': [
      "གྲོགས་པོའི་རེ་ཞུ་མང་དྲགས་པས་ཏོག་ཙམ་ནས་བསྐྱར་ཚོད་བྱོས།",
      "གྲོགས་པོའི་རེ་ཞུ་ཞིག་སྒུག་བཞིན་ཡོད། ལན་ལ་སྒུག་རོགས།",
      "ཁྱེད་གཉིས་གྲོགས་པོ་ཡིན། འབྲེལ་གཏུག་ཐོ་ནས་གླེང་མོལ་བྱོས།",
      "རེ་ཞུའི་ནང་དོན་མི་མཐུན། ཞིབ་བཤེར་བྱས་ནས་བསྐྱར་གཏོང་བྱོས།",
      "དྲ་སྦྲེལ་ལ་ཞིབ་བཤེར་བྱས་ནས་བསྐྱར་ཚོད་བྱོས།",
      "གྲོགས་པོའི་རེ་ཞུ་མ་ཐུབ། ཏོག་ཙམ་ནས་བསྐྱར་ཚོད་བྱོས།",
      "ད་ལྟ་གྲོགས་པོའི་རེ་ཞུ་གཏོང་མི་ཐུབ།",
      "གྲོགས་པོའི་རེ་ཞུ་བཏང་ཟིན།",
    ],
    'en': [
      "Too many friend requests. Try again shortly.",
      "A friend request is already pending. Wait for the recipient to respond.",
      "You are already friends. Open Contacts to start a chat.",
      "The request differs from the original. Review it and send it again.",
      "Check your network connection and retry.",
      "The friend request could not be completed. Try again shortly.",
      "You cannot send a friend request to this person right now.",
      "Friend request sent",
    ],
    'ja': [
      "申請の送信が多すぎます。しばらくしてからお試しください。",
      "すでに友だち申請が保留中です。相手の返答をお待ちください。",
      "すでに友だちです。連絡先からチャットを開始できます。",
      "申請内容が元の申請と異なります。確認して再送してください。",
      "ネットワーク接続を確認して再試行してください。",
      "友だち申請を完了できませんでした。しばらくしてからお試しください。",
      "現在、この相手に友だち申請を送信できません。",
      "友だち申請を送信しました",
    ],
    'fr': [
      "Trop de demandes d’amis. Réessayez dans un instant.",
      "Une demande est déjà en attente. Attendez la réponse du destinataire.",
      "Vous êtes déjà amis. Ouvrez Contacts pour discuter.",
      "La demande diffère de la demande initiale. Vérifiez-la puis renvoyez-la.",
      "Vérifiez votre connexion réseau et réessayez.",
      "La demande d’ami n’a pas abouti. Réessayez dans un instant.",
      "Vous ne pouvez pas envoyer de demande à cette personne pour le moment.",
      "Demande de contact envoyée",
    ],
    'es': [
      "Has enviado demasiadas solicitudes. Inténtalo de nuevo en un momento.",
      "Ya hay una solicitud pendiente. Espera a que la otra persona responda.",
      "Ya sois amigos. Abre Contactos para iniciar un chat.",
      "La solicitud no coincide con la original. Revísala y vuelve a enviarla.",
      "Comprueba la conexión a Internet e inténtalo de nuevo.",
      "No se pudo completar la solicitud. Inténtalo de nuevo en un momento.",
      "No puedes enviar una solicitud a esta persona en este momento.",
      "Solicitud de amistad enviada",
    ],
    'de': [
      "Zu viele Kontaktanfragen. Versuche es gleich erneut.",
      "Eine Kontaktanfrage ist bereits offen. Warte auf die Antwort.",
      "Ihr seid bereits befreundet. Öffne die Kontakte, um einen Chat zu starten.",
      "Die Anfrage weicht vom Original ab. Prüfe sie und sende sie erneut.",
      "Prüfe die Netzwerkverbindung und versuche es erneut.",
      "Die Kontaktanfrage konnte nicht abgeschlossen werden. Versuche es gleich erneut.",
      "Du kannst dieser Person gerade keine Kontaktanfrage senden.",
      "Kontaktanfrage gesendet",
    ],
    'ru': [
      "Слишком много запросов в друзья. Повторите попытку чуть позже.",
      "Запрос уже ожидает ответа. Дождитесь решения получателя.",
      "Вы уже друзья. Откройте контакты, чтобы начать чат.",
      "Запрос отличается от исходного. Проверьте его и отправьте снова.",
      "Проверьте подключение к сети и повторите попытку.",
      "Не удалось завершить отправку запроса. Повторите попытку чуть позже.",
      "Сейчас отправить запрос в друзья этому пользователю нельзя.",
      "Запрос в друзья отправлен",
    ],
    'ko': [
      "친구 요청을 너무 자주 보냈습니다. 잠시 후 다시 시도해 주세요.",
      "대기 중인 친구 요청이 있습니다. 상대방의 응답을 기다려 주세요.",
      "이미 친구입니다. 연락처에서 채팅을 시작할 수 있습니다.",
      "요청 내용이 원래 요청과 다릅니다. 확인하고 다시 보내 주세요.",
      "네트워크 연결을 확인하고 다시 시도해 주세요.",
      "친구 요청을 완료하지 못했습니다. 잠시 후 다시 시도해 주세요.",
      "현재 이 사용자에게 친구 요청을 보낼 수 없습니다.",
      "친구 요청을 보냈습니다",
    ],
  };

  static text(language: string, key: string): string {
    const index = ContactRequestText.keys.indexOf(key);
    return ContactRequestText.values[language]?.[index] ?? ContactRequestText.values['en'][index];
  }

  static failure(language: string, code: string): string {
    switch (code) {
      case 'CONTACT_RATE_LIMITED': return ContactRequestText.text(language, 'rate');
      case 'CONTACT_REQUEST_PENDING': return ContactRequestText.text(language, 'pending');
      case 'CONTACT_ALREADY_FRIEND': return ContactRequestText.text(language, 'friend');
      case 'IDEMPOTENCY_CONFLICT':
      case 'CONTACT_VERIFICATION_ALREADY_USED':
      case 'REQUEST_STALE': return ContactRequestText.text(language, 'conflict');
      case 'REQUEST_NOT_ALLOWED':
      case 'SELF_CONTACT': return ContactRequestText.text(language, 'notAllowed');
      case 'TRANSPORT_UNKNOWN':
      case 'CONTACT_REQUEST_RESPONSE_INVALID': return ContactRequestText.text(language, 'network');
      default: return ContactRequestText.text(language, 'retry');
    }
  }
}
