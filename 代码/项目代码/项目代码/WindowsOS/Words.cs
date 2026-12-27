// Created by Jobs on 2026年12月18日，星期五.
using System.Globalization;

namespace JobsIM;

// 顺序与窗口语言选择一致，系统模式复用匹配项。
static class Words
{
    public static int LocaleColumn(CultureInfo culture)
    {
        if (culture.TwoLetterISOLanguageName == "zh")
        {
            // 显式文字优先于区域，不能将 zh-Hant-HK 当作简体。
            var tags = culture.Name.Split('-');
            if (tags.Contains("Hant")) return 2;
            if (tags.Contains("Hans")) return 1;
            return tags.Any(tag => tag is "HK" or "MO" or "TW") ? 2 : 1;
        }
        return culture.TwoLetterISOLanguageName switch
        {
            "bo" => 3,
            "ja" => 5,
            "fr" => 6,
            "es" => 7,
            "de" => 8,
            "ru" => 9,
            "ko" => 10,
            _ => 4
        };
    }

    public static readonly string[][] All = """
SwitchAccount|切换账号|切換帳號|ཐོ་ཁོངས་བརྗེ་བ།|Switch account|アカウントを切り替える|Changer de compte|Cambiar de cuenta|Konto wechseln|Сменить аккаунт|계정 전환
CurrentAccount|当前账号|目前帳號|ད་ལྟའི་ཐོ་ཁོངས།|Current account|現在のアカウント|Compte actuel|Cuenta actual|Aktuelles Konto|Текущий аккаунт|현재 계정
AccountSwitched|切换账户成功|切換帳戶成功|ཐོ་ཁོངས་བརྗེས་ཟིན།|Account switched|アカウントを切り替えました|Compte changé|Cuenta cambiada|Konto gewechselt|Аккаунт переключён|계정 전환 완료
AddAccount|添加其他账户|加入其他帳戶|ཐོ་ཁོངས་གཞན་ཞིག་སྣོན།|Add another account|別のアカウントを追加|Ajouter un autre compte|Añadir otra cuenta|Weiteres Konto hinzufügen|Добавить другой аккаунт|다른 계정 추가
ReturnToApp|返回应用|返回應用|ཉེར་སྤྱོད་ལ་ཕྱིར་ལོག|Back to app|アプリに戻る|Retour à l’application|Volver a la aplicación|Zurück zur App|Вернуться в приложение|앱으로 돌아가기
HideAccount|从本机切换列表移除|從本機切換清單移除|འཕྲུལ་ཆས་འདིའི་ཐོ་ཁོངས་བརྗེ་ཐོ་ནས་འདོན།|Remove from this device’s switcher|この端末の切り替えリストから削除|Retirer du sélecteur de cet appareil|Quitar de la lista de este dispositivo|Aus der Kontoliste dieses Geräts entfernen|Убрать из списка на этом устройстве|이 기기의 계정 전환 목록에서 제거
AlreadySignedIn|该账号已登录，请返回应用切换|此帳號已登入，請返回應用切換|ཐོ་ཁོངས་འདི་ལ་འཛུལ་ཟིན། ཉེར་སྤྱོད་ལ་ལོག་ནས་བརྗེ་རོགས།|Already signed in. Go back to switch accounts.|ログイン済みです。アプリに戻って切り替えてください。|Compte déjà connecté. Revenez à l’application pour le sélectionner.|Esta cuenta ya está abierta. Vuelve a la aplicación para cambiar de cuenta.|Schon angemeldet. Zum Wechseln zurück zur App.|Вы уже вошли. Вернитесь в приложение, чтобы сменить аккаунт.|이미 로그인한 계정입니다. 앱으로 돌아가 전환하세요.
AccountExpired|此账号需要重新登录|此帳號需要重新登入|ཐོ་ཁོངས་འདི་ལ་བསྐྱར་དུ་འཛུལ་རོགས།|Sign in to this account again|このアカウントに再度ログインしてください|Reconnectez-vous à ce compte|Vuelve a iniciar sesión en esta cuenta|Melde dich erneut bei diesem Konto an|Войдите в этот аккаунт снова|이 계정에 다시 로그인하세요
DebugServer|调试 · 服务器连接|偵錯 · 伺服器連線|ཚོད་ལྟ། · ཞབས་ཞུ་འཕྲུལ་ཆས།|Debug · Server connection|デバッグ · 接続先|Débogage · Serveur|Depuración · Servidor|Debug · Serververbindung|Отладка · Сервер|디버그 · 서버 연결
LoginSettings|连接设置|連線設定|མཐུད་སྦྱོར་སྒྲིག་འགོད།|Connection settings|接続設定|Connexion|Conexión|Verbindung|Подключение|연결 설정
ImportConnection|导入连接资料|匯入連線資料|མཐུད་སྦྱོར་ནང་འདྲེན།|Import connection|接続先を読み込む|Importer|Importar|Importieren|Импорт|연결 가져오기
VerifyConnection|验证并保存|驗證並儲存|བརྟག་དཔྱད་དང་ཉར་ཚགས།|Verify and save|確認して保存|Vérifier et enregistrer|Verificar y guardar|Prüfen und sichern|Проверить и сохранить|확인 및 저장
BackLogin|返回登录|返回登入|ནང་འཛུལ་ལ་ལོག|Back to sign in|ログインに戻る|Retour|Volver|Zurück|Ко входу|로그인으로
LoginHistory|登录历史|登入記錄|ནང་འཛུལ་ལོ་རྒྱུས།|Sign-in history|ログイン履歴|Historique de connexion|Inicios de sesión|Anmeldeverlauf|История входов|로그인 기록
RemoveLogin|移除本机登录记录|移除本機登入記錄|ནང་འཛུལ་ཟིན་ཐོ་སུབ།|Remove local sign-in|この端末の履歴を削除|Retirer de cet appareil|Quitar de este equipo|Lokalen Eintrag entfernen|Удалить с этого устройства|기기에서 기록 삭제
RememberPassword|记住密码|記住密碼|གསང་གྲངས་ཉར།|Remember password|パスワードを保存|Mémoriser|Recordar contraseña|Passwort merken|Запомнить пароль|비밀번호 저장
ForgotPassword|忘记密码|忘記密碼|གསང་གྲངས་བརྗེད་སོང་།|Forgot password?|パスワードを忘れた|Mot de passe oublié ?|¿Olvidaste tu clave?|Passwort vergessen?|Забыли пароль?|비밀번호 찾기
RecoverLogin|重设密码|重設密碼|གསང་གྲངས་བསྐྱར་སྒྲིག|Reset password|パスワードを再設定|Réinitialiser|Restablecer|Passwort zurücksetzen|Сбросить пароль|비밀번호 재설정
UseGrant|使用管理员签发的重置凭据|使用管理員核發的重設憑證|དོ་དམ་པའི་བསྐྱར་སྒྲིག་དཔང་ཡིག་སྤྱོད།|Use an administrator reset grant|管理者のリセット用認証情報を使う|Utiliser le code de l’administrateur|Usar credencial del administrador|Admin-Nachweis verwenden|Использовать код администратора|관리자 재설정 코드 사용
RecoveryCode|一次性恢复码|一次性復原碼|ཐེངས་གཅིག་སླར་གསོའི་ཨང་།|One-time recovery code|使い捨て復旧コード|Code de récupération unique|Código de recuperación|Einmaliger Wiederherstellungscode|Одноразовый код восстановления|일회용 복구 코드
ResetGrant|管理员重置凭据|管理員重設憑證|དོ་དམ་པའི་དཔང་ཡིག|Administrator reset grant|管理者のリセット用認証情報|Code de l’administrateur|Credencial del administrador|Admin-Nachweis|Код администратора|관리자 재설정 코드
CheckRecovery|请检查恢复码或重置凭据|請檢查復原碼或重設憑證|སླར་གསོའི་ཨང་བཤེར་རོགས།|Check your recovery code or grant|復旧コードまたは認証情報を確認|Vérifiez le code|Comprueba tu código|Code oder Nachweis prüfen|Проверьте код|복구 코드 확인
NewLoginPassword|新密码（{0}–128 个字符）|新密碼（{0}–128 個字元）|གསང་གྲངས་གསར་པ། ({0}–128)|New password ({0}–128 characters)|新しいパスワード（{0}～128文字）|Nouveau mot de passe ({0}–128 caractères)|Nueva contraseña ({0}–128 caracteres)|Neues Passwort ({0}–128 Zeichen)|Новый пароль ({0}–128 символов)|새 비밀번호({0}~128자)
ConfirmLoginPassword|确认密码|確認密碼|གསང་གྲངས་ངོས་འཛིན།|Confirm password|パスワードの確認|Confirmer le mot de passe|Confirmar contraseña|Passwort bestätigen|Повторите пароль|비밀번호 확인
PasswordMismatch|两次密码不一致|兩次密碼不一致|གསང་གྲངས་མི་མཐུན།|Passwords do not match|パスワードが一致しません|Les mots de passe diffèrent|Las contraseñas no coinciden|Passwörter stimmen nicht überein|Пароли не совпадают|비밀번호가 일치하지 않습니다
RecoveryDone|已重设密码，请用新密码登录|已重設密碼，請用新密碼登入|གསང་གྲངས་གསར་པས་ནང་འཛུལ་རོགས།|Password reset. Sign in with your new password.|新しいパスワードでログインしてください|Connectez-vous avec le nouveau mot de passe|Entra con tu nueva contraseña|Mit neuem Passwort anmelden|Войдите с новым паролем|새 비밀번호로 로그인하세요
VaultError|无法更新本机登录记录|無法更新本機登入記錄|ནང་འཛུལ་ཟིན་ཐོ་གསར་བརྗེ་མ་ཐུབ།|Could not update saved sign-ins|ログイン履歴を更新できません|Échec de la mise à jour de l’historique|No se pudo actualizar el historial|Anmeldeverlauf konnte nicht aktualisiert werden|Не удалось обновить историю входов|로그인 기록 업데이트 실패
BrandTagline|让消息回到人与人之间。|讓訊息回到人與人之間。|མི་དང་མིའི་འཕྲིན།|A quieter place for conversation.|人と人をつなぐ、静かな会話。|Un lieu plus calme pour discuter.|Un lugar tranquilo para conversar.|Ein ruhiger Ort für Gespräche.|Спокойное место для общения.|사람과 사람을 잇는 편안한 대화.
AutoConfig|部署自动填入|部署自動填入|རང་འགུལ་ཁ་སྐོང་།|From deployment|デプロイから自動入力|Fourni au déploiement|Desde el despliegue|Aus Bereitstellung|Из развёртывания|배포 정보 자동 입력
InvalidDeployment|请检查部署地址和证书|請檢查部署位址和憑證|ཁ་བྱང་དང་དཔང་ཡིག་བཤེར་རོགས།|Check the deployment address and certificate|接続先と証明書を確認してください|Vérifiez l’adresse et le certificat|Revisa la dirección y el certificado|Adresse und Zertifikat prüfen|Проверьте адрес и сертификат|배포 주소와 인증서를 확인하세요
System|跟随系统|跟隨系統|མ་ལག|System|システム|Système|Sistema|System|Система|시스템
Light|白天|白天|དཀར་པོ།|Light|ライト|Clair|Claro|Hell|Светлая|밝게
Dark|黑夜|黑夜|ནག་པོ།|Dark|ダーク|Sombre|Oscuro|Dunkel|Тёмная|어둡게
Glass|液态玻璃|液態玻璃|ཤེལ།|Glass|ガラス|Verre|Cristal|Glas|Стекло|유리
Language|语言|語言|སྐད་ཡིག|Language|言語|Langue|Idioma|Sprache|Язык|언어
Theme|主题|主題|ཁ་མདོག|Theme|テーマ|Thème|Tema|Design|Тема|테마
Welcome|连接到 JobsIM|連線到 JobsIM|JobsIM མཐུད།|Connect to JobsIM|JobsIM に接続|Connexion à JobsIM|Conectar a JobsIM|Mit JobsIM verbinden|Подключение к JobsIM|JobsIM 연결
Server|服务器地址 · HTTPS|伺服器位址 · HTTPS|ཞབས་ཞུའི་ཁ་བྱང་ HTTPS|Server URL · HTTPS|サーバー · HTTPS|Adresse HTTPS|Servidor HTTPS|HTTPS-Server|Адрес HTTPS|서버 주소 · HTTPS
ChooseCA|选择 CA 证书|選擇 CA 憑證|CA འདེམས།|Choose CA|CA を選択|Choisir une CA|Elegir CA|CA wählen|Выбрать CA|CA 선택
SystemCA|系统信任|系統信任|མ་ལག་གི་ཡིད་ཆེས།|System trust|システム証明書|Certificats système|Confianza del sistema|Systemvertrauen|Системные CA|시스템 인증서
Username|用户名|使用者名稱|སྤྱོད་མིང་།|Username|ユーザー名|Identifiant|Usuario|Benutzername|Имя пользователя|사용자 이름
Password|密码|密碼|གསང་གྲངས།|Password|パスワード|Mot de passe|Contraseña|Passwort|Пароль|비밀번호
Otp|动态验证码（如需）|動態驗證碼（如需）|བདེན་དཔང་ཨང་།|One-time code if required|確認コード（必要時）|Code si nécessaire|Código si se requiere|Einmalcode bei Bedarf|Одноразовый код|일회용 코드
Login|登录|登入|ནང་འཛུལ།|Sign in|ログイン|Connexion|Entrar|Anmelden|Войти|로그인
Register|注册|註冊|ཐོ་འགོད།|Sign up|新規登録|Inscription|Registro|Registrieren|Регистрация|가입
Logout|退出登录|登出|ཕྱིར་འབུད།|Sign out|ログアウト|Déconnexion|Salir|Abmelden|Выйти|로그아웃
Chats|会话|對話|གླེང་མོལ།|Chats|チャット|Discussions|Chats|Chats|Чаты|채팅
People|联系人|聯絡人|འབྲེལ་མི།|Contacts|連絡先|Contacts|Contactos|Kontakte|Контакты|연락처
Search|搜索会话或群名|搜尋對話或群組|གླེང་མོལ་འཚོལ།|Search chats or groups|チャットやグループを検索|Rechercher une discussion|Buscar chats o grupos|Chats und Gruppen suchen|Поиск чатов и групп|채팅이나 그룹 검색
ContactHint|输入用户名查找，选中好友发起私聊|輸入使用者名稱查找，選擇好友私聊|སྤྱོད་མིང་འཚོལ།|Find a username or select a friend|ユーザー名で検索・友達を選択|Rechercher un identifiant ou choisir un ami|Busca un usuario o elige un amigo|Namen suchen oder Kontakt wählen|Введите имя или выберите контакт|이름 검색 또는 친구 선택
GroupHint|点选至少两位好友，可填写群名|點選至少兩位好友，可填群名|གྲོགས་པོ་གཉིས་འདེམས།|Select 2+ friends. Group name optional.|友達を2人以上選択。群名は任意|Choisissez 2 amis ou plus. Nom facultatif.|Elige 2 o más amigos. Nombre opcional.|Mind. zwei Kontakte. Name optional.|Выберите от двух друзей. Название необязательно.|친구 2명 이상 선택. 그룹 이름 선택 사항
Find|查找用户|尋找使用者|འཚོལ།|Find user|ユーザー検索|Rechercher|Buscar|Suchen|Найти|사용자 찾기
Direct|私聊|私聊|སྒེར་གླེང་།|Direct chat|個別チャット|Message privé|Chat privado|Privatchat|Личный чат|개인 채팅
Group|群聊|群組|ཚོགས་པ།|Group|グループ|Groupe|Grupo|Gruppe|Группа|그룹
NewGroup|建群|建立群組|ཚོགས་པ་བཟོ།|New group|グループ作成|Créer|Crear grupo|Neue Gruppe|Создать|그룹 만들기
SelectChat|选择会话，或从联系人开始聊天|選擇對話，或從聯絡人開始聊天|གླེང་མོལ་འདེམས།|Select a chat or start one from Contacts|会話または連絡先を選択|Choisissez une discussion ou un contact|Elige un chat o contacto|Chat oder Kontakt wählen|Выберите чат или контакт|대화 또는 연락처 선택
Sync|刷新|重新整理|གསར་སྒྱུར།|Refresh|更新|Actualiser|Actualizar|Aktualisieren|Обновить|새로고침
Retry|核对并重试|核對並重試|བསྐྱར་ཚོད།|Check & retry|確認して再試行|Vérifier et réessayer|Verificar y reintentar|Prüfen und wiederholen|Проверить и повторить|확인 및 재시도
Send|发送|傳送|སྐུར།|Send|送信|Envoyer|Enviar|Senden|Отправить|보내기
SendHint|Enter 发送 · Shift+Enter 换行|Enter 傳送 · Shift+Enter 換行|Shift+Enter གྲལ་གསར།|Shift+Enter for a new line|Shift+Enter で改行|Maj+Entrée pour un saut de ligne|Mayús+Intro para nueva línea|Umschalt+Enter für Umbruch|Shift+Enter для переноса|Shift+Enter 줄바꿈
File|发文件|傳檔案|ཡིག་ཆ།|Send file|ファイル送信|Fichier|Archivo|Datei senden|Файл|파일 보내기
Save|另存为|另存新檔|ཉར།|Save as|名前を付けて保存|Enregistrer sous|Guardar como|Speichern unter|Сохранить как|다른 이름으로 저장
Copy|复制|複製|ངོ་བཤུས།|Copy|コピー|Copier|Copiar|Kopieren|Копировать|복사
Accepted|服务器已接收|伺服器已接收|ཞབས་ཞུ་འཕྲུལ་ཆས་ཀྱིས་བླངས།|Accepted by server|サーバー受信済み|Reçu par le serveur|Recibido por el servidor|Vom Server angenommen|Сервер принял|서버 수신
Sending|发送中|傳送中|གཏོང་བཞིན།|Sending|送信中|Envoi|Enviando|Wird gesendet|Отправка|전송 중
Failed|未完成|未完成|མ་གྲུབ།|Not completed|未完了|Échec|Sin completar|Fehlgeschlagen|Ошибка|실패
ReadOnly|发送权限已变更|傳送權限已變更|དབང་ཆ་འགྱུར།|Sending permissions changed|送信権限が変更されました|Autorisations modifiées|Permisos modificados|Senderecht geändert|Права изменены|전송 권한 변경
Connected|已连接|已連線|མཐུད་ཟིན།|Connected|接続中|Connecté|Conectado|Verbunden|Подключено|연결됨
Connecting|正在连接…|連線中…|མཐུད་བཞིན།|Connecting…|接続しています…|Connexion…|Conectando…|Verbinden…|Подключение…|연결 중…
Invite|发送好友申请？|傳送好友申請？|གྲོགས་རེ་སྐུར་རམ།|Send a friend request?|友達申請を送りますか？|Envoyer une invitation ?|¿Enviar solicitud?|Anfrage senden?|Отправить запрос?|친구 요청을 보낼까요?
Invited|好友申请已发送|好友申請已傳送|རེ་ཞུ་བསྐུར་ཟིན།|Request sent|申請送信済み|Invitation envoyée|Solicitud enviada|Anfrage gesendet|Запрос отправлен|요청 전송됨
Accept|同意|同意|དང་ལེན།|Accept|承認|Accepter|Aceptar|Annehmen|Принять|수락
Reject|拒绝|拒絕|ཁས་མི་ལེན།|Decline|拒否|Refuser|Rechazar|Ablehnen|Отклонить|거절
StartHint|暂无会话，去联系人找好友|尚無對話，請從聯絡人開始|གནས་སྐབས་གླེང་མོལ་མེད།|No chats. Open Contacts to begin.|連絡先から会話を開始|Aucun échange. Ouvrez Contacts.|Sin chats. Abre Contactos.|Keine Chats. Kontakte öffnen.|Нет чатов. Откройте контакты.|연락처에서 시작하세요
Draft|草稿|草稿|ཟིན་བྲིས།|Draft|下書き|Brouillon|Borrador|Entwurf|Черновик|초안
You|我|我|ང་།|You|自分|Moi|Yo|Ich|Вы|나
Saved|我的收藏会话|我的收藏對話|ཉར་ཚགས།|Saved messages|保存済み|Messages enregistrés|Guardados|Gespeichert|Избранное|저장한 메시지
NoMessages|暂无消息|尚無訊息|བརྡ་འཕྲིན་མེད།|No messages|メッセージなし|Aucun message|Sin mensajes|Keine Nachrichten|Нет сообщений|메시지 없음
History|消息历史|訊息歷史|ལོ་རྒྱུས།|History|履歴|Historique|Historial|Verlauf|История|기록
Removed|消息已撤回|訊息已收回|བརྡ་འཕྲིན་ཕྱིར་བསྡུས།|Message recalled|送信取消|Message retiré|Mensaje retirado|Zurückgerufen|Сообщение отозвано|메시지 취소됨
Unavailable|内容不可用|內容無法使用|ནང་དོན་མེད།|Content unavailable|閲覧不可|Contenu indisponible|Contenido no disponible|Nicht verfügbar|Недоступно|내용 없음
NotFound|找不到用户|找不到使用者|སྤྱོད་མི་མ་རྙེད།|User not found|該当なし|Utilisateur introuvable|Usuario no encontrado|Nicht gefunden|Не найдено|사용자 없음
Discard|退出将清除本次草稿和待核对消息。继续？|登出會清除草稿及待確認訊息。繼續？|ཟིན་བྲིས་བསུབ་ནས་འབུད་དམ།|Discard drafts and pending sends and sign out?|下書きと未確認送信を破棄して終了？|Effacer les brouillons et quitter ?|¿Descartar borradores y salir?|Entwürfe verwerfen und abmelden?|Удалить черновики и выйти?|초안 삭제 후 로그아웃?
LocalOnly|本机已退出，服务器撤销未确认|本機已登出，伺服器撤銷未確認|རང་གནས་ནས་ཐོན།|Signed out locally. Server revocation unconfirmed.|端末のみログアウト|Déconnexion locale uniquement|Solo se cerró la sesión local|Nur lokal abgemeldet|Выход только на устройстве|이 기기에서만 로그아웃
""".Split('\n').Select(row => row.TrimEnd('\r').Split('|')).ToArray();
}
