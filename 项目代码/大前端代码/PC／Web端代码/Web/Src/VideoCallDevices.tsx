// Created by Jobs on 2026年12月23日，星期三.
import { useEffect, useRef, useState, type RefObject } from "react";
import { ChevronDown, Settings, WifiOff } from "lucide-react";

const keys = ["devices", "audioinput", "videoinput", "audiooutput", "system", "current", "refresh",
  "loading", "unavailable", "switching", "failed", "weak"] as const;
type Labels = readonly string[] & { length: typeof keys.length };
const labels: Record<string, Labels> = {
  "zh-CN": ["通话设备", "麦克风", "摄像头", "音频输出", "系统默认", "当前设备", "刷新设备",
    "正在读取设备…", "未找到可选设备，请检查浏览器权限。", "正在切换设备…", "切换失败，请检查设备和权限后重试。", "网络不稳定"],
  "zh-TW": ["通話裝置", "麥克風", "相機", "音訊輸出", "系統預設", "目前裝置", "重新整理裝置",
    "正在讀取裝置…", "找不到可選裝置，請檢查瀏覽器權限。", "正在切換裝置…", "切換失敗，請檢查裝置與權限後重試。", "網路不穩定"],
  bo: ["ཁ་པར་ཡོ་ཆས།", "སྒྲ་ལེན་ཆས།", "པར་ཆས།", "སྒྲ་ཕྱིར་འདོན།", "མ་ལག་གི་སོར་བཞག", "ད་ལྟའི་ཡོ་ཆས།", "ཡོ་ཆས་བསྐྱར་གསོ།",
    "ཡོ་ཆས་འཚོལ་བཞིན་པ།", "ཡོ་ཆས་མ་རྙེད། བཤར་ཆས་ཀྱི་དབང་ཆ་ཞིབ་བཤེར་གནང་།", "ཡོ་ཆས་བརྗེ་བཞིན་པ།", "བརྗེ་མ་ཐུབ། ཡོ་ཆས་དང་དབང་ཆ་ཞིབ་བཤེར་བྱས་ནས་བསྐྱར་དུ་ཚོད་ལྟ་གནང་།", "དྲ་རྒྱ་མི་བརྟན།"],
  en: ["Call devices", "Microphone", "Camera", "Audio output", "System default", "Current device", "Refresh devices",
    "Finding devices…", "No devices available. Check browser permissions.", "Switching devices…", "Couldn’t switch. Check your device and permissions, then try again.", "Unstable connection"],
  ja: ["通話デバイス", "マイク", "カメラ", "音声出力", "システムの既定", "現在のデバイス", "デバイスを更新",
    "デバイスを検索中…", "使用可能なデバイスがありません。ブラウザの権限を確認してください。", "デバイスを切り替え中…", "切り替えられません。デバイスと権限を確認して再試行してください。", "接続が不安定です"],
  fr: ["Appareils d’appel", "Micro", "Caméra", "Sortie audio", "Par défaut", "Appareil actuel", "Actualiser la liste",
    "Recherche des appareils…", "Aucun appareil disponible. Vérifiez les autorisations du navigateur.", "Changement en cours…", "Échec du changement. Vérifiez l’appareil et les autorisations, puis réessayez.", "Connexion instable"],
  es: ["Dispositivos de llamada", "Micrófono", "Cámara", "Salida de audio", "Predeterminada", "Dispositivo actual", "Actualizar lista",
    "Buscando dispositivos…", "No hay dispositivos. Comprueba los permisos del navegador.", "Cambiando dispositivo…", "No se pudo cambiar. Revisa el dispositivo y los permisos e inténtalo de nuevo.", "Conexión inestable"],
  de: ["Anrufgeräte", "Mikrofon", "Kamera", "Audioausgabe", "Systemstandard", "Aktuelles Gerät", "Geräte aktualisieren",
    "Geräte werden gesucht…", "Keine Geräte verfügbar. Browserberechtigungen prüfen.", "Gerät wird gewechselt…", "Wechsel fehlgeschlagen. Gerät und Berechtigungen prüfen und erneut versuchen.", "Instabile Verbindung"],
  ru: ["Устройства вызова", "Микрофон", "Камера", "Аудиовыход", "По умолчанию", "Текущее устройство", "Обновить список",
    "Поиск устройств…", "Нет доступных устройств. Проверьте разрешения браузера.", "Смена устройства…", "Не удалось переключить. Проверьте устройство и разрешения, затем повторите попытку.", "Нестабильное соединение"],
  ko: ["통화 장치", "마이크", "카메라", "오디오 출력", "시스템 기본값", "현재 장치", "장치 새로고침",
    "장치 검색 중…", "사용 가능한 장치가 없습니다. 브라우저 권한을 확인하세요.", "장치 전환 중…", "전환하지 못했습니다. 장치와 권한을 확인한 후 다시 시도하세요.", "연결 불안정"],
};

export function callDeviceLabel(locale: string, key: typeof keys[number]) {
  const language = locale.replace(/^zh-Hans(?:-.*)?$/, "zh-CN").replace(/^zh-Hant(?:-.*)?$/, "zh-TW");
  return (labels[language] ?? labels[language.split("-")[0]] ?? labels.en)[keys.indexOf(key)];
}

