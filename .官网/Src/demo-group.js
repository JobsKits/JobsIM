// Group details are local to this demo phase. No account, moderation or membership API is called.
import { Check, ChevronLeft, ChevronRight, Minus, Search, createElement } from "lucide";

const icon=name=>createElement(name).outerHTML;
const action=(key,label,attrs="")=>`<button type="button" data-group-action="${key}" ${attrs}>${label}</button>`;
export function initialGroup() {
  return {members:["Lin","Alex","Maya"],admins:new Set(["Maya"])};
}
const registered={Lin:"2026-01-06", Alex:"2026-02-17", Maya:"2026-03-25"};

export function groupDetails(state,words,avatar,receipts,local) {
  const {page,admins,member,members}=state;
  const title={admins:words.groupManageAdmins,remove:words.removeMember,profile:words.profileDetailsSection,report:"🚨 "+words.report}[page] ?? words.members;
  const back=page ? action("back",icon(ChevronLeft),`aria-label="${words.back}"`) :
    `<button type="button" data-action="back" aria-label="${words.back}">${icon(ChevronLeft)}</button>`;
  const done=page==="report" ? action("done",words.done) : "";
  const head=`<header class="im-head">${back}<strong>${title}</strong>${done}</header>`;
  const role=name=>name==="Lin" ? words.owner : admins.has(name) ? words.groupAdminBadge : "";
  const person=name=>action("profile",`<span>${avatar(name)}${role(name) ? `<small>${role(name)}</small>` : ""}</span>${name}`,`data-person="${name}"`);
  const report=action("report","🚨 "+words.report+icon(ChevronRight));
  let content;
  if (page==="remove") {
    content=members.slice(1).map(name=>action("select",avatar(name)+name,
      `data-person="${name}" aria-pressed="${state.removing===name}"`)).join("");
    if (state.removing) content+=action("confirm",words.removeMember+" · "+state.removing);
  } else if (page==="admins") {
    const row=name=>action("admin",avatar(name)+name+(admins.has(name) ? icon(Check) : ""),
      `data-person="${name}" aria-pressed="${admins.has(name)}"`);
    content=`<label>${icon(Search)}<input type="search" placeholder="${words.search}" aria-label="${words.search}"></label>
      ${members.slice(1).map(row).join("")}<p class="im-no-results" hidden>${words.empty}</p>`;
  } else if (page==="profile") {
    content=`<div class="im-member">${avatar(member)}<strong>${member}</strong></div>
      <div class="im-registration"><i aria-hidden="true"></i>${words.profileRegisteredAt}<time>${registered[member]}</time></div>
      ${member==="Lin" ? "" : report}`;
  } else if (page==="report") {
    content=`<p>${local}</p><textarea rows="5" maxlength="300" autocomplete="off"
      placeholder="${words.reportReason}" aria-label="${words.reportReason}"></textarea>`;
  } else {
    const stack=[...admins].map(avatar).join("");
    const manage=action("admins",words.groupManageAdmins+`<span class="im-avatar-stack">${stack}</span>`+icon(ChevronRight));
    const leave=action("leave",words.groupLeaveChat,`aria-expanded="${!!state.leave}"`);
    const remove=action("remove",`<span class="im-remove-disc">${icon(Minus)}</span>${words.removeMember}`,`aria-label="${words.removeMember}" title="${words.removeMember}"`);
    content=`<div class="im-roster">${members.map(person).join("")}${members.length>1 ? remove : ""}</div>
      ${members.length>1 ? manage : ""}${receipts}${report}${leave}${state.leave ? `<p>${words.groupOwnerLeaveHelp}</p>` : ""}`;
  }
  return `${head}<div class="im-group-info">${content}</div>`;
}

export function bindGroupDetails(phone,current,render,remove) {
  phone.addEventListener("pointerdown",event=>{
    const field=phone.querySelector(".im-group-info :is(input,textarea):focus");
    if (!field || field===event.target) return;
    if (event.target.closest('[data-group-action="done"]')) event.preventDefault();
    else field.blur();
  });
  phone.addEventListener("input",event=>{
    const input=event.target;
    if (!input.matches('.im-group-info [type="search"]')) return;
    const query=input.value.trim().toLowerCase();
    const rows=phone.querySelectorAll('[data-group-action="admin"]');
    for (const row of rows) row.hidden=!row.dataset.person.toLowerCase().includes(query);
    phone.querySelector(".im-group-info .im-no-results").hidden=[...rows].some(row=>!row.hidden);
  });
  phone.addEventListener("click",event=>{
    const button=event.target.closest("[data-group-action]");
    if (!button) return;
    const {groupAction:key,person}=button.dataset;
    const state=current().groupInfo;
    if (key==="done") return phone.querySelector(".im-group-info textarea")?.blur();
    if (key==="back") {
      state.page=state.page==="report" && state.member ? "profile" : "";
      if (!state.page) state.member=null;
    } else if (key==="select") state.removing=person;
    else if (key==="confirm") {
      remove(state.removing);
      state.page="";
    } else if (key==="admin") {
      if (!state.admins.delete(person)) state.admins.add(person);
      button.setAttribute("aria-pressed",String(state.admins.has(person)));
      button.querySelector("svg")?.remove();
      if (state.admins.has(person)) button.insertAdjacentHTML("beforeend",icon(Check));
      return;
    } else if (key==="leave") state.leave=!state.leave;
    else {
      if (key==="remove") state.removing=null;
      if (key==="profile") state.member=person;
      state.page=key;
    }
    render();
  });
}
