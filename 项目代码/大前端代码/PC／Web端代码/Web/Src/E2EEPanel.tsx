// Created by Jobs on 2026年12月31日，星期四.
import { useEffect, useState } from "react";
import { Download, Lock } from "lucide-react";
import { fileData, type ChatFile, type Device } from "./E2EEProtocol";
import type { DevicePreview, PrivateChat } from "./E2EE";
import type { Conversation } from "./types";
import "./E2EE.css";

const labels = ["title", "legacy", "locked", "active", "pending", "revoked", "approve", "revoke", "verify", "hint", "local", "missing", "changed", "failure", "file", "text", "yourDevices", "members", "search"] as const;
type Label = typeof labels[number];
const words: Record<string, string> = {
  "zh-CN": "端到端加密|旧记录 · 未端到端加密|此设备无法验证或解密这条消息|已授权|等待原设备批准|已撤销|批准新设备|撤销授权|已核对全部指纹|请通过其他可信渠道逐一核对指纹。请勿批准陌生设备。|本机|有成员尚未注册加密设备，无法发送。|设备列表已变化。请打开锁图标核对指纹后重试。|无法确认加密状态，已阻止发送。|附件须在 1 字节到 256 KiB 之间|消息太长，请分开发送|我的设备|会话设备|只搜索本机已同步的内容",
  "zh-TW": "端對端加密|舊記錄 · 未端對端加密|此裝置無法驗證或解密這則訊息|已授權|等待原裝置批准|已撤銷|批准新裝置|撤銷授權|已核對全部指紋|請透過其他可信管道逐一核對指紋。請勿批准陌生裝置。|本機|有成員尚未註冊加密裝置，無法傳送。|裝置清單已變更。請點鎖頭核對指紋再試。|無法確認加密狀態，已阻止傳送。|附件須在 1 位元組到 256 KiB 之間|訊息太長，請分開傳送|我的裝置|對話裝置|只搜尋本機已同步的內容",
  en: "End-to-end encryption|Older message · No end-to-end encryption|This device cannot verify or decrypt this message|Approved|Waiting for approval on a trusted device|Revoked|Approve new device|Revoke access|I checked all fingerprints|Check each fingerprint over a separate trusted channel. Never approve an unfamiliar device.|This device|A member has no active encryption device. Sending is blocked.|Devices changed. Use the lock to check fingerprints before sending.|Cannot verify encryption. Sending is blocked.|Attachments must be 1 byte to 256 KiB|Message too long. Split it before sending.|My devices|Chat devices|Search messages synced to this device only",
  ja: "エンドツーエンド暗号化|過去の履歴・暗号化対象外|この端末では検証または復号できません|承認済み|信頼済み端末での承認待ち|失効|新しい端末を承認|承認を取り消す|すべての指紋を確認済み|別の信頼できる方法で指紋を確認してください。知らない端末は承認しないでください。|この端末|未登録のメンバーがいるため送信できません。|端末が変わりました。鍵のボタンから指紋を確認してください。|暗号化を確認できないため送信を中止しました。|添付ファイルは 1 バイトから 256 KiB までです|メッセージを分けてください|自分の端末|チャットの端末|同期済みの履歴のみ検索",
  fr: "Chiffrement de bout en bout|Ancien message sans chiffrement de bout en bout|Impossible de vérifier ou de déchiffrer ce message ici|Approuvé|À approuver sur un appareil de confiance|Révoqué|Approuver l’appareil|Révoquer|Empreintes vérifiées|Comparez chaque empreinte via un autre canal fiable. Refusez les appareils inconnus.|Cet appareil|Un membre n’a pas d’appareil enregistré. Envoi bloqué.|Appareils modifiés. Vérifiez les empreintes via le cadenas.|Chiffrement non vérifié. Envoi bloqué.|Fichier de 1 octet à 256 Kio|Message trop long. Scindez-le.|Mes appareils|Appareils de la discussion|Recherche limitée aux messages synchronisés ici",
  es: "Cifrado de extremo a extremo|Mensaje antiguo sin cifrado de extremo a extremo|Este dispositivo no puede verificar o descifrar este mensaje|Autorizado|Pendiente de aprobación desde un dispositivo de confianza|Revocado|Aprobar dispositivo|Revocar acceso|He comprobado todas las huellas|Comprueba las huellas por otro canal fiable. No apruebes dispositivos desconocidos.|Este dispositivo|Falta un dispositivo registrado. Envío bloqueado.|Han cambiado los dispositivos. Comprueba las huellas con el candado.|No se pudo verificar el cifrado. Envío bloqueado.|Adjuntos de 1 byte a 256 KiB|Mensaje demasiado largo. Divídelo.|Mis dispositivos|Dispositivos del chat|Solo mensajes sincronizados en este dispositivo",
  de: "Ende-zu-Ende-Verschlüsselung|Alte Nachricht ohne Ende-zu-Ende-Verschlüsselung|Dieses Gerät kann die Nachricht nicht prüfen oder entschlüsseln|Bestätigt|Freigabe auf einem vertrauten Gerät ausstehend|Widerrufen|Gerät zulassen|Zugriff entziehen|Alle Fingerabdrücke geprüft|Alle Fingerabdrücke auf einem anderen vertrauenswürdigen Weg abgleichen. Keine unbekannten Geräte zulassen.|Dieses Gerät|Ein Gerät fehlt. Senden blockiert.|Geräteliste geändert. Über das Schloss die Fingerabdrücke prüfen.|Verschlüsselung ungeprüft. Senden blockiert.|Anhang von 1 Byte bis 256 KiB|Nachricht zu lang. Bitte aufteilen.|Meine Geräte|Geräte im Chat|Nur lokal synchronisierte Nachrichten durchsuchen",
  ru: "Сквозное шифрование|Старое сообщение без сквозного шифрования|На этом устройстве нельзя проверить или расшифровать сообщение|Одобрено|Ожидается одобрение с доверенного устройства|Доступ отозван|Одобрить устройство|Отозвать доступ|Все отпечатки проверены|Сверьте отпечатки по другому надёжному каналу. Не одобряйте незнакомые устройства.|Это устройство|Не все устройства зарегистрированы. Отправка заблокирована.|Список устройств изменился. Нажмите на замок и сверьте отпечатки.|Шифрование не проверено. Отправка заблокирована.|Размер файла от 1 байта до 256 КиБ|Сообщение слишком длинное. Разделите его.|Мои устройства|Устройства чата|Поиск по синхронизированным сообщениям на устройстве",
  ko: "종단 간 암호화|이전 메시지 · 종단 간 암호화 안 됨|이 기기에서 메시지를 인증하거나 복호화할 수 없습니다|승인됨|신뢰하는 기기의 승인 대기 중|취소됨|새 기기 승인|승인 취소|모든 지문 확인 완료|다른 신뢰할 수 있는 경로로 지문을 확인하세요. 모르는 기기는 승인하지 마세요.|이 기기|기기를 등록하지 않은 멤버가 있어 보낼 수 없습니다.|기기가 변경되었습니다. 자물쇠를 눌러 지문을 확인하세요.|암호화를 확인할 수 없어 전송을 차단했습니다.|첨부 파일은 1바이트~256 KiB입니다|메시지를 나눠 보내세요|내 기기|채팅 기기|이 기기에 동기화된 메시지만 검색",
  bo: "མཐའ་ནས་མཐའ་བར་གསང་སྡོམ།|འཕྲིན་རྙིང་། གསང་སྡོམ་མེད།|འཕྲུལ་ཆས་འདིས་འཕྲིན་འདི་ཞིབ་བཤེར་དང་གསང་འགྲོལ་མི་ཐུབ།|ཆོག་མཆན་ཐོབ།|ཡིད་ཆེས་འཕྲུལ་ཆས་ནས་ཆོག་མཆན་སྒུག|ཕྱིར་བསྡུས།|འཕྲུལ་ཆས་གསར་པར་ཆོག་མཆན་སྤྲོད།|ཆོག་མཆན་ཕྱིར་སྡུད།|མཛུབ་རིས་ཚང་མ་བཤེར་ཟིན།|ཡིད་ཆེས་བྱ་རུང་བའི་ཐབས་གཞན་ནས་མཛུབ་རིས་བསྡུར། ཆ་མེད་འཕྲུལ་ཆས་ལ་ཆོག་མཆན་མ་སྤྲོད།|འཕྲུལ་ཆས་འདི།|འཕྲུལ་ཆས་ཐོ་འགོད་མ་བྱས་པས་སྐུར་མི་ཐུབ།|འཕྲུལ་ཆས་བརྗེས་ཟིན། ཟྭ་ནས་མཛུབ་རིས་བཤེར།|གསང་སྡོམ་བཤེར་མི་ཐུབ་པས་སྐུར་མེད།|ཟུར་སྣོན 1 B ནས 256 KiB བར།|འཕྲིན་རིང་དྲགས། བགོས་ནས་སྐུར།|ངའི་འཕྲུལ་ཆས།|གླེང་མོལ་འཕྲུལ་ཆས།|འཕྲུལ་ཆས་འདིའི་འཕྲིན་ཁོ་ན་འཚོལ།",
};
export function encryptedLabel(locale: string, key: Label) {
  return (words[locale] ?? words.en).split("|")[labels.indexOf(key)];
}
export function encryptionError(locale: string, error: unknown) {
  const code = error instanceof Error && "code" in error ? String(error.code) : error instanceof Error ? error.message : "";
  const keys: Record<string, Label> = {
    E2EE_ROSTER_CHANGED: "changed", E2EE_KEYS_MISSING: "missing", E2EE_CHANGED: "changed", E2EE_PENDING: "pending", E2EE_REVOKED: "revoked",
    E2EE_MISSING: "missing", E2EE_FILE_LIMIT: "file", E2EE_TEXT_LIMIT: "text",
  };
  return code.startsWith("E2EE_") ? encryptedLabel(locale, keys[code] ?? "failure") : "";
}

