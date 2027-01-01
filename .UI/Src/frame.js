// file:// 可能使用不透明来源，只接受同一标签页的父窗口发来的外观偏好。
const html = document.documentElement;
addEventListener("message", ({source, data}) => {
  if (source !== parent || data?.type !== "jobsim-preview-appearance") return;
  const {theme,lang} = data;
  if (["light", "dark"].includes(theme)) html.dataset.theme = theme;
  if (["zh-CN","zh-TW","bo","en","ja","fr","es","de","ru","ko"].includes(lang)) html.lang = lang;
});
