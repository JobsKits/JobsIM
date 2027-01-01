import { bindVerification, watchDemoCaptchas, clearProof, demoIdentity, mailPanel, verificationLabels } from "./demo-verification.js";
import { createElement, ArrowUp, ArrowDown, BatteryFull, Check, CheckCheck, ChevronLeft, ContactRound, Globe, LogOut, Pin, Reply, Search, X, MessageCircle, Monitor,
  RotateCcw, Settings, Smartphone, PanelRight, Columns2, Phone, PhoneIncoming, PhoneOff, Star, Terminal, Trash2, Users, Video, Wifi, WifiOff, Lock } from "lucide";
import { bindAuth, authScreen, authAction, changeAuthPreference, restoreAuthInputs, submitAuth } from "./demo-auth.js";
import { bindProfile, profileAction, profileScreen, profileTab, releaseProfile } from "./demo-profile.js";
import { createMedia, mediaTools, mediaBubble, mediaLabel, releaseMedia } from "./demo-media.js";
import { timeline, wallpaper } from "./demo-timeline.js";
import { installParking, parkingGestures, clearParkingLabel, dockShortcut } from "./demo-parking.js";
import { bindGroupDetails, groupDetails, initialGroup } from "./demo-group.js";
import { demoCopy } from "./demo-copy.js";
import { discoverLabels, mountDiscover } from "./demo-discover.js";

const escapeText = text => String(text).replaceAll("&","&amp;").replaceAll("<","&lt;")
  .replaceAll(">","&gt;").replaceAll('"',"&quot;");
const icon = name => {
  const svg = createElement(name);
  svg.setAttribute("aria-hidden","true");
  return svg.outerHTML;
};
const button = (action, label, picture, pressed, extra = "") =>
  `<button type="button" data-action="${action}" ${pressed === undefined ? "" : `aria-pressed="${pressed}"`} ${extra}>
    ${picture ? icon(picture) : ""}${escapeText(label)}</button>`;
const peer = side => side === "phone" ? "Alex" : "Lin";
const opposite = side => side === "phone" ? "desk" : "phone";
const terminals = {phone:Smartphone, pc:Monitor, web:Globe};
const screens = {regular:Smartphone, folded:PanelRight, unfolded:Columns2};
const modes = {macos:"MacOS", windowsos:"WindowsOS", cli:"CLI"};
const authPages = ["login","register","forgot","support","change","prompt","link"];
const queries = ["conversations", "history 42", "sync 42", "outbox"];
const fingerprints={Lin:"DEMO-013A-39E2-D508",Alex:"DEMO-BA89-32D7-AE99",Maya:"DEMO-780F-C261-18ED",extra:"DEMO-2873-FE40-6C87"};

// 每一期单独保留当前页状态，Web、原生桌面与 CLI 观察同一个会话。永不调用客户端或客服的发送路径。
function clock() {
  return new Date().toLocaleTimeString("en-GB",{hour:"2-digit",minute:"2-digit"});
}

function conversation() {
  return {share:false, clearedThrough:0, scroll:{}, anchor:{}, added:{phone:0,desk:0}, reply:{}, pin:{}, attachments:{},
    drafts:{phone:"",desk:"",cli:""}, unread:{phone:0,desk:0}};
}

function session(phase) {
  return {
    page:phase === "standard" ? "devices" : "messages", mobile:"login", screen:"regular", profile:{}, appearance:{}, identity:demoIdentity(),
    channel:phase === "basic" ? "macos" : "web", pc:"macos", desktop:"login", completed:{},
    filter:"", search:"", category:"all", menu:{}, parked:[],
    selected:{phone:"direct",desk:"direct"}, rooms:{direct:conversation(),group:conversation()},
    groupInfo:initialGroup(), recent:{phone:[],desk:[]},
    focus:phase === "basic" ? "phone" : "web", offline:false,
    list:[], syncPage:0, missingKey:false, extraDevice:"pending", keyReview:new Set(),
    logs:[], cli:{chat:false,history:[],index:0,staged:"",error:""}, unread:{}, notice:"", devices:{mic:0,camera:0,speaker:0}, weak:false, size:50, index:0,
  };
}

