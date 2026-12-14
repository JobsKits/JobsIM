package jobsimkitschats

import std.collection.ArrayList

private class FixtureTransport <: ChatTransport {
    let histories = ArrayList<(Option<Array<ChatMessage>>) -> Unit>()
    let sends = ArrayList<(Option<ChatMessage>) -> Unit>()
    let ids = ArrayList<String>()
    let texts = ArrayList<String>()
    let historyTargets = ArrayList<String>()
    let sendTargets = ArrayList<String>()

    public func listMessages(conversationId: String, complete: (Option<Array<ChatMessage>>) -> Unit): Unit {
        this.historyTargets.add(conversationId)
        this.histories.add(complete)
    }

    public func sendText(conversationId: String, text: String, clientMsgId: String,
        complete: (Option<ChatMessage>) -> Unit): Unit {
        this.sendTargets.add(conversationId)
        this.ids.add(clientMsgId)
        this.texts.add(text)
        this.sends.add(complete)
    }
}

private func check(condition: Bool, label: String): Unit {
    if (!condition) {
        throw Exception(label)
    }
}

private func row(id: String, conversationId: String, senderId: String, clientMsgId: String): ChatMessage {
    return ChatMessage(id, conversationId, senderId, "同事", clientMsgId, id)
}

private class FixtureIds {
    var sequence: Int64 = 0

    func next(): String {
        this.sequence += 1
        return this.sequence.toString()
    }
}

main(): Unit {
    let transport = FixtureTransport()
    let ids = FixtureIds()
    let session = ChatSession({ => ids.next() }, { => () })
    let direct = ChatTarget(ChatKind.Direct, "direct", "me", "单聊", transport)
    let room = ChatTarget(ChatKind.Group, "room", "me", "协作", transport)
    check(!session.bind(direct, ChatKind.Group), "wrong entry")
    check(transport.histories.isEmpty(), "rejected entry called transport")
    check(session.bind(direct, ChatKind.Direct), "direct bind")

    let saved = row("first", "direct", "peer", "")
    transport.histories[0](Some([saved, saved]))
    check(session.messages().size == 1, "history deduplication")
    session.refresh()
    transport.histories[1](Some([row("crossed", "room", "peer", "")]))
    check(session.loadFailed() && session.messages().size == 1, "wrong history scope")

    check(!session.send(" "), "blank text")
    check(session.send("original"), "send")
    transport.sends[0](None)
    check(session.pending().getOrThrow().failed, "failure status")
    session.retry()
    session.retry()
    check(transport.sends.size == 2, "in-flight retry duplicated")
    check(transport.ids[0] == transport.ids[1] && transport.texts[0] == transport.texts[1] &&
        transport.sendTargets[1] == "direct", "retry intent")
    transport.sends[1](Some(row("other", "direct", "peer", transport.ids[1])))
    check(session.pending().getOrThrow().failed, "accepted another user's receipt")
    session.retry()
    let delivered = row("delivered", "direct", "me", transport.ids[2])
    session.refresh()
    transport.histories[2](Some([delivered]))
    check(session.pending().isNone(), "history did not clear pending")
    check(session.send("next"), "history confirmation did not release send")
    transport.sends[2](None)
    check(session.pending().getOrThrow().clientMsgId == transport.ids[3], "late failure revived pending")
    check(session.messages().size == 2, "history lost committed messages")

    session.refresh()
    check(session.bind(room, ChatKind.Group), "room bind")
    check(transport.historyTargets[4] == "room", "room history queried wrong scope")
    transport.histories[3](Some([saved]))
    transport.sends[3](Some(row("late", "direct", "me", transport.ids[3])))
    check(session.messages().isEmpty() && session.loading(), "previous conversation repainted")
    session.send("room")
    session.close()
    transport.histories[4](Some([row("late-room", "room", "peer", "")]))
    transport.sends[4](None)
    check(session.messages().isEmpty() && !session.loading() && session.pending().isNone(), "closed chat repainted")
    check(session.bind(room, ChatKind.Group), "room reopen")
    check(session.send("new"), "send while history loads")
    let fresh = row("fresh", "room", "me", transport.ids[5])
    transport.sends[5](Some(fresh))
    let old = row("old", "room", "peer", "")
    transport.histories[5](Some([old]))
    check(session.messages().size == 2 && session.messages()[0].id == "old" &&
        session.messages()[1].id == "fresh", "late history sorted after new receipt")
    session.refresh()
    let intervening = row("intervening", "room", "peer", "")
    transport.histories[6](Some([old, intervening, fresh]))
    check(session.messages().size == 3 && session.messages()[1].id == "intervening" &&
        session.messages()[2].id == "fresh", "confirmed send failed to join history order")
    println("JobsIM Cangjie chat session checks passed")
}