// Compare consecutive samples for the same RTP stream. No device IDs or statistics leave the call.
function useWeakConnection(connection: RTCPeerConnection, connected: boolean) {
  const [weak, setWeak] = useState(false);
  useEffect(() => {
    setWeak(false);
    if (!connected || !connection.getStats) return;
    let stopped = false;
    let timer: ReturnType<typeof setTimeout>;
    let streak = 0;
    let previous: RTCStatsReport | undefined;
    async function sample() {
      try {
        const report = await connection.getStats();
        if (stopped) return;
        let impaired = false, observed = false;
        for (const row of report.values()) {
          if (row.type === "transport" && row.selectedCandidatePairId) {
            const seconds = report.get(row.selectedCandidatePairId)?.currentRoundTripTime;
            if (Number.isFinite(seconds)) {
              observed = true;
              impaired ||= seconds >= 0.4;
            }
          }
          if (row.type !== "inbound-rtp") continue;
          const last = previous?.get(row.id);
          if (!last) continue;
          const received = row.packetsReceived - last.packetsReceived;
          const lost = Math.max(0, row.packetsLost - last.packetsLost);
          if (received >= 0 && received + lost >= 20) {
            observed = true;
            impaired ||= lost / (received + lost) >= 0.05;
          }
        }
        previous = report;
        streak = observed && impaired ? streak + 1 : 0;
        setWeak(streak >= 2);
      } catch {
        previous = undefined;
        streak = 0;
        if (!stopped) setWeak(false);
      } finally {
        if (!stopped) timer = setTimeout(sample, 2000);
      }
    }
    void sample();
    return () => { stopped = true; clearTimeout(timer); };
  }, [connection, connected]);
  return weak;
}

type Props = {
  locale: string;
  stream: MediaStream;
  audio: RefObject<HTMLAudioElement | null>;
  connection: RTCPeerConnection;
  connected: boolean;
  switchInput: (kind: "audio" | "video", deviceId: string) => Promise<void>;
};

export function VideoCallDevices({ locale, stream, audio, connection, connected, switchInput }: Props) {
  const text = (key: typeof keys[number]) => callDeviceLabel(locale, key);
  const weak = useWeakConnection(connection, connected);
  const [open, setOpen] = useState(false);
  const [devices, setDevices] = useState<MediaDeviceInfo[]>();
  const [refresh, setRefresh] = useState(0);
  const [switching, setSwitching] = useState(false);
  const [failed, setFailed] = useState(false);
  const alert = useRef<HTMLParagraphElement>(null);
  const microphone = stream.getAudioTracks()[0];
  const camera = stream.getVideoTracks()[0];
  const canList = typeof navigator.mediaDevices?.enumerateDevices === "function";

  useEffect(() => {
    if (failed) alert.current?.scrollIntoView({ block: "nearest" });
  }, [failed]);

  useEffect(() => {
    if (!open || !canList) return;
    const media = navigator.mediaDevices;
    let revision = 0;
    const update = async () => {
      const requested = ++revision;
      try {
        const list = await media.enumerateDevices();
        if (requested === revision) setDevices(list.filter(item => item.deviceId));
      } catch {
        if (requested === revision) setDevices([]);
      }
    };
    void update();
    media.addEventListener("devicechange", update);
    return () => {
      ++revision;
      media.removeEventListener("devicechange", update);
    };
  }, [open, canList, refresh]);

  async function change(kind: MediaDeviceKind, id: string) {
    if (!connected || switching) return;
    setSwitching(true);
    setFailed(false);
    try {
      if (kind === "audiooutput") {
        if (!audio.current) throw new Error("Call ended");
        await audio.current.setSinkId(id);
      } else {
        await switchInput(kind === "audioinput" ? "audio" : "video", id);
      }
    } catch {
      setFailed(true);
    } finally {
      setSwitching(false);
    }
  }

  function choice(kind: MediaDeviceKind, track?: MediaStreamTrack) {
    const output = kind === "audiooutput";
    if (output ? typeof audio.current?.setSinkId !== "function" : !track) return null;
    const list = devices?.filter(item => item.kind === kind && !(output && item.deviceId === "default"));
    const selected = (output ? audio.current?.sinkId : track?.getSettings().deviceId) || "";
    // A disconnected headset may disappear from enumeration before the user switches back to default.
    if (!list || (!list.length && !(output && selected))) return null;
    return (
      <label key={kind}>
        {text(kind)}
        <select aria-label={text(kind)} name={kind} disabled={!connected || switching}
          value={selected} onChange={event => void change(kind, event.target.value)}>
          {output && <option value="">{text("system")}</option>}
          {(!output || selected !== "") && !list.some(item => item.deviceId === selected) &&
            <option value={selected} disabled>{text("current")}</option>}
          {list.map((item, index) =>
            <option key={item.deviceId} value={item.deviceId}>{item.label || text(kind) + " " + (index + 1)}</option>)}
        </select>
      </label>
    );
  }

  const choices = [choice("audioinput", microphone), choice("videoinput", camera), choice("audiooutput")];
  return (
    <div className="video-call-devices">
      {weak && <p role="status"><WifiOff aria-hidden size={16} />{text("weak")}</p>}
      {failed && <p role="alert" ref={alert}>{text("failed")}</p>}
      {canList && <details onToggle={event => {
        setOpen(event.currentTarget.open);
        if (!event.currentTarget.open) setDevices(undefined);
      }}>
        <summary>
          <Settings aria-hidden size={18} />{text("devices")}<ChevronDown aria-hidden size={16} />
        </summary>
        {open && <div className="video-call-choices">
          {!devices ? <p role="status">{text("loading")}</p> :
            choices.some(Boolean) ? choices : <p role="status">{text("unavailable")}</p>}
          {switching && <p role="status">{text("switching")}</p>}
          <button type="button" disabled={switching || !connected} onClick={() => {
            setFailed(false);
            setDevices(undefined);
            setRefresh(value => value + 1);
          }}>{text("refresh")}</button>
        </div>}
      </details>}
    </div>
  );
}
