export interface ProofResponse { proof: string }
export interface CaptchaImage { captchaId: string; imageBase64: string }
export interface RecoveryOptions { email: string[]; phone: string[] }
export interface GuestBubble { text: string; own: boolean; clientId?: string }
export interface GuestHistory { items: GuestBubble[] }
export interface BindingResult { simulated?: boolean }
export interface MailChallengeReceipt { challengeId: string; simulated?: boolean }
export interface ContactDetail { emails: string[]; phones: string[] }
export interface BoundItem { value: string }
export interface BoundContacts { email: BoundItem[]; phone: BoundItem[]; delivery: DeliveryFlags }
export interface DeliveryFlags { email: boolean; phone: boolean }
export interface DisplayContact { kind: string; value: string; verified: boolean }

export class ContactVerification {
  static smsRecovery(enabled: boolean, live: boolean): boolean {
    return enabled && live;
  }
  static seconds(until: number, now: number): number { return Math.max(0, Math.ceil((until - now) / 1000)); }
  static validCode(code: string, simulated: boolean): boolean {
    return simulated ? code.trim().length > 0 && code.length <= 128 : /^[0-9]{6}$/.test(code);
  }
  static matches(value: string, hint: string): boolean {
    if (!hint) { return true; }
    let masked = '';
    if (hint.includes('@')) {
      const parts = value.split('@');
      if (parts.length !== 2 || parts[0].length < 1 || parts[0].length > 64) { return false; }
      masked = (parts[0].length === 1 ? '*' : parts[0][0] + '*'.repeat(parts[0].length - 1)) + '@' + parts[1];
    } else {
      if (!/^\+[1-9][0-9]{6,14}$/.test(value)) { return false; }
      masked = value.slice(0, 2) + '*'.repeat(value.length - 4) + value.slice(-2);
    }
    return masked.toLowerCase() === hint.toLowerCase();
  }
  static entries(kind: string, values: string[], bound: BoundItem[]): DisplayContact[] {
    const result: DisplayContact[] = [];
    bound.forEach((item: BoundItem) => result.push({ kind: kind, value: item.value, verified: true }));
    values.forEach((value: string) => {
      if (!bound.some((item: BoundItem) => item.value.toLowerCase() === value.toLowerCase())) {
        result.push({ kind: kind, value: value, verified: false });
      }
    });
    return result;
  }
  static passwordError(password: string, minimum: number): string {
    const normalized = password.normalize('NFC');
    const count = Array.from(normalized).length;
    if (count < minimum || count > 128) { return 'rule'; }
    const common = ['passwordpassword', '123456789012345', '1234567890123456', 'qwertyuiopasdfgh', 'letmeinletmeinletmein'];
    return common.includes(normalized.toLowerCase()) ? 'weak' : '';
  }
  static confirmationError(password: string, confirmation: string, minimum: number): string {
    if (confirmation.normalize('NFC') !== password.normalize('NFC')) { return 'mismatch'; }
    return ContactVerification.passwordError(confirmation, minimum);
  }
  static keys: string[] = ['optional','mail','phone','contacts','verified','verify','send','code','edit','remove','rule','mismatch','unavailable','error','skip','recover','prefix','domain','weak','bindMail','bindPhone','bindTitle','bindHelp','bindAsk','captcha','captchaError','trial','trialDone','trialCode','guestWarn','guestChat','otpSend','countryTitle','countrySearch'];
  static rows: Record<string, string[]> = {
    "zh-Hans": ["邮箱验证（选填）","邮箱","电话","联系方式","已验证","验证","发送验证码","六位验证码","编辑","删除","密码须为 {n}～128 个字符","两次密码不一致","当前不可验证，可先保存","验证未完成，请检查输入或重试","跳过验证","忘记密码","邮箱前缀","域名","密码过于常见，请换一个","邮箱绑定","手机验证码绑定","账户身份绑定","忘记密码时，可以用已验证的联系方式找回账户。也可以稍后在「我的档案」中绑定。","注册成功，是否继续绑定账户身份？","图形验证码","图形验证码无效或过期，点击图片刷新","可输入任意字符体验，号码仅作为未验证联系方式保存。","号码已保存，尚未验证。","体验码","请勿向客服发送密码或验证码。","联系客服","发送验证码","选择国家或地区","搜索国家、地区或区号"],
    "zh-Hant": ["郵箱驗證（選填）","郵箱","電話","聯絡方式","已驗證","驗證","傳送驗證碼","六位驗證碼","編輯","刪除","密碼須為 {n}～128 個字元","兩次密碼不一致","目前無法驗證，可先儲存","驗證未完成，請檢查或重試","略過驗證","忘記密碼","郵箱前綴","網域","密碼過於常見，請更換","電郵綁定","手機驗證碼綁定","帳戶身分綁定","忘記密碼時，可用已驗證的聯絡方式找回帳戶。也可稍後在「我的檔案」中綁定。","註冊成功，是否繼續綁定帳戶身分？","圖片驗證碼","圖片驗證碼無效或過期，點擊圖片更新","可輸入任意字元體驗，號碼僅作為未驗證聯絡方式儲存。","號碼已儲存，尚未驗證。","體驗碼","請勿向客服傳送密碼或驗證碼。","聯絡客服","傳送驗證碼","選擇國家或地區","搜尋國家、地區或區號"],
    "en": ["Email verification (optional)","Email","Phone","Contact details","Verified","Verify","Send code","Six-digit code","Edit","Delete","Use {n}–128 characters","Passwords do not match","Verification unavailable. You can still save.","Check your entries and retry.","Skip verification","Forgot password","Mailbox","Domain","Choose a less common password","Link email","Link phone by SMS","Account verification","Use a verified contact to reset your password. You can link it later in My profile.","Account created. Link a recovery method now?","Image code","Image code invalid or expired. Tap to refresh.","Enter any trial code to save this number as unverified.","Number saved as unverified.","Trial code","Never send passwords or verification codes.","Contact support","Send code","Country or region","Search name or calling code"],
    "ja": ["メール認証（任意）","メール","電話","連絡先","確認済み","確認","コードを送信","6桁のコード","編集","削除","パスワードは{n}～128文字","パスワードが一致しません","認証できません。保存は可能です","入力を確認して再試行してください","認証をスキップ","パスワードを忘れた","メール名","ドメイン","よく使われるパスワードです。変更してください","メールアドレスを連携","SMSで携帯を連携","アカウントの確認","確認済みの連絡先でパスワードを再設定できます。後でプロフィールからも連携できます。","登録が完了しました。本人確認を続けますか？","画像認証","認証コードが無効です。画像をタップして更新してください。","任意の文字を入力すると、未認証の電話番号として保存されます。","電話番号を未認証として保存しました。","体験コード","パスワードや認証コードを送らないでください。","お問い合わせ","コード送信","国・地域を選択","国・地域名、国番号で検索"],
    "fr": ["Vérification facultative","E-mail","Téléphone","Coordonnées","Vérifié","Vérifier","Envoyer le code","Code à 6 chiffres","Modifier","Supprimer","Utilisez {n} à 128 caractères","Mots de passe différents","Vérification indisponible. Enregistrement possible.","Vérifiez les champs et réessayez.","Ignorer","Mot de passe oublié","Adresse","Domaine","Choisissez un mot de passe moins courant","Lier un e-mail","Lier par SMS","Vérification du compte","Un contact vérifié permet de récupérer votre compte. Vous pouvez le lier plus tard dans votre profil.","Compte créé. Lier un moyen de récupération ?","Code image","Code invalide ou expiré. Touchez pour actualiser.","Saisissez un code au choix pour enregistrer le numéro sans le vérifier.","Numéro enregistré sans vérification.","Code d’essai","Ne partagez ni mot de passe ni code.","Contacter le support","Envoyer le code","Pays ou région","Rechercher un nom ou indicatif"],
    "es": ["Verificar correo (opcional)","Correo","Teléfono","Contacto","Verificado","Verificar","Enviar código","Código de 6 cifras","Editar","Eliminar","Usa de {n} a 128 caracteres","Las contraseñas no coinciden","Puedes guardar sin verificar.","Revisa los datos e inténtalo de nuevo.","Omitir","Olvidé mi contraseña","Nombre","Dominio","Elige una contraseña menos común","Vincular correo","Vincular por SMS","Verificar cuenta","Un contacto verificado sirve para recuperar tu cuenta. Puedes vincularlo más tarde en tu perfil.","Cuenta creada. ¿Vincular un método de recuperación?","Código de imagen","Código inválido. Toca para renovar.","Escribe cualquier código para guardar el número sin verificar.","Número guardado sin verificar.","Código de prueba","No compartas contraseñas ni códigos.","Contactar soporte","Enviar código","País o región","Buscar por nombre o prefijo"],
    "de": ["E-Mail prüfen (optional)","E-Mail","Telefon","Kontaktdaten","Bestätigt","Prüfen","Code senden","6-stelliger Code","Bearbeiten","Löschen","{n}–128 Zeichen verwenden","Passwörter stimmen nicht überein","Speichern ohne Prüfung möglich.","Eingaben prüfen und erneut versuchen.","Überspringen","Passwort vergessen","Postfach","Domain","Bitte ein weniger gängiges Passwort wählen","E-Mail verknüpfen","Per SMS verknüpfen","Konto bestätigen","Mit bestätigten Kontaktdaten kannst du dein Passwort zurücksetzen. Du kannst sie später im Profil verknüpfen.","Registriert. Kontowiederherstellung einrichten?","Bildcode","Bildcode ungültig. Zum Aktualisieren tippen.","Mit einem beliebigen Testcode wird die Nummer unbestätigt gespeichert.","Nummer unbestätigt gespeichert.","Testcode","Keine Passwörter oder Codes senden.","Support kontaktieren","Code senden","Land oder Region","Name oder Vorwahl suchen"],
    "ru": ["Проверка почты (по желанию)","Почта","Телефон","Контакты","Подтверждено","Проверить","Получить код","Код из 6 цифр","Изменить","Удалить","От {n} до 128 символов","Пароли не совпадают","Можно сохранить без проверки.","Проверьте данные и повторите.","Пропустить","Забыли пароль","Имя","Домен","Выберите менее распространённый пароль","Привязать почту","Привязать по СМС","Подтверждение аккаунта","Подтверждённый контакт поможет восстановить пароль. Его можно привязать позже в профиле.","Регистрация завершена. Настроить восстановление?","Код с картинки","Код неверен. Нажмите для обновления.","Введите любой пробный код, чтобы сохранить номер без подтверждения.","Номер сохранён без подтверждения.","Пробный код","Не отправляйте пароли и коды.","Связаться с поддержкой","Получить код","Страна или регион","Поиск по названию или коду"],
    "ko": ["이메일 인증(선택)","이메일","전화","연락처","인증됨","인증","코드 전송","6자리 코드","수정","삭제","비밀번호는 {n}~128자","비밀번호가 다릅니다","인증 없이 저장할 수 있습니다.","확인 후 다시 시도하세요.","건너뛰기","비밀번호 찾기","메일 이름","도메인","더 안전한 비밀번호를 선택하세요","이메일 연결","문자로 휴대폰 연결","계정 인증","인증된 연락처로 비밀번호를 재설정할 수 있습니다. 나중에 내 프로필에서도 연결할 수 있습니다.","가입 완료. 계정 인증을 계속할까요?","그림 문자","코드가 잘못되었습니다. 눌러 새로 고침하세요.","아무 문자나 입력하면 미인증 번호로 저장됩니다.","미인증 번호로 저장되었습니다.","체험 코드","비밀번호나 인증번호를 보내지 마세요.","고객센터","코드 전송","국가 또는 지역","국가, 지역 또는 국가 코드 검색"],
    "bo": ["གློག་འཕྲིན་ར་སྤྲོད། (གདམ་ག)","གློག་འཕྲིན།","ཁ་པར།","འབྲེལ་གཏུག","ར་སྤྲོད་ཟིན།","ར་སྤྲོད།","ཨང་གཏོང་།","ཨང་དྲུག","བཟོ་བཅོས།","སུབ།","གསང་ཚིག་ཡིག་འབྲུ་ {n}–128","གསང་ཚིག་མི་མཐུན།","ཉར་ཆོག","བསྐྱར་དུ་ཚོད་ལྟ་བྱོས།","མཆོང་།","གསང་ཚིག་བརྗེད།","མིང་།","ཁོངས་མིང་།","གསང་ཚིག་གཞན་ཞིག་འདེམས་རོགས།","གློག་འཕྲིན་སྦྲེལ།","ཐུང་འཕྲིན་གྱིས་སྦྲེལ།","རྩིས་ཐོ་བདེན་དཔང་།","གསང་ཚིག་བརྗེད་ན་བདེན་དཔང་བྱས་པའི་འབྲེལ་གཏུག་ཐབས་ལམ་སྤྱོད་ཐུབ། རྗེས་སུ་རང་གི་གནས་ཚུལ་ནང་སྦྲེལ་ཆོག།","ཐོ་འགོད་ལེགས་གྲུབ། བདེན་དཔང་མུ་མཐུད་དམ།","པར་རིས་ཨང་།","ཨང་མི་འགྲིག བསྐྱར་ལེན་བྱོས།","ཡི་གེ་གང་རུང་བྲིས་ན་ཁ་པར་ཨང་གྲངས་བདེན་དཔང་མེད་པར་ཉར་རྒྱུ།","ཁ་པར་ཨང་གྲངས་ཉར་ཟིན། བདེན་དཔང་བྱས་མེད།","ཚོད་ལྟའི་ཨང་།","གསང་ཚིག་དང་ཨང་མ་གཏོང་།","ཞབས་ཞུ་འབྲེལ་གཏུག","ཨང་གཏོང་།","རྒྱལ་ཁབ་བམ་ས་ཁུལ་འདེམས།","མིང་ངམ་ས་ཁུལ་ཨང་གྲངས་འཚོལ།"]
  };
  static text(language: string, key: string): string {
    return (ContactVerification.rows[language] ?? ContactVerification.rows['en'])[ContactVerification.keys.indexOf(key)];
  }
}
