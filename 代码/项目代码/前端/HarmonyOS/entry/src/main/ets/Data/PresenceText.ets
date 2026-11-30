interface PresenceLabel { online: string; offline: string; }

export class PresenceText {
  private static readonly labels: Record<string, PresenceLabel> = {
    'zh-Hans': { online: '在线', offline: '离线' },
    'zh-Hant': { online: '在線', offline: '離線' },
    'bo': { online: 'དྲ་ཐོག', offline: 'དྲ་ཕྱི།' },
    'en': { online: 'Online', offline: 'Offline' },
    'de': { online: 'Online', offline: 'Offline' },
    'fr': { online: 'En ligne', offline: 'Hors ligne' },
    'es': { online: 'En línea', offline: 'Sin conexión' },
    'ja': { online: 'オンライン', offline: 'オフライン' },
    'ko': { online: '온라인', offline: '오프라인' },
    'ru': { online: 'В сети', offline: 'Не в сети' },
  };

  static text(language: string, online: boolean): string {
    const label = PresenceText.labels[language] ?? PresenceText.labels['en'];
    return online ? label.online : label.offline;
  }
}
