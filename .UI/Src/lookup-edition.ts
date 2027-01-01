type Policy = { name: string; level: number; search: number; favorites: number };

// 基础版使用固定每页 50 条，不订阅管理端的会员策略。
export const membership = (): Policy | undefined => undefined;
export const subscribe = (_notify: () => void) => () => {};
