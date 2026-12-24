import settings from '@ohos.settings';

@Component
export struct AuthLogo {
  @Prop @Watch('playFlight') mode: string = 'login';
  @State private phase: number = 0;

  private motionEnabled(): boolean {
    const context = this.getUIContext().getHostContext();
    if (!context) {
      return false;
    }
    try {
      return Number(settings.getValueSync(context, settings.display.ANIMATOR_DURATION_SCALE, '1')) > 0;
    } catch {
      return false;
    }
  }

  private playFlight(): void {
    if (this.mode === 'recover' || !this.motionEnabled()) {
      this.phase = 0;
      return;
    }
    this.phase = -1;
    this.getUIContext().keyframeAnimateTo({ iterations: 1 }, [
      { duration: 550, curve: Curve.EaseInOut, event: () => { this.phase = 0.5; } },
      { duration: 300, curve: Curve.EaseInOut, event: () => { this.phase = 0; } }
    ]);
  }

  private scaleFactor(): number {
    return 1 + this.phase * (this.phase < 0 ? 0.99 : 0.2);
  }

  build() {
    Image($r('app.media.app_icon'))
      .width(44)
      .height(44)
      .objectFit(ImageFit.Contain)
      .scale({ x: this.scaleFactor(), y: this.scaleFactor() })
      .rotate({ angle: 8 * this.phase })
      .translate({ x: 12 * this.phase, y: -8 * this.phase })
      .accessibilityLevel('no')
      .onAppear(() => this.playFlight())
  }
}
