import { JobsGridMedia, JobsGridLabels } from './MediaGrid';

@Component
export struct JobsMediaPreview {
  @Prop items: JobsGridMedia[];
  @Prop labels: JobsGridLabels;
  @Prop initialIndex: number = 0;
  @State index: number = 0;
  @State muted: boolean = true;
  @State zoom: number = 1;
  onClose: () => void = () => {};
  onPage: (index: number) => void = () => {};

  aboutToAppear(): void {
    this.index = this.initialIndex;
    this.onPage(this.index);
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Swiper() {
        ForEach(this.items, (media: JobsGridMedia, index: number) => {
          Stack({ alignContent: Alignment.Center }) {
            if (media.video && index === this.index && media.source) {
              Video({ src: media.source, previewUri: media.poster }).width('100%').height('100%')
                .muted(this.muted).autoPlay(true).controls(true).objectFit(ImageFit.Contain);
            } else if (media.poster || (!media.video && media.source)) {
              Image(media.poster ?? media.source).width('100%').height('100%').objectFit(ImageFit.Contain)
                .scale({ x: index === this.index ? this.zoom : 1, y: index === this.index ? this.zoom : 1 })
                .gesture(PinchGesture().onActionUpdate((event: GestureEvent) => {
                  this.zoom = Math.max(1, Math.min(3, event.scale));
                }));
            } else {
              Text(media.name).fontColor(Color.White).padding(16);
            }
          }.width('100%').height('100%');
        }, (media: JobsGridMedia) => media.id);
      }.width('100%').height('100%').index(this.index).loop(false)
        .indicator(Indicator.dot().color('#77FFFFFF').selectedColor(Color.White).bottom(22))
        .onChange((index: number) => { this.index = index; this.zoom = 1; this.onPage(index); })
        .parallelGesture(PanGesture({ direction: PanDirection.Vertical }).onActionEnd((event: GestureEvent) => {
          if (this.zoom <= 1 && Math.abs(event.offsetY) > 72) { this.onClose(); }
        }));
      Row() {
        Button('✕').fontColor(Color.White).backgroundColor('#4F000000').accessibilityText(this.labels.close)
          .onClick(() => this.onClose());
        Blank();
        if (this.items[this.index]?.video) {
          Button(this.muted ? '🔇' : '🔊').fontColor(Color.White).backgroundColor('#4F000000')
            .accessibilityText(this.muted ? this.labels.unmute : this.labels.mute)
            .onClick(() => this.muted = !this.muted);
        }
      }.width('100%').padding(16);
    }.width('100%').height('100%').backgroundColor(Color.Black);
  }
}
