import { adminMembershipLabels } from "./AdminMembershipLabels";
import { adminReportLabels } from "./AdminReportLabels";
import { adminWebsiteContactLabels } from "./AdminWebsiteContactLabels";
import { workbenchLabels } from "./AdminWorkbenchLabels";
export const languages: Record<string, string> = {
  "zh-CN": "简体中文",
  "zh-TW": "繁體中文",
  bo: "བོད་ཡིག",
  en: "English",
  ja: "日本語",
  fr: "Français",
  es: "Español",
  de: "Deutsch",
  ru: "Русский",
  ko: "한국어",
};
export const languageFlags: Record<string, string> = {
  "zh-CN": "🇨🇳", "zh-TW": "🇨🇳", bo: "🇨🇳", en: "🇬🇧", ja: "🇯🇵",
  fr: "🇫🇷", es: "🇪🇸", de: "🇩🇪", ru: "🇷🇺", ko: "🇰🇷",
};

export function browserLanguage(): string {
  for (const option of navigator.languages?.length ? navigator.languages : [navigator.language]) {
    const [base, ...variant] = option.toLowerCase().split("-");
    if (base === "zh") return variant.some(part => ["hant", "tw", "hk", "mo"].includes(part)) ? "zh-TW" : "zh-CN";
    if (Object.hasOwn(languages, base)) return base;
  }
  return "zh-CN";
}
const keys =
  "messages|contacts|favorites|settings|connect|search|newChat|signIn|register|recovery|username|password|displayName|cancel|back|theme|light|dark|system|language|font|small|normal|large|notifications|logout|offline|online|retry|send|placeholder|attachment|reply|edit|recall|pin|unpin|favorite|unfavorite|forward|members|info|emptyChats|emptyMessages|emptyContacts|noResults|reload|saved|copied|failure|pending|accepted|privacy|server|serverHint|loginHint|recoveryCode|newPassword|createGroup|direct|chooseMembers|copy|download|confirmRecall|welcome|welcomeText|passwordHint|close|accept|reject|remove|block|unblock|localData|devices|generateCodes|recoveryWarning|save|title|noSelection|secure|unknownResult|searchPeople|group|note|working|connectionError|sessionExpired|manage|notSupported|add|attachmentLimit|showPassword|connectedTo|localOnly|emptyFavorites|requestSent|profile|about|restoreChanged|emoji|react|otp|otpRequired|authFailed|admin|report|reportReason|accountState|active|banned|tombstoned|reason|permanent|capabilities|submit|reports|resolved|rejected|pendingReview|renameGroup|leaveGroup|transferOwner|owner|otpHint|avatar|changeAvatar|avatarLimit|avatarChecked|contentUnavailable|readOnlyConversation|myReports|stopRetry|reviewedReport|reportActionRequired|unread|on|off|reopenRequests|inboundOpen|inboundDenied|sendAdmissionChanged|sendPermissionUnavailable|loadMore|mentions|mentionAll|mentionedYou|mentionsUnread|announcement|noAnnouncement|announcementUnavailable|announcementExpired|setAnnouncement|clearAnnouncement|expiry|noExpiry|oneHour|oneDay|oneWeek|forwardSourceUpdated|forwardPending|forwarded|authRefreshUnknown|authContextChanged|authDeliveryExpired|authInitialUnknown|authOriginalProofConfirm|authRecoveryUnavailable|syncRestricted|syncStoreChanged|authOTPInvalid|authOTPReplay";
