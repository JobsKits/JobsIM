// Keep the package declaration used by the host application's entry module.
package ohos_app_cangjie_entry

import jobsimkitschats.*
import jobsimkitschats.arkui.*
import kit.ArkUI.*
import ohos.arkui.state_macro_manage.*

class ChatMount {
    let id: String
    let target: ChatTarget

    init(id: String, target: ChatTarget) {
        this.id = id
        this.target = target
    }
}

@Component
public class PortableChat {
    let direct: ChatTarget
    let room: ChatTarget
    let makeClientId: () -> String
    @State var visible: Array<ChatMount> = []

    func build() {
        Column() {
            if (this.visible.isEmpty()) {
                Button("打开单聊").onClick({ _ => this.visible = [ChatMount("direct", this.direct)] })
                Button("打开聊天室").onClick({ _ => this.visible = [ChatMount("room", this.room)] })
            } else {
                ForEach(this.visible, itemGeneratorFunc: { item: ChatMount, _: Int64 =>
                    if (item.target.kind.isGroup()) {
                        JobsIMChatRoom(config: ChatConfig(item.target, this.makeClientId, { => this.visible = [] }))
                    } else {
                        JobsIMDirectChat(config: ChatConfig(item.target, this.makeClientId, { => this.visible = [] }))
                    }
                }, keyGeneratorFunc: { item: ChatMount, _: Int64 => item.id })
            }
        }
        .width(100.percent)
        .height(100.percent)
    }
}
