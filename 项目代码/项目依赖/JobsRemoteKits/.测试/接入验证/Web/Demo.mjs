import {ScreenPeer} from '/sdk/Peer.mjs'
import {createDesk,loadSession,clearVideo} from '/sdk/Desk.mjs'
const $=id=>document.getElementById(id)
const video=document.querySelector('video')
const canvas=document.querySelector('canvas')
let active
function log(message) {
    const li=document.createElement('li')
    li.textContent=new Date().toLocaleTimeString('zh-CN',{hour12:false})+'  '+message
    $('history').prepend(li)
    if ($('history').children.length>5) $('history').lastChild.remove()
    $('status').textContent=message
}
function stop(message='共享已停止，连接与画面已清理') {
    const state=active
    active=null
    clearInterval(state?.timer)
    state?.s?.dispose()
    state?.out?.close()
    state?.incoming?.close()
    state?.desk?.close()
    video.classList.remove('enabled')
    video.onplaying=video.onclick=null
    clearVideo(video)
    $('start').disabled=false
    $('stop').disabled=$('test').disabled=$('ask').disabled=true
    $('grant').hidden=$('deny').hidden=$('revoke').hidden=true
    $('host').textContent='未共享'
    $('viewer').textContent='等待画面'
    log(message)
}
$('stop').onclick=()=>stop()
window.addEventListener('pagehide',()=>stop())
$('start').onclick=async()=>{
    if (active) return
    $('start').disabled=true
    $('stop').disabled=false
    const a=active={}
    log('正在连接本机两端…')
    try {
        const s=await loadSession()
        if (a!==active) return s.dispose()
        a.s=s
        if (!s.start()) throw Error()
        a.desk=createDesk(canvas)
        let grant=0,sequence=0,prev=0
        const closed=()=>{if (active===a) stop('连接已断开，请重新开始')}
        function refresh() {
            const phase=s.state
            if (phase===prev) return
            if (prev===3 && phase===1) log('控制已收回，继续观看')
            if (!a.out.send({type:'state',phase,grant:phase===3?grant:0})) return
            prev=phase
            $('host').textContent=['待启动','共享中','等待本机确认','已授权 30 秒'][phase]
            $('grant').hidden=$('deny').hidden=phase!==2
            $('revoke').hidden=phase!==3
            $('ask').disabled=!a.playing || phase!==1
        }
        a.out=new ScreenPeer({track:a.desk.stream.getVideoTracks()[0],onClose:closed,
            onReady:()=>{
                if (active!==a) return
                refresh()
                a.timer=setInterval(refresh,200)
            },onMessage:m=>{
                if (m.type==='request' && s.request()) {log('观看端申请控制练习画布');refresh()}
                if (m.type==='point') {
                    const p=s.accept(m,960,540)
                    if (p) a.desk.move(p)
                    log(p?'已接受输入 · '+p.x+' × '+p.y:'已拦截输入 · 授权无效')
                }
            }})
        let received=0
        a.incoming=new ScreenPeer({onClose:closed,onVideo:stream=>{video.srcObject=stream},
            onMessage:m=>{
                if (m.type!=='state') return
                if (m.grant) received=m.grant
                a.receivedPhase=m.phase
                $('ask').disabled=!a.playing || m.phase!==1
                $('test').disabled=false
                $('viewer').textContent=['待启动','仅观看','已申请','可操作'][m.phase]
                video.classList.toggle('enabled',m.phase===3)
            }})
        const send=p=>p && a.incoming.send({type:'point',...p,grant:received,sequence:++sequence})
        video.onclick=e=>send(s.point(e,video,960,540))
        $('test').onclick=()=>send({x:.5,y:.5})
        $('ask').onclick=()=>a.incoming.send({type:'request'})
        $('deny').onclick=()=>{s.deny();log('已拒绝控制，继续观看');refresh()}
        $('grant').onclick=()=>{grant=s.grant();log('已允许控制，请在观看端点击画面');refresh()}
        $('revoke').onclick=()=>{s.revoke();refresh()}
        video.onplaying=()=>{
            if (active!==a) return
            a.playing=true
            $('ask').disabled=a.receivedPhase!==1
            log('已收到 WebRTC 画面')
        }
        const offer=await a.out.describe()
        const answer=await a.incoming.describe(offer)
        await a.out.receive(answer)
    } catch {if (a===active) stop('连接失败，请确认核心文件及浏览器支持 WebRTC')}
}
