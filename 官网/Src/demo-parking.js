// Follow the mobile edge gesture. An interrupted or shallow drag leaves the shortcut list unchanged.
export function installParking(phone, current, navigate) {
  let drag;
  const reduced = matchMedia("(prefers-reduced-motion: reduce)");
  phone.addEventListener("pointerdown",event => {
    const sheet = event.target.closest(".im-chat-sheet");
    if (!event.isPrimary || event.button || !sheet || !current().fromMessages ||
        event.clientX-phone.getBoundingClientRect().left > 32 ||
        event.target.closest("button,input,textarea,video,audio,a")) return;
    drag = {sheet, id:event.pointerId, start:event.clientX, y:event.clientY, width:phone.clientWidth};
  });
  function finish(event) {
    if (!drag || event.pointerId!==drag.id) return;
    const {sheet, start, width, moving, id} = drag;
    drag = null;
    if (!sheet.isConnected || !moving) return;
    if (sheet.hasPointerCapture(id)) sheet.releasePointerCapture(id);
    const fraction = event.type==="pointercancel" ? 0 : (event.clientX-start)/width;
    const park = fraction>=.8;
    if (park) navigator.vibrate?.(25);
    const end = park ? "translateX(calc(50% - 30px)) scale(.095)" :
      fraction>=.25 ? "translateX(100%)" : "none";
    const animation = sheet.animate([{transform:sheet.style.transform}, {transform:end}],
      {duration:reduced.matches ? 0 : 220, easing:"ease-out", fill:"forwards"});
    animation.onfinish = () => {
      if (!sheet.isConnected) return;
      if (fraction>=.25) navigate(park);
      else {
        sheet.style.transform="";
        animation.cancel();
        phone.querySelector(".im-underlay")?.remove();
      }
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
}

// Browser previews cannot depend on device motion. Offer the same clear-all operation explicitly.
export function clearParkingLabel(lang) {
  return {
    "zh-CN":"清空挂起", "zh-TW":"清空掛起", en:"Unpark all", ja:"すべての保留を解除",
    fr:"Tout retirer de la liste", es:"Quitar todas de la lista", de:"Alle aus der Liste entfernen",
    ru:"Убрать все из списка", ko:"모든 보류 해제", bo:"ཐོ་གཞུང་ནས་ཚང་མ་འདོར།",
  }[lang] ?? "Unpark all";
}

export function parkingGestures(phone, openList) {
  let hold, swipe, held=false;
  // A touch release after the long press can synthesize a click on the newly opened row.
  phone.addEventListener("click",event=>{
    if (!held || !event.detail) return;
    held=false;
    event.preventDefault();
    event.stopPropagation();
  },true);
  phone.addEventListener("contextmenu",event=>{
    if (!event.target.closest(".im-parked")) return;
    event.preventDefault();
    clearTimeout(hold);
    held=true;
    openList();
  });
  phone.addEventListener("pointerdown",event=>{
    held=false;
    if (!event.isPrimary || event.button) return;
    const trigger=event.target.closest(".im-parked");
    if (trigger) {
      hold=setTimeout(()=>{
        if (!trigger.isConnected) return;
        held=true;
        openList();
      },500);
      return;
    }
    const button=event.target.closest(".im-park-open");
    if (!button) return;
    swipe={button,id:event.pointerId,x:event.clientX,y:event.clientY};
  });
  phone.addEventListener("pointermove",event=>{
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