const rows: Record<string, string> = {
  "zh-CN":
    "消息|联系人|收藏|设置|连接服务器|搜索消息或联系人|发起聊天|登录|注册|找回密码|用户名|密码|显示名称|取消|返回|外观|浅色|深色|跟随系统|语言|字号|小|标准|大|通知|退出登录|离线|已连接|重试|发送|写一条消息…|添加附件|回复|编辑|撤回|置顶|取消置顶|收藏|取消收藏|转发|成员|会话详情|还没有会话|从一句问候开始|还没有联系人|没有找到结果|重新加载|已保存|已复制|操作未完成，请重试。|待发送|已接受|隐私与安全|服务器地址|填写你自己部署的 HTTPS 地址|登录你的服务器，继续聊天。|恢复码|新密码|创建群聊|私聊|选择联系人|复制|下载|撤回这条消息？|让沟通，自然发生。|属于你的消息空间，安静、清晰，随时连接。|至少15个字符，支持空格和密码管理器|关闭|接受|拒绝|移除|拉黑|解除拉黑|本地数据|登录设备|生成恢复码|恢复码仅展示一次，请保存在安全位置。|保存|名称|选择一个会话|安全连接|结果待确认，请勿重复操作。|搜索用户|群聊|笔记|处理中…|无法连接服务器，请检查地址与证书。|会话已失效，请重新登录。|管理|当前能力尚未启用|添加|附件超过允许大小|显示密码|当前服务器|仅本机|收藏的消息会出现在这里|申请已发送|个人资料|关于|服务器已恢复数据，旧待发送消息已冻结，请重新登录核对。|表情|回应|验证器验证码|请输入管理员验证器验证码。|用户名、密码或验证信息不正确。|管理后台|举报|举报原因|账号状态|正常|封禁|墓碑|理由|永久封禁|功能开关|提交|处理举报|已解决|驳回|待处理|重命名群聊|退出群聊|转让群主|群主|请输入验证器的六位验证码。|头像|更换头像|请选择不超过2MiB的静态JPEG或PNG。|已核对头像操作，当前头像以服务器为准。|内容暂不可用|此会话目前只读|我的举报|停止重试|已审核|需进一步处理|未读|已开启|已关闭|允许对方重新申请|允许对方向我发起新申请|已关闭对方向我的申请|发送资格已变更，原待发送消息已冻结。请重新编写要发送的消息。|当前不能发送，请检查好友或成员状态。草稿会保留。|加载更多|提及成员|提及全体|提及你|未读提及|群公告|暂无公告|公告原消息不可用|公告已到期|设为群公告|清除公告|有效期|不过期|1小时|1天|7天|原消息已更新，请核对后重新选择转发。|转发待确认|已转发|续期结果待确认，已停止自动重试。请重新验证身份。|登录账号或实例已变化。请重新登录核对。|原登录交付已到期。请再次验证身份，安全替换原会话。|登录结果待确认。请再次提交相同账号，核对原登录请求。|请确认输入的是原请求使用的同一密码和验证码。|当前服务器无法安全恢复原登录。请稍后重新加载再试。|聊天内容暂不可用，正在重新校验。草稿已保留。|本机消息存储已变更，请重新验证身份。原待发送记录不会自动迁移。|验证码无效。请输入手机验证器当前显示的 6 位数字。|这组验证码已用过。请等验证器显示下一组数字，再点登录。",
  "zh-TW":
    "訊息|聯絡人|收藏|設定|連接伺服器|搜尋訊息或聯絡人|開始聊天|登入|註冊|找回密碼|使用者名稱|密碼|顯示名稱|取消|返回|外觀|淺色|深色|跟隨系統|語言|字體大小|小|標準|大|通知|登出|離線|已連接|重試|傳送|寫一則訊息…|新增附件|回覆|編輯|收回|置頂|取消置頂|收藏|取消收藏|轉傳|成員|對話詳情|還沒有對話|從一句問候開始|還沒有聯絡人|沒有找到結果|重新載入|已儲存|已複製|操作未完成，請重試。|待傳送|已接受|隱私與安全|伺服器位址|填寫自己部署的 HTTPS 位址|登入你的伺服器，繼續聊天。|復原碼|新密碼|建立群組|私人對話|選擇聯絡人|複製|下載|收回這則訊息？|讓溝通，自然發生。|屬於你的訊息空間，安靜、清晰，隨時連接。|至少15個字元，支援空格和密碼管理器|關閉|接受|拒絕|移除|封鎖|解除封鎖|本機資料|登入裝置|產生復原碼|復原碼僅顯示一次，請安全保存。|儲存|名稱|選擇一個對話|安全連接|結果待確認，請勿重複操作。|搜尋使用者|群組|筆記|處理中…|無法連接伺服器，請檢查位址與憑證。|工作階段已失效，請重新登入。|管理|目前功能尚未啟用|新增|附件超過允許大小|顯示密碼|目前伺服器|僅本機|收藏的訊息會顯示在這裡|申請已傳送|個人資料|關於|伺服器已復原資料，舊待傳送訊息已凍結，請重新登入核對。|表情|回應|驗證器驗證碼|請輸入管理員驗證器驗證碼。|使用者名稱、密碼或驗證資料不正確。|管理後台|檢舉|檢舉原因|帳號狀態|正常|封鎖|墓碑|理由|永久封鎖|功能開關|提交|處理檢舉|已解決|駁回|待處理|重新命名群組|退出群組|轉讓群主|群主|請輸入驗證器的六位數驗證碼。|頭像|更換頭像|請選擇不超過2MiB的靜態JPEG或PNG。|已核對頭像操作，以伺服器目前頭像為準。|內容暫時無法使用|此對話目前為唯讀|我的檢舉|停止重試|已審核|需進一步處理|未讀|已開啟|已關閉|允許對方重新申請|允許對方向我發起新申請|已關閉對方向我的申請|傳送資格已變更，原待傳送訊息已凍結。請重新編寫要傳送的訊息。|目前無法傳送，請檢查好友或成員狀態。草稿會保留。|載入更多|提及成員|提及全體|提及你|未讀提及|群組公告|暫無公告|公告原訊息無法使用|公告已到期|設為群組公告|清除公告|有效期間|不過期|1小時|1天|7天|原訊息已更新，請核對後重新選擇轉傳。|轉傳待確認|已轉傳|續期結果待確認，已停止自動重試。請重新驗證身分。|登入帳號或實例已變更。請重新登入核對。|原登入交付已到期。請再次驗證身分，安全替換原工作階段。|登入結果待確認。請再次提交相同帳號，核對原登入請求。|請確認輸入的是原請求使用的相同密碼和驗證碼。|目前伺服器無法安全恢復原登入。請稍後重新載入再試。|聊天內容暫時無法使用，正在重新驗證。草稿已保留。|本機訊息儲存已變更，請重新驗證身分。原待傳送紀錄不會自動移轉。|驗證碼無效。請輸入手機驗證器目前顯示的 6 位數字。|這組驗證碼已使用。請等驗證器顯示下一組數字，再點登入。",
  en:
    "Messages|Contacts|Saved|Settings|Connect to server|Search messages or people|New conversation|Sign in|Create account|Recover account|Username|Password|Display name|Cancel|Back|Appearance|Light|Dark|System|Language|Text size|Small|Default|Large|Notifications|Sign out|Offline|Connected|Try again|Send|Write a message…|Add attachment|Reply|Edit|Recall|Pin|Unpin|Save message|Unsave|Forward|Members|Conversation details|No conversations yet|Start with a hello|No contacts yet|No results found|Reload|Saved|Copied|Could not complete this action. Please try again.|Pending|Accepted|Privacy and security|Server address|Enter your own HTTPS server address|Sign in to your server and keep the conversation going.|Recovery code|New password|Create group|Direct message|Choose people|Copy|Download|Recall this message?|Conversation, naturally.|Your own quiet space for clear, connected conversations.|At least 15 characters. Spaces and password managers welcome.|Close|Accept|Decline|Remove|Block|Unblock|Local data|Signed-in devices|Generate recovery codes|Recovery codes appear only once. Store them safely.|Save|Name|Choose a conversation|Secure connection|Result unknown. Check before trying again.|Find people|Group|Notes|Working…|Cannot connect. Check your address and certificate.|Your session expired. Please sign in again.|Manage|This capability is not enabled yet|Add|Attachment exceeds the size limit|Show password|Current server|On this device only|Saved messages will appear here|Request sent|Profile|About|Server data was restored. Earlier pending messages are frozen. Sign in again to review.|Emoji|React|Authenticator code|Enter your administrator authenticator code.|Username, password or verification details are incorrect.|Administration|Report|Reason for reporting|Account state|Active|Banned|Tombstoned|Reason|Permanent ban|Capabilities|Submit|Review reports|Resolved|Rejected|Pending|Rename group|Leave group|Transfer ownership|Owner|Enter the six-digit authenticator code.|Avatar|Change avatar|Choose a static JPEG or PNG up to 2 MiB.|Avatar operation checked. Showing the current server profile.|Content temporarily unavailable|This conversation is read-only|My reports|Stop retrying|Reviewed|Further action required|Unread|On|Off|Reopen incoming requests|New incoming requests are allowed|Incoming requests are closed|Sending permission changed. Earlier pending messages are frozen. Compose a new message to send.|Sending is unavailable. Check your contact or membership status. Your draft is retained.|Load more|Mention members|Mention everyone|Mentioned you|Unread mentions|Group announcement|No announcement|The announcement source is unavailable|Announcement expired|Set as announcement|Clear announcement|Expires after|No expiry|1 hour|1 day|7 days|The source changed. Review it and select forward again.|Forward awaiting confirmation|Forwarded|Renewal outcome is unknown. Automatic retries stopped. Verify your identity again.|The account or server instance changed. Sign in again to review.|The original sign-in delivery expired. Verify again to safely replace that session.|Sign-in outcome is unknown. Submit the same account again to check the original request.|Confirm that these are the same password and verification code used for the original request.|This server cannot safely resume the original sign-in. Reload and try again later.|Chat content is temporarily unavailable while it is checked again. Drafts are preserved.|Local message storage has changed. Verify your identity again. Pending messages will stay in their original space.|Invalid code. Enter the six digits currently shown in your authenticator app.|This code has already been used. Wait for a new code, then sign in.",
  ja:
    "メッセージ|連絡先|保存済み|設定|サーバーに接続|メッセージや連絡先を検索|新しいチャット|ログイン|新規登録|アカウント復旧|ユーザー名|パスワード|表示名|キャンセル|戻る|外観|ライト|ダーク|システム|言語|文字サイズ|小|標準|大|通知|ログアウト|オフライン|接続済み|再試行|送信|メッセージを入力…|添付ファイル|返信|編集|送信取消|固定|固定解除|保存|保存解除|転送|メンバー|チャット詳細|チャットがありません|挨拶から始めましょう|連絡先がありません|結果がありません|再読み込み|保存しました|コピーしました|操作できませんでした。再試行してください。|送信待ち|受付済み|プライバシーと安全|サーバーアドレス|自分のHTTPSサーバーを入力|サーバーにログインして会話を続けましょう。|復旧コード|新しいパスワード|グループ作成|個別チャット|連絡先を選択|コピー|ダウンロード|このメッセージを取り消しますか？|会話を、自然に。|自分だけの静かで明快なメッセージ空間。|15文字以上。空白とパスワード管理に対応。|閉じる|承認|拒否|削除|ブロック|ブロック解除|ローカルデータ|ログイン端末|復旧コードを生成|復旧コードは一度だけ表示されます。安全に保存してください。|保存|名前|チャットを選択|安全な接続|結果を確認してから再試行してください。|ユーザー検索|グループ|メモ|処理中…|接続できません。アドレスと証明書を確認してください。|セッションが切れました。再ログインしてください。|管理|この機能はまだ有効ではありません|追加|添付ファイルのサイズ超過|パスワードを表示|現在のサーバー|この端末のみ|保存したメッセージが表示されます|リクエストを送信しました|プロフィール|このアプリについて|サーバーが復元されました。以前の送信待ちは停止中です。再ログインして確認してください。|絵文字|リアクション|認証コード|管理者の認証コードを入力してください。|ユーザー名、パスワードまたは認証情報が正しくありません。|管理画面|報告|報告理由|アカウント状態|有効|停止|削除済み記録|理由|無期限停止|機能設定|送信|報告を確認|解決済み|却下|確認待ち|グループ名変更|グループ退出|所有権を移譲|所有者|認証アプリの6桁コードを入力してください。|プロフィール画像|画像を変更|2MiB以下の静止JPEGまたはPNGを選んでください。|画像操作を確認しました。サーバーの現在の画像を表示します。|内容を一時的に表示できません|この会話は現在読み取り専用です|自分の通報|再試行を終了|確認済み|追加の対応が必要|未読|オン|オフ|受信リクエストを再開|新しい受信リクエストを許可しています|受信リクエストを停止しています|送信資格が変更されました。以前の送信待ちは停止しました。新しいメッセージを作成してください。|現在送信できません。友だちまたはメンバーの状態を確認してください。下書きは保持されます。|さらに読み込む|メンバーにメンション|全員にメンション|あなたへのメンション|未読メンション|グループのお知らせ|お知らせはありません|お知らせの元メッセージを利用できません|お知らせの期限が切れました|お知らせに設定|お知らせを解除|有効期間|期限なし|1時間|1日|7日|元のメッセージが更新されました。確認して再度選択してください。|転送の確認待ち|転送済み|更新結果を確認できません。自動再試行を停止しました。本人確認をやり直してください。|アカウントまたはサーバーが変わりました。再ログインして確認してください。|元のログイン応答の有効期限が切れました。再認証してセッションを安全に置き換えてください。|ログイン結果は未確認です。同じアカウントで再送信して元の要求を確認してください。|元の要求と同じパスワードと確認コードであることを確認してください。|このサーバーでは元のログインを安全に復元できません。後で再読み込みしてお試しください。|チャット内容を再確認しています。下書きは保持されています。|端末のメッセージ保存領域が変更されました。本人確認をやり直してください。送信待ちのメッセージは元の領域に保持されます。|確認コードが無効です。認証アプリに現在表示されている6桁の数字を入力してください。|このコードは使用済みです。新しいコードが表示されてからログインしてください。",
  fr:
    "Messages|Contacts|Enregistrés|Réglages|Connexion au serveur|Rechercher un message ou un contact|Nouvelle discussion|Connexion|Créer un compte|Récupérer le compte|Identifiant|Mot de passe|Nom affiché|Annuler|Retour|Apparence|Clair|Sombre|Système|Langue|Taille du texte|Petite|Normale|Grande|Notifications|Déconnexion|Hors ligne|Connecté|Réessayer|Envoyer|Écrire un message…|Joindre un fichier|Répondre|Modifier|Retirer|Épingler|Désépingler|Enregistrer|Retirer des favoris|Transférer|Membres|Détails de la discussion|Aucune discussion|Commencez par un bonjour|Aucun contact|Aucun résultat|Recharger|Enregistré|Copié|Action impossible. Veuillez réessayer.|En attente|Accepté|Confidentialité et sécurité|Adresse du serveur|Saisissez votre adresse HTTPS|Connectez-vous à votre serveur pour discuter.|Code de récupération|Nouveau mot de passe|Créer un groupe|Message privé|Choisir des contacts|Copier|Télécharger|Retirer ce message ?|La conversation, naturellement.|Votre espace pour des échanges calmes et clairs.|15 caractères minimum. Espaces et gestionnaires acceptés.|Fermer|Accepter|Refuser|Retirer|Bloquer|Débloquer|Données locales|Appareils connectés|Générer des codes|Les codes ne sont affichés qu’une fois. Conservez-les en sécurité.|Enregistrer|Nom|Choisissez une discussion|Connexion sécurisée|Résultat inconnu. Vérifiez avant de réessayer.|Rechercher des personnes|Groupe|Notes|En cours…|Connexion impossible. Vérifiez l’adresse et le certificat.|Session expirée. Reconnectez-vous.|Gérer|Cette fonction n’est pas encore activée|Ajouter|Pièce jointe trop volumineuse|Afficher le mot de passe|Serveur actuel|Sur cet appareil|Vos messages enregistrés apparaîtront ici|Demande envoyée|Profil|À propos|Le serveur a été restauré. Les anciens envois sont suspendus. Reconnectez-vous pour vérifier.|Émojis|Réagir|Code d’authentification|Saisissez votre code administrateur.|Identifiant, mot de passe ou vérification incorrects.|Administration|Signaler|Motif du signalement|État du compte|Actif|Suspendu|Compte supprimé|Motif|Suspension permanente|Fonctionnalités|Envoyer|Examiner les signalements|Résolu|Rejeté|En attente|Renommer le groupe|Quitter le groupe|Transférer la propriété|Propriétaire|Saisissez le code à six chiffres.|Avatar|Changer d’avatar|Choisissez un JPEG ou PNG statique de 2 Mio maximum.|Opération vérifiée. Le profil actuel du serveur est affiché.|Contenu temporairement indisponible|Cette conversation est en lecture seule|Mes signalements|Arrêter les tentatives|Examiné|Action complémentaire requise|Non lus|Activé|Désactivé|Rouvrir les demandes reçues|Les nouvelles demandes reçues sont autorisées|Les demandes reçues sont fermées|Le droit d’envoi a changé. Les anciens messages en attente sont gelés. Rédigez un nouveau message.|Envoi indisponible. Vérifiez le contact ou votre appartenance. Le brouillon est conservé.|Charger la suite|Mentionner des membres|Mentionner tout le monde|Vous a mentionné|Mentions non lues|Annonce du groupe|Aucune annonce|Le message source est indisponible|Annonce expirée|Définir comme annonce|Effacer l’annonce|Expiration|Sans expiration|1 heure|1 jour|7 jours|Le message source a changé. Vérifiez-le et sélectionnez-le à nouveau.|Transfert à confirmer|Transféré|Le résultat du renouvellement est inconnu. Les tentatives automatiques sont arrêtées. Vérifiez à nouveau votre identité.|Le compte ou le serveur a changé. Reconnectez-vous pour vérifier.|La remise initiale a expiré. Vérifiez votre identité pour remplacer la session en sécurité.|Le résultat de connexion est inconnu. Soumettez le même compte pour vérifier la demande initiale.|Confirmez que le mot de passe et le code sont ceux de la demande initiale.|Ce serveur ne peut pas reprendre la connexion initiale en sécurité. Rechargez et réessayez plus tard.|Le contenu des discussions est temporairement indisponible pendant la vérification. Les brouillons sont conservés.|Le stockage local des messages a changé. Vérifiez à nouveau votre identité. Les messages en attente restent dans leur espace initial.|Code non valide. Saisissez les six chiffres affichés dans votre application d’authentification.|Ce code a déjà été utilisé. Attendez le code suivant, puis connectez-vous.",
  es:
    "Mensajes|Contactos|Guardados|Ajustes|Conectar al servidor|Buscar mensajes o personas|Nueva conversación|Iniciar sesión|Crear cuenta|Recuperar cuenta|Usuario|Contraseña|Nombre visible|Cancelar|Volver|Apariencia|Claro|Oscuro|Sistema|Idioma|Tamaño del texto|Pequeño|Normal|Grande|Notificaciones|Cerrar sesión|Sin conexión|Conectado|Reintentar|Enviar|Escribe un mensaje…|Adjuntar archivo|Responder|Editar|Retirar|Fijar|Desfijar|Guardar|Quitar de guardados|Reenviar|Miembros|Detalles de la conversación|Sin conversaciones|Empieza con un saludo|Sin contactos|Sin resultados|Recargar|Guardado|Copiado|No se pudo completar. Inténtalo de nuevo.|Pendiente|Aceptado|Privacidad y seguridad|Dirección del servidor|Introduce tu dirección HTTPS|Accede a tu servidor para seguir conversando.|Código de recuperación|Nueva contraseña|Crear grupo|Mensaje directo|Elegir personas|Copiar|Descargar|¿Retirar este mensaje?|Conversar, con naturalidad.|Tu espacio tranquilo para conversaciones claras.|Mínimo 15 caracteres. Admite espacios y gestores de contraseñas.|Cerrar|Aceptar|Rechazar|Eliminar|Bloquear|Desbloquear|Datos locales|Dispositivos conectados|Generar códigos|Los códigos solo aparecen una vez. Guárdalos de forma segura.|Guardar|Nombre|Elige una conversación|Conexión segura|Resultado desconocido. Comprueba antes de repetir.|Buscar personas|Grupo|Notas|Procesando…|No se puede conectar. Revisa la dirección y el certificado.|La sesión ha caducado. Vuelve a entrar.|Gestionar|Esta función aún no está habilitada|Añadir|El adjunto supera el límite de tamaño|Mostrar contraseña|Servidor actual|Solo en este dispositivo|Los mensajes guardados aparecerán aquí|Solicitud enviada|Perfil|Acerca de|Se ha restaurado el servidor. Los envíos anteriores están bloqueados. Vuelve a entrar para revisarlos.|Emojis|Reaccionar|Código de autenticación|Introduce tu código de administrador.|Usuario, contraseña o verificación incorrectos.|Administración|Denunciar|Motivo de la denuncia|Estado de la cuenta|Activa|Suspendida|Eliminada|Motivo|Suspensión permanente|Funciones|Enviar|Revisar denuncias|Resuelta|Rechazada|Pendiente|Renombrar grupo|Salir del grupo|Transferir propiedad|Propietario|Introduce el código de seis dígitos.|Avatar|Cambiar avatar|Elige un JPEG o PNG estático de hasta 2 MiB.|Operación verificada. Se muestra el perfil actual del servidor.|Contenido no disponible temporalmente|Esta conversación es de solo lectura|Mis denuncias|Dejar de reintentar|Revisado|Requiere más acciones|Sin leer|Activado|Desactivado|Reabrir solicitudes entrantes|Se permiten nuevas solicitudes entrantes|Las solicitudes entrantes están cerradas|El permiso de envío cambió. Los mensajes pendientes anteriores están congelados. Redacta un mensaje nuevo.|Envío no disponible. Revisa el contacto o tu membresía. Se conserva el borrador.|Cargar más|Mencionar miembros|Mencionar a todos|Te mencionó|Menciones sin leer|Anuncio del grupo|No hay anuncio|El mensaje original no está disponible|Anuncio caducado|Establecer como anuncio|Borrar anuncio|Caduca en|Sin caducidad|1 hora|1 día|7 días|El mensaje original cambió. Revísalo y vuelve a seleccionarlo.|Reenvío por confirmar|Reenviado|Se desconoce el resultado de la renovación. Se detuvieron los reintentos automáticos. Verifica tu identidad de nuevo.|Cambió la cuenta o el servidor. Inicia sesión de nuevo para comprobarlo.|Caducó la entrega del inicio de sesión original. Verifica tu identidad para sustituir esa sesión de forma segura.|Se desconoce el resultado del inicio de sesión. Envía la misma cuenta para comprobar la solicitud original.|Confirma que la contraseña y el código son los de la solicitud original.|Este servidor no puede recuperar el inicio de sesión original de forma segura. Recarga e inténtalo más tarde.|El contenido del chat no está disponible temporalmente durante la verificación. Los borradores se conservan.|El almacenamiento local de mensajes ha cambiado. Verifica tu identidad de nuevo. Los mensajes pendientes permanecen en su espacio original.|Código no válido. Introduce los seis dígitos que muestra tu aplicación de autenticación.|Este código ya se usó. Espera al siguiente código y vuelve a iniciar sesión.",
  de:
    "Nachrichten|Kontakte|Gespeichert|Einstellungen|Server verbinden|Nachrichten oder Kontakte suchen|Neuer Chat|Anmelden|Konto erstellen|Konto wiederherstellen|Benutzername|Passwort|Anzeigename|Abbrechen|Zurück|Darstellung|Hell|Dunkel|System|Sprache|Schriftgröße|Klein|Normal|Groß|Mitteilungen|Abmelden|Offline|Verbunden|Erneut versuchen|Senden|Nachricht schreiben…|Datei anhängen|Antworten|Bearbeiten|Zurückrufen|Anheften|Lösen|Speichern|Nicht mehr speichern|Weiterleiten|Mitglieder|Chatdetails|Noch keine Chats|Beginne mit einem Hallo|Noch keine Kontakte|Keine Ergebnisse|Neu laden|Gespeichert|Kopiert|Aktion fehlgeschlagen. Bitte erneut versuchen.|Ausstehend|Angenommen|Datenschutz und Sicherheit|Serveradresse|Eigene HTTPS-Adresse eingeben|Melde dich bei deinem Server an und chatte weiter.|Wiederherstellungscode|Neues Passwort|Gruppe erstellen|Direktnachricht|Personen auswählen|Kopieren|Herunterladen|Nachricht zurückrufen?|Gespräche, ganz natürlich.|Dein ruhiger Ort für klare Gespräche.|Mindestens 15 Zeichen. Leerzeichen und Passwortmanager erlaubt.|Schließen|Annehmen|Ablehnen|Entfernen|Blockieren|Entsperren|Lokale Daten|Angemeldete Geräte|Codes erzeugen|Codes erscheinen nur einmal. Bitte sicher aufbewahren.|Speichern|Name|Chat auswählen|Sichere Verbindung|Ergebnis unbekannt. Vor erneutem Versuch prüfen.|Personen finden|Gruppe|Notizen|Wird bearbeitet…|Keine Verbindung. Adresse und Zertifikat prüfen.|Sitzung abgelaufen. Bitte erneut anmelden.|Verwalten|Diese Funktion ist noch nicht aktiviert|Hinzufügen|Anhang überschreitet die Größenbegrenzung|Passwort anzeigen|Aktueller Server|Nur auf diesem Gerät|Gespeicherte Nachrichten erscheinen hier|Anfrage gesendet|Profil|Info|Serverdaten wurden wiederhergestellt. Frühere ausstehende Nachrichten sind gesperrt. Bitte erneut anmelden und prüfen.|Emojis|Reagieren|Authentifizierungscode|Administratorcode eingeben.|Benutzername, Passwort oder Prüfungsdaten sind falsch.|Verwaltung|Melden|Grund der Meldung|Kontostatus|Aktiv|Gesperrt|Gelöscht|Grund|Dauerhafte Sperre|Funktionen|Absenden|Meldungen prüfen|Gelöst|Abgelehnt|Ausstehend|Gruppe umbenennen|Gruppe verlassen|Eigentum übertragen|Eigentümer|Sechsstelligen Authentifizierungscode eingeben.|Profilbild|Profilbild ändern|Statische JPEG- oder PNG-Datei bis 2 MiB auswählen.|Vorgang geprüft. Das aktuelle Serverprofil wird angezeigt.|Inhalt vorübergehend nicht verfügbar|Diese Unterhaltung ist schreibgeschützt|Meine Meldungen|Wiederholung beenden|Geprüft|Weitere Maßnahmen erforderlich|Ungelesen|Ein|Aus|Eingehende Anfragen wieder erlauben|Neue eingehende Anfragen sind erlaubt|Eingehende Anfragen sind gesperrt|Die Sendeberechtigung hat sich geändert. Frühere ausstehende Nachrichten sind eingefroren. Verfassen Sie eine neue Nachricht.|Senden nicht verfügbar. Prüfen Sie Kontakt oder Mitgliedschaft. Ihr Entwurf bleibt erhalten.|Mehr laden|Mitglieder erwähnen|Alle erwähnen|Hat Sie erwähnt|Ungelesene Erwähnungen|Gruppenankündigung|Keine Ankündigung|Ursprüngliche Nachricht nicht verfügbar|Ankündigung abgelaufen|Als Ankündigung festlegen|Ankündigung entfernen|Gültigkeitsdauer|Kein Ablauf|1 Stunde|1 Tag|7 Tage|Die Quelle wurde geändert. Prüfen und erneut auswählen.|Weiterleitung unbestätigt|Weitergeleitet|Das Ergebnis der Erneuerung ist unbekannt. Automatische Wiederholungen wurden gestoppt. Bitte erneut authentifizieren.|Konto oder Server hat sich geändert. Bitte erneut anmelden und prüfen.|Die ursprüngliche Anmeldeauslieferung ist abgelaufen. Erneut authentifizieren, um die Sitzung sicher zu ersetzen.|Das Anmeldeergebnis ist unbekannt. Dasselbe Konto erneut senden, um die ursprüngliche Anfrage zu prüfen.|Bestätigen Sie, dass Passwort und Code mit der ursprünglichen Anfrage übereinstimmen.|Dieser Server kann die ursprüngliche Anmeldung nicht sicher fortsetzen. Später neu laden und erneut versuchen.|Die Chatinhalte werden erneut geprüft und sind vorübergehend nicht verfügbar. Entwürfe bleiben erhalten.|Der lokale Nachrichtenspeicher hat sich geändert. Bitte die Identität erneut bestätigen. Ausstehende Nachrichten bleiben in ihrem ursprünglichen Bereich.|Der Code ist ungültig. Geben Sie die sechs Ziffern ein, die Ihre Authenticator-App gerade anzeigt.|Dieser Code wurde bereits verwendet. Warten Sie auf den nächsten Code und melden Sie sich an.",
  ru:
    "Сообщения|Контакты|Сохранённое|Настройки|Подключить сервер|Поиск сообщений и контактов|Новый чат|Войти|Создать аккаунт|Восстановить аккаунт|Имя пользователя|Пароль|Отображаемое имя|Отмена|Назад|Оформление|Светлое|Тёмное|Системное|Язык|Размер текста|Маленький|Обычный|Большой|Уведомления|Выйти|Не в сети|Подключено|Повторить|Отправить|Напишите сообщение…|Прикрепить файл|Ответить|Изменить|Отозвать|Закрепить|Открепить|Сохранить|Убрать из сохранённого|Переслать|Участники|Сведения о чате|Пока нет чатов|Начните с приветствия|Пока нет контактов|Ничего не найдено|Обновить|Сохранено|Скопировано|Не удалось выполнить действие. Повторите попытку.|Ожидает отправки|Принято|Конфиденциальность и безопасность|Адрес сервера|Введите адрес своего HTTPS-сервера|Войдите на свой сервер и продолжайте общение.|Код восстановления|Новый пароль|Создать группу|Личное сообщение|Выберите людей|Копировать|Скачать|Отозвать сообщение?|Общение — естественно.|Ваше спокойное пространство для ясного общения.|Не менее 15 символов. Пробелы и менеджеры паролей разрешены.|Закрыть|Принять|Отклонить|Удалить|Заблокировать|Разблокировать|Локальные данные|Устройства|Создать коды|Коды отображаются один раз. Сохраните их в безопасном месте.|Сохранить|Название|Выберите чат|Безопасное соединение|Результат неизвестен. Проверьте перед повтором.|Найти людей|Группа|Заметки|Обработка…|Нет соединения. Проверьте адрес и сертификат.|Сеанс истёк. Войдите снова.|Управление|Функция пока не включена|Добавить|Превышен размер вложения|Показать пароль|Текущий сервер|Только на этом устройстве|Сохранённые сообщения появятся здесь|Запрос отправлен|Профиль|О приложении|Данные сервера восстановлены. Старые ожидающие сообщения заморожены. Войдите снова для проверки.|Эмодзи|Реакция|Код аутентификатора|Введите код администратора.|Неверное имя, пароль или данные проверки.|Управление|Пожаловаться|Причина жалобы|Состояние аккаунта|Активен|Заблокирован|Удалён|Причина|Бессрочная блокировка|Возможности|Отправить|Рассмотреть жалобы|Решено|Отклонено|Ожидает|Переименовать группу|Покинуть группу|Передать владение|Владелец|Введите шестизначный код аутентификатора.|Аватар|Изменить аватар|Выберите статичный JPEG или PNG до 2 МиБ.|Операция проверена. Показан текущий профиль сервера.|Содержимое временно недоступно|Этот чат доступен только для чтения|Мои жалобы|Прекратить повторы|Рассмотрено|Требуются дополнительные действия|Непрочитанные|Включено|Выключено|Разрешить входящие запросы снова|Новые входящие запросы разрешены|Входящие запросы закрыты|Право отправки изменилось. Прежние ожидающие сообщения заморожены. Напишите новое сообщение.|Отправка недоступна. Проверьте контакт или членство. Черновик сохранён.|Загрузить ещё|Упомянуть участников|Упомянуть всех|Вас упомянули|Непрочитанные упоминания|Объявление группы|Нет объявления|Исходное сообщение недоступно|Срок объявления истёк|Сделать объявлением|Удалить объявление|Срок действия|Без срока|1 час|1 день|7 дней|Исходное сообщение изменилось. Проверьте и выберите снова.|Пересылка ожидает подтверждения|Переслано|Результат продления неизвестен. Автоматические повторы остановлены. Подтвердите личность заново.|Учётная запись или сервер изменились. Войдите заново для проверки.|Срок выдачи исходного входа истёк. Подтвердите личность, чтобы безопасно заменить сеанс.|Результат входа неизвестен. Отправьте те же данные учётной записи для проверки исходного запроса.|Подтвердите, что пароль и код совпадают с исходным запросом.|Сервер не может безопасно восстановить исходный вход. Обновите страницу и повторите позже.|Содержимое чата временно недоступно во время повторной проверки. Черновики сохранены.|Локальное хранилище сообщений изменилось. Подтвердите личность ещё раз. Неотправленные сообщения останутся в исходном пространстве.|Неверный код. Введите шесть цифр, которые сейчас показывает приложение-аутентификатор.|Этот код уже использован. Дождитесь следующего кода и войдите снова.",
  ko:
    "메시지|연락처|저장됨|설정|서버 연결|메시지 또는 연락처 검색|새 대화|로그인|계정 만들기|계정 복구|사용자 이름|비밀번호|표시 이름|취소|뒤로|화면 모드|밝게|어둡게|시스템 설정|언어|글자 크기|작게|기본|크게|알림|로그아웃|오프라인|연결됨|다시 시도|보내기|메시지 작성…|파일 첨부|답장|수정|회수|고정|고정 해제|저장|저장 취소|전달|구성원|대화 정보|대화가 없습니다|인사로 시작해 보세요|연락처가 없습니다|검색 결과 없음|새로고침|저장됨|복사됨|작업을 완료하지 못했습니다. 다시 시도하세요.|전송 대기|접수됨|개인정보 및 보안|서버 주소|자신의 HTTPS 서버 주소 입력|서버에 로그인하고 대화를 이어가세요.|복구 코드|새 비밀번호|그룹 만들기|개인 대화|연락처 선택|복사|다운로드|이 메시지를 회수할까요?|자연스럽게 나누는 대화.|조용하고 명료한 나만의 메시지 공간.|15자 이상. 공백과 비밀번호 관리자를 사용할 수 있습니다.|닫기|수락|거절|제거|차단|차단 해제|로컬 데이터|로그인 기기|복구 코드 생성|복구 코드는 한 번만 표시됩니다. 안전하게 보관하세요.|저장|이름|대화 선택|보안 연결|결과 확인 후 다시 시도하세요.|사용자 찾기|그룹|메모|처리 중…|연결할 수 없습니다. 주소와 인증서를 확인하세요.|세션이 만료되었습니다. 다시 로그인하세요.|관리|아직 활성화되지 않은 기능입니다|추가|첨부 파일 크기 제한 초과|비밀번호 표시|현재 서버|이 기기에만 저장|저장한 메시지가 여기에 표시됩니다|요청을 보냈습니다|프로필|정보|서버 데이터가 복원되었습니다. 이전 전송 대기는 동결됩니다. 다시 로그인하여 확인하세요.|이모지|반응|인증 앱 코드|관리자 인증 코드를 입력하세요.|사용자 이름, 비밀번호 또는 인증 정보가 올바르지 않습니다.|관리|신고|신고 사유|계정 상태|활성|차단|삭제 표시|사유|영구 차단|기능 설정|제출|신고 검토|해결됨|반려됨|대기|그룹 이름 변경|그룹 나가기|소유권 이전|소유자|인증 앱의 여섯 자리 코드를 입력하세요.|프로필 사진|사진 변경|2MiB 이하의 정적 JPEG 또는 PNG를 선택하세요.|작업을 확인했습니다. 서버의 현재 프로필을 표시합니다.|내용을 일시적으로 사용할 수 없습니다|이 대화는 현재 읽기 전용입니다|내 신고|재시도 중지|검토됨|추가 조치 필요|읽지 않음|켜짐|꺼짐|수신 요청 다시 허용|새 수신 요청을 허용합니다|수신 요청이 닫혀 있습니다|전송 자격이 변경되었습니다. 이전 대기 메시지는 동결되었습니다. 새 메시지를 작성하세요.|현재 전송할 수 없습니다. 친구 또는 멤버 상태를 확인하세요. 초안은 보존됩니다.|더 불러오기|멤버 언급|전체 언급|나를 언급함|읽지 않은 언급|그룹 공지|공지 없음|공지 원본 메시지를 사용할 수 없습니다|공지 만료됨|공지로 설정|공지 지우기|유효 기간|만료 없음|1시간|1일|7일|원본이 변경되었습니다. 확인 후 다시 선택하세요.|전달 확인 대기|전달됨|갱신 결과를 확인할 수 없습니다. 자동 재시도를 중지했습니다. 본인 인증을 다시 해 주세요.|계정 또는 서버가 변경되었습니다. 다시 로그인하여 확인해 주세요.|원래 로그인 응답 전달이 만료되었습니다. 다시 인증하여 세션을 안전하게 교체해 주세요.|로그인 결과가 확인되지 않았습니다. 같은 계정으로 다시 제출하여 원래 요청을 확인해 주세요.|원래 요청에 사용한 비밀번호와 인증 코드가 같은지 확인해 주세요.|현재 서버에서 원래 로그인을 안전하게 복구할 수 없습니다. 나중에 새로 고침 후 다시 시도해 주세요.|채팅 내용을 다시 확인하는 동안 일시적으로 사용할 수 없습니다. 초안은 보존됩니다.|로컬 메시지 저장소가 변경되었습니다. 본인 인증을 다시 해 주세요. 대기 중인 메시지는 원래 공간에 보존됩니다.|인증 코드가 올바르지 않습니다. 인증 앱에 현재 표시된 6자리 숫자를 입력하세요.|이미 사용한 코드입니다. 새 코드가 표시되면 다시 로그인하세요.",
  bo:
    "འཕྲིན་ཡིག|འབྲེལ་མི|ཉར་ཚགས|སྒྲིག་འགོད|ཞབས་ཞུ་ཆས་སྦྲེལ|འཕྲིན་དང་འབྲེལ་མི་འཚོལ|ཁ་བརྡ་གསར་པ|ནང་འཇུག|ཐོ་འགོད|རྩིས་ཁྲ་སླར་གསོ|སྤྱོད་མིང|གསང་ཨང|མངོན་མིང|དོར་བ|ཕྱིར་ལོག|ཕྱི་ཚུལ|དཀར་པོ|ནག་པོ|མ་ལག་ལྟར|སྐད་ཡིག|ཡིག་གཟུགས་ཚད|ཆུང་བ|ཚད་ལྡན|ཆེ་བ|བརྡ་ཐོ|ཕྱིར་འཐོན|སྦྲེལ་མེད|སྦྲེལ་ཟིན|བསྐྱར་ཚོད|གཏོང་བ|འཕྲིན་ཡིག་འབྲི…|ཟུར་སྣོན|ལན་འདེབས|བཅོས་སྒྲིག|ཕྱིར་འཐེན|རྩེར་འཇོག|རྩེར་འཇོག་འདོར|ཉར་བ|ཉར་བ་འདོར|བརྒྱུད་གཏོང|ཁོངས་མི|ཁ་བརྡའི་ཞིབ་ཆ|ཁ་བརྡ་མེད|འཚམས་འདྲི་ནས་འགོ་འཛུགས|འབྲེལ་མི་མེད|འཚོལ་འབྲས་མེད|བསྐྱར་འདོན|ཉར་ཟིན|འདྲ་བཤུས་ཟིན|ལས་ཀ་མ་འགྲུབ། བསྐྱར་ཚོད་གནང་།|གཏོང་རྒྱུ|དང་ལེན་ཟིན|གསང་བ་དང་བདེ་འཇགས|ཞབས་ཞུ་ཆས་ཁ་བྱང|རང་གི་HTTPS་ཁ་བྱང་འཇུག|རང་གི་ཞབས་ཞུ་ཆས་ལ་ནང་འཇུག་བྱས་ནས་ཁ་བརྡ་བྱེད།|སླར་གསོའི་ཨང|གསང་ཨང་གསར་པ|ཚོགས་ཁ་བརྡ་བཟོ|སྒེར་འཕྲིན|འབྲེལ་མི་འདེམས|འདྲ་བཤུས|ཕབ་ལེན|འཕྲིན་འདི་ཕྱིར་འཐེན་ནམ།|རང་བྱུང་གི་ཁ་བརྡ།|ཞི་འཇམ་དང་གསལ་བའི་རང་གི་འཕྲིན་ཁོངས།|ཡིག་རྟགས་15་ཡན། སྟོང་ཆ་དང་གསང་ཨང་དོ་དམ་ཆས་སྤྱོད་ཆོག|ཁ་རྒྱག|དང་ལེན|ངོས་ལེན་མི་བྱེད|སུབ་པ|བཀག་སྡོམ|བཀག་སྡོམ་སེལ|འཕྲུལ་ཆས་ཀྱི་གཞི་གྲངས|ནང་འཇུག་སྒྲིག་ཆས|སླར་གསོའི་ཨང་བཟོ|སླར་གསོའི་ཨང་ཐེངས་གཅིག་ལས་མི་མངོན། བདེ་འཇགས་ཀྱིས་ཉར་རོགས།|ཉར་བ|མིང|ཁ་བརྡ་ཞིག་འདེམས|བདེ་འཇགས་སྦྲེལ་མཐུད|འབྲས་བུ་མ་ངེས། བསྐྱར་བྱེད་སྔོན་ཞིབ་བཤེར་བྱ།|སྤྱོད་མི་འཚོལ|ཚོགས་པ|ཟིན་བྲིས|ལས་ཀ་བྱེད་བཞིན…|སྦྲེལ་མ་ཐུབ། ཁ་བྱང་དང་དཔང་ཡིག་ཞིབ་བཤེར་བྱ།|ནང་འཇུག་དུས་ཚོད་རྫོགས། བསྐྱར་འཇུག་བྱ།|དོ་དམ|ནུས་པ་འདི་ད་དུང་མ་སྤྱད|སྣོན་པ|ཟུར་སྣོན་ཆེ་དྲགས|གསང་ཨང་སྟོན|ད་ལྟའི་ཞབས་ཞུ་ཆས|འཕྲུལ་ཆས་འདི་ཁོ་ན|ཉར་བའི་འཕྲིན་འདིར་མངོན|རེ་ཞུ་བཏང་ཟིན|སྒེར་གྱི་གནས་ཚུལ|སྐོར|ཞབས་ཞུ་ཆས་ཀྱི་གཞི་གྲངས་སླར་གསོ་བྱས། གཏོང་རྒྱུའི་འཕྲིན་རྙིང་པ་བཀག་ཡོད། བསྐྱར་ནང་འཇུག་བྱས་ནས་ཞིབ་བཤེར་གནང་།|གདོང་རིས|ལན་འདེབས|ར་སྤྲོད་ཨང|དོ་དམ་པའི་ར་སྤྲོད་ཨང་འཇུག་རོགས།|སྤྱོད་མིང་དང་གསང་ཨང་ཡང་ན་ར་སྤྲོད་གནས་ཚུལ་ནོར་འདུག|དོ་དམ་ངོས|སྙན་ཞུ|སྙན་ཞུའི་རྒྱུ་མཚན|རྩིས་ཁྲའི་གནས་སྟངས|སྤྱོད་བཞིན|བཀག་སྡོམ|སུབ་པའི་རྟགས|རྒྱུ་མཚན|རྟག་ཏུ་བཀག་སྡོམ|ནུས་པ་སྒྲིག་འགོད|སྤྲོད་པ|སྙན་ཞུ་ཞིབ་བཤེར|ཐག་བཅད་ཟིན|དང་ལེན་མེད|སྒུག་བཞིན|ཚོགས་ཀྱི་མིང་བརྗེ|ཚོགས་ནས་འཐོན|བདག་དབང་སྤྲོད|བདག་པོ|ར་སྤྲོད་ཨང་དྲུག་འཇུག་རོགས།|མགོ་པར|མགོ་པར་བརྗེ|2MiB་ལས་ཆུང་བའི་JPEG་ཡང་ན་PNG་འདེམས།|མགོ་པར་ཞིབ་བཤེར་བྱས་ཟིན། ཞབས་ཞུ་ཆས་ཀྱི་ད་ལྟའི་པར་མངོན།|ནང་དོན་གནས་སྐབས་སྤྱོད་མི་ཐུབ།|ཁ་བརྡ་འདི་ཀློག་ཁོ་ན་ཡིན།|ངའི་སྙན་ཞུ།|བསྐྱར་ཚོད་མཚམས་འཇོག|ཞིབ་བཤེར་བྱས་ཟིན།|རྗེས་མཐུད་ལས་ཀ་དགོས།|མ་ཀློག་པ།|ཁ་ཕྱེ་ཟིན།|ཁ་བརྒྱབ་ཟིན།|འབྱོར་ཞུ་ཡང་བསྐྱར་ཆོག་པ།|འབྱོར་ཞུ་གསར་པ་ཆོག་པ།|འབྱོར་ཞུ་བཀག་ཟིན།|གཏོང་བའི་ཆོག་མཆན་འགྱུར་ཟིན། གཏོང་རྒྱུ་རྙིང་པ་བཀག་ཟིན། འཕྲིན་གསར་པ་འབྲི་རོགས།|ད་ལྟ་གཏོང་མི་ཐུབ། གྲོགས་དང་ཚོགས་མིའི་གནས་སྟངས་ཞིབ་བཤེར། ཟིན་བྲིས་ཉར་ཡོད།|དེ་ལས་མང་བ་འཇུག|ཚོགས་མིར་བརྡ་གཏོང་།|ཚོགས་མི་ཚང་མར་བརྡ་གཏོང་།|ཁྱེད་ལ་བརྡ་བཏང་།|མ་ཀློག་པའི་བརྡ་ཐོ།|ཚོགས་པའི་བརྡ་ཁྱབ།|བརྡ་ཁྱབ་མེད།|བརྡ་ཁྱབ་ཀྱི་མ་ཡིག་མེད།|བརྡ་ཁྱབ་དུས་ཚོད་རྫོགས།|བརྡ་ཁྱབ་ཏུ་སྒྲིག|བརྡ་ཁྱབ་བསུབ།|ནུས་ལྡན་དུས་ཚོད།|དུས་ཚོད་མེད།|ཆུ་ཚོད་༡|ཉིན་༡|ཉིན་༧|མ་ཡིག་བཅོས་ཟིན། ཞིབ་བཤེར་རྗེས་ཡང་བསྐྱར་འདེམས།|བརྒྱུད་གཏོང་ངེས་གཏན་སྒུག|བརྒྱུད་གཏོང་ཟིན|དུས་ཡུན་གསར་བཅོས་ཀྱི་འབྲས་བུ་མ་ངེས། རང་འགུལ་བསྐྱར་ཚོད་མཚམས་བཞག་ཡོད། ངོ་སྤྲོད་བསྐྱར་དུ་གནང་།|རྩིས་ཁྲ་ཡང་ན་ཞབས་ཞུ་ཆས་འགྱུར་ཡོད། བསྐྱར་དུ་ནང་འཇུག་བྱས་ནས་ཞིབ་བཤེར་གནང་།|ཐོག་མའི་ནང་འཇུག་འབྲས་བུ་སྤྲོད་པའི་དུས་ཚོད་རྫོགས་ཡོད། ངོ་སྤྲོད་བསྐྱར་དུ་བྱས་ནས་བདེ་འཇགས་ཀྱིས་བརྗེ་རོགས།|ནང་འཇུག་གི་འབྲས་བུ་མ་ངེས། རྩིས་ཁྲ་དེ་རང་བསྐྱར་དུ་བཏང་ནས་ཐོག་མའི་རེ་ཞུ་ཞིབ་བཤེར་གནང་།|ཐོག་མའི་རེ་ཞུའི་གསང་ཨང་དང་ར་སྤྲོད་ཨང་གཅིག་པ་ཡིན་པ་གཏན་འཁེལ་གནང་།|ཞབས་ཞུ་ཆས་འདིས་ཐོག་མའི་ནང་འཇུག་བདེ་འཇགས་ཀྱིས་སླར་གསོ་མི་ཐུབ། ཕྱིས་སུ་བསྐྱར་འདོན་བྱས་ནས་ཚོད་ལྟ་གནང་།|ཁ་བརྡའི་ནང་དོན་བསྐྱར་ཞིབ་བྱེད་བཞིན་པས་གནས་སྐབས་སྤྱོད་མི་ཐུབ། ཟིན་བྲིས་ཉར་ཡོད།|འཕྲིན་གྱི་ས་གནས་གསོག་ཉར་འགྱུར་ཡོད། ངོ་སྤྲོད་བསྐྱར་དུ་གནང་། གཏོང་རྒྱུའི་འཕྲིན་རྣམས་སྔར་གྱི་ས་ཁོངས་སུ་ཉར་ཡོད།|ར་སྤྲོད་ཨང་མི་འགྲིག ར་སྤྲོད་མཉེན་ཆས་སུ་ད་ལྟ་མངོན་པའི་ཨང་གྲངས་དྲུག་འཇུག་རོགས།|ཨང་འདི་བེད་སྤྱོད་བྱས་ཟིན། ཨང་གསར་པ་བསྒུགས་ནས་ནང་འཇུག་གནང་།",
};
const order = keys.split("|");
const peerOnline: Record<string, string> = {
  "zh-CN": "在线",
  "zh-TW": "在線",
  bo: "དྲ་ཐོག་ན་ཡོད།",
  en: "Online",
  ja: "オンライン",
  fr: "En ligne",
  es: "En línea",
  de: "Online",
  ru: "В сети",
  ko: "온라인",
};
const faqLabels: Record<string, string> = {
  "zh-CN": "常见问题",
  "zh-TW": "常見問題",
  bo: "རྒྱུན་འདྲིའི་དྲི་བ།",
  en: "Frequently asked questions",
  ja: "よくある質問",
  fr: "Questions fréquentes",
  es: "Preguntas frecuentes",
  de: "Häufig gestellte Fragen",
  ru: "Часто задаваемые вопросы",
  ko: "자주 묻는 질문",
};
export const dictionaries: Record<
  string,
  Record<string, string>
