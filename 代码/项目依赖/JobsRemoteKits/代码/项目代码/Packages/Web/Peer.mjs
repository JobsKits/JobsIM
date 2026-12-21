// Screen-only WebRTC. The signalling adapter is supplied by the application.
export class ScreenPeer {
    #peer
    #channel
    #closed = false
    #monitor
    #relay
    constructor({track, onMessage, onVideo, onClose, onReady, onRoute, iceServers = [], iceTransportPolicy='all'}) {
        if (!['all','relay'].includes(iceTransportPolicy)) throw Error('无效的 ICE 策略')
        this.#relay=iceTransportPolicy==='relay'
        if (this.#relay && !iceServers.length) throw Error('缺少中继服务器')
        const peer = this.#peer = new RTCPeerConnection({iceServers,iceTransportPolicy})
        const report=async()=>{
            const route=await this.route().catch(()=>'unknown')
            if (this.#closed) return
            onRoute(route)
            this.#monitor=setTimeout(report,3000)
        }
        const bind = channel => {
            if (this.#channel || channel.label !== 'screen-events') return channel.close()
            this.#channel = channel
            channel.onopen=()=>{
                if (this.#closed) return
                if (onRoute) report()
                onReady?.()
            }
            channel.onclose=()=>{if (!this.#closed) onClose?.()}
            channel.onmessage=event=>{
                if (this.#closed || typeof event.data!=='string' || event.data.length>512) return
                let data
                try {data=JSON.parse(event.data)} catch {return}
                if (typeof data?.type==='string') onMessage?.(data)
            }
        }
        if (track) {
            if (track.kind!=='video' || track.readyState!=='live') throw Error('无可用的屏幕轨道')
            peer.addTransceiver(track,{direction:'sendonly'})
            bind(peer.createDataChannel('screen-events',{ordered:true}))
        } else {
            peer.ondatachannel=e=>bind(e.channel)
            peer.ontrack=e=>{if (!this.#closed && e.track.kind==='video') onVideo?.(new MediaStream([e.track]))}
        }
        peer.onconnectionstatechange=()=>{
            if (!this.#closed && ['disconnected','closed','failed'].includes(peer.connectionState)) onClose?.()
        }
    }
    async route() {
        const stats=await this.#peer.getStats()
        const entries=Array.from(stats.values())
        const transports=entries.filter(s=>s.type==='transport' && s.selectedCandidatePairId)
        let pairs=transports.map(s=>stats.get(s.selectedCandidatePairId))
        if (!pairs.length) {
            pairs=entries.filter(s=>s.type==='candidate-pair' && s.nominated && s.state==='succeeded')
            if (pairs.length!==1) return 'unknown'
        }
        const paths=pairs.map(pair=>{
            const types=[stats.get(pair?.localCandidateId)?.candidateType,stats.get(pair?.remoteCandidateId)?.candidateType]
            if (types.includes('relay')) return 'relay'
            return types.every(t=>['host','srflx','prflx'].includes(t))?'direct':'unknown'
        })
        return paths.every(path=>path===paths[0])?paths[0]:'unknown'
    }
    async describe(offer) {
        const pc=this.#peer
        if (offer) await this.receive(offer)
        await pc.setLocalDescription(offer ? await pc.createAnswer() : await pc.createOffer())
        if (pc.iceGatheringState!=='complete') await new Promise(resolve=>{
            const done=()=>{clearTimeout(timer);pc.onicegatheringstatechange=null;resolve()}
            const timer=setTimeout(done,this.#relay?10000:6000)
            pc.onicegatheringstatechange=()=>{if (pc.iceGatheringState==='complete') done()}
        })
        if (this.#closed) throw Error('连接已关闭')
        const desc=pc.localDescription.toJSON()
        if (this.#relay && !/^a=candidate:.* typ relay\b/m.test(desc.sdp)) {
            throw new DOMException('中继不可用，本次连接已停止','NetworkError')
        }
        return desc
    }
    receive(desc) { return this.#peer.setRemoteDescription(desc) }
    send(message) {
        if (this.#closed || this.#channel?.readyState!=='open' || this.#channel.bufferedAmount>65536) return false
        try {
            this.#channel.send(JSON.stringify(message))
            return true
        } catch {return false}
    }
    close() {
        if (this.#closed) return
        this.#closed=true
        clearTimeout(this.#monitor)
        this.#channel?.close()
        this.#peer.close()
    }
}
