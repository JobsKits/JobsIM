export enum JobsMediaSource {
  Cancel,
  Library,
  Camera
}

@Component
export struct JobsMediaSourceSheet {
  @Prop libraryTitle: string = '';
  @Prop cameraTitle: string = '';
  @Prop cancelTitle: string = '';
  @Prop cardColor: string = '#F3F3F6';
  @Prop labelColor: string = '#17171A';
  @Prop separatorColor: string = '#DCDCE0';
  choose: (source: JobsMediaSource) => void = (_: JobsMediaSource) => {};

  @Builder
  private sourceRow(title: string, icon: string, source: JobsMediaSource) {
    Button({ type: ButtonType.Normal }) {
      Row({ space: 14 }) {
        Text(icon).fontSize(20).width(26).textAlign(TextAlign.Center).accessibilityLevel('no');
        Text(title).fontSize(16).fontColor(this.labelColor).layoutWeight(1);
      }.width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 });
    }.width('100%').constraintSize({ minHeight: 52 }).borderRadius(0)
      .backgroundColor(this.cardColor).accessibilityText(title).onClick(() => this.choose(source));
  }

  build() {
    Column({ space: 10 }) {
      Column() {
        this.sourceRow(this.libraryTitle, '▧', JobsMediaSource.Library);
        Divider().color(this.separatorColor);
        this.sourceRow(this.cameraTitle, '📷', JobsMediaSource.Camera);
      }.width('100%').borderRadius(14).clip(true);
      Button(this.cancelTitle, { type: ButtonType.Normal })
        .width('100%').constraintSize({ minHeight: 52 }).borderRadius(14)
        .backgroundColor('#B81C2E').fontColor(Color.White)
        .onClick(() => this.choose(JobsMediaSource.Cancel));
    }.width('100%').constraintSize({ maxWidth: 460 }).padding({ left: 16, right: 16, top: 12, bottom: 12 });
  }
}
