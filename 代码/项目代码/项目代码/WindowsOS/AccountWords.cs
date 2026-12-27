// Created by Jobs on 2026年12月19日，星期六.
namespace JobsIM;

static class AccountWords
{
    public static readonly string[][] All = """
CallingRegion|国家和地区|國家和地區|རྒྱལ་ཁབ་དང་ས་ཁུལ།|Country or region|国または地域|Pays ou région|País o región|Land oder Region|Страна или регион|국가 또는 지역
RegionSearch|搜索国家、地区或区号|搜尋國家、地區或區號|རྒྱལ་ཁབ་དང་ས་ཁུལ་འཚོལ།|Search by name or calling code|国名・地域名・国番号で検索|Rechercher un pays ou un indicatif|Buscar nombre o prefijo|Land oder Vorwahl suchen|Поиск по названию или коду|국가명 또는 국가번호 검색
BindEmail|邮箱绑定|信箱綁定|གློག་འཕྲིན།|Link email|メール連携|Associer un e-mail|Vincular correo|E-Mail verknüpfen|Привязать почту|이메일 연결
BindPhone|手机短信验证码绑定|手機簡訊驗證碼綁定|ཁ་པར་སྦྲེལ།|Link phone by SMS|SMS連携|Associer par SMS|Vincular por SMS|Telefon per SMS verbinden|Привязка по SMS|문자 인증 연결
CaptchaLabel|图形验证码|圖形驗證碼|པར་རིས་ཀྱི་ཨང་།|Image code|画像認証|Code de l’image|Código visual|Bildcode|Код с картинки|이미지 코드
RefreshCaptcha|换一张图形验证码|換一張驗證碼|པར་རིས་བརྗེ།|Refresh code image|画像を更新|Changer l’image|Actualizar imagen|Bild wechseln|Обновить картинку|새 이미지
CaptchaInvalid|请填写新图中的数字|請填新圖中的數字|པར་གསར་གྱི་ཨང་འཇུག|Enter digits from the new image|新しい画像の数字を入力|Saisissez les nouveaux chiffres|Introduce las nuevas cifras|Neue Bildziffern eingeben|Введите новые цифры|새 숫자를 입력하세요
BindingTitle|账户身份绑定|帳戶身分綁定|རྩིས་ཐོ་སྦྲེལ།|Link recovery methods|本人確認の設定|Coordonnées de récupération|Vincular identidad|Konto verknüpfen|Привязка контактов|계정 인증 수단
BindingHelp|忘记密码时，可以用已验证的邮箱或手机号证明身份并重置密码。也可以稍后在我的档案中绑定。|忘記密碼時可用已驗證的信箱或手機重設密碼，也可稍後在我的檔案中綁定。|གསང་ཚིག་བརྗེད་ན་གློག་འཕྲིན་ནམ་ཁ་པར་བཀོལ།|A verified email or phone lets you reset a forgotten password. You can link it later in My profile.|確認済みのメールか電話でパスワードを再設定できます。後からプロフィールでも設定できます。|Un e-mail ou téléphone vérifié permet de réinitialiser votre mot de passe. Vous pouvez le lier depuis votre profil.|Recupera tu contraseña con tu correo o teléfono verificado. Puedes añadirlos en tu perfil.|Mit bestätigter E-Mail oder Telefonnummer lässt sich das Passwort zurücksetzen. Auch im Profil einstellbar.|Проверенная почта или телефон помогут сбросить пароль. Их можно привязать в профиле.|인증한 이메일이나 전화로 비밀번호를 재설정할 수 있습니다. 나중에 프로필에서도 연결할 수 있어요.
MailLocalLabel|邮箱前缀|信箱前綴|གློག་འཕྲིན་མིང་།|Mailbox name|メール名|Nom de boîte|Nombre del buzón|Postfachname|Имя ящика|이메일 아이디
MailDomainLabel|邮箱域名|信箱網域|ཁོངས་མིང་།|Email domain|ドメイン|Domaine|Dominio|Domain|Домен|도메인
SendContactCode|发送验证码|傳送驗證碼|ར་སྤྲོད་ཨང་བསྐུར།|Send code|コードを送信|Envoyer le code|Enviar código|Code senden|Отправить код|코드 보내기
ContactCode|六位验证码|六位驗證碼|ཨང་གྲངས་དྲུག|Six-digit code|6 桁のコード|Code à six chiffres|Código de seis dígitos|Sechsstelliger Code|Шестизначный код|6자리 인증 코드
CheckContactCode|验证|驗證|ར་སྤྲོད།|Verify|確認|Vérifier|Verificar|Bestätigen|Подтвердить|인증
ContactVerified|已验证|已驗證|ར་སྤྲད་ཟིན།|Verified|確認済み|Vérifié|Verificado|Bestätigt|Подтверждено|인증됨
OfferBinding|注册成功。现在要绑定账户身份吗？|註冊成功。現在要綁定帳戶身分嗎？|ཐོ་འགོད་ལེགས་གྲུབ། ད་ལྟ་སྦྲེལ་ལམ།|Registration complete. Link recovery methods now?|登録完了。本人確認を設定しますか？|Inscription réussie. Ajouter un moyen de récupération ?|Registro completado. ¿Vincular tu identidad ahora?|Registriert. Jetzt Kontaktdaten verknüpfen?|Регистрация завершена. Привязать контакты?|가입 완료. 지금 계정 인증 수단을 연결할까요?
SmsPreview|号码已保存，未验证|號碼已儲存，未驗證|ཨང་གྲངས་ཉར་ཟིན། ར་སྤྲོད་མེད།|Number saved, unverified|電話番号を保存しました（未確認）|Numéro enregistré, non vérifié|Número guardado sin verificar|Nummer gespeichert, nicht bestätigt|Номер сохранён, не подтверждён|번호가 저장되었습니다. 미인증 상태입니다.
WeakPassword|密码过于常见，请换一个|密碼過於常見，請換一個|གསང་ཚིག་གཞན་འདེམས།|Choose a less common password|一般的でないパスワードにしてください|Choisissez un mot de passe moins courant|Elige una contraseña menos común|Weniger übliches Passwort wählen|Выберите менее частый пароль|흔하지 않은 비밀번호를 사용하세요
PasswordLimit|密码须为 {0}～128 个字符|密碼須為 {0}～128 個字元|གསང་ཨང་ཡིག་འབྲུ་ {0}–128 ཡིན་དགོས།|Use {0}–128 characters|{0}～128文字で入力してください|Utilisez de {0} à 128 caractères|Usa de {0} a 128 caracteres|{0}–128 Zeichen erforderlich|Введите от {0} до 128 символов|비밀번호는 {0}~128자여야 합니다
SmsTestCode|体验码（任意字符）|體驗碼（任意字元）|ཚོད་ལྟའི་ཨང་གྲངས།|Test code (any characters)|体験コード（任意の文字）|Code d’essai (texte libre)|Código de prueba (cualquier carácter)|Testcode (beliebige Zeichen)|Пробный код (любые символы)|체험 코드 (임의의 문자)
SafetyTitle|账号安全|帳號安全|རྩིས་ཐོའི་བདེ་འཇགས།|Account security|アカウントの安全|Sécurité du compte|Seguridad de la cuenta|Kontosicherheit|Безопасность аккаунта|계정 보안
SafetyStatus|查询改密或注销进度|查詢改密或註銷進度|གསང་གྲངས་བརྗེ་བའམ་རྩིས་ཐོ་སུབ་པའི་གནས་ཚུལ།|Check password change or deletion|パスワード変更・退会の状況|Suivre une modification ou suppression|Consultar cambio de clave o baja|Passwortänderung oder Löschung prüfen|Статус смены пароля или удаления|비밀번호 변경 또는 탈퇴 진행 확인
SafetyReview|请重新登录，或在登录页查询进度|請重新登入，或在登入頁查詢進度|ཡང་བསྐྱར་ནང་འཛུལ་བྱེད་པའམ་གནས་ཚུལ་བཤེར།|Sign in again or check the request on the sign-in page.|再ログインするか、ログイン画面で状況をご確認ください|Reconnectez-vous ou consultez le suivi sur la page de connexion|Vuelve a entrar o consulta la solicitud al iniciar sesión|Erneut anmelden oder Anfrage auf der Anmeldeseite prüfen|Войдите снова или проверьте запрос на странице входа|다시 로그인하거나 로그인 화면에서 진행 상황을 확인하세요
SafetyEmpty|本机没有该账号的请求记录|本機沒有此帳號的請求紀錄|འཕྲུལ་ཆས་འདིར་ཞུ་ཡིག་མེད།|No request for this account on this device|この端末に該当する申請はありません|Aucune demande locale pour ce compte|No hay solicitudes locales para esta cuenta|Keine lokale Anfrage für dieses Konto|На устройстве нет запроса для этого аккаунта|이 기기에 해당 계정의 요청 기록이 없습니다
SafetyPassword|修改密码|修改密碼|གསང་གྲངས་བརྗེ།|Change password|パスワード変更|Changer le mot de passe|Cambiar contraseña|Passwort ändern|Сменить пароль|비밀번호 변경
SafetyCodes|生成恢复码|產生復原碼|སླར་གསོའི་ཨང་བཟོ།|Generate codes|復旧コード発行|Générer des codes|Generar códigos|Codes erstellen|Создать коды|복구 코드 생성
SafetyDelete|注销账号|註銷帳號|རྩིས་ཐོ་སུབ།|Delete account|アカウント削除|Supprimer le compte|Eliminar cuenta|Konto löschen|Удалить аккаунт|회원 탈퇴
SafetyCheck|查询进度|查詢進度|གནས་ཚུལ་བཤེར།|Check status|状況を確認|Vérifier l’état|Consultar estado|Status prüfen|Проверить статус|진행 확인
SafetyRetry|重试原请求|重試原請求|ཞུ་ཡིག་སྔ་མ་བསྐྱར་ཚོད།|Retry original request|元の申請を再試行|Réessayer la demande initiale|Reintentar solicitud original|Anfrage erneut versuchen|Повторить исходный запрос|기존 요청 재시도
SafetyCancelDelete|撤销注销申请|撤銷註銷申請|རྩིས་ཐོ་སུབ་པ་ཕྱིར་འཐེན།|Cancel account deletion|削除申請を取り消す|Annuler la suppression|Cancelar eliminación|Löschung widerrufen|Отменить удаление|탈퇴 신청 취소
SafetyClose|关闭|關閉|སྒོ་རྒྱག|Close|閉じる|Fermer|Cerrar|Schließen|Закрыть|닫기
SafetyCodesHint|请输入当前密码。生成后旧恢复码全部失效。|請輸入目前密碼。產生後舊復原碼全部失效。|ད་ལྟའི་གསང་གྲངས་འཇུག སླར་གསོའི་ཨང་རྙིང་པ་ནུས་མེད་འགྱུར།|Enter your current password. New codes invalidate all previous codes.|現在のパスワードを入力してください。古い復旧コードはすべて無効になります。|Saisissez votre mot de passe actuel. Tous les anciens codes seront invalidés.|Introduce la contraseña actual. Todos los códigos anteriores dejarán de funcionar.|Aktuelles Passwort eingeben. Alle bisherigen Codes werden ungültig.|Введите текущий пароль. Все старые коды станут недействительными.|현재 비밀번호를 입력하세요. 기존 복구 코드는 모두 무효화됩니다.
SafetyChangeHint|输入并确认新密码（{0}～128 个字符），修改后请重新登录。|輸入並確認新密碼（{0}～128 個字元），修改後請重新登入。|གསང་ཨང་གསར་པ་ཡིག་འབྲུ་{0}–128 ཐེངས་གཉིས་འཇུག བསྐྱར་དུ་ནང་འཛུལ་བྱོས།|Confirm a new password ({0}–128 characters), then sign in again.|新しいパスワード（{0}～128文字）を2回入力し、変更後に再ログインしてください。|Confirmez le nouveau mot de passe ({0} à 128 caractères), puis reconnectez-vous.|Confirma la contraseña nueva ({0}–128 caracteres) y vuelve a iniciar sesión.|Neues Passwort ({0}–128 Zeichen) bestätigen und erneut anmelden.|Подтвердите новый пароль ({0}–128 символов) и войдите снова.|새 비밀번호({0}~128자)를 두 번 입력하고 다시 로그인하세요.
SafetyDeleteHint|申请注销将退出所有设备。宽限期内可在登录页撤销，完成后无法恢复。|申請註銷將登出所有裝置。寬限期內可在登入頁撤銷，完成後無法復原。|འཕྲུལ་ཆས་ཚང་མ་ནས་ཕྱིར་འཐོན། དུས་བཅད་ནང་ཕྱིར་འཐེན་ཆོག རྗེས་སུ་སླར་གསོ་མི་ཐུབ།|All devices will be signed out. Cancel on the sign-in page before the deadline. Completed deletion is permanent.|すべての端末からログアウトします。期限内はログイン画面から取り消せます。削除後は元に戻せません。|Tous les appareils seront déconnectés. Annulez sur la page de connexion avant l’échéance. La suppression sera définitive.|Se cerrarán todas las sesiones. Puedes cancelar en el acceso antes del plazo. Una vez completada, la baja es irreversible.|Alle Geräte werden abgemeldet. Auf der Anmeldeseite fristgerecht widerrufen. Die Löschung ist endgültig.|Все сеансы завершатся. До истечения срока отмените запрос на странице входа. Удаление необратимо.|모든 기기에서 로그아웃합니다. 기한 내 로그인 화면에서 취소할 수 있습니다. 탈퇴 후 복구할 수 없습니다.
SafetyDeadline|可撤销至|可撤銷至|ཕྱིར་འཐེན་དུས་བཅད།|Cancel by|取消期限|Annulation avant le|Cancelar antes de|Widerruf bis|Отменить до|취소 기한
SafetyOriginal|请重新输入原请求的凭据|請重新輸入原請求的憑證|ཞུ་ཡིག་སྔ་མའི་དཔང་ཡིག་བསྐྱར་འཇུག|Re-enter the credentials for this request|元の申請の認証情報を再入力|Saisissez les identifiants initiaux|Introduce las credenciales de la solicitud|Ursprüngliche Zugangsdaten erneut eingeben|Введите данные исходного запроса|기존 요청의 인증 정보를 다시 입력하세요
SafetyCodesOnce|请立即安全保存。离开此窗口后不再显示。|請立即安全儲存。離開此視窗後不再顯示。|ད་ལྟ་བདེ་འཇགས་ངང་ཉར་རོགས། སྒེའུ་ཁུང་ནས་ཕྱིར་བུད་རྗེས་སྟོན་མི་ཐུབ།|Save these codes securely now. They disappear when you leave this window.|今すぐ安全に保存してください。画面を離れると表示が消えます。|Conservez-les en lieu sûr. Ils disparaîtront en quittant la fenêtre.|Guárdalos ahora. Se ocultan al salir de esta ventana.|Jetzt sicher speichern. Beim Verlassen des Fensters verschwinden die Codes.|Сохраните коды сейчас. При переходе в другое окно они исчезнут.|지금 안전하게 저장하세요. 창을 벗어나면 사라집니다.
SafetyUnknown|未能确认结果，请先查询进度|未能確認結果，請先查詢進度|འབྲས་བུ་ངེས་མེད། གནས་ཚུལ་བཤེར་རོགས།|Result unconfirmed. Check the request first.|結果は未確認です。状況をご確認ください。|Résultat inconnu. Vérifiez l’état.|Resultado incierto. Consulta el estado.|Ergebnis offen. Status prüfen.|Результат неизвестен. Проверьте статус.|결과가 불분명합니다. 진행 상황을 확인하세요.
Safety_unknown|待核对|待核對|བཤེར་དགོས།|Unconfirmed|未確認|À vérifier|Por confirmar|Unbestätigt|Не подтверждено|미확인
Safety_requested|注销申请已受理|註銷申請已受理|སུབ་པའི་ཞུ་ཡིག་དང་ལེན།|Deletion requested|削除申請受付済み|Suppression demandée|Eliminación solicitada|Löschung beantragt|Удаление запрошено|탈퇴 신청 접수
Safety_cancel_pending|正在撤销注销申请|正在撤銷註銷申請|ཕྱིར་འཐེན་བྱེད་བཞིན།|Cancellation pending|取消処理中|Annulation en cours|Cancelación en curso|Widerruf läuft|Выполняется отмена|취소 처리 중
Safety_changed|密码已修改|密碼已修改|གསང་གྲངས་བརྗེས་ཟིན།|Password changed|変更済み|Mot de passe modifié|Contraseña modificada|Passwort geändert|Пароль изменён|변경 완료
Safety_pending|待处理|待處理|ཐག་གཅོད་སྒུག་བཞིན།|Pending|保留中|En attente|Pendiente|Ausstehend|Ожидание|대기 중
Safety_retired|原请求已失效|原請求已失效|ཞུ་ཡིག་རྙིང་པ་ནུས་མེད།|Request expired|失効済み|Demande expirée|Solicitud caducada|Anfrage abgelaufen|Запрос истёк|요청 만료
Safety_cancelled|注销已撤销|註銷已撤銷|སུབ་པ་ཕྱིར་འཐེན་ཟིན།|Deletion cancelled|削除取消済み|Suppression annulée|Eliminación cancelada|Löschung widerrufen|Удаление отменено|탈퇴 취소됨
Safety_completed|账号已注销|帳號已註銷|རྩིས་ཐོ་བསུབས་ཟིན།|Account deleted|削除完了|Compte supprimé|Cuenta eliminada|Konto gelöscht|Аккаунт удалён|탈퇴 완료
Safety_processing|正在注销|正在註銷|རྩིས་ཐོ་སུབ་བཞིན།|Deleting account|削除中|Suppression en cours|Eliminando cuenta|Löschung läuft|Выполняется удаление|탈퇴 처리 중
""".Split('\n').Select(row => row.TrimEnd('\r').Split('|')).ToArray();
}
