import vibrator from '@ohos.vibrator';

export interface JobsGridMedia {
  id: string;
  name: string;
  source: ResourceStr;
  poster?: ResourceStr;
  video: boolean;
}

export interface JobsGridLabels {
  add: string;
  trash: string;
  close: string;
  mute: string;
  unmute: string;
}

const maxItems = 9;
const columns = 3;
const gap = 6;

@Component
export struct JobsMediaGrid {
  @Prop items: JobsGridMedia[];
  @Prop editing: boolean = false;
  @Prop busy: boolean = false;
  @Prop foreground: ResourceColor = '#262626';
  @Prop surface: ResourceColor = '#F3F4F7';
  @Prop labels: JobsGridLabels;
  onAdd: () => void = () => {};
  onPreview: (index: number) => void = () => {};
  onChange: (items: JobsGridMedia[]) => void = () => {};
  onDragChange: (dragging: boolean) => void = () => {};
  @State gridWidth: number = 0;
  @State dragIndex: number = -1;
  @State deleteActive: boolean = false;
  @State wiggleFrame: number = 0;
  private wiggleOffsets: number[] = [];
  private wiggleTimer: number = -1;
  private startX: number = 0;
  private startY: number = 0;
  private hasMoved: boolean = false;
  private suppressClickUntil: number = 0;

  private tileSize(): number {
    return Math.max(1, (this.gridWidth - 2 * gap) / columns);
  }

  private itemCount(): number {
    return Math.min(maxItems, this.items.length);
  }

  private rows(): number[] {
    const count = this.itemCount();
    const visible = count + (this.editing && count < maxItems ? 1 : 0);
    return [0, 1, 2].slice(0, Math.ceil(visible / columns));
  }

  private begin(index: number): void {
    if (this.busy || index >= this.itemCount()) { return; }
    this.suppressClickUntil = Date.now() + 700;
    vibrator.startVibration({ type: 'time', duration: 35 }, { usage: 'touch' }).catch(() => {});
    if (!this.editing) {
      this.onPreview(index);
      return;
    }
    this.wiggleOffsets = this.items.map(() => Math.random() * 2 * Math.PI);
    this.dragIndex = index;
    this.onDragChange(true);
    this.wiggleTimer = setInterval(() => this.wiggleFrame += 1, 130);
  }

  private angle(index: number): number {
    return this.dragIndex >= 0 && this.dragIndex !== index
      ? Math.sin(this.wiggleFrame * 1.8 + (this.wiggleOffsets[index] ?? 0)) * 3 : 0;
  }

  private destination(x: number, y: number): number {
    const stride = this.tileSize() + gap;
    const startColumn = this.dragIndex % columns;
    const startRow = Math.floor(this.dragIndex / columns);
    const column = Math.floor(startColumn + 0.5 + (x - this.startX) / stride);
    const row = Math.floor(startRow + 0.5 + (y - this.startY) / stride);
    if (column < 0 || column >= columns || row < 0) { return -1; }
    return row * columns + column;
  }

  private landsInDelete(x: number, y: number): boolean {
    const stride = this.tileSize() + gap;
    const cursorX = (this.dragIndex % columns + 0.5) * stride + x - this.startX;
    const cursorY = (Math.floor(this.dragIndex / columns) + 0.5) * stride + y - this.startY;
    const threshold = this.rows().length * stride;
    return cursorX >= 0 && cursorX <= this.gridWidth && cursorY >= threshold && cursorY <= threshold + 56;
  }

  private touch(event: TouchEvent, index: number): void {
    if (!this.editing || !event.changedTouches.length) { return; }
    const position = event.changedTouches[0];
    if (event.type === TouchType.Down) {
      this.startX = position.windowX;
      this.startY = position.windowY;
      this.hasMoved = false;
      return;
    }
    if (this.dragIndex !== index) { return; }
    if (event.type === TouchType.Move) {
      this.hasMoved = this.hasMoved || Math.hypot(position.windowX - this.startX, position.windowY - this.startY) > 10;
      this.deleteActive = this.landsInDelete(position.windowX, position.windowY);
    } else if (event.type === TouchType.Up) {
      const removing = this.landsInDelete(position.windowX, position.windowY);
      const destination = this.destination(position.windowX, position.windowY);
      const source = this.dragIndex;
      this.finish();
      if (!this.hasMoved && !removing && destination === source) {
        this.onPreview(source);
      } else if (removing || (destination >= 0 && destination < this.itemCount() && destination !== source)) {
        const next = this.items.slice();
        const picked = next.splice(source, 1)[0];
        if (!removing) { next.splice(destination, 0, picked); }
        this.getUIContext().animateTo({ duration: 190 }, () => this.onChange(next));
      }
    } else if (event.type === TouchType.Cancel) {
      this.finish();
    }
  }

