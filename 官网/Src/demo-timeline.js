import { createElement, MessageCircle, Send, Leaf, MoonStar, Star, Sparkle, Heart, Music,
  Camera, Cloud, Gift, Lightbulb, Mail, Sun, Bell, Bike } from "lucide";

// 与移动端 IMChatWallpaper 共用图案、错列和倾角。壁纸固定在阅读区，滚动时只移动消息。
export function wallpaper() {
  const motifs = [MessageCircle,Send,Leaf,MoonStar,Star,Sparkle,Heart,Music,
    Camera,Cloud,Gift,Lightbulb,Mail,Sun,Bell,Bike];
  const shapes = [];
  for (let row=0; row<8; row++) {
    for (let column=0; column<8; column++) {
      const seed=(row*73 + column*37) & 255;
      const x=column*42 + (row%2 ? 21 : 0) + 3*Math.sin(seed);
      const y=row*38 + 3*Math.cos(seed*2);
      const glyph=createElement(motifs[seed%motifs.length]);
      glyph.setAttribute("stroke-width","1.45");
      shapes.push(`<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)}) rotate(${Math.round(26*Math.sin(3*seed))}) scale(${((18+seed%7)/24).toFixed(2)}) translate(-12 -12)">${glyph.innerHTML}</g>`);
    }
  }
  const pattern=`<svg xmlns="http://www.w3.org/2000/svg" width="336" height="304"><g fill="none" stroke="black" stroke-width="1.45" stroke-linecap="round" stroke-linejoin="round">${shapes.join("")}</g></svg>`;
  return `url("data:image/svg+xml,${encodeURIComponent(pattern)}")`;
}

// 仅在原先位于底部、主动发送或点回到最新时跟随末条。来信、附件加载、面板展开都不能打断回看。
export function timeline(root, labels) {
  const resize = new ResizeObserver(entries => {
    for (const {target} of entries) {
      const box = target.closest("[data-timeline]");
      if (box?.isConnected) restore(box);
    }
  });
  const positions = new WeakMap();
  function latest(box,state,side,end) {
    const action=box.nextElementSibling;
    if (end) {
      state.added[side]=0;
      delete state.anchor[side];
    }
    const w=labels(side), count=state.added[side];
    const title=count ? w.newMessages.replace("{n}",String(count)) : "";
    action.hidden=end;
    action.querySelector("span").textContent=title;
    action.setAttribute("aria-label", title ? title+" · "+w.latest : w.latest);
  }
  function restore(box) {
    if (!box.clientHeight) return;
    const {state,side} = positions.get(box);
    const top = state.scroll[side];
    box.scrollTop = top ?? box.scrollHeight;
    const anchor=state.anchor[side];
    if (top!=null && anchor) {
      const item=box.querySelector('[data-message-key="'+anchor.key+'"]');
      if (item) box.scrollTop+=item.getBoundingClientRect().top-box.getBoundingClientRect().top-anchor.offset;
    }
    latest(box,state,side,box.scrollHeight-box.clientHeight-box.scrollTop < 3);
  }
  function attach(room) {
    resize.disconnect();
    for (const box of root.querySelectorAll("[data-timeline]")) {
      const side = box.dataset.timeline;
      const state = room(side);
      positions.set(box,{state,side});
      const track = () => {
        if (!box.isConnected || !box.clientHeight) return;
        const end = box.scrollHeight-box.clientHeight-box.scrollTop < 3;
        state.scroll[side]=end ? null : box.scrollTop;
        if (!end) {
          const top=box.getBoundingClientRect().top;
          const item=[...box.querySelectorAll("[data-message-key]")].find(node=>node.getBoundingClientRect().bottom>top);
          if (item) state.anchor[side]={key:item.dataset.messageKey,offset:item.getBoundingClientRect().top-top};
        }
        latest(box,state,side,end);
      };
      box.onscroll=track;
      box.nextElementSibling.onclick=() => {
        state.scroll[side]=null;
        restore(box);
        box.focus({preventScroll:true});
      };
      resize.observe(box);
      resize.observe(box.firstElementChild);
      restore(box);
    }
  }
  function capture() {
    // 浏览器会合并滚动事件，重绘前先取此刻的偏移量。
    for (const box of root.querySelectorAll("[data-timeline]")) box.onscroll?.();
  }
  return {capture,attach};
}