export function EncryptedFile({ file, download }: { file: ChatFile; download: string }) {
  const save = () => {
    const url = URL.createObjectURL(new Blob([fileData(file)], { type: "application/octet-stream" }));
    const link = document.createElement("a");
    link.href = url;
    link.download = file.name;
    link.click();
    setTimeout(() => URL.revokeObjectURL(url), 30000);
  };
  return <button className="e2ee-download" type="button" onClick={save} title={download}>
    <Download size={16} /><span>{file.name}</span>
  </button>;
}

export default function E2EEPanel({ client, conversation, locale, t, display, onChanged }: {
  client: PrivateChat; conversation?: Conversation; locale: string; t: (k: string) => string;
  display: (userId: string) => string; onChanged: () => void;
}) {
  const [preview, setPreview] = useState<DevicePreview>();
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");
  const [approve, setApprove] = useState("");
  const label = (key: Label) => encryptedLabel(locale, key);
  const run = async (task?: () => Promise<void>) => {
    setBusy(true);
    setMessage("");
    setApprove("");
    try {
      if (task) { await task(); onChanged(); }
      setPreview(await client.inspect(conversation));
      if (task) setMessage(t("saved"));
    } catch (e) {
      setPreview(undefined);
      setMessage(encryptionError(locale, e) || label("failure"));
    } finally { setBusy(false); }
  };
  useEffect(() => { void run(); }, [client, conversation?.id]);
  const action = (device: Device, kind: "approve" | "revoke") => {
    const token = device.kid + kind;
    return <button type="button" disabled={busy} className={kind === "approve" ? "secondary" : "text-danger"}
      onClick={() => approve === token ? void run(() => client.authorize(device, kind)) : setApprove(token)}>
      {approve === token ? t("submit") + " · " : ""}{label(kind)}
    </button>;
  };
  return <>
    <h2 id="modal-title"><Lock size={18} /> {label("title")}</h2>
    <div className="e2ee-panel">
      <p>{label("hint")}</p>
      <button type="button" className="secondary" disabled={busy} onClick={() => void run()}>{t(busy ? "working" : "reload")}</button>
      {message && <p role="status">{message}</p>}
      {preview && <>
        <h3>{label("yourDevices")}</h3>
        {preview.personal.map(device => <div key={device.kid} className="e2ee-key">
          <strong>{device.kid === preview.local.kid && label("local") + " · "}{label(device.status)}</strong>
          <code dir="ltr">{device.kid}</code>
          {preview.local.status === "active" && device.kid !== preview.local.kid && device.status !== "revoked" &&
            <div>{device.status === "pending" && action(device, "approve")}{action(device, "revoke")}</div>}
        </div>)}
        {conversation && preview.local.status === "active" && <>
          <h3>{label("members")}</h3>
          {preview.chat.map(device => <div key={device.kid} className="e2ee-key">
            <strong>{display(device.userId)}</strong><code dir="ltr">{device.kid}</code>
          </div>)}
          {preview.missing.length ? <p>{label("missing")} {preview.missing.map(display).join(", ")}</p> :
            <button type="button" className="primary" disabled={busy}
              onClick={() => void run(() => client.confirmRoster(conversation, preview))}>{label("verify")}</button>}
        </>}
      </>}
    </div>
  </>;
}
