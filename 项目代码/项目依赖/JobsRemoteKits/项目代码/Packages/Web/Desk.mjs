// Isolated exercise surface. No OS events, device input or remote commands.
export function createDesk(canvas) {
    const ctx=canvas.getContext('2d')
    let x=480,y=270,count=0
    function paint() {
        const bg=ctx.createLinearGradient(0,0,960,540)
        bg.addColorStop(0,'#16263e')
        bg.addColorStop(1,'#114f59')
        ctx.fillStyle=bg
        ctx.fillRect(0,0,960,540)
        ctx.fillStyle='#609197'
        for(let i=20;i<960;i+=32) for(let j=20;j<540;j+=32) ctx.fillRect(i,j,2,2)
        ctx.fillStyle='#eefeff'
        ctx.font='bold 30px system-ui'
        ctx.fillText('共享练习桌面',40,65)
        ctx.font='21px ui-monospace,monospace'
        ctx.fillStyle='#aceee1'
        ctx.fillText('X '+x+'    Y '+y+'    /    '+count+' 次操作',40,498)
        ctx.textAlign='right'
        ctx.fillText(new Date().toLocaleTimeString('zh-CN',{hour12:false}),920,65)
        ctx.textAlign='left'
        ctx.strokeStyle='#79f4bd'
        ctx.lineWidth=3
        ctx.beginPath();ctx.arc(x,y,33,0,Math.PI*2);ctx.stroke()
        ctx.beginPath();ctx.arc(x,y,10,0,Math.PI*2);ctx.fill()
    }
    paint()
    const stream=canvas.captureStream(15)
    const timer=setInterval(paint,350)
    return {
        stream,
        move(point){x=point.x;y=point.y;count++;paint()},
        close(){clearInterval(timer);stream.getTracks().forEach(t=>t.stop());ctx.clearRect(0,0,960,540)}
    }
}
export async function loadSession() {
    const {ScreenSession}=await import('./Session.mjs')
    const result=await fetch('/sdk/remote.wasm')
    if (!result.ok) throw Error('核心未就绪')
    return ScreenSession.open(await result.arrayBuffer())
}
export function clearVideo(video) {
    video.srcObject?.getTracks().forEach(track=>track.stop())
    video.srcObject=null
    video.removeAttribute('src')
    video.load()
}
