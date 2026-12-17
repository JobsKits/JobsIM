import { common } from '@kit.AbilityKit';
import { Demo, DemoResponse } from 'jobs_mobile_db';

@Entry
@Component
struct Index {
  @State private items: number = 0;
  @State private pending: number = 0;
  @State private sent: number = 0;
  @State private busy: boolean = false;
  @State private verified: boolean = false;
  private active: boolean = false;

  aboutToAppear(): void {
    this.active = true;
    this.apply('status');
  }

  aboutToDisappear(): void {
    this.active = false;
  }

  private async apply(action: string): Promise<void> {
    if (this.busy || !this.active) return;
    this.busy = true;
    try {
      const directory = (this.getUIContext().getHostContext() as common.UIAbilityContext).filesDir;
      if (action === 'send' && this.items === 0) {
        const seeded = await Demo.execute(directory, 'A', 'seed');
        if (!seeded.verified) throw new Error('seed');
      }
      const result: DemoResponse = await Demo.execute(directory, 'A', action);
      if (!this.active) return;
      this.verified = result.ok && result.verified;
      if (this.verified) {
        this.items = result.count;
        this.pending = result.pending;
        this.sent = result.sent;
      }
    } catch {
      if (this.active) this.verified = false;
    } finally {
      if (this.active) this.busy = false;
    }
  }

  @Builder
  action(label: Resource, command: string, enabled: boolean) {
    Button(label).width('100%').height(52).enabled(enabled && !this.busy)
      .backgroundColor($r('app.color.accent')).fontColor($r('app.color.on_accent'))
      .onClick(() => this.apply(command));
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Text('JobsMobileDB').fontWeight(FontWeight.Bold).fontColor($r('app.color.accent'));
        Text($r('app.string.module_desc')).fontSize(30).fontWeight(FontWeight.Bold)
          .fontColor($r('app.color.primary'));
        Text($r('app.string.summary')).fontColor($r('app.color.secondary'));
        Column({ space: 12 }) {
          Row({ space: 10 }) {
            Text($r('app.string.pending')).fontColor($r('app.color.primary'));
            Text(this.pending.toString()).fontSize(22).fontColor($r('app.color.primary'));
            Text($r('app.string.sent')).fontColor($r('app.color.primary'));
            Text(this.sent.toString()).fontSize(22).fontColor($r('app.color.primary'));
          }
          Text(this.busy ? $r('app.string.working') :
            this.verified ? $r('app.string.verified') : $r('app.string.failed')).fontColor($r('app.color.accent'));
        }.width('100%').padding(24).backgroundColor($r('app.color.panel')).borderRadius(18);
        this.action($r('app.string.send'), 'send', this.verified && this.pending + this.sent === 0);
        this.action($r('app.string.reopen'), 'reopen', true);
        this.action($r('app.string.ack'), 'ack', this.verified && this.pending > 0);
        Button($r('app.string.reset')).width('100%').height(48)
          .enabled(!this.busy && this.items > 0).backgroundColor($r('app.color.panel'))
          .fontColor($r('app.color.accent')).onClick(() => {
            this.getUIContext().showAlertDialog({
              message: $r('app.string.confirm'),
              primaryButton: { value: $r('app.string.cancel'), action: () => {} },
              secondaryButton: { value: $r('app.string.reset'), action: () => { this.apply('reset'); } }
            });
          });
        Text($r('app.string.note')).fontSize(14).fontColor($r('app.color.secondary'));
      }.width('100%').padding(24).alignItems(HorizontalAlign.Start);
    }.width('100%').height('100%').backgroundColor($r('app.color.start_window_background'));
  }
}
