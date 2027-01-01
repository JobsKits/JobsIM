// JobsIM · Device verification
import { Strings } from './Strings';

export class KeyWords {
  private static rows: string[][] = [
    ['端到端加密','批准','撤销','请与设备持有人核对完整指纹','已核对全部设备','未加密旧记录','已授权','待审批','已撤销'],
    ['端對端加密','批准','撤銷','請與裝置持有人核對完整指紋','已核對全部裝置','未加密舊記錄','已授權','待審批','已撤銷'],
    ['མཐའ་ནས་མཐའ་བར་གསང་སྡོམ།','ཆོག་མཆན།','ཕྱིར་འཐེན།','སྒྲིག་ཆས་ཀྱི་བདག་པོ་དང་མཛུབ་རིས་ཆ་ཚང་བསྡུར་རོགས།','སྒྲིག་ཆས་ཚང་མ་བསྡུར་ཟིན།','གསང་སྡོམ་མེད་པའི་ཟིན་ཐོ་རྙིང་པ།','ཆོག་མཆན་ཐོབ།','སྒུག་བཞིན་པ།','ཕྱིར་འཐེན་ཟིན།'],
    ['End-to-end encryption','Approve','Revoke','Compare the full fingerprint with the device owner','I checked every device','Unencrypted history','Approved','Pending','Revoked'],
    ['エンドツーエンド暗号化','承認','取り消す','端末の所有者と指紋全体を照合してください','全端末を確認済み','暗号化前の履歴','承認済み','保留中','無効'],
    ['Chiffrement de bout en bout','Autoriser','Révoquer','Vérifiez toute l’empreinte avec le propriétaire','Tous les appareils vérifiés','Historique non chiffré','Autorisé','En attente','Révoqué'],
    ['Cifrado de extremo a extremo','Autorizar','Revocar','Verifica la huella completa con el propietario','He verificado todos los dispositivos','Historial sin cifrar','Autorizado','Pendiente','Revocado'],
    ['Ende-zu-Ende-Verschlüsselung','Zulassen','Widerrufen','Gesamten Fingerabdruck mit dem Inhaber vergleichen','Alle Geräte geprüft','Unverschlüsselter Verlauf','Zugelassen','Ausstehend','Widerrufen'],
    ['Сквозное шифрование','Разрешить','Отозвать','Сверьте весь отпечаток с владельцем','Все устройства проверены','История без шифрования','Разрешено','Ожидание','Отозвано'],
    ['종단간 암호화','승인','철회','기기 소유자와 전체 지문을 대조하세요','모든 기기 확인 완료','암호화 전 기록','승인됨','대기 중','철회됨']
  ];
  private static errors: string[][] = [
    ['部分成员还没有已授权设备','设备名单已变化，请打开加密面板核对指纹','文本限 16 KiB，附件限 256 KiB','无法验证加密消息，已停止发送'],
    ['部分成員尚無已授權裝置','裝置清單已變更，請開啟加密面板核對指紋','文字限 16 KiB，附件限 256 KiB','無法驗證加密訊息，已停止傳送'],
    ['ཁོངས་མི་ཁ་ཤས་ལ་ཆོག་མཆན་ཐོབ་པའི་སྒྲིག་ཆས་མེད།','སྒྲིག་ཆས་བརྗེས་འདུག མཛུབ་རིས་སླར་ཡང་བསྡུར་རོགས།','ཡིག་ཆ་ 16 KiB ཟུར་སྣོན་ 256 KiB','གསང་སྡོམ་ལ་ར་སྤྲོད་མ་ཐུབ། མ་བསྐུར།'],
    ['Some members have no approved device','Devices changed. Open encryption to check fingerprints.','Text up to 16 KiB, files up to 256 KiB','Cannot verify the encrypted message. Sending stopped.'],
    ['承認された端末がないメンバーがいます','端末が変更されました。暗号化画面で指紋を確認してください','テキストは16 KiB、添付は256 KiBまで','暗号化メッセージを確認できないため送信を停止しました'],
    ['Certains membres sont sans appareil autorisé','Liste modifiée. Vérifiez les empreintes dans le volet de chiffrement.','Texte de 16 Kio, fichier de 256 Kio maximum','Vérification impossible. Envoi interrompu.'],
    ['Faltan dispositivos autorizados de algunos miembros','La lista cambió. Comprueba las huellas en el panel de cifrado.','Texto hasta 16 KiB, archivo hasta 256 KiB','No se pudo verificar el mensaje cifrado. Envío detenido.'],
    ['Einigen Mitgliedern fehlt ein bestätigtes Gerät','Geräte geändert. Fingerabdrücke unter Verschlüsselung prüfen.','Text bis 16 KiB, Datei bis 256 KiB','Nachricht nicht verifizierbar. Versand gestoppt.'],
    ['У некоторых участников нет подтверждённых устройств','Список изменился. Сверьте отпечатки в разделе шифрования.','Текст до 16 КиБ, файл до 256 КиБ','Не удалось проверить сообщение. Отправка остановлена.'],
    ['승인된 기기가 없는 구성원이 있습니다','기기 목록이 변경되었습니다. 암호화 화면에서 지문을 확인하세요.','텍스트 최대 16 KiB, 첨부 파일 최대 256 KiB','메시지를 확인할 수 없어 전송을 중지했습니다.']
  ];
  static failure(language:string, raw:string):string {
    if (!raw.includes('E2EE_')) { return raw; }
    if (raw.includes('E2EE_DEVICE_pending')) { return KeyWords.get(language,7); }
    if (raw.includes('E2EE_DEVICE_revoked')) { return KeyWords.get(language,8); }
    const index = Strings.languages.indexOf(language);
    const rows = KeyWords.errors[index<0?3:index];
    if (raw.includes('KEYS_MISSING')) { return rows[0]; }
    if (raw.includes('VERIFY_DEVICES') || raw.includes('ROSTER_CHANGED')) { return rows[1]; }
    if (raw.includes('SIZE') || raw.includes('FILE_LIMIT')) { return rows[2]; }
    return rows[3];
  }
  static get(language:string, key:number):string {
    const index=Strings.languages.indexOf(language);
    return KeyWords.rows[index<0 ? 3 : index][key];
  }
}
