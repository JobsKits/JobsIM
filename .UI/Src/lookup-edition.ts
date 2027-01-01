// 先收取父页随 iframe load 发来的策略，避免 React 订阅挂载前丢失最新设置。
let current = { level: 2, name: "2", search: 150, favorites: 150 };
export const membership = () => current;
const observers = new Set<() => void>();

export function subscribe(notify: () => void) {
  observers.add(notify);
  return () => observers.delete(notify);
}

const validSize = (n: number) => n === 0 || (Number.isInteger(n) && n >= 100 && n <= 200);
window.addEventListener("message", ({ source, data }) => {
  if (source !== parent || data?.type !== "jobsim-preview-membership") return;
  const { level, levelName, search, favorites } = data;
  if (!Number.isInteger(level) || level < 0 || level > 100 || !validSize(search) || !validSize(favorites)) return;
  const name = typeof levelName === "string" && Array.from(levelName).length <= 40 && levelName.trim() ?
    levelName : String(level);
  current = { level, name, search, favorites };
  for (const notify of observers) notify();
  // 沿用正式组件返回前台时的权益复核，保留已输入的查询和当前页。
  document.dispatchEvent(new Event("visibilitychange"));
});
