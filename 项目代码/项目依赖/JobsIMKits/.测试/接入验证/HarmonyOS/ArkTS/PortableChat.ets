import { ChatTarget, JobsIMChatRoom, JobsIMDirectChat } from 'jobsim_kits';

@ComponentV2
export struct PortableChat {
  @Param @Require direct: ChatTarget;
  @Param @Require room: ChatTarget;
  @Local private view: string = '';

  build() {
    Column() {
      if (this.view === 'direct') {
        JobsIMDirectChat({ target: this.direct, onClose: () => { this.view = ''; } })
      } else if (this.view === 'room') {
        JobsIMChatRoom({ target: this.room, onClose: () => { this.view = ''; } })
      } else {
        Button('打开单聊').onClick(() => { this.view = 'direct'; })
        Button('打开聊天室').onClick(() => { this.view = 'room'; })
      }
    }
    .width('100%')
    .height('100%')
  }
}