> = Object.fromEntries(
  Object.entries(rows).map(([lang, row]) => {
    const a = row.split("|");
    if (a.length !== order.length)
      throw Error(lang + ": " + a.length + " / " + order.length);
    return [lang, {
      ...Object.fromEntries(order.map((k, i) => [k, a[i]])),
      peerOnline: peerOnline[lang],
      faq: faqLabels[lang],
    }];
  }),
);
const adminEntryDenied: Record<string, string> = {
  "zh-CN": "当前账号没有管理员权限。退出后可使用管理员账号登录。",
  "zh-TW": "目前帳號沒有管理員權限。登出後可使用管理員帳號登入。",
  en: "Administrator access is required. Sign out to use an administrator account.",
  fr: "Les droits d’administration sont requis. Déconnectez-vous pour utiliser un compte administrateur.",
  es: "Se requieren permisos de administración. Cierra sesión para usar una cuenta de administrador.",
  de: "Administratorrechte sind erforderlich. Melden Sie sich mit einem Administratorkonto an.",
  ru: "Требуются права администратора. Выйдите, чтобы войти с учётной записью администратора.",
  ja: "管理者権限が必要です。ログアウトして管理者アカウントでログインしてください。",
  ko: "관리자 권한이 필요합니다. 로그아웃한 뒤 관리자 계정으로 로그인하세요.",
  bo: "དོ་དམ་པའི་དབང་ཆ་དགོས། ཕྱིར་ཐོན་རྗེས་དོ་དམ་པའི་རྩིས་ཁོངས་ཀྱིས་ནང་འཇུག་གནང་།",
};
const adminLoginLabels: Record<string, Record<string, string>> = {
  "zh-CN": { hidePassword: "隐藏密码", clearPassword: "清空密码" },
  "zh-TW": { hidePassword: "隱藏密碼", clearPassword: "清空密碼" },
  en: { hidePassword: "Hide password", clearPassword: "Clear password" },
  fr: { hidePassword: "Masquer le mot de passe", clearPassword: "Effacer le mot de passe" },
  es: { hidePassword: "Ocultar contraseña", clearPassword: "Borrar contraseña" },
  de: { hidePassword: "Passwort ausblenden", clearPassword: "Passwort leeren" },
  ru: { hidePassword: "Скрыть пароль", clearPassword: "Очистить поле пароля" },
  ja: { hidePassword: "パスワードを隠す", clearPassword: "パスワードを消去" },
  ko: { hidePassword: "비밀번호 숨기기", clearPassword: "비밀번호 지우기" },
  bo: { hidePassword: "གསང་ཚིག་སྦ་བ།", clearPassword: "གསང་ཚིག་སུབ་པ།" },
};
const splashLabels: Record<string, Record<string, string>> = {
  "zh-CN": {
    splashTitle: "App 启动图",
    splashPublished: "当前已发布",
    splashDraft: "待发布预览",
    splashDefault: "当前使用 App 内置启动图。",
    splashFileHelp: "选择不超过 3 MiB 的 JPG 或 PNG。预览确认后发布到当前服务器。",
    splashChoose: "选择图片",
    splashPublish: "发布启动图",
    splashRemove: "移除启动图",
    splashRemoveConfirm: "移除后，App 将恢复使用内置启动图。",
    splashFileInvalid: "无法使用该图片。请选择有效的 JPG 或 PNG，且不超过 3 MiB。",
    splashUnavailable: "无法读取当前启动图，请重新加载。",
    splashResultUnverified: "暂时无法确认操作结果。请重新加载后再试。",
  },
  "zh-TW": {
    splashTitle: "App 啟動畫面",
    splashPublished: "目前已發佈",
    splashDraft: "待發佈預覽",
    splashDefault: "目前使用 App 內建啟動畫面。",
    splashFileHelp: "選擇不超過 3 MiB 的 JPG 或 PNG。預覽確認後發佈到目前的伺服器。",
    splashChoose: "選擇圖片",
    splashPublish: "發佈啟動畫面",
    splashRemove: "移除啟動畫面",
    splashRemoveConfirm: "移除後，App 將恢復使用內建啟動畫面。",
    splashFileInvalid: "無法使用該圖片。請選擇有效的 JPG 或 PNG，且不超過 3 MiB。",
    splashUnavailable: "無法讀取目前的啟動畫面，請重新載入。",
    splashResultUnverified: "暫時無法確認操作結果。請重新載入後再試。",
  },
  en: {
    splashTitle: "App launch image",
    splashPublished: "Currently published",
    splashDraft: "Draft preview",
    splashDefault: "The app currently uses its built-in launch image.",
    splashFileHelp: "Choose a JPG or PNG up to 3 MiB. Preview the image before publishing it to this server.",
    splashChoose: "Choose image",
    splashPublish: "Publish launch image",
    splashRemove: "Remove launch image",
    splashRemoveConfirm: "Removing this image restores the app’s built-in launch image.",
    splashFileInvalid: "Choose a valid JPG or PNG up to 3 MiB.",
    splashUnavailable: "Could not read the current launch image. Reload to try again.",
    splashResultUnverified: "Could not confirm the result. Reload before trying again.",
  },
};
const originalMessageLabels: Record<string, Record<string, string>> = {
  "zh-CN": { checkOriginalMessage: "核对原结果", originalMessageAbsent: "服务器还没有保存这条消息。" },
  "zh-TW": { checkOriginalMessage: "核對原結果", originalMessageAbsent: "伺服器尚未儲存這則訊息。" },
  en: { checkOriginalMessage: "Check original", originalMessageAbsent: "The server has no committed copy of this message." },
  ja: { checkOriginalMessage: "元の結果を確認", originalMessageAbsent: "サーバーにこのメッセージは保存されていません。" },
  fr: { checkOriginalMessage: "Vérifier le résultat initial", originalMessageAbsent: "Le serveur n’a pas enregistré ce message." },
  es: { checkOriginalMessage: "Comprobar resultado original", originalMessageAbsent: "El servidor no ha guardado este mensaje." },
  de: { checkOriginalMessage: "Ursprüngliches Ergebnis prüfen", originalMessageAbsent: "Der Server hat diese Nachricht noch nicht gespeichert." },
  ru: { checkOriginalMessage: "Проверить исходный результат", originalMessageAbsent: "На сервере нет сохранённой копии этого сообщения." },
  ko: { checkOriginalMessage: "원래 결과 확인", originalMessageAbsent: "서버에 이 메시지가 저장되어 있지 않습니다." },
  bo: { checkOriginalMessage: "སྔར་གྱི་འབྲས་བུ་ཞིབ་བཤེར།" },
};
const accountSwitchLabels: Record<string, Record<string, string>> = {
  "zh-CN": { switchAccount: "切换账号", addAccount: "登录其他账号", returnToApp: "返回应用", confirmSignOut: "确定退出当前账号的登录吗？" },
  "zh-TW": { switchAccount: "切換帳號", addAccount: "登入其他帳號", returnToApp: "返回應用程式", confirmSignOut: "確定要登出目前的帳號嗎？" },
  en: { switchAccount: "Switch account", addAccount: "Sign in to another account", returnToApp: "Back to the app", confirmSignOut: "Sign out of the current account?" },
  ja: { switchAccount: "アカウントを切り替える", addAccount: "別のアカウントでログイン", returnToApp: "アプリに戻る", confirmSignOut: "現在のアカウントからログアウトしますか？" },
  fr: { switchAccount: "Changer de compte", addAccount: "Se connecter à un autre compte", returnToApp: "Retour à l’application", confirmSignOut: "Se déconnecter du compte actuel ?" },
  es: { switchAccount: "Cambiar de cuenta", addAccount: "Iniciar sesión en otra cuenta", returnToApp: "Volver a la aplicación", confirmSignOut: "¿Cerrar la sesión de la cuenta actual?" },
  de: { switchAccount: "Konto wechseln", addAccount: "Bei einem anderen Konto anmelden", returnToApp: "Zurück zur App", confirmSignOut: "Vom aktuellen Konto abmelden?" },
  ru: { switchAccount: "Сменить аккаунт", addAccount: "Войти в другой аккаунт", returnToApp: "Вернуться в приложение", confirmSignOut: "Выйти из текущего аккаунта?" },
  ko: { switchAccount: "계정 전환", addAccount: "다른 계정으로 로그인", returnToApp: "앱으로 돌아가기", confirmSignOut: "현재 계정에서 로그아웃하시겠습니까?" },
  bo: { switchAccount: "རྩིས་ཐོ་བརྗེ་བ།", addAccount: "རྩིས་ཐོ་གཞན་ལ་འཛུལ་བ།", returnToApp: "མཉེན་ཆས་ལ་ཕྱིར་ལོག", confirmSignOut: "ད་ལྟའི་རྩིས་ཐོ་ནས་ཕྱིར་འབུད་དམ།" },
};
const mobileTabLabels: Record<string, Record<string, string>> = {
  "zh-CN": {
    newFriends: "新的朋友",
    friendRequests: "好友申请",
    noFriendRequests: "暂无待处理的好友申请",
    clearMessageBadge: "全部已读",
    cancelAvatarQuestion: "是否取消上传？",
    continueUpload: "继续上传",
    cancelUpload: "取消上传",
    avatarVideoFormat: "请选择 60 秒以内、最长边不超过 720 像素的静音 MP4（最大 64 MiB）。",
  },
  "zh-TW": {
    newFriends: "新的朋友",
    friendRequests: "好友申請",
    noFriendRequests: "目前沒有待處理的好友申請",
    clearMessageBadge: "全部已讀",
    cancelAvatarQuestion: "是否取消上傳？",
    continueUpload: "繼續上傳",
    cancelUpload: "取消上傳",
    avatarVideoFormat: "請選擇 60 秒以內、最長邊不超過 720 像素的靜音 MP4（最大 64 MiB）。",
  },
  "en": {
    newFriends: "New friends",
    friendRequests: "Friend requests",
    noFriendRequests: "No pending friend requests",
    clearMessageBadge: "Mark all as read",
    cancelAvatarQuestion: "Cancel this upload?",
    continueUpload: "Continue uploading",
    cancelUpload: "Cancel upload",
    avatarVideoFormat: "Choose a silent MP4 of up to 60 seconds, 720 pixels on its longest side and 64 MiB.",
  },
  "ja": {
    newFriends: "新しい友だち",
    friendRequests: "友だち申請",
    noFriendRequests: "未処理の友だち申請はありません",
    clearMessageBadge: "すべて既読にする",
    cancelAvatarQuestion: "アップロードをキャンセルしますか？",
    continueUpload: "アップロードを続ける",
    cancelUpload: "アップロードをキャンセル",
    avatarVideoFormat: "60秒以内、長辺720ピクセル以下、64 MiB以下の無音のMP4を選んでください。",
  },
  "fr": {
    newFriends: "Nouveaux amis",
    friendRequests: "Demandes d’amis",
    noFriendRequests: "Aucune demande en attente",
    clearMessageBadge: "Tout marquer comme lu",
    cancelAvatarQuestion: "Annuler cet envoi ?",
    continueUpload: "Poursuivre l’envoi",
    cancelUpload: "Annuler l’envoi",
    avatarVideoFormat: "Choisissez un MP4 sans son de 60 secondes maximum, de 720 pixels au plus sur le côté le plus long et de 64 Mio au plus.",
  },
  "es": {
    newFriends: "Nuevos amigos",
    friendRequests: "Solicitudes de amistad",
    noFriendRequests: "No hay solicitudes pendientes",
    clearMessageBadge: "Marcar todo como leído",
    cancelAvatarQuestion: "¿Cancelar la subida?",
    continueUpload: "Continuar la subida",
    cancelUpload: "Cancelar la subida",
    avatarVideoFormat: "Selecciona un MP4 sin audio de hasta 60 segundos, 720 píxeles en el lado mayor y 64 MiB.",
  },
  "de": {
    newFriends: "Neue Freunde",
    friendRequests: "Freundschaftsanfragen",
    noFriendRequests: "Keine offenen Anfragen",
    clearMessageBadge: "Alle als gelesen markieren",
    cancelAvatarQuestion: "Upload abbrechen?",
    continueUpload: "Upload fortsetzen",
    cancelUpload: "Upload abbrechen",
    avatarVideoFormat: "Wähle eine stumme MP4-Datei mit höchstens 60 Sekunden, 720 Pixeln an der längsten Seite und 64 MiB.",
  },
  "ru": {
    newFriends: "Новые друзья",
    friendRequests: "Заявки в друзья",
    noFriendRequests: "Нет ожидающих заявок",
    clearMessageBadge: "Отметить все как прочитанные",
    cancelAvatarQuestion: "Отменить загрузку?",
    continueUpload: "Продолжить загрузку",
    cancelUpload: "Отменить загрузку",
    avatarVideoFormat: "Выберите MP4 без звука длительностью до 60 секунд, до 720 пикселей по длинной стороне и размером до 64 МиБ.",
  },
  "ko": {
    newFriends: "새 친구",
    friendRequests: "친구 요청",
    noFriendRequests: "처리할 친구 요청이 없습니다",
    clearMessageBadge: "모두 읽음",
    cancelAvatarQuestion: "업로드를 취소할까요?",
    continueUpload: "계속 업로드",
    cancelUpload: "업로드 취소",
    avatarVideoFormat: "60초 이하, 긴 변 720픽셀 이하, 64 MiB 이하인 무음 MP4를 선택하세요.",
  },
  "bo": {
    newFriends: "གྲོགས་པོ་གསར་པ།",
    friendRequests: "གྲོགས་པོའི་རེ་ཞུ།",
    noFriendRequests: "སྒུག་བཞིན་པའི་རེ་ཞུ་མེད།",
    clearMessageBadge: "ཚང་མ་ཀློག་ཟིན།",
    cancelAvatarQuestion: "ཡར་འཇུག་མཚམས་འཇོག་གམ།",
    continueUpload: "ཡར་འཇུག་མུ་མཐུད།",
    cancelUpload: "ཡར་འཇུག་མཚམས་འཇོག",
    avatarVideoFormat: "སྒྲ་མེད་པའི་ MP4 སྐར་ཆ་ 60 དང་ཞེང་ཆེ་ཤོས་ 720 པིག་སེལ། 64 MiB ལས་མི་བརྒལ་བ་ཞིག་འདེམས།",
  },
};
const contactAndConnectionLabels: Record<string, Record<string, string>> = {
  "zh-CN": {
    contactRequestPending: "已有待处理的好友申请。",
    contactRequestRateLimited: "好友申请发送过于频繁，请稍后再试。",
    contactRequestConflict: "申请内容与原记录不一致，请重新发起申请。",
    contactRequestStale: "原申请已失效，请重新发起申请。",
    contactRequestAlreadyFriend: "你们已经是好友。",
    conversationRetryConnection: "连接失败，点我重试",
  },
  "zh-TW": {
    contactRequestPending: "已有待處理的好友申請。",
    contactRequestRateLimited: "好友申請傳送過於頻繁，請稍後再試。",
    contactRequestConflict: "申請內容與原紀錄不一致，請重新發起申請。",
    contactRequestStale: "原申請已失效，請重新發起申請。",
    contactRequestAlreadyFriend: "你們已經是好友。",
    conversationRetryConnection: "連線失敗，點我重試",
  },
  en: {
    contactRequestPending: "A friend request is already pending.",
    contactRequestRateLimited: "Too many friend requests. Please try again later.",
    contactRequestConflict: "The request differs from the original. Send a new request.",
    contactRequestStale: "The original request is no longer valid. Send a new request.",
    contactRequestAlreadyFriend: "You’re already friends.",
    conversationRetryConnection: "Connection failed. Try again",
  },
  ja: {
    contactRequestPending: "承認待ちの友達申請があります。",
    contactRequestRateLimited: "友達申請の回数が多すぎます。しばらくしてから再試行してください。",
    contactRequestConflict: "元の申請と内容が異なります。新しい申請を送信してください。",
    contactRequestStale: "元の申請は無効になりました。新しい申請を送信してください。",
    contactRequestAlreadyFriend: "すでに友達です。",
    conversationRetryConnection: "接続に失敗しました。再試行",
  },
  fr: {
    contactRequestPending: "Une demande d’amitié est déjà en attente.",
    contactRequestRateLimited: "Trop de demandes d’amitié. Réessayez plus tard.",
    contactRequestConflict: "Le contenu diffère de la demande initiale. Envoyez une nouvelle demande.",
    contactRequestStale: "La demande initiale n’est plus valide. Envoyez une nouvelle demande.",
    contactRequestAlreadyFriend: "Vous êtes déjà amis.",
    conversationRetryConnection: "Échec de la connexion. Réessayer",
  },
  es: {
    contactRequestPending: "Ya hay una solicitud de amistad pendiente.",
    contactRequestRateLimited: "Demasiadas solicitudes de amistad. Inténtalo más tarde.",
    contactRequestConflict: "El contenido no coincide con la solicitud original. Envía una nueva solicitud.",
    contactRequestStale: "La solicitud original ya no es válida. Envía una nueva solicitud.",
    contactRequestAlreadyFriend: "Ya sois amigos.",
    conversationRetryConnection: "Error de conexión. Reintentar",
  },
  de: {
    contactRequestPending: "Eine Freundschaftsanfrage ist bereits offen.",
    contactRequestRateLimited: "Zu viele Freundschaftsanfragen. Versuche es später erneut.",
    contactRequestConflict: "Der Inhalt weicht von der ursprünglichen Anfrage ab. Sende eine neue Anfrage.",
    contactRequestStale: "Die ursprüngliche Anfrage ist nicht mehr gültig. Sende eine neue Anfrage.",
    contactRequestAlreadyFriend: "Ihr seid bereits befreundet.",
    conversationRetryConnection: "Verbindung fehlgeschlagen. Erneut versuchen",
  },
  ru: {
    contactRequestPending: "Запрос на добавление в друзья уже отправлен и ожидает ответа.",
    contactRequestRateLimited: "Слишком много запросов на добавление в друзья. Повторите попытку позже.",
    contactRequestConflict: "Содержание отличается от исходного запроса. Отправьте новый запрос.",
    contactRequestStale: "Исходный запрос больше не действует. Отправьте новый запрос.",
    contactRequestAlreadyFriend: "Вы уже друзья.",
    conversationRetryConnection: "Не удалось подключиться. Повторить",
  },
  ko: {
    contactRequestPending: "이미 처리 대기 중인 친구 요청이 있습니다.",
    contactRequestRateLimited: "친구 요청이 너무 많습니다. 잠시 후 다시 시도해 주세요.",
    contactRequestConflict: "원래 요청과 내용이 다릅니다. 새 요청을 보내 주세요.",
    contactRequestStale: "원래 요청이 더 이상 유효하지 않습니다. 새 요청을 보내 주세요.",
    contactRequestAlreadyFriend: "이미 친구입니다.",
    conversationRetryConnection: "연결에 실패했습니다. 다시 시도",
  },
  bo: {
    contactRequestPending: "སྒུག་བཞིན་པའི་གྲོགས་པོའི་རེ་ཞུ་ཡོད།",
    contactRequestRateLimited: "གྲོགས་པོའི་རེ་ཞུ་མང་དྲགས། ཅུང་ཙམ་རྗེས་བསྐྱར་དུ་ཚོད་ལྟ་བྱོས།",
    contactRequestConflict: "རེ་ཞུའི་ནང་དོན་སྔོན་མ་དང་མི་མཐུན། རེ་ཞུ་གསར་པ་གཏོང་རོགས།",
    contactRequestStale: "རེ་ཞུ་སྔོན་མ་ད་ལྟ་ནུས་མེད་རེད། རེ་ཞུ་གསར་པ་གཏོང་རོགས།",
    contactRequestAlreadyFriend: "ཁྱེད་གཉིས་གྲོགས་པོ་ཡིན།",
    conversationRetryConnection: "མཐུད་མ་ཐུབ། བསྐྱར་དུ་ཚོད་ལྟ་བྱོས།",
  },
};
const capabilityLabels: Record<string, Record<string, string>> = {
  "zh-CN": { capabilityCurrentState: "当前状态", capabilityAfterSubmit: "提交后", capabilityResultUnknown: "尚未确认这次修改，请核对原结果。", capabilityReloaded: "已刷新开关状态，请重新确认要修改的设置。" },
  "zh-TW": { capabilityCurrentState: "目前狀態", capabilityAfterSubmit: "送出後", capabilityResultUnknown: "尚未確認這次變更，請核對原結果。", capabilityReloaded: "已重新整理開關狀態，請再次確認要變更的設定。" },
  en: { capabilityCurrentState: "Current state", capabilityAfterSubmit: "After saving", capabilityResultUnknown: "This change is unconfirmed. Check the original result.", capabilityReloaded: "Switch states have been refreshed. Review the setting before trying again." },
  ja: { capabilityCurrentState: "現在の状態", capabilityAfterSubmit: "保存後", capabilityResultUnknown: "変更は未確認です。元の結果を確認してください。", capabilityReloaded: "現在の設定を取得しました。変更内容を確認してください。" },
  fr: { capabilityCurrentState: "État actuel", capabilityAfterSubmit: "Après enregistrement", capabilityResultUnknown: "Cette modification reste à confirmer. Vérifiez le résultat initial.", capabilityReloaded: "Les états ont été actualisés. Vérifiez le réglage avant de réessayer." },
  es: { capabilityCurrentState: "Estado actual", capabilityAfterSubmit: "Después de guardar", capabilityResultUnknown: "El cambio aún no se ha confirmado. Comprueba el resultado original.", capabilityReloaded: "Se actualizaron los estados. Revisa el ajuste antes de volver a intentarlo." },
  de: { capabilityCurrentState: "Aktueller Zustand", capabilityAfterSubmit: "Nach dem Speichern", capabilityResultUnknown: "Die Änderung ist noch nicht bestätigt. Prüfe das ursprüngliche Ergebnis.", capabilityReloaded: "Die Schalterstatus wurden aktualisiert. Prüfe die Einstellung vor einem neuen Versuch." },
  ru: { capabilityCurrentState: "Текущее состояние", capabilityAfterSubmit: "После сохранения", capabilityResultUnknown: "Изменение ещё не подтверждено. Проверьте результат исходного запроса.", capabilityReloaded: "Состояния переключателей обновлены. Проверьте настройку перед повторной попыткой." },
  ko: { capabilityCurrentState: "현재 상태", capabilityAfterSubmit: "저장 후", capabilityResultUnknown: "변경이 아직 확인되지 않았습니다. 원래 결과를 확인하세요.", capabilityReloaded: "설정 상태를 새로 고쳤습니다. 다시 시도하기 전에 변경할 설정을 확인하세요." },
  bo: { capabilityCurrentState: "ད་ལྟའི་གནས་སྟངས།", capabilityAfterSubmit: "ཉར་ཚགས་བྱས་རྗེས།", capabilityResultUnknown: "འགྱུར་བ་འདི་ད་དུང་ངེས་གཏན་བྱས་མེད། སྔར་གྱི་འབྲས་བུ་ཞིབ་བཤེར་བྱོས།", capabilityReloaded: "སྒྲིག་སྟངས་གསར་སྒྱུར་བྱས་ཟིན། བསྒྱུར་རྒྱུའི་སྒྲིག་སྟངས་ཞིབ་བཤེར་བྱོས།" },
};
const syncLabels: Record<string, Record<string, string>> = {
  "zh-CN": { catchingUp: "补同步中", syncPaused: "同步暂停" },
  "zh-TW": { catchingUp: "補同步中", syncPaused: "同步暫停" },
  en: { catchingUp: "Catching up", syncPaused: "Sync paused" },
  ja: { catchingUp: "差分を同期中", syncPaused: "同期を一時停止" },
  fr: { catchingUp: "Synchronisation", syncPaused: "Synchro en pause" },
  es: { catchingUp: "Sincronizando", syncPaused: "Sincronización en pausa" },
  de: { catchingUp: "Synchronisiere", syncPaused: "Sync pausiert" },
  ru: { catchingUp: "Синхронизация", syncPaused: "Синхронизация приостановлена" },
  ko: { catchingUp: "동기화 중", syncPaused: "동기화 일시 중지" },
  bo: { catchingUp: "མཉམ་སྒྲིག་བྱེད་བཞིན།", syncPaused: "མཉམ་སྒྲིག་སྐབས་འཇོག" },
};
import { contactLabels } from "./ContactLabels";
export const translate = (locale: string, key: string) =>
  key === "adminEntryDenied"
    ? (adminEntryDenied[locale] ?? adminEntryDenied.en)
    : contactLabels[locale]?.[key] ?? contactLabels.en[key] ??
      syncLabels[locale]?.[key] ?? syncLabels.en[key] ??
      originalMessageLabels[locale]?.[key] ?? originalMessageLabels.en[key] ??
      splashLabels[locale]?.[key] ?? splashLabels.en[key] ??
      adminLoginLabels[locale]?.[key] ?? adminLoginLabels.en[key] ??
      adminWebsiteContactLabels[locale]?.[key] ?? adminWebsiteContactLabels.en[key] ??
      workbenchLabels[locale]?.[key] ?? workbenchLabels.en[key] ??
      accountSwitchLabels[locale]?.[key] ?? accountSwitchLabels.en[key] ??
      mobileTabLabels[locale]?.[key] ?? mobileTabLabels.en[key] ??
      contactAndConnectionLabels[locale]?.[key] ?? contactAndConnectionLabels.en[key] ??
      capabilityLabels[locale]?.[key] ?? capabilityLabels.en[key] ??
      adminMembershipLabels[locale]?.[key] ?? adminMembershipLabels.en[key] ??
      adminReportLabels[locale]?.[key] ?? adminReportLabels.en[key] ?? dictionaries[locale]?.[key] ?? dictionaries.en[key] ?? key;