export function mountDemo({ scene, initialPhase="basic", prepareSession, openFavorites } = {}) {
  const root = document.querySelector("#demo");
  if (!root) return;
  const get = selector => root.querySelector(selector);
  const live = get(".demo-live");
  const stage = get(".demo-stage");
  const phone = get('[data-end="phone"]');
  const desk = get('[data-end="desk"]');
  const compact = matchMedia("(max-width: 900px)");
  let phase = initialPhase;
  const sessions = new Map();
  let s = session(phase);
  prepareSession?.(s);
  sessions.set(phase,s);
  bindAuth(root);
  bindVerification(root, () => s.identity);
  const syncCaptchas=watchDemoCaptchas(root);
  bindProfile(phone, () => s.profile);
  const deskInGroup=()=>s.groupInfo.members.includes("Alex");
  bindGroupDetails(phone,()=>s,render,name=>{
    s.groupInfo.members=s.groupInfo.members.filter(member=>member!==name);
    s.groupInfo.admins.delete(name);
    if (name!=="Alex") return;
    s.selected.desk="direct";
    s.rooms.group.unread.desk=0;
    s.rooms.group.added.desk=0;
    s.cli.picking=null;
    if (s.cli.room==="group") {
      s.cli.chat=false;
      s.cli.room="direct";
    }
  });
  const roomId=side=>side==="cli" ? "direct" : side==="desk" && s.channel==="cli" ?
    s.cli.room ?? "direct" : s.selected[side];
  const room=side=>s.rooms[roomId(side)];
  const roomName=(side,id)=>id==="group" ? "JobsIM · "+words(side).group : peer(side);
  const avatar=name=>{
    const photo=name==="Lin" && s.profile.avatar;
    const picture=photo && !photo.video ? `<img alt="" draggable="false" src="${escapeText(photo.url)}">` : name[0];
    return `<b class="im-avatar im-${name}" aria-hidden="true">${picture}</b>`;
  };
  // Reuse the same portraits in the directory, chat details and parked rows.
  const roomIcon=(side,id)=>id==="group" ?
    `<b class="im-avatar im-team" aria-hidden="true">${s.groupInfo.members.map(avatar).join("")}</b>` : avatar(peer(side));
  installParking(phone, () => s, parked => {
    s.mobile=s.chatOrigin ?? "messages";
    if (parked) s.parked=[s.selected.phone,...s.parked.filter(id=>id!==s.selected.phone)];
    s.search="";
    s.menu={};
    render();
  });
  parkingGestures(phone,()=>s,()=>showParking(true),()=>{
    s.readMenu=true;
    render();
    phone.querySelector('[data-action="read-all"]')?.focus({preventScroll:true});
  });
  live.hidden = false;
  const fly = scene ? scene(stage) : () => {};

  const lang = side => side==="phone" && s.appearance.language ? s.appearance.language : document.documentElement.lang;
  // 手机手动选语后，官网和电脑端仍使用页头语言。
  const copies = new Map();
  const words = side => {
    const locale = lang(side);
    if (!copies.has(locale)) copies.set(locale,demoCopy(locale));
    return copies.get(locale);
  };
  let w=words();
  const feeds=timeline(root,words);
  phone.style.setProperty("--motifs",wallpaper());
  const editor = side => get(`[data-side="${side}"] .im-editor`);
  const media = createMedia({
    root,
    setDraft(side,attachment) {
      releaseMedia(room(side).attachments[side]);
      room(side).attachments[side]=attachment;
      render();
    },
    insertText(side,text) {
      const field=editor(side);
      const start=field.selectionStart, end=field.selectionEnd;
      if (field.value.length-end+start+text.length>field.maxLength) return;
      field.setRangeText(text,start,end,"end");
      room(side).drafts[side]=field.value;
      s.recent[side]=[text,...s.recent[side].filter(value=>value!==text)].slice(0,40);
      render();
      editor(side).focus({preventScroll:true});
      editor(side).setSelectionRange(start+text.length,start+text.length);
    },
  });

  function compose(side) {
    const w=words(side);
    const cli = side==="cli";
    const placeholder = cli ? (s.cli.chat ? w.placeholder : "send 42 …") : side==="desk" && s.channel!=="web" ?
      w.send+(s.channel==="macos" ? " · ⌘ Return" : " · Enter") : w.placeholder;
    const attrs = `class="im-editor" aria-label="${escapeText(placeholder)}" maxlength="300" placeholder="${escapeText(placeholder)}" spellcheck="false" autocomplete="off"`;
    const draft = room(side).attachments[side];
    const quote = room(side).reply[side];
    return `<form class="im-compose" data-side="${side}" autocomplete="off">
      ${quote ? `<div class="im-quote"><span>${escapeText(display(quote,side))}</span>${button("unquote","",X,undefined,`aria-label="${w.cancel}"`)}</div>` : ""}
      ${cli ? `<code>${escapeText(prompt())}</code>` : mediaTools(side,lang(side),draft,s.recent[side])}
      ${cli ? `<input ${attrs} value="${escapeText(room(side).drafts[side])}">` :
        `<textarea rows="1" ${attrs}>${escapeText(room(side).drafts[side])}</textarea>`}
      <button type="submit" aria-label="${escapeText(w.send)}" ${room(side).drafts[side].trim() || draft ? "" : "disabled"}>
        ${side==="phone" ? w.send : icon(ArrowUp)}</button>
    </form>`;
  }
  function display(item, side) {
    const w=words(side);
    if (item.expired) return w.expired;
    if (item.secret && item.from!==side && !item.until) return w.reveal;
    return item.attachment ? mediaLabel(item.attachment,lang(side)) : item.text;
  }
  function options(side, item) {
    const w=words(side);
    const labels=JOBSIM_PROFILE_LABELS[lang(side)];
    const saved=s.saved?.has(item);
    return `<div class="im-options" role="menu">
      ${button("reply",w.reply,Reply)}${button("pin",room(side).pin[side]===item ? w.unpin : w.pin,Pin)}
      ${side==="phone" ? button("bookmark",saved ? labels.removeFavorite : labels.favorite,Star,saved) : ""}
      ${button("dismiss","",X,undefined,`aria-label="${w.close}"`)}</div>`;
  }
  function history(side) {
    const w=words(side);
    let date="";
    return s.list.map((item,i) => {
      if (item.room!==roomId(side) || (side==="phone" && i < room(side).clearedThrough)) return "";
      const own = item.from===side;
      if (item.pending && !own) return "";
      const day = new Date(item.created).toLocaleDateString(lang(side),{dateStyle:"medium"});
      const dateLabel=date===day ? "" : `<span class="im-day">${day}</span>`;
      date=day;
      const locked = item.secret && !item.expired && !item.until && !own;
      const timer = item.until ? `<strong data-until="${item.until}">${remaining(item.until)}s</strong>` : "";
      const quote = item.quote && !locked ? `<blockquote>${escapeText(display(item.quote,side))}</blockquote>` : "";
      const attachment = item.attachment && !locked ? mediaBubble(item.attachment,lang(side)) : "";
      const text = locked ? button("reveal", s.offline ? w.waiting : w.reveal, null, undefined,
        `data-index="${i}" ${s.offline ? "disabled" : ""}`) : escapeText(item.expired ? w.expired : item.text);
      const tick = own && !item.pending ? icon(item.read ? CheckCheck : Check) : "";
      const receipt = tick && side==="desk" ? ` data-receipt="${item.read ? "read" : "delivered"}"` : "";
      const meta = `<small class="im-time"${receipt}>${item.pending ? w.pending : item.time}${tick}</small>`;
      const menu = !item.secret && !item.pending ? `data-message="${i}" tabindex="0" aria-haspopup="menu"` : "";
      const actions=s.menu[side]===i ? options(side,item) : "";
      return `${dateLabel}<div data-message-key="${i}" class="im-bubble ${own ? "im-self" : ""}">
        ${side==="phone" ? avatar(own ? "Lin" : "Alex") : ""}
        <div class="im-body" ${menu}>${quote}${attachment}<span>${text}</span>${timer}${meta}${actions}</div></div>`;
    }).join("");
  }
  function last(side,id) {
    const item = s.list.findLast((item,i) => item.room===id && (!item.pending || item.from===side) &&
      !(side==="phone" && i < s.rooms[id].clearedThrough));
    return item ? display(item,side) : "";
  }
  function chat(side) {
    const w=words(side);
    const pin=room(side).pin[side];
    const pinned=pin ? `<div class="im-pin">${icon(Pin)}<span>${w.pinned} · ${escapeText(display(pin,side))}</span>
      ${button("unpin","",X,undefined,`aria-label="${w.unpin}"`)}</div>` : "";
    const content = history(side) || (side==="phone" ? "" : `<div class="im-empty">${icon(MessageCircle)}${escapeText(w.empty)}</div>`);
    return `${pinned}<div class="im-timeline">
      <div class="im-feed" data-timeline="${side}" aria-label="${w.history}" tabindex="0"><div class="im-history">${content}</div></div>
      <button class="im-latest" hidden type="button" aria-live="polite" aria-label="${w.latest}">${icon(ArrowDown)}<span></span></button>
      </div>${compose(side)}`;
  }

  function conversationRow(side,id,contacts=false,selected=false) {
    const count=(side==="desk" ? desk : phone).hidden ? 0 : s.rooms[id].unread[side];
    const action=id==="group" ? "group-chat" : side==="phone" ? "chat" : "messages";
    return `<button type="button" class="im-row" data-action="${action}" data-room="${id}" ${side==="desk" ? `aria-pressed="${selected}"` : ""}>
      ${roomIcon(side,id)}<span>${escapeText(roomName(side,id))}<small>${contacts ? "@alex" : escapeText(last(side,id))}</small></span>
      ${count ? `<b class="demo-count">${count}</b>` : ""}</button>`;
  }
  function directory() {
    const w=words("phone");
    const labels=JOBSIM_PROFILE_LABELS[lang("phone")];
    const contacts=s.mobile==="contacts", groups=s.mobile==="groups", count=s.unread.phone;
    const filters=contacts ? button("groups",labels.groupChats,Users) : groups ? "" :
      `<div class="im-segments">${["all","unread","group"].map(id=>
        button(id,w[id]+(id==="unread" && count ? " "+count : ""),null,s.category===id)).join("")}</div>`;
    const group=s.rooms.group.hidden || contacts ? "" : `<div class="im-group-row">
      ${conversationRow("phone","group")}
      ${button("delete-group","",Trash2,undefined,`aria-label="${escapeText(labels.deleteAction)}"`)}
    </div>`;
    return `<div class="im-directory">
      <label>${icon(Search)}<input type="search" aria-label="${w.search}" placeholder="${w.search}" value="${escapeText(s.search)}"></label>
      ${filters}
      ${groups ? "" : conversationRow("phone","direct",contacts)}
      ${group}
      <small class="im-no-results" hidden>${w.noResults}</small></div>`;
  }

  function clearPhoneChat(thread) {
    clearTimeout(thread.readTimer);
    delete thread.readTimer;
    thread.drafts.phone="";
    thread.scroll.phone=null;
    delete thread.anchor.phone;
    thread.added.phone=0;
    delete thread.reply.phone;
    releaseMedia(thread.attachments.phone);
    delete thread.attachments.phone;
  }
  function removeGroup() {
    const thread=s.rooms.group;
    thread.hidden=true;
    thread.clearedThrough=s.list.length;
    thread.unread.phone=0;
    clearPhoneChat(thread);
    s.parked=s.parked.filter(id=>id!=="group");
    if (!s.parked.length) s.parkingOpen=false;
  }

  function callScreen() {
    const w=words("phone");
    const connected=s.call==="connected";
    return `<section class="im-incoming" role="region" aria-label="${escapeText(w.incomingDemo)}">
      <div>${avatar("Alex")}<strong>Alex</strong><span role="status">${escapeText(connected ? w.callLive : w.voiceInvite)}</span></div>
      <small>CallKit · PushKit<br>${escapeText(w.callScope)}</small>
      <footer>${connected ? button("call-end",w.hangUp,PhoneOff) :
        button("call-decline",w.decline,PhoneOff)+button("call-answer",w.pickUp,Phone)}</footer>
    </section>`;
  }

  function changeCall(state) {
    s.call=state;
    s.menu={};
    s.parkingOpen=false;
    render();
    const target=state==="ringing" ? "call-answer" : state==="connected" ? "call-end" : "call-demo";
    phone.querySelector(`[data-action="${target}"]`)?.focus({preventScroll:true});
  }

  function phoneScreen() {
    const w=words("phone");
    const status=`<div class="im-island"><time>${clock()}</time><b></b><span>${icon(s.offline ? WifiOff : Wifi)}${icon(BatteryFull)}</span></div>`;
    if (authPages.includes(s.mobile)) return status+authScreen(lang("phone"),s.mobile,s.completed.phone,"phone",s.appearance,s.identity);
    if (s.call) return status+callScreen();
    const inChat=s.mobile==="chat", details=s.mobile==="info", groups=s.mobile==="groups";
    const labels=JOBSIM_PROFILE_LABELS[lang("phone")];
    const name=escapeText(roomName("phone",s.selected.phone));
    const incoming=inChat && s.selected.phone==="direct";
    const head = `<header class="im-head">
      ${inChat || details || groups ? button("back","",ChevronLeft,undefined,`aria-label="${w.back}"`) : ""}
      <strong>${inChat ? `${name}<small>${s.offline ? w.offline : w.online}</small>` : groups ? labels.groupChats : w[s.mobile]}</strong>
      ${incoming ? button("call-demo","",PhoneIncoming,undefined,
        `aria-label="${escapeText(w.incomingDemo)}" title="${escapeText(w.incomingDemo)}" ${s.offline ? "disabled" : ""}`) : ""}
      ${inChat ? button("info","",Settings,undefined,`aria-label="${w.settings}"`) : ""}</header>`;
    if (inChat) {
      const submitting=room("phone").readTimer ? ' data-read="submitting"' : "";
      return status+`<div class="im-chat-sheet"${submitting}>`+head+chat("phone")+'</div>';
    }
    if (details) {
      const receipts=`<label class="im-receipts">${w.readSharing}<input type="checkbox" data-share ${room("phone").share ? "checked" : ""}></label>`;
      if (s.selected.phone==="group") return status+groupDetails(s.groupInfo,labels,avatar,receipts,w.local);
      return status+head+`<div class="im-profile">${roomIcon("phone","direct")}<b>${name}</b>@alex</div>`+receipts;
    }
    const personal=s.mobile==="profile";
    if (personal) {
      s.profile.theme=s.appearance.theme;
      s.profile.language=lang("phone");
      s.profile.font=s.appearance.font;
      s.profile.identity=s.identity;
      s.profile.saved=Array.from(s.saved ?? [],item=>display(item,"phone")).reverse();
    }
    const content=personal ? profileScreen(lang("phone"),s.profile) : head+`<div class="im-list">${directory()}</div>`;
    const menu=s.readMenu ? `<div class="im-read-menu">${button("read-all",labels.messageTabDismissAll,CheckCheck)}</div>` : "";
    const confirmation=s.deleteGroup ? `<div class="im-park-mask">
      <div class="im-delete-chat" role="alertdialog" aria-label="${escapeText(labels.deleteAction)}">
        <b>${escapeText(roomName("phone","group"))}</b><p>${escapeText(labels.conversationListDeleteHelp)}</p>
        ${button("cancel-delete",labels.cancel)}${button("confirm-delete",labels.deleteAction)}
      </div></div>` : "";
    return `${status}${content}${menu}<div class="im-tabs">
      ${button("contacts",w.contacts,ContactRound,s.mobile==="contacts")}
      <button type="button" data-action="messages" aria-pressed="${s.mobile==="messages"}" aria-expanded="${!!s.readMenu}">
        ${icon(MessageCircle)}${escapeText(w.messages)}${s.unread.phone ? `<b class="im-badge">${s.unread.phone}</b>` : ""}</button>
      ${profileTab(lang("phone"),personal,s.profile)}
    </div>${confirmation}`;
  }
  function selector(kind, title, variants, current) {
    return `<label>${title}<select data-pref="${kind}">${variants.map(([id,name]) =>
      `<option value="${id}" ${id===current ? "selected" : ""}>${name}</option>`).join("")}</select></label>`;
  }
  function equipment() {
    return `<div class="im-panel">
      <div class="im-call" data-usb="${s.devices.camera}">${avatar("Lin")}<b>Lin</b>
        <span>${s.offline ? w.offline : s.weak ? w.weak : w.online}</span></div>
      ${Object.keys(s.devices).map(k => selector(k,w[k],[[0,w.builtin],[1,"USB"]],s.devices[k])).join("")}
      ${button("weak",w.weak,WifiOff,s.weak)}
    </div>`;
  }
  function favorites() {
    const start=s.index*s.size, end=Math.min(160,start+s.size);
    return `<div class="im-panel">
      <div class="im-pages"><b>${w.level} 2</b>${selector("size",w.pageSize,[[50,50],[100,100],[150,150]],s.size)}</div>
      <div class="im-range">${button("prev","‹",null,undefined,`aria-label="−1" ${!start?"disabled":""}`)}
        ${start+1}–${end} / 160 ${button("next","›",null,undefined,`aria-label="+1" ${end===160?"disabled":""}`)}</div>
      <ol start="${start+1}">${Array.from({length:end-start},(_,i) =>
        `<li>${["Lin","Alex"][(start+i)%2]} · ${i%2 ? w.answer : w.greeting}</li>`).join("")}</ol></div>`;
  }
  function changeDemoDevice(kind) {
    const active=s.extraDevice==="active";
    s.extraDevice=kind==="approve" ? "active" : "revoked";
    // 未批准的设备不参与投递。授权设备变化后，按会话重新核对。
    if (active!==(s.extraDevice==="active")) s.keyReview=new Set(Object.keys(s.rooms));
  }
  function verifyDemoDevices(id) {
    s.keyReview.delete(id);
    if (!s.syncPage && s.list.some(item=>item.pending && item.room===id)) {
      s.syncPage=1;
      resumePages(s);
    }
  }
  function keyPanel() {
    const k=w.encryption;
    const code=id=>'<code dir="ltr">'+id+'</code>';
    const device=(name,id)=>'<div><strong>'+name+'</strong>'+code(id)+'</div>';
    const request=kind=>button("key-"+kind,(s.keyAction===kind ? w.submit+" · " : "")+k[kind],null,undefined,s.offline ? "disabled" : "");
    const peers=fingerprints;
    const extra=peers.extra;
    const members=roomId("desk")==="group" ? s.groupInfo.members : ["Lin","Alex"];
    const status=s.offline ? w.offline : s.missingKey ? k.missing : s.keyReview.has(roomId("desk")) ? k.changed : "";
    return `<section class="im-panel im-keys" aria-label="${k.title}">
      <p>${w.encryptionDemo}</p><p>${k.hint}</p>
      ${button("key-reload",w.reload)}<strong role="status">${status || s.notice}</strong>
      <h4>${k.yourDevices}</h4>
      ${device(k.local+" · "+k.active,peers.Alex)}
      ${device(k[s.extraDevice],extra)}
      <div class="im-key-actions">${s.extraDevice==="pending" ? request("approve") : ""}
        ${s.extraDevice==="revoked" ? "" : request("revoke")}</div>
      <h4>${k.members}</h4>
      ${members.filter(name=>!s.missingKey || name!=="Lin").map(name=>device(escapeText(name),peers[name])).join("")}
      ${s.extraDevice==="active" ? device("Alex",extra) : ""}
      ${s.missingKey ? "" : button("key-verify",k.verify,null,undefined,s.offline ? "disabled" : "")}
    </section>`;
  }

  function webScreen() {
    const web=s.channel==="web";
    const current=web ? s.page : "messages";
    const keys=web && current==="messages" && s.showKeys;
    const label = keys ? w.encryption.title : current==="messages" ? escapeText(roomName("desk",s.selected.desk)) : w[current];
    return `<div class="im-work">
      <div class="im-rail"><div class="im-brand">JobsIM</div>
        ${web ? "" : `<input type="search" class="im-filter" aria-label="${w.search}" placeholder="${w.search}" value="${escapeText(s.filter)}">`}
        ${(deskInGroup() ? ["direct","group"] : ["direct"]).map(id=>conversationRow("desk",id,false,current==="messages" && id===s.selected.desk)).join("")}
        ${web && phase!=="basic" ? button("devices",w.devices,Video,current==="devices")+
          button("favorites",w.favorites,Star,current==="favorites") : ""}
        <div class="im-owner">${avatar("Alex")} Alex
          ${button("account","",Settings,undefined,`aria-label="${w.settings}" title="${w.settings}"`)}
          ${button("auth-login","",LogOut,undefined,`aria-label="${w.logout}" title="${w.logout}"`)}
        </div>
      </div>
      <div class="im-pane"><div class="im-head"><strong>${label}</strong>
        <small>${s.offline ? w.offline : w.online}</small>
        ${web && current==="messages" ? button("key-panel","",keys ? X : Lock,!!keys,
          `title="${keys ? w.close : w.encryption.title}" aria-label="${keys ? w.close : w.encryption.title}"`) : ""}</div>
        ${keys ? keyPanel() : current==="devices" ? equipment() : current==="favorites" ? favorites() : chat("desk")}
      </div></div>`;
  }
  function prompt() {
    return peer("phone").toLowerCase()+(s.cli.chat ? "/chat" : "")+">";
  }
  function cliGuide() {
    return s.cli.chat ? w.command+" · /sync · /outbox · /error · /back" :
      w.command+" · help · chat · chat 42 · sync-status · send 42 …\nregister · recover · profile-contacts · password-change"+
      "\ndevices · approve-device KID · revoke-device KID · verify-devices 42";
  }
  const cliNumber=id=>id==="group" ? "43" : "42";
  function openCLIChat(id) {
    if (id==="group" && !deskInGroup()) return printLine({error:true,result:w.noResults});
    if (s.offline) {
      s.cli.error=w.offline;
      printLine({error:true,result:w.offline});
      return;
    }
    s.cli.picking=null;
    s.cli.chat=true;
    s.cli.room=id;
    if (id==="direct") s.directStarted=true;
    printLine({result:cliNumber(id)+"  "+roomName("desk",id)+"\n"+cliGuide()});
  }
  function cliPicker() {
    const labels=JOBSIM_PROFILE_LABELS[lang()];
    const rows=s.cli.picking.map((id,i)=>{
      const label=id==="direct" && !s.directStarted ? labels.newChat+"  @lin" :
        cliNumber(id)+"  "+roomName("desk",id);
      return button("choose-cli",(i+1)+"  "+label,null,undefined,`data-choice="${i}" data-chat="${id}"`);
    }).join("");
    return `<div class="im-cli-picker">${rows}${button("cancel-cli",labels.cancel)}</div>`;
  }
  // 单独收集模拟身份信息，私密输入不走命令行、回显或上下键历史。
  function cliAccount() {
    const labels=verificationLabels(lang());
    const panel=s.cli.account;
    const close=button("cancel-cli-account",labels.back);
    const title='<b>JobsIM · CLI · '+escapeText(s.cli.operation)+'</b>';
    let content;
    if (panel==="identify") {
      content='<form data-identify method="dialog" autocomplete="off"><label>'+labels.username+
        '<input name="username" required pattern="[a-zA-Z0-9_]{3,32}" maxlength="32"></label><button type="submit">'+w.recovery+'</button></form>';
    } else if (panel==="support") {
      content='<p>'+labels.chat+' · /?accountHelp=1</p>';
    } else if (panel==="account") {
      content='<p>add · replace · remove · verify</p>'+mailPanel(lang(),"profile",s.identity,"desk");
    } else {
      content=authScreen(lang(),panel,null,"cli",{},s.identity);
    }
    return '<div class="im-terminal im-cli-account">'+title+content+close+'</div>';
  }

  function terminal() {
    return `<div class="im-terminal"><b>JobsIM · CLI</b>
      <div class="im-command">${queries.map((cmd,i) => button("cmd",cmd,null,undefined,`data-cmd="${i}"`)).join("")}</div>
      <div class="im-output" tabindex="0" role="log">${s.logs.map(row => {
        const label=row.cmd ? `<b>${escapeText(row.prompt)} ${escapeText(row.cmd)}</b>` : "";
        const output=row.items ? row.items.map(item => peer(opposite(item.from))+" > "+display(item,"desk")).join("\n") : row.result;
        const kind=row.error ? "error" : row.items?.length ? "message" : "info";
        return `<p data-line="${kind}">${label}${label && output ? "\n" : ""}${escapeText(output || "")}</p>`;
      }).join("") || `<p data-line="info">${escapeText(cliGuide())}</p>`}</div>${s.cli.picking ? cliPicker() : ""}${compose("cli")}</div>`;
  }

  // 互动区可能在首屏之外，首次看到设备时才播放入场。
  const entry = new IntersectionObserver(entries => {
    for (const {target, isIntersecting} of entries) {
      if (!isIntersecting) continue;
      target.querySelector(".im-auth")?.classList.add("auth-enter");
      entry.unobserve(target);
    }
  }, {threshold:0.25});

  // 另一端收发时保留正在编辑的表单，模拟密码只在输入控件里存在。
  function renderDevice(screen, page, device, content) {
    const preserve=page==="identify" || authPages.includes(page) || page==="profile" || page==="account";
    const key=preserve ? [phase,page,device,s.identity.enabled,s.identity.captcha,s.identity.sms].join("/") : "";
    const locale=lang(device);
    const samePage=key && screen.dataset.screenKey===key && screen.childElementCount;
    if (samePage && screen.lang===locale) {
      const signal=screen.querySelector(".im-island span");
      if (signal) signal.innerHTML=icon(s.offline ? WifiOff : Wifi)+icon(BatteryFull);
      return;
    }
    const form=screen.querySelector("form[data-auth]");
    const from=form?.dataset.auth;
    screen.lang=locale;
    screen.innerHTML=content();
    if (samePage && form) restoreAuthInputs(form,screen);
    screen.dataset.screenKey=key;
    entry.unobserve(screen);
    if (page==="login" || page==="register") entry.observe(screen);
    const rail=screen.querySelector(".auth-rail");
    if (rail && from && (from==="register")!==(page==="register") && !matchMedia("(prefers-reduced-motion: reduce)").matches) {
      const distance=screen.querySelector("form[data-auth]").offsetWidth;
      rail.animate([{transform:`translateX(${from==="register" ? -distance : distance}px)`},
        {transform:"none"}],{duration:250,easing:"ease-out"});
    }
  }

  function showParking(open) {
    s.parkingOpen=open && s.parked.length>0;
    renderParking();
    phone.querySelector(s.parkingOpen ? ".im-park-open" : ".im-parked")?.focus({preventScroll:true});
  }
  function renderParking() {
    const w=words("phone");
    phone.querySelectorAll(".im-parked,.im-park-mask:has(.im-park-panel)").forEach(node=>node.remove());
    if (s.call || !s.parked.length || authPages.includes(s.mobile)) return;
    const {parkedChats,unparkChat}=JOBSIM_PROFILE_LABELS[lang("phone")];
    const count=s.parked.length;
    const hint=escapeText(parkedChats+" · "+(count===1 ? roomName("phone",s.parked[0]) : count));
    phone.insertAdjacentHTML("beforeend",button("resume","",MessageCircle,undefined,
      `class="im-parked" aria-label="${hint}" title="${hint}" aria-expanded="${!!s.parkingOpen}"`));
    const shortcut=phone.querySelector(".im-parked");
    if (count>1) shortcut.insertAdjacentHTML("beforeend",`<b class="im-badge">${count}</b>`);
    dockShortcut(shortcut,s.parkingPosition);
    if (!s.parkingOpen) return;
    const rows=s.parked.map(id=>`<div class="im-park-row">
        <button type="button" data-action="unpark" data-room="${id}" aria-label="${escapeText(unparkChat+" · "+roomName("phone",id))}">${escapeText(unparkChat)}</button>
        <button type="button" class="im-park-open" data-action="resume-item" data-room="${id}">${roomIcon("phone",id)}<span>${escapeText(roomName("phone",id))}</span></button>
      </div>`).join("");
    phone.insertAdjacentHTML("beforeend",`<div class="im-park-mask">
      ${button("close-parking","",null,undefined,`class="im-park-dismiss" aria-label="${escapeText(w.close)}"`)}
      <div class="im-park-panel" role="dialog" aria-label="${escapeText(parkedChats)}">
        <header><b>${escapeText(parkedChats)}</b>${button("close-parking","",X,undefined,`aria-label="${escapeText(w.close)}"`)}</header>
        ${rows}${button("clear-parking",clearParkingLabel(lang("phone")))}
      </div></div>`);
  }

  // 每个会话只提交一批已看见的消息。等待本页模拟确认期间不提示重试。
  function observePhoneReads(state,id) {
    const thread=state.rooms[id];
    const canShare=()=>thread.share && !state.offline && !state.syncPage && !state.missingKey && !state.keyReview.has(id);
    if (!canShare() || thread.readTimer) return;
    const batch=state.list.filter((item,i)=>i>=thread.clearedThrough && item.room===id &&
      item.from==="desk" && !item.read && !item.pending && !item.secret);
    if (!batch.length) return;
    thread.readTimer=setTimeout(()=>{
      delete thread.readTimer;
      if (canShare()) for (const item of batch) item.read=true;
      if (state===s) render();
    },500);
  }

  function render() {
    feeds.capture();
    if (s.jump) {
      room(s.jump).scroll[s.jump]=null;
      delete s.jump;
    }
    const focused = document.activeElement;
    const active = root.contains(focused) ? focused : null;
    const side = active?.closest("[data-end]")?.dataset.end;
    const previousInput=active?.matches(".im-editor") && active.form.dataset.side;
    const selection=previousInput && focused.matches("input,textarea") ? [focused.selectionStart,focused.selectionEnd] : null;
    for (const el of root.querySelectorAll("[data-phase]")) el.setAttribute("aria-pressed",String(el.dataset.phase===phase));
    const logLabels = discoverLabels(lang());
    get("#demo-guide").textContent = s.discover
      ? logLabels.logSearch + " · " + w.settings + " → " + logLabels.title + " · " + logLabels.idle
      : w[phase];
    get("#demo-local").textContent=w.local+" · "+w.encryptionDemo;
    stage.dataset.e2ee=s.missingKey ? "missing-key" : "simulation";
    stage.dataset.offline=String(s.offline);
    stage.dataset.sync=s.offline ? "offline" : s.syncPage ? "catching-up" : "ready";
    for (const thread of Object.values(s.rooms)) {
      for (const side of ["phone","desk"]) if (room(side)!==thread) thread.added[side]=0;
    }
    const plane=get(".demo-plane");
    plane.title=w.fly;
    plane.setAttribute("aria-label",plane.title);
    if (!s.call && s.mobile==="chat" && (!compact.matches || s.focus==="phone")) {
      if (room("phone").scroll.phone==null) {
        room("phone").unread.phone=0;
        observePhoneReads(s,roomId("phone"));
      }
    }
    s.unread.phone=s.rooms.direct.unread.phone+s.rooms.group.unread.phone;
    if (!s.discover && (!compact.matches || s.focus!=="phone") && (s.channel==="web" ? s.page==="messages" : s.channel==="cli" || !authPages.includes(s.desktop))) {
      if (room("desk").scroll.desk==null || s.channel==="cli") room("desk").unread.desk=0;
    }
    if (!compact.matches) {
      delete s.unread.web;
      delete s.unread.pc;
    }
    get(".demo-view").innerHTML=Object.entries(terminals).map(([id,picture])=>
      button(id,w[id],picture,s.focus===id)).join("");
    get(".demo-phone").hidden=s.focus!=="phone";
    get(".demo-phone").innerHTML=Object.entries(screens).map(([id,picture])=>
      button(id,w[id],picture,s.screen===id)).join("");
    phone.dataset.screen=s.screen;
    get(".demo-pc").hidden=s.focus!=="pc";
    get(".demo-pc").innerHTML=Object.entries(modes).map(([id,label])=>
      button(id,label,id==="cli" ? Terminal : null,s.pc===id)).join("");
    get(".demo-web").hidden=s.focus!=="web";
    get(".demo-web").innerHTML=button("web-chat",w.messages,MessageCircle,!s.discover)+
      button("discover",logLabels.title,Search,!!s.discover);
    for (const [id,number] of Object.entries(s.unread)) {
      if (number) get('[data-action="'+id+'"]').insertAdjacentHTML("beforeend",'<b class="demo-count">'+number+'</b>');
    }
    const mail=verificationLabels(lang());
    get(".demo-tools").innerHTML=(s.discover ? "" : button("mail-toggle",mail.admin+" · "+mail.verifyEmail,null,s.identity.enabled)+
      button("sms-toggle",mail.smsBind,null,s.identity.sms)+
      button("captcha-toggle",mail.registrationCaptcha,null,s.identity.captcha)+
      button("missing-key",w.simulateMissingKey,null,s.missingKey))+
      button("network",s.offline ? w.restore : w.disconnect,s.offline ? Wifi : WifiOff)+
      button("reset",w.reset,RotateCcw);
    phone.hidden=compact.matches && s.focus!=="phone";
    phone.dataset.themeChoice=s.appearance.theme ?? "";
    desk.hidden=compact.matches && s.focus==="phone";
    renderDevice(phone,s.mobile,"phone",phoneScreen);
    renderParking();
    desk.dataset.channel=s.channel;
    const deskPage=s.channel==="web" ? s.webAuth : s.channel==="cli" ? s.cli.account : s.desktop;
    if (s.discover) mountDiscover(desk,s.discover,lang(),s.offline,w);
    else renderDevice(desk,deskPage,s.channel,()=>{
      if (s.channel==="cli" && s.cli.account) return cliAccount();
      if (authPages.includes(deskPage)) return authScreen(lang(),deskPage,s.completed.desk,s.channel,{},s.identity);
      if (deskPage==="account") {
        return '<div class="im-account"><b>'+mail.myProfile+' · '+mail.profileContactSection+'</b>'+
          mailPanel(lang(),"profile",s.identity,"desk")+(s.channel==="web" ? button("key-panel",w.encryption.title,Lock) : "")+
          button("auth-change",mail.passwordChange)+button("close-account",w.back)+'</div>';
      }
      return s.channel==="cli" ? terminal() : webScreen();
    });
    syncCaptchas();
    filterConversations();
    for (const field of root.querySelectorAll("textarea.im-editor")) resizeEditor(field);
    feeds.attach(room);
    const output=desk.querySelector(".im-output");
    if (output) output.scrollTop=output.scrollHeight;
    const queued=s.list.filter(item=>item.pending).length;
    get(".demo-status").textContent=s.missingKey && !s.discover ? w.keyUnavailable :
      !s.discover && s.keyReview.has(roomId("desk")) ? w.encryption.changed : s.syncPage
      ? w.catchingUp+" "+s.syncPage+"/2"+(queued ? " · "+w.pending+" "+queued : "")
      : s.notice || (s.offline ? w.offline : "");
    if (active && !active.isConnected) {
      const area=side ? get(`[data-end="${side}"]`) : root;
      const query=previousInput ? `[data-side="${previousInput}"] .im-editor` :
        active.dataset.timeline ? "[data-timeline]" :
        active.dataset.pref ? `[data-pref="${active.dataset.pref}"]` :
        active.dataset.cmd ? `[data-cmd="${active.dataset.cmd}"]` : `[data-action="${active.dataset.action}"]`;
      const next=area.querySelector(query);
      next?.focus({preventScroll:true});
      if (selection && next) next.setSelectionRange(...selection);
    }
  }

  function delivered(item) {
    if (item.from==="phone" && item.room==="group" && !deskInGroup()) return;
    if (item.from==="phone" && s.channel==="cli" && item.room===roomId("desk")) printLine({items:[item]});
    if (item.room==="group" && item.from==="desk") s.rooms.group.hidden=false;
    const receiver=opposite(item.from), thread=s.rooms[item.room];
    thread.unread[receiver]++;
    if (thread===room(receiver) && thread.scroll[receiver]!=null) thread.added[receiver]++;
    const to=item.from==="desk" ? "phone" : s.channel==="web" ? "web" : "pc";
    s.notice=`${to==="pc" ? modes[s.pc] : w[to]} · ${w.arrived}`;
    if (to!=="phone" && compact.matches && s.focus!==to) {
      s.unread[to]=(s.unread[to] || 0)+1;
    }
    fly(item.from);
    if (to==="web") s.page="messages";
  }
  function send(side,text,attachment,id=roomId(side)) {
    const cli=side==="desk" && s.channel==="cli";
    if (id==="direct") s.directStarted=true;
    const item={room:id,from:side,text,attachment,quote:cli ? null : room(side).reply[side],secret:phase==="advanced",pending:s.offline || !!s.syncPage,
      created:Date.now(),time:clock()};
    if (attachment) delete room(side).attachments[side];
    if (!cli) delete room(side).reply[side];
    s.jump=side;
    s.list.push(item);
    if (!item.pending) delivered(item);
    else s.notice=w.pending;
  }
  // A connection is only the first step. Finish the two local pages before releasing queued intents.
  let recovery;
  function resumePages(state) {
    clearTimeout(recovery);
    if (!state.syncPage || state.offline) return;
    recovery=setTimeout(()=>{
      if (s!==state || state.offline) return;
      if (state.syncPage===1) {
        state.syncPage=2;
        render();
        resumePages(state);
        return;
      }
      state.syncPage=0;
      for (const item of state.list) {
        if (state.missingKey || state.keyReview.has(item.room)) continue;
        if (!item.pending || (item.room==="group" && !deskInGroup())) continue;
        item.pending=false;
        delivered(item);
      }
      state.notice=w.caughtUp;
      render();
    },400);
  }
  function printLine(row) {
    s.logs.push(row);
    if (s.logs.length>24) s.logs.shift();
  }
  function command(raw,shortcut=false) {
    const cli=s.cli;
    if (cli.picking && !shortcut) {
      if (raw==="/back") cli.picking=null;
      else if (/^[12]$/.test(raw) && cli.picking[Number(raw)-1]) openCLIChat(cli.picking[Number(raw)-1]);
      else printLine({error:true,result:cli.picking.map((_,i)=>i+1).join(" / ")+" · /back"});
      return;
    }
    const log={prompt:prompt(),cmd:raw};
    const text=/^send 42 (.+)$/u.exec(raw)?.[1]?.trim();
    const selected=cli.room ?? "direct";
    const query=cli.chat && ["/sync","/outbox"].includes(raw) ? (raw==="/sync" ? "sync "+cliNumber(selected) : "outbox") : raw;
    let recall=raw;
    if (!cli.chat && /^(devices|approve-device|revoke-device|verify-devices)( |$)/.test(raw)) {
      const [operation,target,proof,...rest]=raw.split(/\s+/);
      const id=target==="42" ? "direct" : target==="43" && deskInGroup() ? "group" : null;
      const key=w.encryption;
      if (s.offline) log.error=log.result=w.offline;
      else if (raw==="devices") log.result=fingerprints.Alex+" active (local)\n"+fingerprints.extra+" "+s.extraDevice;
      else if (operation==="verify-devices" && id && !rest.length) {
        const digest="DEMO-"+target+"-"+(s.extraDevice==="active" ? "2" : "1");
        const roster=(id==="group" ? s.groupInfo.members : ["Lin","Alex"]).map(name=>name+"="+fingerprints[name]);
        if (s.extraDevice==="active") roster.push("Alex="+fingerprints.extra);
        if (s.missingKey) log.error=log.result=key.missing;
        else if (proof!==digest) log.result=key.hint+"\n"+roster.join("\n")+"\nverify-devices "+target+" "+digest;
        else {
          verifyDemoDevices(id);
          log.result=w.saved;
        }
      } else if (target===fingerprints.extra && !proof && (operation==="approve-device" && s.extraDevice==="pending" ||
        operation==="revoke-device" && s.extraDevice!=="revoked")) {
        changeDemoDevice(operation.split("-")[0]);
        log.result=key[s.extraDevice];
      } else log.error=log.result=key.failure;
    } else if (raw==="help" || raw==="/help") log.result=cliGuide()+"\n"+queries.join(" · ");
    else if (!cli.chat && ["register","recover","profile-contacts","password-change"].includes(raw)) {
      cli.operation=raw;
      cli.account={register:"register",recover:s.identity.enabled ? "identify" : "support",
        "profile-contacts":"account","password-change":"change"}[raw];
    }
    else if (raw==="sync-status" && !cli.chat) log.result=JSON.stringify({catchingUp:!!s.syncPage,qualifiedAck:false});
    else if (raw==="chat" && !cli.chat) {
      if (s.offline) log.error=log.result=cli.error=w.offline;
      else cli.picking=!deskInGroup() ? ["direct"] : s.directStarted ? ["direct","group"] : ["group","direct"];
    } else if (/^chat (42|43)$/.test(raw) && !cli.chat) {
      openCLIChat(raw==="chat 43" ? "group" : "direct");
      log.cmd="";
    } else if (raw==="/back" && cli.chat) {
      cli.chat=false;
      cli.room="direct";
      log.result=cliGuide();
    } else if (raw==="/error") {
      log.result=cli.error || cliGuide();
      log.error=!!cli.error;
    } else if (query==="conversations") log.result=(s.directStarted ? "42  Lin\n" : "")+(deskInGroup() ? "43  "+roomName("desk","group") : "");
    else if (/^(history|sync) (42|43)$/.test(query)) {
      if (s.offline) log.error=log.result=cli.error=w.offline;
      else if (s.syncPage) log.result=w.catchingUp;
      else if (query.endsWith("43") && !deskInGroup()) log.error=log.result=cli.error=w.noResults;
      else log.items=s.list.filter(m=>cliNumber(m.room)===query.slice(-2) && !m.pending);
    } else if (query==="outbox") log.items=s.list.filter(m=>m.room===selected && m.pending && m.from==="desk");
    else if (text || (cli.chat && (!raw.startsWith("/") || raw.startsWith("//") || /^\/say .+/u.test(raw)))) {
      if (s.missingKey || s.keyReview.has(text ? "direct" : selected)) return false;
      send("desk",text || raw.replace(/^\/say |^\/(?=\/)/u,""),null,text ? "direct" : selected);
      // Do not retain a second copy of the body in the command log or input history.
      recall=text ? "send 42 " : "";
      log.cmd=text ? "send 42 …" : "";
      if (s.offline || s.syncPage) {
        log.error=true;
        log.result=w.pending+" · /error";
        cli.error=w.offline+" · "+w.pending;
      }
    } else {
      recall="";
      log.cmd="";
      log.error=true;
      log.result=lang()==="zh-CN" ? "命令无法识别，请输入 help 查看菜单" :
        lang()==="zh-TW" ? "無法辨識指令，請輸入 help 查看選單" : w.command+" · help";
      cli.error=log.result;
    }
    if (log.cmd || log.result || log.items) printLine(log);
    if (recall && cli.history.at(-1)!==recall) {
      cli.history.push(recall);
      if (cli.history.length>50) cli.history.shift();
    }
    cli.index=cli.history.length;
    cli.staged="";
  }
  function recallCommand(field,direction) {
    const cli=s.cli;
    if (cli.index===cli.history.length) cli.staged=field.value;
    cli.index=Math.max(0,Math.min(cli.history.length,cli.index+direction));
    field.value=room("cli").drafts.cli=cli.history[cli.index] ?? cli.staged;
    field.setSelectionRange(field.value.length,field.value.length);
    field.form.querySelector("button[type=submit]").disabled=!field.value.trim();
  }

  function choose(next) {
    s.parkingOpen=s.readMenu=s.deleteGroup=false;
    phase=next;
    if (!sessions.has(phase)) sessions.set(phase,session(phase));
    s=sessions.get(phase);
    resumePages(s);
    render();
    fly(s.focus==="phone" ? "phone" : "desk",false);
  }
  function filterConversations() {
    for (const row of root.querySelectorAll(".im-row[data-room]")) {
      const side=row.closest("[data-end]").dataset.end;
      const id=row.dataset.room;
      const query=side==="phone" ? s.search : s.filter;
      const match=("@"+roomName(side,id)+" "+last(side,id)).toLowerCase().includes(query.trim().toLowerCase());
      const filtered=side==="phone" && s.mobile==="messages" &&
        ((s.category==="group" && id!=="group") || (s.category==="unread" && !s.rooms[id].unread.phone));
      row.hidden=filtered || !match;
      if (row.parentElement.classList.contains("im-group-row")) row.parentElement.hidden=row.hidden;
    }
    const empty=phone.querySelector(".im-no-results");
    if (empty) empty.hidden=!!phone.querySelector(".im-directory .im-row:not([hidden])");
  }
  function openMenu(el) {
    if (!el?.isConnected) return;
    const side=el.closest("[data-end]").dataset.end;
    get(".im-options")?.remove();
    s.menu={[side]:Number(el.dataset.message)};
    el.insertAdjacentHTML("beforeend",options(side,s.list[s.menu[side]]));
    get(".im-options button")?.focus({preventScroll:true});
  }
  let hold;
  root.addEventListener("contextmenu",event=>{
    const el=event.target.closest("[data-message]");
    if (!el || event.target.closest("a,audio,video,button")) return;
    event.preventDefault();
    clearTimeout(hold);
    openMenu(el);
  });
  root.addEventListener("pointerdown",event=>{
    const el=event.target.closest("[data-message]");
    if (!el || event.button!==0 || event.target.closest("a,audio,video,button")) return;
    hold=setTimeout(()=>openMenu(el),550);
  });
  for (const name of ["pointerup","pointermove","pointercancel","pointerleave"]) {
    root.addEventListener(name,()=>clearTimeout(hold));
  }
  root.addEventListener("keydown",event => {
    if (!event.isComposing && event.target.matches('[data-side="cli"] .im-editor') &&
        (event.key==="ArrowUp" || event.key==="ArrowDown")) {
      event.preventDefault();
      return recallCommand(event.target,event.key==="ArrowUp" ? -1 : 1);
    }
    if (event.key==="Escape" && s.call && phone.contains(event.target)) {
      event.preventDefault();
      return changeCall(null);
    }
    if (event.key==="Escape" && s.cli.picking && desk.contains(event.target)) {
      event.preventDefault();
      s.cli.picking=null;
      return render();
    }
    if (event.key==="Escape" && (s.readMenu || s.deleteGroup)) {
      event.preventDefault();
      s.readMenu=s.deleteGroup=false;
      return render();
    }
    if (event.key==="Escape" && s.parkingOpen) {
      event.preventDefault();
      return showParking(false);
    }
    if (event.key==="Escape" && event.target.closest(".auth-settings")) {
      event.preventDefault();
      return authAction(phone.querySelector('[data-auth-action="back"]'));
    }
    if (event.key==="Escape" && get(".im-options")) {
      s.menu={};
      return render();
    }
    if (event.key!=="Enter") return;
    if (event.isComposing) {
      if (event.target.matches(".im-editor")) event.preventDefault();
      return;
    }
    if (event.target.matches("[data-message]")) {
      event.preventDefault();
      return openMenu(event.target);
    }
    if (!event.target.matches("textarea.im-editor")) return;
    const mac=event.target.form.dataset.side==="desk" && s.channel==="macos";
    if (mac ? event.metaKey : !event.shiftKey) {
      event.preventDefault();
      event.target.form.requestSubmit();
    }
  });
  root.addEventListener("input",event => {
    if (event.target.closest(".personal-search")) {
      const rows=phone.querySelectorAll(".im-saved-row");
      for (const row of rows) row.hidden=!row.textContent.toLowerCase().includes(event.target.value.toLowerCase());
      phone.querySelector(".personal-empty").hidden=Array.from(rows).some(row=>!row.hidden);
      return;
    }
    if (event.target.matches(".im-filter,.im-directory input")) {
      s[event.target.matches(".im-filter") ? "filter" : "search"]=event.target.value;
      return filterConversations();
    }
    if (!event.target.matches(".im-editor")) return;
    const form=event.target.form, side=form.dataset.side;
    if (side==="cli") {
      s.cli.index=s.cli.history.length;
      s.cli.staged="";
    }
    room(side).drafts[side]=event.target.value;
    form.querySelector("button[type=submit]").disabled=!event.target.value.trim() && !room(side).attachments[side];
    resizeEditor(event.target);
  });
  root.addEventListener("submit",event => {
    event.preventDefault();
    const form=event.target;
    if (form.hasAttribute("data-identify")) {
      const username=form.elements.username.value.trim();
      s.identity.recovery.desk=username;
      s.cli.account=s.identity.enabled && s.identity.contacts.get(username)?.verified ? "forgot" : "support";
      return render();
    }
    if (form.dataset.auth) {
      const result=submitAuth(form,form.closest(".im-auth").lang,s.identity);
      if (!result) return;
      const side=form.closest("[data-end]").dataset.end;
      if (side==="desk" && s.channel==="cli") {
        s.cli.account=result==="prompt" ? result : null;
        printLine({result:s.cli.operation+" · "+verificationLabels(lang()).done});
        return render();
      }
      s.completed[side]=result==="login" ? form.dataset.auth : null;
      if (side==="phone") s.mobile=result==="chat" ? "messages" : result;
      else if (s.channel==="web") s.webAuth=result==="chat" ? null : result;
      else s.desktop=result;
      render();
      return;
    }
    const side=form.dataset.side;
    if (!side) return;
    const text=editor(side).value.trim();
    if (!text && !room(side).attachments[side]) return;
    // 密钥不全时保留输入和附件。CLI 的只读命令仍可执行。
    if (side==="cli") {
      if (command(text)===false) return;
    } else {
      if (s.missingKey || s.keyReview.has(roomId(side))) {
        if (!s.missingKey) get(".demo-status").textContent=w.encryption.changed;
        return;
      }
      send(side,text,room(side).attachments[side]);
    }
    room(side).drafts[side]="";
    render();
    editor(side)?.focus({preventScroll:true});
  });
  root.addEventListener("change",event => {
    if (event.target.dataset.authPref) {
      changeAuthPreference(event.target,s.appearance,s.completed.phone,s.identity);
      syncCaptchas();
      return;
    }
    if (event.target.hasAttribute("data-media-input")) return media.mediaChange(event.target,lang(event.target.closest("[data-end]")?.dataset.end));
    if (event.target.hasAttribute("data-share")) {
      room("phone").share=event.target.checked;
      return;
    }
    const key=event.target.dataset.pref;
    if (!key) return;
    const value=Number(event.target.value);
    if (key==="size") { s.size=value; s.index=0; }
    else s.devices[key]=value;
    render();
  });

  function switchView(action) {
    if (action!=="web") delete s.discover;
    if (Object.hasOwn(modes,action)) s.pc=action;
    s.focus=Object.hasOwn(modes,action) ? "pc" : action;
    if (s.focus==="phone") return;
    const target=s.focus==="web" ? "web" : s.pc;
    if (s.channel!==target) s.filter="";
    if (s.unread.pc || s.unread.web) s.page="messages";
    s.channel=target;
    delete s.unread.pc;
    delete s.unread.web;
  }
  function reset() {
    clearTimeout(timer);
    clearTimeout(recovery);
    for (const state of sessions.values()) {
      releaseProfile(state.profile);
      for (const thread of Object.values(state.rooms)) {
        clearTimeout(thread.readTimer);
        for (const attachment of Object.values(thread.attachments)) releaseMedia(attachment);
      }
      for (const item of state.list) releaseMedia(item.attachment);
    }
    sessions.clear();
    phone.replaceChildren();
    desk.replaceChildren();
    choose(phase);
  }
  root.addEventListener("click",event => {
    const control=event.target.closest("button");
    if (!control || control.type==="submit") return;
    if (control.dataset.mediaAction) return media.mediaAction(control,lang(control.closest("[data-end]")?.dataset.end));
    if (control.dataset.authAction) return authAction(control,s.appearance);
    if (control.dataset.profileAction) return profileAction(control,lang("phone"),s.profile);
    const {action,phase:next,index}=control.dataset;
    if (next) return choose(next);
    if (!action) return;
    // 只改当前设备的可用区域，保留已输入内容、未发送附件和正在阅读的会话。
    if (Object.hasOwn(screens,action)) {
      feeds.capture();
      phone.dataset.screen=s.screen=action;
      for (const item of root.querySelectorAll(".demo-phone button")) {
        item.setAttribute("aria-pressed",String(item===control));
      }
      for (const field of root.querySelectorAll("textarea.im-editor")) resizeEditor(field);
      feeds.attach(room);
      return;
    }
    s.readMenu=s.deleteGroup=false;
    if (action==="call-demo" && !s.offline && s.mobile==="chat" && s.selected.phone==="direct") return changeCall("ringing");
    if (action==="call-answer" && s.call==="ringing") return changeCall("connected");
    if (action==="call-end" || action==="call-decline") return changeCall(null);
    if (action==="read-all") {
      for (const thread of Object.values(s.rooms)) thread.unread.phone=0;
      return render();
    }
    if (action==="delete-group" || action==="cancel-delete" || action==="confirm-delete") {
      s.deleteGroup=action==="delete-group";
      if (action==="confirm-delete") removeGroup();
      render();
      phone.querySelector('[data-action="cancel-delete"]')?.focus({preventScroll:true});
      return;
    }
    if (action==="resume" && s.parked.length>1) return showParking(true);
    if (action==="close-parking") return showParking(false);
    if (action==="clear-parking" || action==="unpark") {
      if (action==="clear-parking" && s.parked.length) navigator.vibrate?.(25);
      s.parked=action==="clear-parking" ? [] : s.parked.filter(id=>id!==control.dataset.room);
      return showParking(false);
    }
    if (action==="fly") return fly(s.focus==="phone" ? "phone" : "desk");
    const side=control.closest("[data-end]")?.dataset.end;
    const switching=Object.hasOwn(terminals,action) || Object.hasOwn(modes,action);
    const selected=s.list[s.menu[side]];
    s.menu={};
    s.notice="";
    if (action==="key-panel" || action==="key-reload" || action==="key-verify" || action==="key-approve" || action==="key-revoke") {
      const kind=action.slice(4);
      if (kind==="panel") {
        s.showKeys=s.webAuth==="account" || !s.showKeys;
        s.webAuth=null;
        s.page="messages";
      } else if (kind==="verify" && !s.offline && !s.missingKey) {
        verifyDemoDevices(roomId("desk"));
        s.notice=w.saved;
      } else if (!s.offline && (kind==="approve" || kind==="revoke")) {
        if (s.keyAction!==kind) {
          s.keyAction=kind;
          return render();
        }
        changeDemoDevice(kind);
        s.notice=w.saved;
      }
      delete s.keyAction;
      render();
      if (kind==="panel") get('[data-action="key-panel"]')?.focus({preventScroll:true});
      return;
    }
    delete s.keyAction;
    if (side==="desk" || switching) s.showKeys=false;
    if (action==="bookmark" && selected && side==="phone") {
      s.saved ??= new Set();
      if (!s.saved.delete(selected)) s.saved.add(selected);
      const bubble=control.closest(".im-body");
      control.closest(".im-options").remove();
      bubble.focus({preventScroll:true});
      return;
    }
    if (action==="cancel-cli-account") {
      s.cli.account=null;
      render();
      return editor("cli")?.focus({preventScroll:true});
    }
    if (action==="favorites" && openFavorites) return openFavorites();
    if (action==="discover" || action==="web-chat") {
      if (action==="discover") s.discover ??= {};
      else delete s.discover;
      render();
      return;
    }
    if (action==="sms-toggle" || action==="captcha-toggle") {
      const key=action==="sms-toggle" ? "sms" : "captcha";
      s.identity[key]=!s.identity[key];
      render();
      get('[data-action="'+action+'"]').focus({preventScroll:true});
      return;
    }
    if (action==="mail-toggle") {
      if (["forgot","identify"].includes(s.cli.account)) s.cli.account="support";
      s.identity.enabled=!s.identity.enabled;
      for (const panel of root.querySelectorAll("[data-mail]")) {
        clearProof(panel);
        if (panel.dataset.mail==="profile") panel.closest("[data-end]").dataset.screenKey="";
      }
      for (const key of ["mobile","desktop","webAuth"]) {
        if (s[key]==="forgot") s[key]="support";
      }
      render();
      get('[data-action="mail-toggle"]').focus({preventScroll:true});
      return;
    }
    if (action==="account" || action==="close-account") {
      if (s.channel==="web") s.webAuth=action==="account" ? "account" : null;
      else s.desktop=action==="account" ? "account" : "chat";
      return render();
    }
    if (switching) {
      s.parkingOpen=false;
      switchView(action);
      fly(s.focus==="phone" ? "phone" : "desk",false);
    } else if (action.startsWith("auth-")) {
      let page=action.slice(5);
      if (page==="forgot") {
        const user=control.form.elements.username.value.trim();
        s.identity.recovery[side]=user;
        if (!s.identity.enabled || !s.identity.contacts.get(user)?.verified) page="support";
      }
      if (!authPages.includes(page)) return;
      if (side==="desk" && s.channel==="cli") { s.cli.account=page==="login"?null:page;return render(); }
      s.completed[side]=page==="login" && ["prompt","link"].includes(control.form?.dataset.auth) ? "register" : null;
      if (side==="phone") {
        if (s.mobile==="profile" && page==="login") {
          s.parked=[];
          s.parkingOpen=false;
          s.selected.phone="direct";
          delete s.parkingPosition;
          s.groupInfo=initialGroup();
          for (const thread of Object.values(s.rooms)) {
            clearPhoneChat(thread);
            delete thread.pin.phone;
          }
          s.saved?.clear();
          releaseProfile(s.profile);
          s.profile={};
        }
        s.mobile=page;
        s.search="";
        s.category="all";
      } else {
        if (s.channel==="web") s.webAuth=page;
        else s.desktop=page;
        s.filter="";
      }
    } else if (action==="missing-key") {
      s.missingKey=!s.missingKey;
      if (!s.missingKey && !s.offline && !s.syncPage && s.list.some(item=>item.pending)) {
        s.syncPage=1;
        resumePages(s);
      }
    } else if (action==="network") {
      s.offline=!s.offline;
      if (s.offline) s.call=null;
      s.syncPage=s.offline ? 0 : 1;
      resumePages(s);
      if (!s.notice) fly(s.focus==="phone" ? "phone" : "desk",false);
    } else if (action==="reset") return reset();
    else if (action==="cmd") command(queries[control.dataset.cmd],true);
    else if (action==="choose-cli") openCLIChat(s.cli.picking[Number(control.dataset.choice)]);
    else if (action==="cancel-cli") s.cli.picking=null;
    else if (action==="reveal") {
      const item=s.list[index];
      if (!item || s.offline || item.until || item.expired) return;
      item.until=Date.now()+5000;
      schedule();
    } else if (action==="weak") s.weak=!s.weak;
    else if (action==="prev" || action==="next") s.index+=action==="next" ? 1 : -1;
    else if (action==="reply") room(side).reply[side]=selected;
    else if (action==="unquote") delete room(side).reply[side];
    else if (action==="pin" || action==="unpin") room(side).pin[side]=room(side).pin[side]===selected ? null : selected;
    else if (action==="dismiss") s.menu={};
    else if (["all","unread","group"].includes(action)) s.category=action;
    else if (side==="phone") {
      if (action==="resume" || action==="resume-item" || control.dataset.room) {
        const id=control.dataset.room ?? s.parked[0];
        if (!s.rooms[id]) return;
        s.chatOrigin=action.startsWith("resume") ? "messages" : s.mobile;
        s.parked=s.parked.filter(entry=>entry!==id);
        s.parkingOpen=false;
        s.selected.phone=id;
        s.mobile="chat";
      } else {
        if (action==="back") {
          s.mobile=s.mobile==="info" ? "chat" : s.mobile==="groups" ? "contacts" : s.chatOrigin ?? "messages";
        } else {
          if (action==="info") s.groupInfo={admins:s.groupInfo.admins,members:s.groupInfo.members};
          s.mobile=action;
        }
      }
      s.search="";
    } else if (control.dataset.room) {
      s.selected.desk=control.dataset.room;
      s.page="messages";
    } else if (s.channel==="web") s.page=action;
    render();
    if (switching && !compact.matches) {
      const target=s.focus==="phone" ? phone : desk;
      target.querySelector(".im-editor,.im-panel select,form[data-auth] [type=submit]")?.focus({preventScroll:true});
    }
    if (action==="reply") editor(side)?.focus({preventScroll:true});
    if (side==="phone" && (action==="back" || control.dataset.room || action==="resume")) phone.querySelector("button")?.focus({preventScroll:true});
  });

  function resizeEditor(field) {
    if (field.tagName!=="TEXTAREA" || !field.clientWidth) return;
    field.style.height="auto";
    if (field.value) field.style.height=Math.min(74,field.scrollHeight)+"px";
  }

  // 切换分期或页面进入后台不会延长预览时间。
  let timer;
  const remaining=until => Math.max(0,Math.ceil((until-Date.now())/1000));
  function schedule() {
    clearTimeout(timer);
    let active=false, changed=false;
    for (const state of sessions.values()) {
      for (const item of state.list) {
        if (!item.until) continue;
        if (Date.now()>=item.until) {
          delete item.until;
          releaseMedia(item.attachment);
          delete item.attachment;
          delete item.text;
          item.expired=true;
          changed ||= state===s;
        } else active=true;
      }
    }
    if (changed) render();
    for (const el of root.querySelectorAll("[data-until]")) el.textContent=remaining(+el.dataset.until)+"s";
    if (active) timer=setTimeout(schedule,200);
  }
  for (const link of document.querySelectorAll("[data-try]")) {
    link.addEventListener("click",()=>choose(link.dataset.try));
  }
  new MutationObserver(()=>{
    w=words();
    s.notice="";
    render();
  }).observe(document.documentElement,{attributes:true,attributeFilter:["lang"]});
  compact.addEventListener("change",render);
  document.addEventListener("visibilitychange",schedule);
  render();

  // 独立预览页按设备选择视图。沿用当前会话和草稿，官网仍由自身的分期与设备控件驱动。
  return function showDevice({ device, page, phoneOnly = false, login = false }) {
    if (device) switchView(device);
    if (device === "web") {
      if (page === "discover") s.discover ??= {};
      else delete s.discover;
      if (page === "messages" || page === "devices") s.page = page;
    }
    if (login) {
      s.mobile = s.desktop = "login";
      s.call = null;
      s.parkingOpen = false;
    }
    if (phoneOnly) switchView("phone");
    render();
  };
}
