// ChatPattern.ets
// JobsIM
// Created by Jobs on 2026年11月29日，星期日.

@Component
export struct ChatPattern {
  @Prop @Watch('draw') dark: boolean = false;
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));

  private draw(): void {
    const canvas = this.context;
    canvas.clearRect(0, 0, canvas.width, canvas.height);
    canvas.strokeStyle = this.dark ? '#273B33' : '#DBE9E0';
    canvas.lineWidth = 1.25;
    canvas.lineCap = 'round';
    canvas.lineJoin = 'round';

    const spacing = 58;
    for (let row = 0; row * spacing < canvas.height + spacing; row++) {
      for (let column = -1; column * spacing < canvas.width; column++) {
        const x = column * spacing + (row % 2) * spacing / 2 + 22;
        const y = row * spacing + 19;
        canvas.beginPath();
        if ((row + column) % 2 === 0) {
          canvas.moveTo(x - 8, y - 5);
          canvas.lineTo(x + 8, y - 5);
          canvas.lineTo(x + 8, y + 4);
          canvas.lineTo(x, y + 4);
          canvas.lineTo(x - 4, y + 8);
          canvas.lineTo(x - 4, y + 4);
          canvas.lineTo(x - 8, y + 4);
          canvas.closePath();
        } else {
          canvas.moveTo(x - 6, y + 5);
          canvas.lineTo(x + 8, y - 5);
          canvas.lineTo(x + 4, y + 8);
          canvas.lineTo(x, y + 3);
          canvas.closePath();
        }
        canvas.stroke();
      }
    }
  }

  build() {
    Canvas(this.context)
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.None)
      .onReady(() => this.draw())
      .onSizeChange(() => this.draw())
  }
}
