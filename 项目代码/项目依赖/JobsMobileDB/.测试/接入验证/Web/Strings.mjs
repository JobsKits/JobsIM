const labels = ['title','sample','write','latest','rows','read','replay','empty','saved','loaded','reused','code','limit','unsupported','error']
const words = {
  'zh-Hans': '离线笔记|第一条离线笔记|写入|最近一条|条记录|重开读取|重复提交|暂无记录|写入成功，数据库已关闭|已重新打开数据库并读取|命中原回执，记录没有增加|查看接入代码|仅用明文样例|此浏览器不支持本地数据库，请使用新版 Chrome|操作未完成',
  'zh-Hant': '離線筆記|第一筆離線筆記|寫入|最近一筆|筆記錄|重開讀取|重複提交|尚無記錄|已寫入並關閉資料庫|已重開資料庫並讀取|沿用原收據，筆數不變|查看串接程式碼|僅用明文範例|請使用新版 Chrome|操作未完成',
  en: 'Offline note|My first offline note|Save|Latest note|records|Reopen & read|Replay write|No notes yet|Saved and closed|Reopened and read from disk|Receipt reused. No duplicate.|View integration code|Use plain-text samples only|Use a recent version of Chrome|Operation failed',
  ja: 'オフラインメモ|最初のメモ|保存|最新のメモ|件|再度開いて読む|再送|記録なし|保存して閉じました|再度開いて読み込みました|同じ記録を確認。重複なし|連携コード|テスト用の平文のみ|最新の Chrome を使用してください|処理できません',
  fr: 'Note hors ligne|Ma première note|Écrire|Dernière note|entrées|Rouvrir et lire|Renvoyer|Aucune note|Note enregistrée et base fermée|Base rouverte et relue|Même reçu, aucun doublon|Voir le code|Exemples en clair uniquement|Utilisez Chrome à jour|Échec',
  es: 'Nota sin conexión|Mi primera nota|Guardar|Última nota|registros|Reabrir y leer|Reenviar|Sin notas|Nota guardada y base cerrada|Base abierta y leída de nuevo|Mismo recibo, sin duplicados|Ver código|Solo ejemplos sin cifrar|Usa Chrome actualizado|Error',
  de: 'Offline-Notiz|Meine erste Notiz|Speichern|Letzte Notiz|Einträge|Neu öffnen und lesen|Erneut senden|Keine Notizen|Gespeichert und geschlossen|Erneut geöffnet und gelesen|Gleicher Beleg, kein Duplikat|Code anzeigen|Nur unverschlüsselte Beispiele|Aktuelles Chrome verwenden|Fehler',
  ru: 'Заметка офлайн|Моя первая заметка|Сохранить|Последняя запись|записей|Открыть заново|Повторить|Нет записей|Сохранено и закрыто|База открыта и прочитана|Та же квитанция, без дублей|Показать код|Только тестовые данные|Обновите Chrome|Ошибка',
  ko: '오프라인 메모|첫 메모|저장|최근 메모|개|다시 열기|재전송|메모 없음|저장 후 닫았습니다|다시 열어 읽었습니다|같은 영수증으로 중복 없음|연동 코드|평문 예제만 사용|최신 Chrome을 사용하세요|실패',
  bo: 'དྲ་མེད་ཟིན་བྲིས།|ཟིན་བྲིས་དང་པོ།|ཉར་བ།|ཐ་མ།|ཟིན་ཐོ།|བསྐྱར་འབྱེད།|བསྐྱར་གཏོང་།|ཟིན་ཐོ་མེད།|ཉར་ཚར།|བསྐྱར་དུ་བཀླགས།|ཟིན་ཐོ་འཕར་མེད།|ཚབ་ཨང་ལྟ་བ།|དཔེ་མཚོན་ཁོ་ན།|Chrome གསར་པ་སྤྱོད།|མ་འགྲུབ།'
}
export function strings(languages) {
  const pick = tag => /^zh/i.test(tag)
    ? (/Hant|TW|HK|MO/i.test(tag) ? 'zh-Hant' : 'zh-Hans') : tag.split('-')[0]
  const lang = languages.map(pick).find(key => Object.hasOwn(words, key)) || 'en'
  const values = words[lang].split('|')
  return { lang, ...Object.fromEntries(labels.map((key, i) => [key, values[i]])) }
}
