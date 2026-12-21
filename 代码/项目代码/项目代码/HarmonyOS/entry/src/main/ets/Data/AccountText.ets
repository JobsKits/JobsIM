// AccountText.ets
// JobsIM
// Created by Jobs on 2026年12月11日，星期五.

export class AccountText {
  private static keys: string[] = [
    'switch', 'other', 'return', 'confirmLogout', 'remove', 'confirmRemove', 'unavailable', 'different', 'credentials', 'otp',
    'connection', 'authFailed'
  ];

  private static values: Record<string, string[]> = {
    'zh-Hans': ['切换账号', '登录其他账号', '返回应用', '确认退出当前账号？', '删除', '是否删除本机的 %s？',
      '暂时无法切换到此账号，请重试或重新登录。', '请输入其他账号的用户名。', '请检查用户名和密码。', '请输入有效的登录验证码。',
      '请检查服务器连接后重试。', '认证未完成，请检查填写的信息后重试。'],
    'zh-Hant': ['切換帳號', '登入其他帳號', '返回應用', '確認登出目前帳號？', '刪除', '是否移除此裝置上的 %s？',
      '暫時無法切換至此帳號，請重試或重新登入。', '請輸入其他帳號的使用者名稱。', '請檢查使用者名稱和密碼。', '請輸入有效的登入驗證碼。',
      '請檢查伺服器連線後重試。', '驗證未完成，請檢查填寫的資訊後重試。'],
    'bo': ['རྩིས་ཐོ་བརྗེ།', 'རྩིས་ཐོ་གཞན་ལ་འཛུལ།', 'མཉེན་ཆས་ལ་ཕྱིར་ལོག', 'ད་ལྟའི་རྩིས་ཐོ་ནས་ཕྱིར་འབུད་དམ།', 'སུབ།', 'སྒྲིག་ཆས་འདིའི %s སུབ་བམ།',
      'རྩིས་ཐོ་བརྗེ་མ་ཐུབ། བསྐྱར་ཚོད་དམ་བསྐྱར་འཛུལ་བྱོས།', 'རྩིས་ཐོ་གཞན་ཞིག་འཇུག་རོགས།', 'སྤྱོད་མིང་དང་གསང་ཚིག་ལ་ཞིབ་བཤེར་བྱོས།', 'ནུས་ལྡན་གྱི་ངོ་སྦྱོར་ཨང་འཇུག་རོགས།',
      'སྦྲེལ་མཐུད་ལ་ཞིབ་བཤེར་བྱས་ནས་བསྐྱར་ཚོད་བྱོས།', 'ངོ་སྦྱོར་མ་ཚར། བསྐྱར་ཚོད་བྱོས།'],
    'en': ['Switch account', 'Sign in to another account', 'Back to app', 'Sign out of the current account?', 'Remove', 'Remove %s from this device?',
      'Unable to switch to this account. Try again or sign in.', 'Enter another account’s username.', 'Check your username and password.', 'Enter a valid sign-in code.',
      'Check your server connection and try again.', 'Authentication could not complete. Check your details and try again.'],
    'ja': ['アカウントを切り替え', '別のアカウントでログイン', 'アプリに戻る', '現在のアカウントからログアウトしますか？', '削除', 'この端末から %s を削除しますか？',
      'アカウントを切り替えられません。再試行するか、ログインしてください。', '別のアカウントのユーザー名を入力してください。', 'ユーザー名とパスワードを確認してください。', '有効な認証コードを入力してください。',
      'サーバー接続を確認して、再試行してください。', '認証できませんでした。入力内容を確認して再試行してください。'],
    'fr': ['Changer de compte', 'Se connecter à un autre compte', 'Retour à l’application', 'Se déconnecter du compte actuel ?', 'Retirer', 'Retirer %s de cet appareil ?',
      'Impossible de changer de compte. Réessayez ou connectez-vous.', 'Saisissez le nom d’un autre compte.', 'Vérifiez votre nom d’utilisateur et votre mot de passe.', 'Saisissez un code de connexion valide.',
      'Vérifiez la connexion au serveur et réessayez.', 'L’authentification a échoué. Vérifiez vos informations et réessayez.'],
    'es': ['Cambiar de cuenta', 'Iniciar sesión en otra cuenta', 'Volver a la aplicación', '¿Cerrar la sesión de la cuenta actual?', 'Quitar', '¿Quitar %s de este dispositivo?',
      'No se pudo cambiar de cuenta. Reintenta o inicia sesión.', 'Introduce el nombre de otra cuenta.', 'Revisa el usuario y la contraseña.', 'Introduce un código de inicio de sesión válido.',
      'Comprueba la conexión al servidor e inténtalo de nuevo.', 'No se completó la autenticación. Revisa los datos y vuelve a intentarlo.'],
    'de': ['Konto wechseln', 'Mit einem anderen Konto anmelden', 'Zurück zur App', 'Vom aktuellen Konto abmelden?', 'Entfernen', '%s von diesem Gerät entfernen?',
      'Kontowechsel fehlgeschlagen. Erneut versuchen oder anmelden.', 'Gib den Namen eines anderen Kontos ein.', 'Prüfe Benutzername und Passwort.', 'Gib einen gültigen Anmeldecode ein.',
      'Prüfe die Serververbindung und versuche es erneut.', 'Anmeldung fehlgeschlagen. Prüfe deine Angaben und versuche es erneut.'],
    'ru': ['Сменить аккаунт', 'Войти в другой аккаунт', 'Вернуться в приложение', 'Выйти из текущего аккаунта?', 'Удалить', 'Удалить %s с этого устройства?',
      'Не удалось сменить аккаунт. Повторите попытку или войдите заново.', 'Введите имя другого аккаунта.', 'Проверьте имя пользователя и пароль.', 'Введите действительный код входа.',
      'Проверьте подключение к серверу и повторите попытку.', 'Не удалось пройти проверку. Проверьте данные и повторите попытку.'],
    'ko': ['계정 전환', '다른 계정으로 로그인', '앱으로 돌아가기', '현재 계정에서 로그아웃할까요?', '삭제', '이 기기에서 %s 계정을 삭제할까요?',
      '계정을 전환할 수 없습니다. 다시 시도하거나 로그인해 주세요.', '다른 계정의 사용자 이름을 입력하세요.', '사용자 이름과 비밀번호를 확인하세요.', '유효한 로그인 코드를 입력하세요.',
      '서버 연결을 확인하고 다시 시도하세요.', '인증을 완료하지 못했습니다. 입력 내용을 확인하고 다시 시도하세요.']
  };

  static text(language: string, key: string): string {
    const index = AccountText.keys.indexOf(key);
    return AccountText.values[language]?.[index] ?? AccountText.values['en'][index] ?? key;
  }
}