  aboutToDisappear(): void { this.finish(); }

  private finish(): void {
    if (this.wiggleTimer >= 0) {
      clearInterval(this.wiggleTimer);
      this.wiggleTimer = -1;
    }
    if (this.dragIndex >= 0) { this.onDragChange(false); }
    this.dragIndex = -1;
    this.deleteActive = false;
    this.suppressClickUntil = Date.now() + 250;
  }

  @Builder private resource(index: number) {
    Stack({ alignContent: Alignment.BottomEnd }) {
      if (this.items[index].poster || (!this.items[index].video && this.items[index].source)) {
        Image(this.items[index].poster ?? this.items[index].source)
          .width('100%').height('100%').objectFit(ImageFit.Cover);
      }
      if (!this.items[index].source && !this.items[index].poster && !this.items[index].video) {
        Text(this.items[index].name).width('100%').height('100%').maxLines(2)
          .fontSize(12).fontColor(this.foreground).textAlign(TextAlign.Center).padding(7);
      }
      if (this.items[index].video) {
        Text('▶').fontSize(13).fontColor(Color.White).padding(7).backgroundColor('#A6000000').borderRadius(16).margin(5);
      }
    }
      .width(this.tileSize()).height(this.tileSize()).borderRadius(7).clip(true)
      .backgroundColor(this.surface)
      .opacity(this.dragIndex === index ? 0.45 : 1)
      .scale({ x: this.editing && this.dragIndex >= 0 && this.dragIndex !== index ? 0.96 : 1,
        y: this.editing && this.dragIndex >= 0 && this.dragIndex !== index ? 0.96 : 1 })
      .rotate({ angle: this.angle(index), centerX: '50%', centerY: '50%' })
      .animation({ duration: 130, curve: Curve.EaseInOut })
      .accessibilityText(this.items[index].name)
      .onClick(() => { if (Date.now() > this.suppressClickUntil) { this.onPreview(index); } })
      .onTouch((event: TouchEvent) => this.touch(event, index))
      .parallelGesture(LongPressGesture({ repeat: false, duration: 500 }).onAction(() => this.begin(index)));
  }

  build() {
    Column({ space: gap }) {
      ForEach(this.rows(), (row: number) => {
        Row({ space: gap }) {
          ForEach([0, 1, 2], (column: number) => {
            if (row * columns + column < this.itemCount()) {
              this.resource(row * columns + column);
            } else if (row * columns + column === this.itemCount() && this.editing) {
              Button('+', { type: ButtonType.Normal })
                .width(this.tileSize()).height(this.tileSize()).fontSize(30)
                .backgroundColor(Color.Transparent).fontColor(this.foreground)
                .border({ width: 1, color: this.foreground, radius: 7 }).accessibilityText(this.labels.add)
                .enabled(!this.busy).onClick(() => this.onAdd());
            } else {
              Blank().width(this.tileSize()).height(this.tileSize());
            }
          }, (column: number) => column.toString());
        }.width('100%');
      }, (row: number) => row.toString());
      if (this.dragIndex >= 0 && this.editing) {
        Text('🗑  ' + this.labels.trash).fontSize(14).fontColor(Color.White).textAlign(TextAlign.Center)
          .width('100%').height(48).backgroundColor(this.deleteActive ? '#B71C1C' : '#D32F2F').borderRadius(7);
      }
    }.width('100%').onAreaChange((_, area: Area) => {
      const width = Number(area.width);
      if (width > 0 && width !== this.gridWidth) { this.gridWidth = width; }
    });
  }
}
