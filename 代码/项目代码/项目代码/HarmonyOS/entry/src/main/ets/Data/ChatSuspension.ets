// 挂起只记录当前会话内的 ID，标题和访问权限以实时会话列表为准。
export class ChatSuspension {
  static limit(value: number, start: number, end: number): number {
    return Math.min(Math.max(start, end), Math.max(start, value));
  }

  static dockX(width: number, left: boolean): number {
    return left ? 12 : Math.max(12, width - 64);
  }

  static dockY(height: number, ratio: number): number {
    return 44 + Math.max(0, height - 190) * ChatSuspension.limit(ratio, 0, 1);
  }

  static fromEdge(startX: number): boolean {
    return startX >= 0 && startX <= 48;
  }

  static threshold(dx: number, dy: number, width: number): boolean {
    return width > 0 && dx >= width * 0.8 && dx > Math.abs(dy) * 1.5;
  }

  static back(dx: number, dy: number, width: number): boolean {
    return width > 0 && dx >= Math.min(88, width * 0.25) && dx > Math.abs(dy) * 1.5;
  }

  static add(ids: string[], id: string): string[] {
    return [id].concat(ChatSuspension.remove(ids, id));
  }

  static remove(ids: string[], id: string): string[] {
    return ids.filter((current: string) => current !== id);
  }
}

// 线性加速度已去除重力。连续反向三次强峰才算甩动，滤掉单次磕碰或正常放下手机。
export class ChatShake {
  private first: number = 0;
  private last: number = 0;
  private peaks: number = 0;
  private x: number = 0;
  private y: number = 0;
  private z: number = 0;

  reset(): void {
    this.peaks = 0;
  }

  sample(x: number, y: number, z: number, now: number): boolean {
    const magnitude = Math.sqrt(x * x + y * y + z * z);
    if (magnitude < 18) { return false; }
    if (this.peaks === 0 || now - this.first > 750 || now < this.last) {
      this.first = now;
      this.peaks = 0;
    } else if (now - this.last < 60 || (x * this.x + y * this.y + z * this.z) > -0.5 * magnitude) {
      return false;
    }
    this.x = x / magnitude;
    this.y = y / magnitude;
    this.z = z / magnitude;
    this.last = now;
    this.peaks++;
    if (this.peaks < 3) { return false; }
    this.reset();
    return true;
  }
}
