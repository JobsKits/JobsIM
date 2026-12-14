// Created by Jobs on 2026年12月8日，星期二.

const keys = [
  "websiteContactRefresh", "websiteContact", "websiteContactVisitor", "websiteContactWaiting", "websiteContactReplied", "websiteContactEmpty",
  "websiteContactChooseFiles", "websiteContactFileCount", "websiteContactFileSize", "websiteContactFileQuota",
];
const rows = {
  "zh-CN": ["刷新", "官网咨询", "访客", "待回复", "已回复", "暂无官网咨询", "添加文件", "每条消息最多可添加 9 个文件", "文件不能为空，且附件用量最多为 1 GB", "当前咨询来源的附件已达到 1 GB 上限"],
  "zh-TW": ["重新整理", "官網諮詢", "訪客", "待回覆", "已回覆", "暫無官網諮詢", "新增檔案", "每則訊息最多可新增 9 個檔案", "檔案不可為空，且附件用量最多為 1 GB", "目前諮詢來源的附件已達 1 GB 上限"],
  bo: ["གསར་སྒྱུར།", "དྲ་ཚིགས་ཀྱི་དྲི་བ།", "མགྲོན་པོ།", "ལན་ལ་སྒུག་བཞིན་པ།", "ལན་བཏབ་ཟིན།", "དྲ་ཚིགས་ཀྱི་དྲི་བ་མེད།", "ཡིག་ཆ་སྣོན།", "འཕྲིན་གཅིག་ལ་ཡིག་ཆ་ ༩ ཡི་ཚད་ཡོད།", "ཡིག་ཆ་སྟོང་པ་མི་ཆོག ཚད་མཐོ་ཤོས་ 1 GB ཡིན།", "དྲི་བའི་འབྱུང་ཁུངས་ཀྱི་ཟུར་སྣོན་ 1 GB ཡི་ཚད་ལ་སླེབས་འདུག"],
  en: ["Refresh", "Website inquiries", "Visitor", "Needs reply", "Replied", "No website inquiries", "Attach files", "Attach up to 9 files per message", "Files cannot be empty. Attachment storage is limited to 1 GB.", "Attachment storage for this consultation source has reached 1 GB."],
  ja: ["更新", "サイトからのお問い合わせ", "訪問者", "返信待ち", "返信済み", "お問い合わせはありません", "ファイルを添付", "1件につき最大9ファイルを添付できます", "空のファイルは添付できません。添付容量は最大1 GBです。", "このお問い合わせ元の添付容量が1 GBの上限に達しました。"],
  fr: ["Actualiser", "Demandes du site", "Visiteur", "À traiter", "Répondu", "Aucune demande du site", "Joindre des fichiers", "9 fichiers maximum par message", "Les fichiers ne peuvent pas être vides. La limite de stockage est de 1 Go.", "Le stockage des pièces jointes de cette source a atteint 1 Go."],
  es: ["Actualizar", "Consultas del sitio web", "Visitante", "Pendiente de respuesta", "Respondida", "No hay consultas del sitio web", "Adjuntar archivos", "Hasta 9 archivos por mensaje", "Los archivos no pueden estar vacíos. El límite de almacenamiento es de 1 GB.", "El almacenamiento de archivos adjuntos de este origen alcanzó 1 GB."],
  de: ["Aktualisieren", "Website-Anfragen", "Besucher", "Antwort ausstehend", "Beantwortet", "Keine Website-Anfragen", "Dateien anhängen", "Maximal 9 Dateien pro Nachricht", "Dateien dürfen nicht leer sein. Der Speicher für Anhänge ist auf 1 GB begrenzt.", "Anhänge aus dieser Quelle haben das Speicherlimit von 1 GB erreicht."],
  ru: ["Обновить", "Обращения с сайта", "Посетитель", "Ожидает ответа", "Отвечено", "Нет обращений с сайта", "Прикрепить файлы", "До 9 файлов в одном сообщении", "Файлы не могут быть пустыми. Лимит хранения вложений — 1 ГБ.", "Для этого источника обращений достигнут лимит вложений в 1 ГБ."],
  ko: ["새로 고침", "웹사이트 문의", "방문자", "답변 대기", "답변 완료", "웹사이트 문의가 없습니다", "파일 첨부", "메시지당 최대 9개의 파일을 첨부할 수 있습니다", "빈 파일은 첨부할 수 없습니다. 첨부 파일 저장 한도는 1GB입니다.", "이 문의 출처의 첨부 파일 저장 한도가 1GB에 도달했습니다."],
};

export const adminWebsiteContactLabels: Record<string, Record<string, string>> = Object.fromEntries(
  Object.entries(rows).map(([locale, labels]) => [
    locale,
    Object.fromEntries(keys.map((key, index) => [key, labels[index]])),
  ]),
);
