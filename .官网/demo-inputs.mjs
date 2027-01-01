import { readFileSync } from "node:fs";
import { join } from "node:path";
import { demoCopy } from "./Src/demo-copy.js";

const read = file => readFileSync(file, "utf8");

// 只提取个人中心实际展示的本地化文案，客户端改名或缺文案时让构建及时报错。
function profileLabels(source) {
  const keys = [
    "profileEmailLocalPart profileEmailDomain profileEmailValueInvalid reportUser save send passwordChange",
    "done members removeMember owner report reportReason groupAdminBadge groupManageAdmins groupLeaveChat groupOwnerLeaveHelp profileRegisteredAt",
    "light dark settingsTheme newChat groupChats messageTabDismissAll deleteAction conversationListDeleteHelp",
    "parkedChats unparkChat favorite removeFavorite personalTabMe myProfile mySaved settings switchAccount addAccount logout logoutConfirmCurrent cancel back",
    "changeAvatar avatarAlbum avatarCamera avatarHistoryDelete avatarHistoryDeleteConfirm avatarVideoLimit avatarCameraUnavailable",
    "search empty username myProfileNickname myProfileQRCode profileQRUnavailable profileIntroductionSection profileSignaturePlaceholder",
    "profileDetailsSection profileUID profileBirthday profileAddress profileBirthdayNotSet profileContactSection profileEmail profilePhone profileUnbound",
    "settingsBasic theme language font standard small large notifications notificationPreview settingsPrivacyGroup shareLocation",
    "usernameSearchAllowed joinGroup settingsAccountGroup devices settingsAccountSecurity myReports settingsStorageGroup settingsDataTools",
  ].join(" ").split(" ");
  const labels = new Map([...source.matchAll(/^"([\w]+)"\s*=\s*("(?:[^"\\]|\\.)*");/gm)].map(([, key, value]) => [key, value]));
  return Object.fromEntries(keys.map(key => {
    const label = labels.get(key);
    if (!label) throw new Error("Missing iOS profile label " + key);
    return [key, JSON.parse(label)];
  }));
}

// 仅提取设备面板的静态词表。演示不接触用户的密钥、登录态和加密接口。
function deviceLabels(web) {
  const source = read(join(web, "Src/E2EEPanel.tsx"));
  const keys = JSON.parse(/const labels = (\[.*?\]) as const;/.exec(source)?.[1] ?? "[]");
  const rows = /const words:[^=]+=(\s*\{[\s\S]*?\n\});/.exec(source)?.[1] ?? "";
  const labels = {};
  for (const [, locale, row] of rows.matchAll(/"?([a-zA-Z-]+)"?:\s*("(?:[^"\\]|\\.)*")/g)) {
    const values = JSON.parse(row).split("|");
    if (!keys.length || values.length !== keys.length || values.some(value=>!value)) throw new Error("Review E2EE labels: " + locale);
    labels[locale] = Object.fromEntries(keys.map((key,i)=>[key,values[i]]));
  }
  return labels;
}

// 只取 Web 客户端界面用词，避免把登录、存储或联网代码带入公开站点。
function clientLabels(web, $) {
  const source = read(join(web, "Src/i18n.ts"));
  const keys = /const keys\s*=\s*"([^"]+)"/.exec(source)?.[1].split("|");
  const block = /const rows:[^=]+=(\s*\{[\s\S]*?\n\});/.exec(source)?.[1];
  if (!keys || !block) throw new Error("Web i18n changed. Review Three.js demo labels.");
  const selected = [
    "messages contacts send placeholder offline online pending back favorites settings search",
    "signIn register recovery username password newPassword showPassword cancel reload saved submit",
    "attachment attachmentLimit emoji add close download unread group profile logout noResults info pin unpin reply",
  ].join(" ").split(" ");
  const words = {};
  const devices = deviceLabels(web);
  for (const [, lang, line] of block.matchAll(/"?([a-zA-Z-]+)"?:\s*("(?:[^"\\]|\\.)*")/g)) {
    const row = JSON.parse(line).split("|");
    words[lang] = Object.fromEntries(selected.map(key => {
      const label = row[keys.indexOf(key)];
      if (!label) throw new Error("Missing client label " + lang + " " + key);
      return [key, label];
    }));
    words[lang].encryption = devices[lang];
  }
  if (Object.keys(words).length !== 10) throw new Error("Missing demo languages");
  for (const lang of $("#language-choice option[lang]").toArray().map(node => node.attribs.value)) {
    if (!words[lang] || Object.values(demoCopy(lang, words)).some(text => !text)) {
      throw new Error("Review demo labels: " + lang);
    }
  }
  return words;
}

// 离线 UI 和官网在构建时读取同一期的客户端资源，页面打开时无需访问工程目录。
export function demoInputs(here, web, $) {
  const demoLabels = clientLabels(web, $);
  const profileTranslations = Object.fromEntries(Object.keys(demoLabels).map(lang => {
    const locale = { "zh-CN":"zh-Hans", "zh-TW":"zh-Hant" }[lang] ?? lang;
    const resource = join(web, "../../移动端代码/iOS/JobsIM/Resource", locale + ".lproj", "Localizable.strings");
    return [lang, profileLabels(read(resource))];
  }));
  return {
    JOBSIM_DEMO_LABELS: JSON.stringify(demoLabels),
    JOBSIM_PROFILE_LABELS: JSON.stringify(profileTranslations),
    // 移动端随包的 CC0 山湖图使用官网尺寸，内嵌后离线和网关无需新增资源路由。
    JOBSIM_AUTH_BACKGROUND: JSON.stringify("data:image/jpeg;base64," + readFileSync(join(here,"Src/AuthBackground.jpg")).toString("base64")),
  };
}

// 两个预览入口都在构建期隔离正式 API。日志样式作为文本放入组件的 Shadow DOM。
export function logPreview(site, web) {
  return {
    name: "jobsim-log-preview",
    setup(build) {
      build.onResolve({ filter: /^\.\/api$/ }, ({ resolveDir }) => {
        if (resolveDir === join(web, "Src")) return { path: join(site, "Src/log-preview-api.js") };
      });
      build.onLoad({ filter: /\/Web\/Src\/(?:api|AuthSession|storage|LiveSync)\.ts$/ }, () => {
        throw new Error("日志演示不能加载正式 API、登录或会话缓存。");
      });
      build.onLoad({ filter: /\/SupportLogs\.css$/ }, ({ path }) => ({
        loader: "text", contents: read(path),
      }));
    },
  };
}
