// Follow the mobile edge gesture. An interrupted or shallow drag leaves the shortcut list unchanged.
export function installParking(phone, current, navigate) {
  let drag;
  const reduced = matchMedia("(prefers-reduced-motion: reduce)");
  phone.addEventListener("pointerdown",event => {
    const sheet = event.target.closest(".im-chat-sheet");
    if (!event.isPrimary || event.button || !sheet || current().mobile!=="chat" ||
        event.clientX-phone.getBoundingClientRect().left > 32 ||
        event.target.closest("button,input,textarea,video,audio,a")) return;
    drag = {sheet, id:event.pointerId, start:event.clientX, y:event.clientY, width:sheet.clientWidth};
  });
  function finish(event) {
    if (!drag || event.pointerId!==drag.id) return;
    if (event.type==="lostpointercapture" && event.target!==drag.sheet) return;
    const {sheet, start, width, moving, id} = drag;
    drag = null;
    if (!sheet.isConnected || !moving) return;
    if (sheet.hasPointerCapture(id)) sheet.releasePointerCapture(id);
    const fraction = event.type==="pointercancel" || event.type==="lostpointercapture" ? 0 : (event.clientX-start)/width;
    const park = fraction>=.8;
    if (park) navigator.vibrate?.(25);
    if (fraction<.25) {
      sheet.style.transform="";
      phone.querySelector(".im-underlay")?.remove();
      return;
    }
    const end = park ? "translateX(calc(50% - 30px)) scale(.095)" : "translateX(100%)";
    const animation = sheet.animate([{transform:sheet.style.transform}, {transform:end}],
      {duration:reduced.matches ? 0 : 220, easing:"ease-out", fill:"forwards"});
    animation.onfinish = () => {
      if (!sheet.isConnected) return;
      navigate(park);
    };
  }
  phone.addEventListener("pointermove",event => {
    if (!drag || event.pointerId!==drag.id) return;
    const dx = event.clientX-drag.start;
    if (!drag.moving) {
      if (Math.abs(event.clientY-drag.y)>Math.abs(dx) || !drag.sheet.isConnected) {
        drag=null;
        return;
      }
      if (dx<5) return;
      drag.moving=true;
      drag.sheet.setPointerCapture(drag.id);
      const underlay=document.createElement("div");
      underlay.className="im-underlay";
      underlay.inert=true;
      underlay.textContent=drag.sheet.querySelector(".im-head strong").firstChild.textContent;
      drag.sheet.before(underlay);
    }
    drag.sheet.style.transform="translateX("+Math.max(0,dx)+"px)";
    if (dx>=drag.width*.8) finish(event);
  });
  phone.addEventListener("pointerup",finish);
  phone.addEventListener("pointercancel",finish);
  phone.addEventListener("lostpointercapture",finish);
}

// Browser previews cannot depend on device motion. Offer the same clear-all operation explicitly.
export function clearParkingLabel(lang) {
  return {
    "zh-CN":"清空挂起", "zh-TW":"清空掛起", en:"Unpark all", ja:"すべての保留を解除",
    fr:"Tout retirer de la liste", es:"Quitar todas de la lista", de:"Alle aus der Liste entfernen",
    ru:"Убрать все из списка", ko:"모든 보류 해제", bo:"ཐོ་གཞུང་ནས་ཚང་མ་འདོར།",
  }[lang] ?? "Unpark all";
}

// Store the vertical fraction so the shortcut follows the phone when its frame resizes.
export function dockShortcut(button, position={left:false,y:.5}) {
  button.style.left=position.left ? "9px" : "calc(100% - 51px - var(--side-rail, 0px))";
  button.style.top=`clamp(36px, calc(${position.y*100}% - 21px), calc(100% - var(--dock-bottom, 116px)))`;
}

