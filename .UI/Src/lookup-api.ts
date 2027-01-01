import type { Message } from "../../项目代码/大前端代码/PC／Web端代码/Web/Src/types";
import { membership } from "./lookup-edition";

// 20 次讨论，每次 10 条历史消息，Alex 收藏其中 8 条。
const discussion: Record<string, string[]> = {
  "zh-CN": ["早上好，今天一起看一下消息页？", "可以，下午两点见。", "我订好了靠窗的会议室。", "新版的深色主题截图发你了。", "现在未读数清楚多了。", "手机横屏时也能看到吗？", "试过了，和电脑上一致。", "太好了，我把这条记下来。", "演示时也试试断线重连。", "好，下午见！"],
  "zh-TW": ["早安，今天一起看看訊息頁？", "可以，下午兩點見。", "我訂好靠窗的會議室了。", "新版深色主題的截圖傳給你了。", "現在未讀數清楚多了。", "手機橫放也看得到嗎？", "試過了，和電腦上一致。", "太好了，我記下來。", "示範時也試試斷線重連。", "好，下午見！"],
  en: ["Morning! Can we review the chat screen today?", "Sure, how about 2 pm?", "I booked the room by the window.", "I sent the new dark mode screenshots.", "The unread count is much clearer now.", "Can you see it in landscape on mobile?", "Just checked. It matches the desktop.", "Great, I’ll make a note.", "Let’s try reconnecting in the demo too.", "Sounds good, see you later!"],
  bo: ["སྔ་དྲོ་བདེ་ལེགས། དེ་རིང་གླེང་མོལ་གྱི་ངོས་ལ་ལྟ་དམ།", "འགྲིག ཕྱི་དྲོ་ཆུ་ཚོད་གཉིས་པར་མཇལ།", "སྒེའུ་ཁུང་འགྲམ་གྱི་ཚོགས་ཁང་མངགས་ཟིན།", "མཚན་མོའི་རྣམ་པའི་པར་བསྐུར་ཟིན།", "མ་ཀློག་པའི་གྲངས་གསལ་བ་འདུག", "ཁ་པར་འཕྲེད་ལ་འཛིན་སྐབས་མཐོང་ངམ།", "ཚོད་ལྟ་བྱས་ཟིན། གློག་ཀླད་དང་འདྲ།", "བཟང་གི ངས་ཟིན་ཐོ་འབྲི།", "ཡང་བསྐྱར་མཐུད་པའང་ཚོད་ལྟ་བྱ།", "འགྲིག ཕྱི་དྲོ་མཇལ།"],
  ja: ["おはよう。今日チャット画面を確認しようか？", "いいね、午後2時に。", "窓側の会議室を予約したよ。", "新しいダークモードの画面を送ったよ。", "未読件数が見やすくなったね。", "スマホを横にしても見える？", "確認したよ。パソコンと同じだよ。", "よかった、メモしておくね。", "デモでは再接続も試そう。", "了解、また午後に！"],
  fr: ["Bonjour ! On regarde la messagerie aujourd’hui ?", "D’accord, à 14 h.", "J’ai réservé la salle côté fenêtre.", "Voilà les captures du nouveau mode sombre.", "Le compteur des non-lus est bien plus lisible.", "On le voit en mode paysage sur mobile ?", "Oui, comme sur l’ordinateur.", "Super, je le note.", "On testera aussi la reconnexion pendant la démo.", "Ça marche, à tout à l’heure !"],
  es: ["¡Buenos días! ¿Revisamos hoy el chat?", "Claro, a las dos.", "Reservé la sala junto a la ventana.", "Te envié las capturas del nuevo modo oscuro.", "Ahora se ve mucho mejor el número de mensajes sin leer.", "¿Se ve con el móvil en horizontal?", "Sí, igual que en el ordenador.", "Genial, lo apunto.", "Probemos también la reconexión en la demo.", "¡De acuerdo, hasta luego!"],
  de: ["Guten Morgen! Schauen wir uns heute den Chat an?", "Gern, um 14 Uhr.", "Der Raum am Fenster ist reserviert.", "Ich habe dir die neuen Bilder vom Dunkelmodus geschickt.", "Die Zahl der ungelesenen Nachrichten ist jetzt viel deutlicher.", "Auch auf dem Handy im Querformat?", "Ja, sieht aus wie am Rechner.", "Gut, ich notiere das.", "Testen wir bei der Demo auch das erneute Verbinden.", "Abgemacht, bis nachher!"],
  ru: ["Доброе утро! Посмотрим сегодня экран чата?", "Давай в два часа.", "Переговорную у окна я забронировал.", "Скриншоты новой тёмной темы уже у тебя.", "Число непрочитанных стало заметнее.", "А на телефоне в альбомном режиме видно?", "Да, как на компьютере.", "Отлично, запишу.", "Давай ещё покажем повторное подключение.", "Хорошо, до встречи!"],
  ko: ["좋은 아침이에요! 오늘 채팅 화면을 같이 볼까요?", "좋아요. 오후 두 시에 만나요.", "창가 회의실을 예약했어요.", "새 다크 모드 화면을 보냈어요.", "이제 안 읽은 메시지 수가 잘 보이네요.", "휴대폰을 가로로 해도 보여요?", "네, 컴퓨터와 똑같아요.", "좋아요, 적어 둘게요.", "시연할 때 다시 연결하는 것도 해 봐요.", "네, 이따 봐요!"],
};

export const history: Message[] = Array.from({ length: 200 }, (_, index) => {
  const id = String(index + 1);
  const time = new Date();
  time.setDate(time.getDate() - 20 + Math.floor(index / 10));
  time.setHours(9, 15 + index % 10 * 3, 0, 0);
  return {
    id, senderId: index % 2 ? "Alex" : "Lin", conversationId: "42", clientMsgId: id,
    type: "text", text: "IM-" + String(index + 1).padStart(3, "0"),
    version: "1", sequence: id, reactions: [], favorite: index % 10 < 8,
    deleted: false, pinned: false, createdAt: time.toISOString(), updatedAt: time.toISOString(),
  };
});

export function body(message: Message, locale: string) {
  return (discussion[locale] ?? discussion.en)[(Number(message.sequence) - 1) % 10];
}

export class ApiError extends Error {
  constructor(public status: number) { super("Unknown preview request"); }
}

export async function api(request: string) {
  const [path, query] = request.split("?");
  if (path === "/me/membership" && membership()) return membership();
  if (path !== "/favorites") throw new ApiError(404);
  const params = new URLSearchParams(query);
  // 续页沿用提交时的正文语言，切换界面语言不会跳过或重复记录。
  const [start, locale = document.documentElement.lang] = (params.get("cursor") || "0").split(":");
  const offset = Number(start);
  const limit = Number(params.get("limit"));
  const results = history.filter(item => item.favorite).reverse();
  const end = offset + limit;
  return { items: results.slice(offset, end), cursor: end + ":" + locale, hasMore: end < results.length };
}
