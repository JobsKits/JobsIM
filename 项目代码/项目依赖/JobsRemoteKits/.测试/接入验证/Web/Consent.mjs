import { ScreenSession } from '../../../项目代码/Packages/Web/Session.mjs';

// 只接受共享方本机的决定。这里验证授权和拒绝，不向操作系统发送事件。
export async function checkConsent(wasm, approved) {
  const session = await ScreenSession.open(wasm);
  try {
    if (!session.start() || !session.request()) return false;
    if (approved !== true) return session.deny() && session.state === 1;
    const grant = session.grant(30_000);
    if (!grant) return false;
    const click = { grant, sequence: 1, x: 0.5, y: 0.5 };
    return !!session.accept(click, 800, 600) &&
      !session.accept(click, 800, 600) &&
      session.revoke() &&
      !session.accept({ ...click, sequence: 2 }, 800, 600);
  } finally {
    session.dispose();
  }
}