export function parkingGestures(phone, current, openList, openReads) {
  let hold, swipe, drag, held=false;
  const triggers='.im-parked,.im-tabs [data-action="messages"]';
  const present=button=>button.matches(".im-parked") ? openList() : openReads();
  // A touch release after the long press can synthesize a click on the newly opened row.
  phone.addEventListener("click",event=>{
    if (!held || !event.detail) return;
    held=false;
    event.preventDefault();
    event.stopPropagation();
  },true);
  phone.addEventListener("contextmenu",event=>{
    const button=event.target.closest(triggers);
    if (!button) return;
    event.preventDefault();
    if (drag?.moving) return;
    clearTimeout(hold);
    drag=null;
    held=true;
    present(button);
  });
  phone.addEventListener("pointerdown",event=>{
    held=false;
    if (!event.isPrimary || event.button) return;
    const trigger=event.target.closest(triggers);
    if (trigger) {
      if (trigger.matches(".im-parked")) {
        drag={button:trigger,id:event.pointerId,x:event.clientX,y:event.clientY,left:trigger.offsetLeft,top:trigger.offsetTop};
      }
      hold=setTimeout(()=>{
        if (!trigger.isConnected) return;
        drag=null;
        held=true;
        present(trigger);
      },500);
      return;
    }
    const button=event.target.closest(".im-park-open");
    if (!button) return;
    swipe={button,id:event.pointerId,x:event.clientX,y:event.clientY};
  });
  phone.addEventListener("pointermove",event=>{
    if (drag && drag.id===event.pointerId) {
      const {button,id,x,y,left,top}=drag;
      const dx=event.clientX-x, dy=event.clientY-y;
      if (!button.isConnected || (!drag.moving && Math.hypot(dx,dy)<6)) return;
      clearTimeout(hold);
      if (!drag.moving) {
        drag.moving=true;
        button.setPointerCapture(id);
      }
      const style=getComputedStyle(phone);
      const right=phone.clientWidth-parseFloat(style.paddingRight)-button.offsetWidth-9;
      const bottom=phone.clientHeight-(parseFloat(style.getPropertyValue("--dock-bottom")) || 116);
      button.style.left=`${Math.max(9,Math.min(right,left+dx))}px`;
      button.style.top=`${Math.max(36,Math.min(bottom,top+dy))}px`;
      return;
    }
    if (!swipe || swipe.id!==event.pointerId) return;
    const {button,id,x,y}=swipe;
    const dx=x-event.clientX;
    if (!swipe.moving) {
      if (Math.abs(event.clientY-y)>Math.abs(dx) || !button.isConnected) {
        swipe=null;
        return;
      }
      if (dx<6) return;
      swipe.moving=true;
      button.setPointerCapture(id);
    }
    button.style.transform=`translateX(-${Math.max(0,Math.min(dx,button.offsetWidth))}px)`;
  });
  function finish(event) {
    clearTimeout(hold);
    if (drag && drag.id===event.pointerId) {
      const {button,id,moving}=drag;
      drag=null;
      if (!moving || !button.isConnected) return;
      if (button.hasPointerCapture(id)) button.releasePointerCapture(id);
      held=true;
      if (event.type==="pointerup") {
        current().parkingPosition={
          left:button.offsetLeft+button.offsetWidth/2<(phone.clientWidth-parseFloat(getComputedStyle(phone).paddingRight))/2,
          y:(button.offsetTop+button.offsetHeight/2)/phone.clientHeight,
        };
      }
      dockShortcut(button,current().parkingPosition);
      return;
    }
    if (!swipe || swipe.id!==event.pointerId) return;
    const {button,id,x,moving}=swipe;
    swipe=null;
    if (!moving || !button.isConnected) return;
    if (button.hasPointerCapture(id)) button.releasePointerCapture(id);
    // A swipe must never open the row on the synthesized click.
    const prevent=click=>{click.preventDefault();click.stopPropagation();};
    button.addEventListener("click",prevent,{once:true});
    setTimeout(()=>button.removeEventListener("click",prevent),300);
    const distance=event.type==="pointercancel" ? 0 : x-event.clientX;
    button.style.transform="";
    if (distance>button.offsetWidth*.6) button.previousElementSibling.click();
    else button.parentElement.classList.toggle("revealed",distance>25);
  }
  phone.addEventListener("pointerup",finish);
  phone.addEventListener("pointercancel",finish);
  phone.addEventListener("pointerleave",()=>clearTimeout(hold));
}
