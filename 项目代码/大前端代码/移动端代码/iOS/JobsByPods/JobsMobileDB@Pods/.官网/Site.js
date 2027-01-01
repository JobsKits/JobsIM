/*! Three.js r180
The MIT License

Copyright © 2010-2025 three.js authors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
THE SOFTWARE.
*/
(()=>{var mn=i=>document.querySelector(i),Zs=mn("#theme");Zs.value=document.documentElement.dataset.mode;Zs.onchange=()=>{document.documentElement.dataset.mode=Zs.value;try{localStorage.setItem("jobs-component-theme",Zs.value)}catch{}};var Gh=mn("nav"),Wh=[...document.querySelectorAll("main>section")],Xh=[...Gh.querySelectorAll("a")],is=mn(".jump"),qh=[...document.querySelectorAll(".notes aside")].map(i=>[...i.querySelectorAll("a")].map(t=>({a:t,article:document.getElementById(t.hash.slice(1))})));function Js(){let i=mn("header").offsetHeight+105;for(let n of qh){let s=n.filter(({article:r})=>r.getBoundingClientRect().top<=i).at(-1)||n[0];for(let r of n)r===s&&!r.a.hasAttribute("aria-current")?r.a.setAttribute("aria-current","location"):r!==s&&r.a.removeAttribute("aria-current")}let t=document.documentElement.scrollHeight-innerHeight;is.hidden=t<=1,is.firstElementChild.disabled=scrollY<=1,is.lastElementChild.disabled=scrollY>=t-1;let e=Wh.filter(n=>n.getBoundingClientRect().top<=mn("header").offsetHeight+4).at(-1);Xh.forEach(n=>n.classList.toggle("current",!!e&&n.hash==="#"+e.id))}is.firstElementChild.onclick=()=>scrollTo(0,0);is.lastElementChild.onclick=()=>scrollTo(0,document.documentElement.scrollHeight);addEventListener("scroll",Js,{passive:!0});new ResizeObserver(()=>{document.documentElement.style.setProperty("--bar",mn("header").offsetHeight+"px"),Js()}).observe(mn("header"));new ResizeObserver(Js).observe(document.body);Js();document.querySelectorAll(".copy").forEach(i=>{i.onclick=async()=>{let t=i.closest(".code").querySelector("code");try{await navigator.clipboard.writeText(t.textContent),i.textContent="\u5DF2\u590D\u5236"}catch{let e=document.createElement("textarea");e.value=t.textContent,e.style.cssText="position:fixed;top:0;left:0;opacity:0",document.body.append(e),e.select();let n=!1;try{n=document.execCommand("copy")}catch{}if(e.remove(),i.focus({preventScroll:!0}),n){i.textContent="\u5DF2\u590D\u5236",setTimeout(()=>i.textContent="\u590D\u5236",2e3);return}t.closest("details").open=!0;let s=document.createRange();s.selectNodeContents(t),getSelection().removeAllRanges(),getSelection().addRange(s),i.textContent="\u5DF2\u9009\u4E2D"}setTimeout(()=>i.textContent="\u590D\u5236",2e3)}});function Yh(i){let t=i.querySelector(".viewport"),e=t.querySelectorAll("svg"),n=new Map,s=1,r=0,o=0;function a(){let h=(s-1)*t.clientWidth/2,p=(s-1)*t.clientHeight/2;r=Math.max(-h,Math.min(r,h)),o=Math.max(-p,Math.min(o,p));for(let f of e)f.style.transform="translate("+r+"px,"+o+"px) scale("+s+")";i.querySelector("output").textContent=Math.round(s*100)+"%"}function c(h,p=0,f=0){let y=Math.min(8,Math.max(1,s*h))/s;r=p+(r-p)*y,o=f+(o-f)*y,s*=y,a()}let l=[()=>c(.8),()=>c(0),()=>c(1.25)];i.querySelectorAll(".tools button").forEach((h,p)=>h.onclick=l[p]),t.onkeydown=h=>{let p={"-":l[0],0:l[1],"+":l[2],"=":l[2],ArrowUp:()=>o+=25,ArrowDown:()=>o-=25,ArrowLeft:()=>r+=25,ArrowRight:()=>r-=25}[h.key];p&&(h.preventDefault(),p(),a())};function u(h){let p=t.getBoundingClientRect();return{x:h.clientX-p.left-p.width/2,y:h.clientY-p.top-p.height/2}}t.addEventListener("wheel",h=>{h.preventDefault();let p=u(h);c(Math.exp(-h.deltaY*.002),p.x,p.y)},{passive:!1}),t.onpointerdown=h=>{h.button===1&&h.preventDefault(),t.setPointerCapture(h.pointerId),n.set(h.pointerId,u(h))},t.onpointermove=h=>{let p=n.get(h.pointerId);if(!p)return;let f=u(h);if(n.set(h.pointerId,f),n.size===2){let y=[...n.values()].find(m=>m!==f),v=m=>Math.hypot(m.x-y.x,m.y-y.y);c(v(f)/Math.max(1,v(p)),(p.x+y.x)/2,(p.y+y.y)/2),r+=(f.x-p.x)/2,o+=(f.y-p.y)/2}else h.buttons===4?c(Math.exp((p.y-f.y)*.015),p.x,p.y):(r+=f.x-p.x,o+=f.y-p.y);a()},t.onlostpointercapture=h=>n.delete(h.pointerId),new ResizeObserver(a).observe(t)}document.querySelectorAll(".chart").forEach(Yh);function Rl(){if(!location.hash)return;let i;try{i=decodeURIComponent(location.hash.slice(1))}catch{return}let t=document.getElementById(i==="reference"?mn(".topic")?.id||"install":i);if(!t)return;let e=t.closest("details");e&&(e.open=!0),document.documentElement.style.setProperty("--bar",mn("header").offsetHeight+"px"),t.scrollIntoView()}addEventListener("load",Rl);addEventListener("hashchange",Rl);/**
 * @license
 * Copyright 2010-2025 Three.js Authors
 * SPDX-License-Identifier: MIT
 */var ec=0,Na=1,nc=2;var Fa=1,ic=2,cn=3,Sn=0,Re=1,hn=2,Pn=0,ai=1,Oa=2,Ba=3,za=4,sc=5,Hn=100,rc=101,oc=102,ac=103,lc=104,cc=200,hc=201,uc=202,dc=203,xr=204,yr=205,fc=206,pc=207,mc=208,gc=209,_c=210,xc=211,yc=212,vc=213,Mc=214,Yr=0,Zr=1,Jr=2,li=3,$r=4,Kr=5,Qr=6,jr=7,ka=0,Sc=1,bc=2,Ln=0,Tc=1,Ec=2,wc=3,Ac=4,Cc=5,Rc=6,Ic=7;var Va=300,pi=301,mi=302,to=303,eo=304,Os=306,vr=1e3,Vn=1001,Mr=1002,Xe=1003,Pc=1004;var Bs=1005;var je=1006,no=1007;var $n=1008;var sn=1009,Ha=1010,Ga=1011,Xi=1012,io=1013,Kn=1014,un=1015,qi=1016,so=1017,ro=1018,Yi=1020,Wa=35902,Xa=35899,qa=1021,Ya=1022,Ye=1023,Fi=1026,Zi=1027,Za=1028,oo=1029,Ja=1030,ao=1031;var lo=1033,zs=33776,ks=33777,Vs=33778,Hs=33779,co=35840,ho=35841,uo=35842,fo=35843,po=36196,mo=37492,go=37496,_o=37808,xo=37809,yo=37810,vo=37811,Mo=37812,So=37813,bo=37814,To=37815,Eo=37816,wo=37817,Ao=37818,Co=37819,Ro=37820,Io=37821,Po=36492,Lo=36494,Do=36495,Uo=36283,No=36284,Fo=36285,Oo=36286;var ds=2300,Sr=2301,_r=2302,Sa=2400,ba=2401,Ta=2402;var Lc=3200,Dc=3201;var $a=0,Uc=1,Dn="",Me="srgb",ci="srgb-linear",fs="linear",jt="srgb";var ri=7680;var Ea=519,Nc=512,Fc=513,Oc=514,Ka=515,Bc=516,zc=517,kc=518,Vc=519,wa=35044;var Qa="300 es",Qe=2e3,ps=2001;var bn=class{addEventListener(t,e){this._listeners===void 0&&(this._listeners={});let n=this._listeners;n[t]===void 0&&(n[t]=[]),n[t].indexOf(e)===-1&&n[t].push(e)}hasEventListener(t,e){let n=this._listeners;return n===void 0?!1:n[t]!==void 0&&n[t].indexOf(e)!==-1}removeEventListener(t,e){let n=this._listeners;if(n===void 0)return;let s=n[t];if(s!==void 0){let r=s.indexOf(e);r!==-1&&s.splice(r,1)}}dispatchEvent(t){let e=this._listeners;if(e===void 0)return;let n=e[t.type];if(n!==void 0){t.target=this;let s=n.slice(0);for(let r=0,o=s.length;r<o;r++)s[r].call(this,t);t.target=null}}},Se=["00","01","02","03","04","05","06","07","08","09","0a","0b","0c","0d","0e","0f","10","11","12","13","14","15","16","17","18","19","1a","1b","1c","1d","1e","1f","20","21","22","23","24","25","26","27","28","29","2a","2b","2c","2d","2e","2f","30","31","32","33","34","35","36","37","38","39","3a","3b","3c","3d","3e","3f","40","41","42","43","44","45","46","47","48","49","4a","4b","4c","4d","4e","4f","50","51","52","53","54","55","56","57","58","59","5a","5b","5c","5d","5e","5f","60","61","62","63","64","65","66","67","68","69","6a","6b","6c","6d","6e","6f","70","71","72","73","74","75","76","77","78","79","7a","7b","7c","7d","7e","7f","80","81","82","83","84","85","86","87","88","89","8a","8b","8c","8d","8e","8f","90","91","92","93","94","95","96","97","98","99","9a","9b","9c","9d","9e","9f","a0","a1","a2","a3","a4","a5","a6","a7","a8","a9","aa","ab","ac","ad","ae","af","b0","b1","b2","b3","b4","b5","b6","b7","b8","b9","ba","bb","bc","bd","be","bf","c0","c1","c2","c3","c4","c5","c6","c7","c8","c9","ca","cb","cc","cd","ce","cf","d0","d1","d2","d3","d4","d5","d6","d7","d8","d9","da","db","dc","dd","de","df","e0","e1","e2","e3","e4","e5","e6","e7","e8","e9","ea","eb","ec","ed","ee","ef","f0","f1","f2","f3","f4","f5","f6","f7","f8","f9","fa","fb","fc","fd","fe","ff"];var Jo=Math.PI/180,br=180/Math.PI;function Ji(){let i=Math.random()*4294967295|0,t=Math.random()*4294967295|0,e=Math.random()*4294967295|0,n=Math.random()*4294967295|0;return(Se[i&255]+Se[i>>8&255]+Se[i>>16&255]+Se[i>>24&255]+"-"+Se[t&255]+Se[t>>8&255]+"-"+Se[t>>16&15|64]+Se[t>>24&255]+"-"+Se[e&63|128]+Se[e>>8&255]+"-"+Se[e>>16&255]+Se[e>>24&255]+Se[n&255]+Se[n>>8&255]+Se[n>>16&255]+Se[n>>24&255]).toLowerCase()}function Yt(i,t,e){return Math.max(t,Math.min(e,i))}function Zh(i,t){return(i%t+t)%t}function $o(i,t,e){return(1-e)*i+e*t}function ss(i,t){switch(t.constructor){case Float32Array:return i;case Uint32Array:return i/4294967295;case Uint16Array:return i/65535;case Uint8Array:return i/255;case Int32Array:return Math.max(i/2147483647,-1);case Int16Array:return Math.max(i/32767,-1);case Int8Array:return Math.max(i/127,-1);default:throw new Error("Invalid component type.")}}function Pe(i,t){switch(t.constructor){case Float32Array:return i;case Uint32Array:return Math.round(i*4294967295);case Uint16Array:return Math.round(i*65535);case Uint8Array:return Math.round(i*255);case Int32Array:return Math.round(i*2147483647);case Int16Array:return Math.round(i*32767);case Int8Array:return Math.round(i*127);default:throw new Error("Invalid component type.")}}var gt=class i{constructor(t=0,e=0){i.prototype.isVector2=!0,this.x=t,this.y=e}get width(){return this.x}set width(t){this.x=t}get height(){return this.y}set height(t){this.y=t}set(t,e){return this.x=t,this.y=e,this}setScalar(t){return this.x=t,this.y=t,this}setX(t){return this.x=t,this}setY(t){return this.y=t,this}setComponent(t,e){switch(t){case 0:this.x=e;break;case 1:this.y=e;break;default:throw new Error("index is out of range: "+t)}return this}getComponent(t){switch(t){case 0:return this.x;case 1:return this.y;default:throw new Error("index is out of range: "+t)}}clone(){return new this.constructor(this.x,this.y)}copy(t){return this.x=t.x,this.y=t.y,this}add(t){return this.x+=t.x,this.y+=t.y,this}addScalar(t){return this.x+=t,this.y+=t,this}addVectors(t,e){return this.x=t.x+e.x,this.y=t.y+e.y,this}addScaledVector(t,e){return this.x+=t.x*e,this.y+=t.y*e,this}sub(t){return this.x-=t.x,this.y-=t.y,this}subScalar(t){return this.x-=t,this.y-=t,this}subVectors(t,e){return this.x=t.x-e.x,this.y=t.y-e.y,this}multiply(t){return this.x*=t.x,this.y*=t.y,this}multiplyScalar(t){return this.x*=t,this.y*=t,this}divide(t){return this.x/=t.x,this.y/=t.y,this}divideScalar(t){return this.multiplyScalar(1/t)}applyMatrix3(t){let e=this.x,n=this.y,s=t.elements;return this.x=s[0]*e+s[3]*n+s[6],this.y=s[1]*e+s[4]*n+s[7],this}min(t){return this.x=Math.min(this.x,t.x),this.y=Math.min(this.y,t.y),this}max(t){return this.x=Math.max(this.x,t.x),this.y=Math.max(this.y,t.y),this}clamp(t,e){return this.x=Yt(this.x,t.x,e.x),this.y=Yt(this.y,t.y,e.y),this}clampScalar(t,e){return this.x=Yt(this.x,t,e),this.y=Yt(this.y,t,e),this}clampLength(t,e){let n=this.length();return this.divideScalar(n||1).multiplyScalar(Yt(n,t,e))}floor(){return this.x=Math.floor(this.x),this.y=Math.floor(this.y),this}ceil(){return this.x=Math.ceil(this.x),this.y=Math.ceil(this.y),this}round(){return this.x=Math.round(this.x),this.y=Math.round(this.y),this}roundToZero(){return this.x=Math.trunc(this.x),this.y=Math.trunc(this.y),this}negate(){return this.x=-this.x,this.y=-this.y,this}dot(t){return this.x*t.x+this.y*t.y}cross(t){return this.x*t.y-this.y*t.x}lengthSq(){return this.x*this.x+this.y*this.y}length(){return Math.sqrt(this.x*this.x+this.y*this.y)}manhattanLength(){return Math.abs(this.x)+Math.abs(this.y)}normalize(){return this.divideScalar(this.length()||1)}angle(){return Math.atan2(-this.y,-this.x)+Math.PI}angleTo(t){let e=Math.sqrt(this.lengthSq()*t.lengthSq());if(e===0)return Math.PI/2;let n=this.dot(t)/e;return Math.acos(Yt(n,-1,1))}distanceTo(t){return Math.sqrt(this.distanceToSquared(t))}distanceToSquared(t){let e=this.x-t.x,n=this.y-t.y;return e*e+n*n}manhattanDistanceTo(t){return Math.abs(this.x-t.x)+Math.abs(this.y-t.y)}setLength(t){return this.normalize().multiplyScalar(t)}lerp(t,e){return this.x+=(t.x-this.x)*e,this.y+=(t.y-this.y)*e,this}lerpVectors(t,e,n){return this.x=t.x+(e.x-t.x)*n,this.y=t.y+(e.y-t.y)*n,this}equals(t){return t.x===this.x&&t.y===this.y}fromArray(t,e=0){return this.x=t[e],this.y=t[e+1],this}toArray(t=[],e=0){return t[e]=this.x,t[e+1]=this.y,t}fromBufferAttribute(t,e){return this.x=t.getX(e),this.y=t.getY(e),this}rotateAround(t,e){let n=Math.cos(e),s=Math.sin(e),r=this.x-t.x,o=this.y-t.y;return this.x=r*n-o*s+t.x,this.y=r*s+o*n+t.y,this}random(){return this.x=Math.random(),this.y=Math.random(),this}*[Symbol.iterator](){yield this.x,yield this.y}},tn=class{constructor(t=0,e=0,n=0,s=1){this.isQuaternion=!0,this._x=t,this._y=e,this._z=n,this._w=s}static slerpFlat(t,e,n,s,r,o,a){let c=n[s+0],l=n[s+1],u=n[s+2],h=n[s+3],p=r[o+0],f=r[o+1],y=r[o+2],v=r[o+3];if(a===0){t[e+0]=c,t[e+1]=l,t[e+2]=u,t[e+3]=h;return}if(a===1){t[e+0]=p,t[e+1]=f,t[e+2]=y,t[e+3]=v;return}if(h!==v||c!==p||l!==f||u!==y){let m=1-a,d=c*p+l*f+u*y+h*v,g=d>=0?1:-1,x=1-d*d;if(x>Number.EPSILON){let E=Math.sqrt(x),T=Math.atan2(E,d*g);m=Math.sin(m*T)/E,a=Math.sin(a*T)/E}let _=a*g;if(c=c*m+p*_,l=l*m+f*_,u=u*m+y*_,h=h*m+v*_,m===1-a){let E=1/Math.sqrt(c*c+l*l+u*u+h*h);c*=E,l*=E,u*=E,h*=E}}t[e]=c,t[e+1]=l,t[e+2]=u,t[e+3]=h}static multiplyQuaternionsFlat(t,e,n,s,r,o){let a=n[s],c=n[s+1],l=n[s+2],u=n[s+3],h=r[o],p=r[o+1],f=r[o+2],y=r[o+3];return t[e]=a*y+u*h+c*f-l*p,t[e+1]=c*y+u*p+l*h-a*f,t[e+2]=l*y+u*f+a*p-c*h,t[e+3]=u*y-a*h-c*p-l*f,t}get x(){return this._x}set x(t){this._x=t,this._onChangeCallback()}get y(){return this._y}set y(t){this._y=t,this._onChangeCallback()}get z(){return this._z}set z(t){this._z=t,this._onChangeCallback()}get w(){return this._w}set w(t){this._w=t,this._onChangeCallback()}set(t,e,n,s){return this._x=t,this._y=e,this._z=n,this._w=s,this._onChangeCallback(),this}clone(){return new this.constructor(this._x,this._y,this._z,this._w)}copy(t){return this._x=t.x,this._y=t.y,this._z=t.z,this._w=t.w,this._onChangeCallback(),this}setFromEuler(t,e=!0){let n=t._x,s=t._y,r=t._z,o=t._order,a=Math.cos,c=Math.sin,l=a(n/2),u=a(s/2),h=a(r/2),p=c(n/2),f=c(s/2),y=c(r/2);switch(o){case"XYZ":this._x=p*u*h+l*f*y,this._y=l*f*h-p*u*y,this._z=l*u*y+p*f*h,this._w=l*u*h-p*f*y;break;case"YXZ":this._x=p*u*h+l*f*y,this._y=l*f*h-p*u*y,this._z=l*u*y-p*f*h,this._w=l*u*h+p*f*y;break;case"ZXY":this._x=p*u*h-l*f*y,this._y=l*f*h+p*u*y,this._z=l*u*y+p*f*h,this._w=l*u*h-p*f*y;break;case"ZYX":this._x=p*u*h-l*f*y,this._y=l*f*h+p*u*y,this._z=l*u*y-p*f*h,this._w=l*u*h+p*f*y;break;case"YZX":this._x=p*u*h+l*f*y,this._y=l*f*h+p*u*y,this._z=l*u*y-p*f*h,this._w=l*u*h-p*f*y;break;case"XZY":this._x=p*u*h-l*f*y,this._y=l*f*h-p*u*y,this._z=l*u*y+p*f*h,this._w=l*u*h+p*f*y;break;default:console.warn("THREE.Quaternion: .setFromEuler() encountered an unknown order: "+o)}return e===!0&&this._onChangeCallback(),this}setFromAxisAngle(t,e){let n=e/2,s=Math.sin(n);return this._x=t.x*s,this._y=t.y*s,this._z=t.z*s,this._w=Math.cos(n),this._onChangeCallback(),this}setFromRotationMatrix(t){let e=t.elements,n=e[0],s=e[4],r=e[8],o=e[1],a=e[5],c=e[9],l=e[2],u=e[6],h=e[10],p=n+a+h;if(p>0){let f=.5/Math.sqrt(p+1);this._w=.25/f,this._x=(u-c)*f,this._y=(r-l)*f,this._z=(o-s)*f}else if(n>a&&n>h){let f=2*Math.sqrt(1+n-a-h);this._w=(u-c)/f,this._x=.25*f,this._y=(s+o)/f,this._z=(r+l)/f}else if(a>h){let f=2*Math.sqrt(1+a-n-h);this._w=(r-l)/f,this._x=(s+o)/f,this._y=.25*f,this._z=(c+u)/f}else{let f=2*Math.sqrt(1+h-n-a);this._w=(o-s)/f,this._x=(r+l)/f,this._y=(c+u)/f,this._z=.25*f}return this._onChangeCallback(),this}setFromUnitVectors(t,e){let n=t.dot(e)+1;return n<1e-8?(n=0,Math.abs(t.x)>Math.abs(t.z)?(this._x=-t.y,this._y=t.x,this._z=0,this._w=n):(this._x=0,this._y=-t.z,this._z=t.y,this._w=n)):(this._x=t.y*e.z-t.z*e.y,this._y=t.z*e.x-t.x*e.z,this._z=t.x*e.y-t.y*e.x,this._w=n),this.normalize()}angleTo(t){return 2*Math.acos(Math.abs(Yt(this.dot(t),-1,1)))}rotateTowards(t,e){let n=this.angleTo(t);if(n===0)return this;let s=Math.min(1,e/n);return this.slerp(t,s),this}identity(){return this.set(0,0,0,1)}invert(){return this.conjugate()}conjugate(){return this._x*=-1,this._y*=-1,this._z*=-1,this._onChangeCallback(),this}dot(t){return this._x*t._x+this._y*t._y+this._z*t._z+this._w*t._w}lengthSq(){return this._x*this._x+this._y*this._y+this._z*this._z+this._w*this._w}length(){return Math.sqrt(this._x*this._x+this._y*this._y+this._z*this._z+this._w*this._w)}normalize(){let t=this.length();return t===0?(this._x=0,this._y=0,this._z=0,this._w=1):(t=1/t,this._x=this._x*t,this._y=this._y*t,this._z=this._z*t,this._w=this._w*t),this._onChangeCallback(),this}multiply(t){return this.multiplyQuaternions(this,t)}premultiply(t){return this.multiplyQuaternions(t,this)}multiplyQuaternions(t,e){let n=t._x,s=t._y,r=t._z,o=t._w,a=e._x,c=e._y,l=e._z,u=e._w;return this._x=n*u+o*a+s*l-r*c,this._y=s*u+o*c+r*a-n*l,this._z=r*u+o*l+n*c-s*a,this._w=o*u-n*a-s*c-r*l,this._onChangeCallback(),this}slerp(t,e){if(e===0)return this;if(e===1)return this.copy(t);let n=this._x,s=this._y,r=this._z,o=this._w,a=o*t._w+n*t._x+s*t._y+r*t._z;if(a<0?(this._w=-t._w,this._x=-t._x,this._y=-t._y,this._z=-t._z,a=-a):this.copy(t),a>=1)return this._w=o,this._x=n,this._y=s,this._z=r,this;let c=1-a*a;if(c<=Number.EPSILON){let f=1-e;return this._w=f*o+e*this._w,this._x=f*n+e*this._x,this._y=f*s+e*this._y,this._z=f*r+e*this._z,this.normalize(),this}let l=Math.sqrt(c),u=Math.atan2(l,a),h=Math.sin((1-e)*u)/l,p=Math.sin(e*u)/l;return this._w=o*h+this._w*p,this._x=n*h+this._x*p,this._y=s*h+this._y*p,this._z=r*h+this._z*p,this._onChangeCallback(),this}slerpQuaternions(t,e,n){return this.copy(t).slerp(e,n)}random(){let t=2*Math.PI*Math.random(),e=2*Math.PI*Math.random(),n=Math.random(),s=Math.sqrt(1-n),r=Math.sqrt(n);return this.set(s*Math.sin(t),s*Math.cos(t),r*Math.sin(e),r*Math.cos(e))}equals(t){return t._x===this._x&&t._y===this._y&&t._z===this._z&&t._w===this._w}fromArray(t,e=0){return this._x=t[e],this._y=t[e+1],this._z=t[e+2],this._w=t[e+3],this._onChangeCallback(),this}toArray(t=[],e=0){return t[e]=this._x,t[e+1]=this._y,t[e+2]=this._z,t[e+3]=this._w,t}fromBufferAttribute(t,e){return this._x=t.getX(e),this._y=t.getY(e),this._z=t.getZ(e),this._w=t.getW(e),this._onChangeCallback(),this}toJSON(){return this.toArray()}_onChange(t){return this._onChangeCallback=t,this}_onChangeCallback(){}*[Symbol.iterator](){yield this._x,yield this._y,yield this._z,yield this._w}},U=class i{constructor(t=0,e=0,n=0){i.prototype.isVector3=!0,this.x=t,this.y=e,this.z=n}set(t,e,n){return n===void 0&&(n=this.z),this.x=t,this.y=e,this.z=n,this}setScalar(t){return this.x=t,this.y=t,this.z=t,this}setX(t){return this.x=t,this}setY(t){return this.y=t,this}setZ(t){return this.z=t,this}setComponent(t,e){switch(t){case 0:this.x=e;break;case 1:this.y=e;break;case 2:this.z=e;break;default:throw new Error("index is out of range: "+t)}return this}getComponent(t){switch(t){case 0:return this.x;case 1:return this.y;case 2:return this.z;default:throw new Error("index is out of range: "+t)}}clone(){return new this.constructor(this.x,this.y,this.z)}copy(t){return this.x=t.x,this.y=t.y,this.z=t.z,this}add(t){return this.x+=t.x,this.y+=t.y,this.z+=t.z,this}addScalar(t){return this.x+=t,this.y+=t,this.z+=t,this}addVectors(t,e){return this.x=t.x+e.x,this.y=t.y+e.y,this.z=t.z+e.z,this}addScaledVector(t,e){return this.x+=t.x*e,this.y+=t.y*e,this.z+=t.z*e,this}sub(t){return this.x-=t.x,this.y-=t.y,this.z-=t.z,this}subScalar(t){return this.x-=t,this.y-=t,this.z-=t,this}subVectors(t,e){return this.x=t.x-e.x,this.y=t.y-e.y,this.z=t.z-e.z,this}multiply(t){return this.x*=t.x,this.y*=t.y,this.z*=t.z,this}multiplyScalar(t){return this.x*=t,this.y*=t,this.z*=t,this}multiplyVectors(t,e){return this.x=t.x*e.x,this.y=t.y*e.y,this.z=t.z*e.z,this}applyEuler(t){return this.applyQuaternion(Il.setFromEuler(t))}applyAxisAngle(t,e){return this.applyQuaternion(Il.setFromAxisAngle(t,e))}applyMatrix3(t){let e=this.x,n=this.y,s=this.z,r=t.elements;return this.x=r[0]*e+r[3]*n+r[6]*s,this.y=r[1]*e+r[4]*n+r[7]*s,this.z=r[2]*e+r[5]*n+r[8]*s,this}applyNormalMatrix(t){return this.applyMatrix3(t).normalize()}applyMatrix4(t){let e=this.x,n=this.y,s=this.z,r=t.elements,o=1/(r[3]*e+r[7]*n+r[11]*s+r[15]);return this.x=(r[0]*e+r[4]*n+r[8]*s+r[12])*o,this.y=(r[1]*e+r[5]*n+r[9]*s+r[13])*o,this.z=(r[2]*e+r[6]*n+r[10]*s+r[14])*o,this}applyQuaternion(t){let e=this.x,n=this.y,s=this.z,r=t.x,o=t.y,a=t.z,c=t.w,l=2*(o*s-a*n),u=2*(a*e-r*s),h=2*(r*n-o*e);return this.x=e+c*l+o*h-a*u,this.y=n+c*u+a*l-r*h,this.z=s+c*h+r*u-o*l,this}project(t){return this.applyMatrix4(t.matrixWorldInverse).applyMatrix4(t.projectionMatrix)}unproject(t){return this.applyMatrix4(t.projectionMatrixInverse).applyMatrix4(t.matrixWorld)}transformDirection(t){let e=this.x,n=this.y,s=this.z,r=t.elements;return this.x=r[0]*e+r[4]*n+r[8]*s,this.y=r[1]*e+r[5]*n+r[9]*s,this.z=r[2]*e+r[6]*n+r[10]*s,this.normalize()}divide(t){return this.x/=t.x,this.y/=t.y,this.z/=t.z,this}divideScalar(t){return this.multiplyScalar(1/t)}min(t){return this.x=Math.min(this.x,t.x),this.y=Math.min(this.y,t.y),this.z=Math.min(this.z,t.z),this}max(t){return this.x=Math.max(this.x,t.x),this.y=Math.max(this.y,t.y),this.z=Math.max(this.z,t.z),this}clamp(t,e){return this.x=Yt(this.x,t.x,e.x),this.y=Yt(this.y,t.y,e.y),this.z=Yt(this.z,t.z,e.z),this}clampScalar(t,e){return this.x=Yt(this.x,t,e),this.y=Yt(this.y,t,e),this.z=Yt(this.z,t,e),this}clampLength(t,e){let n=this.length();return this.divideScalar(n||1).multiplyScalar(Yt(n,t,e))}floor(){return this.x=Math.floor(this.x),this.y=Math.floor(this.y),this.z=Math.floor(this.z),this}ceil(){return this.x=Math.ceil(this.x),this.y=Math.ceil(this.y),this.z=Math.ceil(this.z),this}round(){return this.x=Math.round(this.x),this.y=Math.round(this.y),this.z=Math.round(this.z),this}roundToZero(){return this.x=Math.trunc(this.x),this.y=Math.trunc(this.y),this.z=Math.trunc(this.z),this}negate(){return this.x=-this.x,this.y=-this.y,this.z=-this.z,this}dot(t){return this.x*t.x+this.y*t.y+this.z*t.z}lengthSq(){return this.x*this.x+this.y*this.y+this.z*this.z}length(){return Math.sqrt(this.x*this.x+this.y*this.y+this.z*this.z)}manhattanLength(){return Math.abs(this.x)+Math.abs(this.y)+Math.abs(this.z)}normalize(){return this.divideScalar(this.length()||1)}setLength(t){return this.normalize().multiplyScalar(t)}lerp(t,e){return this.x+=(t.x-this.x)*e,this.y+=(t.y-this.y)*e,this.z+=(t.z-this.z)*e,this}lerpVectors(t,e,n){return this.x=t.x+(e.x-t.x)*n,this.y=t.y+(e.y-t.y)*n,this.z=t.z+(e.z-t.z)*n,this}cross(t){return this.crossVectors(this,t)}crossVectors(t,e){let n=t.x,s=t.y,r=t.z,o=e.x,a=e.y,c=e.z;return this.x=s*c-r*a,this.y=r*o-n*c,this.z=n*a-s*o,this}projectOnVector(t){let e=t.lengthSq();if(e===0)return this.set(0,0,0);let n=t.dot(this)/e;return this.copy(t).multiplyScalar(n)}projectOnPlane(t){return Ko.copy(this).projectOnVector(t),this.sub(Ko)}reflect(t){return this.sub(Ko.copy(t).multiplyScalar(2*this.dot(t)))}angleTo(t){let e=Math.sqrt(this.lengthSq()*t.lengthSq());if(e===0)return Math.PI/2;let n=this.dot(t)/e;return Math.acos(Yt(n,-1,1))}distanceTo(t){return Math.sqrt(this.distanceToSquared(t))}distanceToSquared(t){let e=this.x-t.x,n=this.y-t.y,s=this.z-t.z;return e*e+n*n+s*s}manhattanDistanceTo(t){return Math.abs(this.x-t.x)+Math.abs(this.y-t.y)+Math.abs(this.z-t.z)}setFromSpherical(t){return this.setFromSphericalCoords(t.radius,t.phi,t.theta)}setFromSphericalCoords(t,e,n){let s=Math.sin(e)*t;return this.x=s*Math.sin(n),this.y=Math.cos(e)*t,this.z=s*Math.cos(n),this}setFromCylindrical(t){return this.setFromCylindricalCoords(t.radius,t.theta,t.y)}setFromCylindricalCoords(t,e,n){return this.x=t*Math.sin(e),this.y=n,this.z=t*Math.cos(e),this}setFromMatrixPosition(t){let e=t.elements;return this.x=e[12],this.y=e[13],this.z=e[14],this}setFromMatrixScale(t){let e=this.setFromMatrixColumn(t,0).length(),n=this.setFromMatrixColumn(t,1).length(),s=this.setFromMatrixColumn(t,2).length();return this.x=e,this.y=n,this.z=s,this}setFromMatrixColumn(t,e){return this.fromArray(t.elements,e*4)}setFromMatrix3Column(t,e){return this.fromArray(t.elements,e*3)}setFromEuler(t){return this.x=t._x,this.y=t._y,this.z=t._z,this}setFromColor(t){return this.x=t.r,this.y=t.g,this.z=t.b,this}equals(t){return t.x===this.x&&t.y===this.y&&t.z===this.z}fromArray(t,e=0){return this.x=t[e],this.y=t[e+1],this.z=t[e+2],this}toArray(t=[],e=0){return t[e]=this.x,t[e+1]=this.y,t[e+2]=this.z,t}fromBufferAttribute(t,e){return this.x=t.getX(e),this.y=t.getY(e),this.z=t.getZ(e),this}random(){return this.x=Math.random(),this.y=Math.random(),this.z=Math.random(),this}randomDirection(){let t=Math.random()*Math.PI*2,e=Math.random()*2-1,n=Math.sqrt(1-e*e);return this.x=n*Math.cos(t),this.y=e,this.z=n*Math.sin(t),this}*[Symbol.iterator](){yield this.x,yield this.y,yield this.z}},Ko=new U,Il=new tn,Ht=class i{constructor(t,e,n,s,r,o,a,c,l){i.prototype.isMatrix3=!0,this.elements=[1,0,0,0,1,0,0,0,1],t!==void 0&&this.set(t,e,n,s,r,o,a,c,l)}set(t,e,n,s,r,o,a,c,l){let u=this.elements;return u[0]=t,u[1]=s,u[2]=a,u[3]=e,u[4]=r,u[5]=c,u[6]=n,u[7]=o,u[8]=l,this}identity(){return this.set(1,0,0,0,1,0,0,0,1),this}copy(t){let e=this.elements,n=t.elements;return e[0]=n[0],e[1]=n[1],e[2]=n[2],e[3]=n[3],e[4]=n[4],e[5]=n[5],e[6]=n[6],e[7]=n[7],e[8]=n[8],this}extractBasis(t,e,n){return t.setFromMatrix3Column(this,0),e.setFromMatrix3Column(this,1),n.setFromMatrix3Column(this,2),this}setFromMatrix4(t){let e=t.elements;return this.set(e[0],e[4],e[8],e[1],e[5],e[9],e[2],e[6],e[10]),this}multiply(t){return this.multiplyMatrices(this,t)}premultiply(t){return this.multiplyMatrices(t,this)}multiplyMatrices(t,e){let n=t.elements,s=e.elements,r=this.elements,o=n[0],a=n[3],c=n[6],l=n[1],u=n[4],h=n[7],p=n[2],f=n[5],y=n[8],v=s[0],m=s[3],d=s[6],g=s[1],x=s[4],_=s[7],E=s[2],T=s[5],A=s[8];return r[0]=o*v+a*g+c*E,r[3]=o*m+a*x+c*T,r[6]=o*d+a*_+c*A,r[1]=l*v+u*g+h*E,r[4]=l*m+u*x+h*T,r[7]=l*d+u*_+h*A,r[2]=p*v+f*g+y*E,r[5]=p*m+f*x+y*T,r[8]=p*d+f*_+y*A,this}multiplyScalar(t){let e=this.elements;return e[0]*=t,e[3]*=t,e[6]*=t,e[1]*=t,e[4]*=t,e[7]*=t,e[2]*=t,e[5]*=t,e[8]*=t,this}determinant(){let t=this.elements,e=t[0],n=t[1],s=t[2],r=t[3],o=t[4],a=t[5],c=t[6],l=t[7],u=t[8];return e*o*u-e*a*l-n*r*u+n*a*c+s*r*l-s*o*c}invert(){let t=this.elements,e=t[0],n=t[1],s=t[2],r=t[3],o=t[4],a=t[5],c=t[6],l=t[7],u=t[8],h=u*o-a*l,p=a*c-u*r,f=l*r-o*c,y=e*h+n*p+s*f;if(y===0)return this.set(0,0,0,0,0,0,0,0,0);let v=1/y;return t[0]=h*v,t[1]=(s*l-u*n)*v,t[2]=(a*n-s*o)*v,t[3]=p*v,t[4]=(u*e-s*c)*v,t[5]=(s*r-a*e)*v,t[6]=f*v,t[7]=(n*c-l*e)*v,t[8]=(o*e-n*r)*v,this}transpose(){let t,e=this.elements;return t=e[1],e[1]=e[3],e[3]=t,t=e[2],e[2]=e[6],e[6]=t,t=e[5],e[5]=e[7],e[7]=t,this}getNormalMatrix(t){return this.setFromMatrix4(t).invert().transpose()}transposeIntoArray(t){let e=this.elements;return t[0]=e[0],t[1]=e[3],t[2]=e[6],t[3]=e[1],t[4]=e[4],t[5]=e[7],t[6]=e[2],t[7]=e[5],t[8]=e[8],this}setUvTransform(t,e,n,s,r,o,a){let c=Math.cos(r),l=Math.sin(r);return this.set(n*c,n*l,-n*(c*o+l*a)+o+t,-s*l,s*c,-s*(-l*o+c*a)+a+e,0,0,1),this}scale(t,e){return this.premultiply(Qo.makeScale(t,e)),this}rotate(t){return this.premultiply(Qo.makeRotation(-t)),this}translate(t,e){return this.premultiply(Qo.makeTranslation(t,e)),this}makeTranslation(t,e){return t.isVector2?this.set(1,0,t.x,0,1,t.y,0,0,1):this.set(1,0,t,0,1,e,0,0,1),this}makeRotation(t){let e=Math.cos(t),n=Math.sin(t);return this.set(e,-n,0,n,e,0,0,0,1),this}makeScale(t,e){return this.set(t,0,0,0,e,0,0,0,1),this}equals(t){let e=this.elements,n=t.elements;for(let s=0;s<9;s++)if(e[s]!==n[s])return!1;return!0}fromArray(t,e=0){for(let n=0;n<9;n++)this.elements[n]=t[n+e];return this}toArray(t=[],e=0){let n=this.elements;return t[e]=n[0],t[e+1]=n[1],t[e+2]=n[2],t[e+3]=n[3],t[e+4]=n[4],t[e+5]=n[5],t[e+6]=n[6],t[e+7]=n[7],t[e+8]=n[8],t}clone(){return new this.constructor().fromArray(this.elements)}},Qo=new Ht;function ja(i){for(let t=i.length-1;t>=0;--t)if(i[t]>=65535)return!0;return!1}function ms(i){return document.createElementNS("http://www.w3.org/1999/xhtml",i)}function Hc(){let i=ms("canvas");return i.style.display="block",i}var Pl={};function Oi(i){i in Pl||(Pl[i]=!0,console.warn(i))}function Gc(i,t,e){return new Promise(function(n,s){function r(){switch(i.clientWaitSync(t,i.SYNC_FLUSH_COMMANDS_BIT,0)){case i.WAIT_FAILED:s();break;case i.TIMEOUT_EXPIRED:setTimeout(r,e);break;default:n()}}setTimeout(r,e)})}var Ll=new Ht().set(.4123908,.3575843,.1804808,.212639,.7151687,.0721923,.0193308,.1191948,.9505322),Dl=new Ht().set(3.2409699,-1.5373832,-.4986108,-.9692436,1.8759675,.0415551,.0556301,-.203977,1.0569715);function Jh(){let i={enabled:!0,workingColorSpace:ci,spaces:{},convert:function(s,r,o){return this.enabled===!1||r===o||!r||!o||(this.spaces[r].transfer===jt&&(s.r=Mn(s.r),s.g=Mn(s.g),s.b=Mn(s.b)),this.spaces[r].primaries!==this.spaces[o].primaries&&(s.applyMatrix3(this.spaces[r].toXYZ),s.applyMatrix3(this.spaces[o].fromXYZ)),this.spaces[o].transfer===jt&&(s.r=Ni(s.r),s.g=Ni(s.g),s.b=Ni(s.b))),s},workingToColorSpace:function(s,r){return this.convert(s,this.workingColorSpace,r)},colorSpaceToWorking:function(s,r){return this.convert(s,r,this.workingColorSpace)},getPrimaries:function(s){return this.spaces[s].primaries},getTransfer:function(s){return s===Dn?fs:this.spaces[s].transfer},getToneMappingMode:function(s){return this.spaces[s].outputColorSpaceConfig.toneMappingMode||"standard"},getLuminanceCoefficients:function(s,r=this.workingColorSpace){return s.fromArray(this.spaces[r].luminanceCoefficients)},define:function(s){Object.assign(this.spaces,s)},_getMatrix:function(s,r,o){return s.copy(this.spaces[r].toXYZ).multiply(this.spaces[o].fromXYZ)},_getDrawingBufferColorSpace:function(s){return this.spaces[s].outputColorSpaceConfig.drawingBufferColorSpace},_getUnpackColorSpace:function(s=this.workingColorSpace){return this.spaces[s].workingColorSpaceConfig.unpackColorSpace},fromWorkingColorSpace:function(s,r){return Oi("THREE.ColorManagement: .fromWorkingColorSpace() has been renamed to .workingToColorSpace()."),i.workingToColorSpace(s,r)},toWorkingColorSpace:function(s,r){return Oi("THREE.ColorManagement: .toWorkingColorSpace() has been renamed to .colorSpaceToWorking()."),i.colorSpaceToWorking(s,r)}},t=[.64,.33,.3,.6,.15,.06],e=[.2126,.7152,.0722],n=[.3127,.329];return i.define({[ci]:{primaries:t,whitePoint:n,transfer:fs,toXYZ:Ll,fromXYZ:Dl,luminanceCoefficients:e,workingColorSpaceConfig:{unpackColorSpace:Me},outputColorSpaceConfig:{drawingBufferColorSpace:Me}},[Me]:{primaries:t,whitePoint:n,transfer:jt,toXYZ:Ll,fromXYZ:Dl,luminanceCoefficients:e,outputColorSpaceConfig:{drawingBufferColorSpace:Me}}}),i}var $t=Jh();function Mn(i){return i<.04045?i*.0773993808:Math.pow(i*.9478672986+.0521327014,2.4)}function Ni(i){return i<.0031308?i*12.92:1.055*Math.pow(i,.41666)-.055}var bi,Tr=class{static getDataURL(t,e="image/png"){if(/^data:/i.test(t.src)||typeof HTMLCanvasElement>"u")return t.src;let n;if(t instanceof HTMLCanvasElement)n=t;else{bi===void 0&&(bi=ms("canvas")),bi.width=t.width,bi.height=t.height;let s=bi.getContext("2d");t instanceof ImageData?s.putImageData(t,0,0):s.drawImage(t,0,0,t.width,t.height),n=bi}return n.toDataURL(e)}static sRGBToLinear(t){if(typeof HTMLImageElement<"u"&&t instanceof HTMLImageElement||typeof HTMLCanvasElement<"u"&&t instanceof HTMLCanvasElement||typeof ImageBitmap<"u"&&t instanceof ImageBitmap){let e=ms("canvas");e.width=t.width,e.height=t.height;let n=e.getContext("2d");n.drawImage(t,0,0,t.width,t.height);let s=n.getImageData(0,0,t.width,t.height),r=s.data;for(let o=0;o<r.length;o++)r[o]=Mn(r[o]/255)*255;return n.putImageData(s,0,0),e}else if(t.data){let e=t.data.slice(0);for(let n=0;n<e.length;n++)e instanceof Uint8Array||e instanceof Uint8ClampedArray?e[n]=Math.floor(Mn(e[n]/255)*255):e[n]=Mn(e[n]);return{data:e,width:t.width,height:t.height}}else return console.warn("THREE.ImageUtils.sRGBToLinear(): Unsupported image type. No color space conversion applied."),t}},$h=0,Bi=class{constructor(t=null){this.isSource=!0,Object.defineProperty(this,"id",{value:$h++}),this.uuid=Ji(),this.data=t,this.dataReady=!0,this.version=0}getSize(t){let e=this.data;return typeof HTMLVideoElement<"u"&&e instanceof HTMLVideoElement?t.set(e.videoWidth,e.videoHeight,0):e instanceof VideoFrame?t.set(e.displayHeight,e.displayWidth,0):e!==null?t.set(e.width,e.height,e.depth||0):t.set(0,0,0),t}set needsUpdate(t){t===!0&&this.version++}toJSON(t){let e=t===void 0||typeof t=="string";if(!e&&t.images[this.uuid]!==void 0)return t.images[this.uuid];let n={uuid:this.uuid,url:""},s=this.data;if(s!==null){let r;if(Array.isArray(s)){r=[];for(let o=0,a=s.length;o<a;o++)s[o].isDataTexture?r.push(jo(s[o].image)):r.push(jo(s[o]))}else r=jo(s);n.url=r}return e||(t.images[this.uuid]=n),n}};function jo(i){return typeof HTMLImageElement<"u"&&i instanceof HTMLImageElement||typeof HTMLCanvasElement<"u"&&i instanceof HTMLCanvasElement||typeof ImageBitmap<"u"&&i instanceof ImageBitmap?Tr.getDataURL(i):i.data?{data:Array.from(i.data),width:i.width,height:i.height,type:i.data.constructor.name}:(console.warn("THREE.Texture: Unable to serialize Texture."),{})}var Kh=0,ta=new U,Le=class i extends bn{constructor(t=i.DEFAULT_IMAGE,e=i.DEFAULT_MAPPING,n=Vn,s=Vn,r=je,o=$n,a=Ye,c=sn,l=i.DEFAULT_ANISOTROPY,u=Dn){super(),this.isTexture=!0,Object.defineProperty(this,"id",{value:Kh++}),this.uuid=Ji(),this.name="",this.source=new Bi(t),this.mipmaps=[],this.mapping=e,this.channel=0,this.wrapS=n,this.wrapT=s,this.magFilter=r,this.minFilter=o,this.anisotropy=l,this.format=a,this.internalFormat=null,this.type=c,this.offset=new gt(0,0),this.repeat=new gt(1,1),this.center=new gt(0,0),this.rotation=0,this.matrixAutoUpdate=!0,this.matrix=new Ht,this.generateMipmaps=!0,this.premultiplyAlpha=!1,this.flipY=!0,this.unpackAlignment=4,this.colorSpace=u,this.userData={},this.updateRanges=[],this.version=0,this.onUpdate=null,this.renderTarget=null,this.isRenderTargetTexture=!1,this.isArrayTexture=!!(t&&t.depth&&t.depth>1),this.pmremVersion=0}get width(){return this.source.getSize(ta).x}get height(){return this.source.getSize(ta).y}get depth(){return this.source.getSize(ta).z}get image(){return this.source.data}set image(t=null){this.source.data=t}updateMatrix(){this.matrix.setUvTransform(this.offset.x,this.offset.y,this.repeat.x,this.repeat.y,this.rotation,this.center.x,this.center.y)}addUpdateRange(t,e){this.updateRanges.push({start:t,count:e})}clearUpdateRanges(){this.updateRanges.length=0}clone(){return new this.constructor().copy(this)}copy(t){return this.name=t.name,this.source=t.source,this.mipmaps=t.mipmaps.slice(0),this.mapping=t.mapping,this.channel=t.channel,this.wrapS=t.wrapS,this.wrapT=t.wrapT,this.magFilter=t.magFilter,this.minFilter=t.minFilter,this.anisotropy=t.anisotropy,this.format=t.format,this.internalFormat=t.internalFormat,this.type=t.type,this.offset.copy(t.offset),this.repeat.copy(t.repeat),this.center.copy(t.center),this.rotation=t.rotation,this.matrixAutoUpdate=t.matrixAutoUpdate,this.matrix.copy(t.matrix),this.generateMipmaps=t.generateMipmaps,this.premultiplyAlpha=t.premultiplyAlpha,this.flipY=t.flipY,this.unpackAlignment=t.unpackAlignment,this.colorSpace=t.colorSpace,this.renderTarget=t.renderTarget,this.isRenderTargetTexture=t.isRenderTargetTexture,this.isArrayTexture=t.isArrayTexture,this.userData=JSON.parse(JSON.stringify(t.userData)),this.needsUpdate=!0,this}setValues(t){for(let e in t){let n=t[e];if(n===void 0){console.warn(`THREE.Texture.setValues(): parameter '${e}' has value of undefined.`);continue}let s=this[e];if(s===void 0){console.warn(`THREE.Texture.setValues(): property '${e}' does not exist.`);continue}s&&n&&s.isVector2&&n.isVector2||s&&n&&s.isVector3&&n.isVector3||s&&n&&s.isMatrix3&&n.isMatrix3?s.copy(n):this[e]=n}}toJSON(t){let e=t===void 0||typeof t=="string";if(!e&&t.textures[this.uuid]!==void 0)return t.textures[this.uuid];let n={metadata:{version:4.7,type:"Texture",generator:"Texture.toJSON"},uuid:this.uuid,name:this.name,image:this.source.toJSON(t).uuid,mapping:this.mapping,channel:this.channel,repeat:[this.repeat.x,this.repeat.y],offset:[this.offset.x,this.offset.y],center:[this.center.x,this.center.y],rotation:this.rotation,wrap:[this.wrapS,this.wrapT],format:this.format,internalFormat:this.internalFormat,type:this.type,colorSpace:this.colorSpace,minFilter:this.minFilter,magFilter:this.magFilter,anisotropy:this.anisotropy,flipY:this.flipY,generateMipmaps:this.generateMipmaps,premultiplyAlpha:this.premultiplyAlpha,unpackAlignment:this.unpackAlignment};return Object.keys(this.userData).length>0&&(n.userData=this.userData),e||(t.textures[this.uuid]=n),n}dispose(){this.dispatchEvent({type:"dispose"})}transformUv(t){if(this.mapping!==Va)return t;if(t.applyMatrix3(this.matrix),t.x<0||t.x>1)switch(this.wrapS){case vr:t.x=t.x-Math.floor(t.x);break;case Vn:t.x=t.x<0?0:1;break;case Mr:Math.abs(Math.floor(t.x)%2)===1?t.x=Math.ceil(t.x)-t.x:t.x=t.x-Math.floor(t.x);break}if(t.y<0||t.y>1)switch(this.wrapT){case vr:t.y=t.y-Math.floor(t.y);break;case Vn:t.y=t.y<0?0:1;break;case Mr:Math.abs(Math.floor(t.y)%2)===1?t.y=Math.ceil(t.y)-t.y:t.y=t.y-Math.floor(t.y);break}return this.flipY&&(t.y=1-t.y),t}set needsUpdate(t){t===!0&&(this.version++,this.source.needsUpdate=!0)}set needsPMREMUpdate(t){t===!0&&this.pmremVersion++}};Le.DEFAULT_IMAGE=null;Le.DEFAULT_MAPPING=Va;Le.DEFAULT_ANISOTROPY=1;var de=class i{constructor(t=0,e=0,n=0,s=1){i.prototype.isVector4=!0,this.x=t,this.y=e,this.z=n,this.w=s}get width(){return this.z}set width(t){this.z=t}get height(){return this.w}set height(t){this.w=t}set(t,e,n,s){return this.x=t,this.y=e,this.z=n,this.w=s,this}setScalar(t){return this.x=t,this.y=t,this.z=t,this.w=t,this}setX(t){return this.x=t,this}setY(t){return this.y=t,this}setZ(t){return this.z=t,this}setW(t){return this.w=t,this}setComponent(t,e){switch(t){case 0:this.x=e;break;case 1:this.y=e;break;case 2:this.z=e;break;case 3:this.w=e;break;default:throw new Error("index is out of range: "+t)}return this}getComponent(t){switch(t){case 0:return this.x;case 1:return this.y;case 2:return this.z;case 3:return this.w;default:throw new Error("index is out of range: "+t)}}clone(){return new this.constructor(this.x,this.y,this.z,this.w)}copy(t){return this.x=t.x,this.y=t.y,this.z=t.z,this.w=t.w!==void 0?t.w:1,this}add(t){return this.x+=t.x,this.y+=t.y,this.z+=t.z,this.w+=t.w,this}addScalar(t){return this.x+=t,this.y+=t,this.z+=t,this.w+=t,this}addVectors(t,e){return this.x=t.x+e.x,this.y=t.y+e.y,this.z=t.z+e.z,this.w=t.w+e.w,this}addScaledVector(t,e){return this.x+=t.x*e,this.y+=t.y*e,this.z+=t.z*e,this.w+=t.w*e,this}sub(t){return this.x-=t.x,this.y-=t.y,this.z-=t.z,this.w-=t.w,this}subScalar(t){return this.x-=t,this.y-=t,this.z-=t,this.w-=t,this}subVectors(t,e){return this.x=t.x-e.x,this.y=t.y-e.y,this.z=t.z-e.z,this.w=t.w-e.w,this}multiply(t){return this.x*=t.x,this.y*=t.y,this.z*=t.z,this.w*=t.w,this}multiplyScalar(t){return this.x*=t,this.y*=t,this.z*=t,this.w*=t,this}applyMatrix4(t){let e=this.x,n=this.y,s=this.z,r=this.w,o=t.elements;return this.x=o[0]*e+o[4]*n+o[8]*s+o[12]*r,this.y=o[1]*e+o[5]*n+o[9]*s+o[13]*r,this.z=o[2]*e+o[6]*n+o[10]*s+o[14]*r,this.w=o[3]*e+o[7]*n+o[11]*s+o[15]*r,this}divide(t){return this.x/=t.x,this.y/=t.y,this.z/=t.z,this.w/=t.w,this}divideScalar(t){return this.multiplyScalar(1/t)}setAxisAngleFromQuaternion(t){this.w=2*Math.acos(t.w);let e=Math.sqrt(1-t.w*t.w);return e<1e-4?(this.x=1,this.y=0,this.z=0):(this.x=t.x/e,this.y=t.y/e,this.z=t.z/e),this}setAxisAngleFromRotationMatrix(t){let e,n,s,r,c=t.elements,l=c[0],u=c[4],h=c[8],p=c[1],f=c[5],y=c[9],v=c[2],m=c[6],d=c[10];if(Math.abs(u-p)<.01&&Math.abs(h-v)<.01&&Math.abs(y-m)<.01){if(Math.abs(u+p)<.1&&Math.abs(h+v)<.1&&Math.abs(y+m)<.1&&Math.abs(l+f+d-3)<.1)return this.set(1,0,0,0),this;e=Math.PI;let x=(l+1)/2,_=(f+1)/2,E=(d+1)/2,T=(u+p)/4,A=(h+v)/4,I=(y+m)/4;return x>_&&x>E?x<.01?(n=0,s=.707106781,r=.707106781):(n=Math.sqrt(x),s=T/n,r=A/n):_>E?_<.01?(n=.707106781,s=0,r=.707106781):(s=Math.sqrt(_),n=T/s,r=I/s):E<.01?(n=.707106781,s=.707106781,r=0):(r=Math.sqrt(E),n=A/r,s=I/r),this.set(n,s,r,e),this}let g=Math.sqrt((m-y)*(m-y)+(h-v)*(h-v)+(p-u)*(p-u));return Math.abs(g)<.001&&(g=1),this.x=(m-y)/g,this.y=(h-v)/g,this.z=(p-u)/g,this.w=Math.acos((l+f+d-1)/2),this}setFromMatrixPosition(t){let e=t.elements;return this.x=e[12],this.y=e[13],this.z=e[14],this.w=e[15],this}min(t){return this.x=Math.min(this.x,t.x),this.y=Math.min(this.y,t.y),this.z=Math.min(this.z,t.z),this.w=Math.min(this.w,t.w),this}max(t){return this.x=Math.max(this.x,t.x),this.y=Math.max(this.y,t.y),this.z=Math.max(this.z,t.z),this.w=Math.max(this.w,t.w),this}clamp(t,e){return this.x=Yt(this.x,t.x,e.x),this.y=Yt(this.y,t.y,e.y),this.z=Yt(this.z,t.z,e.z),this.w=Yt(this.w,t.w,e.w),this}clampScalar(t,e){return this.x=Yt(this.x,t,e),this.y=Yt(this.y,t,e),this.z=Yt(this.z,t,e),this.w=Yt(this.w,t,e),this}clampLength(t,e){let n=this.length();return this.divideScalar(n||1).multiplyScalar(Yt(n,t,e))}floor(){return this.x=Math.floor(this.x),this.y=Math.floor(this.y),this.z=Math.floor(this.z),this.w=Math.floor(this.w),this}ceil(){return this.x=Math.ceil(this.x),this.y=Math.ceil(this.y),this.z=Math.ceil(this.z),this.w=Math.ceil(this.w),this}round(){return this.x=Math.round(this.x),this.y=Math.round(this.y),this.z=Math.round(this.z),this.w=Math.round(this.w),this}roundToZero(){return this.x=Math.trunc(this.x),this.y=Math.trunc(this.y),this.z=Math.trunc(this.z),this.w=Math.trunc(this.w),this}negate(){return this.x=-this.x,this.y=-this.y,this.z=-this.z,this.w=-this.w,this}dot(t){return this.x*t.x+this.y*t.y+this.z*t.z+this.w*t.w}lengthSq(){return this.x*this.x+this.y*this.y+this.z*this.z+this.w*this.w}length(){return Math.sqrt(this.x*this.x+this.y*this.y+this.z*this.z+this.w*this.w)}manhattanLength(){return Math.abs(this.x)+Math.abs(this.y)+Math.abs(this.z)+Math.abs(this.w)}normalize(){return this.divideScalar(this.length()||1)}setLength(t){return this.normalize().multiplyScalar(t)}lerp(t,e){return this.x+=(t.x-this.x)*e,this.y+=(t.y-this.y)*e,this.z+=(t.z-this.z)*e,this.w+=(t.w-this.w)*e,this}lerpVectors(t,e,n){return this.x=t.x+(e.x-t.x)*n,this.y=t.y+(e.y-t.y)*n,this.z=t.z+(e.z-t.z)*n,this.w=t.w+(e.w-t.w)*n,this}equals(t){return t.x===this.x&&t.y===this.y&&t.z===this.z&&t.w===this.w}fromArray(t,e=0){return this.x=t[e],this.y=t[e+1],this.z=t[e+2],this.w=t[e+3],this}toArray(t=[],e=0){return t[e]=this.x,t[e+1]=this.y,t[e+2]=this.z,t[e+3]=this.w,t}fromBufferAttribute(t,e){return this.x=t.getX(e),this.y=t.getY(e),this.z=t.getZ(e),this.w=t.getW(e),this}random(){return this.x=Math.random(),this.y=Math.random(),this.z=Math.random(),this.w=Math.random(),this}*[Symbol.iterator](){yield this.x,yield this.y,yield this.z,yield this.w}},Er=class extends bn{constructor(t=1,e=1,n={}){super(),n=Object.assign({generateMipmaps:!1,internalFormat:null,minFilter:je,depthBuffer:!0,stencilBuffer:!1,resolveDepthBuffer:!0,resolveStencilBuffer:!0,depthTexture:null,samples:0,count:1,depth:1,multiview:!1},n),this.isRenderTarget=!0,this.width=t,this.height=e,this.depth=n.depth,this.scissor=new de(0,0,t,e),this.scissorTest=!1,this.viewport=new de(0,0,t,e);let s={width:t,height:e,depth:n.depth},r=new Le(s);this.textures=[];let o=n.count;for(let a=0;a<o;a++)this.textures[a]=r.clone(),this.textures[a].isRenderTargetTexture=!0,this.textures[a].renderTarget=this;this._setTextureOptions(n),this.depthBuffer=n.depthBuffer,this.stencilBuffer=n.stencilBuffer,this.resolveDepthBuffer=n.resolveDepthBuffer,this.resolveStencilBuffer=n.resolveStencilBuffer,this._depthTexture=null,this.depthTexture=n.depthTexture,this.samples=n.samples,this.multiview=n.multiview}_setTextureOptions(t={}){let e={minFilter:je,generateMipmaps:!1,flipY:!1,internalFormat:null};t.mapping!==void 0&&(e.mapping=t.mapping),t.wrapS!==void 0&&(e.wrapS=t.wrapS),t.wrapT!==void 0&&(e.wrapT=t.wrapT),t.wrapR!==void 0&&(e.wrapR=t.wrapR),t.magFilter!==void 0&&(e.magFilter=t.magFilter),t.minFilter!==void 0&&(e.minFilter=t.minFilter),t.format!==void 0&&(e.format=t.format),t.type!==void 0&&(e.type=t.type),t.anisotropy!==void 0&&(e.anisotropy=t.anisotropy),t.colorSpace!==void 0&&(e.colorSpace=t.colorSpace),t.flipY!==void 0&&(e.flipY=t.flipY),t.generateMipmaps!==void 0&&(e.generateMipmaps=t.generateMipmaps),t.internalFormat!==void 0&&(e.internalFormat=t.internalFormat);for(let n=0;n<this.textures.length;n++)this.textures[n].setValues(e)}get texture(){return this.textures[0]}set texture(t){this.textures[0]=t}set depthTexture(t){this._depthTexture!==null&&(this._depthTexture.renderTarget=null),t!==null&&(t.renderTarget=this),this._depthTexture=t}get depthTexture(){return this._depthTexture}setSize(t,e,n=1){if(this.width!==t||this.height!==e||this.depth!==n){this.width=t,this.height=e,this.depth=n;for(let s=0,r=this.textures.length;s<r;s++)this.textures[s].image.width=t,this.textures[s].image.height=e,this.textures[s].image.depth=n,this.textures[s].isArrayTexture=this.textures[s].image.depth>1;this.dispose()}this.viewport.set(0,0,t,e),this.scissor.set(0,0,t,e)}clone(){return new this.constructor().copy(this)}copy(t){this.width=t.width,this.height=t.height,this.depth=t.depth,this.scissor.copy(t.scissor),this.scissorTest=t.scissorTest,this.viewport.copy(t.viewport),this.textures.length=0;for(let e=0,n=t.textures.length;e<n;e++){this.textures[e]=t.textures[e].clone(),this.textures[e].isRenderTargetTexture=!0,this.textures[e].renderTarget=this;let s=Object.assign({},t.textures[e].image);this.textures[e].source=new Bi(s)}return this.depthBuffer=t.depthBuffer,this.stencilBuffer=t.stencilBuffer,this.resolveDepthBuffer=t.resolveDepthBuffer,this.resolveStencilBuffer=t.resolveStencilBuffer,t.depthTexture!==null&&(this.depthTexture=t.depthTexture.clone()),this.samples=t.samples,this}dispose(){this.dispatchEvent({type:"dispose"})}},ln=class extends Er{constructor(t=1,e=1,n={}){super(t,e,n),this.isWebGLRenderTarget=!0}},gs=class extends Le{constructor(t=null,e=1,n=1,s=1){super(null),this.isDataArrayTexture=!0,this.image={data:t,width:e,height:n,depth:s},this.magFilter=Xe,this.minFilter=Xe,this.wrapR=Vn,this.generateMipmaps=!1,this.flipY=!1,this.unpackAlignment=1,this.layerUpdates=new Set}addLayerUpdate(t){this.layerUpdates.add(t)}clearLayerUpdates(){this.layerUpdates.clear()}};var wr=class extends Le{constructor(t=null,e=1,n=1,s=1){super(null),this.isData3DTexture=!0,this.image={data:t,width:e,height:n,depth:s},this.magFilter=Xe,this.minFilter=Xe,this.wrapR=Vn,this.generateMipmaps=!1,this.flipY=!1,this.unpackAlignment=1}};var Gn=class{constructor(t=new U(1/0,1/0,1/0),e=new U(-1/0,-1/0,-1/0)){this.isBox3=!0,this.min=t,this.max=e}set(t,e){return this.min.copy(t),this.max.copy(e),this}setFromArray(t){this.makeEmpty();for(let e=0,n=t.length;e<n;e+=3)this.expandByPoint(Je.fromArray(t,e));return this}setFromBufferAttribute(t){this.makeEmpty();for(let e=0,n=t.count;e<n;e++)this.expandByPoint(Je.fromBufferAttribute(t,e));return this}setFromPoints(t){this.makeEmpty();for(let e=0,n=t.length;e<n;e++)this.expandByPoint(t[e]);return this}setFromCenterAndSize(t,e){let n=Je.copy(e).multiplyScalar(.5);return this.min.copy(t).sub(n),this.max.copy(t).add(n),this}setFromObject(t,e=!1){return this.makeEmpty(),this.expandByObject(t,e)}clone(){return new this.constructor().copy(this)}copy(t){return this.min.copy(t.min),this.max.copy(t.max),this}makeEmpty(){return this.min.x=this.min.y=this.min.z=1/0,this.max.x=this.max.y=this.max.z=-1/0,this}isEmpty(){return this.max.x<this.min.x||this.max.y<this.min.y||this.max.z<this.min.z}getCenter(t){return this.isEmpty()?t.set(0,0,0):t.addVectors(this.min,this.max).multiplyScalar(.5)}getSize(t){return this.isEmpty()?t.set(0,0,0):t.subVectors(this.max,this.min)}expandByPoint(t){return this.min.min(t),this.max.max(t),this}expandByVector(t){return this.min.sub(t),this.max.add(t),this}expandByScalar(t){return this.min.addScalar(-t),this.max.addScalar(t),this}expandByObject(t,e=!1){t.updateWorldMatrix(!1,!1);let n=t.geometry;if(n!==void 0){let r=n.getAttribute("position");if(e===!0&&r!==void 0&&t.isInstancedMesh!==!0)for(let o=0,a=r.count;o<a;o++)t.isMesh===!0?t.getVertexPosition(o,Je):Je.fromBufferAttribute(r,o),Je.applyMatrix4(t.matrixWorld),this.expandByPoint(Je);else t.boundingBox!==void 0?(t.boundingBox===null&&t.computeBoundingBox(),$s.copy(t.boundingBox)):(n.boundingBox===null&&n.computeBoundingBox(),$s.copy(n.boundingBox)),$s.applyMatrix4(t.matrixWorld),this.union($s)}let s=t.children;for(let r=0,o=s.length;r<o;r++)this.expandByObject(s[r],e);return this}containsPoint(t){return t.x>=this.min.x&&t.x<=this.max.x&&t.y>=this.min.y&&t.y<=this.max.y&&t.z>=this.min.z&&t.z<=this.max.z}containsBox(t){return this.min.x<=t.min.x&&t.max.x<=this.max.x&&this.min.y<=t.min.y&&t.max.y<=this.max.y&&this.min.z<=t.min.z&&t.max.z<=this.max.z}getParameter(t,e){return e.set((t.x-this.min.x)/(this.max.x-this.min.x),(t.y-this.min.y)/(this.max.y-this.min.y),(t.z-this.min.z)/(this.max.z-this.min.z))}intersectsBox(t){return t.max.x>=this.min.x&&t.min.x<=this.max.x&&t.max.y>=this.min.y&&t.min.y<=this.max.y&&t.max.z>=this.min.z&&t.min.z<=this.max.z}intersectsSphere(t){return this.clampPoint(t.center,Je),Je.distanceToSquared(t.center)<=t.radius*t.radius}intersectsPlane(t){let e,n;return t.normal.x>0?(e=t.normal.x*this.min.x,n=t.normal.x*this.max.x):(e=t.normal.x*this.max.x,n=t.normal.x*this.min.x),t.normal.y>0?(e+=t.normal.y*this.min.y,n+=t.normal.y*this.max.y):(e+=t.normal.y*this.max.y,n+=t.normal.y*this.min.y),t.normal.z>0?(e+=t.normal.z*this.min.z,n+=t.normal.z*this.max.z):(e+=t.normal.z*this.max.z,n+=t.normal.z*this.min.z),e<=-t.constant&&n>=-t.constant}intersectsTriangle(t){if(this.isEmpty())return!1;this.getCenter(rs),Ks.subVectors(this.max,rs),Ti.subVectors(t.a,rs),Ei.subVectors(t.b,rs),wi.subVectors(t.c,rs),Un.subVectors(Ei,Ti),Nn.subVectors(wi,Ei),ei.subVectors(Ti,wi);let e=[0,-Un.z,Un.y,0,-Nn.z,Nn.y,0,-ei.z,ei.y,Un.z,0,-Un.x,Nn.z,0,-Nn.x,ei.z,0,-ei.x,-Un.y,Un.x,0,-Nn.y,Nn.x,0,-ei.y,ei.x,0];return!ea(e,Ti,Ei,wi,Ks)||(e=[1,0,0,0,1,0,0,0,1],!ea(e,Ti,Ei,wi,Ks))?!1:(Qs.crossVectors(Un,Nn),e=[Qs.x,Qs.y,Qs.z],ea(e,Ti,Ei,wi,Ks))}clampPoint(t,e){return e.copy(t).clamp(this.min,this.max)}distanceToPoint(t){return this.clampPoint(t,Je).distanceTo(t)}getBoundingSphere(t){return this.isEmpty()?t.makeEmpty():(this.getCenter(t.center),t.radius=this.getSize(Je).length()*.5),t}intersect(t){return this.min.max(t.min),this.max.min(t.max),this.isEmpty()&&this.makeEmpty(),this}union(t){return this.min.min(t.min),this.max.max(t.max),this}applyMatrix4(t){return this.isEmpty()?this:(gn[0].set(this.min.x,this.min.y,this.min.z).applyMatrix4(t),gn[1].set(this.min.x,this.min.y,this.max.z).applyMatrix4(t),gn[2].set(this.min.x,this.max.y,this.min.z).applyMatrix4(t),gn[3].set(this.min.x,this.max.y,this.max.z).applyMatrix4(t),gn[4].set(this.max.x,this.min.y,this.min.z).applyMatrix4(t),gn[5].set(this.max.x,this.min.y,this.max.z).applyMatrix4(t),gn[6].set(this.max.x,this.max.y,this.min.z).applyMatrix4(t),gn[7].set(this.max.x,this.max.y,this.max.z).applyMatrix4(t),this.setFromPoints(gn),this)}translate(t){return this.min.add(t),this.max.add(t),this}equals(t){return t.min.equals(this.min)&&t.max.equals(this.max)}toJSON(){return{min:this.min.toArray(),max:this.max.toArray()}}fromJSON(t){return this.min.fromArray(t.min),this.max.fromArray(t.max),this}},gn=[new U,new U,new U,new U,new U,new U,new U,new U],Je=new U,$s=new Gn,Ti=new U,Ei=new U,wi=new U,Un=new U,Nn=new U,ei=new U,rs=new U,Ks=new U,Qs=new U,ni=new U;function ea(i,t,e,n,s){for(let r=0,o=i.length-3;r<=o;r+=3){ni.fromArray(i,r);let a=s.x*Math.abs(ni.x)+s.y*Math.abs(ni.y)+s.z*Math.abs(ni.z),c=t.dot(ni),l=e.dot(ni),u=n.dot(ni);if(Math.max(-Math.max(c,l,u),Math.min(c,l,u))>a)return!1}return!0}var Qh=new Gn,os=new U,na=new U,zi=class{constructor(t=new U,e=-1){this.isSphere=!0,this.center=t,this.radius=e}set(t,e){return this.center.copy(t),this.radius=e,this}setFromPoints(t,e){let n=this.center;e!==void 0?n.copy(e):Qh.setFromPoints(t).getCenter(n);let s=0;for(let r=0,o=t.length;r<o;r++)s=Math.max(s,n.distanceToSquared(t[r]));return this.radius=Math.sqrt(s),this}copy(t){return this.center.copy(t.center),this.radius=t.radius,this}isEmpty(){return this.radius<0}makeEmpty(){return this.center.set(0,0,0),this.radius=-1,this}containsPoint(t){return t.distanceToSquared(this.center)<=this.radius*this.radius}distanceToPoint(t){return t.distanceTo(this.center)-this.radius}intersectsSphere(t){let e=this.radius+t.radius;return t.center.distanceToSquared(this.center)<=e*e}intersectsBox(t){return t.intersectsSphere(this)}intersectsPlane(t){return Math.abs(t.distanceToPoint(this.center))<=this.radius}clampPoint(t,e){let n=this.center.distanceToSquared(t);return e.copy(t),n>this.radius*this.radius&&(e.sub(this.center).normalize(),e.multiplyScalar(this.radius).add(this.center)),e}getBoundingBox(t){return this.isEmpty()?(t.makeEmpty(),t):(t.set(this.center,this.center),t.expandByScalar(this.radius),t)}applyMatrix4(t){return this.center.applyMatrix4(t),this.radius=this.radius*t.getMaxScaleOnAxis(),this}translate(t){return this.center.add(t),this}expandByPoint(t){if(this.isEmpty())return this.center.copy(t),this.radius=0,this;os.subVectors(t,this.center);let e=os.lengthSq();if(e>this.radius*this.radius){let n=Math.sqrt(e),s=(n-this.radius)*.5;this.center.addScaledVector(os,s/n),this.radius+=s}return this}union(t){return t.isEmpty()?this:this.isEmpty()?(this.copy(t),this):(this.center.equals(t.center)===!0?this.radius=Math.max(this.radius,t.radius):(na.subVectors(t.center,this.center).setLength(t.radius),this.expandByPoint(os.copy(t.center).add(na)),this.expandByPoint(os.copy(t.center).sub(na))),this)}equals(t){return t.center.equals(this.center)&&t.radius===this.radius}clone(){return new this.constructor().copy(this)}toJSON(){return{radius:this.radius,center:this.center.toArray()}}fromJSON(t){return this.radius=t.radius,this.center.fromArray(t.center),this}},_n=new U,ia=new U,js=new U,Fn=new U,sa=new U,tr=new U,ra=new U,_s=class{constructor(t=new U,e=new U(0,0,-1)){this.origin=t,this.direction=e}set(t,e){return this.origin.copy(t),this.direction.copy(e),this}copy(t){return this.origin.copy(t.origin),this.direction.copy(t.direction),this}at(t,e){return e.copy(this.origin).addScaledVector(this.direction,t)}lookAt(t){return this.direction.copy(t).sub(this.origin).normalize(),this}recast(t){return this.origin.copy(this.at(t,_n)),this}closestPointToPoint(t,e){e.subVectors(t,this.origin);let n=e.dot(this.direction);return n<0?e.copy(this.origin):e.copy(this.origin).addScaledVector(this.direction,n)}distanceToPoint(t){return Math.sqrt(this.distanceSqToPoint(t))}distanceSqToPoint(t){let e=_n.subVectors(t,this.origin).dot(this.direction);return e<0?this.origin.distanceToSquared(t):(_n.copy(this.origin).addScaledVector(this.direction,e),_n.distanceToSquared(t))}distanceSqToSegment(t,e,n,s){ia.copy(t).add(e).multiplyScalar(.5),js.copy(e).sub(t).normalize(),Fn.copy(this.origin).sub(ia);let r=t.distanceTo(e)*.5,o=-this.direction.dot(js),a=Fn.dot(this.direction),c=-Fn.dot(js),l=Fn.lengthSq(),u=Math.abs(1-o*o),h,p,f,y;if(u>0)if(h=o*c-a,p=o*a-c,y=r*u,h>=0)if(p>=-y)if(p<=y){let v=1/u;h*=v,p*=v,f=h*(h+o*p+2*a)+p*(o*h+p+2*c)+l}else p=r,h=Math.max(0,-(o*p+a)),f=-h*h+p*(p+2*c)+l;else p=-r,h=Math.max(0,-(o*p+a)),f=-h*h+p*(p+2*c)+l;else p<=-y?(h=Math.max(0,-(-o*r+a)),p=h>0?-r:Math.min(Math.max(-r,-c),r),f=-h*h+p*(p+2*c)+l):p<=y?(h=0,p=Math.min(Math.max(-r,-c),r),f=p*(p+2*c)+l):(h=Math.max(0,-(o*r+a)),p=h>0?r:Math.min(Math.max(-r,-c),r),f=-h*h+p*(p+2*c)+l);else p=o>0?-r:r,h=Math.max(0,-(o*p+a)),f=-h*h+p*(p+2*c)+l;return n&&n.copy(this.origin).addScaledVector(this.direction,h),s&&s.copy(ia).addScaledVector(js,p),f}intersectSphere(t,e){_n.subVectors(t.center,this.origin);let n=_n.dot(this.direction),s=_n.dot(_n)-n*n,r=t.radius*t.radius;if(s>r)return null;let o=Math.sqrt(r-s),a=n-o,c=n+o;return c<0?null:a<0?this.at(c,e):this.at(a,e)}intersectsSphere(t){return t.radius<0?!1:this.distanceSqToPoint(t.center)<=t.radius*t.radius}distanceToPlane(t){let e=t.normal.dot(this.direction);if(e===0)return t.distanceToPoint(this.origin)===0?0:null;let n=-(this.origin.dot(t.normal)+t.constant)/e;return n>=0?n:null}intersectPlane(t,e){let n=this.distanceToPlane(t);return n===null?null:this.at(n,e)}intersectsPlane(t){let e=t.distanceToPoint(this.origin);return e===0||t.normal.dot(this.direction)*e<0}intersectBox(t,e){let n,s,r,o,a,c,l=1/this.direction.x,u=1/this.direction.y,h=1/this.direction.z,p=this.origin;return l>=0?(n=(t.min.x-p.x)*l,s=(t.max.x-p.x)*l):(n=(t.max.x-p.x)*l,s=(t.min.x-p.x)*l),u>=0?(r=(t.min.y-p.y)*u,o=(t.max.y-p.y)*u):(r=(t.max.y-p.y)*u,o=(t.min.y-p.y)*u),n>o||r>s||((r>n||isNaN(n))&&(n=r),(o<s||isNaN(s))&&(s=o),h>=0?(a=(t.min.z-p.z)*h,c=(t.max.z-p.z)*h):(a=(t.max.z-p.z)*h,c=(t.min.z-p.z)*h),n>c||a>s)||((a>n||n!==n)&&(n=a),(c<s||s!==s)&&(s=c),s<0)?null:this.at(n>=0?n:s,e)}intersectsBox(t){return this.intersectBox(t,_n)!==null}intersectTriangle(t,e,n,s,r){sa.subVectors(e,t),tr.subVectors(n,t),ra.crossVectors(sa,tr);let o=this.direction.dot(ra),a;if(o>0){if(s)return null;a=1}else if(o<0)a=-1,o=-o;else return null;Fn.subVectors(this.origin,t);let c=a*this.direction.dot(tr.crossVectors(Fn,tr));if(c<0)return null;let l=a*this.direction.dot(sa.cross(Fn));if(l<0||c+l>o)return null;let u=-a*Fn.dot(ra);return u<0?null:this.at(u/o,r)}applyMatrix4(t){return this.origin.applyMatrix4(t),this.direction.transformDirection(t),this}equals(t){return t.origin.equals(this.origin)&&t.direction.equals(this.direction)}clone(){return new this.constructor().copy(this)}},re=class i{constructor(t,e,n,s,r,o,a,c,l,u,h,p,f,y,v,m){i.prototype.isMatrix4=!0,this.elements=[1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1],t!==void 0&&this.set(t,e,n,s,r,o,a,c,l,u,h,p,f,y,v,m)}set(t,e,n,s,r,o,a,c,l,u,h,p,f,y,v,m){let d=this.elements;return d[0]=t,d[4]=e,d[8]=n,d[12]=s,d[1]=r,d[5]=o,d[9]=a,d[13]=c,d[2]=l,d[6]=u,d[10]=h,d[14]=p,d[3]=f,d[7]=y,d[11]=v,d[15]=m,this}identity(){return this.set(1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1),this}clone(){return new i().fromArray(this.elements)}copy(t){let e=this.elements,n=t.elements;return e[0]=n[0],e[1]=n[1],e[2]=n[2],e[3]=n[3],e[4]=n[4],e[5]=n[5],e[6]=n[6],e[7]=n[7],e[8]=n[8],e[9]=n[9],e[10]=n[10],e[11]=n[11],e[12]=n[12],e[13]=n[13],e[14]=n[14],e[15]=n[15],this}copyPosition(t){let e=this.elements,n=t.elements;return e[12]=n[12],e[13]=n[13],e[14]=n[14],this}setFromMatrix3(t){let e=t.elements;return this.set(e[0],e[3],e[6],0,e[1],e[4],e[7],0,e[2],e[5],e[8],0,0,0,0,1),this}extractBasis(t,e,n){return t.setFromMatrixColumn(this,0),e.setFromMatrixColumn(this,1),n.setFromMatrixColumn(this,2),this}makeBasis(t,e,n){return this.set(t.x,e.x,n.x,0,t.y,e.y,n.y,0,t.z,e.z,n.z,0,0,0,0,1),this}extractRotation(t){let e=this.elements,n=t.elements,s=1/Ai.setFromMatrixColumn(t,0).length(),r=1/Ai.setFromMatrixColumn(t,1).length(),o=1/Ai.setFromMatrixColumn(t,2).length();return e[0]=n[0]*s,e[1]=n[1]*s,e[2]=n[2]*s,e[3]=0,e[4]=n[4]*r,e[5]=n[5]*r,e[6]=n[6]*r,e[7]=0,e[8]=n[8]*o,e[9]=n[9]*o,e[10]=n[10]*o,e[11]=0,e[12]=0,e[13]=0,e[14]=0,e[15]=1,this}makeRotationFromEuler(t){let e=this.elements,n=t.x,s=t.y,r=t.z,o=Math.cos(n),a=Math.sin(n),c=Math.cos(s),l=Math.sin(s),u=Math.cos(r),h=Math.sin(r);if(t.order==="XYZ"){let p=o*u,f=o*h,y=a*u,v=a*h;e[0]=c*u,e[4]=-c*h,e[8]=l,e[1]=f+y*l,e[5]=p-v*l,e[9]=-a*c,e[2]=v-p*l,e[6]=y+f*l,e[10]=o*c}else if(t.order==="YXZ"){let p=c*u,f=c*h,y=l*u,v=l*h;e[0]=p+v*a,e[4]=y*a-f,e[8]=o*l,e[1]=o*h,e[5]=o*u,e[9]=-a,e[2]=f*a-y,e[6]=v+p*a,e[10]=o*c}else if(t.order==="ZXY"){let p=c*u,f=c*h,y=l*u,v=l*h;e[0]=p-v*a,e[4]=-o*h,e[8]=y+f*a,e[1]=f+y*a,e[5]=o*u,e[9]=v-p*a,e[2]=-o*l,e[6]=a,e[10]=o*c}else if(t.order==="ZYX"){let p=o*u,f=o*h,y=a*u,v=a*h;e[0]=c*u,e[4]=y*l-f,e[8]=p*l+v,e[1]=c*h,e[5]=v*l+p,e[9]=f*l-y,e[2]=-l,e[6]=a*c,e[10]=o*c}else if(t.order==="YZX"){let p=o*c,f=o*l,y=a*c,v=a*l;e[0]=c*u,e[4]=v-p*h,e[8]=y*h+f,e[1]=h,e[5]=o*u,e[9]=-a*u,e[2]=-l*u,e[6]=f*h+y,e[10]=p-v*h}else if(t.order==="XZY"){let p=o*c,f=o*l,y=a*c,v=a*l;e[0]=c*u,e[4]=-h,e[8]=l*u,e[1]=p*h+v,e[5]=o*u,e[9]=f*h-y,e[2]=y*h-f,e[6]=a*u,e[10]=v*h+p}return e[3]=0,e[7]=0,e[11]=0,e[12]=0,e[13]=0,e[14]=0,e[15]=1,this}makeRotationFromQuaternion(t){return this.compose(jh,t,tu)}lookAt(t,e,n){let s=this.elements;return Fe.subVectors(t,e),Fe.lengthSq()===0&&(Fe.z=1),Fe.normalize(),On.crossVectors(n,Fe),On.lengthSq()===0&&(Math.abs(n.z)===1?Fe.x+=1e-4:Fe.z+=1e-4,Fe.normalize(),On.crossVectors(n,Fe)),On.normalize(),er.crossVectors(Fe,On),s[0]=On.x,s[4]=er.x,s[8]=Fe.x,s[1]=On.y,s[5]=er.y,s[9]=Fe.y,s[2]=On.z,s[6]=er.z,s[10]=Fe.z,this}multiply(t){return this.multiplyMatrices(this,t)}premultiply(t){return this.multiplyMatrices(t,this)}multiplyMatrices(t,e){let n=t.elements,s=e.elements,r=this.elements,o=n[0],a=n[4],c=n[8],l=n[12],u=n[1],h=n[5],p=n[9],f=n[13],y=n[2],v=n[6],m=n[10],d=n[14],g=n[3],x=n[7],_=n[11],E=n[15],T=s[0],A=s[4],I=s[8],b=s[12],S=s[1],R=s[5],N=s[9],L=s[13],z=s[2],F=s[6],B=s[10],G=s[14],H=s[3],it=s[7],Q=s[11],q=s[15];return r[0]=o*T+a*S+c*z+l*H,r[4]=o*A+a*R+c*F+l*it,r[8]=o*I+a*N+c*B+l*Q,r[12]=o*b+a*L+c*G+l*q,r[1]=u*T+h*S+p*z+f*H,r[5]=u*A+h*R+p*F+f*it,r[9]=u*I+h*N+p*B+f*Q,r[13]=u*b+h*L+p*G+f*q,r[2]=y*T+v*S+m*z+d*H,r[6]=y*A+v*R+m*F+d*it,r[10]=y*I+v*N+m*B+d*Q,r[14]=y*b+v*L+m*G+d*q,r[3]=g*T+x*S+_*z+E*H,r[7]=g*A+x*R+_*F+E*it,r[11]=g*I+x*N+_*B+E*Q,r[15]=g*b+x*L+_*G+E*q,this}multiplyScalar(t){let e=this.elements;return e[0]*=t,e[4]*=t,e[8]*=t,e[12]*=t,e[1]*=t,e[5]*=t,e[9]*=t,e[13]*=t,e[2]*=t,e[6]*=t,e[10]*=t,e[14]*=t,e[3]*=t,e[7]*=t,e[11]*=t,e[15]*=t,this}determinant(){let t=this.elements,e=t[0],n=t[4],s=t[8],r=t[12],o=t[1],a=t[5],c=t[9],l=t[13],u=t[2],h=t[6],p=t[10],f=t[14],y=t[3],v=t[7],m=t[11],d=t[15];return y*(+r*c*h-s*l*h-r*a*p+n*l*p+s*a*f-n*c*f)+v*(+e*c*f-e*l*p+r*o*p-s*o*f+s*l*u-r*c*u)+m*(+e*l*h-e*a*f-r*o*h+n*o*f+r*a*u-n*l*u)+d*(-s*a*u-e*c*h+e*a*p+s*o*h-n*o*p+n*c*u)}transpose(){let t=this.elements,e;return e=t[1],t[1]=t[4],t[4]=e,e=t[2],t[2]=t[8],t[8]=e,e=t[6],t[6]=t[9],t[9]=e,e=t[3],t[3]=t[12],t[12]=e,e=t[7],t[7]=t[13],t[13]=e,e=t[11],t[11]=t[14],t[14]=e,this}setPosition(t,e,n){let s=this.elements;return t.isVector3?(s[12]=t.x,s[13]=t.y,s[14]=t.z):(s[12]=t,s[13]=e,s[14]=n),this}invert(){let t=this.elements,e=t[0],n=t[1],s=t[2],r=t[3],o=t[4],a=t[5],c=t[6],l=t[7],u=t[8],h=t[9],p=t[10],f=t[11],y=t[12],v=t[13],m=t[14],d=t[15],g=h*m*l-v*p*l+v*c*f-a*m*f-h*c*d+a*p*d,x=y*p*l-u*m*l-y*c*f+o*m*f+u*c*d-o*p*d,_=u*v*l-y*h*l+y*a*f-o*v*f-u*a*d+o*h*d,E=y*h*c-u*v*c-y*a*p+o*v*p+u*a*m-o*h*m,T=e*g+n*x+s*_+r*E;if(T===0)return this.set(0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0);let A=1/T;return t[0]=g*A,t[1]=(v*p*r-h*m*r-v*s*f+n*m*f+h*s*d-n*p*d)*A,t[2]=(a*m*r-v*c*r+v*s*l-n*m*l-a*s*d+n*c*d)*A,t[3]=(h*c*r-a*p*r-h*s*l+n*p*l+a*s*f-n*c*f)*A,t[4]=x*A,t[5]=(u*m*r-y*p*r+y*s*f-e*m*f-u*s*d+e*p*d)*A,t[6]=(y*c*r-o*m*r-y*s*l+e*m*l+o*s*d-e*c*d)*A,t[7]=(o*p*r-u*c*r+u*s*l-e*p*l-o*s*f+e*c*f)*A,t[8]=_*A,t[9]=(y*h*r-u*v*r-y*n*f+e*v*f+u*n*d-e*h*d)*A,t[10]=(o*v*r-y*a*r+y*n*l-e*v*l-o*n*d+e*a*d)*A,t[11]=(u*a*r-o*h*r-u*n*l+e*h*l+o*n*f-e*a*f)*A,t[12]=E*A,t[13]=(u*v*s-y*h*s+y*n*p-e*v*p-u*n*m+e*h*m)*A,t[14]=(y*a*s-o*v*s-y*n*c+e*v*c+o*n*m-e*a*m)*A,t[15]=(o*h*s-u*a*s+u*n*c-e*h*c-o*n*p+e*a*p)*A,this}scale(t){let e=this.elements,n=t.x,s=t.y,r=t.z;return e[0]*=n,e[4]*=s,e[8]*=r,e[1]*=n,e[5]*=s,e[9]*=r,e[2]*=n,e[6]*=s,e[10]*=r,e[3]*=n,e[7]*=s,e[11]*=r,this}getMaxScaleOnAxis(){let t=this.elements,e=t[0]*t[0]+t[1]*t[1]+t[2]*t[2],n=t[4]*t[4]+t[5]*t[5]+t[6]*t[6],s=t[8]*t[8]+t[9]*t[9]+t[10]*t[10];return Math.sqrt(Math.max(e,n,s))}makeTranslation(t,e,n){return t.isVector3?this.set(1,0,0,t.x,0,1,0,t.y,0,0,1,t.z,0,0,0,1):this.set(1,0,0,t,0,1,0,e,0,0,1,n,0,0,0,1),this}makeRotationX(t){let e=Math.cos(t),n=Math.sin(t);return this.set(1,0,0,0,0,e,-n,0,0,n,e,0,0,0,0,1),this}makeRotationY(t){let e=Math.cos(t),n=Math.sin(t);return this.set(e,0,n,0,0,1,0,0,-n,0,e,0,0,0,0,1),this}makeRotationZ(t){let e=Math.cos(t),n=Math.sin(t);return this.set(e,-n,0,0,n,e,0,0,0,0,1,0,0,0,0,1),this}makeRotationAxis(t,e){let n=Math.cos(e),s=Math.sin(e),r=1-n,o=t.x,a=t.y,c=t.z,l=r*o,u=r*a;return this.set(l*o+n,l*a-s*c,l*c+s*a,0,l*a+s*c,u*a+n,u*c-s*o,0,l*c-s*a,u*c+s*o,r*c*c+n,0,0,0,0,1),this}makeScale(t,e,n){return this.set(t,0,0,0,0,e,0,0,0,0,n,0,0,0,0,1),this}makeShear(t,e,n,s,r,o){return this.set(1,n,r,0,t,1,o,0,e,s,1,0,0,0,0,1),this}compose(t,e,n){let s=this.elements,r=e._x,o=e._y,a=e._z,c=e._w,l=r+r,u=o+o,h=a+a,p=r*l,f=r*u,y=r*h,v=o*u,m=o*h,d=a*h,g=c*l,x=c*u,_=c*h,E=n.x,T=n.y,A=n.z;return s[0]=(1-(v+d))*E,s[1]=(f+_)*E,s[2]=(y-x)*E,s[3]=0,s[4]=(f-_)*T,s[5]=(1-(p+d))*T,s[6]=(m+g)*T,s[7]=0,s[8]=(y+x)*A,s[9]=(m-g)*A,s[10]=(1-(p+v))*A,s[11]=0,s[12]=t.x,s[13]=t.y,s[14]=t.z,s[15]=1,this}decompose(t,e,n){let s=this.elements,r=Ai.set(s[0],s[1],s[2]).length(),o=Ai.set(s[4],s[5],s[6]).length(),a=Ai.set(s[8],s[9],s[10]).length();this.determinant()<0&&(r=-r),t.x=s[12],t.y=s[13],t.z=s[14],$e.copy(this);let l=1/r,u=1/o,h=1/a;return $e.elements[0]*=l,$e.elements[1]*=l,$e.elements[2]*=l,$e.elements[4]*=u,$e.elements[5]*=u,$e.elements[6]*=u,$e.elements[8]*=h,$e.elements[9]*=h,$e.elements[10]*=h,e.setFromRotationMatrix($e),n.x=r,n.y=o,n.z=a,this}makePerspective(t,e,n,s,r,o,a=Qe,c=!1){let l=this.elements,u=2*r/(e-t),h=2*r/(n-s),p=(e+t)/(e-t),f=(n+s)/(n-s),y,v;if(c)y=r/(o-r),v=o*r/(o-r);else if(a===Qe)y=-(o+r)/(o-r),v=-2*o*r/(o-r);else if(a===ps)y=-o/(o-r),v=-o*r/(o-r);else throw new Error("THREE.Matrix4.makePerspective(): Invalid coordinate system: "+a);return l[0]=u,l[4]=0,l[8]=p,l[12]=0,l[1]=0,l[5]=h,l[9]=f,l[13]=0,l[2]=0,l[6]=0,l[10]=y,l[14]=v,l[3]=0,l[7]=0,l[11]=-1,l[15]=0,this}makeOrthographic(t,e,n,s,r,o,a=Qe,c=!1){let l=this.elements,u=2/(e-t),h=2/(n-s),p=-(e+t)/(e-t),f=-(n+s)/(n-s),y,v;if(c)y=1/(o-r),v=o/(o-r);else if(a===Qe)y=-2/(o-r),v=-(o+r)/(o-r);else if(a===ps)y=-1/(o-r),v=-r/(o-r);else throw new Error("THREE.Matrix4.makeOrthographic(): Invalid coordinate system: "+a);return l[0]=u,l[4]=0,l[8]=0,l[12]=p,l[1]=0,l[5]=h,l[9]=0,l[13]=f,l[2]=0,l[6]=0,l[10]=y,l[14]=v,l[3]=0,l[7]=0,l[11]=0,l[15]=1,this}equals(t){let e=this.elements,n=t.elements;for(let s=0;s<16;s++)if(e[s]!==n[s])return!1;return!0}fromArray(t,e=0){for(let n=0;n<16;n++)this.elements[n]=t[n+e];return this}toArray(t=[],e=0){let n=this.elements;return t[e]=n[0],t[e+1]=n[1],t[e+2]=n[2],t[e+3]=n[3],t[e+4]=n[4],t[e+5]=n[5],t[e+6]=n[6],t[e+7]=n[7],t[e+8]=n[8],t[e+9]=n[9],t[e+10]=n[10],t[e+11]=n[11],t[e+12]=n[12],t[e+13]=n[13],t[e+14]=n[14],t[e+15]=n[15],t}},Ai=new U,$e=new re,jh=new U(0,0,0),tu=new U(1,1,1),On=new U,er=new U,Fe=new U,Ul=new re,Nl=new tn,en=class i{constructor(t=0,e=0,n=0,s=i.DEFAULT_ORDER){this.isEuler=!0,this._x=t,this._y=e,this._z=n,this._order=s}get x(){return this._x}set x(t){this._x=t,this._onChangeCallback()}get y(){return this._y}set y(t){this._y=t,this._onChangeCallback()}get z(){return this._z}set z(t){this._z=t,this._onChangeCallback()}get order(){return this._order}set order(t){this._order=t,this._onChangeCallback()}set(t,e,n,s=this._order){return this._x=t,this._y=e,this._z=n,this._order=s,this._onChangeCallback(),this}clone(){return new this.constructor(this._x,this._y,this._z,this._order)}copy(t){return this._x=t._x,this._y=t._y,this._z=t._z,this._order=t._order,this._onChangeCallback(),this}setFromRotationMatrix(t,e=this._order,n=!0){let s=t.elements,r=s[0],o=s[4],a=s[8],c=s[1],l=s[5],u=s[9],h=s[2],p=s[6],f=s[10];switch(e){case"XYZ":this._y=Math.asin(Yt(a,-1,1)),Math.abs(a)<.9999999?(this._x=Math.atan2(-u,f),this._z=Math.atan2(-o,r)):(this._x=Math.atan2(p,l),this._z=0);break;case"YXZ":this._x=Math.asin(-Yt(u,-1,1)),Math.abs(u)<.9999999?(this._y=Math.atan2(a,f),this._z=Math.atan2(c,l)):(this._y=Math.atan2(-h,r),this._z=0);break;case"ZXY":this._x=Math.asin(Yt(p,-1,1)),Math.abs(p)<.9999999?(this._y=Math.atan2(-h,f),this._z=Math.atan2(-o,l)):(this._y=0,this._z=Math.atan2(c,r));break;case"ZYX":this._y=Math.asin(-Yt(h,-1,1)),Math.abs(h)<.9999999?(this._x=Math.atan2(p,f),this._z=Math.atan2(c,r)):(this._x=0,this._z=Math.atan2(-o,l));break;case"YZX":this._z=Math.asin(Yt(c,-1,1)),Math.abs(c)<.9999999?(this._x=Math.atan2(-u,l),this._y=Math.atan2(-h,r)):(this._x=0,this._y=Math.atan2(a,f));break;case"XZY":this._z=Math.asin(-Yt(o,-1,1)),Math.abs(o)<.9999999?(this._x=Math.atan2(p,l),this._y=Math.atan2(a,r)):(this._x=Math.atan2(-u,f),this._y=0);break;default:console.warn("THREE.Euler: .setFromRotationMatrix() encountered an unknown order: "+e)}return this._order=e,n===!0&&this._onChangeCallback(),this}setFromQuaternion(t,e,n){return Ul.makeRotationFromQuaternion(t),this.setFromRotationMatrix(Ul,e,n)}setFromVector3(t,e=this._order){return this.set(t.x,t.y,t.z,e)}reorder(t){return Nl.setFromEuler(this),this.setFromQuaternion(Nl,t)}equals(t){return t._x===this._x&&t._y===this._y&&t._z===this._z&&t._order===this._order}fromArray(t){return this._x=t[0],this._y=t[1],this._z=t[2],t[3]!==void 0&&(this._order=t[3]),this._onChangeCallback(),this}toArray(t=[],e=0){return t[e]=this._x,t[e+1]=this._y,t[e+2]=this._z,t[e+3]=this._order,t}_onChange(t){return this._onChangeCallback=t,this}_onChangeCallback(){}*[Symbol.iterator](){yield this._x,yield this._y,yield this._z,yield this._order}};en.DEFAULT_ORDER="XYZ";var ki=class{constructor(){this.mask=1}set(t){this.mask=(1<<t|0)>>>0}enable(t){this.mask|=1<<t|0}enableAll(){this.mask=-1}toggle(t){this.mask^=1<<t|0}disable(t){this.mask&=~(1<<t|0)}disableAll(){this.mask=0}test(t){return(this.mask&t.mask)!==0}isEnabled(t){return(this.mask&(1<<t|0))!==0}},eu=0,Fl=new U,Ci=new tn,xn=new re,nr=new U,as=new U,nu=new U,iu=new tn,Ol=new U(1,0,0),Bl=new U(0,1,0),zl=new U(0,0,1),kl={type:"added"},su={type:"removed"},Ri={type:"childadded",child:null},oa={type:"childremoved",child:null},ve=class i extends bn{constructor(){super(),this.isObject3D=!0,Object.defineProperty(this,"id",{value:eu++}),this.uuid=Ji(),this.name="",this.type="Object3D",this.parent=null,this.children=[],this.up=i.DEFAULT_UP.clone();let t=new U,e=new en,n=new tn,s=new U(1,1,1);function r(){n.setFromEuler(e,!1)}function o(){e.setFromQuaternion(n,void 0,!1)}e._onChange(r),n._onChange(o),Object.defineProperties(this,{position:{configurable:!0,enumerable:!0,value:t},rotation:{configurable:!0,enumerable:!0,value:e},quaternion:{configurable:!0,enumerable:!0,value:n},scale:{configurable:!0,enumerable:!0,value:s},modelViewMatrix:{value:new re},normalMatrix:{value:new Ht}}),this.matrix=new re,this.matrixWorld=new re,this.matrixAutoUpdate=i.DEFAULT_MATRIX_AUTO_UPDATE,this.matrixWorldAutoUpdate=i.DEFAULT_MATRIX_WORLD_AUTO_UPDATE,this.matrixWorldNeedsUpdate=!1,this.layers=new ki,this.visible=!0,this.castShadow=!1,this.receiveShadow=!1,this.frustumCulled=!0,this.renderOrder=0,this.animations=[],this.customDepthMaterial=void 0,this.customDistanceMaterial=void 0,this.userData={}}onBeforeShadow(){}onAfterShadow(){}onBeforeRender(){}onAfterRender(){}applyMatrix4(t){this.matrixAutoUpdate&&this.updateMatrix(),this.matrix.premultiply(t),this.matrix.decompose(this.position,this.quaternion,this.scale)}applyQuaternion(t){return this.quaternion.premultiply(t),this}setRotationFromAxisAngle(t,e){this.quaternion.setFromAxisAngle(t,e)}setRotationFromEuler(t){this.quaternion.setFromEuler(t,!0)}setRotationFromMatrix(t){this.quaternion.setFromRotationMatrix(t)}setRotationFromQuaternion(t){this.quaternion.copy(t)}rotateOnAxis(t,e){return Ci.setFromAxisAngle(t,e),this.quaternion.multiply(Ci),this}rotateOnWorldAxis(t,e){return Ci.setFromAxisAngle(t,e),this.quaternion.premultiply(Ci),this}rotateX(t){return this.rotateOnAxis(Ol,t)}rotateY(t){return this.rotateOnAxis(Bl,t)}rotateZ(t){return this.rotateOnAxis(zl,t)}translateOnAxis(t,e){return Fl.copy(t).applyQuaternion(this.quaternion),this.position.add(Fl.multiplyScalar(e)),this}translateX(t){return this.translateOnAxis(Ol,t)}translateY(t){return this.translateOnAxis(Bl,t)}translateZ(t){return this.translateOnAxis(zl,t)}localToWorld(t){return this.updateWorldMatrix(!0,!1),t.applyMatrix4(this.matrixWorld)}worldToLocal(t){return this.updateWorldMatrix(!0,!1),t.applyMatrix4(xn.copy(this.matrixWorld).invert())}lookAt(t,e,n){t.isVector3?nr.copy(t):nr.set(t,e,n);let s=this.parent;this.updateWorldMatrix(!0,!1),as.setFromMatrixPosition(this.matrixWorld),this.isCamera||this.isLight?xn.lookAt(as,nr,this.up):xn.lookAt(nr,as,this.up),this.quaternion.setFromRotationMatrix(xn),s&&(xn.extractRotation(s.matrixWorld),Ci.setFromRotationMatrix(xn),this.quaternion.premultiply(Ci.invert()))}add(t){if(arguments.length>1){for(let e=0;e<arguments.length;e++)this.add(arguments[e]);return this}return t===this?(console.error("THREE.Object3D.add: object can't be added as a child of itself.",t),this):(t&&t.isObject3D?(t.removeFromParent(),t.parent=this,this.children.push(t),t.dispatchEvent(kl),Ri.child=t,this.dispatchEvent(Ri),Ri.child=null):console.error("THREE.Object3D.add: object not an instance of THREE.Object3D.",t),this)}remove(t){if(arguments.length>1){for(let n=0;n<arguments.length;n++)this.remove(arguments[n]);return this}let e=this.children.indexOf(t);return e!==-1&&(t.parent=null,this.children.splice(e,1),t.dispatchEvent(su),oa.child=t,this.dispatchEvent(oa),oa.child=null),this}removeFromParent(){let t=this.parent;return t!==null&&t.remove(this),this}clear(){return this.remove(...this.children)}attach(t){return this.updateWorldMatrix(!0,!1),xn.copy(this.matrixWorld).invert(),t.parent!==null&&(t.parent.updateWorldMatrix(!0,!1),xn.multiply(t.parent.matrixWorld)),t.applyMatrix4(xn),t.removeFromParent(),t.parent=this,this.children.push(t),t.updateWorldMatrix(!1,!0),t.dispatchEvent(kl),Ri.child=t,this.dispatchEvent(Ri),Ri.child=null,this}getObjectById(t){return this.getObjectByProperty("id",t)}getObjectByName(t){return this.getObjectByProperty("name",t)}getObjectByProperty(t,e){if(this[t]===e)return this;for(let n=0,s=this.children.length;n<s;n++){let o=this.children[n].getObjectByProperty(t,e);if(o!==void 0)return o}}getObjectsByProperty(t,e,n=[]){this[t]===e&&n.push(this);let s=this.children;for(let r=0,o=s.length;r<o;r++)s[r].getObjectsByProperty(t,e,n);return n}getWorldPosition(t){return this.updateWorldMatrix(!0,!1),t.setFromMatrixPosition(this.matrixWorld)}getWorldQuaternion(t){return this.updateWorldMatrix(!0,!1),this.matrixWorld.decompose(as,t,nu),t}getWorldScale(t){return this.updateWorldMatrix(!0,!1),this.matrixWorld.decompose(as,iu,t),t}getWorldDirection(t){this.updateWorldMatrix(!0,!1);let e=this.matrixWorld.elements;return t.set(e[8],e[9],e[10]).normalize()}raycast(){}traverse(t){t(this);let e=this.children;for(let n=0,s=e.length;n<s;n++)e[n].traverse(t)}traverseVisible(t){if(this.visible===!1)return;t(this);let e=this.children;for(let n=0,s=e.length;n<s;n++)e[n].traverseVisible(t)}traverseAncestors(t){let e=this.parent;e!==null&&(t(e),e.traverseAncestors(t))}updateMatrix(){this.matrix.compose(this.position,this.quaternion,this.scale),this.matrixWorldNeedsUpdate=!0}updateMatrixWorld(t){this.matrixAutoUpdate&&this.updateMatrix(),(this.matrixWorldNeedsUpdate||t)&&(this.matrixWorldAutoUpdate===!0&&(this.parent===null?this.matrixWorld.copy(this.matrix):this.matrixWorld.multiplyMatrices(this.parent.matrixWorld,this.matrix)),this.matrixWorldNeedsUpdate=!1,t=!0);let e=this.children;for(let n=0,s=e.length;n<s;n++)e[n].updateMatrixWorld(t)}updateWorldMatrix(t,e){let n=this.parent;if(t===!0&&n!==null&&n.updateWorldMatrix(!0,!1),this.matrixAutoUpdate&&this.updateMatrix(),this.matrixWorldAutoUpdate===!0&&(this.parent===null?this.matrixWorld.copy(this.matrix):this.matrixWorld.multiplyMatrices(this.parent.matrixWorld,this.matrix)),e===!0){let s=this.children;for(let r=0,o=s.length;r<o;r++)s[r].updateWorldMatrix(!1,!0)}}toJSON(t){let e=t===void 0||typeof t=="string",n={};e&&(t={geometries:{},materials:{},textures:{},images:{},shapes:{},skeletons:{},animations:{},nodes:{}},n.metadata={version:4.7,type:"Object",generator:"Object3D.toJSON"});let s={};s.uuid=this.uuid,s.type=this.type,this.name!==""&&(s.name=this.name),this.castShadow===!0&&(s.castShadow=!0),this.receiveShadow===!0&&(s.receiveShadow=!0),this.visible===!1&&(s.visible=!1),this.frustumCulled===!1&&(s.frustumCulled=!1),this.renderOrder!==0&&(s.renderOrder=this.renderOrder),Object.keys(this.userData).length>0&&(s.userData=this.userData),s.layers=this.layers.mask,s.matrix=this.matrix.toArray(),s.up=this.up.toArray(),this.matrixAutoUpdate===!1&&(s.matrixAutoUpdate=!1),this.isInstancedMesh&&(s.type="InstancedMesh",s.count=this.count,s.instanceMatrix=this.instanceMatrix.toJSON(),this.instanceColor!==null&&(s.instanceColor=this.instanceColor.toJSON())),this.isBatchedMesh&&(s.type="BatchedMesh",s.perObjectFrustumCulled=this.perObjectFrustumCulled,s.sortObjects=this.sortObjects,s.drawRanges=this._drawRanges,s.reservedRanges=this._reservedRanges,s.geometryInfo=this._geometryInfo.map(a=>({...a,boundingBox:a.boundingBox?a.boundingBox.toJSON():void 0,boundingSphere:a.boundingSphere?a.boundingSphere.toJSON():void 0})),s.instanceInfo=this._instanceInfo.map(a=>({...a})),s.availableInstanceIds=this._availableInstanceIds.slice(),s.availableGeometryIds=this._availableGeometryIds.slice(),s.nextIndexStart=this._nextIndexStart,s.nextVertexStart=this._nextVertexStart,s.geometryCount=this._geometryCount,s.maxInstanceCount=this._maxInstanceCount,s.maxVertexCount=this._maxVertexCount,s.maxIndexCount=this._maxIndexCount,s.geometryInitialized=this._geometryInitialized,s.matricesTexture=this._matricesTexture.toJSON(t),s.indirectTexture=this._indirectTexture.toJSON(t),this._colorsTexture!==null&&(s.colorsTexture=this._colorsTexture.toJSON(t)),this.boundingSphere!==null&&(s.boundingSphere=this.boundingSphere.toJSON()),this.boundingBox!==null&&(s.boundingBox=this.boundingBox.toJSON()));function r(a,c){return a[c.uuid]===void 0&&(a[c.uuid]=c.toJSON(t)),c.uuid}if(this.isScene)this.background&&(this.background.isColor?s.background=this.background.toJSON():this.background.isTexture&&(s.background=this.background.toJSON(t).uuid)),this.environment&&this.environment.isTexture&&this.environment.isRenderTargetTexture!==!0&&(s.environment=this.environment.toJSON(t).uuid);else if(this.isMesh||this.isLine||this.isPoints){s.geometry=r(t.geometries,this.geometry);let a=this.geometry.parameters;if(a!==void 0&&a.shapes!==void 0){let c=a.shapes;if(Array.isArray(c))for(let l=0,u=c.length;l<u;l++){let h=c[l];r(t.shapes,h)}else r(t.shapes,c)}}if(this.isSkinnedMesh&&(s.bindMode=this.bindMode,s.bindMatrix=this.bindMatrix.toArray(),this.skeleton!==void 0&&(r(t.skeletons,this.skeleton),s.skeleton=this.skeleton.uuid)),this.material!==void 0)if(Array.isArray(this.material)){let a=[];for(let c=0,l=this.material.length;c<l;c++)a.push(r(t.materials,this.material[c]));s.material=a}else s.material=r(t.materials,this.material);if(this.children.length>0){s.children=[];for(let a=0;a<this.children.length;a++)s.children.push(this.children[a].toJSON(t).object)}if(this.animations.length>0){s.animations=[];for(let a=0;a<this.animations.length;a++){let c=this.animations[a];s.animations.push(r(t.animations,c))}}if(e){let a=o(t.geometries),c=o(t.materials),l=o(t.textures),u=o(t.images),h=o(t.shapes),p=o(t.skeletons),f=o(t.animations),y=o(t.nodes);a.length>0&&(n.geometries=a),c.length>0&&(n.materials=c),l.length>0&&(n.textures=l),u.length>0&&(n.images=u),h.length>0&&(n.shapes=h),p.length>0&&(n.skeletons=p),f.length>0&&(n.animations=f),y.length>0&&(n.nodes=y)}return n.object=s,n;function o(a){let c=[];for(let l in a){let u=a[l];delete u.metadata,c.push(u)}return c}}clone(t){return new this.constructor().copy(this,t)}copy(t,e=!0){if(this.name=t.name,this.up.copy(t.up),this.position.copy(t.position),this.rotation.order=t.rotation.order,this.quaternion.copy(t.quaternion),this.scale.copy(t.scale),this.matrix.copy(t.matrix),this.matrixWorld.copy(t.matrixWorld),this.matrixAutoUpdate=t.matrixAutoUpdate,this.matrixWorldAutoUpdate=t.matrixWorldAutoUpdate,this.matrixWorldNeedsUpdate=t.matrixWorldNeedsUpdate,this.layers.mask=t.layers.mask,this.visible=t.visible,this.castShadow=t.castShadow,this.receiveShadow=t.receiveShadow,this.frustumCulled=t.frustumCulled,this.renderOrder=t.renderOrder,this.animations=t.animations.slice(),this.userData=JSON.parse(JSON.stringify(t.userData)),e===!0)for(let n=0;n<t.children.length;n++){let s=t.children[n];this.add(s.clone())}return this}};ve.DEFAULT_UP=new U(0,1,0);ve.DEFAULT_MATRIX_AUTO_UPDATE=!0;ve.DEFAULT_MATRIX_WORLD_AUTO_UPDATE=!0;var Ke=new U,yn=new U,aa=new U,vn=new U,Ii=new U,Pi=new U,Vl=new U,la=new U,ca=new U,ha=new U,ua=new de,da=new de,fa=new de,kn=class i{constructor(t=new U,e=new U,n=new U){this.a=t,this.b=e,this.c=n}static getNormal(t,e,n,s){s.subVectors(n,e),Ke.subVectors(t,e),s.cross(Ke);let r=s.lengthSq();return r>0?s.multiplyScalar(1/Math.sqrt(r)):s.set(0,0,0)}static getBarycoord(t,e,n,s,r){Ke.subVectors(s,e),yn.subVectors(n,e),aa.subVectors(t,e);let o=Ke.dot(Ke),a=Ke.dot(yn),c=Ke.dot(aa),l=yn.dot(yn),u=yn.dot(aa),h=o*l-a*a;if(h===0)return r.set(0,0,0),null;let p=1/h,f=(l*c-a*u)*p,y=(o*u-a*c)*p;return r.set(1-f-y,y,f)}static containsPoint(t,e,n,s){return this.getBarycoord(t,e,n,s,vn)===null?!1:vn.x>=0&&vn.y>=0&&vn.x+vn.y<=1}static getInterpolation(t,e,n,s,r,o,a,c){return this.getBarycoord(t,e,n,s,vn)===null?(c.x=0,c.y=0,"z"in c&&(c.z=0),"w"in c&&(c.w=0),null):(c.setScalar(0),c.addScaledVector(r,vn.x),c.addScaledVector(o,vn.y),c.addScaledVector(a,vn.z),c)}static getInterpolatedAttribute(t,e,n,s,r,o){return ua.setScalar(0),da.setScalar(0),fa.setScalar(0),ua.fromBufferAttribute(t,e),da.fromBufferAttribute(t,n),fa.fromBufferAttribute(t,s),o.setScalar(0),o.addScaledVector(ua,r.x),o.addScaledVector(da,r.y),o.addScaledVector(fa,r.z),o}static isFrontFacing(t,e,n,s){return Ke.subVectors(n,e),yn.subVectors(t,e),Ke.cross(yn).dot(s)<0}set(t,e,n){return this.a.copy(t),this.b.copy(e),this.c.copy(n),this}setFromPointsAndIndices(t,e,n,s){return this.a.copy(t[e]),this.b.copy(t[n]),this.c.copy(t[s]),this}setFromAttributeAndIndices(t,e,n,s){return this.a.fromBufferAttribute(t,e),this.b.fromBufferAttribute(t,n),this.c.fromBufferAttribute(t,s),this}clone(){return new this.constructor().copy(this)}copy(t){return this.a.copy(t.a),this.b.copy(t.b),this.c.copy(t.c),this}getArea(){return Ke.subVectors(this.c,this.b),yn.subVectors(this.a,this.b),Ke.cross(yn).length()*.5}getMidpoint(t){return t.addVectors(this.a,this.b).add(this.c).multiplyScalar(1/3)}getNormal(t){return i.getNormal(this.a,this.b,this.c,t)}getPlane(t){return t.setFromCoplanarPoints(this.a,this.b,this.c)}getBarycoord(t,e){return i.getBarycoord(t,this.a,this.b,this.c,e)}getInterpolation(t,e,n,s,r){return i.getInterpolation(t,this.a,this.b,this.c,e,n,s,r)}containsPoint(t){return i.containsPoint(t,this.a,this.b,this.c)}isFrontFacing(t){return i.isFrontFacing(this.a,this.b,this.c,t)}intersectsBox(t){return t.intersectsTriangle(this)}closestPointToPoint(t,e){let n=this.a,s=this.b,r=this.c,o,a;Ii.subVectors(s,n),Pi.subVectors(r,n),la.subVectors(t,n);let c=Ii.dot(la),l=Pi.dot(la);if(c<=0&&l<=0)return e.copy(n);ca.subVectors(t,s);let u=Ii.dot(ca),h=Pi.dot(ca);if(u>=0&&h<=u)return e.copy(s);let p=c*h-u*l;if(p<=0&&c>=0&&u<=0)return o=c/(c-u),e.copy(n).addScaledVector(Ii,o);ha.subVectors(t,r);let f=Ii.dot(ha),y=Pi.dot(ha);if(y>=0&&f<=y)return e.copy(r);let v=f*l-c*y;if(v<=0&&l>=0&&y<=0)return a=l/(l-y),e.copy(n).addScaledVector(Pi,a);let m=u*y-f*h;if(m<=0&&h-u>=0&&f-y>=0)return Vl.subVectors(r,s),a=(h-u)/(h-u+(f-y)),e.copy(s).addScaledVector(Vl,a);let d=1/(m+v+p);return o=v*d,a=p*d,e.copy(n).addScaledVector(Ii,o).addScaledVector(Pi,a)}equals(t){return t.a.equals(this.a)&&t.b.equals(this.b)&&t.c.equals(this.c)}},Wc={aliceblue:15792383,antiquewhite:16444375,aqua:65535,aquamarine:8388564,azure:15794175,beige:16119260,bisque:16770244,black:0,blanchedalmond:16772045,blue:255,blueviolet:9055202,brown:10824234,burlywood:14596231,cadetblue:6266528,chartreuse:8388352,chocolate:13789470,coral:16744272,cornflowerblue:6591981,cornsilk:16775388,crimson:14423100,cyan:65535,darkblue:139,darkcyan:35723,darkgoldenrod:12092939,darkgray:11119017,darkgreen:25600,darkgrey:11119017,darkkhaki:12433259,darkmagenta:9109643,darkolivegreen:5597999,darkorange:16747520,darkorchid:10040012,darkred:9109504,darksalmon:15308410,darkseagreen:9419919,darkslateblue:4734347,darkslategray:3100495,darkslategrey:3100495,darkturquoise:52945,darkviolet:9699539,deeppink:16716947,deepskyblue:49151,dimgray:6908265,dimgrey:6908265,dodgerblue:2003199,firebrick:11674146,floralwhite:16775920,forestgreen:2263842,fuchsia:16711935,gainsboro:14474460,ghostwhite:16316671,gold:16766720,goldenrod:14329120,gray:8421504,green:32768,greenyellow:11403055,grey:8421504,honeydew:15794160,hotpink:16738740,indianred:13458524,indigo:4915330,ivory:16777200,khaki:15787660,lavender:15132410,lavenderblush:16773365,lawngreen:8190976,lemonchiffon:16775885,lightblue:11393254,lightcoral:15761536,lightcyan:14745599,lightgoldenrodyellow:16448210,lightgray:13882323,lightgreen:9498256,lightgrey:13882323,lightpink:16758465,lightsalmon:16752762,lightseagreen:2142890,lightskyblue:8900346,lightslategray:7833753,lightslategrey:7833753,lightsteelblue:11584734,lightyellow:16777184,lime:65280,limegreen:3329330,linen:16445670,magenta:16711935,maroon:8388608,mediumaquamarine:6737322,mediumblue:205,mediumorchid:12211667,mediumpurple:9662683,mediumseagreen:3978097,mediumslateblue:8087790,mediumspringgreen:64154,mediumturquoise:4772300,mediumvioletred:13047173,midnightblue:1644912,mintcream:16121850,mistyrose:16770273,moccasin:16770229,navajowhite:16768685,navy:128,oldlace:16643558,olive:8421376,olivedrab:7048739,orange:16753920,orangered:16729344,orchid:14315734,palegoldenrod:15657130,palegreen:10025880,paleturquoise:11529966,palevioletred:14381203,papayawhip:16773077,peachpuff:16767673,peru:13468991,pink:16761035,plum:14524637,powderblue:11591910,purple:8388736,rebeccapurple:6697881,red:16711680,rosybrown:12357519,royalblue:4286945,saddlebrown:9127187,salmon:16416882,sandybrown:16032864,seagreen:3050327,seashell:16774638,sienna:10506797,silver:12632256,skyblue:8900331,slateblue:6970061,slategray:7372944,slategrey:7372944,snow:16775930,springgreen:65407,steelblue:4620980,tan:13808780,teal:32896,thistle:14204888,tomato:16737095,turquoise:4251856,violet:15631086,wheat:16113331,white:16777215,whitesmoke:16119285,yellow:16776960,yellowgreen:10145074},Bn={h:0,s:0,l:0},ir={h:0,s:0,l:0};function pa(i,t,e){return e<0&&(e+=1),e>1&&(e-=1),e<1/6?i+(t-i)*6*e:e<1/2?t:e<2/3?i+(t-i)*6*(2/3-e):i}var Xt=class{constructor(t,e,n){return this.isColor=!0,this.r=1,this.g=1,this.b=1,this.set(t,e,n)}set(t,e,n){if(e===void 0&&n===void 0){let s=t;s&&s.isColor?this.copy(s):typeof s=="number"?this.setHex(s):typeof s=="string"&&this.setStyle(s)}else this.setRGB(t,e,n);return this}setScalar(t){return this.r=t,this.g=t,this.b=t,this}setHex(t,e=Me){return t=Math.floor(t),this.r=(t>>16&255)/255,this.g=(t>>8&255)/255,this.b=(t&255)/255,$t.colorSpaceToWorking(this,e),this}setRGB(t,e,n,s=$t.workingColorSpace){return this.r=t,this.g=e,this.b=n,$t.colorSpaceToWorking(this,s),this}setHSL(t,e,n,s=$t.workingColorSpace){if(t=Zh(t,1),e=Yt(e,0,1),n=Yt(n,0,1),e===0)this.r=this.g=this.b=n;else{let r=n<=.5?n*(1+e):n+e-n*e,o=2*n-r;this.r=pa(o,r,t+1/3),this.g=pa(o,r,t),this.b=pa(o,r,t-1/3)}return $t.colorSpaceToWorking(this,s),this}setStyle(t,e=Me){function n(r){r!==void 0&&parseFloat(r)<1&&console.warn("THREE.Color: Alpha component of "+t+" will be ignored.")}let s;if(s=/^(\w+)\(([^\)]*)\)/.exec(t)){let r,o=s[1],a=s[2];switch(o){case"rgb":case"rgba":if(r=/^\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*(?:,\s*(\d*\.?\d+)\s*)?$/.exec(a))return n(r[4]),this.setRGB(Math.min(255,parseInt(r[1],10))/255,Math.min(255,parseInt(r[2],10))/255,Math.min(255,parseInt(r[3],10))/255,e);if(r=/^\s*(\d+)\%\s*,\s*(\d+)\%\s*,\s*(\d+)\%\s*(?:,\s*(\d*\.?\d+)\s*)?$/.exec(a))return n(r[4]),this.setRGB(Math.min(100,parseInt(r[1],10))/100,Math.min(100,parseInt(r[2],10))/100,Math.min(100,parseInt(r[3],10))/100,e);break;case"hsl":case"hsla":if(r=/^\s*(\d*\.?\d+)\s*,\s*(\d*\.?\d+)\%\s*,\s*(\d*\.?\d+)\%\s*(?:,\s*(\d*\.?\d+)\s*)?$/.exec(a))return n(r[4]),this.setHSL(parseFloat(r[1])/360,parseFloat(r[2])/100,parseFloat(r[3])/100,e);break;default:console.warn("THREE.Color: Unknown color model "+t)}}else if(s=/^\#([A-Fa-f\d]+)$/.exec(t)){let r=s[1],o=r.length;if(o===3)return this.setRGB(parseInt(r.charAt(0),16)/15,parseInt(r.charAt(1),16)/15,parseInt(r.charAt(2),16)/15,e);if(o===6)return this.setHex(parseInt(r,16),e);console.warn("THREE.Color: Invalid hex color "+t)}else if(t&&t.length>0)return this.setColorName(t,e);return this}setColorName(t,e=Me){let n=Wc[t.toLowerCase()];return n!==void 0?this.setHex(n,e):console.warn("THREE.Color: Unknown color "+t),this}clone(){return new this.constructor(this.r,this.g,this.b)}copy(t){return this.r=t.r,this.g=t.g,this.b=t.b,this}copySRGBToLinear(t){return this.r=Mn(t.r),this.g=Mn(t.g),this.b=Mn(t.b),this}copyLinearToSRGB(t){return this.r=Ni(t.r),this.g=Ni(t.g),this.b=Ni(t.b),this}convertSRGBToLinear(){return this.copySRGBToLinear(this),this}convertLinearToSRGB(){return this.copyLinearToSRGB(this),this}getHex(t=Me){return $t.workingToColorSpace(be.copy(this),t),Math.round(Yt(be.r*255,0,255))*65536+Math.round(Yt(be.g*255,0,255))*256+Math.round(Yt(be.b*255,0,255))}getHexString(t=Me){return("000000"+this.getHex(t).toString(16)).slice(-6)}getHSL(t,e=$t.workingColorSpace){$t.workingToColorSpace(be.copy(this),e);let n=be.r,s=be.g,r=be.b,o=Math.max(n,s,r),a=Math.min(n,s,r),c,l,u=(a+o)/2;if(a===o)c=0,l=0;else{let h=o-a;switch(l=u<=.5?h/(o+a):h/(2-o-a),o){case n:c=(s-r)/h+(s<r?6:0);break;case s:c=(r-n)/h+2;break;case r:c=(n-s)/h+4;break}c/=6}return t.h=c,t.s=l,t.l=u,t}getRGB(t,e=$t.workingColorSpace){return $t.workingToColorSpace(be.copy(this),e),t.r=be.r,t.g=be.g,t.b=be.b,t}getStyle(t=Me){$t.workingToColorSpace(be.copy(this),t);let e=be.r,n=be.g,s=be.b;return t!==Me?`color(${t} ${e.toFixed(3)} ${n.toFixed(3)} ${s.toFixed(3)})`:`rgb(${Math.round(e*255)},${Math.round(n*255)},${Math.round(s*255)})`}offsetHSL(t,e,n){return this.getHSL(Bn),this.setHSL(Bn.h+t,Bn.s+e,Bn.l+n)}add(t){return this.r+=t.r,this.g+=t.g,this.b+=t.b,this}addColors(t,e){return this.r=t.r+e.r,this.g=t.g+e.g,this.b=t.b+e.b,this}addScalar(t){return this.r+=t,this.g+=t,this.b+=t,this}sub(t){return this.r=Math.max(0,this.r-t.r),this.g=Math.max(0,this.g-t.g),this.b=Math.max(0,this.b-t.b),this}multiply(t){return this.r*=t.r,this.g*=t.g,this.b*=t.b,this}multiplyScalar(t){return this.r*=t,this.g*=t,this.b*=t,this}lerp(t,e){return this.r+=(t.r-this.r)*e,this.g+=(t.g-this.g)*e,this.b+=(t.b-this.b)*e,this}lerpColors(t,e,n){return this.r=t.r+(e.r-t.r)*n,this.g=t.g+(e.g-t.g)*n,this.b=t.b+(e.b-t.b)*n,this}lerpHSL(t,e){this.getHSL(Bn),t.getHSL(ir);let n=$o(Bn.h,ir.h,e),s=$o(Bn.s,ir.s,e),r=$o(Bn.l,ir.l,e);return this.setHSL(n,s,r),this}setFromVector3(t){return this.r=t.x,this.g=t.y,this.b=t.z,this}applyMatrix3(t){let e=this.r,n=this.g,s=this.b,r=t.elements;return this.r=r[0]*e+r[3]*n+r[6]*s,this.g=r[1]*e+r[4]*n+r[7]*s,this.b=r[2]*e+r[5]*n+r[8]*s,this}equals(t){return t.r===this.r&&t.g===this.g&&t.b===this.b}fromArray(t,e=0){return this.r=t[e],this.g=t[e+1],this.b=t[e+2],this}toArray(t=[],e=0){return t[e]=this.r,t[e+1]=this.g,t[e+2]=this.b,t}fromBufferAttribute(t,e){return this.r=t.getX(e),this.g=t.getY(e),this.b=t.getZ(e),this}toJSON(){return this.getHex()}*[Symbol.iterator](){yield this.r,yield this.g,yield this.b}},be=new Xt;Xt.NAMES=Wc;var ru=0,Wn=class extends bn{constructor(){super(),this.isMaterial=!0,Object.defineProperty(this,"id",{value:ru++}),this.uuid=Ji(),this.name="",this.type="Material",this.blending=ai,this.side=Sn,this.vertexColors=!1,this.opacity=1,this.transparent=!1,this.alphaHash=!1,this.blendSrc=xr,this.blendDst=yr,this.blendEquation=Hn,this.blendSrcAlpha=null,this.blendDstAlpha=null,this.blendEquationAlpha=null,this.blendColor=new Xt(0,0,0),this.blendAlpha=0,this.depthFunc=li,this.depthTest=!0,this.depthWrite=!0,this.stencilWriteMask=255,this.stencilFunc=Ea,this.stencilRef=0,this.stencilFuncMask=255,this.stencilFail=ri,this.stencilZFail=ri,this.stencilZPass=ri,this.stencilWrite=!1,this.clippingPlanes=null,this.clipIntersection=!1,this.clipShadows=!1,this.shadowSide=null,this.colorWrite=!0,this.precision=null,this.polygonOffset=!1,this.polygonOffsetFactor=0,this.polygonOffsetUnits=0,this.dithering=!1,this.alphaToCoverage=!1,this.premultipliedAlpha=!1,this.forceSinglePass=!1,this.allowOverride=!0,this.visible=!0,this.toneMapped=!0,this.userData={},this.version=0,this._alphaTest=0}get alphaTest(){return this._alphaTest}set alphaTest(t){this._alphaTest>0!=t>0&&this.version++,this._alphaTest=t}onBeforeRender(){}onBeforeCompile(){}customProgramCacheKey(){return this.onBeforeCompile.toString()}setValues(t){if(t!==void 0)for(let e in t){let n=t[e];if(n===void 0){console.warn(`THREE.Material: parameter '${e}' has value of undefined.`);continue}let s=this[e];if(s===void 0){console.warn(`THREE.Material: '${e}' is not a property of THREE.${this.type}.`);continue}s&&s.isColor?s.set(n):s&&s.isVector3&&n&&n.isVector3?s.copy(n):this[e]=n}}toJSON(t){let e=t===void 0||typeof t=="string";e&&(t={textures:{},images:{}});let n={metadata:{version:4.7,type:"Material",generator:"Material.toJSON"}};n.uuid=this.uuid,n.type=this.type,this.name!==""&&(n.name=this.name),this.color&&this.color.isColor&&(n.color=this.color.getHex()),this.roughness!==void 0&&(n.roughness=this.roughness),this.metalness!==void 0&&(n.metalness=this.metalness),this.sheen!==void 0&&(n.sheen=this.sheen),this.sheenColor&&this.sheenColor.isColor&&(n.sheenColor=this.sheenColor.getHex()),this.sheenRoughness!==void 0&&(n.sheenRoughness=this.sheenRoughness),this.emissive&&this.emissive.isColor&&(n.emissive=this.emissive.getHex()),this.emissiveIntensity!==void 0&&this.emissiveIntensity!==1&&(n.emissiveIntensity=this.emissiveIntensity),this.specular&&this.specular.isColor&&(n.specular=this.specular.getHex()),this.specularIntensity!==void 0&&(n.specularIntensity=this.specularIntensity),this.specularColor&&this.specularColor.isColor&&(n.specularColor=this.specularColor.getHex()),this.shininess!==void 0&&(n.shininess=this.shininess),this.clearcoat!==void 0&&(n.clearcoat=this.clearcoat),this.clearcoatRoughness!==void 0&&(n.clearcoatRoughness=this.clearcoatRoughness),this.clearcoatMap&&this.clearcoatMap.isTexture&&(n.clearcoatMap=this.clearcoatMap.toJSON(t).uuid),this.clearcoatRoughnessMap&&this.clearcoatRoughnessMap.isTexture&&(n.clearcoatRoughnessMap=this.clearcoatRoughnessMap.toJSON(t).uuid),this.clearcoatNormalMap&&this.clearcoatNormalMap.isTexture&&(n.clearcoatNormalMap=this.clearcoatNormalMap.toJSON(t).uuid,n.clearcoatNormalScale=this.clearcoatNormalScale.toArray()),this.sheenColorMap&&this.sheenColorMap.isTexture&&(n.sheenColorMap=this.sheenColorMap.toJSON(t).uuid),this.sheenRoughnessMap&&this.sheenRoughnessMap.isTexture&&(n.sheenRoughnessMap=this.sheenRoughnessMap.toJSON(t).uuid),this.dispersion!==void 0&&(n.dispersion=this.dispersion),this.iridescence!==void 0&&(n.iridescence=this.iridescence),this.iridescenceIOR!==void 0&&(n.iridescenceIOR=this.iridescenceIOR),this.iridescenceThicknessRange!==void 0&&(n.iridescenceThicknessRange=this.iridescenceThicknessRange),this.iridescenceMap&&this.iridescenceMap.isTexture&&(n.iridescenceMap=this.iridescenceMap.toJSON(t).uuid),this.iridescenceThicknessMap&&this.iridescenceThicknessMap.isTexture&&(n.iridescenceThicknessMap=this.iridescenceThicknessMap.toJSON(t).uuid),this.anisotropy!==void 0&&(n.anisotropy=this.anisotropy),this.anisotropyRotation!==void 0&&(n.anisotropyRotation=this.anisotropyRotation),this.anisotropyMap&&this.anisotropyMap.isTexture&&(n.anisotropyMap=this.anisotropyMap.toJSON(t).uuid),this.map&&this.map.isTexture&&(n.map=this.map.toJSON(t).uuid),this.matcap&&this.matcap.isTexture&&(n.matcap=this.matcap.toJSON(t).uuid),this.alphaMap&&this.alphaMap.isTexture&&(n.alphaMap=this.alphaMap.toJSON(t).uuid),this.lightMap&&this.lightMap.isTexture&&(n.lightMap=this.lightMap.toJSON(t).uuid,n.lightMapIntensity=this.lightMapIntensity),this.aoMap&&this.aoMap.isTexture&&(n.aoMap=this.aoMap.toJSON(t).uuid,n.aoMapIntensity=this.aoMapIntensity),this.bumpMap&&this.bumpMap.isTexture&&(n.bumpMap=this.bumpMap.toJSON(t).uuid,n.bumpScale=this.bumpScale),this.normalMap&&this.normalMap.isTexture&&(n.normalMap=this.normalMap.toJSON(t).uuid,n.normalMapType=this.normalMapType,n.normalScale=this.normalScale.toArray()),this.displacementMap&&this.displacementMap.isTexture&&(n.displacementMap=this.displacementMap.toJSON(t).uuid,n.displacementScale=this.displacementScale,n.displacementBias=this.displacementBias),this.roughnessMap&&this.roughnessMap.isTexture&&(n.roughnessMap=this.roughnessMap.toJSON(t).uuid),this.metalnessMap&&this.metalnessMap.isTexture&&(n.metalnessMap=this.metalnessMap.toJSON(t).uuid),this.emissiveMap&&this.emissiveMap.isTexture&&(n.emissiveMap=this.emissiveMap.toJSON(t).uuid),this.specularMap&&this.specularMap.isTexture&&(n.specularMap=this.specularMap.toJSON(t).uuid),this.specularIntensityMap&&this.specularIntensityMap.isTexture&&(n.specularIntensityMap=this.specularIntensityMap.toJSON(t).uuid),this.specularColorMap&&this.specularColorMap.isTexture&&(n.specularColorMap=this.specularColorMap.toJSON(t).uuid),this.envMap&&this.envMap.isTexture&&(n.envMap=this.envMap.toJSON(t).uuid,this.combine!==void 0&&(n.combine=this.combine)),this.envMapRotation!==void 0&&(n.envMapRotation=this.envMapRotation.toArray()),this.envMapIntensity!==void 0&&(n.envMapIntensity=this.envMapIntensity),this.reflectivity!==void 0&&(n.reflectivity=this.reflectivity),this.refractionRatio!==void 0&&(n.refractionRatio=this.refractionRatio),this.gradientMap&&this.gradientMap.isTexture&&(n.gradientMap=this.gradientMap.toJSON(t).uuid),this.transmission!==void 0&&(n.transmission=this.transmission),this.transmissionMap&&this.transmissionMap.isTexture&&(n.transmissionMap=this.transmissionMap.toJSON(t).uuid),this.thickness!==void 0&&(n.thickness=this.thickness),this.thicknessMap&&this.thicknessMap.isTexture&&(n.thicknessMap=this.thicknessMap.toJSON(t).uuid),this.attenuationDistance!==void 0&&this.attenuationDistance!==1/0&&(n.attenuationDistance=this.attenuationDistance),this.attenuationColor!==void 0&&(n.attenuationColor=this.attenuationColor.getHex()),this.size!==void 0&&(n.size=this.size),this.shadowSide!==null&&(n.shadowSide=this.shadowSide),this.sizeAttenuation!==void 0&&(n.sizeAttenuation=this.sizeAttenuation),this.blending!==ai&&(n.blending=this.blending),this.side!==Sn&&(n.side=this.side),this.vertexColors===!0&&(n.vertexColors=!0),this.opacity<1&&(n.opacity=this.opacity),this.transparent===!0&&(n.transparent=!0),this.blendSrc!==xr&&(n.blendSrc=this.blendSrc),this.blendDst!==yr&&(n.blendDst=this.blendDst),this.blendEquation!==Hn&&(n.blendEquation=this.blendEquation),this.blendSrcAlpha!==null&&(n.blendSrcAlpha=this.blendSrcAlpha),this.blendDstAlpha!==null&&(n.blendDstAlpha=this.blendDstAlpha),this.blendEquationAlpha!==null&&(n.blendEquationAlpha=this.blendEquationAlpha),this.blendColor&&this.blendColor.isColor&&(n.blendColor=this.blendColor.getHex()),this.blendAlpha!==0&&(n.blendAlpha=this.blendAlpha),this.depthFunc!==li&&(n.depthFunc=this.depthFunc),this.depthTest===!1&&(n.depthTest=this.depthTest),this.depthWrite===!1&&(n.depthWrite=this.depthWrite),this.colorWrite===!1&&(n.colorWrite=this.colorWrite),this.stencilWriteMask!==255&&(n.stencilWriteMask=this.stencilWriteMask),this.stencilFunc!==Ea&&(n.stencilFunc=this.stencilFunc),this.stencilRef!==0&&(n.stencilRef=this.stencilRef),this.stencilFuncMask!==255&&(n.stencilFuncMask=this.stencilFuncMask),this.stencilFail!==ri&&(n.stencilFail=this.stencilFail),this.stencilZFail!==ri&&(n.stencilZFail=this.stencilZFail),this.stencilZPass!==ri&&(n.stencilZPass=this.stencilZPass),this.stencilWrite===!0&&(n.stencilWrite=this.stencilWrite),this.rotation!==void 0&&this.rotation!==0&&(n.rotation=this.rotation),this.polygonOffset===!0&&(n.polygonOffset=!0),this.polygonOffsetFactor!==0&&(n.polygonOffsetFactor=this.polygonOffsetFactor),this.polygonOffsetUnits!==0&&(n.polygonOffsetUnits=this.polygonOffsetUnits),this.linewidth!==void 0&&this.linewidth!==1&&(n.linewidth=this.linewidth),this.dashSize!==void 0&&(n.dashSize=this.dashSize),this.gapSize!==void 0&&(n.gapSize=this.gapSize),this.scale!==void 0&&(n.scale=this.scale),this.dithering===!0&&(n.dithering=!0),this.alphaTest>0&&(n.alphaTest=this.alphaTest),this.alphaHash===!0&&(n.alphaHash=!0),this.alphaToCoverage===!0&&(n.alphaToCoverage=!0),this.premultipliedAlpha===!0&&(n.premultipliedAlpha=!0),this.forceSinglePass===!0&&(n.forceSinglePass=!0),this.wireframe===!0&&(n.wireframe=!0),this.wireframeLinewidth>1&&(n.wireframeLinewidth=this.wireframeLinewidth),this.wireframeLinecap!=="round"&&(n.wireframeLinecap=this.wireframeLinecap),this.wireframeLinejoin!=="round"&&(n.wireframeLinejoin=this.wireframeLinejoin),this.flatShading===!0&&(n.flatShading=!0),this.visible===!1&&(n.visible=!1),this.toneMapped===!1&&(n.toneMapped=!1),this.fog===!1&&(n.fog=!1),Object.keys(this.userData).length>0&&(n.userData=this.userData);function s(r){let o=[];for(let a in r){let c=r[a];delete c.metadata,o.push(c)}return o}if(e){let r=s(t.textures),o=s(t.images);r.length>0&&(n.textures=r),o.length>0&&(n.images=o)}return n}clone(){return new this.constructor().copy(this)}copy(t){this.name=t.name,this.blending=t.blending,this.side=t.side,this.vertexColors=t.vertexColors,this.opacity=t.opacity,this.transparent=t.transparent,this.blendSrc=t.blendSrc,this.blendDst=t.blendDst,this.blendEquation=t.blendEquation,this.blendSrcAlpha=t.blendSrcAlpha,this.blendDstAlpha=t.blendDstAlpha,this.blendEquationAlpha=t.blendEquationAlpha,this.blendColor.copy(t.blendColor),this.blendAlpha=t.blendAlpha,this.depthFunc=t.depthFunc,this.depthTest=t.depthTest,this.depthWrite=t.depthWrite,this.stencilWriteMask=t.stencilWriteMask,this.stencilFunc=t.stencilFunc,this.stencilRef=t.stencilRef,this.stencilFuncMask=t.stencilFuncMask,this.stencilFail=t.stencilFail,this.stencilZFail=t.stencilZFail,this.stencilZPass=t.stencilZPass,this.stencilWrite=t.stencilWrite;let e=t.clippingPlanes,n=null;if(e!==null){let s=e.length;n=new Array(s);for(let r=0;r!==s;++r)n[r]=e[r].clone()}return this.clippingPlanes=n,this.clipIntersection=t.clipIntersection,this.clipShadows=t.clipShadows,this.shadowSide=t.shadowSide,this.colorWrite=t.colorWrite,this.precision=t.precision,this.polygonOffset=t.polygonOffset,this.polygonOffsetFactor=t.polygonOffsetFactor,this.polygonOffsetUnits=t.polygonOffsetUnits,this.dithering=t.dithering,this.alphaTest=t.alphaTest,this.alphaHash=t.alphaHash,this.alphaToCoverage=t.alphaToCoverage,this.premultipliedAlpha=t.premultipliedAlpha,this.forceSinglePass=t.forceSinglePass,this.visible=t.visible,this.toneMapped=t.toneMapped,this.userData=JSON.parse(JSON.stringify(t.userData)),this}dispose(){this.dispatchEvent({type:"dispose"})}set needsUpdate(t){t===!0&&this.version++}},Tn=class extends Wn{constructor(t){super(),this.isMeshBasicMaterial=!0,this.type="MeshBasicMaterial",this.color=new Xt(16777215),this.map=null,this.lightMap=null,this.lightMapIntensity=1,this.aoMap=null,this.aoMapIntensity=1,this.specularMap=null,this.alphaMap=null,this.envMap=null,this.envMapRotation=new en,this.combine=ka,this.reflectivity=1,this.refractionRatio=.98,this.wireframe=!1,this.wireframeLinewidth=1,this.wireframeLinecap="round",this.wireframeLinejoin="round",this.fog=!0,this.setValues(t)}copy(t){return super.copy(t),this.color.copy(t.color),this.map=t.map,this.lightMap=t.lightMap,this.lightMapIntensity=t.lightMapIntensity,this.aoMap=t.aoMap,this.aoMapIntensity=t.aoMapIntensity,this.specularMap=t.specularMap,this.alphaMap=t.alphaMap,this.envMap=t.envMap,this.envMapRotation.copy(t.envMapRotation),this.combine=t.combine,this.reflectivity=t.reflectivity,this.refractionRatio=t.refractionRatio,this.wireframe=t.wireframe,this.wireframeLinewidth=t.wireframeLinewidth,this.wireframeLinecap=t.wireframeLinecap,this.wireframeLinejoin=t.wireframeLinejoin,this.fog=t.fog,this}};var me=new U,sr=new gt,ou=0,Be=class{constructor(t,e,n=!1){if(Array.isArray(t))throw new TypeError("THREE.BufferAttribute: array should be a Typed Array.");this.isBufferAttribute=!0,Object.defineProperty(this,"id",{value:ou++}),this.name="",this.array=t,this.itemSize=e,this.count=t!==void 0?t.length/e:0,this.normalized=n,this.usage=wa,this.updateRanges=[],this.gpuType=un,this.version=0}onUploadCallback(){}set needsUpdate(t){t===!0&&this.version++}setUsage(t){return this.usage=t,this}addUpdateRange(t,e){this.updateRanges.push({start:t,count:e})}clearUpdateRanges(){this.updateRanges.length=0}copy(t){return this.name=t.name,this.array=new t.array.constructor(t.array),this.itemSize=t.itemSize,this.count=t.count,this.normalized=t.normalized,this.usage=t.usage,this.gpuType=t.gpuType,this}copyAt(t,e,n){t*=this.itemSize,n*=e.itemSize;for(let s=0,r=this.itemSize;s<r;s++)this.array[t+s]=e.array[n+s];return this}copyArray(t){return this.array.set(t),this}applyMatrix3(t){if(this.itemSize===2)for(let e=0,n=this.count;e<n;e++)sr.fromBufferAttribute(this,e),sr.applyMatrix3(t),this.setXY(e,sr.x,sr.y);else if(this.itemSize===3)for(let e=0,n=this.count;e<n;e++)me.fromBufferAttribute(this,e),me.applyMatrix3(t),this.setXYZ(e,me.x,me.y,me.z);return this}applyMatrix4(t){for(let e=0,n=this.count;e<n;e++)me.fromBufferAttribute(this,e),me.applyMatrix4(t),this.setXYZ(e,me.x,me.y,me.z);return this}applyNormalMatrix(t){for(let e=0,n=this.count;e<n;e++)me.fromBufferAttribute(this,e),me.applyNormalMatrix(t),this.setXYZ(e,me.x,me.y,me.z);return this}transformDirection(t){for(let e=0,n=this.count;e<n;e++)me.fromBufferAttribute(this,e),me.transformDirection(t),this.setXYZ(e,me.x,me.y,me.z);return this}set(t,e=0){return this.array.set(t,e),this}getComponent(t,e){let n=this.array[t*this.itemSize+e];return this.normalized&&(n=ss(n,this.array)),n}setComponent(t,e,n){return this.normalized&&(n=Pe(n,this.array)),this.array[t*this.itemSize+e]=n,this}getX(t){let e=this.array[t*this.itemSize];return this.normalized&&(e=ss(e,this.array)),e}setX(t,e){return this.normalized&&(e=Pe(e,this.array)),this.array[t*this.itemSize]=e,this}getY(t){let e=this.array[t*this.itemSize+1];return this.normalized&&(e=ss(e,this.array)),e}setY(t,e){return this.normalized&&(e=Pe(e,this.array)),this.array[t*this.itemSize+1]=e,this}getZ(t){let e=this.array[t*this.itemSize+2];return this.normalized&&(e=ss(e,this.array)),e}setZ(t,e){return this.normalized&&(e=Pe(e,this.array)),this.array[t*this.itemSize+2]=e,this}getW(t){let e=this.array[t*this.itemSize+3];return this.normalized&&(e=ss(e,this.array)),e}setW(t,e){return this.normalized&&(e=Pe(e,this.array)),this.array[t*this.itemSize+3]=e,this}setXY(t,e,n){return t*=this.itemSize,this.normalized&&(e=Pe(e,this.array),n=Pe(n,this.array)),this.array[t+0]=e,this.array[t+1]=n,this}setXYZ(t,e,n,s){return t*=this.itemSize,this.normalized&&(e=Pe(e,this.array),n=Pe(n,this.array),s=Pe(s,this.array)),this.array[t+0]=e,this.array[t+1]=n,this.array[t+2]=s,this}setXYZW(t,e,n,s,r){return t*=this.itemSize,this.normalized&&(e=Pe(e,this.array),n=Pe(n,this.array),s=Pe(s,this.array),r=Pe(r,this.array)),this.array[t+0]=e,this.array[t+1]=n,this.array[t+2]=s,this.array[t+3]=r,this}onUpload(t){return this.onUploadCallback=t,this}clone(){return new this.constructor(this.array,this.itemSize).copy(this)}toJSON(){let t={itemSize:this.itemSize,type:this.array.constructor.name,array:Array.from(this.array),normalized:this.normalized};return this.name!==""&&(t.name=this.name),this.usage!==wa&&(t.usage=this.usage),t}};var xs=class extends Be{constructor(t,e,n){super(new Uint16Array(t),e,n)}};var ys=class extends Be{constructor(t,e,n){super(new Uint32Array(t),e,n)}};var pe=class extends Be{constructor(t,e,n){super(new Float32Array(t),e,n)}},au=0,We=new re,ma=new ve,Li=new U,Oe=new Gn,ls=new Gn,ye=new U,qe=class i extends bn{constructor(){super(),this.isBufferGeometry=!0,Object.defineProperty(this,"id",{value:au++}),this.uuid=Ji(),this.name="",this.type="BufferGeometry",this.index=null,this.indirect=null,this.attributes={},this.morphAttributes={},this.morphTargetsRelative=!1,this.groups=[],this.boundingBox=null,this.boundingSphere=null,this.drawRange={start:0,count:1/0},this.userData={}}getIndex(){return this.index}setIndex(t){return Array.isArray(t)?this.index=new(ja(t)?ys:xs)(t,1):this.index=t,this}setIndirect(t){return this.indirect=t,this}getIndirect(){return this.indirect}getAttribute(t){return this.attributes[t]}setAttribute(t,e){return this.attributes[t]=e,this}deleteAttribute(t){return delete this.attributes[t],this}hasAttribute(t){return this.attributes[t]!==void 0}addGroup(t,e,n=0){this.groups.push({start:t,count:e,materialIndex:n})}clearGroups(){this.groups=[]}setDrawRange(t,e){this.drawRange.start=t,this.drawRange.count=e}applyMatrix4(t){let e=this.attributes.position;e!==void 0&&(e.applyMatrix4(t),e.needsUpdate=!0);let n=this.attributes.normal;if(n!==void 0){let r=new Ht().getNormalMatrix(t);n.applyNormalMatrix(r),n.needsUpdate=!0}let s=this.attributes.tangent;return s!==void 0&&(s.transformDirection(t),s.needsUpdate=!0),this.boundingBox!==null&&this.computeBoundingBox(),this.boundingSphere!==null&&this.computeBoundingSphere(),this}applyQuaternion(t){return We.makeRotationFromQuaternion(t),this.applyMatrix4(We),this}rotateX(t){return We.makeRotationX(t),this.applyMatrix4(We),this}rotateY(t){return We.makeRotationY(t),this.applyMatrix4(We),this}rotateZ(t){return We.makeRotationZ(t),this.applyMatrix4(We),this}translate(t,e,n){return We.makeTranslation(t,e,n),this.applyMatrix4(We),this}scale(t,e,n){return We.makeScale(t,e,n),this.applyMatrix4(We),this}lookAt(t){return ma.lookAt(t),ma.updateMatrix(),this.applyMatrix4(ma.matrix),this}center(){return this.computeBoundingBox(),this.boundingBox.getCenter(Li).negate(),this.translate(Li.x,Li.y,Li.z),this}setFromPoints(t){let e=this.getAttribute("position");if(e===void 0){let n=[];for(let s=0,r=t.length;s<r;s++){let o=t[s];n.push(o.x,o.y,o.z||0)}this.setAttribute("position",new pe(n,3))}else{let n=Math.min(t.length,e.count);for(let s=0;s<n;s++){let r=t[s];e.setXYZ(s,r.x,r.y,r.z||0)}t.length>e.count&&console.warn("THREE.BufferGeometry: Buffer size too small for points data. Use .dispose() and create a new geometry."),e.needsUpdate=!0}return this}computeBoundingBox(){this.boundingBox===null&&(this.boundingBox=new Gn);let t=this.attributes.position,e=this.morphAttributes.position;if(t&&t.isGLBufferAttribute){console.error("THREE.BufferGeometry.computeBoundingBox(): GLBufferAttribute requires a manual bounding box.",this),this.boundingBox.set(new U(-1/0,-1/0,-1/0),new U(1/0,1/0,1/0));return}if(t!==void 0){if(this.boundingBox.setFromBufferAttribute(t),e)for(let n=0,s=e.length;n<s;n++){let r=e[n];Oe.setFromBufferAttribute(r),this.morphTargetsRelative?(ye.addVectors(this.boundingBox.min,Oe.min),this.boundingBox.expandByPoint(ye),ye.addVectors(this.boundingBox.max,Oe.max),this.boundingBox.expandByPoint(ye)):(this.boundingBox.expandByPoint(Oe.min),this.boundingBox.expandByPoint(Oe.max))}}else this.boundingBox.makeEmpty();(isNaN(this.boundingBox.min.x)||isNaN(this.boundingBox.min.y)||isNaN(this.boundingBox.min.z))&&console.error('THREE.BufferGeometry.computeBoundingBox(): Computed min/max have NaN values. The "position" attribute is likely to have NaN values.',this)}computeBoundingSphere(){this.boundingSphere===null&&(this.boundingSphere=new zi);let t=this.attributes.position,e=this.morphAttributes.position;if(t&&t.isGLBufferAttribute){console.error("THREE.BufferGeometry.computeBoundingSphere(): GLBufferAttribute requires a manual bounding sphere.",this),this.boundingSphere.set(new U,1/0);return}if(t){let n=this.boundingSphere.center;if(Oe.setFromBufferAttribute(t),e)for(let r=0,o=e.length;r<o;r++){let a=e[r];ls.setFromBufferAttribute(a),this.morphTargetsRelative?(ye.addVectors(Oe.min,ls.min),Oe.expandByPoint(ye),ye.addVectors(Oe.max,ls.max),Oe.expandByPoint(ye)):(Oe.expandByPoint(ls.min),Oe.expandByPoint(ls.max))}Oe.getCenter(n);let s=0;for(let r=0,o=t.count;r<o;r++)ye.fromBufferAttribute(t,r),s=Math.max(s,n.distanceToSquared(ye));if(e)for(let r=0,o=e.length;r<o;r++){let a=e[r],c=this.morphTargetsRelative;for(let l=0,u=a.count;l<u;l++)ye.fromBufferAttribute(a,l),c&&(Li.fromBufferAttribute(t,l),ye.add(Li)),s=Math.max(s,n.distanceToSquared(ye))}this.boundingSphere.radius=Math.sqrt(s),isNaN(this.boundingSphere.radius)&&console.error('THREE.BufferGeometry.computeBoundingSphere(): Computed radius is NaN. The "position" attribute is likely to have NaN values.',this)}}computeTangents(){let t=this.index,e=this.attributes;if(t===null||e.position===void 0||e.normal===void 0||e.uv===void 0){console.error("THREE.BufferGeometry: .computeTangents() failed. Missing required attributes (index, position, normal or uv)");return}let n=e.position,s=e.normal,r=e.uv;this.hasAttribute("tangent")===!1&&this.setAttribute("tangent",new Be(new Float32Array(4*n.count),4));let o=this.getAttribute("tangent"),a=[],c=[];for(let I=0;I<n.count;I++)a[I]=new U,c[I]=new U;let l=new U,u=new U,h=new U,p=new gt,f=new gt,y=new gt,v=new U,m=new U;function d(I,b,S){l.fromBufferAttribute(n,I),u.fromBufferAttribute(n,b),h.fromBufferAttribute(n,S),p.fromBufferAttribute(r,I),f.fromBufferAttribute(r,b),y.fromBufferAttribute(r,S),u.sub(l),h.sub(l),f.sub(p),y.sub(p);let R=1/(f.x*y.y-y.x*f.y);isFinite(R)&&(v.copy(u).multiplyScalar(y.y).addScaledVector(h,-f.y).multiplyScalar(R),m.copy(h).multiplyScalar(f.x).addScaledVector(u,-y.x).multiplyScalar(R),a[I].add(v),a[b].add(v),a[S].add(v),c[I].add(m),c[b].add(m),c[S].add(m))}let g=this.groups;g.length===0&&(g=[{start:0,count:t.count}]);for(let I=0,b=g.length;I<b;++I){let S=g[I],R=S.start,N=S.count;for(let L=R,z=R+N;L<z;L+=3)d(t.getX(L+0),t.getX(L+1),t.getX(L+2))}let x=new U,_=new U,E=new U,T=new U;function A(I){E.fromBufferAttribute(s,I),T.copy(E);let b=a[I];x.copy(b),x.sub(E.multiplyScalar(E.dot(b))).normalize(),_.crossVectors(T,b);let R=_.dot(c[I])<0?-1:1;o.setXYZW(I,x.x,x.y,x.z,R)}for(let I=0,b=g.length;I<b;++I){let S=g[I],R=S.start,N=S.count;for(let L=R,z=R+N;L<z;L+=3)A(t.getX(L+0)),A(t.getX(L+1)),A(t.getX(L+2))}}computeVertexNormals(){let t=this.index,e=this.getAttribute("position");if(e!==void 0){let n=this.getAttribute("normal");if(n===void 0)n=new Be(new Float32Array(e.count*3),3),this.setAttribute("normal",n);else for(let p=0,f=n.count;p<f;p++)n.setXYZ(p,0,0,0);let s=new U,r=new U,o=new U,a=new U,c=new U,l=new U,u=new U,h=new U;if(t)for(let p=0,f=t.count;p<f;p+=3){let y=t.getX(p+0),v=t.getX(p+1),m=t.getX(p+2);s.fromBufferAttribute(e,y),r.fromBufferAttribute(e,v),o.fromBufferAttribute(e,m),u.subVectors(o,r),h.subVectors(s,r),u.cross(h),a.fromBufferAttribute(n,y),c.fromBufferAttribute(n,v),l.fromBufferAttribute(n,m),a.add(u),c.add(u),l.add(u),n.setXYZ(y,a.x,a.y,a.z),n.setXYZ(v,c.x,c.y,c.z),n.setXYZ(m,l.x,l.y,l.z)}else for(let p=0,f=e.count;p<f;p+=3)s.fromBufferAttribute(e,p+0),r.fromBufferAttribute(e,p+1),o.fromBufferAttribute(e,p+2),u.subVectors(o,r),h.subVectors(s,r),u.cross(h),n.setXYZ(p+0,u.x,u.y,u.z),n.setXYZ(p+1,u.x,u.y,u.z),n.setXYZ(p+2,u.x,u.y,u.z);this.normalizeNormals(),n.needsUpdate=!0}}normalizeNormals(){let t=this.attributes.normal;for(let e=0,n=t.count;e<n;e++)ye.fromBufferAttribute(t,e),ye.normalize(),t.setXYZ(e,ye.x,ye.y,ye.z)}toNonIndexed(){function t(a,c){let l=a.array,u=a.itemSize,h=a.normalized,p=new l.constructor(c.length*u),f=0,y=0;for(let v=0,m=c.length;v<m;v++){a.isInterleavedBufferAttribute?f=c[v]*a.data.stride+a.offset:f=c[v]*u;for(let d=0;d<u;d++)p[y++]=l[f++]}return new Be(p,u,h)}if(this.index===null)return console.warn("THREE.BufferGeometry.toNonIndexed(): BufferGeometry is already non-indexed."),this;let e=new i,n=this.index.array,s=this.attributes;for(let a in s){let c=s[a],l=t(c,n);e.setAttribute(a,l)}let r=this.morphAttributes;for(let a in r){let c=[],l=r[a];for(let u=0,h=l.length;u<h;u++){let p=l[u],f=t(p,n);c.push(f)}e.morphAttributes[a]=c}e.morphTargetsRelative=this.morphTargetsRelative;let o=this.groups;for(let a=0,c=o.length;a<c;a++){let l=o[a];e.addGroup(l.start,l.count,l.materialIndex)}return e}toJSON(){let t={metadata:{version:4.7,type:"BufferGeometry",generator:"BufferGeometry.toJSON"}};if(t.uuid=this.uuid,t.type=this.type,this.name!==""&&(t.name=this.name),Object.keys(this.userData).length>0&&(t.userData=this.userData),this.parameters!==void 0){let c=this.parameters;for(let l in c)c[l]!==void 0&&(t[l]=c[l]);return t}t.data={attributes:{}};let e=this.index;e!==null&&(t.data.index={type:e.array.constructor.name,array:Array.prototype.slice.call(e.array)});let n=this.attributes;for(let c in n){let l=n[c];t.data.attributes[c]=l.toJSON(t.data)}let s={},r=!1;for(let c in this.morphAttributes){let l=this.morphAttributes[c],u=[];for(let h=0,p=l.length;h<p;h++){let f=l[h];u.push(f.toJSON(t.data))}u.length>0&&(s[c]=u,r=!0)}r&&(t.data.morphAttributes=s,t.data.morphTargetsRelative=this.morphTargetsRelative);let o=this.groups;o.length>0&&(t.data.groups=JSON.parse(JSON.stringify(o)));let a=this.boundingSphere;return a!==null&&(t.data.boundingSphere=a.toJSON()),t}clone(){return new this.constructor().copy(this)}copy(t){this.index=null,this.attributes={},this.morphAttributes={},this.groups=[],this.boundingBox=null,this.boundingSphere=null;let e={};this.name=t.name;let n=t.index;n!==null&&this.setIndex(n.clone());let s=t.attributes;for(let l in s){let u=s[l];this.setAttribute(l,u.clone(e))}let r=t.morphAttributes;for(let l in r){let u=[],h=r[l];for(let p=0,f=h.length;p<f;p++)u.push(h[p].clone(e));this.morphAttributes[l]=u}this.morphTargetsRelative=t.morphTargetsRelative;let o=t.groups;for(let l=0,u=o.length;l<u;l++){let h=o[l];this.addGroup(h.start,h.count,h.materialIndex)}let a=t.boundingBox;a!==null&&(this.boundingBox=a.clone());let c=t.boundingSphere;return c!==null&&(this.boundingSphere=c.clone()),this.drawRange.start=t.drawRange.start,this.drawRange.count=t.drawRange.count,this.userData=t.userData,this}dispose(){this.dispatchEvent({type:"dispose"})}},Hl=new re,ii=new _s,rr=new zi,Gl=new U,or=new U,ar=new U,lr=new U,ga=new U,cr=new U,Wl=new U,hr=new U,ge=class extends ve{constructor(t=new qe,e=new Tn){super(),this.isMesh=!0,this.type="Mesh",this.geometry=t,this.material=e,this.morphTargetDictionary=void 0,this.morphTargetInfluences=void 0,this.count=1,this.updateMorphTargets()}copy(t,e){return super.copy(t,e),t.morphTargetInfluences!==void 0&&(this.morphTargetInfluences=t.morphTargetInfluences.slice()),t.morphTargetDictionary!==void 0&&(this.morphTargetDictionary=Object.assign({},t.morphTargetDictionary)),this.material=Array.isArray(t.material)?t.material.slice():t.material,this.geometry=t.geometry,this}updateMorphTargets(){let e=this.geometry.morphAttributes,n=Object.keys(e);if(n.length>0){let s=e[n[0]];if(s!==void 0){this.morphTargetInfluences=[],this.morphTargetDictionary={};for(let r=0,o=s.length;r<o;r++){let a=s[r].name||String(r);this.morphTargetInfluences.push(0),this.morphTargetDictionary[a]=r}}}}getVertexPosition(t,e){let n=this.geometry,s=n.attributes.position,r=n.morphAttributes.position,o=n.morphTargetsRelative;e.fromBufferAttribute(s,t);let a=this.morphTargetInfluences;if(r&&a){cr.set(0,0,0);for(let c=0,l=r.length;c<l;c++){let u=a[c],h=r[c];u!==0&&(ga.fromBufferAttribute(h,t),o?cr.addScaledVector(ga,u):cr.addScaledVector(ga.sub(e),u))}e.add(cr)}return e}raycast(t,e){let n=this.geometry,s=this.material,r=this.matrixWorld;s!==void 0&&(n.boundingSphere===null&&n.computeBoundingSphere(),rr.copy(n.boundingSphere),rr.applyMatrix4(r),ii.copy(t.ray).recast(t.near),!(rr.containsPoint(ii.origin)===!1&&(ii.intersectSphere(rr,Gl)===null||ii.origin.distanceToSquared(Gl)>(t.far-t.near)**2))&&(Hl.copy(r).invert(),ii.copy(t.ray).applyMatrix4(Hl),!(n.boundingBox!==null&&ii.intersectsBox(n.boundingBox)===!1)&&this._computeIntersections(t,e,ii)))}_computeIntersections(t,e,n){let s,r=this.geometry,o=this.material,a=r.index,c=r.attributes.position,l=r.attributes.uv,u=r.attributes.uv1,h=r.attributes.normal,p=r.groups,f=r.drawRange;if(a!==null)if(Array.isArray(o))for(let y=0,v=p.length;y<v;y++){let m=p[y],d=o[m.materialIndex],g=Math.max(m.start,f.start),x=Math.min(a.count,Math.min(m.start+m.count,f.start+f.count));for(let _=g,E=x;_<E;_+=3){let T=a.getX(_),A=a.getX(_+1),I=a.getX(_+2);s=ur(this,d,t,n,l,u,h,T,A,I),s&&(s.faceIndex=Math.floor(_/3),s.face.materialIndex=m.materialIndex,e.push(s))}}else{let y=Math.max(0,f.start),v=Math.min(a.count,f.start+f.count);for(let m=y,d=v;m<d;m+=3){let g=a.getX(m),x=a.getX(m+1),_=a.getX(m+2);s=ur(this,o,t,n,l,u,h,g,x,_),s&&(s.faceIndex=Math.floor(m/3),e.push(s))}}else if(c!==void 0)if(Array.isArray(o))for(let y=0,v=p.length;y<v;y++){let m=p[y],d=o[m.materialIndex],g=Math.max(m.start,f.start),x=Math.min(c.count,Math.min(m.start+m.count,f.start+f.count));for(let _=g,E=x;_<E;_+=3){let T=_,A=_+1,I=_+2;s=ur(this,d,t,n,l,u,h,T,A,I),s&&(s.faceIndex=Math.floor(_/3),s.face.materialIndex=m.materialIndex,e.push(s))}}else{let y=Math.max(0,f.start),v=Math.min(c.count,f.start+f.count);for(let m=y,d=v;m<d;m+=3){let g=m,x=m+1,_=m+2;s=ur(this,o,t,n,l,u,h,g,x,_),s&&(s.faceIndex=Math.floor(m/3),e.push(s))}}}};function lu(i,t,e,n,s,r,o,a){let c;if(t.side===Re?c=n.intersectTriangle(o,r,s,!0,a):c=n.intersectTriangle(s,r,o,t.side===Sn,a),c===null)return null;hr.copy(a),hr.applyMatrix4(i.matrixWorld);let l=e.ray.origin.distanceTo(hr);return l<e.near||l>e.far?null:{distance:l,point:hr.clone(),object:i}}function ur(i,t,e,n,s,r,o,a,c,l){i.getVertexPosition(a,or),i.getVertexPosition(c,ar),i.getVertexPosition(l,lr);let u=lu(i,t,e,n,or,ar,lr,Wl);if(u){let h=new U;kn.getBarycoord(Wl,or,ar,lr,h),s&&(u.uv=kn.getInterpolatedAttribute(s,a,c,l,h,new gt)),r&&(u.uv1=kn.getInterpolatedAttribute(r,a,c,l,h,new gt)),o&&(u.normal=kn.getInterpolatedAttribute(o,a,c,l,h,new U),u.normal.dot(n.direction)>0&&u.normal.multiplyScalar(-1));let p={a,b:c,c:l,normal:new U,materialIndex:0};kn.getNormal(or,ar,lr,p.normal),u.face=p,u.barycoord=h}return u}var Xn=class i extends qe{constructor(t=1,e=1,n=1,s=1,r=1,o=1){super(),this.type="BoxGeometry",this.parameters={width:t,height:e,depth:n,widthSegments:s,heightSegments:r,depthSegments:o};let a=this;s=Math.floor(s),r=Math.floor(r),o=Math.floor(o);let c=[],l=[],u=[],h=[],p=0,f=0;y("z","y","x",-1,-1,n,e,t,o,r,0),y("z","y","x",1,-1,n,e,-t,o,r,1),y("x","z","y",1,1,t,n,e,s,o,2),y("x","z","y",1,-1,t,n,-e,s,o,3),y("x","y","z",1,-1,t,e,n,s,r,4),y("x","y","z",-1,-1,t,e,-n,s,r,5),this.setIndex(c),this.setAttribute("position",new pe(l,3)),this.setAttribute("normal",new pe(u,3)),this.setAttribute("uv",new pe(h,2));function y(v,m,d,g,x,_,E,T,A,I,b){let S=_/A,R=E/I,N=_/2,L=E/2,z=T/2,F=A+1,B=I+1,G=0,H=0,it=new U;for(let Q=0;Q<B;Q++){let q=Q*R-L;for(let ut=0;ut<F;ut++){let St=ut*S-N;it[v]=St*g,it[m]=q*x,it[d]=z,l.push(it.x,it.y,it.z),it[v]=0,it[m]=0,it[d]=T>0?1:-1,u.push(it.x,it.y,it.z),h.push(ut/A),h.push(1-Q/I),G+=1}}for(let Q=0;Q<I;Q++)for(let q=0;q<A;q++){let ut=p+q+F*Q,St=p+q+F*(Q+1),Ft=p+(q+1)+F*(Q+1),qt=p+(q+1)+F*Q;c.push(ut,St,qt),c.push(St,Ft,qt),H+=6}a.addGroup(f,H,b),f+=H,p+=G}}copy(t){return super.copy(t),this.parameters=Object.assign({},t.parameters),this}static fromJSON(t){return new i(t.width,t.height,t.depth,t.widthSegments,t.heightSegments,t.depthSegments)}};function gi(i){let t={};for(let e in i){t[e]={};for(let n in i[e]){let s=i[e][n];s&&(s.isColor||s.isMatrix3||s.isMatrix4||s.isVector2||s.isVector3||s.isVector4||s.isTexture||s.isQuaternion)?s.isRenderTargetTexture?(console.warn("UniformsUtils: Textures of render targets cannot be cloned via cloneUniforms() or mergeUniforms()."),t[e][n]=null):t[e][n]=s.clone():Array.isArray(s)?t[e][n]=s.slice():t[e][n]=s}}return t}function Ee(i){let t={};for(let e=0;e<i.length;e++){let n=gi(i[e]);for(let s in n)t[s]=n[s]}return t}function cu(i){let t=[];for(let e=0;e<i.length;e++)t.push(i[e].clone());return t}function tl(i){let t=i.getRenderTarget();return t===null?i.outputColorSpace:t.isXRRenderTarget===!0?t.texture.colorSpace:$t.workingColorSpace}var Xc={clone:gi,merge:Ee},hu=`void main() {
	gl_Position = projectionMatrix * modelViewMatrix * vec4( position, 1.0 );
}`,uu=`void main() {
	gl_FragColor = vec4( 1.0, 0.0, 0.0, 1.0 );
}`,nn=class extends Wn{constructor(t){super(),this.isShaderMaterial=!0,this.type="ShaderMaterial",this.defines={},this.uniforms={},this.uniformsGroups=[],this.vertexShader=hu,this.fragmentShader=uu,this.linewidth=1,this.wireframe=!1,this.wireframeLinewidth=1,this.fog=!1,this.lights=!1,this.clipping=!1,this.forceSinglePass=!0,this.extensions={clipCullDistance:!1,multiDraw:!1},this.defaultAttributeValues={color:[1,1,1],uv:[0,0],uv1:[0,0]},this.index0AttributeName=void 0,this.uniformsNeedUpdate=!1,this.glslVersion=null,t!==void 0&&this.setValues(t)}copy(t){return super.copy(t),this.fragmentShader=t.fragmentShader,this.vertexShader=t.vertexShader,this.uniforms=gi(t.uniforms),this.uniformsGroups=cu(t.uniformsGroups),this.defines=Object.assign({},t.defines),this.wireframe=t.wireframe,this.wireframeLinewidth=t.wireframeLinewidth,this.fog=t.fog,this.lights=t.lights,this.clipping=t.clipping,this.extensions=Object.assign({},t.extensions),this.glslVersion=t.glslVersion,this}toJSON(t){let e=super.toJSON(t);e.glslVersion=this.glslVersion,e.uniforms={};for(let s in this.uniforms){let o=this.uniforms[s].value;o&&o.isTexture?e.uniforms[s]={type:"t",value:o.toJSON(t).uuid}:o&&o.isColor?e.uniforms[s]={type:"c",value:o.getHex()}:o&&o.isVector2?e.uniforms[s]={type:"v2",value:o.toArray()}:o&&o.isVector3?e.uniforms[s]={type:"v3",value:o.toArray()}:o&&o.isVector4?e.uniforms[s]={type:"v4",value:o.toArray()}:o&&o.isMatrix3?e.uniforms[s]={type:"m3",value:o.toArray()}:o&&o.isMatrix4?e.uniforms[s]={type:"m4",value:o.toArray()}:e.uniforms[s]={value:o}}Object.keys(this.defines).length>0&&(e.defines=this.defines),e.vertexShader=this.vertexShader,e.fragmentShader=this.fragmentShader,e.lights=this.lights,e.clipping=this.clipping;let n={};for(let s in this.extensions)this.extensions[s]===!0&&(n[s]=!0);return Object.keys(n).length>0&&(e.extensions=n),e}},vs=class extends ve{constructor(){super(),this.isCamera=!0,this.type="Camera",this.matrixWorldInverse=new re,this.projectionMatrix=new re,this.projectionMatrixInverse=new re,this.coordinateSystem=Qe,this._reversedDepth=!1}get reversedDepth(){return this._reversedDepth}copy(t,e){return super.copy(t,e),this.matrixWorldInverse.copy(t.matrixWorldInverse),this.projectionMatrix.copy(t.projectionMatrix),this.projectionMatrixInverse.copy(t.projectionMatrixInverse),this.coordinateSystem=t.coordinateSystem,this}getWorldDirection(t){return super.getWorldDirection(t).negate()}updateMatrixWorld(t){super.updateMatrixWorld(t),this.matrixWorldInverse.copy(this.matrixWorld).invert()}updateWorldMatrix(t,e){super.updateWorldMatrix(t,e),this.matrixWorldInverse.copy(this.matrixWorld).invert()}clone(){return new this.constructor().copy(this)}},zn=new U,Xl=new gt,ql=new gt,Te=class extends vs{constructor(t=50,e=1,n=.1,s=2e3){super(),this.isPerspectiveCamera=!0,this.type="PerspectiveCamera",this.fov=t,this.zoom=1,this.near=n,this.far=s,this.focus=10,this.aspect=e,this.view=null,this.filmGauge=35,this.filmOffset=0,this.updateProjectionMatrix()}copy(t,e){return super.copy(t,e),this.fov=t.fov,this.zoom=t.zoom,this.near=t.near,this.far=t.far,this.focus=t.focus,this.aspect=t.aspect,this.view=t.view===null?null:Object.assign({},t.view),this.filmGauge=t.filmGauge,this.filmOffset=t.filmOffset,this}setFocalLength(t){let e=.5*this.getFilmHeight()/t;this.fov=br*2*Math.atan(e),this.updateProjectionMatrix()}getFocalLength(){let t=Math.tan(Jo*.5*this.fov);return .5*this.getFilmHeight()/t}getEffectiveFOV(){return br*2*Math.atan(Math.tan(Jo*.5*this.fov)/this.zoom)}getFilmWidth(){return this.filmGauge*Math.min(this.aspect,1)}getFilmHeight(){return this.filmGauge/Math.max(this.aspect,1)}getViewBounds(t,e,n){zn.set(-1,-1,.5).applyMatrix4(this.projectionMatrixInverse),e.set(zn.x,zn.y).multiplyScalar(-t/zn.z),zn.set(1,1,.5).applyMatrix4(this.projectionMatrixInverse),n.set(zn.x,zn.y).multiplyScalar(-t/zn.z)}getViewSize(t,e){return this.getViewBounds(t,Xl,ql),e.subVectors(ql,Xl)}setViewOffset(t,e,n,s,r,o){this.aspect=t/e,this.view===null&&(this.view={enabled:!0,fullWidth:1,fullHeight:1,offsetX:0,offsetY:0,width:1,height:1}),this.view.enabled=!0,this.view.fullWidth=t,this.view.fullHeight=e,this.view.offsetX=n,this.view.offsetY=s,this.view.width=r,this.view.height=o,this.updateProjectionMatrix()}clearViewOffset(){this.view!==null&&(this.view.enabled=!1),this.updateProjectionMatrix()}updateProjectionMatrix(){let t=this.near,e=t*Math.tan(Jo*.5*this.fov)/this.zoom,n=2*e,s=this.aspect*n,r=-.5*s,o=this.view;if(this.view!==null&&this.view.enabled){let c=o.fullWidth,l=o.fullHeight;r+=o.offsetX*s/c,e-=o.offsetY*n/l,s*=o.width/c,n*=o.height/l}let a=this.filmOffset;a!==0&&(r+=t*a/this.getFilmWidth()),this.projectionMatrix.makePerspective(r,r+s,e,e-n,t,this.far,this.coordinateSystem,this.reversedDepth),this.projectionMatrixInverse.copy(this.projectionMatrix).invert()}toJSON(t){let e=super.toJSON(t);return e.object.fov=this.fov,e.object.zoom=this.zoom,e.object.near=this.near,e.object.far=this.far,e.object.focus=this.focus,e.object.aspect=this.aspect,this.view!==null&&(e.object.view=Object.assign({},this.view)),e.object.filmGauge=this.filmGauge,e.object.filmOffset=this.filmOffset,e}},Di=-90,Ui=1,Ar=class extends ve{constructor(t,e,n){super(),this.type="CubeCamera",this.renderTarget=n,this.coordinateSystem=null,this.activeMipmapLevel=0;let s=new Te(Di,Ui,t,e);s.layers=this.layers,this.add(s);let r=new Te(Di,Ui,t,e);r.layers=this.layers,this.add(r);let o=new Te(Di,Ui,t,e);o.layers=this.layers,this.add(o);let a=new Te(Di,Ui,t,e);a.layers=this.layers,this.add(a);let c=new Te(Di,Ui,t,e);c.layers=this.layers,this.add(c);let l=new Te(Di,Ui,t,e);l.layers=this.layers,this.add(l)}updateCoordinateSystem(){let t=this.coordinateSystem,e=this.children.concat(),[n,s,r,o,a,c]=e;for(let l of e)this.remove(l);if(t===Qe)n.up.set(0,1,0),n.lookAt(1,0,0),s.up.set(0,1,0),s.lookAt(-1,0,0),r.up.set(0,0,-1),r.lookAt(0,1,0),o.up.set(0,0,1),o.lookAt(0,-1,0),a.up.set(0,1,0),a.lookAt(0,0,1),c.up.set(0,1,0),c.lookAt(0,0,-1);else if(t===ps)n.up.set(0,-1,0),n.lookAt(-1,0,0),s.up.set(0,-1,0),s.lookAt(1,0,0),r.up.set(0,0,1),r.lookAt(0,1,0),o.up.set(0,0,-1),o.lookAt(0,-1,0),a.up.set(0,-1,0),a.lookAt(0,0,1),c.up.set(0,-1,0),c.lookAt(0,0,-1);else throw new Error("THREE.CubeCamera.updateCoordinateSystem(): Invalid coordinate system: "+t);for(let l of e)this.add(l),l.updateMatrixWorld()}update(t,e){this.parent===null&&this.updateMatrixWorld();let{renderTarget:n,activeMipmapLevel:s}=this;this.coordinateSystem!==t.coordinateSystem&&(this.coordinateSystem=t.coordinateSystem,this.updateCoordinateSystem());let[r,o,a,c,l,u]=this.children,h=t.getRenderTarget(),p=t.getActiveCubeFace(),f=t.getActiveMipmapLevel(),y=t.xr.enabled;t.xr.enabled=!1;let v=n.texture.generateMipmaps;n.texture.generateMipmaps=!1,t.setRenderTarget(n,0,s),t.render(e,r),t.setRenderTarget(n,1,s),t.render(e,o),t.setRenderTarget(n,2,s),t.render(e,a),t.setRenderTarget(n,3,s),t.render(e,c),t.setRenderTarget(n,4,s),t.render(e,l),n.texture.generateMipmaps=v,t.setRenderTarget(n,5,s),t.render(e,u),t.setRenderTarget(h,p,f),t.xr.enabled=y,n.texture.needsPMREMUpdate=!0}},Ms=class extends Le{constructor(t=[],e=pi,n,s,r,o,a,c,l,u){super(t,e,n,s,r,o,a,c,l,u),this.isCubeTexture=!0,this.flipY=!1}get images(){return this.image}set images(t){this.image=t}},Cr=class extends ln{constructor(t=1,e={}){super(t,t,e),this.isWebGLCubeRenderTarget=!0;let n={width:t,height:t,depth:1},s=[n,n,n,n,n,n];this.texture=new Ms(s),this._setTextureOptions(e),this.texture.isRenderTargetTexture=!0}fromEquirectangularTexture(t,e){this.texture.type=e.type,this.texture.colorSpace=e.colorSpace,this.texture.generateMipmaps=e.generateMipmaps,this.texture.minFilter=e.minFilter,this.texture.magFilter=e.magFilter;let n={uniforms:{tEquirect:{value:null}},vertexShader:`

				varying vec3 vWorldDirection;

				vec3 transformDirection( in vec3 dir, in mat4 matrix ) {

					return normalize( ( matrix * vec4( dir, 0.0 ) ).xyz );

				}

				void main() {

					vWorldDirection = transformDirection( position, modelMatrix );

					#include <begin_vertex>
					#include <project_vertex>

				}
			`,fragmentShader:`

				uniform sampler2D tEquirect;

				varying vec3 vWorldDirection;

				#include <common>

				void main() {

					vec3 direction = normalize( vWorldDirection );

					vec2 sampleUV = equirectUv( direction );

					gl_FragColor = texture2D( tEquirect, sampleUV );

				}
			`},s=new Xn(5,5,5),r=new nn({name:"CubemapFromEquirect",uniforms:gi(n.uniforms),vertexShader:n.vertexShader,fragmentShader:n.fragmentShader,side:Re,blending:Pn});r.uniforms.tEquirect.value=e;let o=new ge(s,r),a=e.minFilter;return e.minFilter===$n&&(e.minFilter=je),new Ar(1,10,this).update(t,o),e.minFilter=a,o.geometry.dispose(),o.material.dispose(),this}clear(t,e=!0,n=!0,s=!0){let r=t.getRenderTarget();for(let o=0;o<6;o++)t.setRenderTarget(this,o),t.clear(e,n,s);t.setRenderTarget(r)}},Ce=class extends ve{constructor(){super(),this.isGroup=!0,this.type="Group"}},du={type:"move"},Vi=class{constructor(){this._targetRay=null,this._grip=null,this._hand=null}getHandSpace(){return this._hand===null&&(this._hand=new Ce,this._hand.matrixAutoUpdate=!1,this._hand.visible=!1,this._hand.joints={},this._hand.inputState={pinching:!1}),this._hand}getTargetRaySpace(){return this._targetRay===null&&(this._targetRay=new Ce,this._targetRay.matrixAutoUpdate=!1,this._targetRay.visible=!1,this._targetRay.hasLinearVelocity=!1,this._targetRay.linearVelocity=new U,this._targetRay.hasAngularVelocity=!1,this._targetRay.angularVelocity=new U),this._targetRay}getGripSpace(){return this._grip===null&&(this._grip=new Ce,this._grip.matrixAutoUpdate=!1,this._grip.visible=!1,this._grip.hasLinearVelocity=!1,this._grip.linearVelocity=new U,this._grip.hasAngularVelocity=!1,this._grip.angularVelocity=new U),this._grip}dispatchEvent(t){return this._targetRay!==null&&this._targetRay.dispatchEvent(t),this._grip!==null&&this._grip.dispatchEvent(t),this._hand!==null&&this._hand.dispatchEvent(t),this}connect(t){if(t&&t.hand){let e=this._hand;if(e)for(let n of t.hand.values())this._getHandJoint(e,n)}return this.dispatchEvent({type:"connected",data:t}),this}disconnect(t){return this.dispatchEvent({type:"disconnected",data:t}),this._targetRay!==null&&(this._targetRay.visible=!1),this._grip!==null&&(this._grip.visible=!1),this._hand!==null&&(this._hand.visible=!1),this}update(t,e,n){let s=null,r=null,o=null,a=this._targetRay,c=this._grip,l=this._hand;if(t&&e.session.visibilityState!=="visible-blurred"){if(l&&t.hand){o=!0;for(let v of t.hand.values()){let m=e.getJointPose(v,n),d=this._getHandJoint(l,v);m!==null&&(d.matrix.fromArray(m.transform.matrix),d.matrix.decompose(d.position,d.rotation,d.scale),d.matrixWorldNeedsUpdate=!0,d.jointRadius=m.radius),d.visible=m!==null}let u=l.joints["index-finger-tip"],h=l.joints["thumb-tip"],p=u.position.distanceTo(h.position),f=.02,y=.005;l.inputState.pinching&&p>f+y?(l.inputState.pinching=!1,this.dispatchEvent({type:"pinchend",handedness:t.handedness,target:this})):!l.inputState.pinching&&p<=f-y&&(l.inputState.pinching=!0,this.dispatchEvent({type:"pinchstart",handedness:t.handedness,target:this}))}else c!==null&&t.gripSpace&&(r=e.getPose(t.gripSpace,n),r!==null&&(c.matrix.fromArray(r.transform.matrix),c.matrix.decompose(c.position,c.rotation,c.scale),c.matrixWorldNeedsUpdate=!0,r.linearVelocity?(c.hasLinearVelocity=!0,c.linearVelocity.copy(r.linearVelocity)):c.hasLinearVelocity=!1,r.angularVelocity?(c.hasAngularVelocity=!0,c.angularVelocity.copy(r.angularVelocity)):c.hasAngularVelocity=!1));a!==null&&(s=e.getPose(t.targetRaySpace,n),s===null&&r!==null&&(s=r),s!==null&&(a.matrix.fromArray(s.transform.matrix),a.matrix.decompose(a.position,a.rotation,a.scale),a.matrixWorldNeedsUpdate=!0,s.linearVelocity?(a.hasLinearVelocity=!0,a.linearVelocity.copy(s.linearVelocity)):a.hasLinearVelocity=!1,s.angularVelocity?(a.hasAngularVelocity=!0,a.angularVelocity.copy(s.angularVelocity)):a.hasAngularVelocity=!1,this.dispatchEvent(du)))}return a!==null&&(a.visible=s!==null),c!==null&&(c.visible=r!==null),l!==null&&(l.visible=o!==null),this}_getHandJoint(t,e){if(t.joints[e.jointName]===void 0){let n=new Ce;n.matrixAutoUpdate=!1,n.visible=!1,t.joints[e.jointName]=n,t.add(n)}return t.joints[e.jointName]}};var En=class extends ve{constructor(){super(),this.isScene=!0,this.type="Scene",this.background=null,this.environment=null,this.fog=null,this.backgroundBlurriness=0,this.backgroundIntensity=1,this.backgroundRotation=new en,this.environmentIntensity=1,this.environmentRotation=new en,this.overrideMaterial=null,typeof __THREE_DEVTOOLS__<"u"&&__THREE_DEVTOOLS__.dispatchEvent(new CustomEvent("observe",{detail:this}))}copy(t,e){return super.copy(t,e),t.background!==null&&(this.background=t.background.clone()),t.environment!==null&&(this.environment=t.environment.clone()),t.fog!==null&&(this.fog=t.fog.clone()),this.backgroundBlurriness=t.backgroundBlurriness,this.backgroundIntensity=t.backgroundIntensity,this.backgroundRotation.copy(t.backgroundRotation),this.environmentIntensity=t.environmentIntensity,this.environmentRotation.copy(t.environmentRotation),t.overrideMaterial!==null&&(this.overrideMaterial=t.overrideMaterial.clone()),this.matrixAutoUpdate=t.matrixAutoUpdate,this}toJSON(t){let e=super.toJSON(t);return this.fog!==null&&(e.object.fog=this.fog.toJSON()),this.backgroundBlurriness>0&&(e.object.backgroundBlurriness=this.backgroundBlurriness),this.backgroundIntensity!==1&&(e.object.backgroundIntensity=this.backgroundIntensity),e.object.backgroundRotation=this.backgroundRotation.toArray(),this.environmentIntensity!==1&&(e.object.environmentIntensity=this.environmentIntensity),e.object.environmentRotation=this.environmentRotation.toArray(),e}};var _a=new U,fu=new U,pu=new Ht,an=class{constructor(t=new U(1,0,0),e=0){this.isPlane=!0,this.normal=t,this.constant=e}set(t,e){return this.normal.copy(t),this.constant=e,this}setComponents(t,e,n,s){return this.normal.set(t,e,n),this.constant=s,this}setFromNormalAndCoplanarPoint(t,e){return this.normal.copy(t),this.constant=-e.dot(this.normal),this}setFromCoplanarPoints(t,e,n){let s=_a.subVectors(n,e).cross(fu.subVectors(t,e)).normalize();return this.setFromNormalAndCoplanarPoint(s,t),this}copy(t){return this.normal.copy(t.normal),this.constant=t.constant,this}normalize(){let t=1/this.normal.length();return this.normal.multiplyScalar(t),this.constant*=t,this}negate(){return this.constant*=-1,this.normal.negate(),this}distanceToPoint(t){return this.normal.dot(t)+this.constant}distanceToSphere(t){return this.distanceToPoint(t.center)-t.radius}projectPoint(t,e){return e.copy(t).addScaledVector(this.normal,-this.distanceToPoint(t))}intersectLine(t,e){let n=t.delta(_a),s=this.normal.dot(n);if(s===0)return this.distanceToPoint(t.start)===0?e.copy(t.start):null;let r=-(t.start.dot(this.normal)+this.constant)/s;return r<0||r>1?null:e.copy(t.start).addScaledVector(n,r)}intersectsLine(t){let e=this.distanceToPoint(t.start),n=this.distanceToPoint(t.end);return e<0&&n>0||n<0&&e>0}intersectsBox(t){return t.intersectsPlane(this)}intersectsSphere(t){return t.intersectsPlane(this)}coplanarPoint(t){return t.copy(this.normal).multiplyScalar(-this.constant)}applyMatrix4(t,e){let n=e||pu.getNormalMatrix(t),s=this.coplanarPoint(_a).applyMatrix4(t),r=this.normal.applyMatrix3(n).normalize();return this.constant=-s.dot(r),this}translate(t){return this.constant-=t.dot(this.normal),this}equals(t){return t.normal.equals(this.normal)&&t.constant===this.constant}clone(){return new this.constructor().copy(this)}},si=new zi,mu=new gt(.5,.5),dr=new U,Hi=class{constructor(t=new an,e=new an,n=new an,s=new an,r=new an,o=new an){this.planes=[t,e,n,s,r,o]}set(t,e,n,s,r,o){let a=this.planes;return a[0].copy(t),a[1].copy(e),a[2].copy(n),a[3].copy(s),a[4].copy(r),a[5].copy(o),this}copy(t){let e=this.planes;for(let n=0;n<6;n++)e[n].copy(t.planes[n]);return this}setFromProjectionMatrix(t,e=Qe,n=!1){let s=this.planes,r=t.elements,o=r[0],a=r[1],c=r[2],l=r[3],u=r[4],h=r[5],p=r[6],f=r[7],y=r[8],v=r[9],m=r[10],d=r[11],g=r[12],x=r[13],_=r[14],E=r[15];if(s[0].setComponents(l-o,f-u,d-y,E-g).normalize(),s[1].setComponents(l+o,f+u,d+y,E+g).normalize(),s[2].setComponents(l+a,f+h,d+v,E+x).normalize(),s[3].setComponents(l-a,f-h,d-v,E-x).normalize(),n)s[4].setComponents(c,p,m,_).normalize(),s[5].setComponents(l-c,f-p,d-m,E-_).normalize();else if(s[4].setComponents(l-c,f-p,d-m,E-_).normalize(),e===Qe)s[5].setComponents(l+c,f+p,d+m,E+_).normalize();else if(e===ps)s[5].setComponents(c,p,m,_).normalize();else throw new Error("THREE.Frustum.setFromProjectionMatrix(): Invalid coordinate system: "+e);return this}intersectsObject(t){if(t.boundingSphere!==void 0)t.boundingSphere===null&&t.computeBoundingSphere(),si.copy(t.boundingSphere).applyMatrix4(t.matrixWorld);else{let e=t.geometry;e.boundingSphere===null&&e.computeBoundingSphere(),si.copy(e.boundingSphere).applyMatrix4(t.matrixWorld)}return this.intersectsSphere(si)}intersectsSprite(t){si.center.set(0,0,0);let e=mu.distanceTo(t.center);return si.radius=.7071067811865476+e,si.applyMatrix4(t.matrixWorld),this.intersectsSphere(si)}intersectsSphere(t){let e=this.planes,n=t.center,s=-t.radius;for(let r=0;r<6;r++)if(e[r].distanceToPoint(n)<s)return!1;return!0}intersectsBox(t){let e=this.planes;for(let n=0;n<6;n++){let s=e[n];if(dr.x=s.normal.x>0?t.max.x:t.min.x,dr.y=s.normal.y>0?t.max.y:t.min.y,dr.z=s.normal.z>0?t.max.z:t.min.z,s.distanceToPoint(dr)<0)return!1}return!0}containsPoint(t){let e=this.planes;for(let n=0;n<6;n++)if(e[n].distanceToPoint(t)<0)return!1;return!0}clone(){return new this.constructor().copy(this)}};var hi=class extends Le{constructor(t,e,n,s,r,o,a,c,l){super(t,e,n,s,r,o,a,c,l),this.isCanvasTexture=!0,this.needsUpdate=!0}},Ss=class extends Le{constructor(t,e,n=Kn,s,r,o,a=Xe,c=Xe,l,u=Fi,h=1){if(u!==Fi&&u!==Zi)throw new Error("DepthTexture format must be either THREE.DepthFormat or THREE.DepthStencilFormat");let p={width:t,height:e,depth:h};super(p,s,r,o,a,c,u,n,l),this.isDepthTexture=!0,this.flipY=!1,this.generateMipmaps=!1,this.compareFunction=null}copy(t){return super.copy(t),this.source=new Bi(Object.assign({},t.image)),this.compareFunction=t.compareFunction,this}toJSON(t){let e=super.toJSON(t);return this.compareFunction!==null&&(e.compareFunction=this.compareFunction),e}},bs=class extends Le{constructor(t=null){super(),this.sourceTexture=t,this.isExternalTexture=!0}copy(t){return super.copy(t),this.sourceTexture=t.sourceTexture,this}};var wn=class i extends qe{constructor(t=1,e=1,n=1,s=32,r=1,o=!1,a=0,c=Math.PI*2){super(),this.type="CylinderGeometry",this.parameters={radiusTop:t,radiusBottom:e,height:n,radialSegments:s,heightSegments:r,openEnded:o,thetaStart:a,thetaLength:c};let l=this;s=Math.floor(s),r=Math.floor(r);let u=[],h=[],p=[],f=[],y=0,v=[],m=n/2,d=0;g(),o===!1&&(t>0&&x(!0),e>0&&x(!1)),this.setIndex(u),this.setAttribute("position",new pe(h,3)),this.setAttribute("normal",new pe(p,3)),this.setAttribute("uv",new pe(f,2));function g(){let _=new U,E=new U,T=0,A=(e-t)/n;for(let I=0;I<=r;I++){let b=[],S=I/r,R=S*(e-t)+t;for(let N=0;N<=s;N++){let L=N/s,z=L*c+a,F=Math.sin(z),B=Math.cos(z);E.x=R*F,E.y=-S*n+m,E.z=R*B,h.push(E.x,E.y,E.z),_.set(F,A,B).normalize(),p.push(_.x,_.y,_.z),f.push(L,1-S),b.push(y++)}v.push(b)}for(let I=0;I<s;I++)for(let b=0;b<r;b++){let S=v[b][I],R=v[b+1][I],N=v[b+1][I+1],L=v[b][I+1];(t>0||b!==0)&&(u.push(S,R,L),T+=3),(e>0||b!==r-1)&&(u.push(R,N,L),T+=3)}l.addGroup(d,T,0),d+=T}function x(_){let E=y,T=new gt,A=new U,I=0,b=_===!0?t:e,S=_===!0?1:-1;for(let N=1;N<=s;N++)h.push(0,m*S,0),p.push(0,S,0),f.push(.5,.5),y++;let R=y;for(let N=0;N<=s;N++){let z=N/s*c+a,F=Math.cos(z),B=Math.sin(z);A.x=b*B,A.y=m*S,A.z=b*F,h.push(A.x,A.y,A.z),p.push(0,S,0),T.x=F*.5+.5,T.y=B*.5*S+.5,f.push(T.x,T.y),y++}for(let N=0;N<s;N++){let L=E+N,z=R+N;_===!0?u.push(z,z+1,L):u.push(z+1,z,L),I+=3}l.addGroup(d,I,_===!0?1:2),d+=I}}copy(t){return super.copy(t),this.parameters=Object.assign({},t.parameters),this}static fromJSON(t){return new i(t.radiusTop,t.radiusBottom,t.height,t.radialSegments,t.heightSegments,t.openEnded,t.thetaStart,t.thetaLength)}};var ze=class{constructor(){this.type="Curve",this.arcLengthDivisions=200,this.needsUpdate=!1,this.cacheArcLengths=null}getPoint(){console.warn("THREE.Curve: .getPoint() not implemented.")}getPointAt(t,e){let n=this.getUtoTmapping(t);return this.getPoint(n,e)}getPoints(t=5){let e=[];for(let n=0;n<=t;n++)e.push(this.getPoint(n/t));return e}getSpacedPoints(t=5){let e=[];for(let n=0;n<=t;n++)e.push(this.getPointAt(n/t));return e}getLength(){let t=this.getLengths();return t[t.length-1]}getLengths(t=this.arcLengthDivisions){if(this.cacheArcLengths&&this.cacheArcLengths.length===t+1&&!this.needsUpdate)return this.cacheArcLengths;this.needsUpdate=!1;let e=[],n,s=this.getPoint(0),r=0;e.push(0);for(let o=1;o<=t;o++)n=this.getPoint(o/t),r+=n.distanceTo(s),e.push(r),s=n;return this.cacheArcLengths=e,e}updateArcLengths(){this.needsUpdate=!0,this.getLengths()}getUtoTmapping(t,e=null){let n=this.getLengths(),s=0,r=n.length,o;e?o=e:o=t*n[r-1];let a=0,c=r-1,l;for(;a<=c;)if(s=Math.floor(a+(c-a)/2),l=n[s]-o,l<0)a=s+1;else if(l>0)c=s-1;else{c=s;break}if(s=c,n[s]===o)return s/(r-1);let u=n[s],p=n[s+1]-u,f=(o-u)/p;return(s+f)/(r-1)}getTangent(t,e){let s=t-1e-4,r=t+1e-4;s<0&&(s=0),r>1&&(r=1);let o=this.getPoint(s),a=this.getPoint(r),c=e||(o.isVector2?new gt:new U);return c.copy(a).sub(o).normalize(),c}getTangentAt(t,e){let n=this.getUtoTmapping(t);return this.getTangent(n,e)}computeFrenetFrames(t,e=!1){let n=new U,s=[],r=[],o=[],a=new U,c=new re;for(let f=0;f<=t;f++){let y=f/t;s[f]=this.getTangentAt(y,new U)}r[0]=new U,o[0]=new U;let l=Number.MAX_VALUE,u=Math.abs(s[0].x),h=Math.abs(s[0].y),p=Math.abs(s[0].z);u<=l&&(l=u,n.set(1,0,0)),h<=l&&(l=h,n.set(0,1,0)),p<=l&&n.set(0,0,1),a.crossVectors(s[0],n).normalize(),r[0].crossVectors(s[0],a),o[0].crossVectors(s[0],r[0]);for(let f=1;f<=t;f++){if(r[f]=r[f-1].clone(),o[f]=o[f-1].clone(),a.crossVectors(s[f-1],s[f]),a.length()>Number.EPSILON){a.normalize();let y=Math.acos(Yt(s[f-1].dot(s[f]),-1,1));r[f].applyMatrix4(c.makeRotationAxis(a,y))}o[f].crossVectors(s[f],r[f])}if(e===!0){let f=Math.acos(Yt(r[0].dot(r[t]),-1,1));f/=t,s[0].dot(a.crossVectors(r[0],r[t]))>0&&(f=-f);for(let y=1;y<=t;y++)r[y].applyMatrix4(c.makeRotationAxis(s[y],f*y)),o[y].crossVectors(s[y],r[y])}return{tangents:s,normals:r,binormals:o}}clone(){return new this.constructor().copy(this)}copy(t){return this.arcLengthDivisions=t.arcLengthDivisions,this}toJSON(){let t={metadata:{version:4.7,type:"Curve",generator:"Curve.toJSON"}};return t.arcLengthDivisions=this.arcLengthDivisions,t.type=this.type,t}fromJSON(t){return this.arcLengthDivisions=t.arcLengthDivisions,this}},Gi=class extends ze{constructor(t=0,e=0,n=1,s=1,r=0,o=Math.PI*2,a=!1,c=0){super(),this.isEllipseCurve=!0,this.type="EllipseCurve",this.aX=t,this.aY=e,this.xRadius=n,this.yRadius=s,this.aStartAngle=r,this.aEndAngle=o,this.aClockwise=a,this.aRotation=c}getPoint(t,e=new gt){let n=e,s=Math.PI*2,r=this.aEndAngle-this.aStartAngle,o=Math.abs(r)<Number.EPSILON;for(;r<0;)r+=s;for(;r>s;)r-=s;r<Number.EPSILON&&(o?r=0:r=s),this.aClockwise===!0&&!o&&(r===s?r=-s:r=r-s);let a=this.aStartAngle+t*r,c=this.aX+this.xRadius*Math.cos(a),l=this.aY+this.yRadius*Math.sin(a);if(this.aRotation!==0){let u=Math.cos(this.aRotation),h=Math.sin(this.aRotation),p=c-this.aX,f=l-this.aY;c=p*u-f*h+this.aX,l=p*h+f*u+this.aY}return n.set(c,l)}copy(t){return super.copy(t),this.aX=t.aX,this.aY=t.aY,this.xRadius=t.xRadius,this.yRadius=t.yRadius,this.aStartAngle=t.aStartAngle,this.aEndAngle=t.aEndAngle,this.aClockwise=t.aClockwise,this.aRotation=t.aRotation,this}toJSON(){let t=super.toJSON();return t.aX=this.aX,t.aY=this.aY,t.xRadius=this.xRadius,t.yRadius=this.yRadius,t.aStartAngle=this.aStartAngle,t.aEndAngle=this.aEndAngle,t.aClockwise=this.aClockwise,t.aRotation=this.aRotation,t}fromJSON(t){return super.fromJSON(t),this.aX=t.aX,this.aY=t.aY,this.xRadius=t.xRadius,this.yRadius=t.yRadius,this.aStartAngle=t.aStartAngle,this.aEndAngle=t.aEndAngle,this.aClockwise=t.aClockwise,this.aRotation=t.aRotation,this}},Rr=class extends Gi{constructor(t,e,n,s,r,o){super(t,e,n,n,s,r,o),this.isArcCurve=!0,this.type="ArcCurve"}};function el(){let i=0,t=0,e=0,n=0;function s(r,o,a,c){i=r,t=a,e=-3*r+3*o-2*a-c,n=2*r-2*o+a+c}return{initCatmullRom:function(r,o,a,c,l){s(o,a,l*(a-r),l*(c-o))},initNonuniformCatmullRom:function(r,o,a,c,l,u,h){let p=(o-r)/l-(a-r)/(l+u)+(a-o)/u,f=(a-o)/u-(c-o)/(u+h)+(c-a)/h;p*=u,f*=u,s(o,a,p,f)},calc:function(r){let o=r*r,a=o*r;return i+t*r+e*o+n*a}}}var fr=new U,xa=new el,ya=new el,va=new el,Ir=class extends ze{constructor(t=[],e=!1,n="centripetal",s=.5){super(),this.isCatmullRomCurve3=!0,this.type="CatmullRomCurve3",this.points=t,this.closed=e,this.curveType=n,this.tension=s}getPoint(t,e=new U){let n=e,s=this.points,r=s.length,o=(r-(this.closed?0:1))*t,a=Math.floor(o),c=o-a;this.closed?a+=a>0?0:(Math.floor(Math.abs(a)/r)+1)*r:c===0&&a===r-1&&(a=r-2,c=1);let l,u;this.closed||a>0?l=s[(a-1)%r]:(fr.subVectors(s[0],s[1]).add(s[0]),l=fr);let h=s[a%r],p=s[(a+1)%r];if(this.closed||a+2<r?u=s[(a+2)%r]:(fr.subVectors(s[r-1],s[r-2]).add(s[r-1]),u=fr),this.curveType==="centripetal"||this.curveType==="chordal"){let f=this.curveType==="chordal"?.5:.25,y=Math.pow(l.distanceToSquared(h),f),v=Math.pow(h.distanceToSquared(p),f),m=Math.pow(p.distanceToSquared(u),f);v<1e-4&&(v=1),y<1e-4&&(y=v),m<1e-4&&(m=v),xa.initNonuniformCatmullRom(l.x,h.x,p.x,u.x,y,v,m),ya.initNonuniformCatmullRom(l.y,h.y,p.y,u.y,y,v,m),va.initNonuniformCatmullRom(l.z,h.z,p.z,u.z,y,v,m)}else this.curveType==="catmullrom"&&(xa.initCatmullRom(l.x,h.x,p.x,u.x,this.tension),ya.initCatmullRom(l.y,h.y,p.y,u.y,this.tension),va.initCatmullRom(l.z,h.z,p.z,u.z,this.tension));return n.set(xa.calc(c),ya.calc(c),va.calc(c)),n}copy(t){super.copy(t),this.points=[];for(let e=0,n=t.points.length;e<n;e++){let s=t.points[e];this.points.push(s.clone())}return this.closed=t.closed,this.curveType=t.curveType,this.tension=t.tension,this}toJSON(){let t=super.toJSON();t.points=[];for(let e=0,n=this.points.length;e<n;e++){let s=this.points[e];t.points.push(s.toArray())}return t.closed=this.closed,t.curveType=this.curveType,t.tension=this.tension,t}fromJSON(t){super.fromJSON(t),this.points=[];for(let e=0,n=t.points.length;e<n;e++){let s=t.points[e];this.points.push(new U().fromArray(s))}return this.closed=t.closed,this.curveType=t.curveType,this.tension=t.tension,this}};function Yl(i,t,e,n,s){let r=(n-t)*.5,o=(s-e)*.5,a=i*i,c=i*a;return(2*e-2*n+r+o)*c+(-3*e+3*n-2*r-o)*a+r*i+e}function gu(i,t){let e=1-i;return e*e*t}function _u(i,t){return 2*(1-i)*i*t}function xu(i,t){return i*i*t}function hs(i,t,e,n){return gu(i,t)+_u(i,e)+xu(i,n)}function yu(i,t){let e=1-i;return e*e*e*t}function vu(i,t){let e=1-i;return 3*e*e*i*t}function Mu(i,t){return 3*(1-i)*i*i*t}function Su(i,t){return i*i*i*t}function us(i,t,e,n,s){return yu(i,t)+vu(i,e)+Mu(i,n)+Su(i,s)}var Ts=class extends ze{constructor(t=new gt,e=new gt,n=new gt,s=new gt){super(),this.isCubicBezierCurve=!0,this.type="CubicBezierCurve",this.v0=t,this.v1=e,this.v2=n,this.v3=s}getPoint(t,e=new gt){let n=e,s=this.v0,r=this.v1,o=this.v2,a=this.v3;return n.set(us(t,s.x,r.x,o.x,a.x),us(t,s.y,r.y,o.y,a.y)),n}copy(t){return super.copy(t),this.v0.copy(t.v0),this.v1.copy(t.v1),this.v2.copy(t.v2),this.v3.copy(t.v3),this}toJSON(){let t=super.toJSON();return t.v0=this.v0.toArray(),t.v1=this.v1.toArray(),t.v2=this.v2.toArray(),t.v3=this.v3.toArray(),t}fromJSON(t){return super.fromJSON(t),this.v0.fromArray(t.v0),this.v1.fromArray(t.v1),this.v2.fromArray(t.v2),this.v3.fromArray(t.v3),this}},Pr=class extends ze{constructor(t=new U,e=new U,n=new U,s=new U){super(),this.isCubicBezierCurve3=!0,this.type="CubicBezierCurve3",this.v0=t,this.v1=e,this.v2=n,this.v3=s}getPoint(t,e=new U){let n=e,s=this.v0,r=this.v1,o=this.v2,a=this.v3;return n.set(us(t,s.x,r.x,o.x,a.x),us(t,s.y,r.y,o.y,a.y),us(t,s.z,r.z,o.z,a.z)),n}copy(t){return super.copy(t),this.v0.copy(t.v0),this.v1.copy(t.v1),this.v2.copy(t.v2),this.v3.copy(t.v3),this}toJSON(){let t=super.toJSON();return t.v0=this.v0.toArray(),t.v1=this.v1.toArray(),t.v2=this.v2.toArray(),t.v3=this.v3.toArray(),t}fromJSON(t){return super.fromJSON(t),this.v0.fromArray(t.v0),this.v1.fromArray(t.v1),this.v2.fromArray(t.v2),this.v3.fromArray(t.v3),this}},Es=class extends ze{constructor(t=new gt,e=new gt){super(),this.isLineCurve=!0,this.type="LineCurve",this.v1=t,this.v2=e}getPoint(t,e=new gt){let n=e;return t===1?n.copy(this.v2):(n.copy(this.v2).sub(this.v1),n.multiplyScalar(t).add(this.v1)),n}getPointAt(t,e){return this.getPoint(t,e)}getTangent(t,e=new gt){return e.subVectors(this.v2,this.v1).normalize()}getTangentAt(t,e){return this.getTangent(t,e)}copy(t){return super.copy(t),this.v1.copy(t.v1),this.v2.copy(t.v2),this}toJSON(){let t=super.toJSON();return t.v1=this.v1.toArray(),t.v2=this.v2.toArray(),t}fromJSON(t){return super.fromJSON(t),this.v1.fromArray(t.v1),this.v2.fromArray(t.v2),this}},Lr=class extends ze{constructor(t=new U,e=new U){super(),this.isLineCurve3=!0,this.type="LineCurve3",this.v1=t,this.v2=e}getPoint(t,e=new U){let n=e;return t===1?n.copy(this.v2):(n.copy(this.v2).sub(this.v1),n.multiplyScalar(t).add(this.v1)),n}getPointAt(t,e){return this.getPoint(t,e)}getTangent(t,e=new U){return e.subVectors(this.v2,this.v1).normalize()}getTangentAt(t,e){return this.getTangent(t,e)}copy(t){return super.copy(t),this.v1.copy(t.v1),this.v2.copy(t.v2),this}toJSON(){let t=super.toJSON();return t.v1=this.v1.toArray(),t.v2=this.v2.toArray(),t}fromJSON(t){return super.fromJSON(t),this.v1.fromArray(t.v1),this.v2.fromArray(t.v2),this}},ws=class extends ze{constructor(t=new gt,e=new gt,n=new gt){super(),this.isQuadraticBezierCurve=!0,this.type="QuadraticBezierCurve",this.v0=t,this.v1=e,this.v2=n}getPoint(t,e=new gt){let n=e,s=this.v0,r=this.v1,o=this.v2;return n.set(hs(t,s.x,r.x,o.x),hs(t,s.y,r.y,o.y)),n}copy(t){return super.copy(t),this.v0.copy(t.v0),this.v1.copy(t.v1),this.v2.copy(t.v2),this}toJSON(){let t=super.toJSON();return t.v0=this.v0.toArray(),t.v1=this.v1.toArray(),t.v2=this.v2.toArray(),t}fromJSON(t){return super.fromJSON(t),this.v0.fromArray(t.v0),this.v1.fromArray(t.v1),this.v2.fromArray(t.v2),this}},Dr=class extends ze{constructor(t=new U,e=new U,n=new U){super(),this.isQuadraticBezierCurve3=!0,this.type="QuadraticBezierCurve3",this.v0=t,this.v1=e,this.v2=n}getPoint(t,e=new U){let n=e,s=this.v0,r=this.v1,o=this.v2;return n.set(hs(t,s.x,r.x,o.x),hs(t,s.y,r.y,o.y),hs(t,s.z,r.z,o.z)),n}copy(t){return super.copy(t),this.v0.copy(t.v0),this.v1.copy(t.v1),this.v2.copy(t.v2),this}toJSON(){let t=super.toJSON();return t.v0=this.v0.toArray(),t.v1=this.v1.toArray(),t.v2=this.v2.toArray(),t}fromJSON(t){return super.fromJSON(t),this.v0.fromArray(t.v0),this.v1.fromArray(t.v1),this.v2.fromArray(t.v2),this}},As=class extends ze{constructor(t=[]){super(),this.isSplineCurve=!0,this.type="SplineCurve",this.points=t}getPoint(t,e=new gt){let n=e,s=this.points,r=(s.length-1)*t,o=Math.floor(r),a=r-o,c=s[o===0?o:o-1],l=s[o],u=s[o>s.length-2?s.length-1:o+1],h=s[o>s.length-3?s.length-1:o+2];return n.set(Yl(a,c.x,l.x,u.x,h.x),Yl(a,c.y,l.y,u.y,h.y)),n}copy(t){super.copy(t),this.points=[];for(let e=0,n=t.points.length;e<n;e++){let s=t.points[e];this.points.push(s.clone())}return this}toJSON(){let t=super.toJSON();t.points=[];for(let e=0,n=this.points.length;e<n;e++){let s=this.points[e];t.points.push(s.toArray())}return t}fromJSON(t){super.fromJSON(t),this.points=[];for(let e=0,n=t.points.length;e<n;e++){let s=t.points[e];this.points.push(new gt().fromArray(s))}return this}},Aa=Object.freeze({__proto__:null,ArcCurve:Rr,CatmullRomCurve3:Ir,CubicBezierCurve:Ts,CubicBezierCurve3:Pr,EllipseCurve:Gi,LineCurve:Es,LineCurve3:Lr,QuadraticBezierCurve:ws,QuadraticBezierCurve3:Dr,SplineCurve:As}),Ur=class extends ze{constructor(){super(),this.type="CurvePath",this.curves=[],this.autoClose=!1}add(t){this.curves.push(t)}closePath(){let t=this.curves[0].getPoint(0),e=this.curves[this.curves.length-1].getPoint(1);if(!t.equals(e)){let n=t.isVector2===!0?"LineCurve":"LineCurve3";this.curves.push(new Aa[n](e,t))}return this}getPoint(t,e){let n=t*this.getLength(),s=this.getCurveLengths(),r=0;for(;r<s.length;){if(s[r]>=n){let o=s[r]-n,a=this.curves[r],c=a.getLength(),l=c===0?0:1-o/c;return a.getPointAt(l,e)}r++}return null}getLength(){let t=this.getCurveLengths();return t[t.length-1]}updateArcLengths(){this.needsUpdate=!0,this.cacheLengths=null,this.getCurveLengths()}getCurveLengths(){if(this.cacheLengths&&this.cacheLengths.length===this.curves.length)return this.cacheLengths;let t=[],e=0;for(let n=0,s=this.curves.length;n<s;n++)e+=this.curves[n].getLength(),t.push(e);return this.cacheLengths=t,t}getSpacedPoints(t=40){let e=[];for(let n=0;n<=t;n++)e.push(this.getPoint(n/t));return this.autoClose&&e.push(e[0]),e}getPoints(t=12){let e=[],n;for(let s=0,r=this.curves;s<r.length;s++){let o=r[s],a=o.isEllipseCurve?t*2:o.isLineCurve||o.isLineCurve3?1:o.isSplineCurve?t*o.points.length:t,c=o.getPoints(a);for(let l=0;l<c.length;l++){let u=c[l];n&&n.equals(u)||(e.push(u),n=u)}}return this.autoClose&&e.length>1&&!e[e.length-1].equals(e[0])&&e.push(e[0]),e}copy(t){super.copy(t),this.curves=[];for(let e=0,n=t.curves.length;e<n;e++){let s=t.curves[e];this.curves.push(s.clone())}return this.autoClose=t.autoClose,this}toJSON(){let t=super.toJSON();t.autoClose=this.autoClose,t.curves=[];for(let e=0,n=this.curves.length;e<n;e++){let s=this.curves[e];t.curves.push(s.toJSON())}return t}fromJSON(t){super.fromJSON(t),this.autoClose=t.autoClose,this.curves=[];for(let e=0,n=t.curves.length;e<n;e++){let s=t.curves[e];this.curves.push(new Aa[s.type]().fromJSON(s))}return this}},Cs=class extends Ur{constructor(t){super(),this.type="Path",this.currentPoint=new gt,t&&this.setFromPoints(t)}setFromPoints(t){this.moveTo(t[0].x,t[0].y);for(let e=1,n=t.length;e<n;e++)this.lineTo(t[e].x,t[e].y);return this}moveTo(t,e){return this.currentPoint.set(t,e),this}lineTo(t,e){let n=new Es(this.currentPoint.clone(),new gt(t,e));return this.curves.push(n),this.currentPoint.set(t,e),this}quadraticCurveTo(t,e,n,s){let r=new ws(this.currentPoint.clone(),new gt(t,e),new gt(n,s));return this.curves.push(r),this.currentPoint.set(n,s),this}bezierCurveTo(t,e,n,s,r,o){let a=new Ts(this.currentPoint.clone(),new gt(t,e),new gt(n,s),new gt(r,o));return this.curves.push(a),this.currentPoint.set(r,o),this}splineThru(t){let e=[this.currentPoint.clone()].concat(t),n=new As(e);return this.curves.push(n),this.currentPoint.copy(t[t.length-1]),this}arc(t,e,n,s,r,o){let a=this.currentPoint.x,c=this.currentPoint.y;return this.absarc(t+a,e+c,n,s,r,o),this}absarc(t,e,n,s,r,o){return this.absellipse(t,e,n,n,s,r,o),this}ellipse(t,e,n,s,r,o,a,c){let l=this.currentPoint.x,u=this.currentPoint.y;return this.absellipse(t+l,e+u,n,s,r,o,a,c),this}absellipse(t,e,n,s,r,o,a,c){let l=new Gi(t,e,n,s,r,o,a,c);if(this.curves.length>0){let h=l.getPoint(0);h.equals(this.currentPoint)||this.lineTo(h.x,h.y)}this.curves.push(l);let u=l.getPoint(1);return this.currentPoint.copy(u),this}copy(t){return super.copy(t),this.currentPoint.copy(t.currentPoint),this}toJSON(){let t=super.toJSON();return t.currentPoint=this.currentPoint.toArray(),t}fromJSON(t){return super.fromJSON(t),this.currentPoint.fromArray(t.currentPoint),this}},An=class extends Cs{constructor(t){super(t),this.uuid=Ji(),this.type="Shape",this.holes=[]}getPointsHoles(t){let e=[];for(let n=0,s=this.holes.length;n<s;n++)e[n]=this.holes[n].getPoints(t);return e}extractPoints(t){return{shape:this.getPoints(t),holes:this.getPointsHoles(t)}}copy(t){super.copy(t),this.holes=[];for(let e=0,n=t.holes.length;e<n;e++){let s=t.holes[e];this.holes.push(s.clone())}return this}toJSON(){let t=super.toJSON();t.uuid=this.uuid,t.holes=[];for(let e=0,n=this.holes.length;e<n;e++){let s=this.holes[e];t.holes.push(s.toJSON())}return t}fromJSON(t){super.fromJSON(t),this.uuid=t.uuid,this.holes=[];for(let e=0,n=t.holes.length;e<n;e++){let s=t.holes[e];this.holes.push(new Cs().fromJSON(s))}return this}};function bu(i,t,e=2){let n=t&&t.length,s=n?t[0]*e:i.length,r=qc(i,0,s,e,!0),o=[];if(!r||r.next===r.prev)return o;let a,c,l;if(n&&(r=Cu(i,t,r,e)),i.length>80*e){a=1/0,c=1/0;let u=-1/0,h=-1/0;for(let p=e;p<s;p+=e){let f=i[p],y=i[p+1];f<a&&(a=f),y<c&&(c=y),f>u&&(u=f),y>h&&(h=y)}l=Math.max(u-a,h-c),l=l!==0?32767/l:0}return Rs(r,o,e,a,c,l,0),o}function qc(i,t,e,n,s){let r;if(s===zu(i,t,e,n)>0)for(let o=t;o<e;o+=n)r=Zl(o/n|0,i[o],i[o+1],r);else for(let o=e-n;o>=t;o-=n)r=Zl(o/n|0,i[o],i[o+1],r);return r&&Wi(r,r.next)&&(Ps(r),r=r.next),r}function ui(i,t){if(!i)return i;t||(t=i);let e=i,n;do if(n=!1,!e.steiner&&(Wi(e,e.next)||ue(e.prev,e,e.next)===0)){if(Ps(e),e=t=e.prev,e===e.next)break;n=!0}else e=e.next;while(n||e!==t);return t}function Rs(i,t,e,n,s,r,o){if(!i)return;!o&&r&&Du(i,n,s,r);let a=i;for(;i.prev!==i.next;){let c=i.prev,l=i.next;if(r?Eu(i,n,s,r):Tu(i)){t.push(c.i,i.i,l.i),Ps(i),i=l.next,a=l.next;continue}if(i=l,i===a){o?o===1?(i=wu(ui(i),t),Rs(i,t,e,n,s,r,2)):o===2&&Au(i,t,e,n,s,r):Rs(ui(i),t,e,n,s,r,1);break}}}function Tu(i){let t=i.prev,e=i,n=i.next;if(ue(t,e,n)>=0)return!1;let s=t.x,r=e.x,o=n.x,a=t.y,c=e.y,l=n.y,u=Math.min(s,r,o),h=Math.min(a,c,l),p=Math.max(s,r,o),f=Math.max(a,c,l),y=n.next;for(;y!==t;){if(y.x>=u&&y.x<=p&&y.y>=h&&y.y<=f&&cs(s,a,r,c,o,l,y.x,y.y)&&ue(y.prev,y,y.next)>=0)return!1;y=y.next}return!0}function Eu(i,t,e,n){let s=i.prev,r=i,o=i.next;if(ue(s,r,o)>=0)return!1;let a=s.x,c=r.x,l=o.x,u=s.y,h=r.y,p=o.y,f=Math.min(a,c,l),y=Math.min(u,h,p),v=Math.max(a,c,l),m=Math.max(u,h,p),d=Ca(f,y,t,e,n),g=Ca(v,m,t,e,n),x=i.prevZ,_=i.nextZ;for(;x&&x.z>=d&&_&&_.z<=g;){if(x.x>=f&&x.x<=v&&x.y>=y&&x.y<=m&&x!==s&&x!==o&&cs(a,u,c,h,l,p,x.x,x.y)&&ue(x.prev,x,x.next)>=0||(x=x.prevZ,_.x>=f&&_.x<=v&&_.y>=y&&_.y<=m&&_!==s&&_!==o&&cs(a,u,c,h,l,p,_.x,_.y)&&ue(_.prev,_,_.next)>=0))return!1;_=_.nextZ}for(;x&&x.z>=d;){if(x.x>=f&&x.x<=v&&x.y>=y&&x.y<=m&&x!==s&&x!==o&&cs(a,u,c,h,l,p,x.x,x.y)&&ue(x.prev,x,x.next)>=0)return!1;x=x.prevZ}for(;_&&_.z<=g;){if(_.x>=f&&_.x<=v&&_.y>=y&&_.y<=m&&_!==s&&_!==o&&cs(a,u,c,h,l,p,_.x,_.y)&&ue(_.prev,_,_.next)>=0)return!1;_=_.nextZ}return!0}function wu(i,t){let e=i;do{let n=e.prev,s=e.next.next;!Wi(n,s)&&Zc(n,e,e.next,s)&&Is(n,s)&&Is(s,n)&&(t.push(n.i,e.i,s.i),Ps(e),Ps(e.next),e=i=s),e=e.next}while(e!==i);return ui(e)}function Au(i,t,e,n,s,r){let o=i;do{let a=o.next.next;for(;a!==o.prev;){if(o.i!==a.i&&Fu(o,a)){let c=Jc(o,a);o=ui(o,o.next),c=ui(c,c.next),Rs(o,t,e,n,s,r,0),Rs(c,t,e,n,s,r,0);return}a=a.next}o=o.next}while(o!==i)}function Cu(i,t,e,n){let s=[];for(let r=0,o=t.length;r<o;r++){let a=t[r]*n,c=r<o-1?t[r+1]*n:i.length,l=qc(i,a,c,n,!1);l===l.next&&(l.steiner=!0),s.push(Nu(l))}s.sort(Ru);for(let r=0;r<s.length;r++)e=Iu(s[r],e);return e}function Ru(i,t){let e=i.x-t.x;if(e===0&&(e=i.y-t.y,e===0)){let n=(i.next.y-i.y)/(i.next.x-i.x),s=(t.next.y-t.y)/(t.next.x-t.x);e=n-s}return e}function Iu(i,t){let e=Pu(i,t);if(!e)return t;let n=Jc(e,i);return ui(n,n.next),ui(e,e.next)}function Pu(i,t){let e=t,n=i.x,s=i.y,r=-1/0,o;if(Wi(i,e))return e;do{if(Wi(i,e.next))return e.next;if(s<=e.y&&s>=e.next.y&&e.next.y!==e.y){let h=e.x+(s-e.y)*(e.next.x-e.x)/(e.next.y-e.y);if(h<=n&&h>r&&(r=h,o=e.x<e.next.x?e:e.next,h===n))return o}e=e.next}while(e!==t);if(!o)return null;let a=o,c=o.x,l=o.y,u=1/0;e=o;do{if(n>=e.x&&e.x>=c&&n!==e.x&&Yc(s<l?n:r,s,c,l,s<l?r:n,s,e.x,e.y)){let h=Math.abs(s-e.y)/(n-e.x);Is(e,i)&&(h<u||h===u&&(e.x>o.x||e.x===o.x&&Lu(o,e)))&&(o=e,u=h)}e=e.next}while(e!==a);return o}function Lu(i,t){return ue(i.prev,i,t.prev)<0&&ue(t.next,i,i.next)<0}function Du(i,t,e,n){let s=i;do s.z===0&&(s.z=Ca(s.x,s.y,t,e,n)),s.prevZ=s.prev,s.nextZ=s.next,s=s.next;while(s!==i);s.prevZ.nextZ=null,s.prevZ=null,Uu(s)}function Uu(i){let t,e=1;do{let n=i,s;i=null;let r=null;for(t=0;n;){t++;let o=n,a=0;for(let l=0;l<e&&(a++,o=o.nextZ,!!o);l++);let c=e;for(;a>0||c>0&&o;)a!==0&&(c===0||!o||n.z<=o.z)?(s=n,n=n.nextZ,a--):(s=o,o=o.nextZ,c--),r?r.nextZ=s:i=s,s.prevZ=r,r=s;n=o}r.nextZ=null,e*=2}while(t>1);return i}function Ca(i,t,e,n,s){return i=(i-e)*s|0,t=(t-n)*s|0,i=(i|i<<8)&16711935,i=(i|i<<4)&252645135,i=(i|i<<2)&858993459,i=(i|i<<1)&1431655765,t=(t|t<<8)&16711935,t=(t|t<<4)&252645135,t=(t|t<<2)&858993459,t=(t|t<<1)&1431655765,i|t<<1}function Nu(i){let t=i,e=i;do(t.x<e.x||t.x===e.x&&t.y<e.y)&&(e=t),t=t.next;while(t!==i);return e}function Yc(i,t,e,n,s,r,o,a){return(s-o)*(t-a)>=(i-o)*(r-a)&&(i-o)*(n-a)>=(e-o)*(t-a)&&(e-o)*(r-a)>=(s-o)*(n-a)}function cs(i,t,e,n,s,r,o,a){return!(i===o&&t===a)&&Yc(i,t,e,n,s,r,o,a)}function Fu(i,t){return i.next.i!==t.i&&i.prev.i!==t.i&&!Ou(i,t)&&(Is(i,t)&&Is(t,i)&&Bu(i,t)&&(ue(i.prev,i,t.prev)||ue(i,t.prev,t))||Wi(i,t)&&ue(i.prev,i,i.next)>0&&ue(t.prev,t,t.next)>0)}function ue(i,t,e){return(t.y-i.y)*(e.x-t.x)-(t.x-i.x)*(e.y-t.y)}function Wi(i,t){return i.x===t.x&&i.y===t.y}function Zc(i,t,e,n){let s=mr(ue(i,t,e)),r=mr(ue(i,t,n)),o=mr(ue(e,n,i)),a=mr(ue(e,n,t));return!!(s!==r&&o!==a||s===0&&pr(i,e,t)||r===0&&pr(i,n,t)||o===0&&pr(e,i,n)||a===0&&pr(e,t,n))}function pr(i,t,e){return t.x<=Math.max(i.x,e.x)&&t.x>=Math.min(i.x,e.x)&&t.y<=Math.max(i.y,e.y)&&t.y>=Math.min(i.y,e.y)}function mr(i){return i>0?1:i<0?-1:0}function Ou(i,t){let e=i;do{if(e.i!==i.i&&e.next.i!==i.i&&e.i!==t.i&&e.next.i!==t.i&&Zc(e,e.next,i,t))return!0;e=e.next}while(e!==i);return!1}function Is(i,t){return ue(i.prev,i,i.next)<0?ue(i,t,i.next)>=0&&ue(i,i.prev,t)>=0:ue(i,t,i.prev)<0||ue(i,i.next,t)<0}function Bu(i,t){let e=i,n=!1,s=(i.x+t.x)/2,r=(i.y+t.y)/2;do e.y>r!=e.next.y>r&&e.next.y!==e.y&&s<(e.next.x-e.x)*(r-e.y)/(e.next.y-e.y)+e.x&&(n=!n),e=e.next;while(e!==i);return n}function Jc(i,t){let e=Ra(i.i,i.x,i.y),n=Ra(t.i,t.x,t.y),s=i.next,r=t.prev;return i.next=t,t.prev=i,e.next=s,s.prev=e,n.next=e,e.prev=n,r.next=n,n.prev=r,n}function Zl(i,t,e,n){let s=Ra(i,t,e);return n?(s.next=n.next,s.prev=n,n.next.prev=s,n.next=s):(s.prev=s,s.next=s),s}function Ps(i){i.next.prev=i.prev,i.prev.next=i.next,i.prevZ&&(i.prevZ.nextZ=i.nextZ),i.nextZ&&(i.nextZ.prevZ=i.prevZ)}function Ra(i,t,e){return{i,x:t,y:e,prev:null,next:null,z:0,prevZ:null,nextZ:null,steiner:!1}}function zu(i,t,e,n){let s=0;for(let r=t,o=e-n;r<e;r+=n)s+=(i[o]-i[r])*(i[r+1]+i[o+1]),o=r;return s}var Ia=class{static triangulate(t,e,n=2){return bu(t,e,n)}},oi=class i{static area(t){let e=t.length,n=0;for(let s=e-1,r=0;r<e;s=r++)n+=t[s].x*t[r].y-t[r].x*t[s].y;return n*.5}static isClockWise(t){return i.area(t)<0}static triangulateShape(t,e){let n=[],s=[],r=[];Jl(t),$l(n,t);let o=t.length;e.forEach(Jl);for(let c=0;c<e.length;c++)s.push(o),o+=e[c].length,$l(n,e[c]);let a=Ia.triangulate(n,s);for(let c=0;c<a.length;c+=3)r.push(a.slice(c,c+3));return r}};function Jl(i){let t=i.length;t>2&&i[t-1].equals(i[0])&&i.pop()}function $l(i,t){for(let e=0;e<t.length;e++)i.push(t[e].x),i.push(t[e].y)}var qn=class i extends qe{constructor(t=new An([new gt(.5,.5),new gt(-.5,.5),new gt(-.5,-.5),new gt(.5,-.5)]),e={}){super(),this.type="ExtrudeGeometry",this.parameters={shapes:t,options:e},t=Array.isArray(t)?t:[t];let n=this,s=[],r=[];for(let a=0,c=t.length;a<c;a++){let l=t[a];o(l)}this.setAttribute("position",new pe(s,3)),this.setAttribute("uv",new pe(r,2)),this.computeVertexNormals();function o(a){let c=[],l=e.curveSegments!==void 0?e.curveSegments:12,u=e.steps!==void 0?e.steps:1,h=e.depth!==void 0?e.depth:1,p=e.bevelEnabled!==void 0?e.bevelEnabled:!0,f=e.bevelThickness!==void 0?e.bevelThickness:.2,y=e.bevelSize!==void 0?e.bevelSize:f-.1,v=e.bevelOffset!==void 0?e.bevelOffset:0,m=e.bevelSegments!==void 0?e.bevelSegments:3,d=e.extrudePath,g=e.UVGenerator!==void 0?e.UVGenerator:ku,x,_=!1,E,T,A,I;d&&(x=d.getSpacedPoints(u),_=!0,p=!1,E=d.computeFrenetFrames(u,!1),T=new U,A=new U,I=new U),p||(m=0,f=0,y=0,v=0);let b=a.extractPoints(l),S=b.shape,R=b.holes;if(!oi.isClockWise(S)){S=S.reverse();for(let st=0,j=R.length;st<j;st++){let K=R[st];oi.isClockWise(K)&&(R[st]=K.reverse())}}function L(st){let K=10000000000000001e-36,$=st[0];for(let dt=1;dt<=st.length;dt++){let rt=dt%st.length,ft=st[rt],kt=ft.x-$.x,zt=ft.y-$.y,C=kt*kt+zt*zt,M=Math.max(Math.abs(ft.x),Math.abs(ft.y),Math.abs($.x),Math.abs($.y)),V=K*M*M;if(C<=V){st.splice(rt,1),dt--;continue}$=ft}}L(S),R.forEach(L);let z=R.length,F=S;for(let st=0;st<z;st++){let j=R[st];S=S.concat(j)}function B(st,j,K){return j||console.error("THREE.ExtrudeGeometry: vec does not exist"),st.clone().addScaledVector(j,K)}let G=S.length;function H(st,j,K){let $,dt,rt,ft=st.x-j.x,kt=st.y-j.y,zt=K.x-st.x,C=K.y-st.y,M=ft*ft+kt*kt,V=ft*C-kt*zt;if(Math.abs(V)>Number.EPSILON){let Y=Math.sqrt(M),nt=Math.sqrt(zt*zt+C*C),Z=j.x-kt/Y,Rt=j.y+ft/Y,ht=K.x-C/nt,wt=K.y+zt/nt,At=((ht-Z)*C-(wt-Rt)*zt)/(ft*C-kt*zt);$=Z+ft*At-st.x,dt=Rt+kt*At-st.y;let ot=$*$+dt*dt;if(ot<=2)return new gt($,dt);rt=Math.sqrt(ot/2)}else{let Y=!1;ft>Number.EPSILON?zt>Number.EPSILON&&(Y=!0):ft<-Number.EPSILON?zt<-Number.EPSILON&&(Y=!0):Math.sign(kt)===Math.sign(C)&&(Y=!0),Y?($=-kt,dt=ft,rt=Math.sqrt(M)):($=ft,dt=kt,rt=Math.sqrt(M/2))}return new gt($/rt,dt/rt)}let it=[];for(let st=0,j=F.length,K=j-1,$=st+1;st<j;st++,K++,$++)K===j&&(K=0),$===j&&($=0),it[st]=H(F[st],F[K],F[$]);let Q=[],q,ut=it.concat();for(let st=0,j=z;st<j;st++){let K=R[st];q=[];for(let $=0,dt=K.length,rt=dt-1,ft=$+1;$<dt;$++,rt++,ft++)rt===dt&&(rt=0),ft===dt&&(ft=0),q[$]=H(K[$],K[rt],K[ft]);Q.push(q),ut=ut.concat(q)}let St;if(m===0)St=oi.triangulateShape(F,R);else{let st=[],j=[];for(let K=0;K<m;K++){let $=K/m,dt=f*Math.cos($*Math.PI/2),rt=y*Math.sin($*Math.PI/2)+v;for(let ft=0,kt=F.length;ft<kt;ft++){let zt=B(F[ft],it[ft],rt);Pt(zt.x,zt.y,-dt),$===0&&st.push(zt)}for(let ft=0,kt=z;ft<kt;ft++){let zt=R[ft];q=Q[ft];let C=[];for(let M=0,V=zt.length;M<V;M++){let Y=B(zt[M],q[M],rt);Pt(Y.x,Y.y,-dt),$===0&&C.push(Y)}$===0&&j.push(C)}}St=oi.triangulateShape(st,j)}let Ft=St.length,qt=y+v;for(let st=0;st<G;st++){let j=p?B(S[st],ut[st],qt):S[st];_?(A.copy(E.normals[0]).multiplyScalar(j.x),T.copy(E.binormals[0]).multiplyScalar(j.y),I.copy(x[0]).add(A).add(T),Pt(I.x,I.y,I.z)):Pt(j.x,j.y,0)}for(let st=1;st<=u;st++)for(let j=0;j<G;j++){let K=p?B(S[j],ut[j],qt):S[j];_?(A.copy(E.normals[st]).multiplyScalar(K.x),T.copy(E.binormals[st]).multiplyScalar(K.y),I.copy(x[st]).add(A).add(T),Pt(I.x,I.y,I.z)):Pt(K.x,K.y,h/u*st)}for(let st=m-1;st>=0;st--){let j=st/m,K=f*Math.cos(j*Math.PI/2),$=y*Math.sin(j*Math.PI/2)+v;for(let dt=0,rt=F.length;dt<rt;dt++){let ft=B(F[dt],it[dt],$);Pt(ft.x,ft.y,h+K)}for(let dt=0,rt=R.length;dt<rt;dt++){let ft=R[dt];q=Q[dt];for(let kt=0,zt=ft.length;kt<zt;kt++){let C=B(ft[kt],q[kt],$);_?Pt(C.x,C.y+x[u-1].y,x[u-1].x+K):Pt(C.x,C.y,h+K)}}}J(),et();function J(){let st=s.length/3;if(p){let j=0,K=G*j;for(let $=0;$<Ft;$++){let dt=St[$];Et(dt[2]+K,dt[1]+K,dt[0]+K)}j=u+m*2,K=G*j;for(let $=0;$<Ft;$++){let dt=St[$];Et(dt[0]+K,dt[1]+K,dt[2]+K)}}else{for(let j=0;j<Ft;j++){let K=St[j];Et(K[2],K[1],K[0])}for(let j=0;j<Ft;j++){let K=St[j];Et(K[0]+G*u,K[1]+G*u,K[2]+G*u)}}n.addGroup(st,s.length/3-st,0)}function et(){let st=s.length/3,j=0;Mt(F,j),j+=F.length;for(let K=0,$=R.length;K<$;K++){let dt=R[K];Mt(dt,j),j+=dt.length}n.addGroup(st,s.length/3-st,1)}function Mt(st,j){let K=st.length;for(;--K>=0;){let $=K,dt=K-1;dt<0&&(dt=st.length-1);for(let rt=0,ft=u+m*2;rt<ft;rt++){let kt=G*rt,zt=G*(rt+1),C=j+$+kt,M=j+dt+kt,V=j+dt+zt,Y=j+$+zt;Zt(C,M,V,Y)}}}function Pt(st,j,K){c.push(st),c.push(j),c.push(K)}function Et(st,j,K){ie(st),ie(j),ie(K);let $=s.length/3,dt=g.generateTopUV(n,s,$-3,$-2,$-1);P(dt[0]),P(dt[1]),P(dt[2])}function Zt(st,j,K,$){ie(st),ie(j),ie($),ie(j),ie(K),ie($);let dt=s.length/3,rt=g.generateSideWallUV(n,s,dt-6,dt-3,dt-2,dt-1);P(rt[0]),P(rt[1]),P(rt[3]),P(rt[1]),P(rt[2]),P(rt[3])}function ie(st){s.push(c[st*3+0]),s.push(c[st*3+1]),s.push(c[st*3+2])}function P(st){r.push(st.x),r.push(st.y)}}}copy(t){return super.copy(t),this.parameters=Object.assign({},t.parameters),this}toJSON(){let t=super.toJSON(),e=this.parameters.shapes,n=this.parameters.options;return Vu(e,n,t)}static fromJSON(t,e){let n=[];for(let r=0,o=t.shapes.length;r<o;r++){let a=e[t.shapes[r]];n.push(a)}let s=t.options.extrudePath;return s!==void 0&&(t.options.extrudePath=new Aa[s.type]().fromJSON(s)),new i(n,t.options)}},ku={generateTopUV:function(i,t,e,n,s){let r=t[e*3],o=t[e*3+1],a=t[n*3],c=t[n*3+1],l=t[s*3],u=t[s*3+1];return[new gt(r,o),new gt(a,c),new gt(l,u)]},generateSideWallUV:function(i,t,e,n,s,r){let o=t[e*3],a=t[e*3+1],c=t[e*3+2],l=t[n*3],u=t[n*3+1],h=t[n*3+2],p=t[s*3],f=t[s*3+1],y=t[s*3+2],v=t[r*3],m=t[r*3+1],d=t[r*3+2];return Math.abs(a-u)<Math.abs(o-l)?[new gt(o,1-c),new gt(l,1-h),new gt(p,1-y),new gt(v,1-d)]:[new gt(a,1-c),new gt(u,1-h),new gt(f,1-y),new gt(m,1-d)]}};function Vu(i,t,e){if(e.shapes=[],Array.isArray(i))for(let n=0,s=i.length;n<s;n++){let r=i[n];e.shapes.push(r.uuid)}else e.shapes.push(i.uuid);return e.options=Object.assign({},t),t.extrudePath!==void 0&&(e.options.extrudePath=t.extrudePath.toJSON()),e}var Cn=class i extends qe{constructor(t=1,e=1,n=1,s=1){super(),this.type="PlaneGeometry",this.parameters={width:t,height:e,widthSegments:n,heightSegments:s};let r=t/2,o=e/2,a=Math.floor(n),c=Math.floor(s),l=a+1,u=c+1,h=t/a,p=e/c,f=[],y=[],v=[],m=[];for(let d=0;d<u;d++){let g=d*p-o;for(let x=0;x<l;x++){let _=x*h-r;y.push(_,-g,0),v.push(0,0,1),m.push(x/a),m.push(1-d/c)}}for(let d=0;d<c;d++)for(let g=0;g<a;g++){let x=g+l*d,_=g+l*(d+1),E=g+1+l*(d+1),T=g+1+l*d;f.push(x,_,T),f.push(_,E,T)}this.setIndex(f),this.setAttribute("position",new pe(y,3)),this.setAttribute("normal",new pe(v,3)),this.setAttribute("uv",new pe(m,2))}copy(t){return super.copy(t),this.parameters=Object.assign({},t.parameters),this}static fromJSON(t){return new i(t.width,t.height,t.widthSegments,t.heightSegments)}};var Ls=class i extends qe{constructor(t=1,e=32,n=16,s=0,r=Math.PI*2,o=0,a=Math.PI){super(),this.type="SphereGeometry",this.parameters={radius:t,widthSegments:e,heightSegments:n,phiStart:s,phiLength:r,thetaStart:o,thetaLength:a},e=Math.max(3,Math.floor(e)),n=Math.max(2,Math.floor(n));let c=Math.min(o+a,Math.PI),l=0,u=[],h=new U,p=new U,f=[],y=[],v=[],m=[];for(let d=0;d<=n;d++){let g=[],x=d/n,_=0;d===0&&o===0?_=.5/e:d===n&&c===Math.PI&&(_=-.5/e);for(let E=0;E<=e;E++){let T=E/e;h.x=-t*Math.cos(s+T*r)*Math.sin(o+x*a),h.y=t*Math.cos(o+x*a),h.z=t*Math.sin(s+T*r)*Math.sin(o+x*a),y.push(h.x,h.y,h.z),p.copy(h).normalize(),v.push(p.x,p.y,p.z),m.push(T+_,1-x),g.push(l++)}u.push(g)}for(let d=0;d<n;d++)for(let g=0;g<e;g++){let x=u[d][g+1],_=u[d][g],E=u[d+1][g],T=u[d+1][g+1];(d!==0||o>0)&&f.push(x,_,T),(d!==n-1||c<Math.PI)&&f.push(_,E,T)}this.setIndex(f),this.setAttribute("position",new pe(y,3)),this.setAttribute("normal",new pe(v,3)),this.setAttribute("uv",new pe(m,2))}copy(t){return super.copy(t),this.parameters=Object.assign({},t.parameters),this}static fromJSON(t){return new i(t.radius,t.widthSegments,t.heightSegments,t.phiStart,t.phiLength,t.thetaStart,t.thetaLength)}};var Ds=class i extends qe{constructor(t=1,e=.4,n=12,s=48,r=Math.PI*2){super(),this.type="TorusGeometry",this.parameters={radius:t,tube:e,radialSegments:n,tubularSegments:s,arc:r},n=Math.floor(n),s=Math.floor(s);let o=[],a=[],c=[],l=[],u=new U,h=new U,p=new U;for(let f=0;f<=n;f++)for(let y=0;y<=s;y++){let v=y/s*r,m=f/n*Math.PI*2;h.x=(t+e*Math.cos(m))*Math.cos(v),h.y=(t+e*Math.cos(m))*Math.sin(v),h.z=e*Math.sin(m),a.push(h.x,h.y,h.z),u.x=t*Math.cos(v),u.y=t*Math.sin(v),p.subVectors(h,u).normalize(),c.push(p.x,p.y,p.z),l.push(y/s),l.push(f/n)}for(let f=1;f<=n;f++)for(let y=1;y<=s;y++){let v=(s+1)*f+y-1,m=(s+1)*(f-1)+y-1,d=(s+1)*(f-1)+y,g=(s+1)*f+y;o.push(v,m,g),o.push(m,d,g)}this.setIndex(o),this.setAttribute("position",new pe(a,3)),this.setAttribute("normal",new pe(c,3)),this.setAttribute("uv",new pe(l,2))}copy(t){return super.copy(t),this.parameters=Object.assign({},t.parameters),this}static fromJSON(t){return new i(t.radius,t.tube,t.radialSegments,t.tubularSegments,t.arc)}};var Yn=class extends Wn{constructor(t){super(),this.isMeshStandardMaterial=!0,this.type="MeshStandardMaterial",this.defines={STANDARD:""},this.color=new Xt(16777215),this.roughness=1,this.metalness=0,this.map=null,this.lightMap=null,this.lightMapIntensity=1,this.aoMap=null,this.aoMapIntensity=1,this.emissive=new Xt(0),this.emissiveIntensity=1,this.emissiveMap=null,this.bumpMap=null,this.bumpScale=1,this.normalMap=null,this.normalMapType=$a,this.normalScale=new gt(1,1),this.displacementMap=null,this.displacementScale=1,this.displacementBias=0,this.roughnessMap=null,this.metalnessMap=null,this.alphaMap=null,this.envMap=null,this.envMapRotation=new en,this.envMapIntensity=1,this.wireframe=!1,this.wireframeLinewidth=1,this.wireframeLinecap="round",this.wireframeLinejoin="round",this.flatShading=!1,this.fog=!0,this.setValues(t)}copy(t){return super.copy(t),this.defines={STANDARD:""},this.color.copy(t.color),this.roughness=t.roughness,this.metalness=t.metalness,this.map=t.map,this.lightMap=t.lightMap,this.lightMapIntensity=t.lightMapIntensity,this.aoMap=t.aoMap,this.aoMapIntensity=t.aoMapIntensity,this.emissive.copy(t.emissive),this.emissiveMap=t.emissiveMap,this.emissiveIntensity=t.emissiveIntensity,this.bumpMap=t.bumpMap,this.bumpScale=t.bumpScale,this.normalMap=t.normalMap,this.normalMapType=t.normalMapType,this.normalScale.copy(t.normalScale),this.displacementMap=t.displacementMap,this.displacementScale=t.displacementScale,this.displacementBias=t.displacementBias,this.roughnessMap=t.roughnessMap,this.metalnessMap=t.metalnessMap,this.alphaMap=t.alphaMap,this.envMap=t.envMap,this.envMapRotation.copy(t.envMapRotation),this.envMapIntensity=t.envMapIntensity,this.wireframe=t.wireframe,this.wireframeLinewidth=t.wireframeLinewidth,this.wireframeLinecap=t.wireframeLinecap,this.wireframeLinejoin=t.wireframeLinejoin,this.flatShading=t.flatShading,this.fog=t.fog,this}};var Nr=class extends Wn{constructor(t){super(),this.isMeshDepthMaterial=!0,this.type="MeshDepthMaterial",this.depthPacking=Lc,this.map=null,this.alphaMap=null,this.displacementMap=null,this.displacementScale=1,this.displacementBias=0,this.wireframe=!1,this.wireframeLinewidth=1,this.setValues(t)}copy(t){return super.copy(t),this.depthPacking=t.depthPacking,this.map=t.map,this.alphaMap=t.alphaMap,this.displacementMap=t.displacementMap,this.displacementScale=t.displacementScale,this.displacementBias=t.displacementBias,this.wireframe=t.wireframe,this.wireframeLinewidth=t.wireframeLinewidth,this}},Fr=class extends Wn{constructor(t){super(),this.isMeshDistanceMaterial=!0,this.type="MeshDistanceMaterial",this.map=null,this.alphaMap=null,this.displacementMap=null,this.displacementScale=1,this.displacementBias=0,this.setValues(t)}copy(t){return super.copy(t),this.map=t.map,this.alphaMap=t.alphaMap,this.displacementMap=t.displacementMap,this.displacementScale=t.displacementScale,this.displacementBias=t.displacementBias,this}};function gr(i,t){return!i||i.constructor===t?i:typeof t.BYTES_PER_ELEMENT=="number"?new t(i):Array.prototype.slice.call(i)}function Hu(i){return ArrayBuffer.isView(i)&&!(i instanceof DataView)}var di=class{constructor(t,e,n,s){this.parameterPositions=t,this._cachedIndex=0,this.resultBuffer=s!==void 0?s:new e.constructor(n),this.sampleValues=e,this.valueSize=n,this.settings=null,this.DefaultSettings_={}}evaluate(t){let e=this.parameterPositions,n=this._cachedIndex,s=e[n],r=e[n-1];n:{t:{let o;e:{i:if(!(t<s)){for(let a=n+2;;){if(s===void 0){if(t<r)break i;return n=e.length,this._cachedIndex=n,this.copySampleValue_(n-1)}if(n===a)break;if(r=s,s=e[++n],t<s)break t}o=e.length;break e}if(!(t>=r)){let a=e[1];t<a&&(n=2,r=a);for(let c=n-2;;){if(r===void 0)return this._cachedIndex=0,this.copySampleValue_(0);if(n===c)break;if(s=r,r=e[--n-1],t>=r)break t}o=n,n=0;break e}break n}for(;n<o;){let a=n+o>>>1;t<e[a]?o=a:n=a+1}if(s=e[n],r=e[n-1],r===void 0)return this._cachedIndex=0,this.copySampleValue_(0);if(s===void 0)return n=e.length,this._cachedIndex=n,this.copySampleValue_(n-1)}this._cachedIndex=n,this.intervalChanged_(n,r,s)}return this.interpolate_(n,r,t,s)}getSettings_(){return this.settings||this.DefaultSettings_}copySampleValue_(t){let e=this.resultBuffer,n=this.sampleValues,s=this.valueSize,r=t*s;for(let o=0;o!==s;++o)e[o]=n[r+o];return e}interpolate_(){throw new Error("call to abstract method")}intervalChanged_(){}},Or=class extends di{constructor(t,e,n,s){super(t,e,n,s),this._weightPrev=-0,this._offsetPrev=-0,this._weightNext=-0,this._offsetNext=-0,this.DefaultSettings_={endingStart:Sa,endingEnd:Sa}}intervalChanged_(t,e,n){let s=this.parameterPositions,r=t-2,o=t+1,a=s[r],c=s[o];if(a===void 0)switch(this.getSettings_().endingStart){case ba:r=t,a=2*e-n;break;case Ta:r=s.length-2,a=e+s[r]-s[r+1];break;default:r=t,a=n}if(c===void 0)switch(this.getSettings_().endingEnd){case ba:o=t,c=2*n-e;break;case Ta:o=1,c=n+s[1]-s[0];break;default:o=t-1,c=e}let l=(n-e)*.5,u=this.valueSize;this._weightPrev=l/(e-a),this._weightNext=l/(c-n),this._offsetPrev=r*u,this._offsetNext=o*u}interpolate_(t,e,n,s){let r=this.resultBuffer,o=this.sampleValues,a=this.valueSize,c=t*a,l=c-a,u=this._offsetPrev,h=this._offsetNext,p=this._weightPrev,f=this._weightNext,y=(n-e)/(s-e),v=y*y,m=v*y,d=-p*m+2*p*v-p*y,g=(1+p)*m+(-1.5-2*p)*v+(-.5+p)*y+1,x=(-1-f)*m+(1.5+f)*v+.5*y,_=f*m-f*v;for(let E=0;E!==a;++E)r[E]=d*o[u+E]+g*o[l+E]+x*o[c+E]+_*o[h+E];return r}},Br=class extends di{constructor(t,e,n,s){super(t,e,n,s)}interpolate_(t,e,n,s){let r=this.resultBuffer,o=this.sampleValues,a=this.valueSize,c=t*a,l=c-a,u=(n-e)/(s-e),h=1-u;for(let p=0;p!==a;++p)r[p]=o[l+p]*h+o[c+p]*u;return r}},zr=class extends di{constructor(t,e,n,s){super(t,e,n,s)}interpolate_(t){return this.copySampleValue_(t-1)}},ke=class{constructor(t,e,n,s){if(t===void 0)throw new Error("THREE.KeyframeTrack: track name is undefined");if(e===void 0||e.length===0)throw new Error("THREE.KeyframeTrack: no keyframes in track named "+t);this.name=t,this.times=gr(e,this.TimeBufferType),this.values=gr(n,this.ValueBufferType),this.setInterpolation(s||this.DefaultInterpolation)}static toJSON(t){let e=t.constructor,n;if(e.toJSON!==this.toJSON)n=e.toJSON(t);else{n={name:t.name,times:gr(t.times,Array),values:gr(t.values,Array)};let s=t.getInterpolation();s!==t.DefaultInterpolation&&(n.interpolation=s)}return n.type=t.ValueTypeName,n}InterpolantFactoryMethodDiscrete(t){return new zr(this.times,this.values,this.getValueSize(),t)}InterpolantFactoryMethodLinear(t){return new Br(this.times,this.values,this.getValueSize(),t)}InterpolantFactoryMethodSmooth(t){return new Or(this.times,this.values,this.getValueSize(),t)}setInterpolation(t){let e;switch(t){case ds:e=this.InterpolantFactoryMethodDiscrete;break;case Sr:e=this.InterpolantFactoryMethodLinear;break;case _r:e=this.InterpolantFactoryMethodSmooth;break}if(e===void 0){let n="unsupported interpolation for "+this.ValueTypeName+" keyframe track named "+this.name;if(this.createInterpolant===void 0)if(t!==this.DefaultInterpolation)this.setInterpolation(this.DefaultInterpolation);else throw new Error(n);return console.warn("THREE.KeyframeTrack:",n),this}return this.createInterpolant=e,this}getInterpolation(){switch(this.createInterpolant){case this.InterpolantFactoryMethodDiscrete:return ds;case this.InterpolantFactoryMethodLinear:return Sr;case this.InterpolantFactoryMethodSmooth:return _r}}getValueSize(){return this.values.length/this.times.length}shift(t){if(t!==0){let e=this.times;for(let n=0,s=e.length;n!==s;++n)e[n]+=t}return this}scale(t){if(t!==1){let e=this.times;for(let n=0,s=e.length;n!==s;++n)e[n]*=t}return this}trim(t,e){let n=this.times,s=n.length,r=0,o=s-1;for(;r!==s&&n[r]<t;)++r;for(;o!==-1&&n[o]>e;)--o;if(++o,r!==0||o!==s){r>=o&&(o=Math.max(o,1),r=o-1);let a=this.getValueSize();this.times=n.slice(r,o),this.values=this.values.slice(r*a,o*a)}return this}validate(){let t=!0,e=this.getValueSize();e-Math.floor(e)!==0&&(console.error("THREE.KeyframeTrack: Invalid value size in track.",this),t=!1);let n=this.times,s=this.values,r=n.length;r===0&&(console.error("THREE.KeyframeTrack: Track is empty.",this),t=!1);let o=null;for(let a=0;a!==r;a++){let c=n[a];if(typeof c=="number"&&isNaN(c)){console.error("THREE.KeyframeTrack: Time is not a valid number.",this,a,c),t=!1;break}if(o!==null&&o>c){console.error("THREE.KeyframeTrack: Out of order keys.",this,a,c,o),t=!1;break}o=c}if(s!==void 0&&Hu(s))for(let a=0,c=s.length;a!==c;++a){let l=s[a];if(isNaN(l)){console.error("THREE.KeyframeTrack: Value is not a valid number.",this,a,l),t=!1;break}}return t}optimize(){let t=this.times.slice(),e=this.values.slice(),n=this.getValueSize(),s=this.getInterpolation()===_r,r=t.length-1,o=1;for(let a=1;a<r;++a){let c=!1,l=t[a],u=t[a+1];if(l!==u&&(a!==1||l!==t[0]))if(s)c=!0;else{let h=a*n,p=h-n,f=h+n;for(let y=0;y!==n;++y){let v=e[h+y];if(v!==e[p+y]||v!==e[f+y]){c=!0;break}}}if(c){if(a!==o){t[o]=t[a];let h=a*n,p=o*n;for(let f=0;f!==n;++f)e[p+f]=e[h+f]}++o}}if(r>0){t[o]=t[r];for(let a=r*n,c=o*n,l=0;l!==n;++l)e[c+l]=e[a+l];++o}return o!==t.length?(this.times=t.slice(0,o),this.values=e.slice(0,o*n)):(this.times=t,this.values=e),this}clone(){let t=this.times.slice(),e=this.values.slice(),n=this.constructor,s=new n(this.name,t,e);return s.createInterpolant=this.createInterpolant,s}};ke.prototype.ValueTypeName="";ke.prototype.TimeBufferType=Float32Array;ke.prototype.ValueBufferType=Float32Array;ke.prototype.DefaultInterpolation=Sr;var Zn=class extends ke{constructor(t,e,n){super(t,e,n)}};Zn.prototype.ValueTypeName="bool";Zn.prototype.ValueBufferType=Array;Zn.prototype.DefaultInterpolation=ds;Zn.prototype.InterpolantFactoryMethodLinear=void 0;Zn.prototype.InterpolantFactoryMethodSmooth=void 0;var kr=class extends ke{constructor(t,e,n,s){super(t,e,n,s)}};kr.prototype.ValueTypeName="color";var Vr=class extends ke{constructor(t,e,n,s){super(t,e,n,s)}};Vr.prototype.ValueTypeName="number";var Hr=class extends di{constructor(t,e,n,s){super(t,e,n,s)}interpolate_(t,e,n,s){let r=this.resultBuffer,o=this.sampleValues,a=this.valueSize,c=(n-e)/(s-e),l=t*a;for(let u=l+a;l!==u;l+=4)tn.slerpFlat(r,0,o,l-a,o,l,c);return r}},Us=class extends ke{constructor(t,e,n,s){super(t,e,n,s)}InterpolantFactoryMethodLinear(t){return new Hr(this.times,this.values,this.getValueSize(),t)}};Us.prototype.ValueTypeName="quaternion";Us.prototype.InterpolantFactoryMethodSmooth=void 0;var Jn=class extends ke{constructor(t,e,n){super(t,e,n)}};Jn.prototype.ValueTypeName="string";Jn.prototype.ValueBufferType=Array;Jn.prototype.DefaultInterpolation=ds;Jn.prototype.InterpolantFactoryMethodLinear=void 0;Jn.prototype.InterpolantFactoryMethodSmooth=void 0;var Gr=class extends ke{constructor(t,e,n,s){super(t,e,n,s)}};Gr.prototype.ValueTypeName="vector";var Wr=class{constructor(t,e,n){let s=this,r=!1,o=0,a=0,c,l=[];this.onStart=void 0,this.onLoad=t,this.onProgress=e,this.onError=n,this.abortController=new AbortController,this.itemStart=function(u){a++,r===!1&&s.onStart!==void 0&&s.onStart(u,o,a),r=!0},this.itemEnd=function(u){o++,s.onProgress!==void 0&&s.onProgress(u,o,a),o===a&&(r=!1,s.onLoad!==void 0&&s.onLoad())},this.itemError=function(u){s.onError!==void 0&&s.onError(u)},this.resolveURL=function(u){return c?c(u):u},this.setURLModifier=function(u){return c=u,this},this.addHandler=function(u,h){return l.push(u,h),this},this.removeHandler=function(u){let h=l.indexOf(u);return h!==-1&&l.splice(h,2),this},this.getHandler=function(u){for(let h=0,p=l.length;h<p;h+=2){let f=l[h],y=l[h+1];if(f.global&&(f.lastIndex=0),f.test(u))return y}return null},this.abort=function(){return this.abortController.abort(),this.abortController=new AbortController,this}}},$c=new Wr,Xr=class{constructor(t){this.manager=t!==void 0?t:$c,this.crossOrigin="anonymous",this.withCredentials=!1,this.path="",this.resourcePath="",this.requestHeader={}}load(){}loadAsync(t,e){let n=this;return new Promise(function(s,r){n.load(t,s,e,r)})}parse(){}setCrossOrigin(t){return this.crossOrigin=t,this}setWithCredentials(t){return this.withCredentials=t,this}setPath(t){return this.path=t,this}setResourcePath(t){return this.resourcePath=t,this}setRequestHeader(t){return this.requestHeader=t,this}abort(){return this}};Xr.DEFAULT_MATERIAL_NAME="__DEFAULT";var Ns=class extends ve{constructor(t,e=1){super(),this.isLight=!0,this.type="Light",this.color=new Xt(t),this.intensity=e}dispose(){}copy(t,e){return super.copy(t,e),this.color.copy(t.color),this.intensity=t.intensity,this}toJSON(t){let e=super.toJSON(t);return e.object.color=this.color.getHex(),e.object.intensity=this.intensity,this.groundColor!==void 0&&(e.object.groundColor=this.groundColor.getHex()),this.distance!==void 0&&(e.object.distance=this.distance),this.angle!==void 0&&(e.object.angle=this.angle),this.decay!==void 0&&(e.object.decay=this.decay),this.penumbra!==void 0&&(e.object.penumbra=this.penumbra),this.shadow!==void 0&&(e.object.shadow=this.shadow.toJSON()),this.target!==void 0&&(e.object.target=this.target.uuid),e}},fi=class extends Ns{constructor(t,e,n){super(t,n),this.isHemisphereLight=!0,this.type="HemisphereLight",this.position.copy(ve.DEFAULT_UP),this.updateMatrix(),this.groundColor=new Xt(e)}copy(t,e){return super.copy(t,e),this.groundColor.copy(t.groundColor),this}},Ma=new re,Kl=new U,Ql=new U,Pa=class{constructor(t){this.camera=t,this.intensity=1,this.bias=0,this.normalBias=0,this.radius=1,this.blurSamples=8,this.mapSize=new gt(512,512),this.mapType=sn,this.map=null,this.mapPass=null,this.matrix=new re,this.autoUpdate=!0,this.needsUpdate=!1,this._frustum=new Hi,this._frameExtents=new gt(1,1),this._viewportCount=1,this._viewports=[new de(0,0,1,1)]}getViewportCount(){return this._viewportCount}getFrustum(){return this._frustum}updateMatrices(t){let e=this.camera,n=this.matrix;Kl.setFromMatrixPosition(t.matrixWorld),e.position.copy(Kl),Ql.setFromMatrixPosition(t.target.matrixWorld),e.lookAt(Ql),e.updateMatrixWorld(),Ma.multiplyMatrices(e.projectionMatrix,e.matrixWorldInverse),this._frustum.setFromProjectionMatrix(Ma,e.coordinateSystem,e.reversedDepth),e.reversedDepth?n.set(.5,0,0,.5,0,.5,0,.5,0,0,1,0,0,0,0,1):n.set(.5,0,0,.5,0,.5,0,.5,0,0,.5,.5,0,0,0,1),n.multiply(Ma)}getViewport(t){return this._viewports[t]}getFrameExtents(){return this._frameExtents}dispose(){this.map&&this.map.dispose(),this.mapPass&&this.mapPass.dispose()}copy(t){return this.camera=t.camera.clone(),this.intensity=t.intensity,this.bias=t.bias,this.radius=t.radius,this.autoUpdate=t.autoUpdate,this.needsUpdate=t.needsUpdate,this.normalBias=t.normalBias,this.blurSamples=t.blurSamples,this.mapSize.copy(t.mapSize),this}clone(){return new this.constructor().copy(this)}toJSON(){let t={};return this.intensity!==1&&(t.intensity=this.intensity),this.bias!==0&&(t.bias=this.bias),this.normalBias!==0&&(t.normalBias=this.normalBias),this.radius!==1&&(t.radius=this.radius),(this.mapSize.x!==512||this.mapSize.y!==512)&&(t.mapSize=this.mapSize.toArray()),t.camera=this.camera.toJSON(!1).object,delete t.camera.matrix,t}};var Rn=class extends vs{constructor(t=-1,e=1,n=1,s=-1,r=.1,o=2e3){super(),this.isOrthographicCamera=!0,this.type="OrthographicCamera",this.zoom=1,this.view=null,this.left=t,this.right=e,this.top=n,this.bottom=s,this.near=r,this.far=o,this.updateProjectionMatrix()}copy(t,e){return super.copy(t,e),this.left=t.left,this.right=t.right,this.top=t.top,this.bottom=t.bottom,this.near=t.near,this.far=t.far,this.zoom=t.zoom,this.view=t.view===null?null:Object.assign({},t.view),this}setViewOffset(t,e,n,s,r,o){this.view===null&&(this.view={enabled:!0,fullWidth:1,fullHeight:1,offsetX:0,offsetY:0,width:1,height:1}),this.view.enabled=!0,this.view.fullWidth=t,this.view.fullHeight=e,this.view.offsetX=n,this.view.offsetY=s,this.view.width=r,this.view.height=o,this.updateProjectionMatrix()}clearViewOffset(){this.view!==null&&(this.view.enabled=!1),this.updateProjectionMatrix()}updateProjectionMatrix(){let t=(this.right-this.left)/(2*this.zoom),e=(this.top-this.bottom)/(2*this.zoom),n=(this.right+this.left)/2,s=(this.top+this.bottom)/2,r=n-t,o=n+t,a=s+e,c=s-e;if(this.view!==null&&this.view.enabled){let l=(this.right-this.left)/this.view.fullWidth/this.zoom,u=(this.top-this.bottom)/this.view.fullHeight/this.zoom;r+=l*this.view.offsetX,o=r+l*this.view.width,a-=u*this.view.offsetY,c=a-u*this.view.height}this.projectionMatrix.makeOrthographic(r,o,a,c,this.near,this.far,this.coordinateSystem,this.reversedDepth),this.projectionMatrixInverse.copy(this.projectionMatrix).invert()}toJSON(t){let e=super.toJSON(t);return e.object.zoom=this.zoom,e.object.left=this.left,e.object.right=this.right,e.object.top=this.top,e.object.bottom=this.bottom,e.object.near=this.near,e.object.far=this.far,this.view!==null&&(e.object.view=Object.assign({},this.view)),e}},La=class extends Pa{constructor(){super(new Rn(-5,5,5,-5,.5,500)),this.isDirectionalLightShadow=!0}},In=class extends Ns{constructor(t,e){super(t,e),this.isDirectionalLight=!0,this.type="DirectionalLight",this.position.copy(ve.DEFAULT_UP),this.updateMatrix(),this.target=new ve,this.shadow=new La}dispose(){this.shadow.dispose()}copy(t){return super.copy(t),this.target=t.target.clone(),this.shadow=t.shadow.clone(),this}};var qr=class extends Te{constructor(t=[]){super(),this.isArrayCamera=!0,this.isMultiViewCamera=!1,this.cameras=t}};var nl="\\[\\]\\.:\\/",Gu=new RegExp("["+nl+"]","g"),il="[^"+nl+"]",Wu="[^"+nl.replace("\\.","")+"]",Xu=/((?:WC+[\/:])*)/.source.replace("WC",il),qu=/(WCOD+)?/.source.replace("WCOD",Wu),Yu=/(?:\.(WC+)(?:\[(.+)\])?)?/.source.replace("WC",il),Zu=/\.(WC+)(?:\[(.+)\])?/.source.replace("WC",il),Ju=new RegExp("^"+Xu+qu+Yu+Zu+"$"),$u=["material","materials","bones","map"],Da=class{constructor(t,e,n){let s=n||ae.parseTrackName(e);this._targetGroup=t,this._bindings=t.subscribe_(e,s)}getValue(t,e){this.bind();let n=this._targetGroup.nCachedObjects_,s=this._bindings[n];s!==void 0&&s.getValue(t,e)}setValue(t,e){let n=this._bindings;for(let s=this._targetGroup.nCachedObjects_,r=n.length;s!==r;++s)n[s].setValue(t,e)}bind(){let t=this._bindings;for(let e=this._targetGroup.nCachedObjects_,n=t.length;e!==n;++e)t[e].bind()}unbind(){let t=this._bindings;for(let e=this._targetGroup.nCachedObjects_,n=t.length;e!==n;++e)t[e].unbind()}},ae=class i{constructor(t,e,n){this.path=e,this.parsedPath=n||i.parseTrackName(e),this.node=i.findNode(t,this.parsedPath.nodeName),this.rootNode=t,this.getValue=this._getValue_unbound,this.setValue=this._setValue_unbound}static create(t,e,n){return t&&t.isAnimationObjectGroup?new i.Composite(t,e,n):new i(t,e,n)}static sanitizeNodeName(t){return t.replace(/\s/g,"_").replace(Gu,"")}static parseTrackName(t){let e=Ju.exec(t);if(e===null)throw new Error("PropertyBinding: Cannot parse trackName: "+t);let n={nodeName:e[2],objectName:e[3],objectIndex:e[4],propertyName:e[5],propertyIndex:e[6]},s=n.nodeName&&n.nodeName.lastIndexOf(".");if(s!==void 0&&s!==-1){let r=n.nodeName.substring(s+1);$u.indexOf(r)!==-1&&(n.nodeName=n.nodeName.substring(0,s),n.objectName=r)}if(n.propertyName===null||n.propertyName.length===0)throw new Error("PropertyBinding: can not parse propertyName from trackName: "+t);return n}static findNode(t,e){if(e===void 0||e===""||e==="."||e===-1||e===t.name||e===t.uuid)return t;if(t.skeleton){let n=t.skeleton.getBoneByName(e);if(n!==void 0)return n}if(t.children){let n=function(r){for(let o=0;o<r.length;o++){let a=r[o];if(a.name===e||a.uuid===e)return a;let c=n(a.children);if(c)return c}return null},s=n(t.children);if(s)return s}return null}_getValue_unavailable(){}_setValue_unavailable(){}_getValue_direct(t,e){t[e]=this.targetObject[this.propertyName]}_getValue_array(t,e){let n=this.resolvedProperty;for(let s=0,r=n.length;s!==r;++s)t[e++]=n[s]}_getValue_arrayElement(t,e){t[e]=this.resolvedProperty[this.propertyIndex]}_getValue_toArray(t,e){this.resolvedProperty.toArray(t,e)}_setValue_direct(t,e){this.targetObject[this.propertyName]=t[e]}_setValue_direct_setNeedsUpdate(t,e){this.targetObject[this.propertyName]=t[e],this.targetObject.needsUpdate=!0}_setValue_direct_setMatrixWorldNeedsUpdate(t,e){this.targetObject[this.propertyName]=t[e],this.targetObject.matrixWorldNeedsUpdate=!0}_setValue_array(t,e){let n=this.resolvedProperty;for(let s=0,r=n.length;s!==r;++s)n[s]=t[e++]}_setValue_array_setNeedsUpdate(t,e){let n=this.resolvedProperty;for(let s=0,r=n.length;s!==r;++s)n[s]=t[e++];this.targetObject.needsUpdate=!0}_setValue_array_setMatrixWorldNeedsUpdate(t,e){let n=this.resolvedProperty;for(let s=0,r=n.length;s!==r;++s)n[s]=t[e++];this.targetObject.matrixWorldNeedsUpdate=!0}_setValue_arrayElement(t,e){this.resolvedProperty[this.propertyIndex]=t[e]}_setValue_arrayElement_setNeedsUpdate(t,e){this.resolvedProperty[this.propertyIndex]=t[e],this.targetObject.needsUpdate=!0}_setValue_arrayElement_setMatrixWorldNeedsUpdate(t,e){this.resolvedProperty[this.propertyIndex]=t[e],this.targetObject.matrixWorldNeedsUpdate=!0}_setValue_fromArray(t,e){this.resolvedProperty.fromArray(t,e)}_setValue_fromArray_setNeedsUpdate(t,e){this.resolvedProperty.fromArray(t,e),this.targetObject.needsUpdate=!0}_setValue_fromArray_setMatrixWorldNeedsUpdate(t,e){this.resolvedProperty.fromArray(t,e),this.targetObject.matrixWorldNeedsUpdate=!0}_getValue_unbound(t,e){this.bind(),this.getValue(t,e)}_setValue_unbound(t,e){this.bind(),this.setValue(t,e)}bind(){let t=this.node,e=this.parsedPath,n=e.objectName,s=e.propertyName,r=e.propertyIndex;if(t||(t=i.findNode(this.rootNode,e.nodeName),this.node=t),this.getValue=this._getValue_unavailable,this.setValue=this._setValue_unavailable,!t){console.warn("THREE.PropertyBinding: No target node found for track: "+this.path+".");return}if(n){let l=e.objectIndex;switch(n){case"materials":if(!t.material){console.error("THREE.PropertyBinding: Can not bind to material as node does not have a material.",this);return}if(!t.material.materials){console.error("THREE.PropertyBinding: Can not bind to material.materials as node.material does not have a materials array.",this);return}t=t.material.materials;break;case"bones":if(!t.skeleton){console.error("THREE.PropertyBinding: Can not bind to bones as node does not have a skeleton.",this);return}t=t.skeleton.bones;for(let u=0;u<t.length;u++)if(t[u].name===l){l=u;break}break;case"map":if("map"in t){t=t.map;break}if(!t.material){console.error("THREE.PropertyBinding: Can not bind to material as node does not have a material.",this);return}if(!t.material.map){console.error("THREE.PropertyBinding: Can not bind to material.map as node.material does not have a map.",this);return}t=t.material.map;break;default:if(t[n]===void 0){console.error("THREE.PropertyBinding: Can not bind to objectName of node undefined.",this);return}t=t[n]}if(l!==void 0){if(t[l]===void 0){console.error("THREE.PropertyBinding: Trying to bind to objectIndex of objectName, but is undefined.",this,t);return}t=t[l]}}let o=t[s];if(o===void 0){let l=e.nodeName;console.error("THREE.PropertyBinding: Trying to update property for track: "+l+"."+s+" but it wasn't found.",t);return}let a=this.Versioning.None;this.targetObject=t,t.isMaterial===!0?a=this.Versioning.NeedsUpdate:t.isObject3D===!0&&(a=this.Versioning.MatrixWorldNeedsUpdate);let c=this.BindingType.Direct;if(r!==void 0){if(s==="morphTargetInfluences"){if(!t.geometry){console.error("THREE.PropertyBinding: Can not bind to morphTargetInfluences because node does not have a geometry.",this);return}if(!t.geometry.morphAttributes){console.error("THREE.PropertyBinding: Can not bind to morphTargetInfluences because node does not have a geometry.morphAttributes.",this);return}t.morphTargetDictionary[r]!==void 0&&(r=t.morphTargetDictionary[r])}c=this.BindingType.ArrayElement,this.resolvedProperty=o,this.propertyIndex=r}else o.fromArray!==void 0&&o.toArray!==void 0?(c=this.BindingType.HasFromToArray,this.resolvedProperty=o):Array.isArray(o)?(c=this.BindingType.EntireArray,this.resolvedProperty=o):this.propertyName=s;this.getValue=this.GetterByBindingType[c],this.setValue=this.SetterByBindingTypeAndVersioning[c][a]}unbind(){this.node=null,this.getValue=this._getValue_unbound,this.setValue=this._setValue_unbound}};ae.Composite=Da;ae.prototype.BindingType={Direct:0,EntireArray:1,ArrayElement:2,HasFromToArray:3};ae.prototype.Versioning={None:0,NeedsUpdate:1,MatrixWorldNeedsUpdate:2};ae.prototype.GetterByBindingType=[ae.prototype._getValue_direct,ae.prototype._getValue_array,ae.prototype._getValue_arrayElement,ae.prototype._getValue_toArray];ae.prototype.SetterByBindingTypeAndVersioning=[[ae.prototype._setValue_direct,ae.prototype._setValue_direct_setNeedsUpdate,ae.prototype._setValue_direct_setMatrixWorldNeedsUpdate],[ae.prototype._setValue_array,ae.prototype._setValue_array_setNeedsUpdate,ae.prototype._setValue_array_setMatrixWorldNeedsUpdate],[ae.prototype._setValue_arrayElement,ae.prototype._setValue_arrayElement_setNeedsUpdate,ae.prototype._setValue_arrayElement_setMatrixWorldNeedsUpdate],[ae.prototype._setValue_fromArray,ae.prototype._setValue_fromArray_setNeedsUpdate,ae.prototype._setValue_fromArray_setMatrixWorldNeedsUpdate]];var Ng=new Float32Array(1);var jl=new re,Fs=class{constructor(t,e,n=0,s=1/0){this.ray=new _s(t,e),this.near=n,this.far=s,this.camera=null,this.layers=new ki,this.params={Mesh:{},Line:{threshold:1},LOD:{},Points:{threshold:1},Sprite:{}}}set(t,e){this.ray.set(t,e)}setFromCamera(t,e){e.isPerspectiveCamera?(this.ray.origin.setFromMatrixPosition(e.matrixWorld),this.ray.direction.set(t.x,t.y,.5).unproject(e).sub(this.ray.origin).normalize(),this.camera=e):e.isOrthographicCamera?(this.ray.origin.set(t.x,t.y,(e.near+e.far)/(e.near-e.far)).unproject(e),this.ray.direction.set(0,0,-1).transformDirection(e.matrixWorld),this.camera=e):console.error("THREE.Raycaster: Unsupported camera type: "+e.type)}setFromXRController(t){return jl.identity().extractRotation(t.matrixWorld),this.ray.origin.setFromMatrixPosition(t.matrixWorld),this.ray.direction.set(0,0,-1).applyMatrix4(jl),this}intersectObject(t,e=!0,n=[]){return Ua(t,this,n,e),n.sort(tc),n}intersectObjects(t,e=!0,n=[]){for(let s=0,r=t.length;s<r;s++)Ua(t[s],this,n,e);return n.sort(tc),n}};function tc(i,t){return i.distance-t.distance}function Ua(i,t,e,n){let s=!0;if(i.layers.test(t.layers)&&i.raycast(t,e)===!1&&(s=!1),s===!0&&n===!0){let r=i.children;for(let o=0,a=r.length;o<a;o++)Ua(r[o],t,e,!0)}}function sl(i,t,e,n){let s=Ku(n);switch(e){case qa:return i*t;case Za:return i*t/s.components*s.byteLength;case oo:return i*t/s.components*s.byteLength;case Ja:return i*t*2/s.components*s.byteLength;case ao:return i*t*2/s.components*s.byteLength;case Ya:return i*t*3/s.components*s.byteLength;case Ye:return i*t*4/s.components*s.byteLength;case lo:return i*t*4/s.components*s.byteLength;case zs:case ks:return Math.floor((i+3)/4)*Math.floor((t+3)/4)*8;case Vs:case Hs:return Math.floor((i+3)/4)*Math.floor((t+3)/4)*16;case ho:case fo:return Math.max(i,16)*Math.max(t,8)/4;case co:case uo:return Math.max(i,8)*Math.max(t,8)/2;case po:case mo:return Math.floor((i+3)/4)*Math.floor((t+3)/4)*8;case go:return Math.floor((i+3)/4)*Math.floor((t+3)/4)*16;case _o:return Math.floor((i+3)/4)*Math.floor((t+3)/4)*16;case xo:return Math.floor((i+4)/5)*Math.floor((t+3)/4)*16;case yo:return Math.floor((i+4)/5)*Math.floor((t+4)/5)*16;case vo:return Math.floor((i+5)/6)*Math.floor((t+4)/5)*16;case Mo:return Math.floor((i+5)/6)*Math.floor((t+5)/6)*16;case So:return Math.floor((i+7)/8)*Math.floor((t+4)/5)*16;case bo:return Math.floor((i+7)/8)*Math.floor((t+5)/6)*16;case To:return Math.floor((i+7)/8)*Math.floor((t+7)/8)*16;case Eo:return Math.floor((i+9)/10)*Math.floor((t+4)/5)*16;case wo:return Math.floor((i+9)/10)*Math.floor((t+5)/6)*16;case Ao:return Math.floor((i+9)/10)*Math.floor((t+7)/8)*16;case Co:return Math.floor((i+9)/10)*Math.floor((t+9)/10)*16;case Ro:return Math.floor((i+11)/12)*Math.floor((t+9)/10)*16;case Io:return Math.floor((i+11)/12)*Math.floor((t+11)/12)*16;case Po:case Lo:case Do:return Math.ceil(i/4)*Math.ceil(t/4)*16;case Uo:case No:return Math.ceil(i/4)*Math.ceil(t/4)*8;case Fo:case Oo:return Math.ceil(i/4)*Math.ceil(t/4)*16}throw new Error(`Unable to determine texture byte length for ${e} format.`)}function Ku(i){switch(i){case sn:case Ha:return{byteLength:1,components:1};case Xi:case Ga:case qi:return{byteLength:2,components:1};case so:case ro:return{byteLength:2,components:4};case Kn:case io:case un:return{byteLength:4,components:1};case Wa:case Xa:return{byteLength:4,components:3}}throw new Error(`Unknown texture type ${i}.`)}typeof __THREE_DEVTOOLS__<"u"&&__THREE_DEVTOOLS__.dispatchEvent(new CustomEvent("register",{detail:{revision:"180"}}));typeof window<"u"&&(window.__THREE__?console.warn("WARNING: Multiple instances of Three.js being imported."):window.__THREE__="180");/**
 * @license
 * Copyright 2010-2025 Three.js Authors
 * SPDX-License-Identifier: MIT
 */function vh(){let i=null,t=!1,e=null,n=null;function s(r,o){e(r,o),n=i.requestAnimationFrame(s)}return{start:function(){t!==!0&&e!==null&&(n=i.requestAnimationFrame(s),t=!0)},stop:function(){i.cancelAnimationFrame(n),t=!1},setAnimationLoop:function(r){e=r},setContext:function(r){i=r}}}function ju(i){let t=new WeakMap;function e(a,c){let l=a.array,u=a.usage,h=l.byteLength,p=i.createBuffer();i.bindBuffer(c,p),i.bufferData(c,l,u),a.onUploadCallback();let f;if(l instanceof Float32Array)f=i.FLOAT;else if(typeof Float16Array<"u"&&l instanceof Float16Array)f=i.HALF_FLOAT;else if(l instanceof Uint16Array)a.isFloat16BufferAttribute?f=i.HALF_FLOAT:f=i.UNSIGNED_SHORT;else if(l instanceof Int16Array)f=i.SHORT;else if(l instanceof Uint32Array)f=i.UNSIGNED_INT;else if(l instanceof Int32Array)f=i.INT;else if(l instanceof Int8Array)f=i.BYTE;else if(l instanceof Uint8Array)f=i.UNSIGNED_BYTE;else if(l instanceof Uint8ClampedArray)f=i.UNSIGNED_BYTE;else throw new Error("THREE.WebGLAttributes: Unsupported buffer data format: "+l);return{buffer:p,type:f,bytesPerElement:l.BYTES_PER_ELEMENT,version:a.version,size:h}}function n(a,c,l){let u=c.array,h=c.updateRanges;if(i.bindBuffer(l,a),h.length===0)i.bufferSubData(l,0,u);else{h.sort((f,y)=>f.start-y.start);let p=0;for(let f=1;f<h.length;f++){let y=h[p],v=h[f];v.start<=y.start+y.count+1?y.count=Math.max(y.count,v.start+v.count-y.start):(++p,h[p]=v)}h.length=p+1;for(let f=0,y=h.length;f<y;f++){let v=h[f];i.bufferSubData(l,v.start*u.BYTES_PER_ELEMENT,u,v.start,v.count)}c.clearUpdateRanges()}c.onUploadCallback()}function s(a){return a.isInterleavedBufferAttribute&&(a=a.data),t.get(a)}function r(a){a.isInterleavedBufferAttribute&&(a=a.data);let c=t.get(a);c&&(i.deleteBuffer(c.buffer),t.delete(a))}function o(a,c){if(a.isInterleavedBufferAttribute&&(a=a.data),a.isGLBufferAttribute){let u=t.get(a);(!u||u.version<a.version)&&t.set(a,{buffer:a.buffer,type:a.type,bytesPerElement:a.elementSize,version:a.version});return}let l=t.get(a);if(l===void 0)t.set(a,e(a,c));else if(l.version<a.version){if(l.size!==a.array.byteLength)throw new Error("THREE.WebGLAttributes: The size of the buffer attribute's array buffer does not match the original size. Resizing buffer attributes is not supported.");n(l.buffer,a,c),l.version=a.version}}return{get:s,remove:r,update:o}}var td=`#ifdef USE_ALPHAHASH
	if ( diffuseColor.a < getAlphaHashThreshold( vPosition ) ) discard;
#endif`,ed=`#ifdef USE_ALPHAHASH
	const float ALPHA_HASH_SCALE = 0.05;
	float hash2D( vec2 value ) {
		return fract( 1.0e4 * sin( 17.0 * value.x + 0.1 * value.y ) * ( 0.1 + abs( sin( 13.0 * value.y + value.x ) ) ) );
	}
	float hash3D( vec3 value ) {
		return hash2D( vec2( hash2D( value.xy ), value.z ) );
	}
	float getAlphaHashThreshold( vec3 position ) {
		float maxDeriv = max(
			length( dFdx( position.xyz ) ),
			length( dFdy( position.xyz ) )
		);
		float pixScale = 1.0 / ( ALPHA_HASH_SCALE * maxDeriv );
		vec2 pixScales = vec2(
			exp2( floor( log2( pixScale ) ) ),
			exp2( ceil( log2( pixScale ) ) )
		);
		vec2 alpha = vec2(
			hash3D( floor( pixScales.x * position.xyz ) ),
			hash3D( floor( pixScales.y * position.xyz ) )
		);
		float lerpFactor = fract( log2( pixScale ) );
		float x = ( 1.0 - lerpFactor ) * alpha.x + lerpFactor * alpha.y;
		float a = min( lerpFactor, 1.0 - lerpFactor );
		vec3 cases = vec3(
			x * x / ( 2.0 * a * ( 1.0 - a ) ),
			( x - 0.5 * a ) / ( 1.0 - a ),
			1.0 - ( ( 1.0 - x ) * ( 1.0 - x ) / ( 2.0 * a * ( 1.0 - a ) ) )
		);
		float threshold = ( x < ( 1.0 - a ) )
			? ( ( x < a ) ? cases.x : cases.y )
			: cases.z;
		return clamp( threshold , 1.0e-6, 1.0 );
	}
#endif`,nd=`#ifdef USE_ALPHAMAP
	diffuseColor.a *= texture2D( alphaMap, vAlphaMapUv ).g;
#endif`,id=`#ifdef USE_ALPHAMAP
	uniform sampler2D alphaMap;
#endif`,sd=`#ifdef USE_ALPHATEST
	#ifdef ALPHA_TO_COVERAGE
	diffuseColor.a = smoothstep( alphaTest, alphaTest + fwidth( diffuseColor.a ), diffuseColor.a );
	if ( diffuseColor.a == 0.0 ) discard;
	#else
	if ( diffuseColor.a < alphaTest ) discard;
	#endif
#endif`,rd=`#ifdef USE_ALPHATEST
	uniform float alphaTest;
#endif`,od=`#ifdef USE_AOMAP
	float ambientOcclusion = ( texture2D( aoMap, vAoMapUv ).r - 1.0 ) * aoMapIntensity + 1.0;
	reflectedLight.indirectDiffuse *= ambientOcclusion;
	#if defined( USE_CLEARCOAT ) 
		clearcoatSpecularIndirect *= ambientOcclusion;
	#endif
	#if defined( USE_SHEEN ) 
		sheenSpecularIndirect *= ambientOcclusion;
	#endif
	#if defined( USE_ENVMAP ) && defined( STANDARD )
		float dotNV = saturate( dot( geometryNormal, geometryViewDir ) );
		reflectedLight.indirectSpecular *= computeSpecularOcclusion( dotNV, ambientOcclusion, material.roughness );
	#endif
#endif`,ad=`#ifdef USE_AOMAP
	uniform sampler2D aoMap;
	uniform float aoMapIntensity;
#endif`,ld=`#ifdef USE_BATCHING
	#if ! defined( GL_ANGLE_multi_draw )
	#define gl_DrawID _gl_DrawID
	uniform int _gl_DrawID;
	#endif
	uniform highp sampler2D batchingTexture;
	uniform highp usampler2D batchingIdTexture;
	mat4 getBatchingMatrix( const in float i ) {
		int size = textureSize( batchingTexture, 0 ).x;
		int j = int( i ) * 4;
		int x = j % size;
		int y = j / size;
		vec4 v1 = texelFetch( batchingTexture, ivec2( x, y ), 0 );
		vec4 v2 = texelFetch( batchingTexture, ivec2( x + 1, y ), 0 );
		vec4 v3 = texelFetch( batchingTexture, ivec2( x + 2, y ), 0 );
		vec4 v4 = texelFetch( batchingTexture, ivec2( x + 3, y ), 0 );
		return mat4( v1, v2, v3, v4 );
	}
	float getIndirectIndex( const in int i ) {
		int size = textureSize( batchingIdTexture, 0 ).x;
		int x = i % size;
		int y = i / size;
		return float( texelFetch( batchingIdTexture, ivec2( x, y ), 0 ).r );
	}
#endif
#ifdef USE_BATCHING_COLOR
	uniform sampler2D batchingColorTexture;
	vec3 getBatchingColor( const in float i ) {
		int size = textureSize( batchingColorTexture, 0 ).x;
		int j = int( i );
		int x = j % size;
		int y = j / size;
		return texelFetch( batchingColorTexture, ivec2( x, y ), 0 ).rgb;
	}
#endif`,cd=`#ifdef USE_BATCHING
	mat4 batchingMatrix = getBatchingMatrix( getIndirectIndex( gl_DrawID ) );
#endif`,hd=`vec3 transformed = vec3( position );
#ifdef USE_ALPHAHASH
	vPosition = vec3( position );
#endif`,ud=`vec3 objectNormal = vec3( normal );
#ifdef USE_TANGENT
	vec3 objectTangent = vec3( tangent.xyz );
#endif`,dd=`float G_BlinnPhong_Implicit( ) {
	return 0.25;
}
float D_BlinnPhong( const in float shininess, const in float dotNH ) {
	return RECIPROCAL_PI * ( shininess * 0.5 + 1.0 ) * pow( dotNH, shininess );
}
vec3 BRDF_BlinnPhong( const in vec3 lightDir, const in vec3 viewDir, const in vec3 normal, const in vec3 specularColor, const in float shininess ) {
	vec3 halfDir = normalize( lightDir + viewDir );
	float dotNH = saturate( dot( normal, halfDir ) );
	float dotVH = saturate( dot( viewDir, halfDir ) );
	vec3 F = F_Schlick( specularColor, 1.0, dotVH );
	float G = G_BlinnPhong_Implicit( );
	float D = D_BlinnPhong( shininess, dotNH );
	return F * ( G * D );
} // validated`,fd=`#ifdef USE_IRIDESCENCE
	const mat3 XYZ_TO_REC709 = mat3(
		 3.2404542, -0.9692660,  0.0556434,
		-1.5371385,  1.8760108, -0.2040259,
		-0.4985314,  0.0415560,  1.0572252
	);
	vec3 Fresnel0ToIor( vec3 fresnel0 ) {
		vec3 sqrtF0 = sqrt( fresnel0 );
		return ( vec3( 1.0 ) + sqrtF0 ) / ( vec3( 1.0 ) - sqrtF0 );
	}
	vec3 IorToFresnel0( vec3 transmittedIor, float incidentIor ) {
		return pow2( ( transmittedIor - vec3( incidentIor ) ) / ( transmittedIor + vec3( incidentIor ) ) );
	}
	float IorToFresnel0( float transmittedIor, float incidentIor ) {
		return pow2( ( transmittedIor - incidentIor ) / ( transmittedIor + incidentIor ));
	}
	vec3 evalSensitivity( float OPD, vec3 shift ) {
		float phase = 2.0 * PI * OPD * 1.0e-9;
		vec3 val = vec3( 5.4856e-13, 4.4201e-13, 5.2481e-13 );
		vec3 pos = vec3( 1.6810e+06, 1.7953e+06, 2.2084e+06 );
		vec3 var = vec3( 4.3278e+09, 9.3046e+09, 6.6121e+09 );
		vec3 xyz = val * sqrt( 2.0 * PI * var ) * cos( pos * phase + shift ) * exp( - pow2( phase ) * var );
		xyz.x += 9.7470e-14 * sqrt( 2.0 * PI * 4.5282e+09 ) * cos( 2.2399e+06 * phase + shift[ 0 ] ) * exp( - 4.5282e+09 * pow2( phase ) );
		xyz /= 1.0685e-7;
		vec3 rgb = XYZ_TO_REC709 * xyz;
		return rgb;
	}
	vec3 evalIridescence( float outsideIOR, float eta2, float cosTheta1, float thinFilmThickness, vec3 baseF0 ) {
		vec3 I;
		float iridescenceIOR = mix( outsideIOR, eta2, smoothstep( 0.0, 0.03, thinFilmThickness ) );
		float sinTheta2Sq = pow2( outsideIOR / iridescenceIOR ) * ( 1.0 - pow2( cosTheta1 ) );
		float cosTheta2Sq = 1.0 - sinTheta2Sq;
		if ( cosTheta2Sq < 0.0 ) {
			return vec3( 1.0 );
		}
		float cosTheta2 = sqrt( cosTheta2Sq );
		float R0 = IorToFresnel0( iridescenceIOR, outsideIOR );
		float R12 = F_Schlick( R0, 1.0, cosTheta1 );
		float T121 = 1.0 - R12;
		float phi12 = 0.0;
		if ( iridescenceIOR < outsideIOR ) phi12 = PI;
		float phi21 = PI - phi12;
		vec3 baseIOR = Fresnel0ToIor( clamp( baseF0, 0.0, 0.9999 ) );		vec3 R1 = IorToFresnel0( baseIOR, iridescenceIOR );
		vec3 R23 = F_Schlick( R1, 1.0, cosTheta2 );
		vec3 phi23 = vec3( 0.0 );
		if ( baseIOR[ 0 ] < iridescenceIOR ) phi23[ 0 ] = PI;
		if ( baseIOR[ 1 ] < iridescenceIOR ) phi23[ 1 ] = PI;
		if ( baseIOR[ 2 ] < iridescenceIOR ) phi23[ 2 ] = PI;
		float OPD = 2.0 * iridescenceIOR * thinFilmThickness * cosTheta2;
		vec3 phi = vec3( phi21 ) + phi23;
		vec3 R123 = clamp( R12 * R23, 1e-5, 0.9999 );
		vec3 r123 = sqrt( R123 );
		vec3 Rs = pow2( T121 ) * R23 / ( vec3( 1.0 ) - R123 );
		vec3 C0 = R12 + Rs;
		I = C0;
		vec3 Cm = Rs - T121;
		for ( int m = 1; m <= 2; ++ m ) {
			Cm *= r123;
			vec3 Sm = 2.0 * evalSensitivity( float( m ) * OPD, float( m ) * phi );
			I += Cm * Sm;
		}
		return max( I, vec3( 0.0 ) );
	}
#endif`,pd=`#ifdef USE_BUMPMAP
	uniform sampler2D bumpMap;
	uniform float bumpScale;
	vec2 dHdxy_fwd() {
		vec2 dSTdx = dFdx( vBumpMapUv );
		vec2 dSTdy = dFdy( vBumpMapUv );
		float Hll = bumpScale * texture2D( bumpMap, vBumpMapUv ).x;
		float dBx = bumpScale * texture2D( bumpMap, vBumpMapUv + dSTdx ).x - Hll;
		float dBy = bumpScale * texture2D( bumpMap, vBumpMapUv + dSTdy ).x - Hll;
		return vec2( dBx, dBy );
	}
	vec3 perturbNormalArb( vec3 surf_pos, vec3 surf_norm, vec2 dHdxy, float faceDirection ) {
		vec3 vSigmaX = normalize( dFdx( surf_pos.xyz ) );
		vec3 vSigmaY = normalize( dFdy( surf_pos.xyz ) );
		vec3 vN = surf_norm;
		vec3 R1 = cross( vSigmaY, vN );
		vec3 R2 = cross( vN, vSigmaX );
		float fDet = dot( vSigmaX, R1 ) * faceDirection;
		vec3 vGrad = sign( fDet ) * ( dHdxy.x * R1 + dHdxy.y * R2 );
		return normalize( abs( fDet ) * surf_norm - vGrad );
	}
#endif`,md=`#if NUM_CLIPPING_PLANES > 0
	vec4 plane;
	#ifdef ALPHA_TO_COVERAGE
		float distanceToPlane, distanceGradient;
		float clipOpacity = 1.0;
		#pragma unroll_loop_start
		for ( int i = 0; i < UNION_CLIPPING_PLANES; i ++ ) {
			plane = clippingPlanes[ i ];
			distanceToPlane = - dot( vClipPosition, plane.xyz ) + plane.w;
			distanceGradient = fwidth( distanceToPlane ) / 2.0;
			clipOpacity *= smoothstep( - distanceGradient, distanceGradient, distanceToPlane );
			if ( clipOpacity == 0.0 ) discard;
		}
		#pragma unroll_loop_end
		#if UNION_CLIPPING_PLANES < NUM_CLIPPING_PLANES
			float unionClipOpacity = 1.0;
			#pragma unroll_loop_start
			for ( int i = UNION_CLIPPING_PLANES; i < NUM_CLIPPING_PLANES; i ++ ) {
				plane = clippingPlanes[ i ];
				distanceToPlane = - dot( vClipPosition, plane.xyz ) + plane.w;
				distanceGradient = fwidth( distanceToPlane ) / 2.0;
				unionClipOpacity *= 1.0 - smoothstep( - distanceGradient, distanceGradient, distanceToPlane );
			}
			#pragma unroll_loop_end
			clipOpacity *= 1.0 - unionClipOpacity;
		#endif
		diffuseColor.a *= clipOpacity;
		if ( diffuseColor.a == 0.0 ) discard;
	#else
		#pragma unroll_loop_start
		for ( int i = 0; i < UNION_CLIPPING_PLANES; i ++ ) {
			plane = clippingPlanes[ i ];
			if ( dot( vClipPosition, plane.xyz ) > plane.w ) discard;
		}
		#pragma unroll_loop_end
		#if UNION_CLIPPING_PLANES < NUM_CLIPPING_PLANES
			bool clipped = true;
			#pragma unroll_loop_start
			for ( int i = UNION_CLIPPING_PLANES; i < NUM_CLIPPING_PLANES; i ++ ) {
				plane = clippingPlanes[ i ];
				clipped = ( dot( vClipPosition, plane.xyz ) > plane.w ) && clipped;
			}
			#pragma unroll_loop_end
			if ( clipped ) discard;
		#endif
	#endif
#endif`,gd=`#if NUM_CLIPPING_PLANES > 0
	varying vec3 vClipPosition;
	uniform vec4 clippingPlanes[ NUM_CLIPPING_PLANES ];
#endif`,_d=`#if NUM_CLIPPING_PLANES > 0
	varying vec3 vClipPosition;
#endif`,xd=`#if NUM_CLIPPING_PLANES > 0
	vClipPosition = - mvPosition.xyz;
#endif`,yd=`#if defined( USE_COLOR_ALPHA )
	diffuseColor *= vColor;
#elif defined( USE_COLOR )
	diffuseColor.rgb *= vColor;
#endif`,vd=`#if defined( USE_COLOR_ALPHA )
	varying vec4 vColor;
#elif defined( USE_COLOR )
	varying vec3 vColor;
#endif`,Md=`#if defined( USE_COLOR_ALPHA )
	varying vec4 vColor;
#elif defined( USE_COLOR ) || defined( USE_INSTANCING_COLOR ) || defined( USE_BATCHING_COLOR )
	varying vec3 vColor;
#endif`,Sd=`#if defined( USE_COLOR_ALPHA )
	vColor = vec4( 1.0 );
#elif defined( USE_COLOR ) || defined( USE_INSTANCING_COLOR ) || defined( USE_BATCHING_COLOR )
	vColor = vec3( 1.0 );
#endif
#ifdef USE_COLOR
	vColor *= color;
#endif
#ifdef USE_INSTANCING_COLOR
	vColor.xyz *= instanceColor.xyz;
#endif
#ifdef USE_BATCHING_COLOR
	vec3 batchingColor = getBatchingColor( getIndirectIndex( gl_DrawID ) );
	vColor.xyz *= batchingColor.xyz;
#endif`,bd=`#define PI 3.141592653589793
#define PI2 6.283185307179586
#define PI_HALF 1.5707963267948966
#define RECIPROCAL_PI 0.3183098861837907
#define RECIPROCAL_PI2 0.15915494309189535
#define EPSILON 1e-6
#ifndef saturate
#define saturate( a ) clamp( a, 0.0, 1.0 )
#endif
#define whiteComplement( a ) ( 1.0 - saturate( a ) )
float pow2( const in float x ) { return x*x; }
vec3 pow2( const in vec3 x ) { return x*x; }
float pow3( const in float x ) { return x*x*x; }
float pow4( const in float x ) { float x2 = x*x; return x2*x2; }
float max3( const in vec3 v ) { return max( max( v.x, v.y ), v.z ); }
float average( const in vec3 v ) { return dot( v, vec3( 0.3333333 ) ); }
highp float rand( const in vec2 uv ) {
	const highp float a = 12.9898, b = 78.233, c = 43758.5453;
	highp float dt = dot( uv.xy, vec2( a,b ) ), sn = mod( dt, PI );
	return fract( sin( sn ) * c );
}
#ifdef HIGH_PRECISION
	float precisionSafeLength( vec3 v ) { return length( v ); }
#else
	float precisionSafeLength( vec3 v ) {
		float maxComponent = max3( abs( v ) );
		return length( v / maxComponent ) * maxComponent;
	}
#endif
struct IncidentLight {
	vec3 color;
	vec3 direction;
	bool visible;
};
struct ReflectedLight {
	vec3 directDiffuse;
	vec3 directSpecular;
	vec3 indirectDiffuse;
	vec3 indirectSpecular;
};
#ifdef USE_ALPHAHASH
	varying vec3 vPosition;
#endif
vec3 transformDirection( in vec3 dir, in mat4 matrix ) {
	return normalize( ( matrix * vec4( dir, 0.0 ) ).xyz );
}
vec3 inverseTransformDirection( in vec3 dir, in mat4 matrix ) {
	return normalize( ( vec4( dir, 0.0 ) * matrix ).xyz );
}
mat3 transposeMat3( const in mat3 m ) {
	mat3 tmp;
	tmp[ 0 ] = vec3( m[ 0 ].x, m[ 1 ].x, m[ 2 ].x );
	tmp[ 1 ] = vec3( m[ 0 ].y, m[ 1 ].y, m[ 2 ].y );
	tmp[ 2 ] = vec3( m[ 0 ].z, m[ 1 ].z, m[ 2 ].z );
	return tmp;
}
bool isPerspectiveMatrix( mat4 m ) {
	return m[ 2 ][ 3 ] == - 1.0;
}
vec2 equirectUv( in vec3 dir ) {
	float u = atan( dir.z, dir.x ) * RECIPROCAL_PI2 + 0.5;
	float v = asin( clamp( dir.y, - 1.0, 1.0 ) ) * RECIPROCAL_PI + 0.5;
	return vec2( u, v );
}
vec3 BRDF_Lambert( const in vec3 diffuseColor ) {
	return RECIPROCAL_PI * diffuseColor;
}
vec3 F_Schlick( const in vec3 f0, const in float f90, const in float dotVH ) {
	float fresnel = exp2( ( - 5.55473 * dotVH - 6.98316 ) * dotVH );
	return f0 * ( 1.0 - fresnel ) + ( f90 * fresnel );
}
float F_Schlick( const in float f0, const in float f90, const in float dotVH ) {
	float fresnel = exp2( ( - 5.55473 * dotVH - 6.98316 ) * dotVH );
	return f0 * ( 1.0 - fresnel ) + ( f90 * fresnel );
} // validated`,Td=`#ifdef ENVMAP_TYPE_CUBE_UV
	#define cubeUV_minMipLevel 4.0
	#define cubeUV_minTileSize 16.0
	float getFace( vec3 direction ) {
		vec3 absDirection = abs( direction );
		float face = - 1.0;
		if ( absDirection.x > absDirection.z ) {
			if ( absDirection.x > absDirection.y )
				face = direction.x > 0.0 ? 0.0 : 3.0;
			else
				face = direction.y > 0.0 ? 1.0 : 4.0;
		} else {
			if ( absDirection.z > absDirection.y )
				face = direction.z > 0.0 ? 2.0 : 5.0;
			else
				face = direction.y > 0.0 ? 1.0 : 4.0;
		}
		return face;
	}
	vec2 getUV( vec3 direction, float face ) {
		vec2 uv;
		if ( face == 0.0 ) {
			uv = vec2( direction.z, direction.y ) / abs( direction.x );
		} else if ( face == 1.0 ) {
			uv = vec2( - direction.x, - direction.z ) / abs( direction.y );
		} else if ( face == 2.0 ) {
			uv = vec2( - direction.x, direction.y ) / abs( direction.z );
		} else if ( face == 3.0 ) {
			uv = vec2( - direction.z, direction.y ) / abs( direction.x );
		} else if ( face == 4.0 ) {
			uv = vec2( - direction.x, direction.z ) / abs( direction.y );
		} else {
			uv = vec2( direction.x, direction.y ) / abs( direction.z );
		}
		return 0.5 * ( uv + 1.0 );
	}
	vec3 bilinearCubeUV( sampler2D envMap, vec3 direction, float mipInt ) {
		float face = getFace( direction );
		float filterInt = max( cubeUV_minMipLevel - mipInt, 0.0 );
		mipInt = max( mipInt, cubeUV_minMipLevel );
		float faceSize = exp2( mipInt );
		highp vec2 uv = getUV( direction, face ) * ( faceSize - 2.0 ) + 1.0;
		if ( face > 2.0 ) {
			uv.y += faceSize;
			face -= 3.0;
		}
		uv.x += face * faceSize;
		uv.x += filterInt * 3.0 * cubeUV_minTileSize;
		uv.y += 4.0 * ( exp2( CUBEUV_MAX_MIP ) - faceSize );
		uv.x *= CUBEUV_TEXEL_WIDTH;
		uv.y *= CUBEUV_TEXEL_HEIGHT;
		#ifdef texture2DGradEXT
			return texture2DGradEXT( envMap, uv, vec2( 0.0 ), vec2( 0.0 ) ).rgb;
		#else
			return texture2D( envMap, uv ).rgb;
		#endif
	}
	#define cubeUV_r0 1.0
	#define cubeUV_m0 - 2.0
	#define cubeUV_r1 0.8
	#define cubeUV_m1 - 1.0
	#define cubeUV_r4 0.4
	#define cubeUV_m4 2.0
	#define cubeUV_r5 0.305
	#define cubeUV_m5 3.0
	#define cubeUV_r6 0.21
	#define cubeUV_m6 4.0
	float roughnessToMip( float roughness ) {
		float mip = 0.0;
		if ( roughness >= cubeUV_r1 ) {
			mip = ( cubeUV_r0 - roughness ) * ( cubeUV_m1 - cubeUV_m0 ) / ( cubeUV_r0 - cubeUV_r1 ) + cubeUV_m0;
		} else if ( roughness >= cubeUV_r4 ) {
			mip = ( cubeUV_r1 - roughness ) * ( cubeUV_m4 - cubeUV_m1 ) / ( cubeUV_r1 - cubeUV_r4 ) + cubeUV_m1;
		} else if ( roughness >= cubeUV_r5 ) {
			mip = ( cubeUV_r4 - roughness ) * ( cubeUV_m5 - cubeUV_m4 ) / ( cubeUV_r4 - cubeUV_r5 ) + cubeUV_m4;
		} else if ( roughness >= cubeUV_r6 ) {
			mip = ( cubeUV_r5 - roughness ) * ( cubeUV_m6 - cubeUV_m5 ) / ( cubeUV_r5 - cubeUV_r6 ) + cubeUV_m5;
		} else {
			mip = - 2.0 * log2( 1.16 * roughness );		}
		return mip;
	}
	vec4 textureCubeUV( sampler2D envMap, vec3 sampleDir, float roughness ) {
		float mip = clamp( roughnessToMip( roughness ), cubeUV_m0, CUBEUV_MAX_MIP );
		float mipF = fract( mip );
		float mipInt = floor( mip );
		vec3 color0 = bilinearCubeUV( envMap, sampleDir, mipInt );
		if ( mipF == 0.0 ) {
			return vec4( color0, 1.0 );
		} else {
			vec3 color1 = bilinearCubeUV( envMap, sampleDir, mipInt + 1.0 );
			return vec4( mix( color0, color1, mipF ), 1.0 );
		}
	}
#endif`,Ed=`vec3 transformedNormal = objectNormal;
#ifdef USE_TANGENT
	vec3 transformedTangent = objectTangent;
#endif
#ifdef USE_BATCHING
	mat3 bm = mat3( batchingMatrix );
	transformedNormal /= vec3( dot( bm[ 0 ], bm[ 0 ] ), dot( bm[ 1 ], bm[ 1 ] ), dot( bm[ 2 ], bm[ 2 ] ) );
	transformedNormal = bm * transformedNormal;
	#ifdef USE_TANGENT
		transformedTangent = bm * transformedTangent;
	#endif
#endif
#ifdef USE_INSTANCING
	mat3 im = mat3( instanceMatrix );
	transformedNormal /= vec3( dot( im[ 0 ], im[ 0 ] ), dot( im[ 1 ], im[ 1 ] ), dot( im[ 2 ], im[ 2 ] ) );
	transformedNormal = im * transformedNormal;
	#ifdef USE_TANGENT
		transformedTangent = im * transformedTangent;
	#endif
#endif
transformedNormal = normalMatrix * transformedNormal;
#ifdef FLIP_SIDED
	transformedNormal = - transformedNormal;
#endif
#ifdef USE_TANGENT
	transformedTangent = ( modelViewMatrix * vec4( transformedTangent, 0.0 ) ).xyz;
	#ifdef FLIP_SIDED
		transformedTangent = - transformedTangent;
	#endif
#endif`,wd=`#ifdef USE_DISPLACEMENTMAP
	uniform sampler2D displacementMap;
	uniform float displacementScale;
	uniform float displacementBias;
#endif`,Ad=`#ifdef USE_DISPLACEMENTMAP
	transformed += normalize( objectNormal ) * ( texture2D( displacementMap, vDisplacementMapUv ).x * displacementScale + displacementBias );
#endif`,Cd=`#ifdef USE_EMISSIVEMAP
	vec4 emissiveColor = texture2D( emissiveMap, vEmissiveMapUv );
	#ifdef DECODE_VIDEO_TEXTURE_EMISSIVE
		emissiveColor = sRGBTransferEOTF( emissiveColor );
	#endif
	totalEmissiveRadiance *= emissiveColor.rgb;
#endif`,Rd=`#ifdef USE_EMISSIVEMAP
	uniform sampler2D emissiveMap;
#endif`,Id="gl_FragColor = linearToOutputTexel( gl_FragColor );",Pd=`vec4 LinearTransferOETF( in vec4 value ) {
	return value;
}
vec4 sRGBTransferEOTF( in vec4 value ) {
	return vec4( mix( pow( value.rgb * 0.9478672986 + vec3( 0.0521327014 ), vec3( 2.4 ) ), value.rgb * 0.0773993808, vec3( lessThanEqual( value.rgb, vec3( 0.04045 ) ) ) ), value.a );
}
vec4 sRGBTransferOETF( in vec4 value ) {
	return vec4( mix( pow( value.rgb, vec3( 0.41666 ) ) * 1.055 - vec3( 0.055 ), value.rgb * 12.92, vec3( lessThanEqual( value.rgb, vec3( 0.0031308 ) ) ) ), value.a );
}`,Ld=`#ifdef USE_ENVMAP
	#ifdef ENV_WORLDPOS
		vec3 cameraToFrag;
		if ( isOrthographic ) {
			cameraToFrag = normalize( vec3( - viewMatrix[ 0 ][ 2 ], - viewMatrix[ 1 ][ 2 ], - viewMatrix[ 2 ][ 2 ] ) );
		} else {
			cameraToFrag = normalize( vWorldPosition - cameraPosition );
		}
		vec3 worldNormal = inverseTransformDirection( normal, viewMatrix );
		#ifdef ENVMAP_MODE_REFLECTION
			vec3 reflectVec = reflect( cameraToFrag, worldNormal );
		#else
			vec3 reflectVec = refract( cameraToFrag, worldNormal, refractionRatio );
		#endif
	#else
		vec3 reflectVec = vReflect;
	#endif
	#ifdef ENVMAP_TYPE_CUBE
		vec4 envColor = textureCube( envMap, envMapRotation * vec3( flipEnvMap * reflectVec.x, reflectVec.yz ) );
	#else
		vec4 envColor = vec4( 0.0 );
	#endif
	#ifdef ENVMAP_BLENDING_MULTIPLY
		outgoingLight = mix( outgoingLight, outgoingLight * envColor.xyz, specularStrength * reflectivity );
	#elif defined( ENVMAP_BLENDING_MIX )
		outgoingLight = mix( outgoingLight, envColor.xyz, specularStrength * reflectivity );
	#elif defined( ENVMAP_BLENDING_ADD )
		outgoingLight += envColor.xyz * specularStrength * reflectivity;
	#endif
#endif`,Dd=`#ifdef USE_ENVMAP
	uniform float envMapIntensity;
	uniform float flipEnvMap;
	uniform mat3 envMapRotation;
	#ifdef ENVMAP_TYPE_CUBE
		uniform samplerCube envMap;
	#else
		uniform sampler2D envMap;
	#endif
	
#endif`,Ud=`#ifdef USE_ENVMAP
	uniform float reflectivity;
	#if defined( USE_BUMPMAP ) || defined( USE_NORMALMAP ) || defined( PHONG ) || defined( LAMBERT )
		#define ENV_WORLDPOS
	#endif
	#ifdef ENV_WORLDPOS
		varying vec3 vWorldPosition;
		uniform float refractionRatio;
	#else
		varying vec3 vReflect;
	#endif
#endif`,Nd=`#ifdef USE_ENVMAP
	#if defined( USE_BUMPMAP ) || defined( USE_NORMALMAP ) || defined( PHONG ) || defined( LAMBERT )
		#define ENV_WORLDPOS
	#endif
	#ifdef ENV_WORLDPOS
		
		varying vec3 vWorldPosition;
	#else
		varying vec3 vReflect;
		uniform float refractionRatio;
	#endif
#endif`,Fd=`#ifdef USE_ENVMAP
	#ifdef ENV_WORLDPOS
		vWorldPosition = worldPosition.xyz;
	#else
		vec3 cameraToVertex;
		if ( isOrthographic ) {
			cameraToVertex = normalize( vec3( - viewMatrix[ 0 ][ 2 ], - viewMatrix[ 1 ][ 2 ], - viewMatrix[ 2 ][ 2 ] ) );
		} else {
			cameraToVertex = normalize( worldPosition.xyz - cameraPosition );
		}
		vec3 worldNormal = inverseTransformDirection( transformedNormal, viewMatrix );
		#ifdef ENVMAP_MODE_REFLECTION
			vReflect = reflect( cameraToVertex, worldNormal );
		#else
			vReflect = refract( cameraToVertex, worldNormal, refractionRatio );
		#endif
	#endif
#endif`,Od=`#ifdef USE_FOG
	vFogDepth = - mvPosition.z;
#endif`,Bd=`#ifdef USE_FOG
	varying float vFogDepth;
#endif`,zd=`#ifdef USE_FOG
	#ifdef FOG_EXP2
		float fogFactor = 1.0 - exp( - fogDensity * fogDensity * vFogDepth * vFogDepth );
	#else
		float fogFactor = smoothstep( fogNear, fogFar, vFogDepth );
	#endif
	gl_FragColor.rgb = mix( gl_FragColor.rgb, fogColor, fogFactor );
#endif`,kd=`#ifdef USE_FOG
	uniform vec3 fogColor;
	varying float vFogDepth;
	#ifdef FOG_EXP2
		uniform float fogDensity;
	#else
		uniform float fogNear;
		uniform float fogFar;
	#endif
#endif`,Vd=`#ifdef USE_GRADIENTMAP
	uniform sampler2D gradientMap;
#endif
vec3 getGradientIrradiance( vec3 normal, vec3 lightDirection ) {
	float dotNL = dot( normal, lightDirection );
	vec2 coord = vec2( dotNL * 0.5 + 0.5, 0.0 );
	#ifdef USE_GRADIENTMAP
		return vec3( texture2D( gradientMap, coord ).r );
	#else
		vec2 fw = fwidth( coord ) * 0.5;
		return mix( vec3( 0.7 ), vec3( 1.0 ), smoothstep( 0.7 - fw.x, 0.7 + fw.x, coord.x ) );
	#endif
}`,Hd=`#ifdef USE_LIGHTMAP
	uniform sampler2D lightMap;
	uniform float lightMapIntensity;
#endif`,Gd=`LambertMaterial material;
material.diffuseColor = diffuseColor.rgb;
material.specularStrength = specularStrength;`,Wd=`varying vec3 vViewPosition;
struct LambertMaterial {
	vec3 diffuseColor;
	float specularStrength;
};
void RE_Direct_Lambert( const in IncidentLight directLight, const in vec3 geometryPosition, const in vec3 geometryNormal, const in vec3 geometryViewDir, const in vec3 geometryClearcoatNormal, const in LambertMaterial material, inout ReflectedLight reflectedLight ) {
	float dotNL = saturate( dot( geometryNormal, directLight.direction ) );
	vec3 irradiance = dotNL * directLight.color;
	reflectedLight.directDiffuse += irradiance * BRDF_Lambert( material.diffuseColor );
}
void RE_IndirectDiffuse_Lambert( const in vec3 irradiance, const in vec3 geometryPosition, const in vec3 geometryNormal, const in vec3 geometryViewDir, const in vec3 geometryClearcoatNormal, const in LambertMaterial material, inout ReflectedLight reflectedLight ) {
	reflectedLight.indirectDiffuse += irradiance * BRDF_Lambert( material.diffuseColor );
}
#define RE_Direct				RE_Direct_Lambert
#define RE_IndirectDiffuse		RE_IndirectDiffuse_Lambert`,Xd=`uniform bool receiveShadow;
uniform vec3 ambientLightColor;
#if defined( USE_LIGHT_PROBES )
	uniform vec3 lightProbe[ 9 ];
#endif
vec3 shGetIrradianceAt( in vec3 normal, in vec3 shCoefficients[ 9 ] ) {
	float x = normal.x, y = normal.y, z = normal.z;
	vec3 result = shCoefficients[ 0 ] * 0.886227;
	result += shCoefficients[ 1 ] * 2.0 * 0.511664 * y;
	result += shCoefficients[ 2 ] * 2.0 * 0.511664 * z;
	result += shCoefficients[ 3 ] * 2.0 * 0.511664 * x;
	result += shCoefficients[ 4 ] * 2.0 * 0.429043 * x * y;
	result += shCoefficients[ 5 ] * 2.0 * 0.429043 * y * z;
	result += shCoefficients[ 6 ] * ( 0.743125 * z * z - 0.247708 );
	result += shCoefficients[ 7 ] * 2.0 * 0.429043 * x * z;
	result += shCoefficients[ 8 ] * 0.429043 * ( x * x - y * y );
	return result;
}
vec3 getLightProbeIrradiance( const in vec3 lightProbe[ 9 ], const in vec3 normal ) {
	vec3 worldNormal = inverseTransformDirection( normal, viewMatrix );
	vec3 irradiance = shGetIrradianceAt( worldNormal, lightProbe );
	return irradiance;
}
vec3 getAmbientLightIrradiance( const in vec3 ambientLightColor ) {
	vec3 irradiance = ambientLightColor;
	return irradiance;
}
float getDistanceAttenuation( const in float lightDistance, const in float cutoffDistance, const in float decayExponent ) {
	float distanceFalloff = 1.0 / max( pow( lightDistance, decayExponent ), 0.01 );
	if ( cutoffDistance > 0.0 ) {
		distanceFalloff *= pow2( saturate( 1.0 - pow4( lightDistance / cutoffDistance ) ) );
	}
	return distanceFalloff;
}
float getSpotAttenuation( const in float coneCosine, const in float penumbraCosine, const in float angleCosine ) {
	return smoothstep( coneCosine, penumbraCosine, angleCosine );
}
#if NUM_DIR_LIGHTS > 0
	struct DirectionalLight {
		vec3 direction;
		vec3 color;
	};
	uniform DirectionalLight directionalLights[ NUM_DIR_LIGHTS ];
	void getDirectionalLightInfo( const in DirectionalLight directionalLight, out IncidentLight light ) {
		light.color = directionalLight.color;
		light.direction = directionalLight.direction;
		light.visible = true;
	}
#endif
#if NUM_POINT_LIGHTS > 0
	struct PointLight {
		vec3 position;
		vec3 color;
		float distance;
		float decay;
	};
	uniform PointLight pointLights[ NUM_POINT_LIGHTS ];
	void getPointLightInfo( const in PointLight pointLight, const in vec3 geometryPosition, out IncidentLight light ) {
		vec3 lVector = pointLight.position - geometryPosition;
		light.direction = normalize( lVector );
		float lightDistance = length( lVector );
		light.color = pointLight.color;
		light.color *= getDistanceAttenuation( lightDistance, pointLight.distance, pointLight.decay );
		light.visible = ( light.color != vec3( 0.0 ) );
	}
#endif
#if NUM_SPOT_LIGHTS > 0
	struct SpotLight {
		vec3 position;
		vec3 direction;
		vec3 color;
		float distance;
		float decay;
		float coneCos;
		float penumbraCos;
	};
	uniform SpotLight spotLights[ NUM_SPOT_LIGHTS ];
	void getSpotLightInfo( const in SpotLight spotLight, const in vec3 geometryPosition, out IncidentLight light ) {
		vec3 lVector = spotLight.position - geometryPosition;
		light.direction = normalize( lVector );
		float angleCos = dot( light.direction, spotLight.direction );
		float spotAttenuation = getSpotAttenuation( spotLight.coneCos, spotLight.penumbraCos, angleCos );
		if ( spotAttenuation > 0.0 ) {
			float lightDistance = length( lVector );
			light.color = spotLight.color * spotAttenuation;
			light.color *= getDistanceAttenuation( lightDistance, spotLight.distance, spotLight.decay );
			light.visible = ( light.color != vec3( 0.0 ) );
		} else {
			light.color = vec3( 0.0 );
			light.visible = false;
		}
	}
#endif
#if NUM_RECT_AREA_LIGHTS > 0
	struct RectAreaLight {
		vec3 color;
		vec3 position;
		vec3 halfWidth;
		vec3 halfHeight;
	};
	uniform sampler2D ltc_1;	uniform sampler2D ltc_2;
	uniform RectAreaLight rectAreaLights[ NUM_RECT_AREA_LIGHTS ];
#endif
#if NUM_HEMI_LIGHTS > 0
	struct HemisphereLight {
		vec3 direction;
		vec3 skyColor;
		vec3 groundColor;
	};
	uniform HemisphereLight hemisphereLights[ NUM_HEMI_LIGHTS ];
	vec3 getHemisphereLightIrradiance( const in HemisphereLight hemiLight, const in vec3 normal ) {
		float dotNL = dot( normal, hemiLight.direction );
		float hemiDiffuseWeight = 0.5 * dotNL + 0.5;
		vec3 irradiance = mix( hemiLight.groundColor, hemiLight.skyColor, hemiDiffuseWeight );
		return irradiance;
	}
#endif`,qd=`#ifdef USE_ENVMAP
	vec3 getIBLIrradiance( const in vec3 normal ) {
		#ifdef ENVMAP_TYPE_CUBE_UV
			vec3 worldNormal = inverseTransformDirection( normal, viewMatrix );
			vec4 envMapColor = textureCubeUV( envMap, envMapRotation * worldNormal, 1.0 );
			return PI * envMapColor.rgb * envMapIntensity;
		#else
			return vec3( 0.0 );
		#endif
	}
	vec3 getIBLRadiance( const in vec3 viewDir, const in vec3 normal, const in float roughness ) {
		#ifdef ENVMAP_TYPE_CUBE_UV
			vec3 reflectVec = reflect( - viewDir, normal );
			reflectVec = normalize( mix( reflectVec, normal, roughness * roughness) );
			reflectVec = inverseTransformDirection( reflectVec, viewMatrix );
			vec4 envMapColor = textureCubeUV( envMap, envMapRotation * reflectVec, roughness );
			return envMapColor.rgb * envMapIntensity;
		#else
			return vec3( 0.0 );
		#endif
	}
	#ifdef USE_ANISOTROPY
		vec3 getIBLAnisotropyRadiance( const in vec3 viewDir, const in vec3 normal, const in float roughness, const in vec3 bitangent, const in float anisotropy ) {
			#ifdef ENVMAP_TYPE_CUBE_UV
				vec3 bentNormal = cross( bitangent, viewDir );
				bentNormal = normalize( cross( bentNormal, bitangent ) );
				bentNormal = normalize( mix( bentNormal, normal, pow2( pow2( 1.0 - anisotropy * ( 1.0 - roughness ) ) ) ) );
				return getIBLRadiance( viewDir, bentNormal, roughness );
			#else
				return vec3( 0.0 );
			#endif
		}
	#endif
#endif`,Yd=`ToonMaterial material;
material.diffuseColor = diffuseColor.rgb;`,Zd=`varying vec3 vViewPosition;
struct ToonMaterial {
	vec3 diffuseColor;
};
void RE_Direct_Toon( const in IncidentLight directLight, const in vec3 geometryPosition, const in vec3 geometryNormal, const in vec3 geometryViewDir, const in vec3 geometryClearcoatNormal, const in ToonMaterial material, inout ReflectedLight reflectedLight ) {
	vec3 irradiance = getGradientIrradiance( geometryNormal, directLight.direction ) * directLight.color;
	reflectedLight.directDiffuse += irradiance * BRDF_Lambert( material.diffuseColor );
}
void RE_IndirectDiffuse_Toon( const in vec3 irradiance, const in vec3 geometryPosition, const in vec3 geometryNormal, const in vec3 geometryViewDir, const in vec3 geometryClearcoatNormal, const in ToonMaterial material, inout ReflectedLight reflectedLight ) {
	reflectedLight.indirectDiffuse += irradiance * BRDF_Lambert( material.diffuseColor );
}
#define RE_Direct				RE_Direct_Toon
#define RE_IndirectDiffuse		RE_IndirectDiffuse_Toon`,Jd=`BlinnPhongMaterial material;
material.diffuseColor = diffuseColor.rgb;
material.specularColor = specular;
material.specularShininess = shininess;
material.specularStrength = specularStrength;`,$d=`varying vec3 vViewPosition;
struct BlinnPhongMaterial {
	vec3 diffuseColor;
	vec3 specularColor;
	float specularShininess;
	float specularStrength;
};
void RE_Direct_BlinnPhong( const in IncidentLight directLight, const in vec3 geometryPosition, const in vec3 geometryNormal, const in vec3 geometryViewDir, const in vec3 geometryClearcoatNormal, const in BlinnPhongMaterial material, inout ReflectedLight reflectedLight ) {
	float dotNL = saturate( dot( geometryNormal, directLight.direction ) );
	vec3 irradiance = dotNL * directLight.color;
	reflectedLight.directDiffuse += irradiance * BRDF_Lambert( material.diffuseColor );
	reflectedLight.directSpecular += irradiance * BRDF_BlinnPhong( directLight.direction, geometryViewDir, geometryNormal, material.specularColor, material.specularShininess ) * material.specularStrength;
}
void RE_IndirectDiffuse_BlinnPhong( const in vec3 irradiance, const in vec3 geometryPosition, const in vec3 geometryNormal, const in vec3 geometryViewDir, const in vec3 geometryClearcoatNormal, const in BlinnPhongMaterial material, inout ReflectedLight reflectedLight ) {
	reflectedLight.indirectDiffuse += irradiance * BRDF_Lambert( material.diffuseColor );
}
#define RE_Direct				RE_Direct_BlinnPhong
#define RE_IndirectDiffuse		RE_IndirectDiffuse_BlinnPhong`,Kd=`PhysicalMaterial material;
material.diffuseColor = diffuseColor.rgb * ( 1.0 - metalnessFactor );
vec3 dxy = max( abs( dFdx( nonPerturbedNormal ) ), abs( dFdy( nonPerturbedNormal ) ) );
float geometryRoughness = max( max( dxy.x, dxy.y ), dxy.z );
material.roughness = max( roughnessFactor, 0.0525 );material.roughness += geometryRoughness;
material.roughness = min( material.roughness, 1.0 );
#ifdef IOR
	material.ior = ior;
	#ifdef USE_SPECULAR
		float specularIntensityFactor = specularIntensity;
		vec3 specularColorFactor = specularColor;
		#ifdef USE_SPECULAR_COLORMAP
			specularColorFactor *= texture2D( specularColorMap, vSpecularColorMapUv ).rgb;
		#endif
		#ifdef USE_SPECULAR_INTENSITYMAP
			specularIntensityFactor *= texture2D( specularIntensityMap, vSpecularIntensityMapUv ).a;
		#endif
		material.specularF90 = mix( specularIntensityFactor, 1.0, metalnessFactor );
	#else
		float specularIntensityFactor = 1.0;
		vec3 specularColorFactor = vec3( 1.0 );
		material.specularF90 = 1.0;
	#endif
	material.specularColor = mix( min( pow2( ( material.ior - 1.0 ) / ( material.ior + 1.0 ) ) * specularColorFactor, vec3( 1.0 ) ) * specularIntensityFactor, diffuseColor.rgb, metalnessFactor );
#else
	material.specularColor = mix( vec3( 0.04 ), diffuseColor.rgb, metalnessFactor );
	material.specularF90 = 1.0;
#endif
#ifdef USE_CLEARCOAT
	material.clearcoat = clearcoat;
	material.clearcoatRoughness = clearcoatRoughness;
	material.clearcoatF0 = vec3( 0.04 );
	material.clearcoatF90 = 1.0;
	#ifdef USE_CLEARCOATMAP
		material.clearcoat *= texture2D( clearcoatMap, vClearcoatMapUv ).x;
	#endif
	#ifdef USE_CLEARCOAT_ROUGHNESSMAP
		material.clearcoatRoughness *= texture2D( clearcoatRoughnessMap, vClearcoatRoughnessMapUv ).y;
	#endif
	material.clearcoat = saturate( material.clearcoat );	material.clearcoatRoughness = max( material.clearcoatRoughness, 0.0525 );
	material.clearcoatRoughness += geometryRoughness;
	material.clearcoatRoughness = min( material.clearcoatRoughness, 1.0 );
#endif
#ifdef USE_DISPERSION
	material.dispersion = dispersion;
#endif
#ifdef USE_IRIDESCENCE
	material.iridescence = iridescence;
	material.iridescenceIOR = iridescenceIOR;
	#ifdef USE_IRIDESCENCEMAP
		material.iridescence *= texture2D( iridescenceMap, vIridescenceMapUv ).r;
	#endif
	#ifdef USE_IRIDESCENCE_THICKNESSMAP
		material.iridescenceThickness = (iridescenceThicknessMaximum - iridescenceThicknessMinimum) * texture2D( iridescenceThicknessMap, vIridescenceThicknessMapUv ).g + iridescenceThicknessMinimum;
	#else
		material.iridescenceThickness = iridescenceThicknessMaximum;
	#endif
#endif
#ifdef USE_SHEEN
	material.sheenColor = sheenColor;
	#ifdef USE_SHEEN_COLORMAP
		material.sheenColor *= texture2D( sheenColorMap, vSheenColorMapUv ).rgb;
	#endif
	material.sheenRoughness = clamp( sheenRoughness, 0.07, 1.0 );
	#ifdef USE_SHEEN_ROUGHNESSMAP
		material.sheenRoughness *= texture2D( sheenRoughnessMap, vSheenRoughnessMapUv ).a;
	#endif
#endif
#ifdef USE_ANISOTROPY
	#ifdef USE_ANISOTROPYMAP
		mat2 anisotropyMat = mat2( anisotropyVector.x, anisotropyVector.y, - anisotropyVector.y, anisotropyVector.x );
		vec3 anisotropyPolar = texture2D( anisotropyMap, vAnisotropyMapUv ).rgb;
		vec2 anisotropyV = anisotropyMat * normalize( 2.0 * anisotropyPolar.rg - vec2( 1.0 ) ) * anisotropyPolar.b;
	#else
		vec2 anisotropyV = anisotropyVector;
	#endif
	material.anisotropy = length( anisotropyV );
	if( material.anisotropy == 0.0 ) {
		anisotropyV = vec2( 1.0, 0.0 );
	} else {
		anisotropyV /= material.anisotropy;
		material.anisotropy = saturate( material.anisotropy );
	}
	material.alphaT = mix( pow2( material.roughness ), 1.0, pow2( material.anisotropy ) );
	material.anisotropyT = tbn[ 0 ] * anisotropyV.x + tbn[ 1 ] * anisotropyV.y;
	material.anisotropyB = tbn[ 1 ] * anisotropyV.x - tbn[ 0 ] * anisotropyV.y;
#endif`,Qd=`struct PhysicalMaterial {
	vec3 diffuseColor;
	float roughness;
	vec3 specularColor;
	float specularF90;
	float dispersion;
	#ifdef USE_CLEARCOAT
		float clearcoat;
		float clearcoatRoughness;
		vec3 clearcoatF0;
		float clearcoatF90;
	#endif
	#ifdef USE_IRIDESCENCE
		float iridescence;
		float iridescenceIOR;
		float iridescenceThickness;
		vec3 iridescenceFresnel;
		vec3 iridescenceF0;
	#endif
	#ifdef USE_SHEEN
		vec3 sheenColor;
		float sheenRoughness;
	#endif
	#ifdef IOR
		float ior;
	#endif
	#ifdef USE_TRANSMISSION
		float transmission;
		float transmissionAlpha;
		float thickness;
		float attenuationDistance;
		vec3 attenuationColor;
	#endif
	#ifdef USE_ANISOTROPY
		float anisotropy;
		float alphaT;
		vec3 anisotropyT;
		vec3 anisotropyB;
	#endif
};
vec3 clearcoatSpecularDirect = vec3( 0.0 );
vec3 clearcoatSpecularIndirect = vec3( 0.0 );
vec3 sheenSpecularDirect = vec3( 0.0 );
vec3 sheenSpecularIndirect = vec3(0.0 );
vec3 Schlick_to_F0( const in vec3 f, const in float f90, const in float dotVH ) {
    float x = clamp( 1.0 - dotVH, 0.0, 1.0 );
    float x2 = x * x;
    float x5 = clamp( x * x2 * x2, 0.0, 0.9999 );
    return ( f - vec3( f90 ) * x5 ) / ( 1.0 - x5 );
}
float V_GGX_SmithCorrelated( const in float alpha, const in float dotNL, const in float dotNV ) {
	float a2 = pow2( alpha );
	float gv = dotNL * sqrt( a2 + ( 1.0 - a2 ) * pow2( dotNV ) );
	float gl = dotNV * sqrt( a2 + ( 1.0 - a2 ) * pow2( dotNL ) );
	return 0.5 / max( gv + gl, EPSILON );
}
float D_GGX( const in float alpha, const in float dotNH ) {
	float a2 = pow2( alpha );
	float denom = pow2( dotNH ) * ( a2 - 1.0 ) + 1.0;
	return RECIPROCAL_PI * a2 / pow2( denom );
}
#ifdef USE_ANISOTROPY
	float V_GGX_SmithCorrelated_Anisotropic( const in float alphaT, const in float alphaB, const in float dotTV, const in float dotBV, const in float dotTL, const in float dotBL, const in float dotNV, const in float dotNL ) {
		float gv = dotNL * length( vec3( alphaT * dotTV, alphaB * dotBV, dotNV ) );
		float gl = dotNV * length( vec3( alphaT * dotTL, alphaB * dotBL, dotNL ) );
		float v = 0.5 / ( gv + gl );
		return saturate(v);
	}
	float D_GGX_Anisotropic( const in float alphaT, const in float alphaB, const in float dotNH, const in float dotTH, const in float dotBH ) {
		float a2 = alphaT * alphaB;
		highp vec3 v = vec3( alphaB * dotTH, alphaT * dotBH, a2 * dotNH );
		highp float v2 = dot( v, v );
		float w2 = a2 / v2;
		return RECIPROCAL_PI * a2 * pow2 ( w2 );
	}
#endif
#ifdef USE_CLEARCOAT
	vec3 BRDF_GGX_Clearcoat( const in vec3 lightDir, const in vec3 viewDir, const in vec3 normal, const in PhysicalMaterial material) {
		vec3 f0 = material.clearcoatF0;
		float f90 = material.clearcoatF90;
		float roughness = material.clearcoatRoughness;
		float alpha = pow2( roughness );
		vec3 halfDir = normalize( lightDir + viewDir );
		float dotNL = saturate( dot( normal, lightDir ) );
		float dotNV = saturate( dot( normal, viewDir ) );
		float dotNH = saturate( dot( normal, halfDir ) );
		float dotVH = saturate( dot( viewDir, halfDir ) );
		vec3 F = F_Schlick( f0, f90, dotVH );
		float V = V_GGX_SmithCorrelated( alpha, dotNL, dotNV );
		float D = D_GGX( alpha, dotNH );
		return F * ( V * D );
	}
#endif
vec3 BRDF_GGX( const in vec3 lightDir, const in vec3 viewDir, const in vec3 normal, const in PhysicalMaterial material ) {
	vec3 f0 = material.specularColor;
	float f90 = material.specularF90;
	float roughness = material.roughness;
	float alpha = pow2( roughness );
	vec3 halfDir = normalize( lightDir + viewDir );
	float dotNL = saturate( dot( normal, lightDir ) );
	float dotNV = saturate( dot( normal, viewDir ) );
	float dotNH = saturate( dot( normal, halfDir ) );
	float dotVH = saturate( dot( viewDir, halfDir ) );
	vec3 F = F_Schlick( f0, f90, dotVH );
	#ifdef USE_IRIDESCENCE
		F = mix( F, material.iridescenceFresnel, material.iridescence );
	#endif
	#ifdef USE_ANISOTROPY
		float dotTL = dot( material.anisotropyT, lightDir );
		float dotTV = dot( material.anisotropyT, viewDir );
		float dotTH = dot( material.anisotropyT, halfDir );
		float dotBL = dot( material.anisotropyB, lightDir );
		float dotBV = dot( material.anisotropyB, viewDir );
		float dotBH = dot( material.anisotropyB, halfDir );
		float V = V_GGX_SmithCorrelated_Anisotropic( material.alphaT, alpha, dotTV, dotBV, dotTL, dotBL, dotNV, dotNL );
		float D = D_GGX_Anisotropic( material.alphaT, alpha, dotNH, dotTH, dotBH );
	#else
		float V = V_GGX_SmithCorrelated( alpha, dotNL, dotNV );
		float D = D_GGX( alpha, dotNH );
	#endif
	return F * ( V * D );
}
vec2 LTC_Uv( const in vec3 N, const in vec3 V, const in float roughness ) {
	const float LUT_SIZE = 64.0;
	const float LUT_SCALE = ( LUT_SIZE - 1.0 ) / LUT_SIZE;
	const float LUT_BIAS = 0.5 / LUT_SIZE;
	float dotNV = saturate( dot( N, V ) );
	vec2 uv = vec2( roughness, sqrt( 1.0 - dotNV ) );
	uv = uv * LUT_SCALE + LUT_BIAS;
	return uv;
}
float LTC_ClippedSphereFormFactor( const in vec3 f ) {
	float l = length( f );
	return max( ( l * l + f.z ) / ( l + 1.0 ), 0.0 );
}
vec3 LTC_EdgeVectorFormFactor( const in vec3 v1, const in vec3 v2 ) {
	float x = dot( v1, v2 );
	float y = abs( x );
	float a = 0.8543985 + ( 0.4965155 + 0.0145206 * y ) * y;
	float b = 3.4175940 + ( 4.1616724 + y ) * y;
	float v = a / b;
	float theta_sintheta = ( x > 0.0 ) ? v : 0.5 * inversesqrt( max( 1.0 - x * x, 1e-7 ) ) - v;
	return cross( v1, v2 ) * theta_sintheta;
}
vec3 LTC_Evaluate( const in vec3 N, const in vec3 V, const in vec3 P, const in mat3 mInv, const in vec3 rectCoords[ 4 ] ) {
	vec3 v1 = rectCoords[ 1 ] - rectCoords[ 0 ];
	vec3 v2 = rectCoords[ 3 ] - rectCoords[ 0 ];
	vec3 lightNormal = cross( v1, v2 );
	if( dot( lightNormal, P - rectCoords[ 0 ] ) < 0.0 ) return vec3( 0.0 );
	vec3 T1, T2;
	T1 = normalize( V - N * dot( V, N ) );
	T2 = - cross( N, T1 );
	mat3 mat = mInv * transposeMat3( mat3( T1, T2, N ) );
	vec3 coords[ 4 ];
	coords[ 0 ] = mat * ( rectCoords[ 0 ] - P );
	coords[ 1 ] = mat * ( rectCoords[ 1 ] - P );
	coords[ 2 ] = mat * ( rectCoords[ 2 ] - P );
	coords[ 3 ] = mat * ( rectCoords[ 3 ] - P );
	coords[ 0 ] = normalize( coords[ 0 ] );
	coords[ 1 ] = normalize( coords[ 1 ] );
	coords[ 2 ] = normalize( coords[ 2 ] );
	coords[ 3 ] = normalize( coords[ 3 ] );
	vec3 vectorFormFactor = vec3( 0.0 );
	vectorFormFactor += LTC_EdgeVectorFormFactor( coords[ 0 ], coords[ 1 ] );
	vectorFormFactor += LTC_EdgeVectorFormFactor( coords[ 1 ], coords[ 2 ] );
	vectorFormFactor += LTC_EdgeVectorFormFactor( coords[ 2 ], coords[ 3 ] );
	vectorFormFactor += LTC_EdgeVectorFormFactor( coords[ 3 ], coords[ 0 ] );
	float result = LTC_ClippedSphereFormFactor( vectorFormFactor );
	return vec3( result );
}
#if defined( USE_SHEEN )
float D_Charlie( float roughness, float dotNH ) {
	float alpha = pow2( roughness );
	float invAlpha = 1.0 / alpha;
	float cos2h = dotNH * dotNH;
	float sin2h = max( 1.0 - cos2h, 0.0078125 );
	return ( 2.0 + invAlpha ) * pow( sin2h, invAlpha * 0.5 ) / ( 2.0 * PI );
}
float V_Neubelt( float dotNV, float dotNL ) {
	return saturate( 1.0 / ( 4.0 * ( dotNL + dotNV - dotNL * dotNV ) ) );
}
vec3 BRDF_Sheen( const in vec3 lightDir, const in vec3 viewDir, const in vec3 normal, vec3 sheenColor, const in float sheenRoughness ) {
	vec3 halfDir = normalize( lightDir + viewDir );
	float dotNL = saturate( dot( normal, lightDir ) );
	float dotNV = saturate( dot( normal, viewDir ) );
	float dotNH = saturate( dot( normal, halfDir ) );
	float D = D_Charlie( sheenRoughness, dotNH );
	float V = V_Neubelt( dotNV, dotNL );
	return sheenColor * ( D * V );
}
#endif
float IBLSheenBRDF( const in vec3 normal, const in vec3 viewDir, const in float roughness ) {
	float dotNV = saturate( dot( normal, viewDir ) );
	float r2 = roughness * roughness;
	float a = roughness < 0.25 ? -339.2 * r2 + 161.4 * roughness - 25.9 : -8.48 * r2 + 14.3 * roughness - 9.95;
	float b = roughness < 0.25 ? 44.0 * r2 - 23.7 * roughness + 3.26 : 1.97 * r2 - 3.27 * roughness + 0.72;
	float DG = exp( a * dotNV + b ) + ( roughness < 0.25 ? 0.0 : 0.1 * ( roughness - 0.25 ) );
	return saturate( DG * RECIPROCAL_PI );
}
vec2 DFGApprox( const in vec3 normal, const in vec3 viewDir, const in float roughness ) {
	float dotNV = saturate( dot( normal, viewDir ) );
	const vec4 c0 = vec4( - 1, - 0.0275, - 0.572, 0.022 );
	const vec4 c1 = vec4( 1, 0.0425, 1.04, - 0.04 );
	vec4 r = roughness * c0 + c1;
	float a004 = min( r.x * r.x, exp2( - 9.28 * dotNV ) ) * r.x + r.y;
	vec2 fab = vec2( - 1.04, 1.04 ) * a004 + r.zw;
	return fab;
}
vec3 EnvironmentBRDF( const in vec3 normal, const in vec3 viewDir, const in vec3 specularColor, const in float specularF90, const in float roughness ) {
	vec2 fab = DFGApprox( normal, viewDir, roughness );
	return specularColor * fab.x + specularF90 * fab.y;
}
#ifdef USE_IRIDESCENCE
void computeMultiscatteringIridescence( const in vec3 normal, const in vec3 viewDir, const in vec3 specularColor, const in float specularF90, const in float iridescence, const in vec3 iridescenceF0, const in float roughness, inout vec3 singleScatter, inout vec3 multiScatter ) {
#else
void computeMultiscattering( const in vec3 normal, const in vec3 viewDir, const in vec3 specularColor, const in float specularF90, const in float roughness, inout vec3 singleScatter, inout vec3 multiScatter ) {
#endif
	vec2 fab = DFGApprox( normal, viewDir, roughness );
	#ifdef USE_IRIDESCENCE
		vec3 Fr = mix( specularColor, iridescenceF0, iridescence );
	#else
		vec3 Fr = specularColor;
	#endif
	vec3 FssEss = Fr * fab.x + specularF90 * fab.y;
	float Ess = fab.x + fab.y;
	float Ems = 1.0 - Ess;
	vec3 Favg = Fr + ( 1.0 - Fr ) * 0.047619;	vec3 Fms = FssEss * Favg / ( 1.0 - Ems * Favg );
	singleScatter += FssEss;
	multiScatter += Fms * Ems;
}
#if NUM_RECT_AREA_LIGHTS > 0
	void RE_Direct_RectArea_Physical( const in RectAreaLight rectAreaLight, const in vec3 geometryPosition, const in vec3 geometryNormal, const in vec3 geometryViewDir, const in vec3 geometryClearcoatNormal, const in PhysicalMaterial material, inout ReflectedLight reflectedLight ) {
		vec3 normal = geometryNormal;
		vec3 viewDir = geometryViewDir;
		vec3 position = geometryPosition;
		vec3 lightPos = rectAreaLight.position;
		vec3 halfWidth = rectAreaLight.halfWidth;
		vec3 halfHeight = rectAreaLight.halfHeight;
		vec3 lightColor = rectAreaLight.color;
		float roughness = material.roughness;
		vec3 rectCoords[ 4 ];
		rectCoords[ 0 ] = lightPos + halfWidth - halfHeight;		rectCoords[ 1 ] = lightPos - halfWidth - halfHeight;
		rectCoords[ 2 ] = lightPos - halfWidth + halfHeight;
		rectCoords[ 3 ] = lightPos + halfWidth + halfHeight;
		vec2 uv = LTC_Uv( normal, viewDir, roughness );
		vec4 t1 = texture2D( ltc_1, uv );
		vec4 t2 = texture2D( ltc_2, uv );
		mat3 mInv = mat3(
			vec3( t1.x, 0, t1.y ),
			vec3(    0, 1,    0 ),
			vec3( t1.z, 0, t1.w )
		);
		vec3 fresnel = ( material.specularColor * t2.x + ( vec3( 1.0 ) - material.specularColor ) * t2.y );
		reflectedLight.directSpecular += lightColor * fresnel * LTC_Evaluate( normal, viewDir, position, mInv, rectCoords );
		reflectedLight.directDiffuse += lightColor * material.diffuseColor * LTC_Evaluate( normal, viewDir, position, mat3( 1.0 ), rectCoords );
	}
#endif
void RE_Direct_Physical( const in IncidentLight directLight, const in vec3 geometryPosition, const in vec3 geometryNormal, const in vec3 geometryViewDir, const in vec3 geometryClearcoatNormal, const in PhysicalMaterial material, inout ReflectedLight reflectedLight ) {
	float dotNL = saturate( dot( geometryNormal, directLight.direction ) );
	vec3 irradiance = dotNL * directLight.color;
	#ifdef USE_CLEARCOAT
		float dotNLcc = saturate( dot( geometryClearcoatNormal, directLight.direction ) );
		vec3 ccIrradiance = dotNLcc * directLight.color;
		clearcoatSpecularDirect += ccIrradiance * BRDF_GGX_Clearcoat( directLight.direction, geometryViewDir, geometryClearcoatNormal, material );
	#endif
	#ifdef USE_SHEEN
		sheenSpecularDirect += irradiance * BRDF_Sheen( directLight.direction, geometryViewDir, geometryNormal, material.sheenColor, material.sheenRoughness );
	#endif
	reflectedLight.directSpecular += irradiance * BRDF_GGX( directLight.direction, geometryViewDir, geometryNormal, material );
	reflectedLight.directDiffuse += irradiance * BRDF_Lambert( material.diffuseColor );
}
void RE_IndirectDiffuse_Physical( const in vec3 irradiance, const in vec3 geometryPosition, const in vec3 geometryNormal, const in vec3 geometryViewDir, const in vec3 geometryClearcoatNormal, const in PhysicalMaterial material, inout ReflectedLight reflectedLight ) {
	reflectedLight.indirectDiffuse += irradiance * BRDF_Lambert( material.diffuseColor );
}
void RE_IndirectSpecular_Physical( const in vec3 radiance, const in vec3 irradiance, const in vec3 clearcoatRadiance, const in vec3 geometryPosition, const in vec3 geometryNormal, const in vec3 geometryViewDir, const in vec3 geometryClearcoatNormal, const in PhysicalMaterial material, inout ReflectedLight reflectedLight) {
	#ifdef USE_CLEARCOAT
		clearcoatSpecularIndirect += clearcoatRadiance * EnvironmentBRDF( geometryClearcoatNormal, geometryViewDir, material.clearcoatF0, material.clearcoatF90, material.clearcoatRoughness );
	#endif
	#ifdef USE_SHEEN
		sheenSpecularIndirect += irradiance * material.sheenColor * IBLSheenBRDF( geometryNormal, geometryViewDir, material.sheenRoughness );
	#endif
	vec3 singleScattering = vec3( 0.0 );
	vec3 multiScattering = vec3( 0.0 );
	vec3 cosineWeightedIrradiance = irradiance * RECIPROCAL_PI;
	#ifdef USE_IRIDESCENCE
		computeMultiscatteringIridescence( geometryNormal, geometryViewDir, material.specularColor, material.specularF90, material.iridescence, material.iridescenceFresnel, material.roughness, singleScattering, multiScattering );
	#else
		computeMultiscattering( geometryNormal, geometryViewDir, material.specularColor, material.specularF90, material.roughness, singleScattering, multiScattering );
	#endif
	vec3 totalScattering = singleScattering + multiScattering;
	vec3 diffuse = material.diffuseColor * ( 1.0 - max( max( totalScattering.r, totalScattering.g ), totalScattering.b ) );
	reflectedLight.indirectSpecular += radiance * singleScattering;
	reflectedLight.indirectSpecular += multiScattering * cosineWeightedIrradiance;
	reflectedLight.indirectDiffuse += diffuse * cosineWeightedIrradiance;
}
#define RE_Direct				RE_Direct_Physical
#define RE_Direct_RectArea		RE_Direct_RectArea_Physical
#define RE_IndirectDiffuse		RE_IndirectDiffuse_Physical
#define RE_IndirectSpecular		RE_IndirectSpecular_Physical
float computeSpecularOcclusion( const in float dotNV, const in float ambientOcclusion, const in float roughness ) {
	return saturate( pow( dotNV + ambientOcclusion, exp2( - 16.0 * roughness - 1.0 ) ) - 1.0 + ambientOcclusion );
}`,jd=`
vec3 geometryPosition = - vViewPosition;
vec3 geometryNormal = normal;
vec3 geometryViewDir = ( isOrthographic ) ? vec3( 0, 0, 1 ) : normalize( vViewPosition );
vec3 geometryClearcoatNormal = vec3( 0.0 );
#ifdef USE_CLEARCOAT
	geometryClearcoatNormal = clearcoatNormal;
#endif
#ifdef USE_IRIDESCENCE
	float dotNVi = saturate( dot( normal, geometryViewDir ) );
	if ( material.iridescenceThickness == 0.0 ) {
		material.iridescence = 0.0;
	} else {
		material.iridescence = saturate( material.iridescence );
	}
	if ( material.iridescence > 0.0 ) {
		material.iridescenceFresnel = evalIridescence( 1.0, material.iridescenceIOR, dotNVi, material.iridescenceThickness, material.specularColor );
		material.iridescenceF0 = Schlick_to_F0( material.iridescenceFresnel, 1.0, dotNVi );
	}
#endif
IncidentLight directLight;
#if ( NUM_POINT_LIGHTS > 0 ) && defined( RE_Direct )
	PointLight pointLight;
	#if defined( USE_SHADOWMAP ) && NUM_POINT_LIGHT_SHADOWS > 0
	PointLightShadow pointLightShadow;
	#endif
	#pragma unroll_loop_start
	for ( int i = 0; i < NUM_POINT_LIGHTS; i ++ ) {
		pointLight = pointLights[ i ];
		getPointLightInfo( pointLight, geometryPosition, directLight );
		#if defined( USE_SHADOWMAP ) && ( UNROLLED_LOOP_INDEX < NUM_POINT_LIGHT_SHADOWS )
		pointLightShadow = pointLightShadows[ i ];
		directLight.color *= ( directLight.visible && receiveShadow ) ? getPointShadow( pointShadowMap[ i ], pointLightShadow.shadowMapSize, pointLightShadow.shadowIntensity, pointLightShadow.shadowBias, pointLightShadow.shadowRadius, vPointShadowCoord[ i ], pointLightShadow.shadowCameraNear, pointLightShadow.shadowCameraFar ) : 1.0;
		#endif
		RE_Direct( directLight, geometryPosition, geometryNormal, geometryViewDir, geometryClearcoatNormal, material, reflectedLight );
	}
	#pragma unroll_loop_end
#endif
#if ( NUM_SPOT_LIGHTS > 0 ) && defined( RE_Direct )
	SpotLight spotLight;
	vec4 spotColor;
	vec3 spotLightCoord;
	bool inSpotLightMap;
	#if defined( USE_SHADOWMAP ) && NUM_SPOT_LIGHT_SHADOWS > 0
	SpotLightShadow spotLightShadow;
	#endif
	#pragma unroll_loop_start
	for ( int i = 0; i < NUM_SPOT_LIGHTS; i ++ ) {
		spotLight = spotLights[ i ];
		getSpotLightInfo( spotLight, geometryPosition, directLight );
		#if ( UNROLLED_LOOP_INDEX < NUM_SPOT_LIGHT_SHADOWS_WITH_MAPS )
		#define SPOT_LIGHT_MAP_INDEX UNROLLED_LOOP_INDEX
		#elif ( UNROLLED_LOOP_INDEX < NUM_SPOT_LIGHT_SHADOWS )
		#define SPOT_LIGHT_MAP_INDEX NUM_SPOT_LIGHT_MAPS
		#else
		#define SPOT_LIGHT_MAP_INDEX ( UNROLLED_LOOP_INDEX - NUM_SPOT_LIGHT_SHADOWS + NUM_SPOT_LIGHT_SHADOWS_WITH_MAPS )
		#endif
		#if ( SPOT_LIGHT_MAP_INDEX < NUM_SPOT_LIGHT_MAPS )
			spotLightCoord = vSpotLightCoord[ i ].xyz / vSpotLightCoord[ i ].w;
			inSpotLightMap = all( lessThan( abs( spotLightCoord * 2. - 1. ), vec3( 1.0 ) ) );
			spotColor = texture2D( spotLightMap[ SPOT_LIGHT_MAP_INDEX ], spotLightCoord.xy );
			directLight.color = inSpotLightMap ? directLight.color * spotColor.rgb : directLight.color;
		#endif
		#undef SPOT_LIGHT_MAP_INDEX
		#if defined( USE_SHADOWMAP ) && ( UNROLLED_LOOP_INDEX < NUM_SPOT_LIGHT_SHADOWS )
		spotLightShadow = spotLightShadows[ i ];
		directLight.color *= ( directLight.visible && receiveShadow ) ? getShadow( spotShadowMap[ i ], spotLightShadow.shadowMapSize, spotLightShadow.shadowIntensity, spotLightShadow.shadowBias, spotLightShadow.shadowRadius, vSpotLightCoord[ i ] ) : 1.0;
		#endif
		RE_Direct( directLight, geometryPosition, geometryNormal, geometryViewDir, geometryClearcoatNormal, material, reflectedLight );
	}
	#pragma unroll_loop_end
#endif
#if ( NUM_DIR_LIGHTS > 0 ) && defined( RE_Direct )
	DirectionalLight directionalLight;
	#if defined( USE_SHADOWMAP ) && NUM_DIR_LIGHT_SHADOWS > 0
	DirectionalLightShadow directionalLightShadow;
	#endif
	#pragma unroll_loop_start
	for ( int i = 0; i < NUM_DIR_LIGHTS; i ++ ) {
		directionalLight = directionalLights[ i ];
		getDirectionalLightInfo( directionalLight, directLight );
		#if defined( USE_SHADOWMAP ) && ( UNROLLED_LOOP_INDEX < NUM_DIR_LIGHT_SHADOWS )
		directionalLightShadow = directionalLightShadows[ i ];
		directLight.color *= ( directLight.visible && receiveShadow ) ? getShadow( directionalShadowMap[ i ], directionalLightShadow.shadowMapSize, directionalLightShadow.shadowIntensity, directionalLightShadow.shadowBias, directionalLightShadow.shadowRadius, vDirectionalShadowCoord[ i ] ) : 1.0;
		#endif
		RE_Direct( directLight, geometryPosition, geometryNormal, geometryViewDir, geometryClearcoatNormal, material, reflectedLight );
	}
	#pragma unroll_loop_end
#endif
#if ( NUM_RECT_AREA_LIGHTS > 0 ) && defined( RE_Direct_RectArea )
	RectAreaLight rectAreaLight;
	#pragma unroll_loop_start
	for ( int i = 0; i < NUM_RECT_AREA_LIGHTS; i ++ ) {
		rectAreaLight = rectAreaLights[ i ];
		RE_Direct_RectArea( rectAreaLight, geometryPosition, geometryNormal, geometryViewDir, geometryClearcoatNormal, material, reflectedLight );
	}
	#pragma unroll_loop_end
#endif
#if defined( RE_IndirectDiffuse )
	vec3 iblIrradiance = vec3( 0.0 );
	vec3 irradiance = getAmbientLightIrradiance( ambientLightColor );
	#if defined( USE_LIGHT_PROBES )
		irradiance += getLightProbeIrradiance( lightProbe, geometryNormal );
	#endif
	#if ( NUM_HEMI_LIGHTS > 0 )
		#pragma unroll_loop_start
		for ( int i = 0; i < NUM_HEMI_LIGHTS; i ++ ) {
			irradiance += getHemisphereLightIrradiance( hemisphereLights[ i ], geometryNormal );
		}
		#pragma unroll_loop_end
	#endif
#endif
#if defined( RE_IndirectSpecular )
	vec3 radiance = vec3( 0.0 );
	vec3 clearcoatRadiance = vec3( 0.0 );
#endif`,tf=`#if defined( RE_IndirectDiffuse )
	#ifdef USE_LIGHTMAP
		vec4 lightMapTexel = texture2D( lightMap, vLightMapUv );
		vec3 lightMapIrradiance = lightMapTexel.rgb * lightMapIntensity;
		irradiance += lightMapIrradiance;
	#endif
	#if defined( USE_ENVMAP ) && defined( STANDARD ) && defined( ENVMAP_TYPE_CUBE_UV )
		iblIrradiance += getIBLIrradiance( geometryNormal );
	#endif
#endif
#if defined( USE_ENVMAP ) && defined( RE_IndirectSpecular )
	#ifdef USE_ANISOTROPY
		radiance += getIBLAnisotropyRadiance( geometryViewDir, geometryNormal, material.roughness, material.anisotropyB, material.anisotropy );
	#else
		radiance += getIBLRadiance( geometryViewDir, geometryNormal, material.roughness );
	#endif
	#ifdef USE_CLEARCOAT
		clearcoatRadiance += getIBLRadiance( geometryViewDir, geometryClearcoatNormal, material.clearcoatRoughness );
	#endif
#endif`,ef=`#if defined( RE_IndirectDiffuse )
	RE_IndirectDiffuse( irradiance, geometryPosition, geometryNormal, geometryViewDir, geometryClearcoatNormal, material, reflectedLight );
#endif
#if defined( RE_IndirectSpecular )
	RE_IndirectSpecular( radiance, iblIrradiance, clearcoatRadiance, geometryPosition, geometryNormal, geometryViewDir, geometryClearcoatNormal, material, reflectedLight );
#endif`,nf=`#if defined( USE_LOGARITHMIC_DEPTH_BUFFER )
	gl_FragDepth = vIsPerspective == 0.0 ? gl_FragCoord.z : log2( vFragDepth ) * logDepthBufFC * 0.5;
#endif`,sf=`#if defined( USE_LOGARITHMIC_DEPTH_BUFFER )
	uniform float logDepthBufFC;
	varying float vFragDepth;
	varying float vIsPerspective;
#endif`,rf=`#ifdef USE_LOGARITHMIC_DEPTH_BUFFER
	varying float vFragDepth;
	varying float vIsPerspective;
#endif`,of=`#ifdef USE_LOGARITHMIC_DEPTH_BUFFER
	vFragDepth = 1.0 + gl_Position.w;
	vIsPerspective = float( isPerspectiveMatrix( projectionMatrix ) );
#endif`,af=`#ifdef USE_MAP
	vec4 sampledDiffuseColor = texture2D( map, vMapUv );
	#ifdef DECODE_VIDEO_TEXTURE
		sampledDiffuseColor = sRGBTransferEOTF( sampledDiffuseColor );
	#endif
	diffuseColor *= sampledDiffuseColor;
#endif`,lf=`#ifdef USE_MAP
	uniform sampler2D map;
#endif`,cf=`#if defined( USE_MAP ) || defined( USE_ALPHAMAP )
	#if defined( USE_POINTS_UV )
		vec2 uv = vUv;
	#else
		vec2 uv = ( uvTransform * vec3( gl_PointCoord.x, 1.0 - gl_PointCoord.y, 1 ) ).xy;
	#endif
#endif
#ifdef USE_MAP
	diffuseColor *= texture2D( map, uv );
#endif
#ifdef USE_ALPHAMAP
	diffuseColor.a *= texture2D( alphaMap, uv ).g;
#endif`,hf=`#if defined( USE_POINTS_UV )
	varying vec2 vUv;
#else
	#if defined( USE_MAP ) || defined( USE_ALPHAMAP )
		uniform mat3 uvTransform;
	#endif
#endif
#ifdef USE_MAP
	uniform sampler2D map;
#endif
#ifdef USE_ALPHAMAP
	uniform sampler2D alphaMap;
#endif`,uf=`float metalnessFactor = metalness;
#ifdef USE_METALNESSMAP
	vec4 texelMetalness = texture2D( metalnessMap, vMetalnessMapUv );
	metalnessFactor *= texelMetalness.b;
#endif`,df=`#ifdef USE_METALNESSMAP
	uniform sampler2D metalnessMap;
#endif`,ff=`#ifdef USE_INSTANCING_MORPH
	float morphTargetInfluences[ MORPHTARGETS_COUNT ];
	float morphTargetBaseInfluence = texelFetch( morphTexture, ivec2( 0, gl_InstanceID ), 0 ).r;
	for ( int i = 0; i < MORPHTARGETS_COUNT; i ++ ) {
		morphTargetInfluences[i] =  texelFetch( morphTexture, ivec2( i + 1, gl_InstanceID ), 0 ).r;
	}
#endif`,pf=`#if defined( USE_MORPHCOLORS )
	vColor *= morphTargetBaseInfluence;
	for ( int i = 0; i < MORPHTARGETS_COUNT; i ++ ) {
		#if defined( USE_COLOR_ALPHA )
			if ( morphTargetInfluences[ i ] != 0.0 ) vColor += getMorph( gl_VertexID, i, 2 ) * morphTargetInfluences[ i ];
		#elif defined( USE_COLOR )
			if ( morphTargetInfluences[ i ] != 0.0 ) vColor += getMorph( gl_VertexID, i, 2 ).rgb * morphTargetInfluences[ i ];
		#endif
	}
#endif`,mf=`#ifdef USE_MORPHNORMALS
	objectNormal *= morphTargetBaseInfluence;
	for ( int i = 0; i < MORPHTARGETS_COUNT; i ++ ) {
		if ( morphTargetInfluences[ i ] != 0.0 ) objectNormal += getMorph( gl_VertexID, i, 1 ).xyz * morphTargetInfluences[ i ];
	}
#endif`,gf=`#ifdef USE_MORPHTARGETS
	#ifndef USE_INSTANCING_MORPH
		uniform float morphTargetBaseInfluence;
		uniform float morphTargetInfluences[ MORPHTARGETS_COUNT ];
	#endif
	uniform sampler2DArray morphTargetsTexture;
	uniform ivec2 morphTargetsTextureSize;
	vec4 getMorph( const in int vertexIndex, const in int morphTargetIndex, const in int offset ) {
		int texelIndex = vertexIndex * MORPHTARGETS_TEXTURE_STRIDE + offset;
		int y = texelIndex / morphTargetsTextureSize.x;
		int x = texelIndex - y * morphTargetsTextureSize.x;
		ivec3 morphUV = ivec3( x, y, morphTargetIndex );
		return texelFetch( morphTargetsTexture, morphUV, 0 );
	}
#endif`,_f=`#ifdef USE_MORPHTARGETS
	transformed *= morphTargetBaseInfluence;
	for ( int i = 0; i < MORPHTARGETS_COUNT; i ++ ) {
		if ( morphTargetInfluences[ i ] != 0.0 ) transformed += getMorph( gl_VertexID, i, 0 ).xyz * morphTargetInfluences[ i ];
	}
#endif`,xf=`float faceDirection = gl_FrontFacing ? 1.0 : - 1.0;
#ifdef FLAT_SHADED
	vec3 fdx = dFdx( vViewPosition );
	vec3 fdy = dFdy( vViewPosition );
	vec3 normal = normalize( cross( fdx, fdy ) );
#else
	vec3 normal = normalize( vNormal );
	#ifdef DOUBLE_SIDED
		normal *= faceDirection;
	#endif
#endif
#if defined( USE_NORMALMAP_TANGENTSPACE ) || defined( USE_CLEARCOAT_NORMALMAP ) || defined( USE_ANISOTROPY )
	#ifdef USE_TANGENT
		mat3 tbn = mat3( normalize( vTangent ), normalize( vBitangent ), normal );
	#else
		mat3 tbn = getTangentFrame( - vViewPosition, normal,
		#if defined( USE_NORMALMAP )
			vNormalMapUv
		#elif defined( USE_CLEARCOAT_NORMALMAP )
			vClearcoatNormalMapUv
		#else
			vUv
		#endif
		);
	#endif
	#if defined( DOUBLE_SIDED ) && ! defined( FLAT_SHADED )
		tbn[0] *= faceDirection;
		tbn[1] *= faceDirection;
	#endif
#endif
#ifdef USE_CLEARCOAT_NORMALMAP
	#ifdef USE_TANGENT
		mat3 tbn2 = mat3( normalize( vTangent ), normalize( vBitangent ), normal );
	#else
		mat3 tbn2 = getTangentFrame( - vViewPosition, normal, vClearcoatNormalMapUv );
	#endif
	#if defined( DOUBLE_SIDED ) && ! defined( FLAT_SHADED )
		tbn2[0] *= faceDirection;
		tbn2[1] *= faceDirection;
	#endif
#endif
vec3 nonPerturbedNormal = normal;`,yf=`#ifdef USE_NORMALMAP_OBJECTSPACE
	normal = texture2D( normalMap, vNormalMapUv ).xyz * 2.0 - 1.0;
	#ifdef FLIP_SIDED
		normal = - normal;
	#endif
	#ifdef DOUBLE_SIDED
		normal = normal * faceDirection;
	#endif
	normal = normalize( normalMatrix * normal );
#elif defined( USE_NORMALMAP_TANGENTSPACE )
	vec3 mapN = texture2D( normalMap, vNormalMapUv ).xyz * 2.0 - 1.0;
	mapN.xy *= normalScale;
	normal = normalize( tbn * mapN );
#elif defined( USE_BUMPMAP )
	normal = perturbNormalArb( - vViewPosition, normal, dHdxy_fwd(), faceDirection );
#endif`,vf=`#ifndef FLAT_SHADED
	varying vec3 vNormal;
	#ifdef USE_TANGENT
		varying vec3 vTangent;
		varying vec3 vBitangent;
	#endif
#endif`,Mf=`#ifndef FLAT_SHADED
	varying vec3 vNormal;
	#ifdef USE_TANGENT
		varying vec3 vTangent;
		varying vec3 vBitangent;
	#endif
#endif`,Sf=`#ifndef FLAT_SHADED
	vNormal = normalize( transformedNormal );
	#ifdef USE_TANGENT
		vTangent = normalize( transformedTangent );
		vBitangent = normalize( cross( vNormal, vTangent ) * tangent.w );
	#endif
#endif`,bf=`#ifdef USE_NORMALMAP
	uniform sampler2D normalMap;
	uniform vec2 normalScale;
#endif
#ifdef USE_NORMALMAP_OBJECTSPACE
	uniform mat3 normalMatrix;
#endif
#if ! defined ( USE_TANGENT ) && ( defined ( USE_NORMALMAP_TANGENTSPACE ) || defined ( USE_CLEARCOAT_NORMALMAP ) || defined( USE_ANISOTROPY ) )
	mat3 getTangentFrame( vec3 eye_pos, vec3 surf_norm, vec2 uv ) {
		vec3 q0 = dFdx( eye_pos.xyz );
		vec3 q1 = dFdy( eye_pos.xyz );
		vec2 st0 = dFdx( uv.st );
		vec2 st1 = dFdy( uv.st );
		vec3 N = surf_norm;
		vec3 q1perp = cross( q1, N );
		vec3 q0perp = cross( N, q0 );
		vec3 T = q1perp * st0.x + q0perp * st1.x;
		vec3 B = q1perp * st0.y + q0perp * st1.y;
		float det = max( dot( T, T ), dot( B, B ) );
		float scale = ( det == 0.0 ) ? 0.0 : inversesqrt( det );
		return mat3( T * scale, B * scale, N );
	}
#endif`,Tf=`#ifdef USE_CLEARCOAT
	vec3 clearcoatNormal = nonPerturbedNormal;
#endif`,Ef=`#ifdef USE_CLEARCOAT_NORMALMAP
	vec3 clearcoatMapN = texture2D( clearcoatNormalMap, vClearcoatNormalMapUv ).xyz * 2.0 - 1.0;
	clearcoatMapN.xy *= clearcoatNormalScale;
	clearcoatNormal = normalize( tbn2 * clearcoatMapN );
#endif`,wf=`#ifdef USE_CLEARCOATMAP
	uniform sampler2D clearcoatMap;
#endif
#ifdef USE_CLEARCOAT_NORMALMAP
	uniform sampler2D clearcoatNormalMap;
	uniform vec2 clearcoatNormalScale;
#endif
#ifdef USE_CLEARCOAT_ROUGHNESSMAP
	uniform sampler2D clearcoatRoughnessMap;
#endif`,Af=`#ifdef USE_IRIDESCENCEMAP
	uniform sampler2D iridescenceMap;
#endif
#ifdef USE_IRIDESCENCE_THICKNESSMAP
	uniform sampler2D iridescenceThicknessMap;
#endif`,Cf=`#ifdef OPAQUE
diffuseColor.a = 1.0;
#endif
#ifdef USE_TRANSMISSION
diffuseColor.a *= material.transmissionAlpha;
#endif
gl_FragColor = vec4( outgoingLight, diffuseColor.a );`,Rf=`vec3 packNormalToRGB( const in vec3 normal ) {
	return normalize( normal ) * 0.5 + 0.5;
}
vec3 unpackRGBToNormal( const in vec3 rgb ) {
	return 2.0 * rgb.xyz - 1.0;
}
const float PackUpscale = 256. / 255.;const float UnpackDownscale = 255. / 256.;const float ShiftRight8 = 1. / 256.;
const float Inv255 = 1. / 255.;
const vec4 PackFactors = vec4( 1.0, 256.0, 256.0 * 256.0, 256.0 * 256.0 * 256.0 );
const vec2 UnpackFactors2 = vec2( UnpackDownscale, 1.0 / PackFactors.g );
const vec3 UnpackFactors3 = vec3( UnpackDownscale / PackFactors.rg, 1.0 / PackFactors.b );
const vec4 UnpackFactors4 = vec4( UnpackDownscale / PackFactors.rgb, 1.0 / PackFactors.a );
vec4 packDepthToRGBA( const in float v ) {
	if( v <= 0.0 )
		return vec4( 0., 0., 0., 0. );
	if( v >= 1.0 )
		return vec4( 1., 1., 1., 1. );
	float vuf;
	float af = modf( v * PackFactors.a, vuf );
	float bf = modf( vuf * ShiftRight8, vuf );
	float gf = modf( vuf * ShiftRight8, vuf );
	return vec4( vuf * Inv255, gf * PackUpscale, bf * PackUpscale, af );
}
vec3 packDepthToRGB( const in float v ) {
	if( v <= 0.0 )
		return vec3( 0., 0., 0. );
	if( v >= 1.0 )
		return vec3( 1., 1., 1. );
	float vuf;
	float bf = modf( v * PackFactors.b, vuf );
	float gf = modf( vuf * ShiftRight8, vuf );
	return vec3( vuf * Inv255, gf * PackUpscale, bf );
}
vec2 packDepthToRG( const in float v ) {
	if( v <= 0.0 )
		return vec2( 0., 0. );
	if( v >= 1.0 )
		return vec2( 1., 1. );
	float vuf;
	float gf = modf( v * 256., vuf );
	return vec2( vuf * Inv255, gf );
}
float unpackRGBAToDepth( const in vec4 v ) {
	return dot( v, UnpackFactors4 );
}
float unpackRGBToDepth( const in vec3 v ) {
	return dot( v, UnpackFactors3 );
}
float unpackRGToDepth( const in vec2 v ) {
	return v.r * UnpackFactors2.r + v.g * UnpackFactors2.g;
}
vec4 pack2HalfToRGBA( const in vec2 v ) {
	vec4 r = vec4( v.x, fract( v.x * 255.0 ), v.y, fract( v.y * 255.0 ) );
	return vec4( r.x - r.y / 255.0, r.y, r.z - r.w / 255.0, r.w );
}
vec2 unpackRGBATo2Half( const in vec4 v ) {
	return vec2( v.x + ( v.y / 255.0 ), v.z + ( v.w / 255.0 ) );
}
float viewZToOrthographicDepth( const in float viewZ, const in float near, const in float far ) {
	return ( viewZ + near ) / ( near - far );
}
float orthographicDepthToViewZ( const in float depth, const in float near, const in float far ) {
	return depth * ( near - far ) - near;
}
float viewZToPerspectiveDepth( const in float viewZ, const in float near, const in float far ) {
	return ( ( near + viewZ ) * far ) / ( ( far - near ) * viewZ );
}
float perspectiveDepthToViewZ( const in float depth, const in float near, const in float far ) {
	return ( near * far ) / ( ( far - near ) * depth - far );
}`,If=`#ifdef PREMULTIPLIED_ALPHA
	gl_FragColor.rgb *= gl_FragColor.a;
#endif`,Pf=`vec4 mvPosition = vec4( transformed, 1.0 );
#ifdef USE_BATCHING
	mvPosition = batchingMatrix * mvPosition;
#endif
#ifdef USE_INSTANCING
	mvPosition = instanceMatrix * mvPosition;
#endif
mvPosition = modelViewMatrix * mvPosition;
gl_Position = projectionMatrix * mvPosition;`,Lf=`#ifdef DITHERING
	gl_FragColor.rgb = dithering( gl_FragColor.rgb );
#endif`,Df=`#ifdef DITHERING
	vec3 dithering( vec3 color ) {
		float grid_position = rand( gl_FragCoord.xy );
		vec3 dither_shift_RGB = vec3( 0.25 / 255.0, -0.25 / 255.0, 0.25 / 255.0 );
		dither_shift_RGB = mix( 2.0 * dither_shift_RGB, -2.0 * dither_shift_RGB, grid_position );
		return color + dither_shift_RGB;
	}
#endif`,Uf=`float roughnessFactor = roughness;
#ifdef USE_ROUGHNESSMAP
	vec4 texelRoughness = texture2D( roughnessMap, vRoughnessMapUv );
	roughnessFactor *= texelRoughness.g;
#endif`,Nf=`#ifdef USE_ROUGHNESSMAP
	uniform sampler2D roughnessMap;
#endif`,Ff=`#if NUM_SPOT_LIGHT_COORDS > 0
	varying vec4 vSpotLightCoord[ NUM_SPOT_LIGHT_COORDS ];
#endif
#if NUM_SPOT_LIGHT_MAPS > 0
	uniform sampler2D spotLightMap[ NUM_SPOT_LIGHT_MAPS ];
#endif
#ifdef USE_SHADOWMAP
	#if NUM_DIR_LIGHT_SHADOWS > 0
		uniform sampler2D directionalShadowMap[ NUM_DIR_LIGHT_SHADOWS ];
		varying vec4 vDirectionalShadowCoord[ NUM_DIR_LIGHT_SHADOWS ];
		struct DirectionalLightShadow {
			float shadowIntensity;
			float shadowBias;
			float shadowNormalBias;
			float shadowRadius;
			vec2 shadowMapSize;
		};
		uniform DirectionalLightShadow directionalLightShadows[ NUM_DIR_LIGHT_SHADOWS ];
	#endif
	#if NUM_SPOT_LIGHT_SHADOWS > 0
		uniform sampler2D spotShadowMap[ NUM_SPOT_LIGHT_SHADOWS ];
		struct SpotLightShadow {
			float shadowIntensity;
			float shadowBias;
			float shadowNormalBias;
			float shadowRadius;
			vec2 shadowMapSize;
		};
		uniform SpotLightShadow spotLightShadows[ NUM_SPOT_LIGHT_SHADOWS ];
	#endif
	#if NUM_POINT_LIGHT_SHADOWS > 0
		uniform sampler2D pointShadowMap[ NUM_POINT_LIGHT_SHADOWS ];
		varying vec4 vPointShadowCoord[ NUM_POINT_LIGHT_SHADOWS ];
		struct PointLightShadow {
			float shadowIntensity;
			float shadowBias;
			float shadowNormalBias;
			float shadowRadius;
			vec2 shadowMapSize;
			float shadowCameraNear;
			float shadowCameraFar;
		};
		uniform PointLightShadow pointLightShadows[ NUM_POINT_LIGHT_SHADOWS ];
	#endif
	float texture2DCompare( sampler2D depths, vec2 uv, float compare ) {
		float depth = unpackRGBAToDepth( texture2D( depths, uv ) );
		#ifdef USE_REVERSED_DEPTH_BUFFER
			return step( depth, compare );
		#else
			return step( compare, depth );
		#endif
	}
	vec2 texture2DDistribution( sampler2D shadow, vec2 uv ) {
		return unpackRGBATo2Half( texture2D( shadow, uv ) );
	}
	float VSMShadow( sampler2D shadow, vec2 uv, float compare ) {
		float occlusion = 1.0;
		vec2 distribution = texture2DDistribution( shadow, uv );
		#ifdef USE_REVERSED_DEPTH_BUFFER
			float hard_shadow = step( distribution.x, compare );
		#else
			float hard_shadow = step( compare, distribution.x );
		#endif
		if ( hard_shadow != 1.0 ) {
			float distance = compare - distribution.x;
			float variance = max( 0.00000, distribution.y * distribution.y );
			float softness_probability = variance / (variance + distance * distance );			softness_probability = clamp( ( softness_probability - 0.3 ) / ( 0.95 - 0.3 ), 0.0, 1.0 );			occlusion = clamp( max( hard_shadow, softness_probability ), 0.0, 1.0 );
		}
		return occlusion;
	}
	float getShadow( sampler2D shadowMap, vec2 shadowMapSize, float shadowIntensity, float shadowBias, float shadowRadius, vec4 shadowCoord ) {
		float shadow = 1.0;
		shadowCoord.xyz /= shadowCoord.w;
		shadowCoord.z += shadowBias;
		bool inFrustum = shadowCoord.x >= 0.0 && shadowCoord.x <= 1.0 && shadowCoord.y >= 0.0 && shadowCoord.y <= 1.0;
		bool frustumTest = inFrustum && shadowCoord.z <= 1.0;
		if ( frustumTest ) {
		#if defined( SHADOWMAP_TYPE_PCF )
			vec2 texelSize = vec2( 1.0 ) / shadowMapSize;
			float dx0 = - texelSize.x * shadowRadius;
			float dy0 = - texelSize.y * shadowRadius;
			float dx1 = + texelSize.x * shadowRadius;
			float dy1 = + texelSize.y * shadowRadius;
			float dx2 = dx0 / 2.0;
			float dy2 = dy0 / 2.0;
			float dx3 = dx1 / 2.0;
			float dy3 = dy1 / 2.0;
			shadow = (
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( dx0, dy0 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( 0.0, dy0 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( dx1, dy0 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( dx2, dy2 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( 0.0, dy2 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( dx3, dy2 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( dx0, 0.0 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( dx2, 0.0 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy, shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( dx3, 0.0 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( dx1, 0.0 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( dx2, dy3 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( 0.0, dy3 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( dx3, dy3 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( dx0, dy1 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( 0.0, dy1 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, shadowCoord.xy + vec2( dx1, dy1 ), shadowCoord.z )
			) * ( 1.0 / 17.0 );
		#elif defined( SHADOWMAP_TYPE_PCF_SOFT )
			vec2 texelSize = vec2( 1.0 ) / shadowMapSize;
			float dx = texelSize.x;
			float dy = texelSize.y;
			vec2 uv = shadowCoord.xy;
			vec2 f = fract( uv * shadowMapSize + 0.5 );
			uv -= f * texelSize;
			shadow = (
				texture2DCompare( shadowMap, uv, shadowCoord.z ) +
				texture2DCompare( shadowMap, uv + vec2( dx, 0.0 ), shadowCoord.z ) +
				texture2DCompare( shadowMap, uv + vec2( 0.0, dy ), shadowCoord.z ) +
				texture2DCompare( shadowMap, uv + texelSize, shadowCoord.z ) +
				mix( texture2DCompare( shadowMap, uv + vec2( -dx, 0.0 ), shadowCoord.z ),
					 texture2DCompare( shadowMap, uv + vec2( 2.0 * dx, 0.0 ), shadowCoord.z ),
					 f.x ) +
				mix( texture2DCompare( shadowMap, uv + vec2( -dx, dy ), shadowCoord.z ),
					 texture2DCompare( shadowMap, uv + vec2( 2.0 * dx, dy ), shadowCoord.z ),
					 f.x ) +
				mix( texture2DCompare( shadowMap, uv + vec2( 0.0, -dy ), shadowCoord.z ),
					 texture2DCompare( shadowMap, uv + vec2( 0.0, 2.0 * dy ), shadowCoord.z ),
					 f.y ) +
				mix( texture2DCompare( shadowMap, uv + vec2( dx, -dy ), shadowCoord.z ),
					 texture2DCompare( shadowMap, uv + vec2( dx, 2.0 * dy ), shadowCoord.z ),
					 f.y ) +
				mix( mix( texture2DCompare( shadowMap, uv + vec2( -dx, -dy ), shadowCoord.z ),
						  texture2DCompare( shadowMap, uv + vec2( 2.0 * dx, -dy ), shadowCoord.z ),
						  f.x ),
					 mix( texture2DCompare( shadowMap, uv + vec2( -dx, 2.0 * dy ), shadowCoord.z ),
						  texture2DCompare( shadowMap, uv + vec2( 2.0 * dx, 2.0 * dy ), shadowCoord.z ),
						  f.x ),
					 f.y )
			) * ( 1.0 / 9.0 );
		#elif defined( SHADOWMAP_TYPE_VSM )
			shadow = VSMShadow( shadowMap, shadowCoord.xy, shadowCoord.z );
		#else
			shadow = texture2DCompare( shadowMap, shadowCoord.xy, shadowCoord.z );
		#endif
		}
		return mix( 1.0, shadow, shadowIntensity );
	}
	vec2 cubeToUV( vec3 v, float texelSizeY ) {
		vec3 absV = abs( v );
		float scaleToCube = 1.0 / max( absV.x, max( absV.y, absV.z ) );
		absV *= scaleToCube;
		v *= scaleToCube * ( 1.0 - 2.0 * texelSizeY );
		vec2 planar = v.xy;
		float almostATexel = 1.5 * texelSizeY;
		float almostOne = 1.0 - almostATexel;
		if ( absV.z >= almostOne ) {
			if ( v.z > 0.0 )
				planar.x = 4.0 - v.x;
		} else if ( absV.x >= almostOne ) {
			float signX = sign( v.x );
			planar.x = v.z * signX + 2.0 * signX;
		} else if ( absV.y >= almostOne ) {
			float signY = sign( v.y );
			planar.x = v.x + 2.0 * signY + 2.0;
			planar.y = v.z * signY - 2.0;
		}
		return vec2( 0.125, 0.25 ) * planar + vec2( 0.375, 0.75 );
	}
	float getPointShadow( sampler2D shadowMap, vec2 shadowMapSize, float shadowIntensity, float shadowBias, float shadowRadius, vec4 shadowCoord, float shadowCameraNear, float shadowCameraFar ) {
		float shadow = 1.0;
		vec3 lightToPosition = shadowCoord.xyz;
		
		float lightToPositionLength = length( lightToPosition );
		if ( lightToPositionLength - shadowCameraFar <= 0.0 && lightToPositionLength - shadowCameraNear >= 0.0 ) {
			float dp = ( lightToPositionLength - shadowCameraNear ) / ( shadowCameraFar - shadowCameraNear );			dp += shadowBias;
			vec3 bd3D = normalize( lightToPosition );
			vec2 texelSize = vec2( 1.0 ) / ( shadowMapSize * vec2( 4.0, 2.0 ) );
			#if defined( SHADOWMAP_TYPE_PCF ) || defined( SHADOWMAP_TYPE_PCF_SOFT ) || defined( SHADOWMAP_TYPE_VSM )
				vec2 offset = vec2( - 1, 1 ) * shadowRadius * texelSize.y;
				shadow = (
					texture2DCompare( shadowMap, cubeToUV( bd3D + offset.xyy, texelSize.y ), dp ) +
					texture2DCompare( shadowMap, cubeToUV( bd3D + offset.yyy, texelSize.y ), dp ) +
					texture2DCompare( shadowMap, cubeToUV( bd3D + offset.xyx, texelSize.y ), dp ) +
					texture2DCompare( shadowMap, cubeToUV( bd3D + offset.yyx, texelSize.y ), dp ) +
					texture2DCompare( shadowMap, cubeToUV( bd3D, texelSize.y ), dp ) +
					texture2DCompare( shadowMap, cubeToUV( bd3D + offset.xxy, texelSize.y ), dp ) +
					texture2DCompare( shadowMap, cubeToUV( bd3D + offset.yxy, texelSize.y ), dp ) +
					texture2DCompare( shadowMap, cubeToUV( bd3D + offset.xxx, texelSize.y ), dp ) +
					texture2DCompare( shadowMap, cubeToUV( bd3D + offset.yxx, texelSize.y ), dp )
				) * ( 1.0 / 9.0 );
			#else
				shadow = texture2DCompare( shadowMap, cubeToUV( bd3D, texelSize.y ), dp );
			#endif
		}
		return mix( 1.0, shadow, shadowIntensity );
	}
#endif`,Of=`#if NUM_SPOT_LIGHT_COORDS > 0
	uniform mat4 spotLightMatrix[ NUM_SPOT_LIGHT_COORDS ];
	varying vec4 vSpotLightCoord[ NUM_SPOT_LIGHT_COORDS ];
#endif
#ifdef USE_SHADOWMAP
	#if NUM_DIR_LIGHT_SHADOWS > 0
		uniform mat4 directionalShadowMatrix[ NUM_DIR_LIGHT_SHADOWS ];
		varying vec4 vDirectionalShadowCoord[ NUM_DIR_LIGHT_SHADOWS ];
		struct DirectionalLightShadow {
			float shadowIntensity;
			float shadowBias;
			float shadowNormalBias;
			float shadowRadius;
			vec2 shadowMapSize;
		};
		uniform DirectionalLightShadow directionalLightShadows[ NUM_DIR_LIGHT_SHADOWS ];
	#endif
	#if NUM_SPOT_LIGHT_SHADOWS > 0
		struct SpotLightShadow {
			float shadowIntensity;
			float shadowBias;
			float shadowNormalBias;
			float shadowRadius;
			vec2 shadowMapSize;
		};
		uniform SpotLightShadow spotLightShadows[ NUM_SPOT_LIGHT_SHADOWS ];
	#endif
	#if NUM_POINT_LIGHT_SHADOWS > 0
		uniform mat4 pointShadowMatrix[ NUM_POINT_LIGHT_SHADOWS ];
		varying vec4 vPointShadowCoord[ NUM_POINT_LIGHT_SHADOWS ];
		struct PointLightShadow {
			float shadowIntensity;
			float shadowBias;
			float shadowNormalBias;
			float shadowRadius;
			vec2 shadowMapSize;
			float shadowCameraNear;
			float shadowCameraFar;
		};
		uniform PointLightShadow pointLightShadows[ NUM_POINT_LIGHT_SHADOWS ];
	#endif
#endif`,Bf=`#if ( defined( USE_SHADOWMAP ) && ( NUM_DIR_LIGHT_SHADOWS > 0 || NUM_POINT_LIGHT_SHADOWS > 0 ) ) || ( NUM_SPOT_LIGHT_COORDS > 0 )
	vec3 shadowWorldNormal = inverseTransformDirection( transformedNormal, viewMatrix );
	vec4 shadowWorldPosition;
#endif
#if defined( USE_SHADOWMAP )
	#if NUM_DIR_LIGHT_SHADOWS > 0
		#pragma unroll_loop_start
		for ( int i = 0; i < NUM_DIR_LIGHT_SHADOWS; i ++ ) {
			shadowWorldPosition = worldPosition + vec4( shadowWorldNormal * directionalLightShadows[ i ].shadowNormalBias, 0 );
			vDirectionalShadowCoord[ i ] = directionalShadowMatrix[ i ] * shadowWorldPosition;
		}
		#pragma unroll_loop_end
	#endif
	#if NUM_POINT_LIGHT_SHADOWS > 0
		#pragma unroll_loop_start
		for ( int i = 0; i < NUM_POINT_LIGHT_SHADOWS; i ++ ) {
			shadowWorldPosition = worldPosition + vec4( shadowWorldNormal * pointLightShadows[ i ].shadowNormalBias, 0 );
			vPointShadowCoord[ i ] = pointShadowMatrix[ i ] * shadowWorldPosition;
		}
		#pragma unroll_loop_end
	#endif
#endif
#if NUM_SPOT_LIGHT_COORDS > 0
	#pragma unroll_loop_start
	for ( int i = 0; i < NUM_SPOT_LIGHT_COORDS; i ++ ) {
		shadowWorldPosition = worldPosition;
		#if ( defined( USE_SHADOWMAP ) && UNROLLED_LOOP_INDEX < NUM_SPOT_LIGHT_SHADOWS )
			shadowWorldPosition.xyz += shadowWorldNormal * spotLightShadows[ i ].shadowNormalBias;
		#endif
		vSpotLightCoord[ i ] = spotLightMatrix[ i ] * shadowWorldPosition;
	}
	#pragma unroll_loop_end
#endif`,zf=`float getShadowMask() {
	float shadow = 1.0;
	#ifdef USE_SHADOWMAP
	#if NUM_DIR_LIGHT_SHADOWS > 0
	DirectionalLightShadow directionalLight;
	#pragma unroll_loop_start
	for ( int i = 0; i < NUM_DIR_LIGHT_SHADOWS; i ++ ) {
		directionalLight = directionalLightShadows[ i ];
		shadow *= receiveShadow ? getShadow( directionalShadowMap[ i ], directionalLight.shadowMapSize, directionalLight.shadowIntensity, directionalLight.shadowBias, directionalLight.shadowRadius, vDirectionalShadowCoord[ i ] ) : 1.0;
	}
	#pragma unroll_loop_end
	#endif
	#if NUM_SPOT_LIGHT_SHADOWS > 0
	SpotLightShadow spotLight;
	#pragma unroll_loop_start
	for ( int i = 0; i < NUM_SPOT_LIGHT_SHADOWS; i ++ ) {
		spotLight = spotLightShadows[ i ];
		shadow *= receiveShadow ? getShadow( spotShadowMap[ i ], spotLight.shadowMapSize, spotLight.shadowIntensity, spotLight.shadowBias, spotLight.shadowRadius, vSpotLightCoord[ i ] ) : 1.0;
	}
	#pragma unroll_loop_end
	#endif
	#if NUM_POINT_LIGHT_SHADOWS > 0
	PointLightShadow pointLight;
	#pragma unroll_loop_start
	for ( int i = 0; i < NUM_POINT_LIGHT_SHADOWS; i ++ ) {
		pointLight = pointLightShadows[ i ];
		shadow *= receiveShadow ? getPointShadow( pointShadowMap[ i ], pointLight.shadowMapSize, pointLight.shadowIntensity, pointLight.shadowBias, pointLight.shadowRadius, vPointShadowCoord[ i ], pointLight.shadowCameraNear, pointLight.shadowCameraFar ) : 1.0;
	}
	#pragma unroll_loop_end
	#endif
	#endif
	return shadow;
}`,kf=`#ifdef USE_SKINNING
	mat4 boneMatX = getBoneMatrix( skinIndex.x );
	mat4 boneMatY = getBoneMatrix( skinIndex.y );
	mat4 boneMatZ = getBoneMatrix( skinIndex.z );
	mat4 boneMatW = getBoneMatrix( skinIndex.w );
#endif`,Vf=`#ifdef USE_SKINNING
	uniform mat4 bindMatrix;
	uniform mat4 bindMatrixInverse;
	uniform highp sampler2D boneTexture;
	mat4 getBoneMatrix( const in float i ) {
		int size = textureSize( boneTexture, 0 ).x;
		int j = int( i ) * 4;
		int x = j % size;
		int y = j / size;
		vec4 v1 = texelFetch( boneTexture, ivec2( x, y ), 0 );
		vec4 v2 = texelFetch( boneTexture, ivec2( x + 1, y ), 0 );
		vec4 v3 = texelFetch( boneTexture, ivec2( x + 2, y ), 0 );
		vec4 v4 = texelFetch( boneTexture, ivec2( x + 3, y ), 0 );
		return mat4( v1, v2, v3, v4 );
	}
#endif`,Hf=`#ifdef USE_SKINNING
	vec4 skinVertex = bindMatrix * vec4( transformed, 1.0 );
	vec4 skinned = vec4( 0.0 );
	skinned += boneMatX * skinVertex * skinWeight.x;
	skinned += boneMatY * skinVertex * skinWeight.y;
	skinned += boneMatZ * skinVertex * skinWeight.z;
	skinned += boneMatW * skinVertex * skinWeight.w;
	transformed = ( bindMatrixInverse * skinned ).xyz;
#endif`,Gf=`#ifdef USE_SKINNING
	mat4 skinMatrix = mat4( 0.0 );
	skinMatrix += skinWeight.x * boneMatX;
	skinMatrix += skinWeight.y * boneMatY;
	skinMatrix += skinWeight.z * boneMatZ;
	skinMatrix += skinWeight.w * boneMatW;
	skinMatrix = bindMatrixInverse * skinMatrix * bindMatrix;
	objectNormal = vec4( skinMatrix * vec4( objectNormal, 0.0 ) ).xyz;
	#ifdef USE_TANGENT
		objectTangent = vec4( skinMatrix * vec4( objectTangent, 0.0 ) ).xyz;
	#endif
#endif`,Wf=`float specularStrength;
#ifdef USE_SPECULARMAP
	vec4 texelSpecular = texture2D( specularMap, vSpecularMapUv );
	specularStrength = texelSpecular.r;
#else
	specularStrength = 1.0;
#endif`,Xf=`#ifdef USE_SPECULARMAP
	uniform sampler2D specularMap;
#endif`,qf=`#if defined( TONE_MAPPING )
	gl_FragColor.rgb = toneMapping( gl_FragColor.rgb );
#endif`,Yf=`#ifndef saturate
#define saturate( a ) clamp( a, 0.0, 1.0 )
#endif
uniform float toneMappingExposure;
vec3 LinearToneMapping( vec3 color ) {
	return saturate( toneMappingExposure * color );
}
vec3 ReinhardToneMapping( vec3 color ) {
	color *= toneMappingExposure;
	return saturate( color / ( vec3( 1.0 ) + color ) );
}
vec3 CineonToneMapping( vec3 color ) {
	color *= toneMappingExposure;
	color = max( vec3( 0.0 ), color - 0.004 );
	return pow( ( color * ( 6.2 * color + 0.5 ) ) / ( color * ( 6.2 * color + 1.7 ) + 0.06 ), vec3( 2.2 ) );
}
vec3 RRTAndODTFit( vec3 v ) {
	vec3 a = v * ( v + 0.0245786 ) - 0.000090537;
	vec3 b = v * ( 0.983729 * v + 0.4329510 ) + 0.238081;
	return a / b;
}
vec3 ACESFilmicToneMapping( vec3 color ) {
	const mat3 ACESInputMat = mat3(
		vec3( 0.59719, 0.07600, 0.02840 ),		vec3( 0.35458, 0.90834, 0.13383 ),
		vec3( 0.04823, 0.01566, 0.83777 )
	);
	const mat3 ACESOutputMat = mat3(
		vec3(  1.60475, -0.10208, -0.00327 ),		vec3( -0.53108,  1.10813, -0.07276 ),
		vec3( -0.07367, -0.00605,  1.07602 )
	);
	color *= toneMappingExposure / 0.6;
	color = ACESInputMat * color;
	color = RRTAndODTFit( color );
	color = ACESOutputMat * color;
	return saturate( color );
}
const mat3 LINEAR_REC2020_TO_LINEAR_SRGB = mat3(
	vec3( 1.6605, - 0.1246, - 0.0182 ),
	vec3( - 0.5876, 1.1329, - 0.1006 ),
	vec3( - 0.0728, - 0.0083, 1.1187 )
);
const mat3 LINEAR_SRGB_TO_LINEAR_REC2020 = mat3(
	vec3( 0.6274, 0.0691, 0.0164 ),
	vec3( 0.3293, 0.9195, 0.0880 ),
	vec3( 0.0433, 0.0113, 0.8956 )
);
vec3 agxDefaultContrastApprox( vec3 x ) {
	vec3 x2 = x * x;
	vec3 x4 = x2 * x2;
	return + 15.5 * x4 * x2
		- 40.14 * x4 * x
		+ 31.96 * x4
		- 6.868 * x2 * x
		+ 0.4298 * x2
		+ 0.1191 * x
		- 0.00232;
}
vec3 AgXToneMapping( vec3 color ) {
	const mat3 AgXInsetMatrix = mat3(
		vec3( 0.856627153315983, 0.137318972929847, 0.11189821299995 ),
		vec3( 0.0951212405381588, 0.761241990602591, 0.0767994186031903 ),
		vec3( 0.0482516061458583, 0.101439036467562, 0.811302368396859 )
	);
	const mat3 AgXOutsetMatrix = mat3(
		vec3( 1.1271005818144368, - 0.1413297634984383, - 0.14132976349843826 ),
		vec3( - 0.11060664309660323, 1.157823702216272, - 0.11060664309660294 ),
		vec3( - 0.016493938717834573, - 0.016493938717834257, 1.2519364065950405 )
	);
	const float AgxMinEv = - 12.47393;	const float AgxMaxEv = 4.026069;
	color *= toneMappingExposure;
	color = LINEAR_SRGB_TO_LINEAR_REC2020 * color;
	color = AgXInsetMatrix * color;
	color = max( color, 1e-10 );	color = log2( color );
	color = ( color - AgxMinEv ) / ( AgxMaxEv - AgxMinEv );
	color = clamp( color, 0.0, 1.0 );
	color = agxDefaultContrastApprox( color );
	color = AgXOutsetMatrix * color;
	color = pow( max( vec3( 0.0 ), color ), vec3( 2.2 ) );
	color = LINEAR_REC2020_TO_LINEAR_SRGB * color;
	color = clamp( color, 0.0, 1.0 );
	return color;
}
vec3 NeutralToneMapping( vec3 color ) {
	const float StartCompression = 0.8 - 0.04;
	const float Desaturation = 0.15;
	color *= toneMappingExposure;
	float x = min( color.r, min( color.g, color.b ) );
	float offset = x < 0.08 ? x - 6.25 * x * x : 0.04;
	color -= offset;
	float peak = max( color.r, max( color.g, color.b ) );
	if ( peak < StartCompression ) return color;
	float d = 1. - StartCompression;
	float newPeak = 1. - d * d / ( peak + d - StartCompression );
	color *= newPeak / peak;
	float g = 1. - 1. / ( Desaturation * ( peak - newPeak ) + 1. );
	return mix( color, vec3( newPeak ), g );
}
vec3 CustomToneMapping( vec3 color ) { return color; }`,Zf=`#ifdef USE_TRANSMISSION
	material.transmission = transmission;
	material.transmissionAlpha = 1.0;
	material.thickness = thickness;
	material.attenuationDistance = attenuationDistance;
	material.attenuationColor = attenuationColor;
	#ifdef USE_TRANSMISSIONMAP
		material.transmission *= texture2D( transmissionMap, vTransmissionMapUv ).r;
	#endif
	#ifdef USE_THICKNESSMAP
		material.thickness *= texture2D( thicknessMap, vThicknessMapUv ).g;
	#endif
	vec3 pos = vWorldPosition;
	vec3 v = normalize( cameraPosition - pos );
	vec3 n = inverseTransformDirection( normal, viewMatrix );
	vec4 transmitted = getIBLVolumeRefraction(
		n, v, material.roughness, material.diffuseColor, material.specularColor, material.specularF90,
		pos, modelMatrix, viewMatrix, projectionMatrix, material.dispersion, material.ior, material.thickness,
		material.attenuationColor, material.attenuationDistance );
	material.transmissionAlpha = mix( material.transmissionAlpha, transmitted.a, material.transmission );
	totalDiffuse = mix( totalDiffuse, transmitted.rgb, material.transmission );
#endif`,Jf=`#ifdef USE_TRANSMISSION
	uniform float transmission;
	uniform float thickness;
	uniform float attenuationDistance;
	uniform vec3 attenuationColor;
	#ifdef USE_TRANSMISSIONMAP
		uniform sampler2D transmissionMap;
	#endif
	#ifdef USE_THICKNESSMAP
		uniform sampler2D thicknessMap;
	#endif
	uniform vec2 transmissionSamplerSize;
	uniform sampler2D transmissionSamplerMap;
	uniform mat4 modelMatrix;
	uniform mat4 projectionMatrix;
	varying vec3 vWorldPosition;
	float w0( float a ) {
		return ( 1.0 / 6.0 ) * ( a * ( a * ( - a + 3.0 ) - 3.0 ) + 1.0 );
	}
	float w1( float a ) {
		return ( 1.0 / 6.0 ) * ( a *  a * ( 3.0 * a - 6.0 ) + 4.0 );
	}
	float w2( float a ){
		return ( 1.0 / 6.0 ) * ( a * ( a * ( - 3.0 * a + 3.0 ) + 3.0 ) + 1.0 );
	}
	float w3( float a ) {
		return ( 1.0 / 6.0 ) * ( a * a * a );
	}
	float g0( float a ) {
		return w0( a ) + w1( a );
	}
	float g1( float a ) {
		return w2( a ) + w3( a );
	}
	float h0( float a ) {
		return - 1.0 + w1( a ) / ( w0( a ) + w1( a ) );
	}
	float h1( float a ) {
		return 1.0 + w3( a ) / ( w2( a ) + w3( a ) );
	}
	vec4 bicubic( sampler2D tex, vec2 uv, vec4 texelSize, float lod ) {
		uv = uv * texelSize.zw + 0.5;
		vec2 iuv = floor( uv );
		vec2 fuv = fract( uv );
		float g0x = g0( fuv.x );
		float g1x = g1( fuv.x );
		float h0x = h0( fuv.x );
		float h1x = h1( fuv.x );
		float h0y = h0( fuv.y );
		float h1y = h1( fuv.y );
		vec2 p0 = ( vec2( iuv.x + h0x, iuv.y + h0y ) - 0.5 ) * texelSize.xy;
		vec2 p1 = ( vec2( iuv.x + h1x, iuv.y + h0y ) - 0.5 ) * texelSize.xy;
		vec2 p2 = ( vec2( iuv.x + h0x, iuv.y + h1y ) - 0.5 ) * texelSize.xy;
		vec2 p3 = ( vec2( iuv.x + h1x, iuv.y + h1y ) - 0.5 ) * texelSize.xy;
		return g0( fuv.y ) * ( g0x * textureLod( tex, p0, lod ) + g1x * textureLod( tex, p1, lod ) ) +
			g1( fuv.y ) * ( g0x * textureLod( tex, p2, lod ) + g1x * textureLod( tex, p3, lod ) );
	}
	vec4 textureBicubic( sampler2D sampler, vec2 uv, float lod ) {
		vec2 fLodSize = vec2( textureSize( sampler, int( lod ) ) );
		vec2 cLodSize = vec2( textureSize( sampler, int( lod + 1.0 ) ) );
		vec2 fLodSizeInv = 1.0 / fLodSize;
		vec2 cLodSizeInv = 1.0 / cLodSize;
		vec4 fSample = bicubic( sampler, uv, vec4( fLodSizeInv, fLodSize ), floor( lod ) );
		vec4 cSample = bicubic( sampler, uv, vec4( cLodSizeInv, cLodSize ), ceil( lod ) );
		return mix( fSample, cSample, fract( lod ) );
	}
	vec3 getVolumeTransmissionRay( const in vec3 n, const in vec3 v, const in float thickness, const in float ior, const in mat4 modelMatrix ) {
		vec3 refractionVector = refract( - v, normalize( n ), 1.0 / ior );
		vec3 modelScale;
		modelScale.x = length( vec3( modelMatrix[ 0 ].xyz ) );
		modelScale.y = length( vec3( modelMatrix[ 1 ].xyz ) );
		modelScale.z = length( vec3( modelMatrix[ 2 ].xyz ) );
		return normalize( refractionVector ) * thickness * modelScale;
	}
	float applyIorToRoughness( const in float roughness, const in float ior ) {
		return roughness * clamp( ior * 2.0 - 2.0, 0.0, 1.0 );
	}
	vec4 getTransmissionSample( const in vec2 fragCoord, const in float roughness, const in float ior ) {
		float lod = log2( transmissionSamplerSize.x ) * applyIorToRoughness( roughness, ior );
		return textureBicubic( transmissionSamplerMap, fragCoord.xy, lod );
	}
	vec3 volumeAttenuation( const in float transmissionDistance, const in vec3 attenuationColor, const in float attenuationDistance ) {
		if ( isinf( attenuationDistance ) ) {
			return vec3( 1.0 );
		} else {
			vec3 attenuationCoefficient = -log( attenuationColor ) / attenuationDistance;
			vec3 transmittance = exp( - attenuationCoefficient * transmissionDistance );			return transmittance;
		}
	}
	vec4 getIBLVolumeRefraction( const in vec3 n, const in vec3 v, const in float roughness, const in vec3 diffuseColor,
		const in vec3 specularColor, const in float specularF90, const in vec3 position, const in mat4 modelMatrix,
		const in mat4 viewMatrix, const in mat4 projMatrix, const in float dispersion, const in float ior, const in float thickness,
		const in vec3 attenuationColor, const in float attenuationDistance ) {
		vec4 transmittedLight;
		vec3 transmittance;
		#ifdef USE_DISPERSION
			float halfSpread = ( ior - 1.0 ) * 0.025 * dispersion;
			vec3 iors = vec3( ior - halfSpread, ior, ior + halfSpread );
			for ( int i = 0; i < 3; i ++ ) {
				vec3 transmissionRay = getVolumeTransmissionRay( n, v, thickness, iors[ i ], modelMatrix );
				vec3 refractedRayExit = position + transmissionRay;
				vec4 ndcPos = projMatrix * viewMatrix * vec4( refractedRayExit, 1.0 );
				vec2 refractionCoords = ndcPos.xy / ndcPos.w;
				refractionCoords += 1.0;
				refractionCoords /= 2.0;
				vec4 transmissionSample = getTransmissionSample( refractionCoords, roughness, iors[ i ] );
				transmittedLight[ i ] = transmissionSample[ i ];
				transmittedLight.a += transmissionSample.a;
				transmittance[ i ] = diffuseColor[ i ] * volumeAttenuation( length( transmissionRay ), attenuationColor, attenuationDistance )[ i ];
			}
			transmittedLight.a /= 3.0;
		#else
			vec3 transmissionRay = getVolumeTransmissionRay( n, v, thickness, ior, modelMatrix );
			vec3 refractedRayExit = position + transmissionRay;
			vec4 ndcPos = projMatrix * viewMatrix * vec4( refractedRayExit, 1.0 );
			vec2 refractionCoords = ndcPos.xy / ndcPos.w;
			refractionCoords += 1.0;
			refractionCoords /= 2.0;
			transmittedLight = getTransmissionSample( refractionCoords, roughness, ior );
			transmittance = diffuseColor * volumeAttenuation( length( transmissionRay ), attenuationColor, attenuationDistance );
		#endif
		vec3 attenuatedColor = transmittance * transmittedLight.rgb;
		vec3 F = EnvironmentBRDF( n, v, specularColor, specularF90, roughness );
		float transmittanceFactor = ( transmittance.r + transmittance.g + transmittance.b ) / 3.0;
		return vec4( ( 1.0 - F ) * attenuatedColor, 1.0 - ( 1.0 - transmittedLight.a ) * transmittanceFactor );
	}
#endif`,$f=`#if defined( USE_UV ) || defined( USE_ANISOTROPY )
	varying vec2 vUv;
#endif
#ifdef USE_MAP
	varying vec2 vMapUv;
#endif
#ifdef USE_ALPHAMAP
	varying vec2 vAlphaMapUv;
#endif
#ifdef USE_LIGHTMAP
	varying vec2 vLightMapUv;
#endif
#ifdef USE_AOMAP
	varying vec2 vAoMapUv;
#endif
#ifdef USE_BUMPMAP
	varying vec2 vBumpMapUv;
#endif
#ifdef USE_NORMALMAP
	varying vec2 vNormalMapUv;
#endif
#ifdef USE_EMISSIVEMAP
	varying vec2 vEmissiveMapUv;
#endif
#ifdef USE_METALNESSMAP
	varying vec2 vMetalnessMapUv;
#endif
#ifdef USE_ROUGHNESSMAP
	varying vec2 vRoughnessMapUv;
#endif
#ifdef USE_ANISOTROPYMAP
	varying vec2 vAnisotropyMapUv;
#endif
#ifdef USE_CLEARCOATMAP
	varying vec2 vClearcoatMapUv;
#endif
#ifdef USE_CLEARCOAT_NORMALMAP
	varying vec2 vClearcoatNormalMapUv;
#endif
#ifdef USE_CLEARCOAT_ROUGHNESSMAP
	varying vec2 vClearcoatRoughnessMapUv;
#endif
#ifdef USE_IRIDESCENCEMAP
	varying vec2 vIridescenceMapUv;
#endif
#ifdef USE_IRIDESCENCE_THICKNESSMAP
	varying vec2 vIridescenceThicknessMapUv;
#endif
#ifdef USE_SHEEN_COLORMAP
	varying vec2 vSheenColorMapUv;
#endif
#ifdef USE_SHEEN_ROUGHNESSMAP
	varying vec2 vSheenRoughnessMapUv;
#endif
#ifdef USE_SPECULARMAP
	varying vec2 vSpecularMapUv;
#endif
#ifdef USE_SPECULAR_COLORMAP
	varying vec2 vSpecularColorMapUv;
#endif
#ifdef USE_SPECULAR_INTENSITYMAP
	varying vec2 vSpecularIntensityMapUv;
#endif
#ifdef USE_TRANSMISSIONMAP
	uniform mat3 transmissionMapTransform;
	varying vec2 vTransmissionMapUv;
#endif
#ifdef USE_THICKNESSMAP
	uniform mat3 thicknessMapTransform;
	varying vec2 vThicknessMapUv;
#endif`,Kf=`#if defined( USE_UV ) || defined( USE_ANISOTROPY )
	varying vec2 vUv;
#endif
#ifdef USE_MAP
	uniform mat3 mapTransform;
	varying vec2 vMapUv;
#endif
#ifdef USE_ALPHAMAP
	uniform mat3 alphaMapTransform;
	varying vec2 vAlphaMapUv;
#endif
#ifdef USE_LIGHTMAP
	uniform mat3 lightMapTransform;
	varying vec2 vLightMapUv;
#endif
#ifdef USE_AOMAP
	uniform mat3 aoMapTransform;
	varying vec2 vAoMapUv;
#endif
#ifdef USE_BUMPMAP
	uniform mat3 bumpMapTransform;
	varying vec2 vBumpMapUv;
#endif
#ifdef USE_NORMALMAP
	uniform mat3 normalMapTransform;
	varying vec2 vNormalMapUv;
#endif
#ifdef USE_DISPLACEMENTMAP
	uniform mat3 displacementMapTransform;
	varying vec2 vDisplacementMapUv;
#endif
#ifdef USE_EMISSIVEMAP
	uniform mat3 emissiveMapTransform;
	varying vec2 vEmissiveMapUv;
#endif
#ifdef USE_METALNESSMAP
	uniform mat3 metalnessMapTransform;
	varying vec2 vMetalnessMapUv;
#endif
#ifdef USE_ROUGHNESSMAP
	uniform mat3 roughnessMapTransform;
	varying vec2 vRoughnessMapUv;
#endif
#ifdef USE_ANISOTROPYMAP
	uniform mat3 anisotropyMapTransform;
	varying vec2 vAnisotropyMapUv;
#endif
#ifdef USE_CLEARCOATMAP
	uniform mat3 clearcoatMapTransform;
	varying vec2 vClearcoatMapUv;
#endif
#ifdef USE_CLEARCOAT_NORMALMAP
	uniform mat3 clearcoatNormalMapTransform;
	varying vec2 vClearcoatNormalMapUv;
#endif
#ifdef USE_CLEARCOAT_ROUGHNESSMAP
	uniform mat3 clearcoatRoughnessMapTransform;
	varying vec2 vClearcoatRoughnessMapUv;
#endif
#ifdef USE_SHEEN_COLORMAP
	uniform mat3 sheenColorMapTransform;
	varying vec2 vSheenColorMapUv;
#endif
#ifdef USE_SHEEN_ROUGHNESSMAP
	uniform mat3 sheenRoughnessMapTransform;
	varying vec2 vSheenRoughnessMapUv;
#endif
#ifdef USE_IRIDESCENCEMAP
	uniform mat3 iridescenceMapTransform;
	varying vec2 vIridescenceMapUv;
#endif
#ifdef USE_IRIDESCENCE_THICKNESSMAP
	uniform mat3 iridescenceThicknessMapTransform;
	varying vec2 vIridescenceThicknessMapUv;
#endif
#ifdef USE_SPECULARMAP
	uniform mat3 specularMapTransform;
	varying vec2 vSpecularMapUv;
#endif
#ifdef USE_SPECULAR_COLORMAP
	uniform mat3 specularColorMapTransform;
	varying vec2 vSpecularColorMapUv;
#endif
#ifdef USE_SPECULAR_INTENSITYMAP
	uniform mat3 specularIntensityMapTransform;
	varying vec2 vSpecularIntensityMapUv;
#endif
#ifdef USE_TRANSMISSIONMAP
	uniform mat3 transmissionMapTransform;
	varying vec2 vTransmissionMapUv;
#endif
#ifdef USE_THICKNESSMAP
	uniform mat3 thicknessMapTransform;
	varying vec2 vThicknessMapUv;
#endif`,Qf=`#if defined( USE_UV ) || defined( USE_ANISOTROPY )
	vUv = vec3( uv, 1 ).xy;
#endif
#ifdef USE_MAP
	vMapUv = ( mapTransform * vec3( MAP_UV, 1 ) ).xy;
#endif
#ifdef USE_ALPHAMAP
	vAlphaMapUv = ( alphaMapTransform * vec3( ALPHAMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_LIGHTMAP
	vLightMapUv = ( lightMapTransform * vec3( LIGHTMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_AOMAP
	vAoMapUv = ( aoMapTransform * vec3( AOMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_BUMPMAP
	vBumpMapUv = ( bumpMapTransform * vec3( BUMPMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_NORMALMAP
	vNormalMapUv = ( normalMapTransform * vec3( NORMALMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_DISPLACEMENTMAP
	vDisplacementMapUv = ( displacementMapTransform * vec3( DISPLACEMENTMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_EMISSIVEMAP
	vEmissiveMapUv = ( emissiveMapTransform * vec3( EMISSIVEMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_METALNESSMAP
	vMetalnessMapUv = ( metalnessMapTransform * vec3( METALNESSMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_ROUGHNESSMAP
	vRoughnessMapUv = ( roughnessMapTransform * vec3( ROUGHNESSMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_ANISOTROPYMAP
	vAnisotropyMapUv = ( anisotropyMapTransform * vec3( ANISOTROPYMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_CLEARCOATMAP
	vClearcoatMapUv = ( clearcoatMapTransform * vec3( CLEARCOATMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_CLEARCOAT_NORMALMAP
	vClearcoatNormalMapUv = ( clearcoatNormalMapTransform * vec3( CLEARCOAT_NORMALMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_CLEARCOAT_ROUGHNESSMAP
	vClearcoatRoughnessMapUv = ( clearcoatRoughnessMapTransform * vec3( CLEARCOAT_ROUGHNESSMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_IRIDESCENCEMAP
	vIridescenceMapUv = ( iridescenceMapTransform * vec3( IRIDESCENCEMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_IRIDESCENCE_THICKNESSMAP
	vIridescenceThicknessMapUv = ( iridescenceThicknessMapTransform * vec3( IRIDESCENCE_THICKNESSMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_SHEEN_COLORMAP
	vSheenColorMapUv = ( sheenColorMapTransform * vec3( SHEEN_COLORMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_SHEEN_ROUGHNESSMAP
	vSheenRoughnessMapUv = ( sheenRoughnessMapTransform * vec3( SHEEN_ROUGHNESSMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_SPECULARMAP
	vSpecularMapUv = ( specularMapTransform * vec3( SPECULARMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_SPECULAR_COLORMAP
	vSpecularColorMapUv = ( specularColorMapTransform * vec3( SPECULAR_COLORMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_SPECULAR_INTENSITYMAP
	vSpecularIntensityMapUv = ( specularIntensityMapTransform * vec3( SPECULAR_INTENSITYMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_TRANSMISSIONMAP
	vTransmissionMapUv = ( transmissionMapTransform * vec3( TRANSMISSIONMAP_UV, 1 ) ).xy;
#endif
#ifdef USE_THICKNESSMAP
	vThicknessMapUv = ( thicknessMapTransform * vec3( THICKNESSMAP_UV, 1 ) ).xy;
#endif`,jf=`#if defined( USE_ENVMAP ) || defined( DISTANCE ) || defined ( USE_SHADOWMAP ) || defined ( USE_TRANSMISSION ) || NUM_SPOT_LIGHT_COORDS > 0
	vec4 worldPosition = vec4( transformed, 1.0 );
	#ifdef USE_BATCHING
		worldPosition = batchingMatrix * worldPosition;
	#endif
	#ifdef USE_INSTANCING
		worldPosition = instanceMatrix * worldPosition;
	#endif
	worldPosition = modelMatrix * worldPosition;
#endif`,tp=`varying vec2 vUv;
uniform mat3 uvTransform;
void main() {
	vUv = ( uvTransform * vec3( uv, 1 ) ).xy;
	gl_Position = vec4( position.xy, 1.0, 1.0 );
}`,ep=`uniform sampler2D t2D;
uniform float backgroundIntensity;
varying vec2 vUv;
void main() {
	vec4 texColor = texture2D( t2D, vUv );
	#ifdef DECODE_VIDEO_TEXTURE
		texColor = vec4( mix( pow( texColor.rgb * 0.9478672986 + vec3( 0.0521327014 ), vec3( 2.4 ) ), texColor.rgb * 0.0773993808, vec3( lessThanEqual( texColor.rgb, vec3( 0.04045 ) ) ) ), texColor.w );
	#endif
	texColor.rgb *= backgroundIntensity;
	gl_FragColor = texColor;
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
}`,np=`varying vec3 vWorldDirection;
#include <common>
void main() {
	vWorldDirection = transformDirection( position, modelMatrix );
	#include <begin_vertex>
	#include <project_vertex>
	gl_Position.z = gl_Position.w;
}`,ip=`#ifdef ENVMAP_TYPE_CUBE
	uniform samplerCube envMap;
#elif defined( ENVMAP_TYPE_CUBE_UV )
	uniform sampler2D envMap;
#endif
uniform float flipEnvMap;
uniform float backgroundBlurriness;
uniform float backgroundIntensity;
uniform mat3 backgroundRotation;
varying vec3 vWorldDirection;
#include <cube_uv_reflection_fragment>
void main() {
	#ifdef ENVMAP_TYPE_CUBE
		vec4 texColor = textureCube( envMap, backgroundRotation * vec3( flipEnvMap * vWorldDirection.x, vWorldDirection.yz ) );
	#elif defined( ENVMAP_TYPE_CUBE_UV )
		vec4 texColor = textureCubeUV( envMap, backgroundRotation * vWorldDirection, backgroundBlurriness );
	#else
		vec4 texColor = vec4( 0.0, 0.0, 0.0, 1.0 );
	#endif
	texColor.rgb *= backgroundIntensity;
	gl_FragColor = texColor;
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
}`,sp=`varying vec3 vWorldDirection;
#include <common>
void main() {
	vWorldDirection = transformDirection( position, modelMatrix );
	#include <begin_vertex>
	#include <project_vertex>
	gl_Position.z = gl_Position.w;
}`,rp=`uniform samplerCube tCube;
uniform float tFlip;
uniform float opacity;
varying vec3 vWorldDirection;
void main() {
	vec4 texColor = textureCube( tCube, vec3( tFlip * vWorldDirection.x, vWorldDirection.yz ) );
	gl_FragColor = texColor;
	gl_FragColor.a *= opacity;
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
}`,op=`#include <common>
#include <batching_pars_vertex>
#include <uv_pars_vertex>
#include <displacementmap_pars_vertex>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
#include <logdepthbuf_pars_vertex>
#include <clipping_planes_pars_vertex>
varying vec2 vHighPrecisionZW;
void main() {
	#include <uv_vertex>
	#include <batching_vertex>
	#include <skinbase_vertex>
	#include <morphinstance_vertex>
	#ifdef USE_DISPLACEMENTMAP
		#include <beginnormal_vertex>
		#include <morphnormal_vertex>
		#include <skinnormal_vertex>
	#endif
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <skinning_vertex>
	#include <displacementmap_vertex>
	#include <project_vertex>
	#include <logdepthbuf_vertex>
	#include <clipping_planes_vertex>
	vHighPrecisionZW = gl_Position.zw;
}`,ap=`#if DEPTH_PACKING == 3200
	uniform float opacity;
#endif
#include <common>
#include <packing>
#include <uv_pars_fragment>
#include <map_pars_fragment>
#include <alphamap_pars_fragment>
#include <alphatest_pars_fragment>
#include <alphahash_pars_fragment>
#include <logdepthbuf_pars_fragment>
#include <clipping_planes_pars_fragment>
varying vec2 vHighPrecisionZW;
void main() {
	vec4 diffuseColor = vec4( 1.0 );
	#include <clipping_planes_fragment>
	#if DEPTH_PACKING == 3200
		diffuseColor.a = opacity;
	#endif
	#include <map_fragment>
	#include <alphamap_fragment>
	#include <alphatest_fragment>
	#include <alphahash_fragment>
	#include <logdepthbuf_fragment>
	#ifdef USE_REVERSED_DEPTH_BUFFER
		float fragCoordZ = vHighPrecisionZW[ 0 ] / vHighPrecisionZW[ 1 ];
	#else
		float fragCoordZ = 0.5 * vHighPrecisionZW[ 0 ] / vHighPrecisionZW[ 1 ] + 0.5;
	#endif
	#if DEPTH_PACKING == 3200
		gl_FragColor = vec4( vec3( 1.0 - fragCoordZ ), opacity );
	#elif DEPTH_PACKING == 3201
		gl_FragColor = packDepthToRGBA( fragCoordZ );
	#elif DEPTH_PACKING == 3202
		gl_FragColor = vec4( packDepthToRGB( fragCoordZ ), 1.0 );
	#elif DEPTH_PACKING == 3203
		gl_FragColor = vec4( packDepthToRG( fragCoordZ ), 0.0, 1.0 );
	#endif
}`,lp=`#define DISTANCE
varying vec3 vWorldPosition;
#include <common>
#include <batching_pars_vertex>
#include <uv_pars_vertex>
#include <displacementmap_pars_vertex>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
#include <clipping_planes_pars_vertex>
void main() {
	#include <uv_vertex>
	#include <batching_vertex>
	#include <skinbase_vertex>
	#include <morphinstance_vertex>
	#ifdef USE_DISPLACEMENTMAP
		#include <beginnormal_vertex>
		#include <morphnormal_vertex>
		#include <skinnormal_vertex>
	#endif
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <skinning_vertex>
	#include <displacementmap_vertex>
	#include <project_vertex>
	#include <worldpos_vertex>
	#include <clipping_planes_vertex>
	vWorldPosition = worldPosition.xyz;
}`,cp=`#define DISTANCE
uniform vec3 referencePosition;
uniform float nearDistance;
uniform float farDistance;
varying vec3 vWorldPosition;
#include <common>
#include <packing>
#include <uv_pars_fragment>
#include <map_pars_fragment>
#include <alphamap_pars_fragment>
#include <alphatest_pars_fragment>
#include <alphahash_pars_fragment>
#include <clipping_planes_pars_fragment>
void main () {
	vec4 diffuseColor = vec4( 1.0 );
	#include <clipping_planes_fragment>
	#include <map_fragment>
	#include <alphamap_fragment>
	#include <alphatest_fragment>
	#include <alphahash_fragment>
	float dist = length( vWorldPosition - referencePosition );
	dist = ( dist - nearDistance ) / ( farDistance - nearDistance );
	dist = saturate( dist );
	gl_FragColor = packDepthToRGBA( dist );
}`,hp=`varying vec3 vWorldDirection;
#include <common>
void main() {
	vWorldDirection = transformDirection( position, modelMatrix );
	#include <begin_vertex>
	#include <project_vertex>
}`,up=`uniform sampler2D tEquirect;
varying vec3 vWorldDirection;
#include <common>
void main() {
	vec3 direction = normalize( vWorldDirection );
	vec2 sampleUV = equirectUv( direction );
	gl_FragColor = texture2D( tEquirect, sampleUV );
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
}`,dp=`uniform float scale;
attribute float lineDistance;
varying float vLineDistance;
#include <common>
#include <uv_pars_vertex>
#include <color_pars_vertex>
#include <fog_pars_vertex>
#include <morphtarget_pars_vertex>
#include <logdepthbuf_pars_vertex>
#include <clipping_planes_pars_vertex>
void main() {
	vLineDistance = scale * lineDistance;
	#include <uv_vertex>
	#include <color_vertex>
	#include <morphinstance_vertex>
	#include <morphcolor_vertex>
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <project_vertex>
	#include <logdepthbuf_vertex>
	#include <clipping_planes_vertex>
	#include <fog_vertex>
}`,fp=`uniform vec3 diffuse;
uniform float opacity;
uniform float dashSize;
uniform float totalSize;
varying float vLineDistance;
#include <common>
#include <color_pars_fragment>
#include <uv_pars_fragment>
#include <map_pars_fragment>
#include <fog_pars_fragment>
#include <logdepthbuf_pars_fragment>
#include <clipping_planes_pars_fragment>
void main() {
	vec4 diffuseColor = vec4( diffuse, opacity );
	#include <clipping_planes_fragment>
	if ( mod( vLineDistance, totalSize ) > dashSize ) {
		discard;
	}
	vec3 outgoingLight = vec3( 0.0 );
	#include <logdepthbuf_fragment>
	#include <map_fragment>
	#include <color_fragment>
	outgoingLight = diffuseColor.rgb;
	#include <opaque_fragment>
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
	#include <fog_fragment>
	#include <premultiplied_alpha_fragment>
}`,pp=`#include <common>
#include <batching_pars_vertex>
#include <uv_pars_vertex>
#include <envmap_pars_vertex>
#include <color_pars_vertex>
#include <fog_pars_vertex>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
#include <logdepthbuf_pars_vertex>
#include <clipping_planes_pars_vertex>
void main() {
	#include <uv_vertex>
	#include <color_vertex>
	#include <morphinstance_vertex>
	#include <morphcolor_vertex>
	#include <batching_vertex>
	#if defined ( USE_ENVMAP ) || defined ( USE_SKINNING )
		#include <beginnormal_vertex>
		#include <morphnormal_vertex>
		#include <skinbase_vertex>
		#include <skinnormal_vertex>
		#include <defaultnormal_vertex>
	#endif
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <skinning_vertex>
	#include <project_vertex>
	#include <logdepthbuf_vertex>
	#include <clipping_planes_vertex>
	#include <worldpos_vertex>
	#include <envmap_vertex>
	#include <fog_vertex>
}`,mp=`uniform vec3 diffuse;
uniform float opacity;
#ifndef FLAT_SHADED
	varying vec3 vNormal;
#endif
#include <common>
#include <dithering_pars_fragment>
#include <color_pars_fragment>
#include <uv_pars_fragment>
#include <map_pars_fragment>
#include <alphamap_pars_fragment>
#include <alphatest_pars_fragment>
#include <alphahash_pars_fragment>
#include <aomap_pars_fragment>
#include <lightmap_pars_fragment>
#include <envmap_common_pars_fragment>
#include <envmap_pars_fragment>
#include <fog_pars_fragment>
#include <specularmap_pars_fragment>
#include <logdepthbuf_pars_fragment>
#include <clipping_planes_pars_fragment>
void main() {
	vec4 diffuseColor = vec4( diffuse, opacity );
	#include <clipping_planes_fragment>
	#include <logdepthbuf_fragment>
	#include <map_fragment>
	#include <color_fragment>
	#include <alphamap_fragment>
	#include <alphatest_fragment>
	#include <alphahash_fragment>
	#include <specularmap_fragment>
	ReflectedLight reflectedLight = ReflectedLight( vec3( 0.0 ), vec3( 0.0 ), vec3( 0.0 ), vec3( 0.0 ) );
	#ifdef USE_LIGHTMAP
		vec4 lightMapTexel = texture2D( lightMap, vLightMapUv );
		reflectedLight.indirectDiffuse += lightMapTexel.rgb * lightMapIntensity * RECIPROCAL_PI;
	#else
		reflectedLight.indirectDiffuse += vec3( 1.0 );
	#endif
	#include <aomap_fragment>
	reflectedLight.indirectDiffuse *= diffuseColor.rgb;
	vec3 outgoingLight = reflectedLight.indirectDiffuse;
	#include <envmap_fragment>
	#include <opaque_fragment>
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
	#include <fog_fragment>
	#include <premultiplied_alpha_fragment>
	#include <dithering_fragment>
}`,gp=`#define LAMBERT
varying vec3 vViewPosition;
#include <common>
#include <batching_pars_vertex>
#include <uv_pars_vertex>
#include <displacementmap_pars_vertex>
#include <envmap_pars_vertex>
#include <color_pars_vertex>
#include <fog_pars_vertex>
#include <normal_pars_vertex>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
#include <shadowmap_pars_vertex>
#include <logdepthbuf_pars_vertex>
#include <clipping_planes_pars_vertex>
void main() {
	#include <uv_vertex>
	#include <color_vertex>
	#include <morphinstance_vertex>
	#include <morphcolor_vertex>
	#include <batching_vertex>
	#include <beginnormal_vertex>
	#include <morphnormal_vertex>
	#include <skinbase_vertex>
	#include <skinnormal_vertex>
	#include <defaultnormal_vertex>
	#include <normal_vertex>
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <skinning_vertex>
	#include <displacementmap_vertex>
	#include <project_vertex>
	#include <logdepthbuf_vertex>
	#include <clipping_planes_vertex>
	vViewPosition = - mvPosition.xyz;
	#include <worldpos_vertex>
	#include <envmap_vertex>
	#include <shadowmap_vertex>
	#include <fog_vertex>
}`,_p=`#define LAMBERT
uniform vec3 diffuse;
uniform vec3 emissive;
uniform float opacity;
#include <common>
#include <packing>
#include <dithering_pars_fragment>
#include <color_pars_fragment>
#include <uv_pars_fragment>
#include <map_pars_fragment>
#include <alphamap_pars_fragment>
#include <alphatest_pars_fragment>
#include <alphahash_pars_fragment>
#include <aomap_pars_fragment>
#include <lightmap_pars_fragment>
#include <emissivemap_pars_fragment>
#include <envmap_common_pars_fragment>
#include <envmap_pars_fragment>
#include <fog_pars_fragment>
#include <bsdfs>
#include <lights_pars_begin>
#include <normal_pars_fragment>
#include <lights_lambert_pars_fragment>
#include <shadowmap_pars_fragment>
#include <bumpmap_pars_fragment>
#include <normalmap_pars_fragment>
#include <specularmap_pars_fragment>
#include <logdepthbuf_pars_fragment>
#include <clipping_planes_pars_fragment>
void main() {
	vec4 diffuseColor = vec4( diffuse, opacity );
	#include <clipping_planes_fragment>
	ReflectedLight reflectedLight = ReflectedLight( vec3( 0.0 ), vec3( 0.0 ), vec3( 0.0 ), vec3( 0.0 ) );
	vec3 totalEmissiveRadiance = emissive;
	#include <logdepthbuf_fragment>
	#include <map_fragment>
	#include <color_fragment>
	#include <alphamap_fragment>
	#include <alphatest_fragment>
	#include <alphahash_fragment>
	#include <specularmap_fragment>
	#include <normal_fragment_begin>
	#include <normal_fragment_maps>
	#include <emissivemap_fragment>
	#include <lights_lambert_fragment>
	#include <lights_fragment_begin>
	#include <lights_fragment_maps>
	#include <lights_fragment_end>
	#include <aomap_fragment>
	vec3 outgoingLight = reflectedLight.directDiffuse + reflectedLight.indirectDiffuse + totalEmissiveRadiance;
	#include <envmap_fragment>
	#include <opaque_fragment>
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
	#include <fog_fragment>
	#include <premultiplied_alpha_fragment>
	#include <dithering_fragment>
}`,xp=`#define MATCAP
varying vec3 vViewPosition;
#include <common>
#include <batching_pars_vertex>
#include <uv_pars_vertex>
#include <color_pars_vertex>
#include <displacementmap_pars_vertex>
#include <fog_pars_vertex>
#include <normal_pars_vertex>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
#include <logdepthbuf_pars_vertex>
#include <clipping_planes_pars_vertex>
void main() {
	#include <uv_vertex>
	#include <color_vertex>
	#include <morphinstance_vertex>
	#include <morphcolor_vertex>
	#include <batching_vertex>
	#include <beginnormal_vertex>
	#include <morphnormal_vertex>
	#include <skinbase_vertex>
	#include <skinnormal_vertex>
	#include <defaultnormal_vertex>
	#include <normal_vertex>
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <skinning_vertex>
	#include <displacementmap_vertex>
	#include <project_vertex>
	#include <logdepthbuf_vertex>
	#include <clipping_planes_vertex>
	#include <fog_vertex>
	vViewPosition = - mvPosition.xyz;
}`,yp=`#define MATCAP
uniform vec3 diffuse;
uniform float opacity;
uniform sampler2D matcap;
varying vec3 vViewPosition;
#include <common>
#include <dithering_pars_fragment>
#include <color_pars_fragment>
#include <uv_pars_fragment>
#include <map_pars_fragment>
#include <alphamap_pars_fragment>
#include <alphatest_pars_fragment>
#include <alphahash_pars_fragment>
#include <fog_pars_fragment>
#include <normal_pars_fragment>
#include <bumpmap_pars_fragment>
#include <normalmap_pars_fragment>
#include <logdepthbuf_pars_fragment>
#include <clipping_planes_pars_fragment>
void main() {
	vec4 diffuseColor = vec4( diffuse, opacity );
	#include <clipping_planes_fragment>
	#include <logdepthbuf_fragment>
	#include <map_fragment>
	#include <color_fragment>
	#include <alphamap_fragment>
	#include <alphatest_fragment>
	#include <alphahash_fragment>
	#include <normal_fragment_begin>
	#include <normal_fragment_maps>
	vec3 viewDir = normalize( vViewPosition );
	vec3 x = normalize( vec3( viewDir.z, 0.0, - viewDir.x ) );
	vec3 y = cross( viewDir, x );
	vec2 uv = vec2( dot( x, normal ), dot( y, normal ) ) * 0.495 + 0.5;
	#ifdef USE_MATCAP
		vec4 matcapColor = texture2D( matcap, uv );
	#else
		vec4 matcapColor = vec4( vec3( mix( 0.2, 0.8, uv.y ) ), 1.0 );
	#endif
	vec3 outgoingLight = diffuseColor.rgb * matcapColor.rgb;
	#include <opaque_fragment>
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
	#include <fog_fragment>
	#include <premultiplied_alpha_fragment>
	#include <dithering_fragment>
}`,vp=`#define NORMAL
#if defined( FLAT_SHADED ) || defined( USE_BUMPMAP ) || defined( USE_NORMALMAP_TANGENTSPACE )
	varying vec3 vViewPosition;
#endif
#include <common>
#include <batching_pars_vertex>
#include <uv_pars_vertex>
#include <displacementmap_pars_vertex>
#include <normal_pars_vertex>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
#include <logdepthbuf_pars_vertex>
#include <clipping_planes_pars_vertex>
void main() {
	#include <uv_vertex>
	#include <batching_vertex>
	#include <beginnormal_vertex>
	#include <morphinstance_vertex>
	#include <morphnormal_vertex>
	#include <skinbase_vertex>
	#include <skinnormal_vertex>
	#include <defaultnormal_vertex>
	#include <normal_vertex>
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <skinning_vertex>
	#include <displacementmap_vertex>
	#include <project_vertex>
	#include <logdepthbuf_vertex>
	#include <clipping_planes_vertex>
#if defined( FLAT_SHADED ) || defined( USE_BUMPMAP ) || defined( USE_NORMALMAP_TANGENTSPACE )
	vViewPosition = - mvPosition.xyz;
#endif
}`,Mp=`#define NORMAL
uniform float opacity;
#if defined( FLAT_SHADED ) || defined( USE_BUMPMAP ) || defined( USE_NORMALMAP_TANGENTSPACE )
	varying vec3 vViewPosition;
#endif
#include <packing>
#include <uv_pars_fragment>
#include <normal_pars_fragment>
#include <bumpmap_pars_fragment>
#include <normalmap_pars_fragment>
#include <logdepthbuf_pars_fragment>
#include <clipping_planes_pars_fragment>
void main() {
	vec4 diffuseColor = vec4( 0.0, 0.0, 0.0, opacity );
	#include <clipping_planes_fragment>
	#include <logdepthbuf_fragment>
	#include <normal_fragment_begin>
	#include <normal_fragment_maps>
	gl_FragColor = vec4( packNormalToRGB( normal ), diffuseColor.a );
	#ifdef OPAQUE
		gl_FragColor.a = 1.0;
	#endif
}`,Sp=`#define PHONG
varying vec3 vViewPosition;
#include <common>
#include <batching_pars_vertex>
#include <uv_pars_vertex>
#include <displacementmap_pars_vertex>
#include <envmap_pars_vertex>
#include <color_pars_vertex>
#include <fog_pars_vertex>
#include <normal_pars_vertex>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
#include <shadowmap_pars_vertex>
#include <logdepthbuf_pars_vertex>
#include <clipping_planes_pars_vertex>
void main() {
	#include <uv_vertex>
	#include <color_vertex>
	#include <morphcolor_vertex>
	#include <batching_vertex>
	#include <beginnormal_vertex>
	#include <morphinstance_vertex>
	#include <morphnormal_vertex>
	#include <skinbase_vertex>
	#include <skinnormal_vertex>
	#include <defaultnormal_vertex>
	#include <normal_vertex>
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <skinning_vertex>
	#include <displacementmap_vertex>
	#include <project_vertex>
	#include <logdepthbuf_vertex>
	#include <clipping_planes_vertex>
	vViewPosition = - mvPosition.xyz;
	#include <worldpos_vertex>
	#include <envmap_vertex>
	#include <shadowmap_vertex>
	#include <fog_vertex>
}`,bp=`#define PHONG
uniform vec3 diffuse;
uniform vec3 emissive;
uniform vec3 specular;
uniform float shininess;
uniform float opacity;
#include <common>
#include <packing>
#include <dithering_pars_fragment>
#include <color_pars_fragment>
#include <uv_pars_fragment>
#include <map_pars_fragment>
#include <alphamap_pars_fragment>
#include <alphatest_pars_fragment>
#include <alphahash_pars_fragment>
#include <aomap_pars_fragment>
#include <lightmap_pars_fragment>
#include <emissivemap_pars_fragment>
#include <envmap_common_pars_fragment>
#include <envmap_pars_fragment>
#include <fog_pars_fragment>
#include <bsdfs>
#include <lights_pars_begin>
#include <normal_pars_fragment>
#include <lights_phong_pars_fragment>
#include <shadowmap_pars_fragment>
#include <bumpmap_pars_fragment>
#include <normalmap_pars_fragment>
#include <specularmap_pars_fragment>
#include <logdepthbuf_pars_fragment>
#include <clipping_planes_pars_fragment>
void main() {
	vec4 diffuseColor = vec4( diffuse, opacity );
	#include <clipping_planes_fragment>
	ReflectedLight reflectedLight = ReflectedLight( vec3( 0.0 ), vec3( 0.0 ), vec3( 0.0 ), vec3( 0.0 ) );
	vec3 totalEmissiveRadiance = emissive;
	#include <logdepthbuf_fragment>
	#include <map_fragment>
	#include <color_fragment>
	#include <alphamap_fragment>
	#include <alphatest_fragment>
	#include <alphahash_fragment>
	#include <specularmap_fragment>
	#include <normal_fragment_begin>
	#include <normal_fragment_maps>
	#include <emissivemap_fragment>
	#include <lights_phong_fragment>
	#include <lights_fragment_begin>
	#include <lights_fragment_maps>
	#include <lights_fragment_end>
	#include <aomap_fragment>
	vec3 outgoingLight = reflectedLight.directDiffuse + reflectedLight.indirectDiffuse + reflectedLight.directSpecular + reflectedLight.indirectSpecular + totalEmissiveRadiance;
	#include <envmap_fragment>
	#include <opaque_fragment>
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
	#include <fog_fragment>
	#include <premultiplied_alpha_fragment>
	#include <dithering_fragment>
}`,Tp=`#define STANDARD
varying vec3 vViewPosition;
#ifdef USE_TRANSMISSION
	varying vec3 vWorldPosition;
#endif
#include <common>
#include <batching_pars_vertex>
#include <uv_pars_vertex>
#include <displacementmap_pars_vertex>
#include <color_pars_vertex>
#include <fog_pars_vertex>
#include <normal_pars_vertex>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
#include <shadowmap_pars_vertex>
#include <logdepthbuf_pars_vertex>
#include <clipping_planes_pars_vertex>
void main() {
	#include <uv_vertex>
	#include <color_vertex>
	#include <morphinstance_vertex>
	#include <morphcolor_vertex>
	#include <batching_vertex>
	#include <beginnormal_vertex>
	#include <morphnormal_vertex>
	#include <skinbase_vertex>
	#include <skinnormal_vertex>
	#include <defaultnormal_vertex>
	#include <normal_vertex>
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <skinning_vertex>
	#include <displacementmap_vertex>
	#include <project_vertex>
	#include <logdepthbuf_vertex>
	#include <clipping_planes_vertex>
	vViewPosition = - mvPosition.xyz;
	#include <worldpos_vertex>
	#include <shadowmap_vertex>
	#include <fog_vertex>
#ifdef USE_TRANSMISSION
	vWorldPosition = worldPosition.xyz;
#endif
}`,Ep=`#define STANDARD
#ifdef PHYSICAL
	#define IOR
	#define USE_SPECULAR
#endif
uniform vec3 diffuse;
uniform vec3 emissive;
uniform float roughness;
uniform float metalness;
uniform float opacity;
#ifdef IOR
	uniform float ior;
#endif
#ifdef USE_SPECULAR
	uniform float specularIntensity;
	uniform vec3 specularColor;
	#ifdef USE_SPECULAR_COLORMAP
		uniform sampler2D specularColorMap;
	#endif
	#ifdef USE_SPECULAR_INTENSITYMAP
		uniform sampler2D specularIntensityMap;
	#endif
#endif
#ifdef USE_CLEARCOAT
	uniform float clearcoat;
	uniform float clearcoatRoughness;
#endif
#ifdef USE_DISPERSION
	uniform float dispersion;
#endif
#ifdef USE_IRIDESCENCE
	uniform float iridescence;
	uniform float iridescenceIOR;
	uniform float iridescenceThicknessMinimum;
	uniform float iridescenceThicknessMaximum;
#endif
#ifdef USE_SHEEN
	uniform vec3 sheenColor;
	uniform float sheenRoughness;
	#ifdef USE_SHEEN_COLORMAP
		uniform sampler2D sheenColorMap;
	#endif
	#ifdef USE_SHEEN_ROUGHNESSMAP
		uniform sampler2D sheenRoughnessMap;
	#endif
#endif
#ifdef USE_ANISOTROPY
	uniform vec2 anisotropyVector;
	#ifdef USE_ANISOTROPYMAP
		uniform sampler2D anisotropyMap;
	#endif
#endif
varying vec3 vViewPosition;
#include <common>
#include <packing>
#include <dithering_pars_fragment>
#include <color_pars_fragment>
#include <uv_pars_fragment>
#include <map_pars_fragment>
#include <alphamap_pars_fragment>
#include <alphatest_pars_fragment>
#include <alphahash_pars_fragment>
#include <aomap_pars_fragment>
#include <lightmap_pars_fragment>
#include <emissivemap_pars_fragment>
#include <iridescence_fragment>
#include <cube_uv_reflection_fragment>
#include <envmap_common_pars_fragment>
#include <envmap_physical_pars_fragment>
#include <fog_pars_fragment>
#include <lights_pars_begin>
#include <normal_pars_fragment>
#include <lights_physical_pars_fragment>
#include <transmission_pars_fragment>
#include <shadowmap_pars_fragment>
#include <bumpmap_pars_fragment>
#include <normalmap_pars_fragment>
#include <clearcoat_pars_fragment>
#include <iridescence_pars_fragment>
#include <roughnessmap_pars_fragment>
#include <metalnessmap_pars_fragment>
#include <logdepthbuf_pars_fragment>
#include <clipping_planes_pars_fragment>
void main() {
	vec4 diffuseColor = vec4( diffuse, opacity );
	#include <clipping_planes_fragment>
	ReflectedLight reflectedLight = ReflectedLight( vec3( 0.0 ), vec3( 0.0 ), vec3( 0.0 ), vec3( 0.0 ) );
	vec3 totalEmissiveRadiance = emissive;
	#include <logdepthbuf_fragment>
	#include <map_fragment>
	#include <color_fragment>
	#include <alphamap_fragment>
	#include <alphatest_fragment>
	#include <alphahash_fragment>
	#include <roughnessmap_fragment>
	#include <metalnessmap_fragment>
	#include <normal_fragment_begin>
	#include <normal_fragment_maps>
	#include <clearcoat_normal_fragment_begin>
	#include <clearcoat_normal_fragment_maps>
	#include <emissivemap_fragment>
	#include <lights_physical_fragment>
	#include <lights_fragment_begin>
	#include <lights_fragment_maps>
	#include <lights_fragment_end>
	#include <aomap_fragment>
	vec3 totalDiffuse = reflectedLight.directDiffuse + reflectedLight.indirectDiffuse;
	vec3 totalSpecular = reflectedLight.directSpecular + reflectedLight.indirectSpecular;
	#include <transmission_fragment>
	vec3 outgoingLight = totalDiffuse + totalSpecular + totalEmissiveRadiance;
	#ifdef USE_SHEEN
		float sheenEnergyComp = 1.0 - 0.157 * max3( material.sheenColor );
		outgoingLight = outgoingLight * sheenEnergyComp + sheenSpecularDirect + sheenSpecularIndirect;
	#endif
	#ifdef USE_CLEARCOAT
		float dotNVcc = saturate( dot( geometryClearcoatNormal, geometryViewDir ) );
		vec3 Fcc = F_Schlick( material.clearcoatF0, material.clearcoatF90, dotNVcc );
		outgoingLight = outgoingLight * ( 1.0 - material.clearcoat * Fcc ) + ( clearcoatSpecularDirect + clearcoatSpecularIndirect ) * material.clearcoat;
	#endif
	#include <opaque_fragment>
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
	#include <fog_fragment>
	#include <premultiplied_alpha_fragment>
	#include <dithering_fragment>
}`,wp=`#define TOON
varying vec3 vViewPosition;
#include <common>
#include <batching_pars_vertex>
#include <uv_pars_vertex>
#include <displacementmap_pars_vertex>
#include <color_pars_vertex>
#include <fog_pars_vertex>
#include <normal_pars_vertex>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
#include <shadowmap_pars_vertex>
#include <logdepthbuf_pars_vertex>
#include <clipping_planes_pars_vertex>
void main() {
	#include <uv_vertex>
	#include <color_vertex>
	#include <morphinstance_vertex>
	#include <morphcolor_vertex>
	#include <batching_vertex>
	#include <beginnormal_vertex>
	#include <morphnormal_vertex>
	#include <skinbase_vertex>
	#include <skinnormal_vertex>
	#include <defaultnormal_vertex>
	#include <normal_vertex>
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <skinning_vertex>
	#include <displacementmap_vertex>
	#include <project_vertex>
	#include <logdepthbuf_vertex>
	#include <clipping_planes_vertex>
	vViewPosition = - mvPosition.xyz;
	#include <worldpos_vertex>
	#include <shadowmap_vertex>
	#include <fog_vertex>
}`,Ap=`#define TOON
uniform vec3 diffuse;
uniform vec3 emissive;
uniform float opacity;
#include <common>
#include <packing>
#include <dithering_pars_fragment>
#include <color_pars_fragment>
#include <uv_pars_fragment>
#include <map_pars_fragment>
#include <alphamap_pars_fragment>
#include <alphatest_pars_fragment>
#include <alphahash_pars_fragment>
#include <aomap_pars_fragment>
#include <lightmap_pars_fragment>
#include <emissivemap_pars_fragment>
#include <gradientmap_pars_fragment>
#include <fog_pars_fragment>
#include <bsdfs>
#include <lights_pars_begin>
#include <normal_pars_fragment>
#include <lights_toon_pars_fragment>
#include <shadowmap_pars_fragment>
#include <bumpmap_pars_fragment>
#include <normalmap_pars_fragment>
#include <logdepthbuf_pars_fragment>
#include <clipping_planes_pars_fragment>
void main() {
	vec4 diffuseColor = vec4( diffuse, opacity );
	#include <clipping_planes_fragment>
	ReflectedLight reflectedLight = ReflectedLight( vec3( 0.0 ), vec3( 0.0 ), vec3( 0.0 ), vec3( 0.0 ) );
	vec3 totalEmissiveRadiance = emissive;
	#include <logdepthbuf_fragment>
	#include <map_fragment>
	#include <color_fragment>
	#include <alphamap_fragment>
	#include <alphatest_fragment>
	#include <alphahash_fragment>
	#include <normal_fragment_begin>
	#include <normal_fragment_maps>
	#include <emissivemap_fragment>
	#include <lights_toon_fragment>
	#include <lights_fragment_begin>
	#include <lights_fragment_maps>
	#include <lights_fragment_end>
	#include <aomap_fragment>
	vec3 outgoingLight = reflectedLight.directDiffuse + reflectedLight.indirectDiffuse + totalEmissiveRadiance;
	#include <opaque_fragment>
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
	#include <fog_fragment>
	#include <premultiplied_alpha_fragment>
	#include <dithering_fragment>
}`,Cp=`uniform float size;
uniform float scale;
#include <common>
#include <color_pars_vertex>
#include <fog_pars_vertex>
#include <morphtarget_pars_vertex>
#include <logdepthbuf_pars_vertex>
#include <clipping_planes_pars_vertex>
#ifdef USE_POINTS_UV
	varying vec2 vUv;
	uniform mat3 uvTransform;
#endif
void main() {
	#ifdef USE_POINTS_UV
		vUv = ( uvTransform * vec3( uv, 1 ) ).xy;
	#endif
	#include <color_vertex>
	#include <morphinstance_vertex>
	#include <morphcolor_vertex>
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <project_vertex>
	gl_PointSize = size;
	#ifdef USE_SIZEATTENUATION
		bool isPerspective = isPerspectiveMatrix( projectionMatrix );
		if ( isPerspective ) gl_PointSize *= ( scale / - mvPosition.z );
	#endif
	#include <logdepthbuf_vertex>
	#include <clipping_planes_vertex>
	#include <worldpos_vertex>
	#include <fog_vertex>
}`,Rp=`uniform vec3 diffuse;
uniform float opacity;
#include <common>
#include <color_pars_fragment>
#include <map_particle_pars_fragment>
#include <alphatest_pars_fragment>
#include <alphahash_pars_fragment>
#include <fog_pars_fragment>
#include <logdepthbuf_pars_fragment>
#include <clipping_planes_pars_fragment>
void main() {
	vec4 diffuseColor = vec4( diffuse, opacity );
	#include <clipping_planes_fragment>
	vec3 outgoingLight = vec3( 0.0 );
	#include <logdepthbuf_fragment>
	#include <map_particle_fragment>
	#include <color_fragment>
	#include <alphatest_fragment>
	#include <alphahash_fragment>
	outgoingLight = diffuseColor.rgb;
	#include <opaque_fragment>
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
	#include <fog_fragment>
	#include <premultiplied_alpha_fragment>
}`,Ip=`#include <common>
#include <batching_pars_vertex>
#include <fog_pars_vertex>
#include <morphtarget_pars_vertex>
#include <skinning_pars_vertex>
#include <logdepthbuf_pars_vertex>
#include <shadowmap_pars_vertex>
void main() {
	#include <batching_vertex>
	#include <beginnormal_vertex>
	#include <morphinstance_vertex>
	#include <morphnormal_vertex>
	#include <skinbase_vertex>
	#include <skinnormal_vertex>
	#include <defaultnormal_vertex>
	#include <begin_vertex>
	#include <morphtarget_vertex>
	#include <skinning_vertex>
	#include <project_vertex>
	#include <logdepthbuf_vertex>
	#include <worldpos_vertex>
	#include <shadowmap_vertex>
	#include <fog_vertex>
}`,Pp=`uniform vec3 color;
uniform float opacity;
#include <common>
#include <packing>
#include <fog_pars_fragment>
#include <bsdfs>
#include <lights_pars_begin>
#include <logdepthbuf_pars_fragment>
#include <shadowmap_pars_fragment>
#include <shadowmask_pars_fragment>
void main() {
	#include <logdepthbuf_fragment>
	gl_FragColor = vec4( color, opacity * ( 1.0 - getShadowMask() ) );
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
	#include <fog_fragment>
}`,Lp=`uniform float rotation;
uniform vec2 center;
#include <common>
#include <uv_pars_vertex>
#include <fog_pars_vertex>
#include <logdepthbuf_pars_vertex>
#include <clipping_planes_pars_vertex>
void main() {
	#include <uv_vertex>
	vec4 mvPosition = modelViewMatrix[ 3 ];
	vec2 scale = vec2( length( modelMatrix[ 0 ].xyz ), length( modelMatrix[ 1 ].xyz ) );
	#ifndef USE_SIZEATTENUATION
		bool isPerspective = isPerspectiveMatrix( projectionMatrix );
		if ( isPerspective ) scale *= - mvPosition.z;
	#endif
	vec2 alignedPosition = ( position.xy - ( center - vec2( 0.5 ) ) ) * scale;
	vec2 rotatedPosition;
	rotatedPosition.x = cos( rotation ) * alignedPosition.x - sin( rotation ) * alignedPosition.y;
	rotatedPosition.y = sin( rotation ) * alignedPosition.x + cos( rotation ) * alignedPosition.y;
	mvPosition.xy += rotatedPosition;
	gl_Position = projectionMatrix * mvPosition;
	#include <logdepthbuf_vertex>
	#include <clipping_planes_vertex>
	#include <fog_vertex>
}`,Dp=`uniform vec3 diffuse;
uniform float opacity;
#include <common>
#include <uv_pars_fragment>
#include <map_pars_fragment>
#include <alphamap_pars_fragment>
#include <alphatest_pars_fragment>
#include <alphahash_pars_fragment>
#include <fog_pars_fragment>
#include <logdepthbuf_pars_fragment>
#include <clipping_planes_pars_fragment>
void main() {
	vec4 diffuseColor = vec4( diffuse, opacity );
	#include <clipping_planes_fragment>
	vec3 outgoingLight = vec3( 0.0 );
	#include <logdepthbuf_fragment>
	#include <map_fragment>
	#include <alphamap_fragment>
	#include <alphatest_fragment>
	#include <alphahash_fragment>
	outgoingLight = diffuseColor.rgb;
	#include <opaque_fragment>
	#include <tonemapping_fragment>
	#include <colorspace_fragment>
	#include <fog_fragment>
}`,Wt={alphahash_fragment:td,alphahash_pars_fragment:ed,alphamap_fragment:nd,alphamap_pars_fragment:id,alphatest_fragment:sd,alphatest_pars_fragment:rd,aomap_fragment:od,aomap_pars_fragment:ad,batching_pars_vertex:ld,batching_vertex:cd,begin_vertex:hd,beginnormal_vertex:ud,bsdfs:dd,iridescence_fragment:fd,bumpmap_pars_fragment:pd,clipping_planes_fragment:md,clipping_planes_pars_fragment:gd,clipping_planes_pars_vertex:_d,clipping_planes_vertex:xd,color_fragment:yd,color_pars_fragment:vd,color_pars_vertex:Md,color_vertex:Sd,common:bd,cube_uv_reflection_fragment:Td,defaultnormal_vertex:Ed,displacementmap_pars_vertex:wd,displacementmap_vertex:Ad,emissivemap_fragment:Cd,emissivemap_pars_fragment:Rd,colorspace_fragment:Id,colorspace_pars_fragment:Pd,envmap_fragment:Ld,envmap_common_pars_fragment:Dd,envmap_pars_fragment:Ud,envmap_pars_vertex:Nd,envmap_physical_pars_fragment:qd,envmap_vertex:Fd,fog_vertex:Od,fog_pars_vertex:Bd,fog_fragment:zd,fog_pars_fragment:kd,gradientmap_pars_fragment:Vd,lightmap_pars_fragment:Hd,lights_lambert_fragment:Gd,lights_lambert_pars_fragment:Wd,lights_pars_begin:Xd,lights_toon_fragment:Yd,lights_toon_pars_fragment:Zd,lights_phong_fragment:Jd,lights_phong_pars_fragment:$d,lights_physical_fragment:Kd,lights_physical_pars_fragment:Qd,lights_fragment_begin:jd,lights_fragment_maps:tf,lights_fragment_end:ef,logdepthbuf_fragment:nf,logdepthbuf_pars_fragment:sf,logdepthbuf_pars_vertex:rf,logdepthbuf_vertex:of,map_fragment:af,map_pars_fragment:lf,map_particle_fragment:cf,map_particle_pars_fragment:hf,metalnessmap_fragment:uf,metalnessmap_pars_fragment:df,morphinstance_vertex:ff,morphcolor_vertex:pf,morphnormal_vertex:mf,morphtarget_pars_vertex:gf,morphtarget_vertex:_f,normal_fragment_begin:xf,normal_fragment_maps:yf,normal_pars_fragment:vf,normal_pars_vertex:Mf,normal_vertex:Sf,normalmap_pars_fragment:bf,clearcoat_normal_fragment_begin:Tf,clearcoat_normal_fragment_maps:Ef,clearcoat_pars_fragment:wf,iridescence_pars_fragment:Af,opaque_fragment:Cf,packing:Rf,premultiplied_alpha_fragment:If,project_vertex:Pf,dithering_fragment:Lf,dithering_pars_fragment:Df,roughnessmap_fragment:Uf,roughnessmap_pars_fragment:Nf,shadowmap_pars_fragment:Ff,shadowmap_pars_vertex:Of,shadowmap_vertex:Bf,shadowmask_pars_fragment:zf,skinbase_vertex:kf,skinning_pars_vertex:Vf,skinning_vertex:Hf,skinnormal_vertex:Gf,specularmap_fragment:Wf,specularmap_pars_fragment:Xf,tonemapping_fragment:qf,tonemapping_pars_fragment:Yf,transmission_fragment:Zf,transmission_pars_fragment:Jf,uv_pars_fragment:$f,uv_pars_vertex:Kf,uv_vertex:Qf,worldpos_vertex:jf,background_vert:tp,background_frag:ep,backgroundCube_vert:np,backgroundCube_frag:ip,cube_vert:sp,cube_frag:rp,depth_vert:op,depth_frag:ap,distanceRGBA_vert:lp,distanceRGBA_frag:cp,equirect_vert:hp,equirect_frag:up,linedashed_vert:dp,linedashed_frag:fp,meshbasic_vert:pp,meshbasic_frag:mp,meshlambert_vert:gp,meshlambert_frag:_p,meshmatcap_vert:xp,meshmatcap_frag:yp,meshnormal_vert:vp,meshnormal_frag:Mp,meshphong_vert:Sp,meshphong_frag:bp,meshphysical_vert:Tp,meshphysical_frag:Ep,meshtoon_vert:wp,meshtoon_frag:Ap,points_vert:Cp,points_frag:Rp,shadow_vert:Ip,shadow_frag:Pp,sprite_vert:Lp,sprite_frag:Dp},mt={common:{diffuse:{value:new Xt(16777215)},opacity:{value:1},map:{value:null},mapTransform:{value:new Ht},alphaMap:{value:null},alphaMapTransform:{value:new Ht},alphaTest:{value:0}},specularmap:{specularMap:{value:null},specularMapTransform:{value:new Ht}},envmap:{envMap:{value:null},envMapRotation:{value:new Ht},flipEnvMap:{value:-1},reflectivity:{value:1},ior:{value:1.5},refractionRatio:{value:.98}},aomap:{aoMap:{value:null},aoMapIntensity:{value:1},aoMapTransform:{value:new Ht}},lightmap:{lightMap:{value:null},lightMapIntensity:{value:1},lightMapTransform:{value:new Ht}},bumpmap:{bumpMap:{value:null},bumpMapTransform:{value:new Ht},bumpScale:{value:1}},normalmap:{normalMap:{value:null},normalMapTransform:{value:new Ht},normalScale:{value:new gt(1,1)}},displacementmap:{displacementMap:{value:null},displacementMapTransform:{value:new Ht},displacementScale:{value:1},displacementBias:{value:0}},emissivemap:{emissiveMap:{value:null},emissiveMapTransform:{value:new Ht}},metalnessmap:{metalnessMap:{value:null},metalnessMapTransform:{value:new Ht}},roughnessmap:{roughnessMap:{value:null},roughnessMapTransform:{value:new Ht}},gradientmap:{gradientMap:{value:null}},fog:{fogDensity:{value:25e-5},fogNear:{value:1},fogFar:{value:2e3},fogColor:{value:new Xt(16777215)}},lights:{ambientLightColor:{value:[]},lightProbe:{value:[]},directionalLights:{value:[],properties:{direction:{},color:{}}},directionalLightShadows:{value:[],properties:{shadowIntensity:1,shadowBias:{},shadowNormalBias:{},shadowRadius:{},shadowMapSize:{}}},directionalShadowMap:{value:[]},directionalShadowMatrix:{value:[]},spotLights:{value:[],properties:{color:{},position:{},direction:{},distance:{},coneCos:{},penumbraCos:{},decay:{}}},spotLightShadows:{value:[],properties:{shadowIntensity:1,shadowBias:{},shadowNormalBias:{},shadowRadius:{},shadowMapSize:{}}},spotLightMap:{value:[]},spotShadowMap:{value:[]},spotLightMatrix:{value:[]},pointLights:{value:[],properties:{color:{},position:{},decay:{},distance:{}}},pointLightShadows:{value:[],properties:{shadowIntensity:1,shadowBias:{},shadowNormalBias:{},shadowRadius:{},shadowMapSize:{},shadowCameraNear:{},shadowCameraFar:{}}},pointShadowMap:{value:[]},pointShadowMatrix:{value:[]},hemisphereLights:{value:[],properties:{direction:{},skyColor:{},groundColor:{}}},rectAreaLights:{value:[],properties:{color:{},position:{},width:{},height:{}}},ltc_1:{value:null},ltc_2:{value:null}},points:{diffuse:{value:new Xt(16777215)},opacity:{value:1},size:{value:1},scale:{value:1},map:{value:null},alphaMap:{value:null},alphaMapTransform:{value:new Ht},alphaTest:{value:0},uvTransform:{value:new Ht}},sprite:{diffuse:{value:new Xt(16777215)},opacity:{value:1},center:{value:new gt(.5,.5)},rotation:{value:0},map:{value:null},mapTransform:{value:new Ht},alphaMap:{value:null},alphaMapTransform:{value:new Ht},alphaTest:{value:0}}},dn={basic:{uniforms:Ee([mt.common,mt.specularmap,mt.envmap,mt.aomap,mt.lightmap,mt.fog]),vertexShader:Wt.meshbasic_vert,fragmentShader:Wt.meshbasic_frag},lambert:{uniforms:Ee([mt.common,mt.specularmap,mt.envmap,mt.aomap,mt.lightmap,mt.emissivemap,mt.bumpmap,mt.normalmap,mt.displacementmap,mt.fog,mt.lights,{emissive:{value:new Xt(0)}}]),vertexShader:Wt.meshlambert_vert,fragmentShader:Wt.meshlambert_frag},phong:{uniforms:Ee([mt.common,mt.specularmap,mt.envmap,mt.aomap,mt.lightmap,mt.emissivemap,mt.bumpmap,mt.normalmap,mt.displacementmap,mt.fog,mt.lights,{emissive:{value:new Xt(0)},specular:{value:new Xt(1118481)},shininess:{value:30}}]),vertexShader:Wt.meshphong_vert,fragmentShader:Wt.meshphong_frag},standard:{uniforms:Ee([mt.common,mt.envmap,mt.aomap,mt.lightmap,mt.emissivemap,mt.bumpmap,mt.normalmap,mt.displacementmap,mt.roughnessmap,mt.metalnessmap,mt.fog,mt.lights,{emissive:{value:new Xt(0)},roughness:{value:1},metalness:{value:0},envMapIntensity:{value:1}}]),vertexShader:Wt.meshphysical_vert,fragmentShader:Wt.meshphysical_frag},toon:{uniforms:Ee([mt.common,mt.aomap,mt.lightmap,mt.emissivemap,mt.bumpmap,mt.normalmap,mt.displacementmap,mt.gradientmap,mt.fog,mt.lights,{emissive:{value:new Xt(0)}}]),vertexShader:Wt.meshtoon_vert,fragmentShader:Wt.meshtoon_frag},matcap:{uniforms:Ee([mt.common,mt.bumpmap,mt.normalmap,mt.displacementmap,mt.fog,{matcap:{value:null}}]),vertexShader:Wt.meshmatcap_vert,fragmentShader:Wt.meshmatcap_frag},points:{uniforms:Ee([mt.points,mt.fog]),vertexShader:Wt.points_vert,fragmentShader:Wt.points_frag},dashed:{uniforms:Ee([mt.common,mt.fog,{scale:{value:1},dashSize:{value:1},totalSize:{value:2}}]),vertexShader:Wt.linedashed_vert,fragmentShader:Wt.linedashed_frag},depth:{uniforms:Ee([mt.common,mt.displacementmap]),vertexShader:Wt.depth_vert,fragmentShader:Wt.depth_frag},normal:{uniforms:Ee([mt.common,mt.bumpmap,mt.normalmap,mt.displacementmap,{opacity:{value:1}}]),vertexShader:Wt.meshnormal_vert,fragmentShader:Wt.meshnormal_frag},sprite:{uniforms:Ee([mt.sprite,mt.fog]),vertexShader:Wt.sprite_vert,fragmentShader:Wt.sprite_frag},background:{uniforms:{uvTransform:{value:new Ht},t2D:{value:null},backgroundIntensity:{value:1}},vertexShader:Wt.background_vert,fragmentShader:Wt.background_frag},backgroundCube:{uniforms:{envMap:{value:null},flipEnvMap:{value:-1},backgroundBlurriness:{value:0},backgroundIntensity:{value:1},backgroundRotation:{value:new Ht}},vertexShader:Wt.backgroundCube_vert,fragmentShader:Wt.backgroundCube_frag},cube:{uniforms:{tCube:{value:null},tFlip:{value:-1},opacity:{value:1}},vertexShader:Wt.cube_vert,fragmentShader:Wt.cube_frag},equirect:{uniforms:{tEquirect:{value:null}},vertexShader:Wt.equirect_vert,fragmentShader:Wt.equirect_frag},distanceRGBA:{uniforms:Ee([mt.common,mt.displacementmap,{referencePosition:{value:new U},nearDistance:{value:1},farDistance:{value:1e3}}]),vertexShader:Wt.distanceRGBA_vert,fragmentShader:Wt.distanceRGBA_frag},shadow:{uniforms:Ee([mt.lights,mt.fog,{color:{value:new Xt(0)},opacity:{value:1}}]),vertexShader:Wt.shadow_vert,fragmentShader:Wt.shadow_frag}};dn.physical={uniforms:Ee([dn.standard.uniforms,{clearcoat:{value:0},clearcoatMap:{value:null},clearcoatMapTransform:{value:new Ht},clearcoatNormalMap:{value:null},clearcoatNormalMapTransform:{value:new Ht},clearcoatNormalScale:{value:new gt(1,1)},clearcoatRoughness:{value:0},clearcoatRoughnessMap:{value:null},clearcoatRoughnessMapTransform:{value:new Ht},dispersion:{value:0},iridescence:{value:0},iridescenceMap:{value:null},iridescenceMapTransform:{value:new Ht},iridescenceIOR:{value:1.3},iridescenceThicknessMinimum:{value:100},iridescenceThicknessMaximum:{value:400},iridescenceThicknessMap:{value:null},iridescenceThicknessMapTransform:{value:new Ht},sheen:{value:0},sheenColor:{value:new Xt(0)},sheenColorMap:{value:null},sheenColorMapTransform:{value:new Ht},sheenRoughness:{value:1},sheenRoughnessMap:{value:null},sheenRoughnessMapTransform:{value:new Ht},transmission:{value:0},transmissionMap:{value:null},transmissionMapTransform:{value:new Ht},transmissionSamplerSize:{value:new gt},transmissionSamplerMap:{value:null},thickness:{value:0},thicknessMap:{value:null},thicknessMapTransform:{value:new Ht},attenuationDistance:{value:0},attenuationColor:{value:new Xt(0)},specularColor:{value:new Xt(1,1,1)},specularColorMap:{value:null},specularColorMapTransform:{value:new Ht},specularIntensity:{value:1},specularIntensityMap:{value:null},specularIntensityMapTransform:{value:new Ht},anisotropyVector:{value:new gt},anisotropyMap:{value:null},anisotropyMapTransform:{value:new Ht}}]),vertexShader:Wt.meshphysical_vert,fragmentShader:Wt.meshphysical_frag};var Bo={r:0,b:0,g:0},_i=new en,Up=new re;function Np(i,t,e,n,s,r,o){let a=new Xt(0),c=r===!0?0:1,l,u,h=null,p=0,f=null;function y(x){let _=x.isScene===!0?x.background:null;return _&&_.isTexture&&(_=(x.backgroundBlurriness>0?e:t).get(_)),_}function v(x){let _=!1,E=y(x);E===null?d(a,c):E&&E.isColor&&(d(E,1),_=!0);let T=i.xr.getEnvironmentBlendMode();T==="additive"?n.buffers.color.setClear(0,0,0,1,o):T==="alpha-blend"&&n.buffers.color.setClear(0,0,0,0,o),(i.autoClear||_)&&(n.buffers.depth.setTest(!0),n.buffers.depth.setMask(!0),n.buffers.color.setMask(!0),i.clear(i.autoClearColor,i.autoClearDepth,i.autoClearStencil))}function m(x,_){let E=y(_);E&&(E.isCubeTexture||E.mapping===Os)?(u===void 0&&(u=new ge(new Xn(1,1,1),new nn({name:"BackgroundCubeMaterial",uniforms:gi(dn.backgroundCube.uniforms),vertexShader:dn.backgroundCube.vertexShader,fragmentShader:dn.backgroundCube.fragmentShader,side:Re,depthTest:!1,depthWrite:!1,fog:!1,allowOverride:!1})),u.geometry.deleteAttribute("normal"),u.geometry.deleteAttribute("uv"),u.onBeforeRender=function(T,A,I){this.matrixWorld.copyPosition(I.matrixWorld)},Object.defineProperty(u.material,"envMap",{get:function(){return this.uniforms.envMap.value}}),s.update(u)),_i.copy(_.backgroundRotation),_i.x*=-1,_i.y*=-1,_i.z*=-1,E.isCubeTexture&&E.isRenderTargetTexture===!1&&(_i.y*=-1,_i.z*=-1),u.material.uniforms.envMap.value=E,u.material.uniforms.flipEnvMap.value=E.isCubeTexture&&E.isRenderTargetTexture===!1?-1:1,u.material.uniforms.backgroundBlurriness.value=_.backgroundBlurriness,u.material.uniforms.backgroundIntensity.value=_.backgroundIntensity,u.material.uniforms.backgroundRotation.value.setFromMatrix4(Up.makeRotationFromEuler(_i)),u.material.toneMapped=$t.getTransfer(E.colorSpace)!==jt,(h!==E||p!==E.version||f!==i.toneMapping)&&(u.material.needsUpdate=!0,h=E,p=E.version,f=i.toneMapping),u.layers.enableAll(),x.unshift(u,u.geometry,u.material,0,0,null)):E&&E.isTexture&&(l===void 0&&(l=new ge(new Cn(2,2),new nn({name:"BackgroundMaterial",uniforms:gi(dn.background.uniforms),vertexShader:dn.background.vertexShader,fragmentShader:dn.background.fragmentShader,side:Sn,depthTest:!1,depthWrite:!1,fog:!1,allowOverride:!1})),l.geometry.deleteAttribute("normal"),Object.defineProperty(l.material,"map",{get:function(){return this.uniforms.t2D.value}}),s.update(l)),l.material.uniforms.t2D.value=E,l.material.uniforms.backgroundIntensity.value=_.backgroundIntensity,l.material.toneMapped=$t.getTransfer(E.colorSpace)!==jt,E.matrixAutoUpdate===!0&&E.updateMatrix(),l.material.uniforms.uvTransform.value.copy(E.matrix),(h!==E||p!==E.version||f!==i.toneMapping)&&(l.material.needsUpdate=!0,h=E,p=E.version,f=i.toneMapping),l.layers.enableAll(),x.unshift(l,l.geometry,l.material,0,0,null))}function d(x,_){x.getRGB(Bo,tl(i)),n.buffers.color.setClear(Bo.r,Bo.g,Bo.b,_,o)}function g(){u!==void 0&&(u.geometry.dispose(),u.material.dispose(),u=void 0),l!==void 0&&(l.geometry.dispose(),l.material.dispose(),l=void 0)}return{getClearColor:function(){return a},setClearColor:function(x,_=1){a.set(x),c=_,d(a,c)},getClearAlpha:function(){return c},setClearAlpha:function(x){c=x,d(a,c)},render:v,addToRenderList:m,dispose:g}}function Fp(i,t){let e=i.getParameter(i.MAX_VERTEX_ATTRIBS),n={},s=p(null),r=s,o=!1;function a(S,R,N,L,z){let F=!1,B=h(L,N,R);r!==B&&(r=B,l(r.object)),F=f(S,L,N,z),F&&y(S,L,N,z),z!==null&&t.update(z,i.ELEMENT_ARRAY_BUFFER),(F||o)&&(o=!1,_(S,R,N,L),z!==null&&i.bindBuffer(i.ELEMENT_ARRAY_BUFFER,t.get(z).buffer))}function c(){return i.createVertexArray()}function l(S){return i.bindVertexArray(S)}function u(S){return i.deleteVertexArray(S)}function h(S,R,N){let L=N.wireframe===!0,z=n[S.id];z===void 0&&(z={},n[S.id]=z);let F=z[R.id];F===void 0&&(F={},z[R.id]=F);let B=F[L];return B===void 0&&(B=p(c()),F[L]=B),B}function p(S){let R=[],N=[],L=[];for(let z=0;z<e;z++)R[z]=0,N[z]=0,L[z]=0;return{geometry:null,program:null,wireframe:!1,newAttributes:R,enabledAttributes:N,attributeDivisors:L,object:S,attributes:{},index:null}}function f(S,R,N,L){let z=r.attributes,F=R.attributes,B=0,G=N.getAttributes();for(let H in G)if(G[H].location>=0){let Q=z[H],q=F[H];if(q===void 0&&(H==="instanceMatrix"&&S.instanceMatrix&&(q=S.instanceMatrix),H==="instanceColor"&&S.instanceColor&&(q=S.instanceColor)),Q===void 0||Q.attribute!==q||q&&Q.data!==q.data)return!0;B++}return r.attributesNum!==B||r.index!==L}function y(S,R,N,L){let z={},F=R.attributes,B=0,G=N.getAttributes();for(let H in G)if(G[H].location>=0){let Q=F[H];Q===void 0&&(H==="instanceMatrix"&&S.instanceMatrix&&(Q=S.instanceMatrix),H==="instanceColor"&&S.instanceColor&&(Q=S.instanceColor));let q={};q.attribute=Q,Q&&Q.data&&(q.data=Q.data),z[H]=q,B++}r.attributes=z,r.attributesNum=B,r.index=L}function v(){let S=r.newAttributes;for(let R=0,N=S.length;R<N;R++)S[R]=0}function m(S){d(S,0)}function d(S,R){let N=r.newAttributes,L=r.enabledAttributes,z=r.attributeDivisors;N[S]=1,L[S]===0&&(i.enableVertexAttribArray(S),L[S]=1),z[S]!==R&&(i.vertexAttribDivisor(S,R),z[S]=R)}function g(){let S=r.newAttributes,R=r.enabledAttributes;for(let N=0,L=R.length;N<L;N++)R[N]!==S[N]&&(i.disableVertexAttribArray(N),R[N]=0)}function x(S,R,N,L,z,F,B){B===!0?i.vertexAttribIPointer(S,R,N,z,F):i.vertexAttribPointer(S,R,N,L,z,F)}function _(S,R,N,L){v();let z=L.attributes,F=N.getAttributes(),B=R.defaultAttributeValues;for(let G in F){let H=F[G];if(H.location>=0){let it=z[G];if(it===void 0&&(G==="instanceMatrix"&&S.instanceMatrix&&(it=S.instanceMatrix),G==="instanceColor"&&S.instanceColor&&(it=S.instanceColor)),it!==void 0){let Q=it.normalized,q=it.itemSize,ut=t.get(it);if(ut===void 0)continue;let St=ut.buffer,Ft=ut.type,qt=ut.bytesPerElement,J=Ft===i.INT||Ft===i.UNSIGNED_INT||it.gpuType===io;if(it.isInterleavedBufferAttribute){let et=it.data,Mt=et.stride,Pt=it.offset;if(et.isInstancedInterleavedBuffer){for(let Et=0;Et<H.locationSize;Et++)d(H.location+Et,et.meshPerAttribute);S.isInstancedMesh!==!0&&L._maxInstanceCount===void 0&&(L._maxInstanceCount=et.meshPerAttribute*et.count)}else for(let Et=0;Et<H.locationSize;Et++)m(H.location+Et);i.bindBuffer(i.ARRAY_BUFFER,St);for(let Et=0;Et<H.locationSize;Et++)x(H.location+Et,q/H.locationSize,Ft,Q,Mt*qt,(Pt+q/H.locationSize*Et)*qt,J)}else{if(it.isInstancedBufferAttribute){for(let et=0;et<H.locationSize;et++)d(H.location+et,it.meshPerAttribute);S.isInstancedMesh!==!0&&L._maxInstanceCount===void 0&&(L._maxInstanceCount=it.meshPerAttribute*it.count)}else for(let et=0;et<H.locationSize;et++)m(H.location+et);i.bindBuffer(i.ARRAY_BUFFER,St);for(let et=0;et<H.locationSize;et++)x(H.location+et,q/H.locationSize,Ft,Q,q*qt,q/H.locationSize*et*qt,J)}}else if(B!==void 0){let Q=B[G];if(Q!==void 0)switch(Q.length){case 2:i.vertexAttrib2fv(H.location,Q);break;case 3:i.vertexAttrib3fv(H.location,Q);break;case 4:i.vertexAttrib4fv(H.location,Q);break;default:i.vertexAttrib1fv(H.location,Q)}}}}g()}function E(){I();for(let S in n){let R=n[S];for(let N in R){let L=R[N];for(let z in L)u(L[z].object),delete L[z];delete R[N]}delete n[S]}}function T(S){if(n[S.id]===void 0)return;let R=n[S.id];for(let N in R){let L=R[N];for(let z in L)u(L[z].object),delete L[z];delete R[N]}delete n[S.id]}function A(S){for(let R in n){let N=n[R];if(N[S.id]===void 0)continue;let L=N[S.id];for(let z in L)u(L[z].object),delete L[z];delete N[S.id]}}function I(){b(),o=!0,r!==s&&(r=s,l(r.object))}function b(){s.geometry=null,s.program=null,s.wireframe=!1}return{setup:a,reset:I,resetDefaultState:b,dispose:E,releaseStatesOfGeometry:T,releaseStatesOfProgram:A,initAttributes:v,enableAttribute:m,disableUnusedAttributes:g}}function Op(i,t,e){let n;function s(l){n=l}function r(l,u){i.drawArrays(n,l,u),e.update(u,n,1)}function o(l,u,h){h!==0&&(i.drawArraysInstanced(n,l,u,h),e.update(u,n,h))}function a(l,u,h){if(h===0)return;t.get("WEBGL_multi_draw").multiDrawArraysWEBGL(n,l,0,u,0,h);let f=0;for(let y=0;y<h;y++)f+=u[y];e.update(f,n,1)}function c(l,u,h,p){if(h===0)return;let f=t.get("WEBGL_multi_draw");if(f===null)for(let y=0;y<l.length;y++)o(l[y],u[y],p[y]);else{f.multiDrawArraysInstancedWEBGL(n,l,0,u,0,p,0,h);let y=0;for(let v=0;v<h;v++)y+=u[v]*p[v];e.update(y,n,1)}}this.setMode=s,this.render=r,this.renderInstances=o,this.renderMultiDraw=a,this.renderMultiDrawInstances=c}function Bp(i,t,e,n){let s;function r(){if(s!==void 0)return s;if(t.has("EXT_texture_filter_anisotropic")===!0){let A=t.get("EXT_texture_filter_anisotropic");s=i.getParameter(A.MAX_TEXTURE_MAX_ANISOTROPY_EXT)}else s=0;return s}function o(A){return!(A!==Ye&&n.convert(A)!==i.getParameter(i.IMPLEMENTATION_COLOR_READ_FORMAT))}function a(A){let I=A===qi&&(t.has("EXT_color_buffer_half_float")||t.has("EXT_color_buffer_float"));return!(A!==sn&&n.convert(A)!==i.getParameter(i.IMPLEMENTATION_COLOR_READ_TYPE)&&A!==un&&!I)}function c(A){if(A==="highp"){if(i.getShaderPrecisionFormat(i.VERTEX_SHADER,i.HIGH_FLOAT).precision>0&&i.getShaderPrecisionFormat(i.FRAGMENT_SHADER,i.HIGH_FLOAT).precision>0)return"highp";A="mediump"}return A==="mediump"&&i.getShaderPrecisionFormat(i.VERTEX_SHADER,i.MEDIUM_FLOAT).precision>0&&i.getShaderPrecisionFormat(i.FRAGMENT_SHADER,i.MEDIUM_FLOAT).precision>0?"mediump":"lowp"}let l=e.precision!==void 0?e.precision:"highp",u=c(l);u!==l&&(console.warn("THREE.WebGLRenderer:",l,"not supported, using",u,"instead."),l=u);let h=e.logarithmicDepthBuffer===!0,p=e.reversedDepthBuffer===!0&&t.has("EXT_clip_control"),f=i.getParameter(i.MAX_TEXTURE_IMAGE_UNITS),y=i.getParameter(i.MAX_VERTEX_TEXTURE_IMAGE_UNITS),v=i.getParameter(i.MAX_TEXTURE_SIZE),m=i.getParameter(i.MAX_CUBE_MAP_TEXTURE_SIZE),d=i.getParameter(i.MAX_VERTEX_ATTRIBS),g=i.getParameter(i.MAX_VERTEX_UNIFORM_VECTORS),x=i.getParameter(i.MAX_VARYING_VECTORS),_=i.getParameter(i.MAX_FRAGMENT_UNIFORM_VECTORS),E=y>0,T=i.getParameter(i.MAX_SAMPLES);return{isWebGL2:!0,getMaxAnisotropy:r,getMaxPrecision:c,textureFormatReadable:o,textureTypeReadable:a,precision:l,logarithmicDepthBuffer:h,reversedDepthBuffer:p,maxTextures:f,maxVertexTextures:y,maxTextureSize:v,maxCubemapSize:m,maxAttributes:d,maxVertexUniforms:g,maxVaryings:x,maxFragmentUniforms:_,vertexTextures:E,maxSamples:T}}function zp(i){let t=this,e=null,n=0,s=!1,r=!1,o=new an,a=new Ht,c={value:null,needsUpdate:!1};this.uniform=c,this.numPlanes=0,this.numIntersection=0,this.init=function(h,p){let f=h.length!==0||p||n!==0||s;return s=p,n=h.length,f},this.beginShadows=function(){r=!0,u(null)},this.endShadows=function(){r=!1},this.setGlobalState=function(h,p){e=u(h,p,0)},this.setState=function(h,p,f){let y=h.clippingPlanes,v=h.clipIntersection,m=h.clipShadows,d=i.get(h);if(!s||y===null||y.length===0||r&&!m)r?u(null):l();else{let g=r?0:n,x=g*4,_=d.clippingState||null;c.value=_,_=u(y,p,x,f);for(let E=0;E!==x;++E)_[E]=e[E];d.clippingState=_,this.numIntersection=v?this.numPlanes:0,this.numPlanes+=g}};function l(){c.value!==e&&(c.value=e,c.needsUpdate=n>0),t.numPlanes=n,t.numIntersection=0}function u(h,p,f,y){let v=h!==null?h.length:0,m=null;if(v!==0){if(m=c.value,y!==!0||m===null){let d=f+v*4,g=p.matrixWorldInverse;a.getNormalMatrix(g),(m===null||m.length<d)&&(m=new Float32Array(d));for(let x=0,_=f;x!==v;++x,_+=4)o.copy(h[x]).applyMatrix4(g,a),o.normal.toArray(m,_),m[_+3]=o.constant}c.value=m,c.needsUpdate=!0}return t.numPlanes=v,t.numIntersection=0,m}}function kp(i){let t=new WeakMap;function e(o,a){return a===to?o.mapping=pi:a===eo&&(o.mapping=mi),o}function n(o){if(o&&o.isTexture){let a=o.mapping;if(a===to||a===eo)if(t.has(o)){let c=t.get(o).texture;return e(c,o.mapping)}else{let c=o.image;if(c&&c.height>0){let l=new Cr(c.height);return l.fromEquirectangularTexture(i,o),t.set(o,l),o.addEventListener("dispose",s),e(l.texture,o.mapping)}else return null}}return o}function s(o){let a=o.target;a.removeEventListener("dispose",s);let c=t.get(a);c!==void 0&&(t.delete(a),c.dispose())}function r(){t=new WeakMap}return{get:n,dispose:r}}var Ki=4,Kc=[.125,.215,.35,.446,.526,.582],vi=20,rl=new Rn,Qc=new Xt,ol=null,al=0,ll=0,cl=!1,yi=(1+Math.sqrt(5))/2,$i=1/yi,jc=[new U(-yi,$i,0),new U(yi,$i,0),new U(-$i,0,yi),new U($i,0,yi),new U(0,yi,-$i),new U(0,yi,$i),new U(-1,1,-1),new U(1,1,-1),new U(-1,1,1),new U(1,1,1)],Vp=new U,Vo=class{constructor(t){this._renderer=t,this._pingPongRenderTarget=null,this._lodMax=0,this._cubeSize=0,this._lodPlanes=[],this._sizeLods=[],this._sigmas=[],this._blurMaterial=null,this._cubemapMaterial=null,this._equirectMaterial=null,this._compileMaterial(this._blurMaterial)}fromScene(t,e=0,n=.1,s=100,r={}){let{size:o=256,position:a=Vp}=r;ol=this._renderer.getRenderTarget(),al=this._renderer.getActiveCubeFace(),ll=this._renderer.getActiveMipmapLevel(),cl=this._renderer.xr.enabled,this._renderer.xr.enabled=!1,this._setSize(o);let c=this._allocateTargets();return c.depthBuffer=!0,this._sceneToCubeUV(t,n,s,c,a),e>0&&this._blur(c,0,0,e),this._applyPMREM(c),this._cleanup(c),c}fromEquirectangular(t,e=null){return this._fromTexture(t,e)}fromCubemap(t,e=null){return this._fromTexture(t,e)}compileCubemapShader(){this._cubemapMaterial===null&&(this._cubemapMaterial=nh(),this._compileMaterial(this._cubemapMaterial))}compileEquirectangularShader(){this._equirectMaterial===null&&(this._equirectMaterial=eh(),this._compileMaterial(this._equirectMaterial))}dispose(){this._dispose(),this._cubemapMaterial!==null&&this._cubemapMaterial.dispose(),this._equirectMaterial!==null&&this._equirectMaterial.dispose()}_setSize(t){this._lodMax=Math.floor(Math.log2(t)),this._cubeSize=Math.pow(2,this._lodMax)}_dispose(){this._blurMaterial!==null&&this._blurMaterial.dispose(),this._pingPongRenderTarget!==null&&this._pingPongRenderTarget.dispose();for(let t=0;t<this._lodPlanes.length;t++)this._lodPlanes[t].dispose()}_cleanup(t){this._renderer.setRenderTarget(ol,al,ll),this._renderer.xr.enabled=cl,t.scissorTest=!1,zo(t,0,0,t.width,t.height)}_fromTexture(t,e){t.mapping===pi||t.mapping===mi?this._setSize(t.image.length===0?16:t.image[0].width||t.image[0].image.width):this._setSize(t.image.width/4),ol=this._renderer.getRenderTarget(),al=this._renderer.getActiveCubeFace(),ll=this._renderer.getActiveMipmapLevel(),cl=this._renderer.xr.enabled,this._renderer.xr.enabled=!1;let n=e||this._allocateTargets();return this._textureToCubeUV(t,n),this._applyPMREM(n),this._cleanup(n),n}_allocateTargets(){let t=3*Math.max(this._cubeSize,112),e=4*this._cubeSize,n={magFilter:je,minFilter:je,generateMipmaps:!1,type:qi,format:Ye,colorSpace:ci,depthBuffer:!1},s=th(t,e,n);if(this._pingPongRenderTarget===null||this._pingPongRenderTarget.width!==t||this._pingPongRenderTarget.height!==e){this._pingPongRenderTarget!==null&&this._dispose(),this._pingPongRenderTarget=th(t,e,n);let{_lodMax:r}=this;({sizeLods:this._sizeLods,lodPlanes:this._lodPlanes,sigmas:this._sigmas}=Hp(r)),this._blurMaterial=Gp(r,t,e)}return s}_compileMaterial(t){let e=new ge(this._lodPlanes[0],t);this._renderer.compile(e,rl)}_sceneToCubeUV(t,e,n,s,r){let c=new Te(90,1,e,n),l=[1,-1,1,1,1,1],u=[1,1,1,-1,-1,-1],h=this._renderer,p=h.autoClear,f=h.toneMapping;h.getClearColor(Qc),h.toneMapping=Ln,h.autoClear=!1,h.state.buffers.depth.getReversed()&&(h.setRenderTarget(s),h.clearDepth(),h.setRenderTarget(null));let v=new Tn({name:"PMREM.Background",side:Re,depthWrite:!1,depthTest:!1}),m=new ge(new Xn,v),d=!1,g=t.background;g?g.isColor&&(v.color.copy(g),t.background=null,d=!0):(v.color.copy(Qc),d=!0);for(let x=0;x<6;x++){let _=x%3;_===0?(c.up.set(0,l[x],0),c.position.set(r.x,r.y,r.z),c.lookAt(r.x+u[x],r.y,r.z)):_===1?(c.up.set(0,0,l[x]),c.position.set(r.x,r.y,r.z),c.lookAt(r.x,r.y+u[x],r.z)):(c.up.set(0,l[x],0),c.position.set(r.x,r.y,r.z),c.lookAt(r.x,r.y,r.z+u[x]));let E=this._cubeSize;zo(s,_*E,x>2?E:0,E,E),h.setRenderTarget(s),d&&h.render(m,c),h.render(t,c)}m.geometry.dispose(),m.material.dispose(),h.toneMapping=f,h.autoClear=p,t.background=g}_textureToCubeUV(t,e){let n=this._renderer,s=t.mapping===pi||t.mapping===mi;s?(this._cubemapMaterial===null&&(this._cubemapMaterial=nh()),this._cubemapMaterial.uniforms.flipEnvMap.value=t.isRenderTargetTexture===!1?-1:1):this._equirectMaterial===null&&(this._equirectMaterial=eh());let r=s?this._cubemapMaterial:this._equirectMaterial,o=new ge(this._lodPlanes[0],r),a=r.uniforms;a.envMap.value=t;let c=this._cubeSize;zo(e,0,0,3*c,2*c),n.setRenderTarget(e),n.render(o,rl)}_applyPMREM(t){let e=this._renderer,n=e.autoClear;e.autoClear=!1;let s=this._lodPlanes.length;for(let r=1;r<s;r++){let o=Math.sqrt(this._sigmas[r]*this._sigmas[r]-this._sigmas[r-1]*this._sigmas[r-1]),a=jc[(s-r-1)%jc.length];this._blur(t,r-1,r,o,a)}e.autoClear=n}_blur(t,e,n,s,r){let o=this._pingPongRenderTarget;this._halfBlur(t,o,e,n,s,"latitudinal",r),this._halfBlur(o,t,n,n,s,"longitudinal",r)}_halfBlur(t,e,n,s,r,o,a){let c=this._renderer,l=this._blurMaterial;o!=="latitudinal"&&o!=="longitudinal"&&console.error("blur direction must be either latitudinal or longitudinal!");let u=3,h=new ge(this._lodPlanes[s],l),p=l.uniforms,f=this._sizeLods[n]-1,y=isFinite(r)?Math.PI/(2*f):2*Math.PI/(2*vi-1),v=r/y,m=isFinite(r)?1+Math.floor(u*v):vi;m>vi&&console.warn(`sigmaRadians, ${r}, is too large and will clip, as it requested ${m} samples when the maximum is set to ${vi}`);let d=[],g=0;for(let A=0;A<vi;++A){let I=A/v,b=Math.exp(-I*I/2);d.push(b),A===0?g+=b:A<m&&(g+=2*b)}for(let A=0;A<d.length;A++)d[A]=d[A]/g;p.envMap.value=t.texture,p.samples.value=m,p.weights.value=d,p.latitudinal.value=o==="latitudinal",a&&(p.poleAxis.value=a);let{_lodMax:x}=this;p.dTheta.value=y,p.mipInt.value=x-n;let _=this._sizeLods[s],E=3*_*(s>x-Ki?s-x+Ki:0),T=4*(this._cubeSize-_);zo(e,E,T,3*_,2*_),c.setRenderTarget(e),c.render(h,rl)}};function Hp(i){let t=[],e=[],n=[],s=i,r=i-Ki+1+Kc.length;for(let o=0;o<r;o++){let a=Math.pow(2,s);e.push(a);let c=1/a;o>i-Ki?c=Kc[o-i+Ki-1]:o===0&&(c=0),n.push(c);let l=1/(a-2),u=-l,h=1+l,p=[u,u,h,u,h,h,u,u,h,h,u,h],f=6,y=6,v=3,m=2,d=1,g=new Float32Array(v*y*f),x=new Float32Array(m*y*f),_=new Float32Array(d*y*f);for(let T=0;T<f;T++){let A=T%3*2/3-1,I=T>2?0:-1,b=[A,I,0,A+2/3,I,0,A+2/3,I+1,0,A,I,0,A+2/3,I+1,0,A,I+1,0];g.set(b,v*y*T),x.set(p,m*y*T);let S=[T,T,T,T,T,T];_.set(S,d*y*T)}let E=new qe;E.setAttribute("position",new Be(g,v)),E.setAttribute("uv",new Be(x,m)),E.setAttribute("faceIndex",new Be(_,d)),t.push(E),s>Ki&&s--}return{lodPlanes:t,sizeLods:e,sigmas:n}}function th(i,t,e){let n=new ln(i,t,e);return n.texture.mapping=Os,n.texture.name="PMREM.cubeUv",n.scissorTest=!0,n}function zo(i,t,e,n,s){i.viewport.set(t,e,n,s),i.scissor.set(t,e,n,s)}function Gp(i,t,e){let n=new Float32Array(vi),s=new U(0,1,0);return new nn({name:"SphericalGaussianBlur",defines:{n:vi,CUBEUV_TEXEL_WIDTH:1/t,CUBEUV_TEXEL_HEIGHT:1/e,CUBEUV_MAX_MIP:`${i}.0`},uniforms:{envMap:{value:null},samples:{value:1},weights:{value:n},latitudinal:{value:!1},dTheta:{value:0},mipInt:{value:0},poleAxis:{value:s}},vertexShader:yl(),fragmentShader:`

			precision mediump float;
			precision mediump int;

			varying vec3 vOutputDirection;

			uniform sampler2D envMap;
			uniform int samples;
			uniform float weights[ n ];
			uniform bool latitudinal;
			uniform float dTheta;
			uniform float mipInt;
			uniform vec3 poleAxis;

			#define ENVMAP_TYPE_CUBE_UV
			#include <cube_uv_reflection_fragment>

			vec3 getSample( float theta, vec3 axis ) {

				float cosTheta = cos( theta );
				// Rodrigues' axis-angle rotation
				vec3 sampleDirection = vOutputDirection * cosTheta
					+ cross( axis, vOutputDirection ) * sin( theta )
					+ axis * dot( axis, vOutputDirection ) * ( 1.0 - cosTheta );

				return bilinearCubeUV( envMap, sampleDirection, mipInt );

			}

			void main() {

				vec3 axis = latitudinal ? poleAxis : cross( poleAxis, vOutputDirection );

				if ( all( equal( axis, vec3( 0.0 ) ) ) ) {

					axis = vec3( vOutputDirection.z, 0.0, - vOutputDirection.x );

				}

				axis = normalize( axis );

				gl_FragColor = vec4( 0.0, 0.0, 0.0, 1.0 );
				gl_FragColor.rgb += weights[ 0 ] * getSample( 0.0, axis );

				for ( int i = 1; i < n; i++ ) {

					if ( i >= samples ) {

						break;

					}

					float theta = dTheta * float( i );
					gl_FragColor.rgb += weights[ i ] * getSample( -1.0 * theta, axis );
					gl_FragColor.rgb += weights[ i ] * getSample( theta, axis );

				}

			}
		`,blending:Pn,depthTest:!1,depthWrite:!1})}function eh(){return new nn({name:"EquirectangularToCubeUV",uniforms:{envMap:{value:null}},vertexShader:yl(),fragmentShader:`

			precision mediump float;
			precision mediump int;

			varying vec3 vOutputDirection;

			uniform sampler2D envMap;

			#include <common>

			void main() {

				vec3 outputDirection = normalize( vOutputDirection );
				vec2 uv = equirectUv( outputDirection );

				gl_FragColor = vec4( texture2D ( envMap, uv ).rgb, 1.0 );

			}
		`,blending:Pn,depthTest:!1,depthWrite:!1})}function nh(){return new nn({name:"CubemapToCubeUV",uniforms:{envMap:{value:null},flipEnvMap:{value:-1}},vertexShader:yl(),fragmentShader:`

			precision mediump float;
			precision mediump int;

			uniform float flipEnvMap;

			varying vec3 vOutputDirection;

			uniform samplerCube envMap;

			void main() {

				gl_FragColor = textureCube( envMap, vec3( flipEnvMap * vOutputDirection.x, vOutputDirection.yz ) );

			}
		`,blending:Pn,depthTest:!1,depthWrite:!1})}function yl(){return`

		precision mediump float;
		precision mediump int;

		attribute float faceIndex;

		varying vec3 vOutputDirection;

		// RH coordinate system; PMREM face-indexing convention
		vec3 getDirection( vec2 uv, float face ) {

			uv = 2.0 * uv - 1.0;

			vec3 direction = vec3( uv, 1.0 );

			if ( face == 0.0 ) {

				direction = direction.zyx; // ( 1, v, u ) pos x

			} else if ( face == 1.0 ) {

				direction = direction.xzy;
				direction.xz *= -1.0; // ( -u, 1, -v ) pos y

			} else if ( face == 2.0 ) {

				direction.x *= -1.0; // ( -u, v, 1 ) pos z

			} else if ( face == 3.0 ) {

				direction = direction.zyx;
				direction.xz *= -1.0; // ( -1, v, -u ) neg x

			} else if ( face == 4.0 ) {

				direction = direction.xzy;
				direction.xy *= -1.0; // ( -u, -1, v ) neg y

			} else if ( face == 5.0 ) {

				direction.z *= -1.0; // ( u, v, -1 ) neg z

			}

			return direction;

		}

		void main() {

			vOutputDirection = getDirection( uv, faceIndex );
			gl_Position = vec4( position, 1.0 );

		}
	`}function Wp(i){let t=new WeakMap,e=null;function n(a){if(a&&a.isTexture){let c=a.mapping,l=c===to||c===eo,u=c===pi||c===mi;if(l||u){let h=t.get(a),p=h!==void 0?h.texture.pmremVersion:0;if(a.isRenderTargetTexture&&a.pmremVersion!==p)return e===null&&(e=new Vo(i)),h=l?e.fromEquirectangular(a,h):e.fromCubemap(a,h),h.texture.pmremVersion=a.pmremVersion,t.set(a,h),h.texture;if(h!==void 0)return h.texture;{let f=a.image;return l&&f&&f.height>0||u&&f&&s(f)?(e===null&&(e=new Vo(i)),h=l?e.fromEquirectangular(a):e.fromCubemap(a),h.texture.pmremVersion=a.pmremVersion,t.set(a,h),a.addEventListener("dispose",r),h.texture):null}}}return a}function s(a){let c=0,l=6;for(let u=0;u<l;u++)a[u]!==void 0&&c++;return c===l}function r(a){let c=a.target;c.removeEventListener("dispose",r);let l=t.get(c);l!==void 0&&(t.delete(c),l.dispose())}function o(){t=new WeakMap,e!==null&&(e.dispose(),e=null)}return{get:n,dispose:o}}function Xp(i){let t={};function e(n){if(t[n]!==void 0)return t[n];let s;switch(n){case"WEBGL_depth_texture":s=i.getExtension("WEBGL_depth_texture")||i.getExtension("MOZ_WEBGL_depth_texture")||i.getExtension("WEBKIT_WEBGL_depth_texture");break;case"EXT_texture_filter_anisotropic":s=i.getExtension("EXT_texture_filter_anisotropic")||i.getExtension("MOZ_EXT_texture_filter_anisotropic")||i.getExtension("WEBKIT_EXT_texture_filter_anisotropic");break;case"WEBGL_compressed_texture_s3tc":s=i.getExtension("WEBGL_compressed_texture_s3tc")||i.getExtension("MOZ_WEBGL_compressed_texture_s3tc")||i.getExtension("WEBKIT_WEBGL_compressed_texture_s3tc");break;case"WEBGL_compressed_texture_pvrtc":s=i.getExtension("WEBGL_compressed_texture_pvrtc")||i.getExtension("WEBKIT_WEBGL_compressed_texture_pvrtc");break;default:s=i.getExtension(n)}return t[n]=s,s}return{has:function(n){return e(n)!==null},init:function(){e("EXT_color_buffer_float"),e("WEBGL_clip_cull_distance"),e("OES_texture_float_linear"),e("EXT_color_buffer_half_float"),e("WEBGL_multisampled_render_to_texture"),e("WEBGL_render_shared_exponent")},get:function(n){let s=e(n);return s===null&&Oi("THREE.WebGLRenderer: "+n+" extension not supported."),s}}}function qp(i,t,e,n){let s={},r=new WeakMap;function o(h){let p=h.target;p.index!==null&&t.remove(p.index);for(let y in p.attributes)t.remove(p.attributes[y]);p.removeEventListener("dispose",o),delete s[p.id];let f=r.get(p);f&&(t.remove(f),r.delete(p)),n.releaseStatesOfGeometry(p),p.isInstancedBufferGeometry===!0&&delete p._maxInstanceCount,e.memory.geometries--}function a(h,p){return s[p.id]===!0||(p.addEventListener("dispose",o),s[p.id]=!0,e.memory.geometries++),p}function c(h){let p=h.attributes;for(let f in p)t.update(p[f],i.ARRAY_BUFFER)}function l(h){let p=[],f=h.index,y=h.attributes.position,v=0;if(f!==null){let g=f.array;v=f.version;for(let x=0,_=g.length;x<_;x+=3){let E=g[x+0],T=g[x+1],A=g[x+2];p.push(E,T,T,A,A,E)}}else if(y!==void 0){let g=y.array;v=y.version;for(let x=0,_=g.length/3-1;x<_;x+=3){let E=x+0,T=x+1,A=x+2;p.push(E,T,T,A,A,E)}}else return;let m=new(ja(p)?ys:xs)(p,1);m.version=v;let d=r.get(h);d&&t.remove(d),r.set(h,m)}function u(h){let p=r.get(h);if(p){let f=h.index;f!==null&&p.version<f.version&&l(h)}else l(h);return r.get(h)}return{get:a,update:c,getWireframeAttribute:u}}function Yp(i,t,e){let n;function s(p){n=p}let r,o;function a(p){r=p.type,o=p.bytesPerElement}function c(p,f){i.drawElements(n,f,r,p*o),e.update(f,n,1)}function l(p,f,y){y!==0&&(i.drawElementsInstanced(n,f,r,p*o,y),e.update(f,n,y))}function u(p,f,y){if(y===0)return;t.get("WEBGL_multi_draw").multiDrawElementsWEBGL(n,f,0,r,p,0,y);let m=0;for(let d=0;d<y;d++)m+=f[d];e.update(m,n,1)}function h(p,f,y,v){if(y===0)return;let m=t.get("WEBGL_multi_draw");if(m===null)for(let d=0;d<p.length;d++)l(p[d]/o,f[d],v[d]);else{m.multiDrawElementsInstancedWEBGL(n,f,0,r,p,0,v,0,y);let d=0;for(let g=0;g<y;g++)d+=f[g]*v[g];e.update(d,n,1)}}this.setMode=s,this.setIndex=a,this.render=c,this.renderInstances=l,this.renderMultiDraw=u,this.renderMultiDrawInstances=h}function Zp(i){let t={geometries:0,textures:0},e={frame:0,calls:0,triangles:0,points:0,lines:0};function n(r,o,a){switch(e.calls++,o){case i.TRIANGLES:e.triangles+=a*(r/3);break;case i.LINES:e.lines+=a*(r/2);break;case i.LINE_STRIP:e.lines+=a*(r-1);break;case i.LINE_LOOP:e.lines+=a*r;break;case i.POINTS:e.points+=a*r;break;default:console.error("THREE.WebGLInfo: Unknown draw mode:",o);break}}function s(){e.calls=0,e.triangles=0,e.points=0,e.lines=0}return{memory:t,render:e,programs:null,autoReset:!0,reset:s,update:n}}function Jp(i,t,e){let n=new WeakMap,s=new de;function r(o,a,c){let l=o.morphTargetInfluences,u=a.morphAttributes.position||a.morphAttributes.normal||a.morphAttributes.color,h=u!==void 0?u.length:0,p=n.get(a);if(p===void 0||p.count!==h){let b=function(){A.dispose(),n.delete(a),a.removeEventListener("dispose",b)};p!==void 0&&p.texture.dispose();let f=a.morphAttributes.position!==void 0,y=a.morphAttributes.normal!==void 0,v=a.morphAttributes.color!==void 0,m=a.morphAttributes.position||[],d=a.morphAttributes.normal||[],g=a.morphAttributes.color||[],x=0;f===!0&&(x=1),y===!0&&(x=2),v===!0&&(x=3);let _=a.attributes.position.count*x,E=1;_>t.maxTextureSize&&(E=Math.ceil(_/t.maxTextureSize),_=t.maxTextureSize);let T=new Float32Array(_*E*4*h),A=new gs(T,_,E,h);A.type=un,A.needsUpdate=!0;let I=x*4;for(let S=0;S<h;S++){let R=m[S],N=d[S],L=g[S],z=_*E*4*S;for(let F=0;F<R.count;F++){let B=F*I;f===!0&&(s.fromBufferAttribute(R,F),T[z+B+0]=s.x,T[z+B+1]=s.y,T[z+B+2]=s.z,T[z+B+3]=0),y===!0&&(s.fromBufferAttribute(N,F),T[z+B+4]=s.x,T[z+B+5]=s.y,T[z+B+6]=s.z,T[z+B+7]=0),v===!0&&(s.fromBufferAttribute(L,F),T[z+B+8]=s.x,T[z+B+9]=s.y,T[z+B+10]=s.z,T[z+B+11]=L.itemSize===4?s.w:1)}}p={count:h,texture:A,size:new gt(_,E)},n.set(a,p),a.addEventListener("dispose",b)}if(o.isInstancedMesh===!0&&o.morphTexture!==null)c.getUniforms().setValue(i,"morphTexture",o.morphTexture,e);else{let f=0;for(let v=0;v<l.length;v++)f+=l[v];let y=a.morphTargetsRelative?1:1-f;c.getUniforms().setValue(i,"morphTargetBaseInfluence",y),c.getUniforms().setValue(i,"morphTargetInfluences",l)}c.getUniforms().setValue(i,"morphTargetsTexture",p.texture,e),c.getUniforms().setValue(i,"morphTargetsTextureSize",p.size)}return{update:r}}function $p(i,t,e,n){let s=new WeakMap;function r(c){let l=n.render.frame,u=c.geometry,h=t.get(c,u);if(s.get(h)!==l&&(t.update(h),s.set(h,l)),c.isInstancedMesh&&(c.hasEventListener("dispose",a)===!1&&c.addEventListener("dispose",a),s.get(c)!==l&&(e.update(c.instanceMatrix,i.ARRAY_BUFFER),c.instanceColor!==null&&e.update(c.instanceColor,i.ARRAY_BUFFER),s.set(c,l))),c.isSkinnedMesh){let p=c.skeleton;s.get(p)!==l&&(p.update(),s.set(p,l))}return h}function o(){s=new WeakMap}function a(c){let l=c.target;l.removeEventListener("dispose",a),e.remove(l.instanceMatrix),l.instanceColor!==null&&e.remove(l.instanceColor)}return{update:r,dispose:o}}var Mh=new Le,ih=new Ss(1,1),Sh=new gs,bh=new wr,Th=new Ms,sh=[],rh=[],oh=new Float32Array(16),ah=new Float32Array(9),lh=new Float32Array(4);function ts(i,t,e){let n=i[0];if(n<=0||n>0)return i;let s=t*e,r=sh[s];if(r===void 0&&(r=new Float32Array(s),sh[s]=r),t!==0){n.toArray(r,0);for(let o=1,a=0;o!==t;++o)a+=e,i[o].toArray(r,a)}return r}function _e(i,t){if(i.length!==t.length)return!1;for(let e=0,n=i.length;e<n;e++)if(i[e]!==t[e])return!1;return!0}function xe(i,t){for(let e=0,n=t.length;e<n;e++)i[e]=t[e]}function Ho(i,t){let e=rh[t];e===void 0&&(e=new Int32Array(t),rh[t]=e);for(let n=0;n!==t;++n)e[n]=i.allocateTextureUnit();return e}function Kp(i,t){let e=this.cache;e[0]!==t&&(i.uniform1f(this.addr,t),e[0]=t)}function Qp(i,t){let e=this.cache;if(t.x!==void 0)(e[0]!==t.x||e[1]!==t.y)&&(i.uniform2f(this.addr,t.x,t.y),e[0]=t.x,e[1]=t.y);else{if(_e(e,t))return;i.uniform2fv(this.addr,t),xe(e,t)}}function jp(i,t){let e=this.cache;if(t.x!==void 0)(e[0]!==t.x||e[1]!==t.y||e[2]!==t.z)&&(i.uniform3f(this.addr,t.x,t.y,t.z),e[0]=t.x,e[1]=t.y,e[2]=t.z);else if(t.r!==void 0)(e[0]!==t.r||e[1]!==t.g||e[2]!==t.b)&&(i.uniform3f(this.addr,t.r,t.g,t.b),e[0]=t.r,e[1]=t.g,e[2]=t.b);else{if(_e(e,t))return;i.uniform3fv(this.addr,t),xe(e,t)}}function tm(i,t){let e=this.cache;if(t.x!==void 0)(e[0]!==t.x||e[1]!==t.y||e[2]!==t.z||e[3]!==t.w)&&(i.uniform4f(this.addr,t.x,t.y,t.z,t.w),e[0]=t.x,e[1]=t.y,e[2]=t.z,e[3]=t.w);else{if(_e(e,t))return;i.uniform4fv(this.addr,t),xe(e,t)}}function em(i,t){let e=this.cache,n=t.elements;if(n===void 0){if(_e(e,t))return;i.uniformMatrix2fv(this.addr,!1,t),xe(e,t)}else{if(_e(e,n))return;lh.set(n),i.uniformMatrix2fv(this.addr,!1,lh),xe(e,n)}}function nm(i,t){let e=this.cache,n=t.elements;if(n===void 0){if(_e(e,t))return;i.uniformMatrix3fv(this.addr,!1,t),xe(e,t)}else{if(_e(e,n))return;ah.set(n),i.uniformMatrix3fv(this.addr,!1,ah),xe(e,n)}}function im(i,t){let e=this.cache,n=t.elements;if(n===void 0){if(_e(e,t))return;i.uniformMatrix4fv(this.addr,!1,t),xe(e,t)}else{if(_e(e,n))return;oh.set(n),i.uniformMatrix4fv(this.addr,!1,oh),xe(e,n)}}function sm(i,t){let e=this.cache;e[0]!==t&&(i.uniform1i(this.addr,t),e[0]=t)}function rm(i,t){let e=this.cache;if(t.x!==void 0)(e[0]!==t.x||e[1]!==t.y)&&(i.uniform2i(this.addr,t.x,t.y),e[0]=t.x,e[1]=t.y);else{if(_e(e,t))return;i.uniform2iv(this.addr,t),xe(e,t)}}function om(i,t){let e=this.cache;if(t.x!==void 0)(e[0]!==t.x||e[1]!==t.y||e[2]!==t.z)&&(i.uniform3i(this.addr,t.x,t.y,t.z),e[0]=t.x,e[1]=t.y,e[2]=t.z);else{if(_e(e,t))return;i.uniform3iv(this.addr,t),xe(e,t)}}function am(i,t){let e=this.cache;if(t.x!==void 0)(e[0]!==t.x||e[1]!==t.y||e[2]!==t.z||e[3]!==t.w)&&(i.uniform4i(this.addr,t.x,t.y,t.z,t.w),e[0]=t.x,e[1]=t.y,e[2]=t.z,e[3]=t.w);else{if(_e(e,t))return;i.uniform4iv(this.addr,t),xe(e,t)}}function lm(i,t){let e=this.cache;e[0]!==t&&(i.uniform1ui(this.addr,t),e[0]=t)}function cm(i,t){let e=this.cache;if(t.x!==void 0)(e[0]!==t.x||e[1]!==t.y)&&(i.uniform2ui(this.addr,t.x,t.y),e[0]=t.x,e[1]=t.y);else{if(_e(e,t))return;i.uniform2uiv(this.addr,t),xe(e,t)}}function hm(i,t){let e=this.cache;if(t.x!==void 0)(e[0]!==t.x||e[1]!==t.y||e[2]!==t.z)&&(i.uniform3ui(this.addr,t.x,t.y,t.z),e[0]=t.x,e[1]=t.y,e[2]=t.z);else{if(_e(e,t))return;i.uniform3uiv(this.addr,t),xe(e,t)}}function um(i,t){let e=this.cache;if(t.x!==void 0)(e[0]!==t.x||e[1]!==t.y||e[2]!==t.z||e[3]!==t.w)&&(i.uniform4ui(this.addr,t.x,t.y,t.z,t.w),e[0]=t.x,e[1]=t.y,e[2]=t.z,e[3]=t.w);else{if(_e(e,t))return;i.uniform4uiv(this.addr,t),xe(e,t)}}function dm(i,t,e){let n=this.cache,s=e.allocateTextureUnit();n[0]!==s&&(i.uniform1i(this.addr,s),n[0]=s);let r;this.type===i.SAMPLER_2D_SHADOW?(ih.compareFunction=Ka,r=ih):r=Mh,e.setTexture2D(t||r,s)}function fm(i,t,e){let n=this.cache,s=e.allocateTextureUnit();n[0]!==s&&(i.uniform1i(this.addr,s),n[0]=s),e.setTexture3D(t||bh,s)}function pm(i,t,e){let n=this.cache,s=e.allocateTextureUnit();n[0]!==s&&(i.uniform1i(this.addr,s),n[0]=s),e.setTextureCube(t||Th,s)}function mm(i,t,e){let n=this.cache,s=e.allocateTextureUnit();n[0]!==s&&(i.uniform1i(this.addr,s),n[0]=s),e.setTexture2DArray(t||Sh,s)}function gm(i){switch(i){case 5126:return Kp;case 35664:return Qp;case 35665:return jp;case 35666:return tm;case 35674:return em;case 35675:return nm;case 35676:return im;case 5124:case 35670:return sm;case 35667:case 35671:return rm;case 35668:case 35672:return om;case 35669:case 35673:return am;case 5125:return lm;case 36294:return cm;case 36295:return hm;case 36296:return um;case 35678:case 36198:case 36298:case 36306:case 35682:return dm;case 35679:case 36299:case 36307:return fm;case 35680:case 36300:case 36308:case 36293:return pm;case 36289:case 36303:case 36311:case 36292:return mm}}function _m(i,t){i.uniform1fv(this.addr,t)}function xm(i,t){let e=ts(t,this.size,2);i.uniform2fv(this.addr,e)}function ym(i,t){let e=ts(t,this.size,3);i.uniform3fv(this.addr,e)}function vm(i,t){let e=ts(t,this.size,4);i.uniform4fv(this.addr,e)}function Mm(i,t){let e=ts(t,this.size,4);i.uniformMatrix2fv(this.addr,!1,e)}function Sm(i,t){let e=ts(t,this.size,9);i.uniformMatrix3fv(this.addr,!1,e)}function bm(i,t){let e=ts(t,this.size,16);i.uniformMatrix4fv(this.addr,!1,e)}function Tm(i,t){i.uniform1iv(this.addr,t)}function Em(i,t){i.uniform2iv(this.addr,t)}function wm(i,t){i.uniform3iv(this.addr,t)}function Am(i,t){i.uniform4iv(this.addr,t)}function Cm(i,t){i.uniform1uiv(this.addr,t)}function Rm(i,t){i.uniform2uiv(this.addr,t)}function Im(i,t){i.uniform3uiv(this.addr,t)}function Pm(i,t){i.uniform4uiv(this.addr,t)}function Lm(i,t,e){let n=this.cache,s=t.length,r=Ho(e,s);_e(n,r)||(i.uniform1iv(this.addr,r),xe(n,r));for(let o=0;o!==s;++o)e.setTexture2D(t[o]||Mh,r[o])}function Dm(i,t,e){let n=this.cache,s=t.length,r=Ho(e,s);_e(n,r)||(i.uniform1iv(this.addr,r),xe(n,r));for(let o=0;o!==s;++o)e.setTexture3D(t[o]||bh,r[o])}function Um(i,t,e){let n=this.cache,s=t.length,r=Ho(e,s);_e(n,r)||(i.uniform1iv(this.addr,r),xe(n,r));for(let o=0;o!==s;++o)e.setTextureCube(t[o]||Th,r[o])}function Nm(i,t,e){let n=this.cache,s=t.length,r=Ho(e,s);_e(n,r)||(i.uniform1iv(this.addr,r),xe(n,r));for(let o=0;o!==s;++o)e.setTexture2DArray(t[o]||Sh,r[o])}function Fm(i){switch(i){case 5126:return _m;case 35664:return xm;case 35665:return ym;case 35666:return vm;case 35674:return Mm;case 35675:return Sm;case 35676:return bm;case 5124:case 35670:return Tm;case 35667:case 35671:return Em;case 35668:case 35672:return wm;case 35669:case 35673:return Am;case 5125:return Cm;case 36294:return Rm;case 36295:return Im;case 36296:return Pm;case 35678:case 36198:case 36298:case 36306:case 35682:return Lm;case 35679:case 36299:case 36307:return Dm;case 35680:case 36300:case 36308:case 36293:return Um;case 36289:case 36303:case 36311:case 36292:return Nm}}var ul=class{constructor(t,e,n){this.id=t,this.addr=n,this.cache=[],this.type=e.type,this.setValue=gm(e.type)}},dl=class{constructor(t,e,n){this.id=t,this.addr=n,this.cache=[],this.type=e.type,this.size=e.size,this.setValue=Fm(e.type)}},fl=class{constructor(t){this.id=t,this.seq=[],this.map={}}setValue(t,e,n){let s=this.seq;for(let r=0,o=s.length;r!==o;++r){let a=s[r];a.setValue(t,e[a.id],n)}}},hl=/(\w+)(\])?(\[|\.)?/g;function ch(i,t){i.seq.push(t),i.map[t.id]=t}function Om(i,t,e){let n=i.name,s=n.length;for(hl.lastIndex=0;;){let r=hl.exec(n),o=hl.lastIndex,a=r[1],c=r[2]==="]",l=r[3];if(c&&(a=a|0),l===void 0||l==="["&&o+2===s){ch(e,l===void 0?new ul(a,i,t):new dl(a,i,t));break}else{let h=e.map[a];h===void 0&&(h=new fl(a),ch(e,h)),e=h}}}var Qi=class{constructor(t,e){this.seq=[],this.map={};let n=t.getProgramParameter(e,t.ACTIVE_UNIFORMS);for(let s=0;s<n;++s){let r=t.getActiveUniform(e,s),o=t.getUniformLocation(e,r.name);Om(r,o,this)}}setValue(t,e,n,s){let r=this.map[e];r!==void 0&&r.setValue(t,n,s)}setOptional(t,e,n){let s=e[n];s!==void 0&&this.setValue(t,n,s)}static upload(t,e,n,s){for(let r=0,o=e.length;r!==o;++r){let a=e[r],c=n[a.id];c.needsUpdate!==!1&&a.setValue(t,c.value,s)}}static seqWithValue(t,e){let n=[];for(let s=0,r=t.length;s!==r;++s){let o=t[s];o.id in e&&n.push(o)}return n}};function hh(i,t,e){let n=i.createShader(t);return i.shaderSource(n,e),i.compileShader(n),n}var Bm=37297,zm=0;function km(i,t){let e=i.split(`
`),n=[],s=Math.max(t-6,0),r=Math.min(t+6,e.length);for(let o=s;o<r;o++){let a=o+1;n.push(`${a===t?">":" "} ${a}: ${e[o]}`)}return n.join(`
`)}var uh=new Ht;function Vm(i){$t._getMatrix(uh,$t.workingColorSpace,i);let t=`mat3( ${uh.elements.map(e=>e.toFixed(4))} )`;switch($t.getTransfer(i)){case fs:return[t,"LinearTransferOETF"];case jt:return[t,"sRGBTransferOETF"];default:return console.warn("THREE.WebGLProgram: Unsupported color space: ",i),[t,"LinearTransferOETF"]}}function dh(i,t,e){let n=i.getShaderParameter(t,i.COMPILE_STATUS),r=(i.getShaderInfoLog(t)||"").trim();if(n&&r==="")return"";let o=/ERROR: 0:(\d+)/.exec(r);if(o){let a=parseInt(o[1]);return e.toUpperCase()+`

`+r+`

`+km(i.getShaderSource(t),a)}else return r}function Hm(i,t){let e=Vm(t);return[`vec4 ${i}( vec4 value ) {`,`	return ${e[1]}( vec4( value.rgb * ${e[0]}, value.a ) );`,"}"].join(`
`)}function Gm(i,t){let e;switch(t){case Tc:e="Linear";break;case Ec:e="Reinhard";break;case wc:e="Cineon";break;case Ac:e="ACESFilmic";break;case Rc:e="AgX";break;case Ic:e="Neutral";break;case Cc:e="Custom";break;default:console.warn("THREE.WebGLProgram: Unsupported toneMapping:",t),e="Linear"}return"vec3 "+i+"( vec3 color ) { return "+e+"ToneMapping( color ); }"}var ko=new U;function Wm(){$t.getLuminanceCoefficients(ko);let i=ko.x.toFixed(4),t=ko.y.toFixed(4),e=ko.z.toFixed(4);return["float luminance( const in vec3 rgb ) {",`	const vec3 weights = vec3( ${i}, ${t}, ${e} );`,"	return dot( weights, rgb );","}"].join(`
`)}function Xm(i){return[i.extensionClipCullDistance?"#extension GL_ANGLE_clip_cull_distance : require":"",i.extensionMultiDraw?"#extension GL_ANGLE_multi_draw : require":""].filter(Gs).join(`
`)}function qm(i){let t=[];for(let e in i){let n=i[e];n!==!1&&t.push("#define "+e+" "+n)}return t.join(`
`)}function Ym(i,t){let e={},n=i.getProgramParameter(t,i.ACTIVE_ATTRIBUTES);for(let s=0;s<n;s++){let r=i.getActiveAttrib(t,s),o=r.name,a=1;r.type===i.FLOAT_MAT2&&(a=2),r.type===i.FLOAT_MAT3&&(a=3),r.type===i.FLOAT_MAT4&&(a=4),e[o]={type:r.type,location:i.getAttribLocation(t,o),locationSize:a}}return e}function Gs(i){return i!==""}function fh(i,t){let e=t.numSpotLightShadows+t.numSpotLightMaps-t.numSpotLightShadowsWithMaps;return i.replace(/NUM_DIR_LIGHTS/g,t.numDirLights).replace(/NUM_SPOT_LIGHTS/g,t.numSpotLights).replace(/NUM_SPOT_LIGHT_MAPS/g,t.numSpotLightMaps).replace(/NUM_SPOT_LIGHT_COORDS/g,e).replace(/NUM_RECT_AREA_LIGHTS/g,t.numRectAreaLights).replace(/NUM_POINT_LIGHTS/g,t.numPointLights).replace(/NUM_HEMI_LIGHTS/g,t.numHemiLights).replace(/NUM_DIR_LIGHT_SHADOWS/g,t.numDirLightShadows).replace(/NUM_SPOT_LIGHT_SHADOWS_WITH_MAPS/g,t.numSpotLightShadowsWithMaps).replace(/NUM_SPOT_LIGHT_SHADOWS/g,t.numSpotLightShadows).replace(/NUM_POINT_LIGHT_SHADOWS/g,t.numPointLightShadows)}function ph(i,t){return i.replace(/NUM_CLIPPING_PLANES/g,t.numClippingPlanes).replace(/UNION_CLIPPING_PLANES/g,t.numClippingPlanes-t.numClipIntersection)}var Zm=/^[ \t]*#include +<([\w\d./]+)>/gm;function pl(i){return i.replace(Zm,$m)}var Jm=new Map;function $m(i,t){let e=Wt[t];if(e===void 0){let n=Jm.get(t);if(n!==void 0)e=Wt[n],console.warn('THREE.WebGLRenderer: Shader chunk "%s" has been deprecated. Use "%s" instead.',t,n);else throw new Error("Can not resolve #include <"+t+">")}return pl(e)}var Km=/#pragma unroll_loop_start\s+for\s*\(\s*int\s+i\s*=\s*(\d+)\s*;\s*i\s*<\s*(\d+)\s*;\s*i\s*\+\+\s*\)\s*{([\s\S]+?)}\s+#pragma unroll_loop_end/g;function mh(i){return i.replace(Km,Qm)}function Qm(i,t,e,n){let s="";for(let r=parseInt(t);r<parseInt(e);r++)s+=n.replace(/\[\s*i\s*\]/g,"[ "+r+" ]").replace(/UNROLLED_LOOP_INDEX/g,r);return s}function gh(i){let t=`precision ${i.precision} float;
	precision ${i.precision} int;
	precision ${i.precision} sampler2D;
	precision ${i.precision} samplerCube;
	precision ${i.precision} sampler3D;
	precision ${i.precision} sampler2DArray;
	precision ${i.precision} sampler2DShadow;
	precision ${i.precision} samplerCubeShadow;
	precision ${i.precision} sampler2DArrayShadow;
	precision ${i.precision} isampler2D;
	precision ${i.precision} isampler3D;
	precision ${i.precision} isamplerCube;
	precision ${i.precision} isampler2DArray;
	precision ${i.precision} usampler2D;
	precision ${i.precision} usampler3D;
	precision ${i.precision} usamplerCube;
	precision ${i.precision} usampler2DArray;
	`;return i.precision==="highp"?t+=`
#define HIGH_PRECISION`:i.precision==="mediump"?t+=`
#define MEDIUM_PRECISION`:i.precision==="lowp"&&(t+=`
#define LOW_PRECISION`),t}function jm(i){let t="SHADOWMAP_TYPE_BASIC";return i.shadowMapType===Fa?t="SHADOWMAP_TYPE_PCF":i.shadowMapType===ic?t="SHADOWMAP_TYPE_PCF_SOFT":i.shadowMapType===cn&&(t="SHADOWMAP_TYPE_VSM"),t}function tg(i){let t="ENVMAP_TYPE_CUBE";if(i.envMap)switch(i.envMapMode){case pi:case mi:t="ENVMAP_TYPE_CUBE";break;case Os:t="ENVMAP_TYPE_CUBE_UV";break}return t}function eg(i){let t="ENVMAP_MODE_REFLECTION";return i.envMap&&i.envMapMode===mi&&(t="ENVMAP_MODE_REFRACTION"),t}function ng(i){let t="ENVMAP_BLENDING_NONE";if(i.envMap)switch(i.combine){case ka:t="ENVMAP_BLENDING_MULTIPLY";break;case Sc:t="ENVMAP_BLENDING_MIX";break;case bc:t="ENVMAP_BLENDING_ADD";break}return t}function ig(i){let t=i.envMapCubeUVHeight;if(t===null)return null;let e=Math.log2(t)-2,n=1/t;return{texelWidth:1/(3*Math.max(Math.pow(2,e),112)),texelHeight:n,maxMip:e}}function sg(i,t,e,n){let s=i.getContext(),r=e.defines,o=e.vertexShader,a=e.fragmentShader,c=jm(e),l=tg(e),u=eg(e),h=ng(e),p=ig(e),f=Xm(e),y=qm(r),v=s.createProgram(),m,d,g=e.glslVersion?"#version "+e.glslVersion+`
`:"";e.isRawShaderMaterial?(m=["#define SHADER_TYPE "+e.shaderType,"#define SHADER_NAME "+e.shaderName,y].filter(Gs).join(`
`),m.length>0&&(m+=`
`),d=["#define SHADER_TYPE "+e.shaderType,"#define SHADER_NAME "+e.shaderName,y].filter(Gs).join(`
`),d.length>0&&(d+=`
`)):(m=[gh(e),"#define SHADER_TYPE "+e.shaderType,"#define SHADER_NAME "+e.shaderName,y,e.extensionClipCullDistance?"#define USE_CLIP_DISTANCE":"",e.batching?"#define USE_BATCHING":"",e.batchingColor?"#define USE_BATCHING_COLOR":"",e.instancing?"#define USE_INSTANCING":"",e.instancingColor?"#define USE_INSTANCING_COLOR":"",e.instancingMorph?"#define USE_INSTANCING_MORPH":"",e.useFog&&e.fog?"#define USE_FOG":"",e.useFog&&e.fogExp2?"#define FOG_EXP2":"",e.map?"#define USE_MAP":"",e.envMap?"#define USE_ENVMAP":"",e.envMap?"#define "+u:"",e.lightMap?"#define USE_LIGHTMAP":"",e.aoMap?"#define USE_AOMAP":"",e.bumpMap?"#define USE_BUMPMAP":"",e.normalMap?"#define USE_NORMALMAP":"",e.normalMapObjectSpace?"#define USE_NORMALMAP_OBJECTSPACE":"",e.normalMapTangentSpace?"#define USE_NORMALMAP_TANGENTSPACE":"",e.displacementMap?"#define USE_DISPLACEMENTMAP":"",e.emissiveMap?"#define USE_EMISSIVEMAP":"",e.anisotropy?"#define USE_ANISOTROPY":"",e.anisotropyMap?"#define USE_ANISOTROPYMAP":"",e.clearcoatMap?"#define USE_CLEARCOATMAP":"",e.clearcoatRoughnessMap?"#define USE_CLEARCOAT_ROUGHNESSMAP":"",e.clearcoatNormalMap?"#define USE_CLEARCOAT_NORMALMAP":"",e.iridescenceMap?"#define USE_IRIDESCENCEMAP":"",e.iridescenceThicknessMap?"#define USE_IRIDESCENCE_THICKNESSMAP":"",e.specularMap?"#define USE_SPECULARMAP":"",e.specularColorMap?"#define USE_SPECULAR_COLORMAP":"",e.specularIntensityMap?"#define USE_SPECULAR_INTENSITYMAP":"",e.roughnessMap?"#define USE_ROUGHNESSMAP":"",e.metalnessMap?"#define USE_METALNESSMAP":"",e.alphaMap?"#define USE_ALPHAMAP":"",e.alphaHash?"#define USE_ALPHAHASH":"",e.transmission?"#define USE_TRANSMISSION":"",e.transmissionMap?"#define USE_TRANSMISSIONMAP":"",e.thicknessMap?"#define USE_THICKNESSMAP":"",e.sheenColorMap?"#define USE_SHEEN_COLORMAP":"",e.sheenRoughnessMap?"#define USE_SHEEN_ROUGHNESSMAP":"",e.mapUv?"#define MAP_UV "+e.mapUv:"",e.alphaMapUv?"#define ALPHAMAP_UV "+e.alphaMapUv:"",e.lightMapUv?"#define LIGHTMAP_UV "+e.lightMapUv:"",e.aoMapUv?"#define AOMAP_UV "+e.aoMapUv:"",e.emissiveMapUv?"#define EMISSIVEMAP_UV "+e.emissiveMapUv:"",e.bumpMapUv?"#define BUMPMAP_UV "+e.bumpMapUv:"",e.normalMapUv?"#define NORMALMAP_UV "+e.normalMapUv:"",e.displacementMapUv?"#define DISPLACEMENTMAP_UV "+e.displacementMapUv:"",e.metalnessMapUv?"#define METALNESSMAP_UV "+e.metalnessMapUv:"",e.roughnessMapUv?"#define ROUGHNESSMAP_UV "+e.roughnessMapUv:"",e.anisotropyMapUv?"#define ANISOTROPYMAP_UV "+e.anisotropyMapUv:"",e.clearcoatMapUv?"#define CLEARCOATMAP_UV "+e.clearcoatMapUv:"",e.clearcoatNormalMapUv?"#define CLEARCOAT_NORMALMAP_UV "+e.clearcoatNormalMapUv:"",e.clearcoatRoughnessMapUv?"#define CLEARCOAT_ROUGHNESSMAP_UV "+e.clearcoatRoughnessMapUv:"",e.iridescenceMapUv?"#define IRIDESCENCEMAP_UV "+e.iridescenceMapUv:"",e.iridescenceThicknessMapUv?"#define IRIDESCENCE_THICKNESSMAP_UV "+e.iridescenceThicknessMapUv:"",e.sheenColorMapUv?"#define SHEEN_COLORMAP_UV "+e.sheenColorMapUv:"",e.sheenRoughnessMapUv?"#define SHEEN_ROUGHNESSMAP_UV "+e.sheenRoughnessMapUv:"",e.specularMapUv?"#define SPECULARMAP_UV "+e.specularMapUv:"",e.specularColorMapUv?"#define SPECULAR_COLORMAP_UV "+e.specularColorMapUv:"",e.specularIntensityMapUv?"#define SPECULAR_INTENSITYMAP_UV "+e.specularIntensityMapUv:"",e.transmissionMapUv?"#define TRANSMISSIONMAP_UV "+e.transmissionMapUv:"",e.thicknessMapUv?"#define THICKNESSMAP_UV "+e.thicknessMapUv:"",e.vertexTangents&&e.flatShading===!1?"#define USE_TANGENT":"",e.vertexColors?"#define USE_COLOR":"",e.vertexAlphas?"#define USE_COLOR_ALPHA":"",e.vertexUv1s?"#define USE_UV1":"",e.vertexUv2s?"#define USE_UV2":"",e.vertexUv3s?"#define USE_UV3":"",e.pointsUvs?"#define USE_POINTS_UV":"",e.flatShading?"#define FLAT_SHADED":"",e.skinning?"#define USE_SKINNING":"",e.morphTargets?"#define USE_MORPHTARGETS":"",e.morphNormals&&e.flatShading===!1?"#define USE_MORPHNORMALS":"",e.morphColors?"#define USE_MORPHCOLORS":"",e.morphTargetsCount>0?"#define MORPHTARGETS_TEXTURE_STRIDE "+e.morphTextureStride:"",e.morphTargetsCount>0?"#define MORPHTARGETS_COUNT "+e.morphTargetsCount:"",e.doubleSided?"#define DOUBLE_SIDED":"",e.flipSided?"#define FLIP_SIDED":"",e.shadowMapEnabled?"#define USE_SHADOWMAP":"",e.shadowMapEnabled?"#define "+c:"",e.sizeAttenuation?"#define USE_SIZEATTENUATION":"",e.numLightProbes>0?"#define USE_LIGHT_PROBES":"",e.logarithmicDepthBuffer?"#define USE_LOGARITHMIC_DEPTH_BUFFER":"",e.reversedDepthBuffer?"#define USE_REVERSED_DEPTH_BUFFER":"","uniform mat4 modelMatrix;","uniform mat4 modelViewMatrix;","uniform mat4 projectionMatrix;","uniform mat4 viewMatrix;","uniform mat3 normalMatrix;","uniform vec3 cameraPosition;","uniform bool isOrthographic;","#ifdef USE_INSTANCING","	attribute mat4 instanceMatrix;","#endif","#ifdef USE_INSTANCING_COLOR","	attribute vec3 instanceColor;","#endif","#ifdef USE_INSTANCING_MORPH","	uniform sampler2D morphTexture;","#endif","attribute vec3 position;","attribute vec3 normal;","attribute vec2 uv;","#ifdef USE_UV1","	attribute vec2 uv1;","#endif","#ifdef USE_UV2","	attribute vec2 uv2;","#endif","#ifdef USE_UV3","	attribute vec2 uv3;","#endif","#ifdef USE_TANGENT","	attribute vec4 tangent;","#endif","#if defined( USE_COLOR_ALPHA )","	attribute vec4 color;","#elif defined( USE_COLOR )","	attribute vec3 color;","#endif","#ifdef USE_SKINNING","	attribute vec4 skinIndex;","	attribute vec4 skinWeight;","#endif",`
`].filter(Gs).join(`
`),d=[gh(e),"#define SHADER_TYPE "+e.shaderType,"#define SHADER_NAME "+e.shaderName,y,e.useFog&&e.fog?"#define USE_FOG":"",e.useFog&&e.fogExp2?"#define FOG_EXP2":"",e.alphaToCoverage?"#define ALPHA_TO_COVERAGE":"",e.map?"#define USE_MAP":"",e.matcap?"#define USE_MATCAP":"",e.envMap?"#define USE_ENVMAP":"",e.envMap?"#define "+l:"",e.envMap?"#define "+u:"",e.envMap?"#define "+h:"",p?"#define CUBEUV_TEXEL_WIDTH "+p.texelWidth:"",p?"#define CUBEUV_TEXEL_HEIGHT "+p.texelHeight:"",p?"#define CUBEUV_MAX_MIP "+p.maxMip+".0":"",e.lightMap?"#define USE_LIGHTMAP":"",e.aoMap?"#define USE_AOMAP":"",e.bumpMap?"#define USE_BUMPMAP":"",e.normalMap?"#define USE_NORMALMAP":"",e.normalMapObjectSpace?"#define USE_NORMALMAP_OBJECTSPACE":"",e.normalMapTangentSpace?"#define USE_NORMALMAP_TANGENTSPACE":"",e.emissiveMap?"#define USE_EMISSIVEMAP":"",e.anisotropy?"#define USE_ANISOTROPY":"",e.anisotropyMap?"#define USE_ANISOTROPYMAP":"",e.clearcoat?"#define USE_CLEARCOAT":"",e.clearcoatMap?"#define USE_CLEARCOATMAP":"",e.clearcoatRoughnessMap?"#define USE_CLEARCOAT_ROUGHNESSMAP":"",e.clearcoatNormalMap?"#define USE_CLEARCOAT_NORMALMAP":"",e.dispersion?"#define USE_DISPERSION":"",e.iridescence?"#define USE_IRIDESCENCE":"",e.iridescenceMap?"#define USE_IRIDESCENCEMAP":"",e.iridescenceThicknessMap?"#define USE_IRIDESCENCE_THICKNESSMAP":"",e.specularMap?"#define USE_SPECULARMAP":"",e.specularColorMap?"#define USE_SPECULAR_COLORMAP":"",e.specularIntensityMap?"#define USE_SPECULAR_INTENSITYMAP":"",e.roughnessMap?"#define USE_ROUGHNESSMAP":"",e.metalnessMap?"#define USE_METALNESSMAP":"",e.alphaMap?"#define USE_ALPHAMAP":"",e.alphaTest?"#define USE_ALPHATEST":"",e.alphaHash?"#define USE_ALPHAHASH":"",e.sheen?"#define USE_SHEEN":"",e.sheenColorMap?"#define USE_SHEEN_COLORMAP":"",e.sheenRoughnessMap?"#define USE_SHEEN_ROUGHNESSMAP":"",e.transmission?"#define USE_TRANSMISSION":"",e.transmissionMap?"#define USE_TRANSMISSIONMAP":"",e.thicknessMap?"#define USE_THICKNESSMAP":"",e.vertexTangents&&e.flatShading===!1?"#define USE_TANGENT":"",e.vertexColors||e.instancingColor||e.batchingColor?"#define USE_COLOR":"",e.vertexAlphas?"#define USE_COLOR_ALPHA":"",e.vertexUv1s?"#define USE_UV1":"",e.vertexUv2s?"#define USE_UV2":"",e.vertexUv3s?"#define USE_UV3":"",e.pointsUvs?"#define USE_POINTS_UV":"",e.gradientMap?"#define USE_GRADIENTMAP":"",e.flatShading?"#define FLAT_SHADED":"",e.doubleSided?"#define DOUBLE_SIDED":"",e.flipSided?"#define FLIP_SIDED":"",e.shadowMapEnabled?"#define USE_SHADOWMAP":"",e.shadowMapEnabled?"#define "+c:"",e.premultipliedAlpha?"#define PREMULTIPLIED_ALPHA":"",e.numLightProbes>0?"#define USE_LIGHT_PROBES":"",e.decodeVideoTexture?"#define DECODE_VIDEO_TEXTURE":"",e.decodeVideoTextureEmissive?"#define DECODE_VIDEO_TEXTURE_EMISSIVE":"",e.logarithmicDepthBuffer?"#define USE_LOGARITHMIC_DEPTH_BUFFER":"",e.reversedDepthBuffer?"#define USE_REVERSED_DEPTH_BUFFER":"","uniform mat4 viewMatrix;","uniform vec3 cameraPosition;","uniform bool isOrthographic;",e.toneMapping!==Ln?"#define TONE_MAPPING":"",e.toneMapping!==Ln?Wt.tonemapping_pars_fragment:"",e.toneMapping!==Ln?Gm("toneMapping",e.toneMapping):"",e.dithering?"#define DITHERING":"",e.opaque?"#define OPAQUE":"",Wt.colorspace_pars_fragment,Hm("linearToOutputTexel",e.outputColorSpace),Wm(),e.useDepthPacking?"#define DEPTH_PACKING "+e.depthPacking:"",`
`].filter(Gs).join(`
`)),o=pl(o),o=fh(o,e),o=ph(o,e),a=pl(a),a=fh(a,e),a=ph(a,e),o=mh(o),a=mh(a),e.isRawShaderMaterial!==!0&&(g=`#version 300 es
`,m=[f,"#define attribute in","#define varying out","#define texture2D texture"].join(`
`)+`
`+m,d=["#define varying in",e.glslVersion===Qa?"":"layout(location = 0) out highp vec4 pc_fragColor;",e.glslVersion===Qa?"":"#define gl_FragColor pc_fragColor","#define gl_FragDepthEXT gl_FragDepth","#define texture2D texture","#define textureCube texture","#define texture2DProj textureProj","#define texture2DLodEXT textureLod","#define texture2DProjLodEXT textureProjLod","#define textureCubeLodEXT textureLod","#define texture2DGradEXT textureGrad","#define texture2DProjGradEXT textureProjGrad","#define textureCubeGradEXT textureGrad"].join(`
`)+`
`+d);let x=g+m+o,_=g+d+a,E=hh(s,s.VERTEX_SHADER,x),T=hh(s,s.FRAGMENT_SHADER,_);s.attachShader(v,E),s.attachShader(v,T),e.index0AttributeName!==void 0?s.bindAttribLocation(v,0,e.index0AttributeName):e.morphTargets===!0&&s.bindAttribLocation(v,0,"position"),s.linkProgram(v);function A(R){if(i.debug.checkShaderErrors){let N=s.getProgramInfoLog(v)||"",L=s.getShaderInfoLog(E)||"",z=s.getShaderInfoLog(T)||"",F=N.trim(),B=L.trim(),G=z.trim(),H=!0,it=!0;if(s.getProgramParameter(v,s.LINK_STATUS)===!1)if(H=!1,typeof i.debug.onShaderError=="function")i.debug.onShaderError(s,v,E,T);else{let Q=dh(s,E,"vertex"),q=dh(s,T,"fragment");console.error("THREE.WebGLProgram: Shader Error "+s.getError()+" - VALIDATE_STATUS "+s.getProgramParameter(v,s.VALIDATE_STATUS)+`

Material Name: `+R.name+`
Material Type: `+R.type+`

Program Info Log: `+F+`
`+Q+`
`+q)}else F!==""?console.warn("THREE.WebGLProgram: Program Info Log:",F):(B===""||G==="")&&(it=!1);it&&(R.diagnostics={runnable:H,programLog:F,vertexShader:{log:B,prefix:m},fragmentShader:{log:G,prefix:d}})}s.deleteShader(E),s.deleteShader(T),I=new Qi(s,v),b=Ym(s,v)}let I;this.getUniforms=function(){return I===void 0&&A(this),I};let b;this.getAttributes=function(){return b===void 0&&A(this),b};let S=e.rendererExtensionParallelShaderCompile===!1;return this.isReady=function(){return S===!1&&(S=s.getProgramParameter(v,Bm)),S},this.destroy=function(){n.releaseStatesOfProgram(this),s.deleteProgram(v),this.program=void 0},this.type=e.shaderType,this.name=e.shaderName,this.id=zm++,this.cacheKey=t,this.usedTimes=1,this.program=v,this.vertexShader=E,this.fragmentShader=T,this}var rg=0,ml=class{constructor(){this.shaderCache=new Map,this.materialCache=new Map}update(t){let e=t.vertexShader,n=t.fragmentShader,s=this._getShaderStage(e),r=this._getShaderStage(n),o=this._getShaderCacheForMaterial(t);return o.has(s)===!1&&(o.add(s),s.usedTimes++),o.has(r)===!1&&(o.add(r),r.usedTimes++),this}remove(t){let e=this.materialCache.get(t);for(let n of e)n.usedTimes--,n.usedTimes===0&&this.shaderCache.delete(n.code);return this.materialCache.delete(t),this}getVertexShaderID(t){return this._getShaderStage(t.vertexShader).id}getFragmentShaderID(t){return this._getShaderStage(t.fragmentShader).id}dispose(){this.shaderCache.clear(),this.materialCache.clear()}_getShaderCacheForMaterial(t){let e=this.materialCache,n=e.get(t);return n===void 0&&(n=new Set,e.set(t,n)),n}_getShaderStage(t){let e=this.shaderCache,n=e.get(t);return n===void 0&&(n=new gl(t),e.set(t,n)),n}},gl=class{constructor(t){this.id=rg++,this.code=t,this.usedTimes=0}};function og(i,t,e,n,s,r,o){let a=new ki,c=new ml,l=new Set,u=[],h=s.logarithmicDepthBuffer,p=s.vertexTextures,f=s.precision,y={MeshDepthMaterial:"depth",MeshDistanceMaterial:"distanceRGBA",MeshNormalMaterial:"normal",MeshBasicMaterial:"basic",MeshLambertMaterial:"lambert",MeshPhongMaterial:"phong",MeshToonMaterial:"toon",MeshStandardMaterial:"physical",MeshPhysicalMaterial:"physical",MeshMatcapMaterial:"matcap",LineBasicMaterial:"basic",LineDashedMaterial:"dashed",PointsMaterial:"points",ShadowMaterial:"shadow",SpriteMaterial:"sprite"};function v(b){return l.add(b),b===0?"uv":`uv${b}`}function m(b,S,R,N,L){let z=N.fog,F=L.geometry,B=b.isMeshStandardMaterial?N.environment:null,G=(b.isMeshStandardMaterial?e:t).get(b.envMap||B),H=G&&G.mapping===Os?G.image.height:null,it=y[b.type];b.precision!==null&&(f=s.getMaxPrecision(b.precision),f!==b.precision&&console.warn("THREE.WebGLProgram.getParameters:",b.precision,"not supported, using",f,"instead."));let Q=F.morphAttributes.position||F.morphAttributes.normal||F.morphAttributes.color,q=Q!==void 0?Q.length:0,ut=0;F.morphAttributes.position!==void 0&&(ut=1),F.morphAttributes.normal!==void 0&&(ut=2),F.morphAttributes.color!==void 0&&(ut=3);let St,Ft,qt,J;if(it){let Qt=dn[it];St=Qt.vertexShader,Ft=Qt.fragmentShader}else St=b.vertexShader,Ft=b.fragmentShader,c.update(b),qt=c.getVertexShaderID(b),J=c.getFragmentShaderID(b);let et=i.getRenderTarget(),Mt=i.state.buffers.depth.getReversed(),Pt=L.isInstancedMesh===!0,Et=L.isBatchedMesh===!0,Zt=!!b.map,ie=!!b.matcap,P=!!G,st=!!b.aoMap,j=!!b.lightMap,K=!!b.bumpMap,$=!!b.normalMap,dt=!!b.displacementMap,rt=!!b.emissiveMap,ft=!!b.metalnessMap,kt=!!b.roughnessMap,zt=b.anisotropy>0,C=b.clearcoat>0,M=b.dispersion>0,V=b.iridescence>0,Y=b.sheen>0,nt=b.transmission>0,Z=zt&&!!b.anisotropyMap,Rt=C&&!!b.clearcoatMap,ht=C&&!!b.clearcoatNormalMap,wt=C&&!!b.clearcoatRoughnessMap,At=V&&!!b.iridescenceMap,ot=V&&!!b.iridescenceThicknessMap,yt=Y&&!!b.sheenColorMap,Ot=Y&&!!b.sheenRoughnessMap,It=!!b.specularMap,_t=!!b.specularColorMap,Gt=!!b.specularIntensityMap,D=nt&&!!b.transmissionMap,ct=nt&&!!b.thicknessMap,pt=!!b.gradientMap,bt=!!b.alphaMap,at=b.alphaTest>0,tt=!!b.alphaHash,Ct=!!b.extensions,Vt=Ln;b.toneMapped&&(et===null||et.isXRRenderTarget===!0)&&(Vt=i.toneMapping);let se={shaderID:it,shaderType:b.type,shaderName:b.name,vertexShader:St,fragmentShader:Ft,defines:b.defines,customVertexShaderID:qt,customFragmentShaderID:J,isRawShaderMaterial:b.isRawShaderMaterial===!0,glslVersion:b.glslVersion,precision:f,batching:Et,batchingColor:Et&&L._colorsTexture!==null,instancing:Pt,instancingColor:Pt&&L.instanceColor!==null,instancingMorph:Pt&&L.morphTexture!==null,supportsVertexTextures:p,outputColorSpace:et===null?i.outputColorSpace:et.isXRRenderTarget===!0?et.texture.colorSpace:ci,alphaToCoverage:!!b.alphaToCoverage,map:Zt,matcap:ie,envMap:P,envMapMode:P&&G.mapping,envMapCubeUVHeight:H,aoMap:st,lightMap:j,bumpMap:K,normalMap:$,displacementMap:p&&dt,emissiveMap:rt,normalMapObjectSpace:$&&b.normalMapType===Uc,normalMapTangentSpace:$&&b.normalMapType===$a,metalnessMap:ft,roughnessMap:kt,anisotropy:zt,anisotropyMap:Z,clearcoat:C,clearcoatMap:Rt,clearcoatNormalMap:ht,clearcoatRoughnessMap:wt,dispersion:M,iridescence:V,iridescenceMap:At,iridescenceThicknessMap:ot,sheen:Y,sheenColorMap:yt,sheenRoughnessMap:Ot,specularMap:It,specularColorMap:_t,specularIntensityMap:Gt,transmission:nt,transmissionMap:D,thicknessMap:ct,gradientMap:pt,opaque:b.transparent===!1&&b.blending===ai&&b.alphaToCoverage===!1,alphaMap:bt,alphaTest:at,alphaHash:tt,combine:b.combine,mapUv:Zt&&v(b.map.channel),aoMapUv:st&&v(b.aoMap.channel),lightMapUv:j&&v(b.lightMap.channel),bumpMapUv:K&&v(b.bumpMap.channel),normalMapUv:$&&v(b.normalMap.channel),displacementMapUv:dt&&v(b.displacementMap.channel),emissiveMapUv:rt&&v(b.emissiveMap.channel),metalnessMapUv:ft&&v(b.metalnessMap.channel),roughnessMapUv:kt&&v(b.roughnessMap.channel),anisotropyMapUv:Z&&v(b.anisotropyMap.channel),clearcoatMapUv:Rt&&v(b.clearcoatMap.channel),clearcoatNormalMapUv:ht&&v(b.clearcoatNormalMap.channel),clearcoatRoughnessMapUv:wt&&v(b.clearcoatRoughnessMap.channel),iridescenceMapUv:At&&v(b.iridescenceMap.channel),iridescenceThicknessMapUv:ot&&v(b.iridescenceThicknessMap.channel),sheenColorMapUv:yt&&v(b.sheenColorMap.channel),sheenRoughnessMapUv:Ot&&v(b.sheenRoughnessMap.channel),specularMapUv:It&&v(b.specularMap.channel),specularColorMapUv:_t&&v(b.specularColorMap.channel),specularIntensityMapUv:Gt&&v(b.specularIntensityMap.channel),transmissionMapUv:D&&v(b.transmissionMap.channel),thicknessMapUv:ct&&v(b.thicknessMap.channel),alphaMapUv:bt&&v(b.alphaMap.channel),vertexTangents:!!F.attributes.tangent&&($||zt),vertexColors:b.vertexColors,vertexAlphas:b.vertexColors===!0&&!!F.attributes.color&&F.attributes.color.itemSize===4,pointsUvs:L.isPoints===!0&&!!F.attributes.uv&&(Zt||bt),fog:!!z,useFog:b.fog===!0,fogExp2:!!z&&z.isFogExp2,flatShading:b.flatShading===!0&&b.wireframe===!1,sizeAttenuation:b.sizeAttenuation===!0,logarithmicDepthBuffer:h,reversedDepthBuffer:Mt,skinning:L.isSkinnedMesh===!0,morphTargets:F.morphAttributes.position!==void 0,morphNormals:F.morphAttributes.normal!==void 0,morphColors:F.morphAttributes.color!==void 0,morphTargetsCount:q,morphTextureStride:ut,numDirLights:S.directional.length,numPointLights:S.point.length,numSpotLights:S.spot.length,numSpotLightMaps:S.spotLightMap.length,numRectAreaLights:S.rectArea.length,numHemiLights:S.hemi.length,numDirLightShadows:S.directionalShadowMap.length,numPointLightShadows:S.pointShadowMap.length,numSpotLightShadows:S.spotShadowMap.length,numSpotLightShadowsWithMaps:S.numSpotLightShadowsWithMaps,numLightProbes:S.numLightProbes,numClippingPlanes:o.numPlanes,numClipIntersection:o.numIntersection,dithering:b.dithering,shadowMapEnabled:i.shadowMap.enabled&&R.length>0,shadowMapType:i.shadowMap.type,toneMapping:Vt,decodeVideoTexture:Zt&&b.map.isVideoTexture===!0&&$t.getTransfer(b.map.colorSpace)===jt,decodeVideoTextureEmissive:rt&&b.emissiveMap.isVideoTexture===!0&&$t.getTransfer(b.emissiveMap.colorSpace)===jt,premultipliedAlpha:b.premultipliedAlpha,doubleSided:b.side===hn,flipSided:b.side===Re,useDepthPacking:b.depthPacking>=0,depthPacking:b.depthPacking||0,index0AttributeName:b.index0AttributeName,extensionClipCullDistance:Ct&&b.extensions.clipCullDistance===!0&&n.has("WEBGL_clip_cull_distance"),extensionMultiDraw:(Ct&&b.extensions.multiDraw===!0||Et)&&n.has("WEBGL_multi_draw"),rendererExtensionParallelShaderCompile:n.has("KHR_parallel_shader_compile"),customProgramCacheKey:b.customProgramCacheKey()};return se.vertexUv1s=l.has(1),se.vertexUv2s=l.has(2),se.vertexUv3s=l.has(3),l.clear(),se}function d(b){let S=[];if(b.shaderID?S.push(b.shaderID):(S.push(b.customVertexShaderID),S.push(b.customFragmentShaderID)),b.defines!==void 0)for(let R in b.defines)S.push(R),S.push(b.defines[R]);return b.isRawShaderMaterial===!1&&(g(S,b),x(S,b),S.push(i.outputColorSpace)),S.push(b.customProgramCacheKey),S.join()}function g(b,S){b.push(S.precision),b.push(S.outputColorSpace),b.push(S.envMapMode),b.push(S.envMapCubeUVHeight),b.push(S.mapUv),b.push(S.alphaMapUv),b.push(S.lightMapUv),b.push(S.aoMapUv),b.push(S.bumpMapUv),b.push(S.normalMapUv),b.push(S.displacementMapUv),b.push(S.emissiveMapUv),b.push(S.metalnessMapUv),b.push(S.roughnessMapUv),b.push(S.anisotropyMapUv),b.push(S.clearcoatMapUv),b.push(S.clearcoatNormalMapUv),b.push(S.clearcoatRoughnessMapUv),b.push(S.iridescenceMapUv),b.push(S.iridescenceThicknessMapUv),b.push(S.sheenColorMapUv),b.push(S.sheenRoughnessMapUv),b.push(S.specularMapUv),b.push(S.specularColorMapUv),b.push(S.specularIntensityMapUv),b.push(S.transmissionMapUv),b.push(S.thicknessMapUv),b.push(S.combine),b.push(S.fogExp2),b.push(S.sizeAttenuation),b.push(S.morphTargetsCount),b.push(S.morphAttributeCount),b.push(S.numDirLights),b.push(S.numPointLights),b.push(S.numSpotLights),b.push(S.numSpotLightMaps),b.push(S.numHemiLights),b.push(S.numRectAreaLights),b.push(S.numDirLightShadows),b.push(S.numPointLightShadows),b.push(S.numSpotLightShadows),b.push(S.numSpotLightShadowsWithMaps),b.push(S.numLightProbes),b.push(S.shadowMapType),b.push(S.toneMapping),b.push(S.numClippingPlanes),b.push(S.numClipIntersection),b.push(S.depthPacking)}function x(b,S){a.disableAll(),S.supportsVertexTextures&&a.enable(0),S.instancing&&a.enable(1),S.instancingColor&&a.enable(2),S.instancingMorph&&a.enable(3),S.matcap&&a.enable(4),S.envMap&&a.enable(5),S.normalMapObjectSpace&&a.enable(6),S.normalMapTangentSpace&&a.enable(7),S.clearcoat&&a.enable(8),S.iridescence&&a.enable(9),S.alphaTest&&a.enable(10),S.vertexColors&&a.enable(11),S.vertexAlphas&&a.enable(12),S.vertexUv1s&&a.enable(13),S.vertexUv2s&&a.enable(14),S.vertexUv3s&&a.enable(15),S.vertexTangents&&a.enable(16),S.anisotropy&&a.enable(17),S.alphaHash&&a.enable(18),S.batching&&a.enable(19),S.dispersion&&a.enable(20),S.batchingColor&&a.enable(21),S.gradientMap&&a.enable(22),b.push(a.mask),a.disableAll(),S.fog&&a.enable(0),S.useFog&&a.enable(1),S.flatShading&&a.enable(2),S.logarithmicDepthBuffer&&a.enable(3),S.reversedDepthBuffer&&a.enable(4),S.skinning&&a.enable(5),S.morphTargets&&a.enable(6),S.morphNormals&&a.enable(7),S.morphColors&&a.enable(8),S.premultipliedAlpha&&a.enable(9),S.shadowMapEnabled&&a.enable(10),S.doubleSided&&a.enable(11),S.flipSided&&a.enable(12),S.useDepthPacking&&a.enable(13),S.dithering&&a.enable(14),S.transmission&&a.enable(15),S.sheen&&a.enable(16),S.opaque&&a.enable(17),S.pointsUvs&&a.enable(18),S.decodeVideoTexture&&a.enable(19),S.decodeVideoTextureEmissive&&a.enable(20),S.alphaToCoverage&&a.enable(21),b.push(a.mask)}function _(b){let S=y[b.type],R;if(S){let N=dn[S];R=Xc.clone(N.uniforms)}else R=b.uniforms;return R}function E(b,S){let R;for(let N=0,L=u.length;N<L;N++){let z=u[N];if(z.cacheKey===S){R=z,++R.usedTimes;break}}return R===void 0&&(R=new sg(i,S,b,r),u.push(R)),R}function T(b){if(--b.usedTimes===0){let S=u.indexOf(b);u[S]=u[u.length-1],u.pop(),b.destroy()}}function A(b){c.remove(b)}function I(){c.dispose()}return{getParameters:m,getProgramCacheKey:d,getUniforms:_,acquireProgram:E,releaseProgram:T,releaseShaderCache:A,programs:u,dispose:I}}function ag(){let i=new WeakMap;function t(o){return i.has(o)}function e(o){let a=i.get(o);return a===void 0&&(a={},i.set(o,a)),a}function n(o){i.delete(o)}function s(o,a,c){i.get(o)[a]=c}function r(){i=new WeakMap}return{has:t,get:e,remove:n,update:s,dispose:r}}function lg(i,t){return i.groupOrder!==t.groupOrder?i.groupOrder-t.groupOrder:i.renderOrder!==t.renderOrder?i.renderOrder-t.renderOrder:i.material.id!==t.material.id?i.material.id-t.material.id:i.z!==t.z?i.z-t.z:i.id-t.id}function _h(i,t){return i.groupOrder!==t.groupOrder?i.groupOrder-t.groupOrder:i.renderOrder!==t.renderOrder?i.renderOrder-t.renderOrder:i.z!==t.z?t.z-i.z:i.id-t.id}function xh(){let i=[],t=0,e=[],n=[],s=[];function r(){t=0,e.length=0,n.length=0,s.length=0}function o(h,p,f,y,v,m){let d=i[t];return d===void 0?(d={id:h.id,object:h,geometry:p,material:f,groupOrder:y,renderOrder:h.renderOrder,z:v,group:m},i[t]=d):(d.id=h.id,d.object=h,d.geometry=p,d.material=f,d.groupOrder=y,d.renderOrder=h.renderOrder,d.z=v,d.group=m),t++,d}function a(h,p,f,y,v,m){let d=o(h,p,f,y,v,m);f.transmission>0?n.push(d):f.transparent===!0?s.push(d):e.push(d)}function c(h,p,f,y,v,m){let d=o(h,p,f,y,v,m);f.transmission>0?n.unshift(d):f.transparent===!0?s.unshift(d):e.unshift(d)}function l(h,p){e.length>1&&e.sort(h||lg),n.length>1&&n.sort(p||_h),s.length>1&&s.sort(p||_h)}function u(){for(let h=t,p=i.length;h<p;h++){let f=i[h];if(f.id===null)break;f.id=null,f.object=null,f.geometry=null,f.material=null,f.group=null}}return{opaque:e,transmissive:n,transparent:s,init:r,push:a,unshift:c,finish:u,sort:l}}function cg(){let i=new WeakMap;function t(n,s){let r=i.get(n),o;return r===void 0?(o=new xh,i.set(n,[o])):s>=r.length?(o=new xh,r.push(o)):o=r[s],o}function e(){i=new WeakMap}return{get:t,dispose:e}}function hg(){let i={};return{get:function(t){if(i[t.id]!==void 0)return i[t.id];let e;switch(t.type){case"DirectionalLight":e={direction:new U,color:new Xt};break;case"SpotLight":e={position:new U,direction:new U,color:new Xt,distance:0,coneCos:0,penumbraCos:0,decay:0};break;case"PointLight":e={position:new U,color:new Xt,distance:0,decay:0};break;case"HemisphereLight":e={direction:new U,skyColor:new Xt,groundColor:new Xt};break;case"RectAreaLight":e={color:new Xt,position:new U,halfWidth:new U,halfHeight:new U};break}return i[t.id]=e,e}}}function ug(){let i={};return{get:function(t){if(i[t.id]!==void 0)return i[t.id];let e;switch(t.type){case"DirectionalLight":e={shadowIntensity:1,shadowBias:0,shadowNormalBias:0,shadowRadius:1,shadowMapSize:new gt};break;case"SpotLight":e={shadowIntensity:1,shadowBias:0,shadowNormalBias:0,shadowRadius:1,shadowMapSize:new gt};break;case"PointLight":e={shadowIntensity:1,shadowBias:0,shadowNormalBias:0,shadowRadius:1,shadowMapSize:new gt,shadowCameraNear:1,shadowCameraFar:1e3};break}return i[t.id]=e,e}}}var dg=0;function fg(i,t){return(t.castShadow?2:0)-(i.castShadow?2:0)+(t.map?1:0)-(i.map?1:0)}function pg(i){let t=new hg,e=ug(),n={version:0,hash:{directionalLength:-1,pointLength:-1,spotLength:-1,rectAreaLength:-1,hemiLength:-1,numDirectionalShadows:-1,numPointShadows:-1,numSpotShadows:-1,numSpotMaps:-1,numLightProbes:-1},ambient:[0,0,0],probe:[],directional:[],directionalShadow:[],directionalShadowMap:[],directionalShadowMatrix:[],spot:[],spotLightMap:[],spotShadow:[],spotShadowMap:[],spotLightMatrix:[],rectArea:[],rectAreaLTC1:null,rectAreaLTC2:null,point:[],pointShadow:[],pointShadowMap:[],pointShadowMatrix:[],hemi:[],numSpotLightShadowsWithMaps:0,numLightProbes:0};for(let l=0;l<9;l++)n.probe.push(new U);let s=new U,r=new re,o=new re;function a(l){let u=0,h=0,p=0;for(let b=0;b<9;b++)n.probe[b].set(0,0,0);let f=0,y=0,v=0,m=0,d=0,g=0,x=0,_=0,E=0,T=0,A=0;l.sort(fg);for(let b=0,S=l.length;b<S;b++){let R=l[b],N=R.color,L=R.intensity,z=R.distance,F=R.shadow&&R.shadow.map?R.shadow.map.texture:null;if(R.isAmbientLight)u+=N.r*L,h+=N.g*L,p+=N.b*L;else if(R.isLightProbe){for(let B=0;B<9;B++)n.probe[B].addScaledVector(R.sh.coefficients[B],L);A++}else if(R.isDirectionalLight){let B=t.get(R);if(B.color.copy(R.color).multiplyScalar(R.intensity),R.castShadow){let G=R.shadow,H=e.get(R);H.shadowIntensity=G.intensity,H.shadowBias=G.bias,H.shadowNormalBias=G.normalBias,H.shadowRadius=G.radius,H.shadowMapSize=G.mapSize,n.directionalShadow[f]=H,n.directionalShadowMap[f]=F,n.directionalShadowMatrix[f]=R.shadow.matrix,g++}n.directional[f]=B,f++}else if(R.isSpotLight){let B=t.get(R);B.position.setFromMatrixPosition(R.matrixWorld),B.color.copy(N).multiplyScalar(L),B.distance=z,B.coneCos=Math.cos(R.angle),B.penumbraCos=Math.cos(R.angle*(1-R.penumbra)),B.decay=R.decay,n.spot[v]=B;let G=R.shadow;if(R.map&&(n.spotLightMap[E]=R.map,E++,G.updateMatrices(R),R.castShadow&&T++),n.spotLightMatrix[v]=G.matrix,R.castShadow){let H=e.get(R);H.shadowIntensity=G.intensity,H.shadowBias=G.bias,H.shadowNormalBias=G.normalBias,H.shadowRadius=G.radius,H.shadowMapSize=G.mapSize,n.spotShadow[v]=H,n.spotShadowMap[v]=F,_++}v++}else if(R.isRectAreaLight){let B=t.get(R);B.color.copy(N).multiplyScalar(L),B.halfWidth.set(R.width*.5,0,0),B.halfHeight.set(0,R.height*.5,0),n.rectArea[m]=B,m++}else if(R.isPointLight){let B=t.get(R);if(B.color.copy(R.color).multiplyScalar(R.intensity),B.distance=R.distance,B.decay=R.decay,R.castShadow){let G=R.shadow,H=e.get(R);H.shadowIntensity=G.intensity,H.shadowBias=G.bias,H.shadowNormalBias=G.normalBias,H.shadowRadius=G.radius,H.shadowMapSize=G.mapSize,H.shadowCameraNear=G.camera.near,H.shadowCameraFar=G.camera.far,n.pointShadow[y]=H,n.pointShadowMap[y]=F,n.pointShadowMatrix[y]=R.shadow.matrix,x++}n.point[y]=B,y++}else if(R.isHemisphereLight){let B=t.get(R);B.skyColor.copy(R.color).multiplyScalar(L),B.groundColor.copy(R.groundColor).multiplyScalar(L),n.hemi[d]=B,d++}}m>0&&(i.has("OES_texture_float_linear")===!0?(n.rectAreaLTC1=mt.LTC_FLOAT_1,n.rectAreaLTC2=mt.LTC_FLOAT_2):(n.rectAreaLTC1=mt.LTC_HALF_1,n.rectAreaLTC2=mt.LTC_HALF_2)),n.ambient[0]=u,n.ambient[1]=h,n.ambient[2]=p;let I=n.hash;(I.directionalLength!==f||I.pointLength!==y||I.spotLength!==v||I.rectAreaLength!==m||I.hemiLength!==d||I.numDirectionalShadows!==g||I.numPointShadows!==x||I.numSpotShadows!==_||I.numSpotMaps!==E||I.numLightProbes!==A)&&(n.directional.length=f,n.spot.length=v,n.rectArea.length=m,n.point.length=y,n.hemi.length=d,n.directionalShadow.length=g,n.directionalShadowMap.length=g,n.pointShadow.length=x,n.pointShadowMap.length=x,n.spotShadow.length=_,n.spotShadowMap.length=_,n.directionalShadowMatrix.length=g,n.pointShadowMatrix.length=x,n.spotLightMatrix.length=_+E-T,n.spotLightMap.length=E,n.numSpotLightShadowsWithMaps=T,n.numLightProbes=A,I.directionalLength=f,I.pointLength=y,I.spotLength=v,I.rectAreaLength=m,I.hemiLength=d,I.numDirectionalShadows=g,I.numPointShadows=x,I.numSpotShadows=_,I.numSpotMaps=E,I.numLightProbes=A,n.version=dg++)}function c(l,u){let h=0,p=0,f=0,y=0,v=0,m=u.matrixWorldInverse;for(let d=0,g=l.length;d<g;d++){let x=l[d];if(x.isDirectionalLight){let _=n.directional[h];_.direction.setFromMatrixPosition(x.matrixWorld),s.setFromMatrixPosition(x.target.matrixWorld),_.direction.sub(s),_.direction.transformDirection(m),h++}else if(x.isSpotLight){let _=n.spot[f];_.position.setFromMatrixPosition(x.matrixWorld),_.position.applyMatrix4(m),_.direction.setFromMatrixPosition(x.matrixWorld),s.setFromMatrixPosition(x.target.matrixWorld),_.direction.sub(s),_.direction.transformDirection(m),f++}else if(x.isRectAreaLight){let _=n.rectArea[y];_.position.setFromMatrixPosition(x.matrixWorld),_.position.applyMatrix4(m),o.identity(),r.copy(x.matrixWorld),r.premultiply(m),o.extractRotation(r),_.halfWidth.set(x.width*.5,0,0),_.halfHeight.set(0,x.height*.5,0),_.halfWidth.applyMatrix4(o),_.halfHeight.applyMatrix4(o),y++}else if(x.isPointLight){let _=n.point[p];_.position.setFromMatrixPosition(x.matrixWorld),_.position.applyMatrix4(m),p++}else if(x.isHemisphereLight){let _=n.hemi[v];_.direction.setFromMatrixPosition(x.matrixWorld),_.direction.transformDirection(m),v++}}}return{setup:a,setupView:c,state:n}}function yh(i){let t=new pg(i),e=[],n=[];function s(u){l.camera=u,e.length=0,n.length=0}function r(u){e.push(u)}function o(u){n.push(u)}function a(){t.setup(e)}function c(u){t.setupView(e,u)}let l={lightsArray:e,shadowsArray:n,camera:null,lights:t,transmissionRenderTarget:{}};return{init:s,state:l,setupLights:a,setupLightsView:c,pushLight:r,pushShadow:o}}function mg(i){let t=new WeakMap;function e(s,r=0){let o=t.get(s),a;return o===void 0?(a=new yh(i),t.set(s,[a])):r>=o.length?(a=new yh(i),o.push(a)):a=o[r],a}function n(){t=new WeakMap}return{get:e,dispose:n}}var gg=`void main() {
	gl_Position = vec4( position, 1.0 );
}`,_g=`uniform sampler2D shadow_pass;
uniform vec2 resolution;
uniform float radius;
#include <packing>
void main() {
	const float samples = float( VSM_SAMPLES );
	float mean = 0.0;
	float squared_mean = 0.0;
	float uvStride = samples <= 1.0 ? 0.0 : 2.0 / ( samples - 1.0 );
	float uvStart = samples <= 1.0 ? 0.0 : - 1.0;
	for ( float i = 0.0; i < samples; i ++ ) {
		float uvOffset = uvStart + i * uvStride;
		#ifdef HORIZONTAL_PASS
			vec2 distribution = unpackRGBATo2Half( texture2D( shadow_pass, ( gl_FragCoord.xy + vec2( uvOffset, 0.0 ) * radius ) / resolution ) );
			mean += distribution.x;
			squared_mean += distribution.y * distribution.y + distribution.x * distribution.x;
		#else
			float depth = unpackRGBAToDepth( texture2D( shadow_pass, ( gl_FragCoord.xy + vec2( 0.0, uvOffset ) * radius ) / resolution ) );
			mean += depth;
			squared_mean += depth * depth;
		#endif
	}
	mean = mean / samples;
	squared_mean = squared_mean / samples;
	float std_dev = sqrt( squared_mean - mean * mean );
	gl_FragColor = pack2HalfToRGBA( vec2( mean, std_dev ) );
}`;function xg(i,t,e){let n=new Hi,s=new gt,r=new gt,o=new de,a=new Nr({depthPacking:Dc}),c=new Fr,l={},u=e.maxTextureSize,h={[Sn]:Re,[Re]:Sn,[hn]:hn},p=new nn({defines:{VSM_SAMPLES:8},uniforms:{shadow_pass:{value:null},resolution:{value:new gt},radius:{value:4}},vertexShader:gg,fragmentShader:_g}),f=p.clone();f.defines.HORIZONTAL_PASS=1;let y=new qe;y.setAttribute("position",new Be(new Float32Array([-1,-1,.5,3,-1,.5,-1,3,.5]),3));let v=new ge(y,p),m=this;this.enabled=!1,this.autoUpdate=!0,this.needsUpdate=!1,this.type=Fa;let d=this.type;this.render=function(T,A,I){if(m.enabled===!1||m.autoUpdate===!1&&m.needsUpdate===!1||T.length===0)return;let b=i.getRenderTarget(),S=i.getActiveCubeFace(),R=i.getActiveMipmapLevel(),N=i.state;N.setBlending(Pn),N.buffers.depth.getReversed()===!0?N.buffers.color.setClear(0,0,0,0):N.buffers.color.setClear(1,1,1,1),N.buffers.depth.setTest(!0),N.setScissorTest(!1);let L=d!==cn&&this.type===cn,z=d===cn&&this.type!==cn;for(let F=0,B=T.length;F<B;F++){let G=T[F],H=G.shadow;if(H===void 0){console.warn("THREE.WebGLShadowMap:",G,"has no shadow.");continue}if(H.autoUpdate===!1&&H.needsUpdate===!1)continue;s.copy(H.mapSize);let it=H.getFrameExtents();if(s.multiply(it),r.copy(H.mapSize),(s.x>u||s.y>u)&&(s.x>u&&(r.x=Math.floor(u/it.x),s.x=r.x*it.x,H.mapSize.x=r.x),s.y>u&&(r.y=Math.floor(u/it.y),s.y=r.y*it.y,H.mapSize.y=r.y)),H.map===null||L===!0||z===!0){let q=this.type!==cn?{minFilter:Xe,magFilter:Xe}:{};H.map!==null&&H.map.dispose(),H.map=new ln(s.x,s.y,q),H.map.texture.name=G.name+".shadowMap",H.camera.updateProjectionMatrix()}i.setRenderTarget(H.map),i.clear();let Q=H.getViewportCount();for(let q=0;q<Q;q++){let ut=H.getViewport(q);o.set(r.x*ut.x,r.y*ut.y,r.x*ut.z,r.y*ut.w),N.viewport(o),H.updateMatrices(G,q),n=H.getFrustum(),_(A,I,H.camera,G,this.type)}H.isPointLightShadow!==!0&&this.type===cn&&g(H,I),H.needsUpdate=!1}d=this.type,m.needsUpdate=!1,i.setRenderTarget(b,S,R)};function g(T,A){let I=t.update(v);p.defines.VSM_SAMPLES!==T.blurSamples&&(p.defines.VSM_SAMPLES=T.blurSamples,f.defines.VSM_SAMPLES=T.blurSamples,p.needsUpdate=!0,f.needsUpdate=!0),T.mapPass===null&&(T.mapPass=new ln(s.x,s.y)),p.uniforms.shadow_pass.value=T.map.texture,p.uniforms.resolution.value=T.mapSize,p.uniforms.radius.value=T.radius,i.setRenderTarget(T.mapPass),i.clear(),i.renderBufferDirect(A,null,I,p,v,null),f.uniforms.shadow_pass.value=T.mapPass.texture,f.uniforms.resolution.value=T.mapSize,f.uniforms.radius.value=T.radius,i.setRenderTarget(T.map),i.clear(),i.renderBufferDirect(A,null,I,f,v,null)}function x(T,A,I,b){let S=null,R=I.isPointLight===!0?T.customDistanceMaterial:T.customDepthMaterial;if(R!==void 0)S=R;else if(S=I.isPointLight===!0?c:a,i.localClippingEnabled&&A.clipShadows===!0&&Array.isArray(A.clippingPlanes)&&A.clippingPlanes.length!==0||A.displacementMap&&A.displacementScale!==0||A.alphaMap&&A.alphaTest>0||A.map&&A.alphaTest>0||A.alphaToCoverage===!0){let N=S.uuid,L=A.uuid,z=l[N];z===void 0&&(z={},l[N]=z);let F=z[L];F===void 0&&(F=S.clone(),z[L]=F,A.addEventListener("dispose",E)),S=F}if(S.visible=A.visible,S.wireframe=A.wireframe,b===cn?S.side=A.shadowSide!==null?A.shadowSide:A.side:S.side=A.shadowSide!==null?A.shadowSide:h[A.side],S.alphaMap=A.alphaMap,S.alphaTest=A.alphaToCoverage===!0?.5:A.alphaTest,S.map=A.map,S.clipShadows=A.clipShadows,S.clippingPlanes=A.clippingPlanes,S.clipIntersection=A.clipIntersection,S.displacementMap=A.displacementMap,S.displacementScale=A.displacementScale,S.displacementBias=A.displacementBias,S.wireframeLinewidth=A.wireframeLinewidth,S.linewidth=A.linewidth,I.isPointLight===!0&&S.isMeshDistanceMaterial===!0){let N=i.properties.get(S);N.light=I}return S}function _(T,A,I,b,S){if(T.visible===!1)return;if(T.layers.test(A.layers)&&(T.isMesh||T.isLine||T.isPoints)&&(T.castShadow||T.receiveShadow&&S===cn)&&(!T.frustumCulled||n.intersectsObject(T))){T.modelViewMatrix.multiplyMatrices(I.matrixWorldInverse,T.matrixWorld);let L=t.update(T),z=T.material;if(Array.isArray(z)){let F=L.groups;for(let B=0,G=F.length;B<G;B++){let H=F[B],it=z[H.materialIndex];if(it&&it.visible){let Q=x(T,it,b,S);T.onBeforeShadow(i,T,A,I,L,Q,H),i.renderBufferDirect(I,null,L,Q,T,H),T.onAfterShadow(i,T,A,I,L,Q,H)}}}else if(z.visible){let F=x(T,z,b,S);T.onBeforeShadow(i,T,A,I,L,F,null),i.renderBufferDirect(I,null,L,F,T,null),T.onAfterShadow(i,T,A,I,L,F,null)}}let N=T.children;for(let L=0,z=N.length;L<z;L++)_(N[L],A,I,b,S)}function E(T){T.target.removeEventListener("dispose",E);for(let I in l){let b=l[I],S=T.target.uuid;S in b&&(b[S].dispose(),delete b[S])}}}var yg={[Yr]:Zr,[Jr]:Qr,[$r]:jr,[li]:Kr,[Zr]:Yr,[Qr]:Jr,[jr]:$r,[Kr]:li};function vg(i,t){function e(){let D=!1,ct=new de,pt=null,bt=new de(0,0,0,0);return{setMask:function(at){pt!==at&&!D&&(i.colorMask(at,at,at,at),pt=at)},setLocked:function(at){D=at},setClear:function(at,tt,Ct,Vt,se){se===!0&&(at*=Vt,tt*=Vt,Ct*=Vt),ct.set(at,tt,Ct,Vt),bt.equals(ct)===!1&&(i.clearColor(at,tt,Ct,Vt),bt.copy(ct))},reset:function(){D=!1,pt=null,bt.set(-1,0,0,0)}}}function n(){let D=!1,ct=!1,pt=null,bt=null,at=null;return{setReversed:function(tt){if(ct!==tt){let Ct=t.get("EXT_clip_control");tt?Ct.clipControlEXT(Ct.LOWER_LEFT_EXT,Ct.ZERO_TO_ONE_EXT):Ct.clipControlEXT(Ct.LOWER_LEFT_EXT,Ct.NEGATIVE_ONE_TO_ONE_EXT),ct=tt;let Vt=at;at=null,this.setClear(Vt)}},getReversed:function(){return ct},setTest:function(tt){tt?et(i.DEPTH_TEST):Mt(i.DEPTH_TEST)},setMask:function(tt){pt!==tt&&!D&&(i.depthMask(tt),pt=tt)},setFunc:function(tt){if(ct&&(tt=yg[tt]),bt!==tt){switch(tt){case Yr:i.depthFunc(i.NEVER);break;case Zr:i.depthFunc(i.ALWAYS);break;case Jr:i.depthFunc(i.LESS);break;case li:i.depthFunc(i.LEQUAL);break;case $r:i.depthFunc(i.EQUAL);break;case Kr:i.depthFunc(i.GEQUAL);break;case Qr:i.depthFunc(i.GREATER);break;case jr:i.depthFunc(i.NOTEQUAL);break;default:i.depthFunc(i.LEQUAL)}bt=tt}},setLocked:function(tt){D=tt},setClear:function(tt){at!==tt&&(ct&&(tt=1-tt),i.clearDepth(tt),at=tt)},reset:function(){D=!1,pt=null,bt=null,at=null,ct=!1}}}function s(){let D=!1,ct=null,pt=null,bt=null,at=null,tt=null,Ct=null,Vt=null,se=null;return{setTest:function(Qt){D||(Qt?et(i.STENCIL_TEST):Mt(i.STENCIL_TEST))},setMask:function(Qt){ct!==Qt&&!D&&(i.stencilMask(Qt),ct=Qt)},setFunc:function(Qt,pn,on){(pt!==Qt||bt!==pn||at!==on)&&(i.stencilFunc(Qt,pn,on),pt=Qt,bt=pn,at=on)},setOp:function(Qt,pn,on){(tt!==Qt||Ct!==pn||Vt!==on)&&(i.stencilOp(Qt,pn,on),tt=Qt,Ct=pn,Vt=on)},setLocked:function(Qt){D=Qt},setClear:function(Qt){se!==Qt&&(i.clearStencil(Qt),se=Qt)},reset:function(){D=!1,ct=null,pt=null,bt=null,at=null,tt=null,Ct=null,Vt=null,se=null}}}let r=new e,o=new n,a=new s,c=new WeakMap,l=new WeakMap,u={},h={},p=new WeakMap,f=[],y=null,v=!1,m=null,d=null,g=null,x=null,_=null,E=null,T=null,A=new Xt(0,0,0),I=0,b=!1,S=null,R=null,N=null,L=null,z=null,F=i.getParameter(i.MAX_COMBINED_TEXTURE_IMAGE_UNITS),B=!1,G=0,H=i.getParameter(i.VERSION);H.indexOf("WebGL")!==-1?(G=parseFloat(/^WebGL (\d)/.exec(H)[1]),B=G>=1):H.indexOf("OpenGL ES")!==-1&&(G=parseFloat(/^OpenGL ES (\d)/.exec(H)[1]),B=G>=2);let it=null,Q={},q=i.getParameter(i.SCISSOR_BOX),ut=i.getParameter(i.VIEWPORT),St=new de().fromArray(q),Ft=new de().fromArray(ut);function qt(D,ct,pt,bt){let at=new Uint8Array(4),tt=i.createTexture();i.bindTexture(D,tt),i.texParameteri(D,i.TEXTURE_MIN_FILTER,i.NEAREST),i.texParameteri(D,i.TEXTURE_MAG_FILTER,i.NEAREST);for(let Ct=0;Ct<pt;Ct++)D===i.TEXTURE_3D||D===i.TEXTURE_2D_ARRAY?i.texImage3D(ct,0,i.RGBA,1,1,bt,0,i.RGBA,i.UNSIGNED_BYTE,at):i.texImage2D(ct+Ct,0,i.RGBA,1,1,0,i.RGBA,i.UNSIGNED_BYTE,at);return tt}let J={};J[i.TEXTURE_2D]=qt(i.TEXTURE_2D,i.TEXTURE_2D,1),J[i.TEXTURE_CUBE_MAP]=qt(i.TEXTURE_CUBE_MAP,i.TEXTURE_CUBE_MAP_POSITIVE_X,6),J[i.TEXTURE_2D_ARRAY]=qt(i.TEXTURE_2D_ARRAY,i.TEXTURE_2D_ARRAY,1,1),J[i.TEXTURE_3D]=qt(i.TEXTURE_3D,i.TEXTURE_3D,1,1),r.setClear(0,0,0,1),o.setClear(1),a.setClear(0),et(i.DEPTH_TEST),o.setFunc(li),K(!1),$(Na),et(i.CULL_FACE),st(Pn);function et(D){u[D]!==!0&&(i.enable(D),u[D]=!0)}function Mt(D){u[D]!==!1&&(i.disable(D),u[D]=!1)}function Pt(D,ct){return h[D]!==ct?(i.bindFramebuffer(D,ct),h[D]=ct,D===i.DRAW_FRAMEBUFFER&&(h[i.FRAMEBUFFER]=ct),D===i.FRAMEBUFFER&&(h[i.DRAW_FRAMEBUFFER]=ct),!0):!1}function Et(D,ct){let pt=f,bt=!1;if(D){pt=p.get(ct),pt===void 0&&(pt=[],p.set(ct,pt));let at=D.textures;if(pt.length!==at.length||pt[0]!==i.COLOR_ATTACHMENT0){for(let tt=0,Ct=at.length;tt<Ct;tt++)pt[tt]=i.COLOR_ATTACHMENT0+tt;pt.length=at.length,bt=!0}}else pt[0]!==i.BACK&&(pt[0]=i.BACK,bt=!0);bt&&i.drawBuffers(pt)}function Zt(D){return y!==D?(i.useProgram(D),y=D,!0):!1}let ie={[Hn]:i.FUNC_ADD,[rc]:i.FUNC_SUBTRACT,[oc]:i.FUNC_REVERSE_SUBTRACT};ie[ac]=i.MIN,ie[lc]=i.MAX;let P={[cc]:i.ZERO,[hc]:i.ONE,[uc]:i.SRC_COLOR,[xr]:i.SRC_ALPHA,[_c]:i.SRC_ALPHA_SATURATE,[mc]:i.DST_COLOR,[fc]:i.DST_ALPHA,[dc]:i.ONE_MINUS_SRC_COLOR,[yr]:i.ONE_MINUS_SRC_ALPHA,[gc]:i.ONE_MINUS_DST_COLOR,[pc]:i.ONE_MINUS_DST_ALPHA,[xc]:i.CONSTANT_COLOR,[yc]:i.ONE_MINUS_CONSTANT_COLOR,[vc]:i.CONSTANT_ALPHA,[Mc]:i.ONE_MINUS_CONSTANT_ALPHA};function st(D,ct,pt,bt,at,tt,Ct,Vt,se,Qt){if(D===Pn){v===!0&&(Mt(i.BLEND),v=!1);return}if(v===!1&&(et(i.BLEND),v=!0),D!==sc){if(D!==m||Qt!==b){if((d!==Hn||_!==Hn)&&(i.blendEquation(i.FUNC_ADD),d=Hn,_=Hn),Qt)switch(D){case ai:i.blendFuncSeparate(i.ONE,i.ONE_MINUS_SRC_ALPHA,i.ONE,i.ONE_MINUS_SRC_ALPHA);break;case Oa:i.blendFunc(i.ONE,i.ONE);break;case Ba:i.blendFuncSeparate(i.ZERO,i.ONE_MINUS_SRC_COLOR,i.ZERO,i.ONE);break;case za:i.blendFuncSeparate(i.DST_COLOR,i.ONE_MINUS_SRC_ALPHA,i.ZERO,i.ONE);break;default:console.error("THREE.WebGLState: Invalid blending: ",D);break}else switch(D){case ai:i.blendFuncSeparate(i.SRC_ALPHA,i.ONE_MINUS_SRC_ALPHA,i.ONE,i.ONE_MINUS_SRC_ALPHA);break;case Oa:i.blendFuncSeparate(i.SRC_ALPHA,i.ONE,i.ONE,i.ONE);break;case Ba:console.error("THREE.WebGLState: SubtractiveBlending requires material.premultipliedAlpha = true");break;case za:console.error("THREE.WebGLState: MultiplyBlending requires material.premultipliedAlpha = true");break;default:console.error("THREE.WebGLState: Invalid blending: ",D);break}g=null,x=null,E=null,T=null,A.set(0,0,0),I=0,m=D,b=Qt}return}at=at||ct,tt=tt||pt,Ct=Ct||bt,(ct!==d||at!==_)&&(i.blendEquationSeparate(ie[ct],ie[at]),d=ct,_=at),(pt!==g||bt!==x||tt!==E||Ct!==T)&&(i.blendFuncSeparate(P[pt],P[bt],P[tt],P[Ct]),g=pt,x=bt,E=tt,T=Ct),(Vt.equals(A)===!1||se!==I)&&(i.blendColor(Vt.r,Vt.g,Vt.b,se),A.copy(Vt),I=se),m=D,b=!1}function j(D,ct){D.side===hn?Mt(i.CULL_FACE):et(i.CULL_FACE);let pt=D.side===Re;ct&&(pt=!pt),K(pt),D.blending===ai&&D.transparent===!1?st(Pn):st(D.blending,D.blendEquation,D.blendSrc,D.blendDst,D.blendEquationAlpha,D.blendSrcAlpha,D.blendDstAlpha,D.blendColor,D.blendAlpha,D.premultipliedAlpha),o.setFunc(D.depthFunc),o.setTest(D.depthTest),o.setMask(D.depthWrite),r.setMask(D.colorWrite);let bt=D.stencilWrite;a.setTest(bt),bt&&(a.setMask(D.stencilWriteMask),a.setFunc(D.stencilFunc,D.stencilRef,D.stencilFuncMask),a.setOp(D.stencilFail,D.stencilZFail,D.stencilZPass)),rt(D.polygonOffset,D.polygonOffsetFactor,D.polygonOffsetUnits),D.alphaToCoverage===!0?et(i.SAMPLE_ALPHA_TO_COVERAGE):Mt(i.SAMPLE_ALPHA_TO_COVERAGE)}function K(D){S!==D&&(D?i.frontFace(i.CW):i.frontFace(i.CCW),S=D)}function $(D){D!==ec?(et(i.CULL_FACE),D!==R&&(D===Na?i.cullFace(i.BACK):D===nc?i.cullFace(i.FRONT):i.cullFace(i.FRONT_AND_BACK))):Mt(i.CULL_FACE),R=D}function dt(D){D!==N&&(B&&i.lineWidth(D),N=D)}function rt(D,ct,pt){D?(et(i.POLYGON_OFFSET_FILL),(L!==ct||z!==pt)&&(i.polygonOffset(ct,pt),L=ct,z=pt)):Mt(i.POLYGON_OFFSET_FILL)}function ft(D){D?et(i.SCISSOR_TEST):Mt(i.SCISSOR_TEST)}function kt(D){D===void 0&&(D=i.TEXTURE0+F-1),it!==D&&(i.activeTexture(D),it=D)}function zt(D,ct,pt){pt===void 0&&(it===null?pt=i.TEXTURE0+F-1:pt=it);let bt=Q[pt];bt===void 0&&(bt={type:void 0,texture:void 0},Q[pt]=bt),(bt.type!==D||bt.texture!==ct)&&(it!==pt&&(i.activeTexture(pt),it=pt),i.bindTexture(D,ct||J[D]),bt.type=D,bt.texture=ct)}function C(){let D=Q[it];D!==void 0&&D.type!==void 0&&(i.bindTexture(D.type,null),D.type=void 0,D.texture=void 0)}function M(){try{i.compressedTexImage2D(...arguments)}catch(D){console.error("THREE.WebGLState:",D)}}function V(){try{i.compressedTexImage3D(...arguments)}catch(D){console.error("THREE.WebGLState:",D)}}function Y(){try{i.texSubImage2D(...arguments)}catch(D){console.error("THREE.WebGLState:",D)}}function nt(){try{i.texSubImage3D(...arguments)}catch(D){console.error("THREE.WebGLState:",D)}}function Z(){try{i.compressedTexSubImage2D(...arguments)}catch(D){console.error("THREE.WebGLState:",D)}}function Rt(){try{i.compressedTexSubImage3D(...arguments)}catch(D){console.error("THREE.WebGLState:",D)}}function ht(){try{i.texStorage2D(...arguments)}catch(D){console.error("THREE.WebGLState:",D)}}function wt(){try{i.texStorage3D(...arguments)}catch(D){console.error("THREE.WebGLState:",D)}}function At(){try{i.texImage2D(...arguments)}catch(D){console.error("THREE.WebGLState:",D)}}function ot(){try{i.texImage3D(...arguments)}catch(D){console.error("THREE.WebGLState:",D)}}function yt(D){St.equals(D)===!1&&(i.scissor(D.x,D.y,D.z,D.w),St.copy(D))}function Ot(D){Ft.equals(D)===!1&&(i.viewport(D.x,D.y,D.z,D.w),Ft.copy(D))}function It(D,ct){let pt=l.get(ct);pt===void 0&&(pt=new WeakMap,l.set(ct,pt));let bt=pt.get(D);bt===void 0&&(bt=i.getUniformBlockIndex(ct,D.name),pt.set(D,bt))}function _t(D,ct){let bt=l.get(ct).get(D);c.get(ct)!==bt&&(i.uniformBlockBinding(ct,bt,D.__bindingPointIndex),c.set(ct,bt))}function Gt(){i.disable(i.BLEND),i.disable(i.CULL_FACE),i.disable(i.DEPTH_TEST),i.disable(i.POLYGON_OFFSET_FILL),i.disable(i.SCISSOR_TEST),i.disable(i.STENCIL_TEST),i.disable(i.SAMPLE_ALPHA_TO_COVERAGE),i.blendEquation(i.FUNC_ADD),i.blendFunc(i.ONE,i.ZERO),i.blendFuncSeparate(i.ONE,i.ZERO,i.ONE,i.ZERO),i.blendColor(0,0,0,0),i.colorMask(!0,!0,!0,!0),i.clearColor(0,0,0,0),i.depthMask(!0),i.depthFunc(i.LESS),o.setReversed(!1),i.clearDepth(1),i.stencilMask(4294967295),i.stencilFunc(i.ALWAYS,0,4294967295),i.stencilOp(i.KEEP,i.KEEP,i.KEEP),i.clearStencil(0),i.cullFace(i.BACK),i.frontFace(i.CCW),i.polygonOffset(0,0),i.activeTexture(i.TEXTURE0),i.bindFramebuffer(i.FRAMEBUFFER,null),i.bindFramebuffer(i.DRAW_FRAMEBUFFER,null),i.bindFramebuffer(i.READ_FRAMEBUFFER,null),i.useProgram(null),i.lineWidth(1),i.scissor(0,0,i.canvas.width,i.canvas.height),i.viewport(0,0,i.canvas.width,i.canvas.height),u={},it=null,Q={},h={},p=new WeakMap,f=[],y=null,v=!1,m=null,d=null,g=null,x=null,_=null,E=null,T=null,A=new Xt(0,0,0),I=0,b=!1,S=null,R=null,N=null,L=null,z=null,St.set(0,0,i.canvas.width,i.canvas.height),Ft.set(0,0,i.canvas.width,i.canvas.height),r.reset(),o.reset(),a.reset()}return{buffers:{color:r,depth:o,stencil:a},enable:et,disable:Mt,bindFramebuffer:Pt,drawBuffers:Et,useProgram:Zt,setBlending:st,setMaterial:j,setFlipSided:K,setCullFace:$,setLineWidth:dt,setPolygonOffset:rt,setScissorTest:ft,activeTexture:kt,bindTexture:zt,unbindTexture:C,compressedTexImage2D:M,compressedTexImage3D:V,texImage2D:At,texImage3D:ot,updateUBOMapping:It,uniformBlockBinding:_t,texStorage2D:ht,texStorage3D:wt,texSubImage2D:Y,texSubImage3D:nt,compressedTexSubImage2D:Z,compressedTexSubImage3D:Rt,scissor:yt,viewport:Ot,reset:Gt}}function Mg(i,t,e,n,s,r,o){let a=t.has("WEBGL_multisampled_render_to_texture")?t.get("WEBGL_multisampled_render_to_texture"):null,c=typeof navigator>"u"?!1:/OculusBrowser/g.test(navigator.userAgent),l=new gt,u=new WeakMap,h,p=new WeakMap,f=!1;try{f=typeof OffscreenCanvas<"u"&&new OffscreenCanvas(1,1).getContext("2d")!==null}catch{}function y(C,M){return f?new OffscreenCanvas(C,M):ms("canvas")}function v(C,M,V){let Y=1,nt=zt(C);if((nt.width>V||nt.height>V)&&(Y=V/Math.max(nt.width,nt.height)),Y<1)if(typeof HTMLImageElement<"u"&&C instanceof HTMLImageElement||typeof HTMLCanvasElement<"u"&&C instanceof HTMLCanvasElement||typeof ImageBitmap<"u"&&C instanceof ImageBitmap||typeof VideoFrame<"u"&&C instanceof VideoFrame){let Z=Math.floor(Y*nt.width),Rt=Math.floor(Y*nt.height);h===void 0&&(h=y(Z,Rt));let ht=M?y(Z,Rt):h;return ht.width=Z,ht.height=Rt,ht.getContext("2d").drawImage(C,0,0,Z,Rt),console.warn("THREE.WebGLRenderer: Texture has been resized from ("+nt.width+"x"+nt.height+") to ("+Z+"x"+Rt+")."),ht}else return"data"in C&&console.warn("THREE.WebGLRenderer: Image in DataTexture is too big ("+nt.width+"x"+nt.height+")."),C;return C}function m(C){return C.generateMipmaps}function d(C){i.generateMipmap(C)}function g(C){return C.isWebGLCubeRenderTarget?i.TEXTURE_CUBE_MAP:C.isWebGL3DRenderTarget?i.TEXTURE_3D:C.isWebGLArrayRenderTarget||C.isCompressedArrayTexture?i.TEXTURE_2D_ARRAY:i.TEXTURE_2D}function x(C,M,V,Y,nt=!1){if(C!==null){if(i[C]!==void 0)return i[C];console.warn("THREE.WebGLRenderer: Attempt to use non-existing WebGL internal format '"+C+"'")}let Z=M;if(M===i.RED&&(V===i.FLOAT&&(Z=i.R32F),V===i.HALF_FLOAT&&(Z=i.R16F),V===i.UNSIGNED_BYTE&&(Z=i.R8)),M===i.RED_INTEGER&&(V===i.UNSIGNED_BYTE&&(Z=i.R8UI),V===i.UNSIGNED_SHORT&&(Z=i.R16UI),V===i.UNSIGNED_INT&&(Z=i.R32UI),V===i.BYTE&&(Z=i.R8I),V===i.SHORT&&(Z=i.R16I),V===i.INT&&(Z=i.R32I)),M===i.RG&&(V===i.FLOAT&&(Z=i.RG32F),V===i.HALF_FLOAT&&(Z=i.RG16F),V===i.UNSIGNED_BYTE&&(Z=i.RG8)),M===i.RG_INTEGER&&(V===i.UNSIGNED_BYTE&&(Z=i.RG8UI),V===i.UNSIGNED_SHORT&&(Z=i.RG16UI),V===i.UNSIGNED_INT&&(Z=i.RG32UI),V===i.BYTE&&(Z=i.RG8I),V===i.SHORT&&(Z=i.RG16I),V===i.INT&&(Z=i.RG32I)),M===i.RGB_INTEGER&&(V===i.UNSIGNED_BYTE&&(Z=i.RGB8UI),V===i.UNSIGNED_SHORT&&(Z=i.RGB16UI),V===i.UNSIGNED_INT&&(Z=i.RGB32UI),V===i.BYTE&&(Z=i.RGB8I),V===i.SHORT&&(Z=i.RGB16I),V===i.INT&&(Z=i.RGB32I)),M===i.RGBA_INTEGER&&(V===i.UNSIGNED_BYTE&&(Z=i.RGBA8UI),V===i.UNSIGNED_SHORT&&(Z=i.RGBA16UI),V===i.UNSIGNED_INT&&(Z=i.RGBA32UI),V===i.BYTE&&(Z=i.RGBA8I),V===i.SHORT&&(Z=i.RGBA16I),V===i.INT&&(Z=i.RGBA32I)),M===i.RGB&&(V===i.UNSIGNED_INT_5_9_9_9_REV&&(Z=i.RGB9_E5),V===i.UNSIGNED_INT_10F_11F_11F_REV&&(Z=i.R11F_G11F_B10F)),M===i.RGBA){let Rt=nt?fs:$t.getTransfer(Y);V===i.FLOAT&&(Z=i.RGBA32F),V===i.HALF_FLOAT&&(Z=i.RGBA16F),V===i.UNSIGNED_BYTE&&(Z=Rt===jt?i.SRGB8_ALPHA8:i.RGBA8),V===i.UNSIGNED_SHORT_4_4_4_4&&(Z=i.RGBA4),V===i.UNSIGNED_SHORT_5_5_5_1&&(Z=i.RGB5_A1)}return(Z===i.R16F||Z===i.R32F||Z===i.RG16F||Z===i.RG32F||Z===i.RGBA16F||Z===i.RGBA32F)&&t.get("EXT_color_buffer_float"),Z}function _(C,M){let V;return C?M===null||M===Kn||M===Yi?V=i.DEPTH24_STENCIL8:M===un?V=i.DEPTH32F_STENCIL8:M===Xi&&(V=i.DEPTH24_STENCIL8,console.warn("DepthTexture: 16 bit depth attachment is not supported with stencil. Using 24-bit attachment.")):M===null||M===Kn||M===Yi?V=i.DEPTH_COMPONENT24:M===un?V=i.DEPTH_COMPONENT32F:M===Xi&&(V=i.DEPTH_COMPONENT16),V}function E(C,M){return m(C)===!0||C.isFramebufferTexture&&C.minFilter!==Xe&&C.minFilter!==je?Math.log2(Math.max(M.width,M.height))+1:C.mipmaps!==void 0&&C.mipmaps.length>0?C.mipmaps.length:C.isCompressedTexture&&Array.isArray(C.image)?M.mipmaps.length:1}function T(C){let M=C.target;M.removeEventListener("dispose",T),I(M),M.isVideoTexture&&u.delete(M)}function A(C){let M=C.target;M.removeEventListener("dispose",A),S(M)}function I(C){let M=n.get(C);if(M.__webglInit===void 0)return;let V=C.source,Y=p.get(V);if(Y){let nt=Y[M.__cacheKey];nt.usedTimes--,nt.usedTimes===0&&b(C),Object.keys(Y).length===0&&p.delete(V)}n.remove(C)}function b(C){let M=n.get(C);i.deleteTexture(M.__webglTexture);let V=C.source,Y=p.get(V);delete Y[M.__cacheKey],o.memory.textures--}function S(C){let M=n.get(C);if(C.depthTexture&&(C.depthTexture.dispose(),n.remove(C.depthTexture)),C.isWebGLCubeRenderTarget)for(let Y=0;Y<6;Y++){if(Array.isArray(M.__webglFramebuffer[Y]))for(let nt=0;nt<M.__webglFramebuffer[Y].length;nt++)i.deleteFramebuffer(M.__webglFramebuffer[Y][nt]);else i.deleteFramebuffer(M.__webglFramebuffer[Y]);M.__webglDepthbuffer&&i.deleteRenderbuffer(M.__webglDepthbuffer[Y])}else{if(Array.isArray(M.__webglFramebuffer))for(let Y=0;Y<M.__webglFramebuffer.length;Y++)i.deleteFramebuffer(M.__webglFramebuffer[Y]);else i.deleteFramebuffer(M.__webglFramebuffer);if(M.__webglDepthbuffer&&i.deleteRenderbuffer(M.__webglDepthbuffer),M.__webglMultisampledFramebuffer&&i.deleteFramebuffer(M.__webglMultisampledFramebuffer),M.__webglColorRenderbuffer)for(let Y=0;Y<M.__webglColorRenderbuffer.length;Y++)M.__webglColorRenderbuffer[Y]&&i.deleteRenderbuffer(M.__webglColorRenderbuffer[Y]);M.__webglDepthRenderbuffer&&i.deleteRenderbuffer(M.__webglDepthRenderbuffer)}let V=C.textures;for(let Y=0,nt=V.length;Y<nt;Y++){let Z=n.get(V[Y]);Z.__webglTexture&&(i.deleteTexture(Z.__webglTexture),o.memory.textures--),n.remove(V[Y])}n.remove(C)}let R=0;function N(){R=0}function L(){let C=R;return C>=s.maxTextures&&console.warn("THREE.WebGLTextures: Trying to use "+C+" texture units while this GPU supports only "+s.maxTextures),R+=1,C}function z(C){let M=[];return M.push(C.wrapS),M.push(C.wrapT),M.push(C.wrapR||0),M.push(C.magFilter),M.push(C.minFilter),M.push(C.anisotropy),M.push(C.internalFormat),M.push(C.format),M.push(C.type),M.push(C.generateMipmaps),M.push(C.premultiplyAlpha),M.push(C.flipY),M.push(C.unpackAlignment),M.push(C.colorSpace),M.join()}function F(C,M){let V=n.get(C);if(C.isVideoTexture&&ft(C),C.isRenderTargetTexture===!1&&C.isExternalTexture!==!0&&C.version>0&&V.__version!==C.version){let Y=C.image;if(Y===null)console.warn("THREE.WebGLRenderer: Texture marked for update but no image data found.");else if(Y.complete===!1)console.warn("THREE.WebGLRenderer: Texture marked for update but image is incomplete");else{J(V,C,M);return}}else C.isExternalTexture&&(V.__webglTexture=C.sourceTexture?C.sourceTexture:null);e.bindTexture(i.TEXTURE_2D,V.__webglTexture,i.TEXTURE0+M)}function B(C,M){let V=n.get(C);if(C.isRenderTargetTexture===!1&&C.version>0&&V.__version!==C.version){J(V,C,M);return}e.bindTexture(i.TEXTURE_2D_ARRAY,V.__webglTexture,i.TEXTURE0+M)}function G(C,M){let V=n.get(C);if(C.isRenderTargetTexture===!1&&C.version>0&&V.__version!==C.version){J(V,C,M);return}e.bindTexture(i.TEXTURE_3D,V.__webglTexture,i.TEXTURE0+M)}function H(C,M){let V=n.get(C);if(C.version>0&&V.__version!==C.version){et(V,C,M);return}e.bindTexture(i.TEXTURE_CUBE_MAP,V.__webglTexture,i.TEXTURE0+M)}let it={[vr]:i.REPEAT,[Vn]:i.CLAMP_TO_EDGE,[Mr]:i.MIRRORED_REPEAT},Q={[Xe]:i.NEAREST,[Pc]:i.NEAREST_MIPMAP_NEAREST,[Bs]:i.NEAREST_MIPMAP_LINEAR,[je]:i.LINEAR,[no]:i.LINEAR_MIPMAP_NEAREST,[$n]:i.LINEAR_MIPMAP_LINEAR},q={[Nc]:i.NEVER,[Vc]:i.ALWAYS,[Fc]:i.LESS,[Ka]:i.LEQUAL,[Oc]:i.EQUAL,[kc]:i.GEQUAL,[Bc]:i.GREATER,[zc]:i.NOTEQUAL};function ut(C,M){if(M.type===un&&t.has("OES_texture_float_linear")===!1&&(M.magFilter===je||M.magFilter===no||M.magFilter===Bs||M.magFilter===$n||M.minFilter===je||M.minFilter===no||M.minFilter===Bs||M.minFilter===$n)&&console.warn("THREE.WebGLRenderer: Unable to use linear filtering with floating point textures. OES_texture_float_linear not supported on this device."),i.texParameteri(C,i.TEXTURE_WRAP_S,it[M.wrapS]),i.texParameteri(C,i.TEXTURE_WRAP_T,it[M.wrapT]),(C===i.TEXTURE_3D||C===i.TEXTURE_2D_ARRAY)&&i.texParameteri(C,i.TEXTURE_WRAP_R,it[M.wrapR]),i.texParameteri(C,i.TEXTURE_MAG_FILTER,Q[M.magFilter]),i.texParameteri(C,i.TEXTURE_MIN_FILTER,Q[M.minFilter]),M.compareFunction&&(i.texParameteri(C,i.TEXTURE_COMPARE_MODE,i.COMPARE_REF_TO_TEXTURE),i.texParameteri(C,i.TEXTURE_COMPARE_FUNC,q[M.compareFunction])),t.has("EXT_texture_filter_anisotropic")===!0){if(M.magFilter===Xe||M.minFilter!==Bs&&M.minFilter!==$n||M.type===un&&t.has("OES_texture_float_linear")===!1)return;if(M.anisotropy>1||n.get(M).__currentAnisotropy){let V=t.get("EXT_texture_filter_anisotropic");i.texParameterf(C,V.TEXTURE_MAX_ANISOTROPY_EXT,Math.min(M.anisotropy,s.getMaxAnisotropy())),n.get(M).__currentAnisotropy=M.anisotropy}}}function St(C,M){let V=!1;C.__webglInit===void 0&&(C.__webglInit=!0,M.addEventListener("dispose",T));let Y=M.source,nt=p.get(Y);nt===void 0&&(nt={},p.set(Y,nt));let Z=z(M);if(Z!==C.__cacheKey){nt[Z]===void 0&&(nt[Z]={texture:i.createTexture(),usedTimes:0},o.memory.textures++,V=!0),nt[Z].usedTimes++;let Rt=nt[C.__cacheKey];Rt!==void 0&&(nt[C.__cacheKey].usedTimes--,Rt.usedTimes===0&&b(M)),C.__cacheKey=Z,C.__webglTexture=nt[Z].texture}return V}function Ft(C,M,V){return Math.floor(Math.floor(C/V)/M)}function qt(C,M,V,Y){let Z=C.updateRanges;if(Z.length===0)e.texSubImage2D(i.TEXTURE_2D,0,0,0,M.width,M.height,V,Y,M.data);else{Z.sort((ot,yt)=>ot.start-yt.start);let Rt=0;for(let ot=1;ot<Z.length;ot++){let yt=Z[Rt],Ot=Z[ot],It=yt.start+yt.count,_t=Ft(Ot.start,M.width,4),Gt=Ft(yt.start,M.width,4);Ot.start<=It+1&&_t===Gt&&Ft(Ot.start+Ot.count-1,M.width,4)===_t?yt.count=Math.max(yt.count,Ot.start+Ot.count-yt.start):(++Rt,Z[Rt]=Ot)}Z.length=Rt+1;let ht=i.getParameter(i.UNPACK_ROW_LENGTH),wt=i.getParameter(i.UNPACK_SKIP_PIXELS),At=i.getParameter(i.UNPACK_SKIP_ROWS);i.pixelStorei(i.UNPACK_ROW_LENGTH,M.width);for(let ot=0,yt=Z.length;ot<yt;ot++){let Ot=Z[ot],It=Math.floor(Ot.start/4),_t=Math.ceil(Ot.count/4),Gt=It%M.width,D=Math.floor(It/M.width),ct=_t,pt=1;i.pixelStorei(i.UNPACK_SKIP_PIXELS,Gt),i.pixelStorei(i.UNPACK_SKIP_ROWS,D),e.texSubImage2D(i.TEXTURE_2D,0,Gt,D,ct,pt,V,Y,M.data)}C.clearUpdateRanges(),i.pixelStorei(i.UNPACK_ROW_LENGTH,ht),i.pixelStorei(i.UNPACK_SKIP_PIXELS,wt),i.pixelStorei(i.UNPACK_SKIP_ROWS,At)}}function J(C,M,V){let Y=i.TEXTURE_2D;(M.isDataArrayTexture||M.isCompressedArrayTexture)&&(Y=i.TEXTURE_2D_ARRAY),M.isData3DTexture&&(Y=i.TEXTURE_3D);let nt=St(C,M),Z=M.source;e.bindTexture(Y,C.__webglTexture,i.TEXTURE0+V);let Rt=n.get(Z);if(Z.version!==Rt.__version||nt===!0){e.activeTexture(i.TEXTURE0+V);let ht=$t.getPrimaries($t.workingColorSpace),wt=M.colorSpace===Dn?null:$t.getPrimaries(M.colorSpace),At=M.colorSpace===Dn||ht===wt?i.NONE:i.BROWSER_DEFAULT_WEBGL;i.pixelStorei(i.UNPACK_FLIP_Y_WEBGL,M.flipY),i.pixelStorei(i.UNPACK_PREMULTIPLY_ALPHA_WEBGL,M.premultiplyAlpha),i.pixelStorei(i.UNPACK_ALIGNMENT,M.unpackAlignment),i.pixelStorei(i.UNPACK_COLORSPACE_CONVERSION_WEBGL,At);let ot=v(M.image,!1,s.maxTextureSize);ot=kt(M,ot);let yt=r.convert(M.format,M.colorSpace),Ot=r.convert(M.type),It=x(M.internalFormat,yt,Ot,M.colorSpace,M.isVideoTexture);ut(Y,M);let _t,Gt=M.mipmaps,D=M.isVideoTexture!==!0,ct=Rt.__version===void 0||nt===!0,pt=Z.dataReady,bt=E(M,ot);if(M.isDepthTexture)It=_(M.format===Zi,M.type),ct&&(D?e.texStorage2D(i.TEXTURE_2D,1,It,ot.width,ot.height):e.texImage2D(i.TEXTURE_2D,0,It,ot.width,ot.height,0,yt,Ot,null));else if(M.isDataTexture)if(Gt.length>0){D&&ct&&e.texStorage2D(i.TEXTURE_2D,bt,It,Gt[0].width,Gt[0].height);for(let at=0,tt=Gt.length;at<tt;at++)_t=Gt[at],D?pt&&e.texSubImage2D(i.TEXTURE_2D,at,0,0,_t.width,_t.height,yt,Ot,_t.data):e.texImage2D(i.TEXTURE_2D,at,It,_t.width,_t.height,0,yt,Ot,_t.data);M.generateMipmaps=!1}else D?(ct&&e.texStorage2D(i.TEXTURE_2D,bt,It,ot.width,ot.height),pt&&qt(M,ot,yt,Ot)):e.texImage2D(i.TEXTURE_2D,0,It,ot.width,ot.height,0,yt,Ot,ot.data);else if(M.isCompressedTexture)if(M.isCompressedArrayTexture){D&&ct&&e.texStorage3D(i.TEXTURE_2D_ARRAY,bt,It,Gt[0].width,Gt[0].height,ot.depth);for(let at=0,tt=Gt.length;at<tt;at++)if(_t=Gt[at],M.format!==Ye)if(yt!==null)if(D){if(pt)if(M.layerUpdates.size>0){let Ct=sl(_t.width,_t.height,M.format,M.type);for(let Vt of M.layerUpdates){let se=_t.data.subarray(Vt*Ct/_t.data.BYTES_PER_ELEMENT,(Vt+1)*Ct/_t.data.BYTES_PER_ELEMENT);e.compressedTexSubImage3D(i.TEXTURE_2D_ARRAY,at,0,0,Vt,_t.width,_t.height,1,yt,se)}M.clearLayerUpdates()}else e.compressedTexSubImage3D(i.TEXTURE_2D_ARRAY,at,0,0,0,_t.width,_t.height,ot.depth,yt,_t.data)}else e.compressedTexImage3D(i.TEXTURE_2D_ARRAY,at,It,_t.width,_t.height,ot.depth,0,_t.data,0,0);else console.warn("THREE.WebGLRenderer: Attempt to load unsupported compressed texture format in .uploadTexture()");else D?pt&&e.texSubImage3D(i.TEXTURE_2D_ARRAY,at,0,0,0,_t.width,_t.height,ot.depth,yt,Ot,_t.data):e.texImage3D(i.TEXTURE_2D_ARRAY,at,It,_t.width,_t.height,ot.depth,0,yt,Ot,_t.data)}else{D&&ct&&e.texStorage2D(i.TEXTURE_2D,bt,It,Gt[0].width,Gt[0].height);for(let at=0,tt=Gt.length;at<tt;at++)_t=Gt[at],M.format!==Ye?yt!==null?D?pt&&e.compressedTexSubImage2D(i.TEXTURE_2D,at,0,0,_t.width,_t.height,yt,_t.data):e.compressedTexImage2D(i.TEXTURE_2D,at,It,_t.width,_t.height,0,_t.data):console.warn("THREE.WebGLRenderer: Attempt to load unsupported compressed texture format in .uploadTexture()"):D?pt&&e.texSubImage2D(i.TEXTURE_2D,at,0,0,_t.width,_t.height,yt,Ot,_t.data):e.texImage2D(i.TEXTURE_2D,at,It,_t.width,_t.height,0,yt,Ot,_t.data)}else if(M.isDataArrayTexture)if(D){if(ct&&e.texStorage3D(i.TEXTURE_2D_ARRAY,bt,It,ot.width,ot.height,ot.depth),pt)if(M.layerUpdates.size>0){let at=sl(ot.width,ot.height,M.format,M.type);for(let tt of M.layerUpdates){let Ct=ot.data.subarray(tt*at/ot.data.BYTES_PER_ELEMENT,(tt+1)*at/ot.data.BYTES_PER_ELEMENT);e.texSubImage3D(i.TEXTURE_2D_ARRAY,0,0,0,tt,ot.width,ot.height,1,yt,Ot,Ct)}M.clearLayerUpdates()}else e.texSubImage3D(i.TEXTURE_2D_ARRAY,0,0,0,0,ot.width,ot.height,ot.depth,yt,Ot,ot.data)}else e.texImage3D(i.TEXTURE_2D_ARRAY,0,It,ot.width,ot.height,ot.depth,0,yt,Ot,ot.data);else if(M.isData3DTexture)D?(ct&&e.texStorage3D(i.TEXTURE_3D,bt,It,ot.width,ot.height,ot.depth),pt&&e.texSubImage3D(i.TEXTURE_3D,0,0,0,0,ot.width,ot.height,ot.depth,yt,Ot,ot.data)):e.texImage3D(i.TEXTURE_3D,0,It,ot.width,ot.height,ot.depth,0,yt,Ot,ot.data);else if(M.isFramebufferTexture){if(ct)if(D)e.texStorage2D(i.TEXTURE_2D,bt,It,ot.width,ot.height);else{let at=ot.width,tt=ot.height;for(let Ct=0;Ct<bt;Ct++)e.texImage2D(i.TEXTURE_2D,Ct,It,at,tt,0,yt,Ot,null),at>>=1,tt>>=1}}else if(Gt.length>0){if(D&&ct){let at=zt(Gt[0]);e.texStorage2D(i.TEXTURE_2D,bt,It,at.width,at.height)}for(let at=0,tt=Gt.length;at<tt;at++)_t=Gt[at],D?pt&&e.texSubImage2D(i.TEXTURE_2D,at,0,0,yt,Ot,_t):e.texImage2D(i.TEXTURE_2D,at,It,yt,Ot,_t);M.generateMipmaps=!1}else if(D){if(ct){let at=zt(ot);e.texStorage2D(i.TEXTURE_2D,bt,It,at.width,at.height)}pt&&e.texSubImage2D(i.TEXTURE_2D,0,0,0,yt,Ot,ot)}else e.texImage2D(i.TEXTURE_2D,0,It,yt,Ot,ot);m(M)&&d(Y),Rt.__version=Z.version,M.onUpdate&&M.onUpdate(M)}C.__version=M.version}function et(C,M,V){if(M.image.length!==6)return;let Y=St(C,M),nt=M.source;e.bindTexture(i.TEXTURE_CUBE_MAP,C.__webglTexture,i.TEXTURE0+V);let Z=n.get(nt);if(nt.version!==Z.__version||Y===!0){e.activeTexture(i.TEXTURE0+V);let Rt=$t.getPrimaries($t.workingColorSpace),ht=M.colorSpace===Dn?null:$t.getPrimaries(M.colorSpace),wt=M.colorSpace===Dn||Rt===ht?i.NONE:i.BROWSER_DEFAULT_WEBGL;i.pixelStorei(i.UNPACK_FLIP_Y_WEBGL,M.flipY),i.pixelStorei(i.UNPACK_PREMULTIPLY_ALPHA_WEBGL,M.premultiplyAlpha),i.pixelStorei(i.UNPACK_ALIGNMENT,M.unpackAlignment),i.pixelStorei(i.UNPACK_COLORSPACE_CONVERSION_WEBGL,wt);let At=M.isCompressedTexture||M.image[0].isCompressedTexture,ot=M.image[0]&&M.image[0].isDataTexture,yt=[];for(let tt=0;tt<6;tt++)!At&&!ot?yt[tt]=v(M.image[tt],!0,s.maxCubemapSize):yt[tt]=ot?M.image[tt].image:M.image[tt],yt[tt]=kt(M,yt[tt]);let Ot=yt[0],It=r.convert(M.format,M.colorSpace),_t=r.convert(M.type),Gt=x(M.internalFormat,It,_t,M.colorSpace),D=M.isVideoTexture!==!0,ct=Z.__version===void 0||Y===!0,pt=nt.dataReady,bt=E(M,Ot);ut(i.TEXTURE_CUBE_MAP,M);let at;if(At){D&&ct&&e.texStorage2D(i.TEXTURE_CUBE_MAP,bt,Gt,Ot.width,Ot.height);for(let tt=0;tt<6;tt++){at=yt[tt].mipmaps;for(let Ct=0;Ct<at.length;Ct++){let Vt=at[Ct];M.format!==Ye?It!==null?D?pt&&e.compressedTexSubImage2D(i.TEXTURE_CUBE_MAP_POSITIVE_X+tt,Ct,0,0,Vt.width,Vt.height,It,Vt.data):e.compressedTexImage2D(i.TEXTURE_CUBE_MAP_POSITIVE_X+tt,Ct,Gt,Vt.width,Vt.height,0,Vt.data):console.warn("THREE.WebGLRenderer: Attempt to load unsupported compressed texture format in .setTextureCube()"):D?pt&&e.texSubImage2D(i.TEXTURE_CUBE_MAP_POSITIVE_X+tt,Ct,0,0,Vt.width,Vt.height,It,_t,Vt.data):e.texImage2D(i.TEXTURE_CUBE_MAP_POSITIVE_X+tt,Ct,Gt,Vt.width,Vt.height,0,It,_t,Vt.data)}}}else{if(at=M.mipmaps,D&&ct){at.length>0&&bt++;let tt=zt(yt[0]);e.texStorage2D(i.TEXTURE_CUBE_MAP,bt,Gt,tt.width,tt.height)}for(let tt=0;tt<6;tt++)if(ot){D?pt&&e.texSubImage2D(i.TEXTURE_CUBE_MAP_POSITIVE_X+tt,0,0,0,yt[tt].width,yt[tt].height,It,_t,yt[tt].data):e.texImage2D(i.TEXTURE_CUBE_MAP_POSITIVE_X+tt,0,Gt,yt[tt].width,yt[tt].height,0,It,_t,yt[tt].data);for(let Ct=0;Ct<at.length;Ct++){let se=at[Ct].image[tt].image;D?pt&&e.texSubImage2D(i.TEXTURE_CUBE_MAP_POSITIVE_X+tt,Ct+1,0,0,se.width,se.height,It,_t,se.data):e.texImage2D(i.TEXTURE_CUBE_MAP_POSITIVE_X+tt,Ct+1,Gt,se.width,se.height,0,It,_t,se.data)}}else{D?pt&&e.texSubImage2D(i.TEXTURE_CUBE_MAP_POSITIVE_X+tt,0,0,0,It,_t,yt[tt]):e.texImage2D(i.TEXTURE_CUBE_MAP_POSITIVE_X+tt,0,Gt,It,_t,yt[tt]);for(let Ct=0;Ct<at.length;Ct++){let Vt=at[Ct];D?pt&&e.texSubImage2D(i.TEXTURE_CUBE_MAP_POSITIVE_X+tt,Ct+1,0,0,It,_t,Vt.image[tt]):e.texImage2D(i.TEXTURE_CUBE_MAP_POSITIVE_X+tt,Ct+1,Gt,It,_t,Vt.image[tt])}}}m(M)&&d(i.TEXTURE_CUBE_MAP),Z.__version=nt.version,M.onUpdate&&M.onUpdate(M)}C.__version=M.version}function Mt(C,M,V,Y,nt,Z){let Rt=r.convert(V.format,V.colorSpace),ht=r.convert(V.type),wt=x(V.internalFormat,Rt,ht,V.colorSpace),At=n.get(M),ot=n.get(V);if(ot.__renderTarget=M,!At.__hasExternalTextures){let yt=Math.max(1,M.width>>Z),Ot=Math.max(1,M.height>>Z);nt===i.TEXTURE_3D||nt===i.TEXTURE_2D_ARRAY?e.texImage3D(nt,Z,wt,yt,Ot,M.depth,0,Rt,ht,null):e.texImage2D(nt,Z,wt,yt,Ot,0,Rt,ht,null)}e.bindFramebuffer(i.FRAMEBUFFER,C),rt(M)?a.framebufferTexture2DMultisampleEXT(i.FRAMEBUFFER,Y,nt,ot.__webglTexture,0,dt(M)):(nt===i.TEXTURE_2D||nt>=i.TEXTURE_CUBE_MAP_POSITIVE_X&&nt<=i.TEXTURE_CUBE_MAP_NEGATIVE_Z)&&i.framebufferTexture2D(i.FRAMEBUFFER,Y,nt,ot.__webglTexture,Z),e.bindFramebuffer(i.FRAMEBUFFER,null)}function Pt(C,M,V){if(i.bindRenderbuffer(i.RENDERBUFFER,C),M.depthBuffer){let Y=M.depthTexture,nt=Y&&Y.isDepthTexture?Y.type:null,Z=_(M.stencilBuffer,nt),Rt=M.stencilBuffer?i.DEPTH_STENCIL_ATTACHMENT:i.DEPTH_ATTACHMENT,ht=dt(M);rt(M)?a.renderbufferStorageMultisampleEXT(i.RENDERBUFFER,ht,Z,M.width,M.height):V?i.renderbufferStorageMultisample(i.RENDERBUFFER,ht,Z,M.width,M.height):i.renderbufferStorage(i.RENDERBUFFER,Z,M.width,M.height),i.framebufferRenderbuffer(i.FRAMEBUFFER,Rt,i.RENDERBUFFER,C)}else{let Y=M.textures;for(let nt=0;nt<Y.length;nt++){let Z=Y[nt],Rt=r.convert(Z.format,Z.colorSpace),ht=r.convert(Z.type),wt=x(Z.internalFormat,Rt,ht,Z.colorSpace),At=dt(M);V&&rt(M)===!1?i.renderbufferStorageMultisample(i.RENDERBUFFER,At,wt,M.width,M.height):rt(M)?a.renderbufferStorageMultisampleEXT(i.RENDERBUFFER,At,wt,M.width,M.height):i.renderbufferStorage(i.RENDERBUFFER,wt,M.width,M.height)}}i.bindRenderbuffer(i.RENDERBUFFER,null)}function Et(C,M){if(M&&M.isWebGLCubeRenderTarget)throw new Error("Depth Texture with cube render targets is not supported");if(e.bindFramebuffer(i.FRAMEBUFFER,C),!(M.depthTexture&&M.depthTexture.isDepthTexture))throw new Error("renderTarget.depthTexture must be an instance of THREE.DepthTexture");let Y=n.get(M.depthTexture);Y.__renderTarget=M,(!Y.__webglTexture||M.depthTexture.image.width!==M.width||M.depthTexture.image.height!==M.height)&&(M.depthTexture.image.width=M.width,M.depthTexture.image.height=M.height,M.depthTexture.needsUpdate=!0),F(M.depthTexture,0);let nt=Y.__webglTexture,Z=dt(M);if(M.depthTexture.format===Fi)rt(M)?a.framebufferTexture2DMultisampleEXT(i.FRAMEBUFFER,i.DEPTH_ATTACHMENT,i.TEXTURE_2D,nt,0,Z):i.framebufferTexture2D(i.FRAMEBUFFER,i.DEPTH_ATTACHMENT,i.TEXTURE_2D,nt,0);else if(M.depthTexture.format===Zi)rt(M)?a.framebufferTexture2DMultisampleEXT(i.FRAMEBUFFER,i.DEPTH_STENCIL_ATTACHMENT,i.TEXTURE_2D,nt,0,Z):i.framebufferTexture2D(i.FRAMEBUFFER,i.DEPTH_STENCIL_ATTACHMENT,i.TEXTURE_2D,nt,0);else throw new Error("Unknown depthTexture format")}function Zt(C){let M=n.get(C),V=C.isWebGLCubeRenderTarget===!0;if(M.__boundDepthTexture!==C.depthTexture){let Y=C.depthTexture;if(M.__depthDisposeCallback&&M.__depthDisposeCallback(),Y){let nt=()=>{delete M.__boundDepthTexture,delete M.__depthDisposeCallback,Y.removeEventListener("dispose",nt)};Y.addEventListener("dispose",nt),M.__depthDisposeCallback=nt}M.__boundDepthTexture=Y}if(C.depthTexture&&!M.__autoAllocateDepthBuffer){if(V)throw new Error("target.depthTexture not supported in Cube render targets");let Y=C.texture.mipmaps;Y&&Y.length>0?Et(M.__webglFramebuffer[0],C):Et(M.__webglFramebuffer,C)}else if(V){M.__webglDepthbuffer=[];for(let Y=0;Y<6;Y++)if(e.bindFramebuffer(i.FRAMEBUFFER,M.__webglFramebuffer[Y]),M.__webglDepthbuffer[Y]===void 0)M.__webglDepthbuffer[Y]=i.createRenderbuffer(),Pt(M.__webglDepthbuffer[Y],C,!1);else{let nt=C.stencilBuffer?i.DEPTH_STENCIL_ATTACHMENT:i.DEPTH_ATTACHMENT,Z=M.__webglDepthbuffer[Y];i.bindRenderbuffer(i.RENDERBUFFER,Z),i.framebufferRenderbuffer(i.FRAMEBUFFER,nt,i.RENDERBUFFER,Z)}}else{let Y=C.texture.mipmaps;if(Y&&Y.length>0?e.bindFramebuffer(i.FRAMEBUFFER,M.__webglFramebuffer[0]):e.bindFramebuffer(i.FRAMEBUFFER,M.__webglFramebuffer),M.__webglDepthbuffer===void 0)M.__webglDepthbuffer=i.createRenderbuffer(),Pt(M.__webglDepthbuffer,C,!1);else{let nt=C.stencilBuffer?i.DEPTH_STENCIL_ATTACHMENT:i.DEPTH_ATTACHMENT,Z=M.__webglDepthbuffer;i.bindRenderbuffer(i.RENDERBUFFER,Z),i.framebufferRenderbuffer(i.FRAMEBUFFER,nt,i.RENDERBUFFER,Z)}}e.bindFramebuffer(i.FRAMEBUFFER,null)}function ie(C,M,V){let Y=n.get(C);M!==void 0&&Mt(Y.__webglFramebuffer,C,C.texture,i.COLOR_ATTACHMENT0,i.TEXTURE_2D,0),V!==void 0&&Zt(C)}function P(C){let M=C.texture,V=n.get(C),Y=n.get(M);C.addEventListener("dispose",A);let nt=C.textures,Z=C.isWebGLCubeRenderTarget===!0,Rt=nt.length>1;if(Rt||(Y.__webglTexture===void 0&&(Y.__webglTexture=i.createTexture()),Y.__version=M.version,o.memory.textures++),Z){V.__webglFramebuffer=[];for(let ht=0;ht<6;ht++)if(M.mipmaps&&M.mipmaps.length>0){V.__webglFramebuffer[ht]=[];for(let wt=0;wt<M.mipmaps.length;wt++)V.__webglFramebuffer[ht][wt]=i.createFramebuffer()}else V.__webglFramebuffer[ht]=i.createFramebuffer()}else{if(M.mipmaps&&M.mipmaps.length>0){V.__webglFramebuffer=[];for(let ht=0;ht<M.mipmaps.length;ht++)V.__webglFramebuffer[ht]=i.createFramebuffer()}else V.__webglFramebuffer=i.createFramebuffer();if(Rt)for(let ht=0,wt=nt.length;ht<wt;ht++){let At=n.get(nt[ht]);At.__webglTexture===void 0&&(At.__webglTexture=i.createTexture(),o.memory.textures++)}if(C.samples>0&&rt(C)===!1){V.__webglMultisampledFramebuffer=i.createFramebuffer(),V.__webglColorRenderbuffer=[],e.bindFramebuffer(i.FRAMEBUFFER,V.__webglMultisampledFramebuffer);for(let ht=0;ht<nt.length;ht++){let wt=nt[ht];V.__webglColorRenderbuffer[ht]=i.createRenderbuffer(),i.bindRenderbuffer(i.RENDERBUFFER,V.__webglColorRenderbuffer[ht]);let At=r.convert(wt.format,wt.colorSpace),ot=r.convert(wt.type),yt=x(wt.internalFormat,At,ot,wt.colorSpace,C.isXRRenderTarget===!0),Ot=dt(C);i.renderbufferStorageMultisample(i.RENDERBUFFER,Ot,yt,C.width,C.height),i.framebufferRenderbuffer(i.FRAMEBUFFER,i.COLOR_ATTACHMENT0+ht,i.RENDERBUFFER,V.__webglColorRenderbuffer[ht])}i.bindRenderbuffer(i.RENDERBUFFER,null),C.depthBuffer&&(V.__webglDepthRenderbuffer=i.createRenderbuffer(),Pt(V.__webglDepthRenderbuffer,C,!0)),e.bindFramebuffer(i.FRAMEBUFFER,null)}}if(Z){e.bindTexture(i.TEXTURE_CUBE_MAP,Y.__webglTexture),ut(i.TEXTURE_CUBE_MAP,M);for(let ht=0;ht<6;ht++)if(M.mipmaps&&M.mipmaps.length>0)for(let wt=0;wt<M.mipmaps.length;wt++)Mt(V.__webglFramebuffer[ht][wt],C,M,i.COLOR_ATTACHMENT0,i.TEXTURE_CUBE_MAP_POSITIVE_X+ht,wt);else Mt(V.__webglFramebuffer[ht],C,M,i.COLOR_ATTACHMENT0,i.TEXTURE_CUBE_MAP_POSITIVE_X+ht,0);m(M)&&d(i.TEXTURE_CUBE_MAP),e.unbindTexture()}else if(Rt){for(let ht=0,wt=nt.length;ht<wt;ht++){let At=nt[ht],ot=n.get(At),yt=i.TEXTURE_2D;(C.isWebGL3DRenderTarget||C.isWebGLArrayRenderTarget)&&(yt=C.isWebGL3DRenderTarget?i.TEXTURE_3D:i.TEXTURE_2D_ARRAY),e.bindTexture(yt,ot.__webglTexture),ut(yt,At),Mt(V.__webglFramebuffer,C,At,i.COLOR_ATTACHMENT0+ht,yt,0),m(At)&&d(yt)}e.unbindTexture()}else{let ht=i.TEXTURE_2D;if((C.isWebGL3DRenderTarget||C.isWebGLArrayRenderTarget)&&(ht=C.isWebGL3DRenderTarget?i.TEXTURE_3D:i.TEXTURE_2D_ARRAY),e.bindTexture(ht,Y.__webglTexture),ut(ht,M),M.mipmaps&&M.mipmaps.length>0)for(let wt=0;wt<M.mipmaps.length;wt++)Mt(V.__webglFramebuffer[wt],C,M,i.COLOR_ATTACHMENT0,ht,wt);else Mt(V.__webglFramebuffer,C,M,i.COLOR_ATTACHMENT0,ht,0);m(M)&&d(ht),e.unbindTexture()}C.depthBuffer&&Zt(C)}function st(C){let M=C.textures;for(let V=0,Y=M.length;V<Y;V++){let nt=M[V];if(m(nt)){let Z=g(C),Rt=n.get(nt).__webglTexture;e.bindTexture(Z,Rt),d(Z),e.unbindTexture()}}}let j=[],K=[];function $(C){if(C.samples>0){if(rt(C)===!1){let M=C.textures,V=C.width,Y=C.height,nt=i.COLOR_BUFFER_BIT,Z=C.stencilBuffer?i.DEPTH_STENCIL_ATTACHMENT:i.DEPTH_ATTACHMENT,Rt=n.get(C),ht=M.length>1;if(ht)for(let At=0;At<M.length;At++)e.bindFramebuffer(i.FRAMEBUFFER,Rt.__webglMultisampledFramebuffer),i.framebufferRenderbuffer(i.FRAMEBUFFER,i.COLOR_ATTACHMENT0+At,i.RENDERBUFFER,null),e.bindFramebuffer(i.FRAMEBUFFER,Rt.__webglFramebuffer),i.framebufferTexture2D(i.DRAW_FRAMEBUFFER,i.COLOR_ATTACHMENT0+At,i.TEXTURE_2D,null,0);e.bindFramebuffer(i.READ_FRAMEBUFFER,Rt.__webglMultisampledFramebuffer);let wt=C.texture.mipmaps;wt&&wt.length>0?e.bindFramebuffer(i.DRAW_FRAMEBUFFER,Rt.__webglFramebuffer[0]):e.bindFramebuffer(i.DRAW_FRAMEBUFFER,Rt.__webglFramebuffer);for(let At=0;At<M.length;At++){if(C.resolveDepthBuffer&&(C.depthBuffer&&(nt|=i.DEPTH_BUFFER_BIT),C.stencilBuffer&&C.resolveStencilBuffer&&(nt|=i.STENCIL_BUFFER_BIT)),ht){i.framebufferRenderbuffer(i.READ_FRAMEBUFFER,i.COLOR_ATTACHMENT0,i.RENDERBUFFER,Rt.__webglColorRenderbuffer[At]);let ot=n.get(M[At]).__webglTexture;i.framebufferTexture2D(i.DRAW_FRAMEBUFFER,i.COLOR_ATTACHMENT0,i.TEXTURE_2D,ot,0)}i.blitFramebuffer(0,0,V,Y,0,0,V,Y,nt,i.NEAREST),c===!0&&(j.length=0,K.length=0,j.push(i.COLOR_ATTACHMENT0+At),C.depthBuffer&&C.resolveDepthBuffer===!1&&(j.push(Z),K.push(Z),i.invalidateFramebuffer(i.DRAW_FRAMEBUFFER,K)),i.invalidateFramebuffer(i.READ_FRAMEBUFFER,j))}if(e.bindFramebuffer(i.READ_FRAMEBUFFER,null),e.bindFramebuffer(i.DRAW_FRAMEBUFFER,null),ht)for(let At=0;At<M.length;At++){e.bindFramebuffer(i.FRAMEBUFFER,Rt.__webglMultisampledFramebuffer),i.framebufferRenderbuffer(i.FRAMEBUFFER,i.COLOR_ATTACHMENT0+At,i.RENDERBUFFER,Rt.__webglColorRenderbuffer[At]);let ot=n.get(M[At]).__webglTexture;e.bindFramebuffer(i.FRAMEBUFFER,Rt.__webglFramebuffer),i.framebufferTexture2D(i.DRAW_FRAMEBUFFER,i.COLOR_ATTACHMENT0+At,i.TEXTURE_2D,ot,0)}e.bindFramebuffer(i.DRAW_FRAMEBUFFER,Rt.__webglMultisampledFramebuffer)}else if(C.depthBuffer&&C.resolveDepthBuffer===!1&&c){let M=C.stencilBuffer?i.DEPTH_STENCIL_ATTACHMENT:i.DEPTH_ATTACHMENT;i.invalidateFramebuffer(i.DRAW_FRAMEBUFFER,[M])}}}function dt(C){return Math.min(s.maxSamples,C.samples)}function rt(C){let M=n.get(C);return C.samples>0&&t.has("WEBGL_multisampled_render_to_texture")===!0&&M.__useRenderToTexture!==!1}function ft(C){let M=o.render.frame;u.get(C)!==M&&(u.set(C,M),C.update())}function kt(C,M){let V=C.colorSpace,Y=C.format,nt=C.type;return C.isCompressedTexture===!0||C.isVideoTexture===!0||V!==ci&&V!==Dn&&($t.getTransfer(V)===jt?(Y!==Ye||nt!==sn)&&console.warn("THREE.WebGLTextures: sRGB encoded textures have to use RGBAFormat and UnsignedByteType."):console.error("THREE.WebGLTextures: Unsupported texture color space:",V)),M}function zt(C){return typeof HTMLImageElement<"u"&&C instanceof HTMLImageElement?(l.width=C.naturalWidth||C.width,l.height=C.naturalHeight||C.height):typeof VideoFrame<"u"&&C instanceof VideoFrame?(l.width=C.displayWidth,l.height=C.displayHeight):(l.width=C.width,l.height=C.height),l}this.allocateTextureUnit=L,this.resetTextureUnits=N,this.setTexture2D=F,this.setTexture2DArray=B,this.setTexture3D=G,this.setTextureCube=H,this.rebindTextures=ie,this.setupRenderTarget=P,this.updateRenderTargetMipmap=st,this.updateMultisampleRenderTarget=$,this.setupDepthRenderbuffer=Zt,this.setupFrameBufferTexture=Mt,this.useMultisampledRTT=rt}function Sg(i,t){function e(n,s=Dn){let r,o=$t.getTransfer(s);if(n===sn)return i.UNSIGNED_BYTE;if(n===so)return i.UNSIGNED_SHORT_4_4_4_4;if(n===ro)return i.UNSIGNED_SHORT_5_5_5_1;if(n===Wa)return i.UNSIGNED_INT_5_9_9_9_REV;if(n===Xa)return i.UNSIGNED_INT_10F_11F_11F_REV;if(n===Ha)return i.BYTE;if(n===Ga)return i.SHORT;if(n===Xi)return i.UNSIGNED_SHORT;if(n===io)return i.INT;if(n===Kn)return i.UNSIGNED_INT;if(n===un)return i.FLOAT;if(n===qi)return i.HALF_FLOAT;if(n===qa)return i.ALPHA;if(n===Ya)return i.RGB;if(n===Ye)return i.RGBA;if(n===Fi)return i.DEPTH_COMPONENT;if(n===Zi)return i.DEPTH_STENCIL;if(n===Za)return i.RED;if(n===oo)return i.RED_INTEGER;if(n===Ja)return i.RG;if(n===ao)return i.RG_INTEGER;if(n===lo)return i.RGBA_INTEGER;if(n===zs||n===ks||n===Vs||n===Hs)if(o===jt)if(r=t.get("WEBGL_compressed_texture_s3tc_srgb"),r!==null){if(n===zs)return r.COMPRESSED_SRGB_S3TC_DXT1_EXT;if(n===ks)return r.COMPRESSED_SRGB_ALPHA_S3TC_DXT1_EXT;if(n===Vs)return r.COMPRESSED_SRGB_ALPHA_S3TC_DXT3_EXT;if(n===Hs)return r.COMPRESSED_SRGB_ALPHA_S3TC_DXT5_EXT}else return null;else if(r=t.get("WEBGL_compressed_texture_s3tc"),r!==null){if(n===zs)return r.COMPRESSED_RGB_S3TC_DXT1_EXT;if(n===ks)return r.COMPRESSED_RGBA_S3TC_DXT1_EXT;if(n===Vs)return r.COMPRESSED_RGBA_S3TC_DXT3_EXT;if(n===Hs)return r.COMPRESSED_RGBA_S3TC_DXT5_EXT}else return null;if(n===co||n===ho||n===uo||n===fo)if(r=t.get("WEBGL_compressed_texture_pvrtc"),r!==null){if(n===co)return r.COMPRESSED_RGB_PVRTC_4BPPV1_IMG;if(n===ho)return r.COMPRESSED_RGB_PVRTC_2BPPV1_IMG;if(n===uo)return r.COMPRESSED_RGBA_PVRTC_4BPPV1_IMG;if(n===fo)return r.COMPRESSED_RGBA_PVRTC_2BPPV1_IMG}else return null;if(n===po||n===mo||n===go)if(r=t.get("WEBGL_compressed_texture_etc"),r!==null){if(n===po||n===mo)return o===jt?r.COMPRESSED_SRGB8_ETC2:r.COMPRESSED_RGB8_ETC2;if(n===go)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ETC2_EAC:r.COMPRESSED_RGBA8_ETC2_EAC}else return null;if(n===_o||n===xo||n===yo||n===vo||n===Mo||n===So||n===bo||n===To||n===Eo||n===wo||n===Ao||n===Co||n===Ro||n===Io)if(r=t.get("WEBGL_compressed_texture_astc"),r!==null){if(n===_o)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_4x4_KHR:r.COMPRESSED_RGBA_ASTC_4x4_KHR;if(n===xo)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_5x4_KHR:r.COMPRESSED_RGBA_ASTC_5x4_KHR;if(n===yo)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_5x5_KHR:r.COMPRESSED_RGBA_ASTC_5x5_KHR;if(n===vo)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_6x5_KHR:r.COMPRESSED_RGBA_ASTC_6x5_KHR;if(n===Mo)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_6x6_KHR:r.COMPRESSED_RGBA_ASTC_6x6_KHR;if(n===So)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_8x5_KHR:r.COMPRESSED_RGBA_ASTC_8x5_KHR;if(n===bo)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_8x6_KHR:r.COMPRESSED_RGBA_ASTC_8x6_KHR;if(n===To)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_8x8_KHR:r.COMPRESSED_RGBA_ASTC_8x8_KHR;if(n===Eo)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_10x5_KHR:r.COMPRESSED_RGBA_ASTC_10x5_KHR;if(n===wo)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_10x6_KHR:r.COMPRESSED_RGBA_ASTC_10x6_KHR;if(n===Ao)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_10x8_KHR:r.COMPRESSED_RGBA_ASTC_10x8_KHR;if(n===Co)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_10x10_KHR:r.COMPRESSED_RGBA_ASTC_10x10_KHR;if(n===Ro)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_12x10_KHR:r.COMPRESSED_RGBA_ASTC_12x10_KHR;if(n===Io)return o===jt?r.COMPRESSED_SRGB8_ALPHA8_ASTC_12x12_KHR:r.COMPRESSED_RGBA_ASTC_12x12_KHR}else return null;if(n===Po||n===Lo||n===Do)if(r=t.get("EXT_texture_compression_bptc"),r!==null){if(n===Po)return o===jt?r.COMPRESSED_SRGB_ALPHA_BPTC_UNORM_EXT:r.COMPRESSED_RGBA_BPTC_UNORM_EXT;if(n===Lo)return r.COMPRESSED_RGB_BPTC_SIGNED_FLOAT_EXT;if(n===Do)return r.COMPRESSED_RGB_BPTC_UNSIGNED_FLOAT_EXT}else return null;if(n===Uo||n===No||n===Fo||n===Oo)if(r=t.get("EXT_texture_compression_rgtc"),r!==null){if(n===Uo)return r.COMPRESSED_RED_RGTC1_EXT;if(n===No)return r.COMPRESSED_SIGNED_RED_RGTC1_EXT;if(n===Fo)return r.COMPRESSED_RED_GREEN_RGTC2_EXT;if(n===Oo)return r.COMPRESSED_SIGNED_RED_GREEN_RGTC2_EXT}else return null;return n===Yi?i.UNSIGNED_INT_24_8:i[n]!==void 0?i[n]:null}return{convert:e}}var bg=`
void main() {

	gl_Position = vec4( position, 1.0 );

}`,Tg=`
uniform sampler2DArray depthColor;
uniform float depthWidth;
uniform float depthHeight;

void main() {

	vec2 coord = vec2( gl_FragCoord.x / depthWidth, gl_FragCoord.y / depthHeight );

	if ( coord.x >= 1.0 ) {

		gl_FragDepth = texture( depthColor, vec3( coord.x - 1.0, coord.y, 1 ) ).r;

	} else {

		gl_FragDepth = texture( depthColor, vec3( coord.x, coord.y, 0 ) ).r;

	}

}`,_l=class{constructor(){this.texture=null,this.mesh=null,this.depthNear=0,this.depthFar=0}init(t,e){if(this.texture===null){let n=new bs(t.texture);(t.depthNear!==e.depthNear||t.depthFar!==e.depthFar)&&(this.depthNear=t.depthNear,this.depthFar=t.depthFar),this.texture=n}}getMesh(t){if(this.texture!==null&&this.mesh===null){let e=t.cameras[0].viewport,n=new nn({vertexShader:bg,fragmentShader:Tg,uniforms:{depthColor:{value:this.texture},depthWidth:{value:e.z},depthHeight:{value:e.w}}});this.mesh=new ge(new Cn(20,20),n)}return this.mesh}reset(){this.texture=null,this.mesh=null}getDepthTexture(){return this.texture}},xl=class extends bn{constructor(t,e){super();let n=this,s=null,r=1,o=null,a="local-floor",c=1,l=null,u=null,h=null,p=null,f=null,y=null,v=typeof XRWebGLBinding<"u",m=new _l,d={},g=e.getContextAttributes(),x=null,_=null,E=[],T=[],A=new gt,I=null,b=new Te;b.viewport=new de;let S=new Te;S.viewport=new de;let R=[b,S],N=new qr,L=null,z=null;this.cameraAutoUpdate=!0,this.enabled=!1,this.isPresenting=!1,this.getController=function(J){let et=E[J];return et===void 0&&(et=new Vi,E[J]=et),et.getTargetRaySpace()},this.getControllerGrip=function(J){let et=E[J];return et===void 0&&(et=new Vi,E[J]=et),et.getGripSpace()},this.getHand=function(J){let et=E[J];return et===void 0&&(et=new Vi,E[J]=et),et.getHandSpace()};function F(J){let et=T.indexOf(J.inputSource);if(et===-1)return;let Mt=E[et];Mt!==void 0&&(Mt.update(J.inputSource,J.frame,l||o),Mt.dispatchEvent({type:J.type,data:J.inputSource}))}function B(){s.removeEventListener("select",F),s.removeEventListener("selectstart",F),s.removeEventListener("selectend",F),s.removeEventListener("squeeze",F),s.removeEventListener("squeezestart",F),s.removeEventListener("squeezeend",F),s.removeEventListener("end",B),s.removeEventListener("inputsourceschange",G);for(let J=0;J<E.length;J++){let et=T[J];et!==null&&(T[J]=null,E[J].disconnect(et))}L=null,z=null,m.reset();for(let J in d)delete d[J];t.setRenderTarget(x),f=null,p=null,h=null,s=null,_=null,qt.stop(),n.isPresenting=!1,t.setPixelRatio(I),t.setSize(A.width,A.height,!1),n.dispatchEvent({type:"sessionend"})}this.setFramebufferScaleFactor=function(J){r=J,n.isPresenting===!0&&console.warn("THREE.WebXRManager: Cannot change framebuffer scale while presenting.")},this.setReferenceSpaceType=function(J){a=J,n.isPresenting===!0&&console.warn("THREE.WebXRManager: Cannot change reference space type while presenting.")},this.getReferenceSpace=function(){return l||o},this.setReferenceSpace=function(J){l=J},this.getBaseLayer=function(){return p!==null?p:f},this.getBinding=function(){return h===null&&v&&(h=new XRWebGLBinding(s,e)),h},this.getFrame=function(){return y},this.getSession=function(){return s},this.setSession=async function(J){if(s=J,s!==null){if(x=t.getRenderTarget(),s.addEventListener("select",F),s.addEventListener("selectstart",F),s.addEventListener("selectend",F),s.addEventListener("squeeze",F),s.addEventListener("squeezestart",F),s.addEventListener("squeezeend",F),s.addEventListener("end",B),s.addEventListener("inputsourceschange",G),g.xrCompatible!==!0&&await e.makeXRCompatible(),I=t.getPixelRatio(),t.getSize(A),v&&"createProjectionLayer"in XRWebGLBinding.prototype){let Mt=null,Pt=null,Et=null;g.depth&&(Et=g.stencil?e.DEPTH24_STENCIL8:e.DEPTH_COMPONENT24,Mt=g.stencil?Zi:Fi,Pt=g.stencil?Yi:Kn);let Zt={colorFormat:e.RGBA8,depthFormat:Et,scaleFactor:r};h=this.getBinding(),p=h.createProjectionLayer(Zt),s.updateRenderState({layers:[p]}),t.setPixelRatio(1),t.setSize(p.textureWidth,p.textureHeight,!1),_=new ln(p.textureWidth,p.textureHeight,{format:Ye,type:sn,depthTexture:new Ss(p.textureWidth,p.textureHeight,Pt,void 0,void 0,void 0,void 0,void 0,void 0,Mt),stencilBuffer:g.stencil,colorSpace:t.outputColorSpace,samples:g.antialias?4:0,resolveDepthBuffer:p.ignoreDepthValues===!1,resolveStencilBuffer:p.ignoreDepthValues===!1})}else{let Mt={antialias:g.antialias,alpha:!0,depth:g.depth,stencil:g.stencil,framebufferScaleFactor:r};f=new XRWebGLLayer(s,e,Mt),s.updateRenderState({baseLayer:f}),t.setPixelRatio(1),t.setSize(f.framebufferWidth,f.framebufferHeight,!1),_=new ln(f.framebufferWidth,f.framebufferHeight,{format:Ye,type:sn,colorSpace:t.outputColorSpace,stencilBuffer:g.stencil,resolveDepthBuffer:f.ignoreDepthValues===!1,resolveStencilBuffer:f.ignoreDepthValues===!1})}_.isXRRenderTarget=!0,this.setFoveation(c),l=null,o=await s.requestReferenceSpace(a),qt.setContext(s),qt.start(),n.isPresenting=!0,n.dispatchEvent({type:"sessionstart"})}},this.getEnvironmentBlendMode=function(){if(s!==null)return s.environmentBlendMode},this.getDepthTexture=function(){return m.getDepthTexture()};function G(J){for(let et=0;et<J.removed.length;et++){let Mt=J.removed[et],Pt=T.indexOf(Mt);Pt>=0&&(T[Pt]=null,E[Pt].disconnect(Mt))}for(let et=0;et<J.added.length;et++){let Mt=J.added[et],Pt=T.indexOf(Mt);if(Pt===-1){for(let Zt=0;Zt<E.length;Zt++)if(Zt>=T.length){T.push(Mt),Pt=Zt;break}else if(T[Zt]===null){T[Zt]=Mt,Pt=Zt;break}if(Pt===-1)break}let Et=E[Pt];Et&&Et.connect(Mt)}}let H=new U,it=new U;function Q(J,et,Mt){H.setFromMatrixPosition(et.matrixWorld),it.setFromMatrixPosition(Mt.matrixWorld);let Pt=H.distanceTo(it),Et=et.projectionMatrix.elements,Zt=Mt.projectionMatrix.elements,ie=Et[14]/(Et[10]-1),P=Et[14]/(Et[10]+1),st=(Et[9]+1)/Et[5],j=(Et[9]-1)/Et[5],K=(Et[8]-1)/Et[0],$=(Zt[8]+1)/Zt[0],dt=ie*K,rt=ie*$,ft=Pt/(-K+$),kt=ft*-K;if(et.matrixWorld.decompose(J.position,J.quaternion,J.scale),J.translateX(kt),J.translateZ(ft),J.matrixWorld.compose(J.position,J.quaternion,J.scale),J.matrixWorldInverse.copy(J.matrixWorld).invert(),Et[10]===-1)J.projectionMatrix.copy(et.projectionMatrix),J.projectionMatrixInverse.copy(et.projectionMatrixInverse);else{let zt=ie+ft,C=P+ft,M=dt-kt,V=rt+(Pt-kt),Y=st*P/C*zt,nt=j*P/C*zt;J.projectionMatrix.makePerspective(M,V,Y,nt,zt,C),J.projectionMatrixInverse.copy(J.projectionMatrix).invert()}}function q(J,et){et===null?J.matrixWorld.copy(J.matrix):J.matrixWorld.multiplyMatrices(et.matrixWorld,J.matrix),J.matrixWorldInverse.copy(J.matrixWorld).invert()}this.updateCamera=function(J){if(s===null)return;let et=J.near,Mt=J.far;m.texture!==null&&(m.depthNear>0&&(et=m.depthNear),m.depthFar>0&&(Mt=m.depthFar)),N.near=S.near=b.near=et,N.far=S.far=b.far=Mt,(L!==N.near||z!==N.far)&&(s.updateRenderState({depthNear:N.near,depthFar:N.far}),L=N.near,z=N.far),N.layers.mask=J.layers.mask|6,b.layers.mask=N.layers.mask&3,S.layers.mask=N.layers.mask&5;let Pt=J.parent,Et=N.cameras;q(N,Pt);for(let Zt=0;Zt<Et.length;Zt++)q(Et[Zt],Pt);Et.length===2?Q(N,b,S):N.projectionMatrix.copy(b.projectionMatrix),ut(J,N,Pt)};function ut(J,et,Mt){Mt===null?J.matrix.copy(et.matrixWorld):(J.matrix.copy(Mt.matrixWorld),J.matrix.invert(),J.matrix.multiply(et.matrixWorld)),J.matrix.decompose(J.position,J.quaternion,J.scale),J.updateMatrixWorld(!0),J.projectionMatrix.copy(et.projectionMatrix),J.projectionMatrixInverse.copy(et.projectionMatrixInverse),J.isPerspectiveCamera&&(J.fov=br*2*Math.atan(1/J.projectionMatrix.elements[5]),J.zoom=1)}this.getCamera=function(){return N},this.getFoveation=function(){if(!(p===null&&f===null))return c},this.setFoveation=function(J){c=J,p!==null&&(p.fixedFoveation=J),f!==null&&f.fixedFoveation!==void 0&&(f.fixedFoveation=J)},this.hasDepthSensing=function(){return m.texture!==null},this.getDepthSensingMesh=function(){return m.getMesh(N)},this.getCameraTexture=function(J){return d[J]};let St=null;function Ft(J,et){if(u=et.getViewerPose(l||o),y=et,u!==null){let Mt=u.views;f!==null&&(t.setRenderTargetFramebuffer(_,f.framebuffer),t.setRenderTarget(_));let Pt=!1;Mt.length!==N.cameras.length&&(N.cameras.length=0,Pt=!0);for(let P=0;P<Mt.length;P++){let st=Mt[P],j=null;if(f!==null)j=f.getViewport(st);else{let $=h.getViewSubImage(p,st);j=$.viewport,P===0&&(t.setRenderTargetTextures(_,$.colorTexture,$.depthStencilTexture),t.setRenderTarget(_))}let K=R[P];K===void 0&&(K=new Te,K.layers.enable(P),K.viewport=new de,R[P]=K),K.matrix.fromArray(st.transform.matrix),K.matrix.decompose(K.position,K.quaternion,K.scale),K.projectionMatrix.fromArray(st.projectionMatrix),K.projectionMatrixInverse.copy(K.projectionMatrix).invert(),K.viewport.set(j.x,j.y,j.width,j.height),P===0&&(N.matrix.copy(K.matrix),N.matrix.decompose(N.position,N.quaternion,N.scale)),Pt===!0&&N.cameras.push(K)}let Et=s.enabledFeatures;if(Et&&Et.includes("depth-sensing")&&s.depthUsage=="gpu-optimized"&&v){h=n.getBinding();let P=h.getDepthInformation(Mt[0]);P&&P.isValid&&P.texture&&m.init(P,s.renderState)}if(Et&&Et.includes("camera-access")&&v){t.state.unbindTexture(),h=n.getBinding();for(let P=0;P<Mt.length;P++){let st=Mt[P].camera;if(st){let j=d[st];j||(j=new bs,d[st]=j);let K=h.getCameraImage(st);j.sourceTexture=K}}}}for(let Mt=0;Mt<E.length;Mt++){let Pt=T[Mt],Et=E[Mt];Pt!==null&&Et!==void 0&&Et.update(Pt,et,l||o)}St&&St(J,et),et.detectedPlanes&&n.dispatchEvent({type:"planesdetected",data:et}),y=null}let qt=new vh;qt.setAnimationLoop(Ft),this.setAnimationLoop=function(J){St=J},this.dispose=function(){}}},xi=new en,Eg=new re;function wg(i,t){function e(m,d){m.matrixAutoUpdate===!0&&m.updateMatrix(),d.value.copy(m.matrix)}function n(m,d){d.color.getRGB(m.fogColor.value,tl(i)),d.isFog?(m.fogNear.value=d.near,m.fogFar.value=d.far):d.isFogExp2&&(m.fogDensity.value=d.density)}function s(m,d,g,x,_){d.isMeshBasicMaterial||d.isMeshLambertMaterial?r(m,d):d.isMeshToonMaterial?(r(m,d),h(m,d)):d.isMeshPhongMaterial?(r(m,d),u(m,d)):d.isMeshStandardMaterial?(r(m,d),p(m,d),d.isMeshPhysicalMaterial&&f(m,d,_)):d.isMeshMatcapMaterial?(r(m,d),y(m,d)):d.isMeshDepthMaterial?r(m,d):d.isMeshDistanceMaterial?(r(m,d),v(m,d)):d.isMeshNormalMaterial?r(m,d):d.isLineBasicMaterial?(o(m,d),d.isLineDashedMaterial&&a(m,d)):d.isPointsMaterial?c(m,d,g,x):d.isSpriteMaterial?l(m,d):d.isShadowMaterial?(m.color.value.copy(d.color),m.opacity.value=d.opacity):d.isShaderMaterial&&(d.uniformsNeedUpdate=!1)}function r(m,d){m.opacity.value=d.opacity,d.color&&m.diffuse.value.copy(d.color),d.emissive&&m.emissive.value.copy(d.emissive).multiplyScalar(d.emissiveIntensity),d.map&&(m.map.value=d.map,e(d.map,m.mapTransform)),d.alphaMap&&(m.alphaMap.value=d.alphaMap,e(d.alphaMap,m.alphaMapTransform)),d.bumpMap&&(m.bumpMap.value=d.bumpMap,e(d.bumpMap,m.bumpMapTransform),m.bumpScale.value=d.bumpScale,d.side===Re&&(m.bumpScale.value*=-1)),d.normalMap&&(m.normalMap.value=d.normalMap,e(d.normalMap,m.normalMapTransform),m.normalScale.value.copy(d.normalScale),d.side===Re&&m.normalScale.value.negate()),d.displacementMap&&(m.displacementMap.value=d.displacementMap,e(d.displacementMap,m.displacementMapTransform),m.displacementScale.value=d.displacementScale,m.displacementBias.value=d.displacementBias),d.emissiveMap&&(m.emissiveMap.value=d.emissiveMap,e(d.emissiveMap,m.emissiveMapTransform)),d.specularMap&&(m.specularMap.value=d.specularMap,e(d.specularMap,m.specularMapTransform)),d.alphaTest>0&&(m.alphaTest.value=d.alphaTest);let g=t.get(d),x=g.envMap,_=g.envMapRotation;x&&(m.envMap.value=x,xi.copy(_),xi.x*=-1,xi.y*=-1,xi.z*=-1,x.isCubeTexture&&x.isRenderTargetTexture===!1&&(xi.y*=-1,xi.z*=-1),m.envMapRotation.value.setFromMatrix4(Eg.makeRotationFromEuler(xi)),m.flipEnvMap.value=x.isCubeTexture&&x.isRenderTargetTexture===!1?-1:1,m.reflectivity.value=d.reflectivity,m.ior.value=d.ior,m.refractionRatio.value=d.refractionRatio),d.lightMap&&(m.lightMap.value=d.lightMap,m.lightMapIntensity.value=d.lightMapIntensity,e(d.lightMap,m.lightMapTransform)),d.aoMap&&(m.aoMap.value=d.aoMap,m.aoMapIntensity.value=d.aoMapIntensity,e(d.aoMap,m.aoMapTransform))}function o(m,d){m.diffuse.value.copy(d.color),m.opacity.value=d.opacity,d.map&&(m.map.value=d.map,e(d.map,m.mapTransform))}function a(m,d){m.dashSize.value=d.dashSize,m.totalSize.value=d.dashSize+d.gapSize,m.scale.value=d.scale}function c(m,d,g,x){m.diffuse.value.copy(d.color),m.opacity.value=d.opacity,m.size.value=d.size*g,m.scale.value=x*.5,d.map&&(m.map.value=d.map,e(d.map,m.uvTransform)),d.alphaMap&&(m.alphaMap.value=d.alphaMap,e(d.alphaMap,m.alphaMapTransform)),d.alphaTest>0&&(m.alphaTest.value=d.alphaTest)}function l(m,d){m.diffuse.value.copy(d.color),m.opacity.value=d.opacity,m.rotation.value=d.rotation,d.map&&(m.map.value=d.map,e(d.map,m.mapTransform)),d.alphaMap&&(m.alphaMap.value=d.alphaMap,e(d.alphaMap,m.alphaMapTransform)),d.alphaTest>0&&(m.alphaTest.value=d.alphaTest)}function u(m,d){m.specular.value.copy(d.specular),m.shininess.value=Math.max(d.shininess,1e-4)}function h(m,d){d.gradientMap&&(m.gradientMap.value=d.gradientMap)}function p(m,d){m.metalness.value=d.metalness,d.metalnessMap&&(m.metalnessMap.value=d.metalnessMap,e(d.metalnessMap,m.metalnessMapTransform)),m.roughness.value=d.roughness,d.roughnessMap&&(m.roughnessMap.value=d.roughnessMap,e(d.roughnessMap,m.roughnessMapTransform)),d.envMap&&(m.envMapIntensity.value=d.envMapIntensity)}function f(m,d,g){m.ior.value=d.ior,d.sheen>0&&(m.sheenColor.value.copy(d.sheenColor).multiplyScalar(d.sheen),m.sheenRoughness.value=d.sheenRoughness,d.sheenColorMap&&(m.sheenColorMap.value=d.sheenColorMap,e(d.sheenColorMap,m.sheenColorMapTransform)),d.sheenRoughnessMap&&(m.sheenRoughnessMap.value=d.sheenRoughnessMap,e(d.sheenRoughnessMap,m.sheenRoughnessMapTransform))),d.clearcoat>0&&(m.clearcoat.value=d.clearcoat,m.clearcoatRoughness.value=d.clearcoatRoughness,d.clearcoatMap&&(m.clearcoatMap.value=d.clearcoatMap,e(d.clearcoatMap,m.clearcoatMapTransform)),d.clearcoatRoughnessMap&&(m.clearcoatRoughnessMap.value=d.clearcoatRoughnessMap,e(d.clearcoatRoughnessMap,m.clearcoatRoughnessMapTransform)),d.clearcoatNormalMap&&(m.clearcoatNormalMap.value=d.clearcoatNormalMap,e(d.clearcoatNormalMap,m.clearcoatNormalMapTransform),m.clearcoatNormalScale.value.copy(d.clearcoatNormalScale),d.side===Re&&m.clearcoatNormalScale.value.negate())),d.dispersion>0&&(m.dispersion.value=d.dispersion),d.iridescence>0&&(m.iridescence.value=d.iridescence,m.iridescenceIOR.value=d.iridescenceIOR,m.iridescenceThicknessMinimum.value=d.iridescenceThicknessRange[0],m.iridescenceThicknessMaximum.value=d.iridescenceThicknessRange[1],d.iridescenceMap&&(m.iridescenceMap.value=d.iridescenceMap,e(d.iridescenceMap,m.iridescenceMapTransform)),d.iridescenceThicknessMap&&(m.iridescenceThicknessMap.value=d.iridescenceThicknessMap,e(d.iridescenceThicknessMap,m.iridescenceThicknessMapTransform))),d.transmission>0&&(m.transmission.value=d.transmission,m.transmissionSamplerMap.value=g.texture,m.transmissionSamplerSize.value.set(g.width,g.height),d.transmissionMap&&(m.transmissionMap.value=d.transmissionMap,e(d.transmissionMap,m.transmissionMapTransform)),m.thickness.value=d.thickness,d.thicknessMap&&(m.thicknessMap.value=d.thicknessMap,e(d.thicknessMap,m.thicknessMapTransform)),m.attenuationDistance.value=d.attenuationDistance,m.attenuationColor.value.copy(d.attenuationColor)),d.anisotropy>0&&(m.anisotropyVector.value.set(d.anisotropy*Math.cos(d.anisotropyRotation),d.anisotropy*Math.sin(d.anisotropyRotation)),d.anisotropyMap&&(m.anisotropyMap.value=d.anisotropyMap,e(d.anisotropyMap,m.anisotropyMapTransform))),m.specularIntensity.value=d.specularIntensity,m.specularColor.value.copy(d.specularColor),d.specularColorMap&&(m.specularColorMap.value=d.specularColorMap,e(d.specularColorMap,m.specularColorMapTransform)),d.specularIntensityMap&&(m.specularIntensityMap.value=d.specularIntensityMap,e(d.specularIntensityMap,m.specularIntensityMapTransform))}function y(m,d){d.matcap&&(m.matcap.value=d.matcap)}function v(m,d){let g=t.get(d).light;m.referencePosition.value.setFromMatrixPosition(g.matrixWorld),m.nearDistance.value=g.shadow.camera.near,m.farDistance.value=g.shadow.camera.far}return{refreshFogUniforms:n,refreshMaterialUniforms:s}}function Ag(i,t,e,n){let s={},r={},o=[],a=i.getParameter(i.MAX_UNIFORM_BUFFER_BINDINGS);function c(g,x){let _=x.program;n.uniformBlockBinding(g,_)}function l(g,x){let _=s[g.id];_===void 0&&(y(g),_=u(g),s[g.id]=_,g.addEventListener("dispose",m));let E=x.program;n.updateUBOMapping(g,E);let T=t.render.frame;r[g.id]!==T&&(p(g),r[g.id]=T)}function u(g){let x=h();g.__bindingPointIndex=x;let _=i.createBuffer(),E=g.__size,T=g.usage;return i.bindBuffer(i.UNIFORM_BUFFER,_),i.bufferData(i.UNIFORM_BUFFER,E,T),i.bindBuffer(i.UNIFORM_BUFFER,null),i.bindBufferBase(i.UNIFORM_BUFFER,x,_),_}function h(){for(let g=0;g<a;g++)if(o.indexOf(g)===-1)return o.push(g),g;return console.error("THREE.WebGLRenderer: Maximum number of simultaneously usable uniforms groups reached."),0}function p(g){let x=s[g.id],_=g.uniforms,E=g.__cache;i.bindBuffer(i.UNIFORM_BUFFER,x);for(let T=0,A=_.length;T<A;T++){let I=Array.isArray(_[T])?_[T]:[_[T]];for(let b=0,S=I.length;b<S;b++){let R=I[b];if(f(R,T,b,E)===!0){let N=R.__offset,L=Array.isArray(R.value)?R.value:[R.value],z=0;for(let F=0;F<L.length;F++){let B=L[F],G=v(B);typeof B=="number"||typeof B=="boolean"?(R.__data[0]=B,i.bufferSubData(i.UNIFORM_BUFFER,N+z,R.__data)):B.isMatrix3?(R.__data[0]=B.elements[0],R.__data[1]=B.elements[1],R.__data[2]=B.elements[2],R.__data[3]=0,R.__data[4]=B.elements[3],R.__data[5]=B.elements[4],R.__data[6]=B.elements[5],R.__data[7]=0,R.__data[8]=B.elements[6],R.__data[9]=B.elements[7],R.__data[10]=B.elements[8],R.__data[11]=0):(B.toArray(R.__data,z),z+=G.storage/Float32Array.BYTES_PER_ELEMENT)}i.bufferSubData(i.UNIFORM_BUFFER,N,R.__data)}}}i.bindBuffer(i.UNIFORM_BUFFER,null)}function f(g,x,_,E){let T=g.value,A=x+"_"+_;if(E[A]===void 0)return typeof T=="number"||typeof T=="boolean"?E[A]=T:E[A]=T.clone(),!0;{let I=E[A];if(typeof T=="number"||typeof T=="boolean"){if(I!==T)return E[A]=T,!0}else if(I.equals(T)===!1)return I.copy(T),!0}return!1}function y(g){let x=g.uniforms,_=0,E=16;for(let A=0,I=x.length;A<I;A++){let b=Array.isArray(x[A])?x[A]:[x[A]];for(let S=0,R=b.length;S<R;S++){let N=b[S],L=Array.isArray(N.value)?N.value:[N.value];for(let z=0,F=L.length;z<F;z++){let B=L[z],G=v(B),H=_%E,it=H%G.boundary,Q=H+it;_+=it,Q!==0&&E-Q<G.storage&&(_+=E-Q),N.__data=new Float32Array(G.storage/Float32Array.BYTES_PER_ELEMENT),N.__offset=_,_+=G.storage}}}let T=_%E;return T>0&&(_+=E-T),g.__size=_,g.__cache={},this}function v(g){let x={boundary:0,storage:0};return typeof g=="number"||typeof g=="boolean"?(x.boundary=4,x.storage=4):g.isVector2?(x.boundary=8,x.storage=8):g.isVector3||g.isColor?(x.boundary=16,x.storage=12):g.isVector4?(x.boundary=16,x.storage=16):g.isMatrix3?(x.boundary=48,x.storage=48):g.isMatrix4?(x.boundary=64,x.storage=64):g.isTexture?console.warn("THREE.WebGLRenderer: Texture samplers can not be part of an uniforms group."):console.warn("THREE.WebGLRenderer: Unsupported uniform value type.",g),x}function m(g){let x=g.target;x.removeEventListener("dispose",m);let _=o.indexOf(x.__bindingPointIndex);o.splice(_,1),i.deleteBuffer(s[x.id]),delete s[x.id],delete r[x.id]}function d(){for(let g in s)i.deleteBuffer(s[g]);o=[],s={},r={}}return{bind:c,update:l,dispose:d}}var ji=class{constructor(t={}){let{canvas:e=Hc(),context:n=null,depth:s=!0,stencil:r=!1,alpha:o=!1,antialias:a=!1,premultipliedAlpha:c=!0,preserveDrawingBuffer:l=!1,powerPreference:u="default",failIfMajorPerformanceCaveat:h=!1,reversedDepthBuffer:p=!1}=t;this.isWebGLRenderer=!0;let f;if(n!==null){if(typeof WebGLRenderingContext<"u"&&n instanceof WebGLRenderingContext)throw new Error("THREE.WebGLRenderer: WebGL 1 is not supported since r163.");f=n.getContextAttributes().alpha}else f=o;let y=new Uint32Array(4),v=new Int32Array(4),m=null,d=null,g=[],x=[];this.domElement=e,this.debug={checkShaderErrors:!0,onShaderError:null},this.autoClear=!0,this.autoClearColor=!0,this.autoClearDepth=!0,this.autoClearStencil=!0,this.sortObjects=!0,this.clippingPlanes=[],this.localClippingEnabled=!1,this.toneMapping=Ln,this.toneMappingExposure=1,this.transmissionResolutionScale=1;let _=this,E=!1;this._outputColorSpace=Me;let T=0,A=0,I=null,b=-1,S=null,R=new de,N=new de,L=null,z=new Xt(0),F=0,B=e.width,G=e.height,H=1,it=null,Q=null,q=new de(0,0,B,G),ut=new de(0,0,B,G),St=!1,Ft=new Hi,qt=!1,J=!1,et=new re,Mt=new U,Pt=new de,Et={background:null,fog:null,environment:null,overrideMaterial:null,isScene:!0},Zt=!1;function ie(){return I===null?H:1}let P=n;function st(w,O){return e.getContext(w,O)}try{let w={alpha:!0,depth:s,stencil:r,antialias:a,premultipliedAlpha:c,preserveDrawingBuffer:l,powerPreference:u,failIfMajorPerformanceCaveat:h};if("setAttribute"in e&&e.setAttribute("data-engine",`three.js r${"180"}`),e.addEventListener("webglcontextlost",pt,!1),e.addEventListener("webglcontextrestored",bt,!1),e.addEventListener("webglcontextcreationerror",at,!1),P===null){let O="webgl2";if(P=st(O,w),P===null)throw st(O)?new Error("Error creating WebGL context with your selected attributes."):new Error("Error creating WebGL context.")}}catch(w){throw console.error("THREE.WebGLRenderer: "+w.message),w}let j,K,$,dt,rt,ft,kt,zt,C,M,V,Y,nt,Z,Rt,ht,wt,At,ot,yt,Ot,It,_t,Gt;function D(){j=new Xp(P),j.init(),It=new Sg(P,j),K=new Bp(P,j,t,It),$=new vg(P,j),K.reversedDepthBuffer&&p&&$.buffers.depth.setReversed(!0),dt=new Zp(P),rt=new ag,ft=new Mg(P,j,$,rt,K,It,dt),kt=new kp(_),zt=new Wp(_),C=new ju(P),_t=new Fp(P,C),M=new qp(P,C,dt,_t),V=new $p(P,M,C,dt),ot=new Jp(P,K,ft),ht=new zp(rt),Y=new og(_,kt,zt,j,K,_t,ht),nt=new wg(_,rt),Z=new cg,Rt=new mg(j),At=new Np(_,kt,zt,$,V,f,c),wt=new xg(_,V,K),Gt=new Ag(P,dt,K,$),yt=new Op(P,j,dt),Ot=new Yp(P,j,dt),dt.programs=Y.programs,_.capabilities=K,_.extensions=j,_.properties=rt,_.renderLists=Z,_.shadowMap=wt,_.state=$,_.info=dt}D();let ct=new xl(_,P);this.xr=ct,this.getContext=function(){return P},this.getContextAttributes=function(){return P.getContextAttributes()},this.forceContextLoss=function(){let w=j.get("WEBGL_lose_context");w&&w.loseContext()},this.forceContextRestore=function(){let w=j.get("WEBGL_lose_context");w&&w.restoreContext()},this.getPixelRatio=function(){return H},this.setPixelRatio=function(w){w!==void 0&&(H=w,this.setSize(B,G,!1))},this.getSize=function(w){return w.set(B,G)},this.setSize=function(w,O,W=!0){if(ct.isPresenting){console.warn("THREE.WebGLRenderer: Can't change size while VR device is presenting.");return}B=w,G=O,e.width=Math.floor(w*H),e.height=Math.floor(O*H),W===!0&&(e.style.width=w+"px",e.style.height=O+"px"),this.setViewport(0,0,w,O)},this.getDrawingBufferSize=function(w){return w.set(B*H,G*H).floor()},this.setDrawingBufferSize=function(w,O,W){B=w,G=O,H=W,e.width=Math.floor(w*W),e.height=Math.floor(O*W),this.setViewport(0,0,w,O)},this.getCurrentViewport=function(w){return w.copy(R)},this.getViewport=function(w){return w.copy(q)},this.setViewport=function(w,O,W,X){w.isVector4?q.set(w.x,w.y,w.z,w.w):q.set(w,O,W,X),$.viewport(R.copy(q).multiplyScalar(H).round())},this.getScissor=function(w){return w.copy(ut)},this.setScissor=function(w,O,W,X){w.isVector4?ut.set(w.x,w.y,w.z,w.w):ut.set(w,O,W,X),$.scissor(N.copy(ut).multiplyScalar(H).round())},this.getScissorTest=function(){return St},this.setScissorTest=function(w){$.setScissorTest(St=w)},this.setOpaqueSort=function(w){it=w},this.setTransparentSort=function(w){Q=w},this.getClearColor=function(w){return w.copy(At.getClearColor())},this.setClearColor=function(){At.setClearColor(...arguments)},this.getClearAlpha=function(){return At.getClearAlpha()},this.setClearAlpha=function(){At.setClearAlpha(...arguments)},this.clear=function(w=!0,O=!0,W=!0){let X=0;if(w){let k=!1;if(I!==null){let lt=I.texture.format;k=lt===lo||lt===ao||lt===oo}if(k){let lt=I.texture.type,xt=lt===sn||lt===Kn||lt===Xi||lt===Yi||lt===so||lt===ro,Tt=At.getClearColor(),vt=At.getClearAlpha(),Nt=Tt.r,Bt=Tt.g,Lt=Tt.b;xt?(y[0]=Nt,y[1]=Bt,y[2]=Lt,y[3]=vt,P.clearBufferuiv(P.COLOR,0,y)):(v[0]=Nt,v[1]=Bt,v[2]=Lt,v[3]=vt,P.clearBufferiv(P.COLOR,0,v))}else X|=P.COLOR_BUFFER_BIT}O&&(X|=P.DEPTH_BUFFER_BIT),W&&(X|=P.STENCIL_BUFFER_BIT,this.state.buffers.stencil.setMask(4294967295)),P.clear(X)},this.clearColor=function(){this.clear(!0,!1,!1)},this.clearDepth=function(){this.clear(!1,!0,!1)},this.clearStencil=function(){this.clear(!1,!1,!0)},this.dispose=function(){e.removeEventListener("webglcontextlost",pt,!1),e.removeEventListener("webglcontextrestored",bt,!1),e.removeEventListener("webglcontextcreationerror",at,!1),At.dispose(),Z.dispose(),Rt.dispose(),rt.dispose(),kt.dispose(),zt.dispose(),V.dispose(),_t.dispose(),Gt.dispose(),Y.dispose(),ct.dispose(),ct.removeEventListener("sessionstart",on),ct.removeEventListener("sessionend",bl),jn.stop()};function pt(w){w.preventDefault(),console.log("THREE.WebGLRenderer: Context Lost."),E=!0}function bt(){console.log("THREE.WebGLRenderer: Context Restored."),E=!1;let w=dt.autoReset,O=wt.enabled,W=wt.autoUpdate,X=wt.needsUpdate,k=wt.type;D(),dt.autoReset=w,wt.enabled=O,wt.autoUpdate=W,wt.needsUpdate=X,wt.type=k}function at(w){console.error("THREE.WebGLRenderer: A WebGL context could not be created. Reason: ",w.statusMessage)}function tt(w){let O=w.target;O.removeEventListener("dispose",tt),Ct(O)}function Ct(w){Vt(w),rt.remove(w)}function Vt(w){let O=rt.get(w).programs;O!==void 0&&(O.forEach(function(W){Y.releaseProgram(W)}),w.isShaderMaterial&&Y.releaseShaderCache(w))}this.renderBufferDirect=function(w,O,W,X,k,lt){O===null&&(O=Et);let xt=k.isMesh&&k.matrixWorld.determinant()<0,Tt=Oh(w,O,W,X,k);$.setMaterial(X,xt);let vt=W.index,Nt=1;if(X.wireframe===!0){if(vt=M.getWireframeAttribute(W),vt===void 0)return;Nt=2}let Bt=W.drawRange,Lt=W.attributes.position,Jt=Bt.start*Nt,ee=(Bt.start+Bt.count)*Nt;lt!==null&&(Jt=Math.max(Jt,lt.start*Nt),ee=Math.min(ee,(lt.start+lt.count)*Nt)),vt!==null?(Jt=Math.max(Jt,0),ee=Math.min(ee,vt.count)):Lt!=null&&(Jt=Math.max(Jt,0),ee=Math.min(ee,Lt.count));let fe=ee-Jt;if(fe<0||fe===1/0)return;_t.setup(k,X,Tt,W,vt);let oe,ne=yt;if(vt!==null&&(oe=C.get(vt),ne=Ot,ne.setIndex(oe)),k.isMesh)X.wireframe===!0?($.setLineWidth(X.wireframeLinewidth*ie()),ne.setMode(P.LINES)):ne.setMode(P.TRIANGLES);else if(k.isLine){let Ut=X.linewidth;Ut===void 0&&(Ut=1),$.setLineWidth(Ut*ie()),k.isLineSegments?ne.setMode(P.LINES):k.isLineLoop?ne.setMode(P.LINE_LOOP):ne.setMode(P.LINE_STRIP)}else k.isPoints?ne.setMode(P.POINTS):k.isSprite&&ne.setMode(P.TRIANGLES);if(k.isBatchedMesh)if(k._multiDrawInstances!==null)Oi("THREE.WebGLRenderer: renderMultiDrawInstances has been deprecated and will be removed in r184. Append to renderMultiDraw arguments and use indirection."),ne.renderMultiDrawInstances(k._multiDrawStarts,k._multiDrawCounts,k._multiDrawCount,k._multiDrawInstances);else if(j.get("WEBGL_multi_draw"))ne.renderMultiDraw(k._multiDrawStarts,k._multiDrawCounts,k._multiDrawCount);else{let Ut=k._multiDrawStarts,ce=k._multiDrawCounts,Kt=k._multiDrawCount,Ue=vt?C.get(vt).bytesPerElement:1,Si=rt.get(X).currentProgram.getUniforms();for(let Ne=0;Ne<Kt;Ne++)Si.setValue(P,"_gl_DrawID",Ne),ne.render(Ut[Ne]/Ue,ce[Ne])}else if(k.isInstancedMesh)ne.renderInstances(Jt,fe,k.count);else if(W.isInstancedBufferGeometry){let Ut=W._maxInstanceCount!==void 0?W._maxInstanceCount:1/0,ce=Math.min(W.instanceCount,Ut);ne.renderInstances(Jt,fe,ce)}else ne.render(Jt,fe)};function se(w,O,W){w.transparent===!0&&w.side===hn&&w.forceSinglePass===!1?(w.side=Re,w.needsUpdate=!0,Ys(w,O,W),w.side=Sn,w.needsUpdate=!0,Ys(w,O,W),w.side=hn):Ys(w,O,W)}this.compile=function(w,O,W=null){W===null&&(W=w),d=Rt.get(W),d.init(O),x.push(d),W.traverseVisible(function(k){k.isLight&&k.layers.test(O.layers)&&(d.pushLight(k),k.castShadow&&d.pushShadow(k))}),w!==W&&w.traverseVisible(function(k){k.isLight&&k.layers.test(O.layers)&&(d.pushLight(k),k.castShadow&&d.pushShadow(k))}),d.setupLights();let X=new Set;return w.traverse(function(k){if(!(k.isMesh||k.isPoints||k.isLine||k.isSprite))return;let lt=k.material;if(lt)if(Array.isArray(lt))for(let xt=0;xt<lt.length;xt++){let Tt=lt[xt];se(Tt,W,k),X.add(Tt)}else se(lt,W,k),X.add(lt)}),d=x.pop(),X},this.compileAsync=function(w,O,W=null){let X=this.compile(w,O,W);return new Promise(k=>{function lt(){if(X.forEach(function(xt){rt.get(xt).currentProgram.isReady()&&X.delete(xt)}),X.size===0){k(w);return}setTimeout(lt,10)}j.get("KHR_parallel_shader_compile")!==null?lt():setTimeout(lt,10)})};let Qt=null;function pn(w){Qt&&Qt(w)}function on(){jn.stop()}function bl(){jn.start()}let jn=new vh;jn.setAnimationLoop(pn),typeof self<"u"&&jn.setContext(self),this.setAnimationLoop=function(w){Qt=w,ct.setAnimationLoop(w),w===null?jn.stop():jn.start()},ct.addEventListener("sessionstart",on),ct.addEventListener("sessionend",bl),this.render=function(w,O){if(O!==void 0&&O.isCamera!==!0){console.error("THREE.WebGLRenderer.render: camera is not an instance of THREE.Camera.");return}if(E===!0)return;if(w.matrixWorldAutoUpdate===!0&&w.updateMatrixWorld(),O.parent===null&&O.matrixWorldAutoUpdate===!0&&O.updateMatrixWorld(),ct.enabled===!0&&ct.isPresenting===!0&&(ct.cameraAutoUpdate===!0&&ct.updateCamera(O),O=ct.getCamera()),w.isScene===!0&&w.onBeforeRender(_,w,O,I),d=Rt.get(w,x.length),d.init(O),x.push(d),et.multiplyMatrices(O.projectionMatrix,O.matrixWorldInverse),Ft.setFromProjectionMatrix(et,Qe,O.reversedDepth),J=this.localClippingEnabled,qt=ht.init(this.clippingPlanes,J),m=Z.get(w,g.length),m.init(),g.push(m),ct.enabled===!0&&ct.isPresenting===!0){let lt=_.xr.getDepthSensingMesh();lt!==null&&Yo(lt,O,-1/0,_.sortObjects)}Yo(w,O,0,_.sortObjects),m.finish(),_.sortObjects===!0&&m.sort(it,Q),Zt=ct.enabled===!1||ct.isPresenting===!1||ct.hasDepthSensing()===!1,Zt&&At.addToRenderList(m,w),this.info.render.frame++,qt===!0&&ht.beginShadows();let W=d.state.shadowsArray;wt.render(W,w,O),qt===!0&&ht.endShadows(),this.info.autoReset===!0&&this.info.reset();let X=m.opaque,k=m.transmissive;if(d.setupLights(),O.isArrayCamera){let lt=O.cameras;if(k.length>0)for(let xt=0,Tt=lt.length;xt<Tt;xt++){let vt=lt[xt];El(X,k,w,vt)}Zt&&At.render(w);for(let xt=0,Tt=lt.length;xt<Tt;xt++){let vt=lt[xt];Tl(m,w,vt,vt.viewport)}}else k.length>0&&El(X,k,w,O),Zt&&At.render(w),Tl(m,w,O);I!==null&&A===0&&(ft.updateMultisampleRenderTarget(I),ft.updateRenderTargetMipmap(I)),w.isScene===!0&&w.onAfterRender(_,w,O),_t.resetDefaultState(),b=-1,S=null,x.pop(),x.length>0?(d=x[x.length-1],qt===!0&&ht.setGlobalState(_.clippingPlanes,d.state.camera)):d=null,g.pop(),g.length>0?m=g[g.length-1]:m=null};function Yo(w,O,W,X){if(w.visible===!1)return;if(w.layers.test(O.layers)){if(w.isGroup)W=w.renderOrder;else if(w.isLOD)w.autoUpdate===!0&&w.update(O);else if(w.isLight)d.pushLight(w),w.castShadow&&d.pushShadow(w);else if(w.isSprite){if(!w.frustumCulled||Ft.intersectsSprite(w)){X&&Pt.setFromMatrixPosition(w.matrixWorld).applyMatrix4(et);let xt=V.update(w),Tt=w.material;Tt.visible&&m.push(w,xt,Tt,W,Pt.z,null)}}else if((w.isMesh||w.isLine||w.isPoints)&&(!w.frustumCulled||Ft.intersectsObject(w))){let xt=V.update(w),Tt=w.material;if(X&&(w.boundingSphere!==void 0?(w.boundingSphere===null&&w.computeBoundingSphere(),Pt.copy(w.boundingSphere.center)):(xt.boundingSphere===null&&xt.computeBoundingSphere(),Pt.copy(xt.boundingSphere.center)),Pt.applyMatrix4(w.matrixWorld).applyMatrix4(et)),Array.isArray(Tt)){let vt=xt.groups;for(let Nt=0,Bt=vt.length;Nt<Bt;Nt++){let Lt=vt[Nt],Jt=Tt[Lt.materialIndex];Jt&&Jt.visible&&m.push(w,xt,Jt,W,Pt.z,Lt)}}else Tt.visible&&m.push(w,xt,Tt,W,Pt.z,null)}}let lt=w.children;for(let xt=0,Tt=lt.length;xt<Tt;xt++)Yo(lt[xt],O,W,X)}function Tl(w,O,W,X){let k=w.opaque,lt=w.transmissive,xt=w.transparent;d.setupLightsView(W),qt===!0&&ht.setGlobalState(_.clippingPlanes,W),X&&$.viewport(R.copy(X)),k.length>0&&qs(k,O,W),lt.length>0&&qs(lt,O,W),xt.length>0&&qs(xt,O,W),$.buffers.depth.setTest(!0),$.buffers.depth.setMask(!0),$.buffers.color.setMask(!0),$.setPolygonOffset(!1)}function El(w,O,W,X){if((W.isScene===!0?W.overrideMaterial:null)!==null)return;d.state.transmissionRenderTarget[X.id]===void 0&&(d.state.transmissionRenderTarget[X.id]=new ln(1,1,{generateMipmaps:!0,type:j.has("EXT_color_buffer_half_float")||j.has("EXT_color_buffer_float")?qi:sn,minFilter:$n,samples:4,stencilBuffer:r,resolveDepthBuffer:!1,resolveStencilBuffer:!1,colorSpace:$t.workingColorSpace}));let lt=d.state.transmissionRenderTarget[X.id],xt=X.viewport||R;lt.setSize(xt.z*_.transmissionResolutionScale,xt.w*_.transmissionResolutionScale);let Tt=_.getRenderTarget(),vt=_.getActiveCubeFace(),Nt=_.getActiveMipmapLevel();_.setRenderTarget(lt),_.getClearColor(z),F=_.getClearAlpha(),F<1&&_.setClearColor(16777215,.5),_.clear(),Zt&&At.render(W);let Bt=_.toneMapping;_.toneMapping=Ln;let Lt=X.viewport;if(X.viewport!==void 0&&(X.viewport=void 0),d.setupLightsView(X),qt===!0&&ht.setGlobalState(_.clippingPlanes,X),qs(w,W,X),ft.updateMultisampleRenderTarget(lt),ft.updateRenderTargetMipmap(lt),j.has("WEBGL_multisampled_render_to_texture")===!1){let Jt=!1;for(let ee=0,fe=O.length;ee<fe;ee++){let oe=O[ee],ne=oe.object,Ut=oe.geometry,ce=oe.material,Kt=oe.group;if(ce.side===hn&&ne.layers.test(X.layers)){let Ue=ce.side;ce.side=Re,ce.needsUpdate=!0,wl(ne,W,X,Ut,ce,Kt),ce.side=Ue,ce.needsUpdate=!0,Jt=!0}}Jt===!0&&(ft.updateMultisampleRenderTarget(lt),ft.updateRenderTargetMipmap(lt))}_.setRenderTarget(Tt,vt,Nt),_.setClearColor(z,F),Lt!==void 0&&(X.viewport=Lt),_.toneMapping=Bt}function qs(w,O,W){let X=O.isScene===!0?O.overrideMaterial:null;for(let k=0,lt=w.length;k<lt;k++){let xt=w[k],Tt=xt.object,vt=xt.geometry,Nt=xt.group,Bt=xt.material;Bt.allowOverride===!0&&X!==null&&(Bt=X),Tt.layers.test(W.layers)&&wl(Tt,O,W,vt,Bt,Nt)}}function wl(w,O,W,X,k,lt){w.onBeforeRender(_,O,W,X,k,lt),w.modelViewMatrix.multiplyMatrices(W.matrixWorldInverse,w.matrixWorld),w.normalMatrix.getNormalMatrix(w.modelViewMatrix),k.onBeforeRender(_,O,W,X,w,lt),k.transparent===!0&&k.side===hn&&k.forceSinglePass===!1?(k.side=Re,k.needsUpdate=!0,_.renderBufferDirect(W,O,X,k,w,lt),k.side=Sn,k.needsUpdate=!0,_.renderBufferDirect(W,O,X,k,w,lt),k.side=hn):_.renderBufferDirect(W,O,X,k,w,lt),w.onAfterRender(_,O,W,X,k,lt)}function Ys(w,O,W){O.isScene!==!0&&(O=Et);let X=rt.get(w),k=d.state.lights,lt=d.state.shadowsArray,xt=k.state.version,Tt=Y.getParameters(w,k.state,lt,O,W),vt=Y.getProgramCacheKey(Tt),Nt=X.programs;X.environment=w.isMeshStandardMaterial?O.environment:null,X.fog=O.fog,X.envMap=(w.isMeshStandardMaterial?zt:kt).get(w.envMap||X.environment),X.envMapRotation=X.environment!==null&&w.envMap===null?O.environmentRotation:w.envMapRotation,Nt===void 0&&(w.addEventListener("dispose",tt),Nt=new Map,X.programs=Nt);let Bt=Nt.get(vt);if(Bt!==void 0){if(X.currentProgram===Bt&&X.lightsStateVersion===xt)return Cl(w,Tt),Bt}else Tt.uniforms=Y.getUniforms(w),w.onBeforeCompile(Tt,_),Bt=Y.acquireProgram(Tt,vt),Nt.set(vt,Bt),X.uniforms=Tt.uniforms;let Lt=X.uniforms;return(!w.isShaderMaterial&&!w.isRawShaderMaterial||w.clipping===!0)&&(Lt.clippingPlanes=ht.uniform),Cl(w,Tt),X.needsLights=zh(w),X.lightsStateVersion=xt,X.needsLights&&(Lt.ambientLightColor.value=k.state.ambient,Lt.lightProbe.value=k.state.probe,Lt.directionalLights.value=k.state.directional,Lt.directionalLightShadows.value=k.state.directionalShadow,Lt.spotLights.value=k.state.spot,Lt.spotLightShadows.value=k.state.spotShadow,Lt.rectAreaLights.value=k.state.rectArea,Lt.ltc_1.value=k.state.rectAreaLTC1,Lt.ltc_2.value=k.state.rectAreaLTC2,Lt.pointLights.value=k.state.point,Lt.pointLightShadows.value=k.state.pointShadow,Lt.hemisphereLights.value=k.state.hemi,Lt.directionalShadowMap.value=k.state.directionalShadowMap,Lt.directionalShadowMatrix.value=k.state.directionalShadowMatrix,Lt.spotShadowMap.value=k.state.spotShadowMap,Lt.spotLightMatrix.value=k.state.spotLightMatrix,Lt.spotLightMap.value=k.state.spotLightMap,Lt.pointShadowMap.value=k.state.pointShadowMap,Lt.pointShadowMatrix.value=k.state.pointShadowMatrix),X.currentProgram=Bt,X.uniformsList=null,Bt}function Al(w){if(w.uniformsList===null){let O=w.currentProgram.getUniforms();w.uniformsList=Qi.seqWithValue(O.seq,w.uniforms)}return w.uniformsList}function Cl(w,O){let W=rt.get(w);W.outputColorSpace=O.outputColorSpace,W.batching=O.batching,W.batchingColor=O.batchingColor,W.instancing=O.instancing,W.instancingColor=O.instancingColor,W.instancingMorph=O.instancingMorph,W.skinning=O.skinning,W.morphTargets=O.morphTargets,W.morphNormals=O.morphNormals,W.morphColors=O.morphColors,W.morphTargetsCount=O.morphTargetsCount,W.numClippingPlanes=O.numClippingPlanes,W.numIntersection=O.numClipIntersection,W.vertexAlphas=O.vertexAlphas,W.vertexTangents=O.vertexTangents,W.toneMapping=O.toneMapping}function Oh(w,O,W,X,k){O.isScene!==!0&&(O=Et),ft.resetTextureUnits();let lt=O.fog,xt=X.isMeshStandardMaterial?O.environment:null,Tt=I===null?_.outputColorSpace:I.isXRRenderTarget===!0?I.texture.colorSpace:ci,vt=(X.isMeshStandardMaterial?zt:kt).get(X.envMap||xt),Nt=X.vertexColors===!0&&!!W.attributes.color&&W.attributes.color.itemSize===4,Bt=!!W.attributes.tangent&&(!!X.normalMap||X.anisotropy>0),Lt=!!W.morphAttributes.position,Jt=!!W.morphAttributes.normal,ee=!!W.morphAttributes.color,fe=Ln;X.toneMapped&&(I===null||I.isXRRenderTarget===!0)&&(fe=_.toneMapping);let oe=W.morphAttributes.position||W.morphAttributes.normal||W.morphAttributes.color,ne=oe!==void 0?oe.length:0,Ut=rt.get(X),ce=d.state.lights;if(qt===!0&&(J===!0||w!==S)){let Ae=w===S&&X.id===b;ht.setState(X,w,Ae)}let Kt=!1;X.version===Ut.__version?(Ut.needsLights&&Ut.lightsStateVersion!==ce.state.version||Ut.outputColorSpace!==Tt||k.isBatchedMesh&&Ut.batching===!1||!k.isBatchedMesh&&Ut.batching===!0||k.isBatchedMesh&&Ut.batchingColor===!0&&k.colorTexture===null||k.isBatchedMesh&&Ut.batchingColor===!1&&k.colorTexture!==null||k.isInstancedMesh&&Ut.instancing===!1||!k.isInstancedMesh&&Ut.instancing===!0||k.isSkinnedMesh&&Ut.skinning===!1||!k.isSkinnedMesh&&Ut.skinning===!0||k.isInstancedMesh&&Ut.instancingColor===!0&&k.instanceColor===null||k.isInstancedMesh&&Ut.instancingColor===!1&&k.instanceColor!==null||k.isInstancedMesh&&Ut.instancingMorph===!0&&k.morphTexture===null||k.isInstancedMesh&&Ut.instancingMorph===!1&&k.morphTexture!==null||Ut.envMap!==vt||X.fog===!0&&Ut.fog!==lt||Ut.numClippingPlanes!==void 0&&(Ut.numClippingPlanes!==ht.numPlanes||Ut.numIntersection!==ht.numIntersection)||Ut.vertexAlphas!==Nt||Ut.vertexTangents!==Bt||Ut.morphTargets!==Lt||Ut.morphNormals!==Jt||Ut.morphColors!==ee||Ut.toneMapping!==fe||Ut.morphTargetsCount!==ne)&&(Kt=!0):(Kt=!0,Ut.__version=X.version);let Ue=Ut.currentProgram;Kt===!0&&(Ue=Ys(X,O,k));let Si=!1,Ne=!1,ns=!1,he=Ue.getUniforms(),He=Ut.uniforms;if($.useProgram(Ue.program)&&(Si=!0,Ne=!0,ns=!0),X.id!==b&&(b=X.id,Ne=!0),Si||S!==w){$.buffers.depth.getReversed()&&w.reversedDepth!==!0&&(w._reversedDepth=!0,w.updateProjectionMatrix()),he.setValue(P,"projectionMatrix",w.projectionMatrix),he.setValue(P,"viewMatrix",w.matrixWorldInverse);let Ie=he.map.cameraPosition;Ie!==void 0&&Ie.setValue(P,Mt.setFromMatrixPosition(w.matrixWorld)),K.logarithmicDepthBuffer&&he.setValue(P,"logDepthBufFC",2/(Math.log(w.far+1)/Math.LN2)),(X.isMeshPhongMaterial||X.isMeshToonMaterial||X.isMeshLambertMaterial||X.isMeshBasicMaterial||X.isMeshStandardMaterial||X.isShaderMaterial)&&he.setValue(P,"isOrthographic",w.isOrthographicCamera===!0),S!==w&&(S=w,Ne=!0,ns=!0)}if(k.isSkinnedMesh){he.setOptional(P,k,"bindMatrix"),he.setOptional(P,k,"bindMatrixInverse");let Ae=k.skeleton;Ae&&(Ae.boneTexture===null&&Ae.computeBoneTexture(),he.setValue(P,"boneTexture",Ae.boneTexture,ft))}k.isBatchedMesh&&(he.setOptional(P,k,"batchingTexture"),he.setValue(P,"batchingTexture",k._matricesTexture,ft),he.setOptional(P,k,"batchingIdTexture"),he.setValue(P,"batchingIdTexture",k._indirectTexture,ft),he.setOptional(P,k,"batchingColorTexture"),k._colorsTexture!==null&&he.setValue(P,"batchingColorTexture",k._colorsTexture,ft));let Ge=W.morphAttributes;if((Ge.position!==void 0||Ge.normal!==void 0||Ge.color!==void 0)&&ot.update(k,W,Ue),(Ne||Ut.receiveShadow!==k.receiveShadow)&&(Ut.receiveShadow=k.receiveShadow,he.setValue(P,"receiveShadow",k.receiveShadow)),X.isMeshGouraudMaterial&&X.envMap!==null&&(He.envMap.value=vt,He.flipEnvMap.value=vt.isCubeTexture&&vt.isRenderTargetTexture===!1?-1:1),X.isMeshStandardMaterial&&X.envMap===null&&O.environment!==null&&(He.envMapIntensity.value=O.environmentIntensity),Ne&&(he.setValue(P,"toneMappingExposure",_.toneMappingExposure),Ut.needsLights&&Bh(He,ns),lt&&X.fog===!0&&nt.refreshFogUniforms(He,lt),nt.refreshMaterialUniforms(He,X,H,G,d.state.transmissionRenderTarget[w.id]),Qi.upload(P,Al(Ut),He,ft)),X.isShaderMaterial&&X.uniformsNeedUpdate===!0&&(Qi.upload(P,Al(Ut),He,ft),X.uniformsNeedUpdate=!1),X.isSpriteMaterial&&he.setValue(P,"center",k.center),he.setValue(P,"modelViewMatrix",k.modelViewMatrix),he.setValue(P,"normalMatrix",k.normalMatrix),he.setValue(P,"modelMatrix",k.matrixWorld),X.isShaderMaterial||X.isRawShaderMaterial){let Ae=X.uniformsGroups;for(let Ie=0,Zo=Ae.length;Ie<Zo;Ie++){let ti=Ae[Ie];Gt.update(ti,Ue),Gt.bind(ti,Ue)}}return Ue}function Bh(w,O){w.ambientLightColor.needsUpdate=O,w.lightProbe.needsUpdate=O,w.directionalLights.needsUpdate=O,w.directionalLightShadows.needsUpdate=O,w.pointLights.needsUpdate=O,w.pointLightShadows.needsUpdate=O,w.spotLights.needsUpdate=O,w.spotLightShadows.needsUpdate=O,w.rectAreaLights.needsUpdate=O,w.hemisphereLights.needsUpdate=O}function zh(w){return w.isMeshLambertMaterial||w.isMeshToonMaterial||w.isMeshPhongMaterial||w.isMeshStandardMaterial||w.isShadowMaterial||w.isShaderMaterial&&w.lights===!0}this.getActiveCubeFace=function(){return T},this.getActiveMipmapLevel=function(){return A},this.getRenderTarget=function(){return I},this.setRenderTargetTextures=function(w,O,W){let X=rt.get(w);X.__autoAllocateDepthBuffer=w.resolveDepthBuffer===!1,X.__autoAllocateDepthBuffer===!1&&(X.__useRenderToTexture=!1),rt.get(w.texture).__webglTexture=O,rt.get(w.depthTexture).__webglTexture=X.__autoAllocateDepthBuffer?void 0:W,X.__hasExternalTextures=!0},this.setRenderTargetFramebuffer=function(w,O){let W=rt.get(w);W.__webglFramebuffer=O,W.__useDefaultFramebuffer=O===void 0};let kh=P.createFramebuffer();this.setRenderTarget=function(w,O=0,W=0){I=w,T=O,A=W;let X=!0,k=null,lt=!1,xt=!1;if(w){let vt=rt.get(w);if(vt.__useDefaultFramebuffer!==void 0)$.bindFramebuffer(P.FRAMEBUFFER,null),X=!1;else if(vt.__webglFramebuffer===void 0)ft.setupRenderTarget(w);else if(vt.__hasExternalTextures)ft.rebindTextures(w,rt.get(w.texture).__webglTexture,rt.get(w.depthTexture).__webglTexture);else if(w.depthBuffer){let Lt=w.depthTexture;if(vt.__boundDepthTexture!==Lt){if(Lt!==null&&rt.has(Lt)&&(w.width!==Lt.image.width||w.height!==Lt.image.height))throw new Error("WebGLRenderTarget: Attached DepthTexture is initialized to the incorrect size.");ft.setupDepthRenderbuffer(w)}}let Nt=w.texture;(Nt.isData3DTexture||Nt.isDataArrayTexture||Nt.isCompressedArrayTexture)&&(xt=!0);let Bt=rt.get(w).__webglFramebuffer;w.isWebGLCubeRenderTarget?(Array.isArray(Bt[O])?k=Bt[O][W]:k=Bt[O],lt=!0):w.samples>0&&ft.useMultisampledRTT(w)===!1?k=rt.get(w).__webglMultisampledFramebuffer:Array.isArray(Bt)?k=Bt[W]:k=Bt,R.copy(w.viewport),N.copy(w.scissor),L=w.scissorTest}else R.copy(q).multiplyScalar(H).floor(),N.copy(ut).multiplyScalar(H).floor(),L=St;if(W!==0&&(k=kh),$.bindFramebuffer(P.FRAMEBUFFER,k)&&X&&$.drawBuffers(w,k),$.viewport(R),$.scissor(N),$.setScissorTest(L),lt){let vt=rt.get(w.texture);P.framebufferTexture2D(P.FRAMEBUFFER,P.COLOR_ATTACHMENT0,P.TEXTURE_CUBE_MAP_POSITIVE_X+O,vt.__webglTexture,W)}else if(xt){let vt=O;for(let Nt=0;Nt<w.textures.length;Nt++){let Bt=rt.get(w.textures[Nt]);P.framebufferTextureLayer(P.FRAMEBUFFER,P.COLOR_ATTACHMENT0+Nt,Bt.__webglTexture,W,vt)}}else if(w!==null&&W!==0){let vt=rt.get(w.texture);P.framebufferTexture2D(P.FRAMEBUFFER,P.COLOR_ATTACHMENT0,P.TEXTURE_2D,vt.__webglTexture,W)}b=-1},this.readRenderTargetPixels=function(w,O,W,X,k,lt,xt,Tt=0){if(!(w&&w.isWebGLRenderTarget)){console.error("THREE.WebGLRenderer.readRenderTargetPixels: renderTarget is not THREE.WebGLRenderTarget.");return}let vt=rt.get(w).__webglFramebuffer;if(w.isWebGLCubeRenderTarget&&xt!==void 0&&(vt=vt[xt]),vt){$.bindFramebuffer(P.FRAMEBUFFER,vt);try{let Nt=w.textures[Tt],Bt=Nt.format,Lt=Nt.type;if(!K.textureFormatReadable(Bt)){console.error("THREE.WebGLRenderer.readRenderTargetPixels: renderTarget is not in RGBA or implementation defined format.");return}if(!K.textureTypeReadable(Lt)){console.error("THREE.WebGLRenderer.readRenderTargetPixels: renderTarget is not in UnsignedByteType or implementation defined type.");return}O>=0&&O<=w.width-X&&W>=0&&W<=w.height-k&&(w.textures.length>1&&P.readBuffer(P.COLOR_ATTACHMENT0+Tt),P.readPixels(O,W,X,k,It.convert(Bt),It.convert(Lt),lt))}finally{let Nt=I!==null?rt.get(I).__webglFramebuffer:null;$.bindFramebuffer(P.FRAMEBUFFER,Nt)}}},this.readRenderTargetPixelsAsync=async function(w,O,W,X,k,lt,xt,Tt=0){if(!(w&&w.isWebGLRenderTarget))throw new Error("THREE.WebGLRenderer.readRenderTargetPixels: renderTarget is not THREE.WebGLRenderTarget.");let vt=rt.get(w).__webglFramebuffer;if(w.isWebGLCubeRenderTarget&&xt!==void 0&&(vt=vt[xt]),vt)if(O>=0&&O<=w.width-X&&W>=0&&W<=w.height-k){$.bindFramebuffer(P.FRAMEBUFFER,vt);let Nt=w.textures[Tt],Bt=Nt.format,Lt=Nt.type;if(!K.textureFormatReadable(Bt))throw new Error("THREE.WebGLRenderer.readRenderTargetPixelsAsync: renderTarget is not in RGBA or implementation defined format.");if(!K.textureTypeReadable(Lt))throw new Error("THREE.WebGLRenderer.readRenderTargetPixelsAsync: renderTarget is not in UnsignedByteType or implementation defined type.");let Jt=P.createBuffer();P.bindBuffer(P.PIXEL_PACK_BUFFER,Jt),P.bufferData(P.PIXEL_PACK_BUFFER,lt.byteLength,P.STREAM_READ),w.textures.length>1&&P.readBuffer(P.COLOR_ATTACHMENT0+Tt),P.readPixels(O,W,X,k,It.convert(Bt),It.convert(Lt),0);let ee=I!==null?rt.get(I).__webglFramebuffer:null;$.bindFramebuffer(P.FRAMEBUFFER,ee);let fe=P.fenceSync(P.SYNC_GPU_COMMANDS_COMPLETE,0);return P.flush(),await Gc(P,fe,4),P.bindBuffer(P.PIXEL_PACK_BUFFER,Jt),P.getBufferSubData(P.PIXEL_PACK_BUFFER,0,lt),P.deleteBuffer(Jt),P.deleteSync(fe),lt}else throw new Error("THREE.WebGLRenderer.readRenderTargetPixelsAsync: requested read bounds are out of range.")},this.copyFramebufferToTexture=function(w,O=null,W=0){let X=Math.pow(2,-W),k=Math.floor(w.image.width*X),lt=Math.floor(w.image.height*X),xt=O!==null?O.x:0,Tt=O!==null?O.y:0;ft.setTexture2D(w,0),P.copyTexSubImage2D(P.TEXTURE_2D,W,0,0,xt,Tt,k,lt),$.unbindTexture()};let Vh=P.createFramebuffer(),Hh=P.createFramebuffer();this.copyTextureToTexture=function(w,O,W=null,X=null,k=0,lt=null){lt===null&&(k!==0?(Oi("WebGLRenderer: copyTextureToTexture function signature has changed to support src and dst mipmap levels."),lt=k,k=0):lt=0);let xt,Tt,vt,Nt,Bt,Lt,Jt,ee,fe,oe=w.isCompressedTexture?w.mipmaps[lt]:w.image;if(W!==null)xt=W.max.x-W.min.x,Tt=W.max.y-W.min.y,vt=W.isBox3?W.max.z-W.min.z:1,Nt=W.min.x,Bt=W.min.y,Lt=W.isBox3?W.min.z:0;else{let Ge=Math.pow(2,-k);xt=Math.floor(oe.width*Ge),Tt=Math.floor(oe.height*Ge),w.isDataArrayTexture?vt=oe.depth:w.isData3DTexture?vt=Math.floor(oe.depth*Ge):vt=1,Nt=0,Bt=0,Lt=0}X!==null?(Jt=X.x,ee=X.y,fe=X.z):(Jt=0,ee=0,fe=0);let ne=It.convert(O.format),Ut=It.convert(O.type),ce;O.isData3DTexture?(ft.setTexture3D(O,0),ce=P.TEXTURE_3D):O.isDataArrayTexture||O.isCompressedArrayTexture?(ft.setTexture2DArray(O,0),ce=P.TEXTURE_2D_ARRAY):(ft.setTexture2D(O,0),ce=P.TEXTURE_2D),P.pixelStorei(P.UNPACK_FLIP_Y_WEBGL,O.flipY),P.pixelStorei(P.UNPACK_PREMULTIPLY_ALPHA_WEBGL,O.premultiplyAlpha),P.pixelStorei(P.UNPACK_ALIGNMENT,O.unpackAlignment);let Kt=P.getParameter(P.UNPACK_ROW_LENGTH),Ue=P.getParameter(P.UNPACK_IMAGE_HEIGHT),Si=P.getParameter(P.UNPACK_SKIP_PIXELS),Ne=P.getParameter(P.UNPACK_SKIP_ROWS),ns=P.getParameter(P.UNPACK_SKIP_IMAGES);P.pixelStorei(P.UNPACK_ROW_LENGTH,oe.width),P.pixelStorei(P.UNPACK_IMAGE_HEIGHT,oe.height),P.pixelStorei(P.UNPACK_SKIP_PIXELS,Nt),P.pixelStorei(P.UNPACK_SKIP_ROWS,Bt),P.pixelStorei(P.UNPACK_SKIP_IMAGES,Lt);let he=w.isDataArrayTexture||w.isData3DTexture,He=O.isDataArrayTexture||O.isData3DTexture;if(w.isDepthTexture){let Ge=rt.get(w),Ae=rt.get(O),Ie=rt.get(Ge.__renderTarget),Zo=rt.get(Ae.__renderTarget);$.bindFramebuffer(P.READ_FRAMEBUFFER,Ie.__webglFramebuffer),$.bindFramebuffer(P.DRAW_FRAMEBUFFER,Zo.__webglFramebuffer);for(let ti=0;ti<vt;ti++)he&&(P.framebufferTextureLayer(P.READ_FRAMEBUFFER,P.COLOR_ATTACHMENT0,rt.get(w).__webglTexture,k,Lt+ti),P.framebufferTextureLayer(P.DRAW_FRAMEBUFFER,P.COLOR_ATTACHMENT0,rt.get(O).__webglTexture,lt,fe+ti)),P.blitFramebuffer(Nt,Bt,xt,Tt,Jt,ee,xt,Tt,P.DEPTH_BUFFER_BIT,P.NEAREST);$.bindFramebuffer(P.READ_FRAMEBUFFER,null),$.bindFramebuffer(P.DRAW_FRAMEBUFFER,null)}else if(k!==0||w.isRenderTargetTexture||rt.has(w)){let Ge=rt.get(w),Ae=rt.get(O);$.bindFramebuffer(P.READ_FRAMEBUFFER,Vh),$.bindFramebuffer(P.DRAW_FRAMEBUFFER,Hh);for(let Ie=0;Ie<vt;Ie++)he?P.framebufferTextureLayer(P.READ_FRAMEBUFFER,P.COLOR_ATTACHMENT0,Ge.__webglTexture,k,Lt+Ie):P.framebufferTexture2D(P.READ_FRAMEBUFFER,P.COLOR_ATTACHMENT0,P.TEXTURE_2D,Ge.__webglTexture,k),He?P.framebufferTextureLayer(P.DRAW_FRAMEBUFFER,P.COLOR_ATTACHMENT0,Ae.__webglTexture,lt,fe+Ie):P.framebufferTexture2D(P.DRAW_FRAMEBUFFER,P.COLOR_ATTACHMENT0,P.TEXTURE_2D,Ae.__webglTexture,lt),k!==0?P.blitFramebuffer(Nt,Bt,xt,Tt,Jt,ee,xt,Tt,P.COLOR_BUFFER_BIT,P.NEAREST):He?P.copyTexSubImage3D(ce,lt,Jt,ee,fe+Ie,Nt,Bt,xt,Tt):P.copyTexSubImage2D(ce,lt,Jt,ee,Nt,Bt,xt,Tt);$.bindFramebuffer(P.READ_FRAMEBUFFER,null),$.bindFramebuffer(P.DRAW_FRAMEBUFFER,null)}else He?w.isDataTexture||w.isData3DTexture?P.texSubImage3D(ce,lt,Jt,ee,fe,xt,Tt,vt,ne,Ut,oe.data):O.isCompressedArrayTexture?P.compressedTexSubImage3D(ce,lt,Jt,ee,fe,xt,Tt,vt,ne,oe.data):P.texSubImage3D(ce,lt,Jt,ee,fe,xt,Tt,vt,ne,Ut,oe):w.isDataTexture?P.texSubImage2D(P.TEXTURE_2D,lt,Jt,ee,xt,Tt,ne,Ut,oe.data):w.isCompressedTexture?P.compressedTexSubImage2D(P.TEXTURE_2D,lt,Jt,ee,oe.width,oe.height,ne,oe.data):P.texSubImage2D(P.TEXTURE_2D,lt,Jt,ee,xt,Tt,ne,Ut,oe);P.pixelStorei(P.UNPACK_ROW_LENGTH,Kt),P.pixelStorei(P.UNPACK_IMAGE_HEIGHT,Ue),P.pixelStorei(P.UNPACK_SKIP_PIXELS,Si),P.pixelStorei(P.UNPACK_SKIP_ROWS,Ne),P.pixelStorei(P.UNPACK_SKIP_IMAGES,ns),lt===0&&O.generateMipmaps&&P.generateMipmap(ce),$.unbindTexture()},this.initRenderTarget=function(w){rt.get(w).__webglFramebuffer===void 0&&ft.setupRenderTarget(w)},this.initTexture=function(w){w.isCubeTexture?ft.setTextureCube(w,0):w.isData3DTexture?ft.setTexture3D(w,0):w.isDataArrayTexture||w.isCompressedArrayTexture?ft.setTexture2DArray(w,0):ft.setTexture2D(w,0),$.unbindTexture()},this.resetState=function(){T=0,A=0,I=null,$.reset(),_t.reset()},typeof __THREE_DEVTOOLS__<"u"&&__THREE_DEVTOOLS__.dispatchEvent(new CustomEvent("observe",{detail:this}))}get coordinateSystem(){return Qe}get outputColorSpace(){return this._outputColorSpace}set outputColorSpace(t){this._outputColorSpace=t;let e=this.getContext();e.drawingBufferColorSpace=$t._getDrawingBufferColorSpace(t),e.unpackColorSpace=$t._getUnpackColorSpace()}};function Cg(i,t){let{kind:e,topic:n}=i,s=(o,a,c)=>({display:o,action:a,result:c}),r=(o,a=0)=>({...i,states:o,start:a});if(e==="ribbon"){let o=Array.from(t.matchAll(/^([A-Z]+)_TEXT=(.+)$/gm),a=>s(a[2].trim(),"\u5207\u6362\u914D\u7F6E",a[1]+" \xB7 \u56FE\u6807\u7EF6\u5E26"));if(o.length>1)return r(o)}if(e==="step"){let o=t.match(/(?:configureWithValue:|configure\(value:)\s*(\d+),?\s+minimumValue:\s*@?(\d+),?\s+maximumValue:\s*@?(\d+)/);if(o){let[,a,c,l]=o.map(Number);if(c<=a&&a<=l&&l>c&&l-c<=100){let u=Array.from({length:l-c+1},(h,p)=>s(String(c+p),p===l-c?"\u56DE\u5230\u4E0B\u9650":"\u589E\u52A0\u4E00\u9879",(t.includes("print(stepper.value)")?"print(stepper.value) \u2192 ":"\u5F53\u524D\u503C ")+(c+p)+" \xB7 \u8303\u56F4 "+c+" \u2013 "+l));return r(u,a-c)}}}if(e==="progress"||e==="dial"){let o=t.match(/\.byProgress\(([\d.]+)\)/)?.[1],a=o?Math.round(Number(o)*100):Number(t.match(/updateProgressText\(@"[^"]*?(\d+)%/)?.[1]);if(a>=0&&a<=100){let c=[...new Set([0,25,50,75,100,a])].sort((l,u)=>l-u);return r(c.map(l=>s(l+"%",l===100?"\u91CD\u65B0\u5F00\u59CB":"\u63A8\u8FDB\u8FDB\u5EA6",n+" \xB7 "+l+"%")),c.indexOf(a))}}if(e==="linked"){let o=Array.from(t.matchAll(/MenuItem\(title:\s*"([^"]+)"/g),a=>a[1]);if(o.length>1&&o.length<=3){let a=Number(t.match(/selectMenu\(at:\s*(\d+)/)?.[1]||0);return r(o.map((c,l)=>s(c,"\u5207\u6362\u680F\u76EE",c+"\u5185\u5BB9 \xB7 \u7D22\u5F15 "+l)),Math.min(o.length-1,a))}}if(e==="timer"){let o=Number(t.match(/(?:byJobsCountdownDuration\(|\.down\(from:\s*|byStartTime\()(\d+)/)?.[1]);if(o>=2&&o<=86400){let c=n==="\u9A8C\u8BC1\u7801\u51B7\u5374"?"\u91CD\u53D1":"\u7ED3\u675F",l=[...new Set([o,Math.floor(o/2),Math.min(10,Math.ceil(o/4))])].sort((u,h)=>h-u);return r([s("\u5C31\u7EEA","\u5F00\u59CB\u5012\u8BA1\u65F6","\u5012\u8BA1\u65F6 "+o+" \u79D2"),...l.map((u,h)=>s(u+" s",l[h+1]?"\u5FEB\u8FDB "+(u-l[h+1])+" \u79D2":"\u5FEB\u8FDB\u5230\u671F","\u5269\u4F59 "+u+" \u79D2")),s(c,"\u590D\u4F4D",c==="\u91CD\u53D1"?"\u6309\u94AE\u91CD\u65B0\u53EF\u7528":"\u8BA1\u65F6\u5DF2\u7ED3\u675F")])}let a=t.match(/\bprint\("([^"\\]{1,30})"\)/)?.[1];if(a&&n==="\u5B9A\u65F6\u4EFB\u52A1"){let c=Number(t.match(/\.after\((?:JobsPeriod\(|\.second\s*\*\s*)(\d+)\)/)?.[1]);return r(c?[s(c+" s","\u5FEB\u8FDB\u5230\u671F","\u7B49\u5F85 "+c+" \u79D2"),s("\u5B8C\u6210","\u518D\u8BD5\u4E00\u6B21","print \u2192 "+a)]:i.states.map((l,u)=>u===1||u===2?{...l,result:"print \u2192 "+a}:l))}}if(e==="ticker"){let o=t.match(/(?:\.text\s*=\s*@?|\.byText\(@?)"([^"\\\n]{6,})"/)?.[1];if(o){let a=Array.from(o+" \xB7 "+o);return r([0,4,8].map((c,l)=>s(a.slice(c,c+7).join(""),l===2?"\u4ECE\u5934\u64AD\u653E":"\u7EE7\u7EED\u6EDA\u52A8",o)))}}if(n==="\u5B57\u6BCD\u7D22\u5F15"){let o=t.match(/\bnames\s*=\s*@?\[([^\]]+)\]/)?.[1];if(o){let a=Array.from(o.matchAll(/"([^"]+)"/g),c=>c[1]);if(a.length>1&&a.length<=3)return r(a.map(c=>s(c,"\u9009\u62E9\u4E0B\u4E00\u4F4D","\u5DF2\u9009\u8054\u7CFB\u4EBA \xB7 "+c)))}if(t.includes("jobsContactAvatarGlyph")){let a=Array.from(t.matchAll(/jobsContactAvatarGlyph\('([^']*)'\)\s*==\s*'([^']+)'/g),c=>s(c[2],"\u5207\u6362\u59D3\u540D",(c[1].trim()||"\u7A7A\u59D3\u540D")+" \u2192 "+c[2]));if(a.length>1)return r(a)}}if(n==="\u7C7B\u578B\u68C0\u67E5"&&t.includes("safeGet<int>")&&t.includes("'count': '8'"))return r([s('"8"',"\u68C0\u67E5\u7C7B\u578B","count \u7684\u503C\u662F\u5B57\u7B26\u4E32"),s("String","\u4F7F\u7528\u9ED8\u8BA4\u503C","\u671F\u671B int\uFF0C\u7C7B\u578B\u4E0D\u5339\u914D"),s("0","\u91CD\u65B0\u53D6\u503C","safeGet<int> \u2192 0")]);if(e==="ticker"){let o=Array.from(t.matchAll(/\.byTitle\(@?"([^"]+)"/g),a=>a[1]);if(o.length>=2)return r(o.slice(0,12).map((a,c)=>s(a,"\u4E0B\u4E00\u6761","\u7B2C "+(c+1)+" \u6761\u516C\u544A \xB7 "+a)))}if(n==="\u8BED\u8A00\u5207\u6362"&&t.includes('"\u9996\u9875"'))return r([s("\u9996\u9875","\u5207\u6362\u82F1\u8BED","\u7B80\u4F53\u4E2D\u6587 \xB7 \u793A\u4F8B\u8BD1\u6587"),s("Home","\u5207\u6362\u8D8A\u5357\u8BED","English \xB7 \u793A\u4F8B\u8BD1\u6587"),s("Trang ch\u1EE7","\u5207\u6362\u4E2D\u6587","Ti\u1EBFng Vi\u1EC7t \xB7 \u793A\u4F8B\u8BD1\u6587")],t.includes('switchTo("vi")')?2:0);if(e==="calendar"&&/firstWeekday\s*=\s*2/.test(t))return{...i,start:1};if(i.door){let o=/\.(?:register|signUp)\b/.test(t)?1:/\.(?:forgot|forget|reset)\w*/i.test(t)?2:0;return{...i,start:o+(i.states.length===6&&/sideRail|railConfig/.test(t)?3:0)}}return i}function Eh(i,t,e){let n=JSON.parse(i.dataset.demo),s=document.createElement("dialog");s.className="preview",s.setAttribute("aria-labelledby","preview-title"),s.innerHTML='<div class="preview-head"><div><small></small><strong id="preview-title"></strong></div><button type="button" aria-label="\u5173\u95ED\u4F53\u9A8C" autofocus>\xD7</button></div><div class="preview-content"></div><p class="preview-note">\u7F51\u9875\u6A21\u62DF \xB7 \u4E0D\u8FD0\u884C\u539F\u751F\u4EE3\u7801\u6216\u8BBF\u95EE\u8BBE\u5907</p>',document.body.append(s);let r=s.querySelector(".preview-content"),o=s.querySelector("strong"),a=s.querySelector("button"),c,l;a.onclick=()=>s.close(),s.addEventListener("close",()=>{s.open||(l?.(),l=null,c||r.replaceChildren())}),s.addEventListener("click",h=>{if(h.target!==s)return;let p=s.getBoundingClientRect();(h.clientX<p.left||h.clientX>p.right||h.clientY<p.top||h.clientY>p.bottom)&&s.close()});let u="";for(let h of document.querySelectorAll("main :is(h3,h4,h5,h6,.code)")){if(!h.classList.contains("code")){u=h.textContent.trim();continue}let p=h.querySelector("summary").textContent.trim();if(!h.matches("#install > .columns > div:last-child .code")&&!/^(?:swift|objc|objective-c|dart)$/i.test(p))continue;let y=h.querySelector("code").textContent,v=u||n.topic,m=document.createElement("button");m.type="button",m.className="try-example",m.textContent="\u4F53\u9A8C\u8C03\u7528",m.setAttribute("aria-haspopup","dialog"),m.setAttribute("aria-label","\u4F53\u9A8C\u8C03\u7528 \xB7 "+v);let d=document.createElement("div");d.className="example-tools",d.append(m,h.querySelector(".copy")),h.append(d),m.onclick=()=>{let g=e&&n.topic==="\u57CE\u5E02\u9009\u62E9"&&/\bBR(?:String|SystemDate|Date)Picker\s*\(/.test(y);if(s.querySelector("small").textContent=document.querySelector(".brand").textContent.trim(),o.textContent=v==="\u8C03\u7528\u793A\u4F8B"?n.topic:v,s.showModal(),s.scrollTop=0,g)l=e(r,y);else{c||(r.append(i),c=t(i)),c(Cg(n,y));let x=i.querySelector("figcaption"),_=o.textContent===n.topic;n.door?x.firstChild.textContent=_?"\u8868\u5355\u6837\u5F0F ":n.topic+" ":x.style.display=_?"none":""}}}}var Ws=new U;function Ze(i,t,e,n,s,r){let o=2*Math.PI*s/4,a=Math.max(r-2*s,0),c=Math.PI/4;Ws.copy(t),Ws[n]=0,Ws.normalize();let l=.5*o/(o+a),u=1-Ws.angleTo(i)/c;return Math.sign(Ws[e])===1?u*l:a/(o+a)+l+l*(1-u)}var es=class i extends Xn{constructor(t=1,e=1,n=1,s=2,r=.1){let o=s*2+1;if(r=Math.min(t/2,e/2,n/2,r),super(1,1,1,o,o,o),this.type="RoundedBoxGeometry",this.parameters={width:t,height:e,depth:n,segments:s,radius:r},o===1)return;let a=this.toNonIndexed();this.index=null,this.attributes.position=a.attributes.position,this.attributes.normal=a.attributes.normal,this.attributes.uv=a.attributes.uv;let c=new U,l=new U,u=new U(t,e,n).divideScalar(2).subScalar(r),h=this.attributes.position.array,p=this.attributes.normal.array,f=this.attributes.uv.array,y=h.length/6,v=new U,m=.5/o;for(let d=0,g=0;d<h.length;d+=3,g+=2)switch(c.fromArray(h,d),l.copy(c),l.x-=Math.sign(l.x)*m,l.y-=Math.sign(l.y)*m,l.z-=Math.sign(l.z)*m,l.normalize(),h[d+0]=u.x*Math.sign(c.x)+l.x*r,h[d+1]=u.y*Math.sign(c.y)+l.y*r,h[d+2]=u.z*Math.sign(c.z)+l.z*r,p[d+0]=l.x,p[d+1]=l.y,p[d+2]=l.z,Math.floor(d/y)){case 0:v.set(1,0,0),f[g+0]=Ze(v,l,"z","y",r,n),f[g+1]=1-Ze(v,l,"y","z",r,e);break;case 1:v.set(-1,0,0),f[g+0]=1-Ze(v,l,"z","y",r,n),f[g+1]=1-Ze(v,l,"y","z",r,e);break;case 2:v.set(0,1,0),f[g+0]=1-Ze(v,l,"x","z",r,t),f[g+1]=Ze(v,l,"z","x",r,n);break;case 3:v.set(0,-1,0),f[g+0]=1-Ze(v,l,"x","z",r,t),f[g+1]=1-Ze(v,l,"z","x",r,n);break;case 4:v.set(0,0,1),f[g+0]=1-Ze(v,l,"x","y",r,t),f[g+1]=1-Ze(v,l,"y","x",r,e);break;case 5:v.set(0,0,-1),f[g+0]=Ze(v,l,"x","y",r,t),f[g+1]=1-Ze(v,l,"y","x",r,e);break}}static fromJSON(t){return new i(t.width,t.height,t.depth,t.segments,t.radius)}};var Ve="#fff",Qn="#f1da76",wh="#151623",Ml=["\u767B\u5F55","\u6CE8\u518C","\u5FD8\u8BB0\u5BC6\u7801"];function Ch(i,t,e){let n=document.createElement("canvas");n.width=i*2,n.height=t*2;let s=n.getContext("2d");s.scale(2,2),s.textBaseline="middle",s.lineJoin=s.lineCap="round";function r(c,l,u,h,p,f,y){s.beginPath(),s.roundRect(c,l,u,h,p),f&&(s.fillStyle=f,s.fill()),y&&(s.strokeStyle=y,s.lineWidth=1.5,s.stroke())}function o(c,l,u,h,p=Ve,f=500,y="center"){s.fillStyle=p,s.font=f+" "+h+'px -apple-system,BlinkMacSystemFont,"PingFang SC",sans-serif',s.textAlign=y,s.fillText(c,l,u)}function a(c,l,u=!1,h=2){let p=new Path2D(c);u?(s.fillStyle=l,s.fill(p)):(s.strokeStyle=l,s.lineWidth=h,s.stroke(p))}return e({rect:r,label:o,path:a,ctx:s}),n}function Rg(i,t,e){return Ch(344,650,({ctx:n,rect:s,label:r,path:o})=>{let a=n.createLinearGradient(0,0,70,650);(t?["#182d65","#4775ec","#74d9fa","#245ec6"]:["#111933","#26266a","#bd6a8f","#efbc85"]).forEach((l,u)=>a.addColorStop([0,.42,.74,1][u],l)),s(0,0,344,650,38,a),n.clip();for(let l=0;l<65;l++){let u=l*223.7%344,h=l*53.8%338;s(u,h,l%3+1,l%3+1,1.5,"#ffffff73")}o("M0 490L75 426L110 468L216 385L301 458L344 410V650H0Z","#283775",!0),o("M0 504L26 477L79 502L150 474L206 529L312 424L344 446V650H0Z","#1a265b",!0),o("M0 570Q86 497 185 549L344 492V650H0Z","#111c43",!0),o("M0 577Q127 521 344 556V650H0Z","#192b57",!0);for(let l=0;l<24;l++)s(l*87.3%332,562+l*23.1%83,l%7*4+4,1.7,.9,"#dce5ff36");e&&s(0,0,344,650,38,"#060b2f30"),r("9:41",48,24,16,Ve,700),s(123,10,98,28,18,"#070910"),s(196,17,12,12,6,"#202443"),s(199,19,5,5,3,"#394064");for(let l=0;l<4;l++)s(255+l*5,28-l*3,3.5,4+l*3,1,Ve);o("M279 22Q286 15 293 22M282 25Q286 21 290 25M286 28v.1",Ve,!1,2.5),s(299,19,21,11,3,null,Ve),s(301,21,16,7,1,Ve),s(322,22,2,5,1,Ve),s(120,631,104,5,3,Ve),i&&!t&&(s(139,58,66,66,17,"#0f142ac9","#d4c577"),o("M150 84L172 73L194 84L172 95Z",Qn,!0),o("M151 92L172 103L193 92 M151 100L172 111L193 100",Qn,!1,3)),t||(s(116,565,112,37,20,"#09112cb0","#f3f5ff91"),o("M132 584v-1a9 9 0 0 1 18 0v3q0 7-7 7 M132 581v6h3v-6z M150 581v6h-3v-6z",Ve),r("\u5728\u7EBF\u5BA2\u670D",185,584,16))})}var Ah={\u7528\u6237\u540D:"M-4-5a5 5 0 1 0 10 0a5 5 0 1 0-10 0 M-8 9Q-7-3 1 2Q9-3 10 9",\u5BC6\u7801:"M-8-2H8V10H-8ZM-5-2v-4a5 5 0 0 1 10 0v4M0 3v3",\u624B\u673A\u53F7:"M-6-10H6V10H-6ZM-1 7h2",\u9A8C\u8BC1\u7801:"M-10-8H10V6H0L-6 10V6H-10ZM-5-3H5M-5 1H2",\u56FE\u5F62\u9A8C\u8BC1\u7801:"M0-10L9-7V0Q9 6 0 11Q-9 6-9 0V-7ZM-4 0l3 3 5-6"};function Ig(i,t,e){if(!i)return["\u7528\u6237\u540D","\u5BC6\u7801"];if(t==="swiftui")return i===1?["\u7528\u6237\u540D","\u9A8C\u8BC1\u7801","\u5BC6\u7801","\u786E\u8BA4\u5BC6\u7801"]:["\u7528\u6237\u540D","\u9A8C\u8BC1\u7801","\u65B0\u5BC6\u7801"];if(i===2&&t==="objc")return["\u5BC6\u7801","\u786E\u8BA4\u5BC6\u7801"];let n=i===1?["\u7528\u6237\u540D","\u5BC6\u7801","\u786E\u8BA4\u5BC6\u7801"]:["\u7528\u6237\u540D","\u624B\u673A\u53F7","\u9A8C\u8BC1\u7801","\u65B0\u5BC6\u7801"];return e||(i===1&&n.push("\u624B\u673A\u53F7","\u9A8C\u8BC1\u7801"),n.push("\u56FE\u5F62\u9A8C\u8BC1\u7801")),n}function Rh(i,t,e,n,s){let r=t==="swiftui",o=Ig(i,t,e),a=o.length*51+(i?203:264),c=r&&!n,l=c?"#19284a":Ve,u=c?"#526481":"#d4daed",h=r?c?"#174bcc":"#86bcff":Qn,p=e&&i?56:18,f=e?248:286,y=p+f/2,v=[];return{image:Ch(322,a,({ctx:d,rect:g,label:x,path:_})=>{if(g(0,0,322,a,21,c?"#f5f8ff":e?"#231c32":"#111525"),r)for(let[A,I]of Ml.entries()){let b=16+A*90,S=A===2?110:84;i===A&&g(b,22,S,42,12,c?"#dbe6ff":"#253551"),x(I,b+S/2,43,19,A===i?h:u,650),v.push({x:b,y:12,w:S,h:60,target:A})}else if(x(Ml[i],y,38,28,l,700),e){let A=i?0:284;g(A,0,38,a,13,i?Qn:"#54324c");let I=i?"\u8FD4\u56DE\u767B\u5F55":"\u53BB\u6CE8\u518C";Array.from(I).forEach((b,S)=>x(b,A+19,a/2+27*(S-(I.length-1)/2),21,i?wh:Qn,650)),v.push({x:A,y:0,w:38,h:a,target:i?0:1})}for(let[A,I]of o.entries()){let b=98+A*51;g(p,b-21,f,42,r?12:21,c?Ve:"#ffffff0e",c?"#c8d4ed":"#a1a8bf"),d.save(),d.translate(p+23,b),_(Ah[I]??Ah.\u5BC6\u7801,u),d.restore();let S=I;i||(S=A?"\u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022":"Jobs"),I==="\u624B\u673A\u53F7"&&(S="\u{1F1E8}\u{1F1F3} +86  \u624B\u673A\u53F7"),x(S,p+45,b+1,19,i?u:l,500,"left"),I.includes("\u5BC6\u7801")?(d.save(),d.translate(p+f-24,b),_("M-11 0Q0-14 11 0Q0 14-11 0ZM-3 0a3 3 0 1 1 6 0a3 3 0 1 1-6 0",u),d.restore()):I==="\u9A8C\u8BC1\u7801"?x("\u83B7\u53D6\u9A8C\u8BC1\u7801",p+f-58,b,17,h,600):I==="\u56FE\u5F62\u9A8C\u8BC1\u7801"&&(g(p+f-95,b-15,85,30,5,"#eaf2ff"),x("J 6 A 2",p+f-53,b,17,"#294594",750))}let E=98+o.length*51;i?E+=6:(r?(x("\u8BB0\u4F4F\u5BC6\u7801",p,E,18,l,500,"left"),g(p+f-55,E-15,55,30,17,s?"#13885e":"#a3aab8"),g(p+f-(s?28:52),E-12,24,24,12,Ve)):(g(p+1,E-10,19,19,5,s?Qn:null,s?Qn:u),s&&_("M"+(p+5)+" "+E+"l4 5 7-10",wh),x("\u8BB0\u4F4F\u6211",p+60,E,18,l),x("\u5FD8\u8BB0\u5BC6\u7801",p+f-46,E,18,h,600),v.push({x:y,y:E-24,w:f/2,h:48,target:2})),v.push({x:p,y:E-24,w:r?f:f/2,h:48,target:"remember"}),E+=58),g(p,E-24,f,48,r?13:24,r?"#2455d6":e?"#dc2359":Qn);let T=i===2&&!r?t==="objc"?"\u786E\u8BA4":"\u91CD\u7F6E\u5BC6\u7801":Ml[i];x(T,y,E,22,r||e?Ve:"#422300",700),v.push({x:p,y:E-24,w:f,h:48,target:"submit"}),x(r?"Jobs\u8363\u8A89\u51FA\u54C1":"\u8FD4\u56DE\u9996\u9875",y,E+53,17,r?u:l,600),r||v.push({x:p,y:E+28,w:f,h:48,target:0})}),hits:v,height:a}}function Pg(i,t,e){let n=new En,s=new Ce,r=new Rn(-400,400,350,-350,1,2400);r.position.z=1400;let o=new Fs,a=new In(16776181,2.45);a.position.set(-3,4,5);let c=new In(13819903,1.8);c.position.set(4,-2,2),n.add(s,a,c,new fi(16777215,12635102,1.5));let l=new ji({canvas:t,alpha:!0,antialias:!0});l.setPixelRatio(Math.min(devicePixelRatio,2));let u=e==="swiftui";function h(E,T,A,I,b,S,R,N=.32){let L=new An,z=T/2-b,F=A/2-b;L.moveTo(-z,-A/2),L.lineTo(z,-A/2),L.absarc(z,-F,b,-Math.PI/2,0),L.lineTo(T/2,F),L.absarc(z,F,b,0,Math.PI/2),L.lineTo(-z,A/2),L.absarc(-z,F,b,Math.PI/2,Math.PI),L.lineTo(-T/2,-F),L.absarc(-z,-F,b,Math.PI,Math.PI*1.5);let B=new qn(L,{depth:I,bevelThickness:2,bevelSize:2,bevelSegments:3}),G=new ge(B,new Yn({color:S,metalness:N,roughness:.33}));G.position.z=R-I,E.add(G)}function p(E,T,A){let I=new hi(T);I.colorSpace=Me,I.anisotropy=Math.min(4,l.capabilities.getMaxAnisotropy());let b=new Tn({map:I,alphaTest:.5}),S=new ge(new Cn(T.width/2,T.height/2),b);return S.position.z=A,E.add(S),S}h(s,370,676,33,51,"#838eac",8,.59),h(s,361,667,7,46,"#080c19",15);for(let[E,T,A]of[[-187,126,49],[-187,63,49],[-187,203,29],[187,64,86]]){let I=new ge(new es(8,A,15,3,3),new Yn({color:"#a2aac0",metalness:.53,roughness:.26}));I.position.set(E,T,-6),s.add(I)}let f=[],y,v=280,m=.56;function d(E,T){let A=getComputedStyle(document.documentElement).colorScheme==="dark",I=E>=3,b=E%3;for(let S of[...f,y])S&&(S.removeFromParent(),S.traverse(R=>{R.geometry?.dispose(),R.material?.map?.dispose(),R.material?.dispose()}));f.length=0,y=p(s,Rg(!b,u,A),18);for(let S of[0,1,2]){let R=new Ce,{image:N,hits:L,height:z}=Rh(S,e,I,A,T);h(R,321,z-1,9,21,u&&!A?"#c3d6f5":"#333654",-3,.16);let F=p(R,N,0);R.userData={face:F,hits:L,height:z},f.push(R),s.add(R)}}function g(){let{clientWidth:E,clientHeight:T}=t,A=Math.max(624,716*E/Math.max(1,T));m=Math.min(.59,(A/2-218)/332),v=Math.min(300,A/2-m*175-8);let I=A*T/Math.max(1,E)/2;Object.assign(r,{left:-A/2,right:A/2,top:I,bottom:-I}),r.updateProjectionMatrix(),l.setSize(E,T,!1)}function x(E,T){let A=t.getBoundingClientRect();o.setFromCamera({x:2*(E.clientX-A.left)/A.width-1,y:1-2*(E.clientY-A.top)/A.height},r);let[I]=o.intersectObjects(f.map(z=>z.userData.face),!1);if(!I)return;let b=f.indexOf(I.object.parent);if(T!==b)return b;let{hits:S,height:R}=f[T].userData,N=322*I.uv.x,L=R*(1-I.uv.y);return S.find(({x:z,y:F,w:B,h:G})=>N>=z&&N<=z+B&&L>=F&&L<=F+G)?.target}function _(E,T,A){let I=E%3,b=E>=3;s.rotation.set(-.015,-.085+A*.2,0);for(let[S,R]of f.entries()){let N=(S-I+4)%3-1,L=u||b?N:N+T,z=Math.min(1,Math.abs(L)),F=Math.sign(L),B=Math.abs(L)>1;R.visible=!B||Math.abs(L)<1.5;let G=1-z*(1-m),H=B?G*Math.max(0,3-2*Math.abs(L)):G;R.scale.setScalar(H),R.rotation.y=-F*.37*z,R.rotation.z=-F*.045*z;let it=Math.sin(z*Math.PI)*104,Q=R.userData.height>450?26:-8;R.position.set(F*v*z,Q*(1-z)+z*F*18,35-z*93+it),N||(b&&(R.position.x+=T*57),u&&(R.position.y+=Math.abs(T)*22))}l.render(n,r)}return{refresh:d,resize:g,pick:x,draw:_}}function Ih(i,t){let e=i.querySelector("canvas"),n=i.querySelector(".fallback"),s=i.querySelector(".act"),r=i.querySelector("output"),o=i.querySelector(".readout small"),a=matchMedia("(prefers-reduced-motion: reduce)"),c=t.door==="swiftui",l=t.states.length,u=e.getContext("webgl2",{alpha:!0,antialias:!0})?Pg(i,e,t.door):null,h=0,p,f=!1,y=0,v=!0,m=0,d=0,g=!!u,x;i.dataset.door=t.door;function _(){y=0,!(!v||!g)&&(a.matches&&(m=d=0),u.draw(h,m,d),p===void 0&&(Math.abs(m)>.001||Math.abs(d)>.001)&&(m*=.8,d*=.72,E()))}function E(){!y&&v&&g&&(y=requestAnimationFrame(_))}function T(){g&&(u.refresh(h,f),E())}function A(L,z=!0){let F=h;h=(L+l)%l;let B=t.states[h];if(i.dataset.state=h,g)n.removeAttribute("style"),n.textContent=B.display;else{let G=getComputedStyle(document.documentElement).colorScheme==="dark",{image:H}=Rh(h%3,t.door,h>=3,G,f);n.textContent="",n.style.cssText="padding:0;background:none;box-shadow:none;display:flex;justify-content:center;height:94%;width:94%;position:absolute",H.style.cssText="position:static;visibility:visible;width:100%;height:100%;object-fit:contain;touch-action:auto;cursor:default",H.setAttribute("aria-label",B.display),n.append(H)}r.textContent=B.result,s.textContent=B.action,e.setAttribute("aria-label",B.display+"\uFF0C\u5DE6\u53F3\u6ED1\u52A8\u6216\u65B9\u5411\u952E\u5207\u6362\uFF0C\u56DE\u8F66\u4E0B\u4E00\u6B65\uFF0CHome \u590D\u4F4D"),x&&(x.textContent=h<3?"\u5207\u6362\u5230\u4FA7\u8F68":"\u5207\u6362\u5230\u6A2A\u6ED1"),m=z&&!a.matches?(h-F+7)%3-1:0,T()}let I=()=>A(h+1);c||(x=document.createElement("button"),x.type="button",x.onclick=()=>A(h+3),i.querySelector(".caption").insertBefore(x,i.querySelector(".caption span"))),i.querySelector(".prev").onclick=()=>A(h-1),i.querySelector(".next").onclick=I,s.onclick=I,e.onkeydown=L=>{if(L.key==="Home")f=!1,A(0,!1);else if(["ArrowRight","ArrowDown","Enter"," "].includes(L.key))I();else if(["ArrowLeft","ArrowUp"].includes(L.key))A(h-1);else return;L.preventDefault()};function b(L){g=L,i.classList.toggle("active",g),o.textContent=g?"\u70B9\u6309\u5361\u7247\u6216\u5DE6\u53F3\u6ED1\u52A8":"\u4F7F\u7528\u6309\u94AE\u5207\u6362\u793A\u4F8B",g&&u.resize(),A(h,!1)}b(g);let S=()=>g?T():A(h,!1);new MutationObserver(S).observe(document.documentElement,{attributes:!0,attributeFilter:["data-mode"]}),matchMedia("(prefers-color-scheme: dark)").addEventListener("change",S);let R=({start:L=0})=>{f=!1,A(L,!1)};if(!u)return R;function N(L){let z=u.pick(L,h%3);z==="remember"?(f=!f,r.textContent=f?"\u5DF2\u52FE\u9009\uFF0C\u6F14\u793A\u4E0D\u4FDD\u5B58\u51ED\u636E":"\u5DF2\u53D6\u6D88\u8BB0\u4F4F",T()):z==="submit"?r.textContent=h%3?"\u8BF7\u5B8C\u6574\u586B\u5199\u8868\u5355":"\u6A21\u62DF\u56DE\u8C03 \xB7 \u672A\u53D1\u9001\u8BF7\u6C42":Number.isInteger(z)?A((h>=3?3:0)+z):I()}return e.onpointerdown=L=>{!L.isPrimary||L.button!==0||(p=L.clientX,e.setPointerCapture(L.pointerId))},e.onpointermove=L=>{!L.isPrimary||p===void 0||a.matches||(d=Math.max(-1,Math.min(1,(L.clientX-p)/130)),E())},e.onpointerup=L=>{if(!L.isPrimary||p===void 0)return;let z=L.clientX-p;p=void 0,Math.abs(z)<8?N(L):A(h-Math.sign(z)),E()},e.onlostpointercapture=()=>{p=void 0,E()},e.addEventListener("webglcontextlost",L=>{L.preventDefault(),b(!1)}),e.addEventListener("webglcontextrestored",()=>b(!0)),new ResizeObserver(()=>{u.resize(),E()}).observe(e),new IntersectionObserver(([L])=>{v=L.isIntersecting,E()}).observe(e),R}var Dt="#182951",le="#d8e8ff",De="#f7fbff",we="#33d7bc",rn="#ffc252",Xs="#ef5549",Mi=["#2857dc","#00877b","#7051be","#bf451f"],te=Math.PI;function Sl(i){i.traverse(t=>{t.geometry?.dispose(),t.material?.map?.dispose(),t.material?.dispose()}),i.clear()}function Go(i,{kind:t,states:e,topic:n},s,r){let o=e[s].display,a=t==="progress"?parseFloat(o)/100:s/(e.length-1);function c(g,x,_,E,T,A=i){let I=new Yn({color:x,metalness:.09,roughness:.39}),b=new ge(g,I);return b.position.set(_,E,T),A.add(b),b}function l(g,x,_,E,T,A,I,b=.12,S){return c(new es(E,T,A,3,b),I,g,x,_,S)}function u(g,x,_,E,T,A=.2){let I=c(new wn(E,E,A,72),T,g,x,_);return I.rotation.x=te/2,I}function h(g,x,_,E,T,A,I=.12){let b=l((g+_)/2,(x+E)/2,T,Math.hypot(_-g,E-x)+I,I,I,A);b.rotation.z=Math.atan2(E-x,_-g)}function p(g,x,_,E,T,A=0,I=2*te,b=.08){let S=c(new Ds(E,b,12,96,I),T,g,x,_);return S.rotation.z=A,S}function f(g,x,_,E,T=.58,A="#ffffff",I=5,b=i){let S=document.createElement("canvas"),R=S.getContext("2d"),N='600 112px -apple-system, "PingFang SC", system-ui, sans-serif';R.font=N,S.width=Math.ceil(R.measureText(g).width)+24,S.height=160,R.font=N,R.textBaseline="middle",R.fillStyle=A,R.fillText(g,12,82);let L=new hi(S);L.colorSpace=Me,L.anisotropy=4;let z=Math.min(I/S.width,T/112),F=new ge(new Cn(S.width*z,160*z),new Tn({map:L,transparent:!0,depthWrite:!1}));return b.add(F),F.position.set(x,_,E),F}function y(g=o,x=-1.64,_=r,E=4.5){l(0,x,.72,E,.9,.29,_,.14),f(g,0,x,.88,.48,"white",E-.26)}function v(g=6.5,x=4.55,_=De){l(0,0,-.1,g,x,.5,_,.23)}function m(g,x,_,E=3){for(let T=0;T<E;T++)l(g-T%2*_*.1,x-T*.48,.27,_*(1-T%2*.2),.16,.13,T?le:Dt)}function d(g,x,_,E,T,A=0){let I=new An;I.moveTo(E,0),I.lineTo(-E*.56,E*.86),I.lineTo(-E*.56,-E*.86),I.closePath(),c(new qn(I,{depth:.09,bevelEnabled:!1}),T,g,x,_).rotation.z=A}if(t==="wheel"){let g=te/6,x=new Ce;i.add(x);let _=c(new wn(2.32,2.32,5.92,96),Dt,0,0,0,x);_.rotation.z=te/2;let E=[];for(let T=0;T<12;T++){let A=new Ce;x.add(A),A.rotation.x=T*g;let I=l(0,0,2.34,5.8,1.24,.24,le,.115,A),b=f(e[T%e.length].display,0,0,2.48,.66,"white",4.35,A);for(let S of[-1,1])l(S*2.54,0,2.47,.26,.058,.04,we,.02,A);E.push({plate:I,title:b})}for(let T of[-1,1]){let A=c(new wn(2.45,2.45,.25,96),r,T*3.05,0,0,x);A.rotation.z=te/2;let I=c(new wn(2.14,2.14,.15,96),Dt,T*3.23,0,0,x);I.rotation.z=te/2;for(let b=0;b<48;b++){let S=b*te/24;l(T*3.05,Math.sin(S)*2.45,Math.cos(S)*2.45,.19,.048,.036,le,.018,x).rotation.x=-S}d(T*3.62,0,1.85,.25,r,T<0?0:te)}return T=>{x.rotation.x=-T*g,E.forEach(({plate:A,title:I},b)=>{let R=Math.abs(Math.cos((b-T)*g/2))>Math.cos(g/4),N=Math.max(0,Math.cos((b-T)*g));A.material.color.set(R?r:le).lerp(new Xt(De),R?0:N),I.material.opacity=Math.max(0,Math.min(1,(N-.52)*3)),I.material.color.set(R?"#ffffff":Dt).lerp(new Xt(le),R?0:1-N**1.6)})}}switch(t){case"audio":case"network":case"signal":{let g=t==="audio";v(7.3,4.1,Dt);let x=g?29:9;for(let _=0;_<x;_++){let E=g?.16+Math.abs(1.72*Math.sin(_*.61)*Math.cos(_*1.52+.29)):t==="network"?.42+1.7*Math.abs(Math.sin((s+2)*_*.67+.24)):.28+_*.24,T=_/(x-1)<=a;l((_-(x-1)/2)*6/x,g?.62:E/2-.43,.38,g?.123:.46,E,.33,T?we:"#6988ce")}f(o,0,-1.22,.27,.73);break}case"database":for(let g=0;g<3;g++){let x=g*1.21-1.32;c(new wn(2.15,2.15,1.06,100),[Dt,r,le][g],0,x,0),u(-.68,x,2.12,.09,s===g?rn:we),u(-.36,x,2.2,.09,we)}l(1.76,-.61,2.32,3.52,1.04,.23,De),f(o,1.76,-.61,2.46,.47,Dt,3.21);break;case"tags":{v();let g=n==="\u70ED\u8BCD\u5E03\u5C40"?["\u76F8\u673A","\u6444\u5F71","\u65C5\u884C","\u5496\u5561","\u97F3\u4E50\u8282","\u81EA\u7136","\u6ED1\u96EA"]:["\u6536\u6B3E","\u652F\u51FA","\u9000\u6B3E","\u63D0\u73B0","\u6D88\u8D39","\u8F6C\u8D26","\u5176\u4ED6"];f(o,0,1.45,.34,.55,Dt),g.slice(0,s?7:3).forEach((x,_)=>{let E=(_%3-1)*1.88,T=.52-Math.floor(_/3)*.91;l(E,T,.31,1.7,.72,.26,_===s?r:le),f(x,E,T,.46,.38,_===s?"white":Dt)});break}case"floating":v(),m(-.62,1.55,3.49,5),u(s===2?2.48:0,s===2?-.94:0,.62,.62,s?r:Dt),f("?",s===2?2.48:0,s===2?-.94:0,.76,.7);break;case"gesture":{v(4.6,4.6,Dt);let g=[[-1.26,1.26],[0,0],[1.26,1.26]];for(let x=0;x<s;x++)h(...g[x],...g[x+1],.44,we);for(let x of[-1.26,0,1.26])for(let _ of[-1.26,0,1.26])u(x,_,.44,.24,g.slice(0,s+1).some(([E,T])=>E===x&&T===_)?we:De);break}case"scan":case"capture":case"document":case"folder":{if(t==="folder"&&(l(-1.57,1.64,-.46,2.5,1,.4,r),l(0,0,-.44,6,3.82,.48,r)),v(4.3,4.98),t==="document"&&l(-2,0,.2,.22,4.65,.12,r),m(.04,1.75,3.12,2),f(o,0,.12,.37,.72,r,3.6),m(.04,-1.1,3.12,2),t==="folder"&&(l(0,-1.18,.51,6,2,.35,rn).rotation.x=-.22),t==="scan"||t==="capture"){for(let g of[-2.7,2.7])for(let x of[-1.21,1.21])h(g,x,g*.77,x,.46,r),h(g,x,g,x*.56,.46,r);h(-2.49,.9-1.73*a,2.49,.9-1.73*a,.52,we,.08)}break}case"step":case"ticker":case"captcha":case"transform":if(v(7,2.62,t==="captcha"?De:Dt),t==="step")for(let g of[-2.32,2.32])l(g,0,.4,1.56,1.6,.5,r,.24),f(g<0?"\u2212":"+",g,0,.68,1);t==="captcha"&&(h(-2.95,-.56,2.95,.44,.32,we,.05),h(-2.95,.72,2.95,-.68,.32,rn,.04)),f(o,0,0,.46,1.11,t==="captcha"?r:"white",5.97),t==="transform"&&e.forEach((g,x)=>{let _=(x-(e.length-1)/2)*2.2;l(_,-1.93,.1,2.01,.88,.34,x===s?r:le),f(g.display,_,-1.93,.31,.37,x===s?"white":Dt,1.82)});break;case"shield":case"lock":if(t==="lock"){let g=n==="\u79C1\u5BC6\u76F8\u518C\u9A8C\u8BC1"?s===0:s===1,x=g?0:.62;p(x,g?.73:1.04,0,1.14,Dt,0,te,.21);for(let _ of[-1,1])h(x+_*1.14,g?.73:1.04,x+_*1.14,!g&&_===1?.86:.13,0,Dt,.43);l(0,-.62,0,4.39,2.72,.93,r,.39),f(o,0,-.62,.49,.74)}else{let g=new An;g.moveTo(0,2.32),g.lineTo(2,1.52),g.bezierCurveTo(2,-.46,2,-1.3,0,-2.32),g.bezierCurveTo(-2,-1.3,-2,-.46,-2,1.52),g.closePath(),c(new qn(g,{depth:.39,bevelSize:.12,bevelThickness:.12}),r,0,0,-.11),f(o,0,.1,.57,.69,"white",3.44)}break;case"progress":{v(7.68,2.91,Dt);let g=a*5.6-2.8;l(0,-.42,.32,5.8,.21,.19,"#62769b"),s&&l((g-2.8)/2,-.42,.45,g+2.8,.21,.19,we),u(g,-.42,.57,.29,De),l(g,.57,.41,1.61,.84,.36,r),f(o,g,.57,.62,.43);break}case"slider":{let g=-te/2+1.05,x=te*2-2.1,_=g+x*(1-parseInt(o)/100);p(0,-.31,.21,2.37,Dt,g,x,.21),s&&p(0,-.31,.22,2.37,we,_,x*parseInt(o)/100,.23),u(2.37*Math.cos(_),2.37*Math.sin(_)-.31,.38,.4,r,.46),u(0,-.31,.23,1.45,Dt),f(o,0,-.31,.38,.76);break}case"dial":case"timer":case"clock":{let g=t==="clock",x=o.endsWith("%")?parseFloat(o)/100:a;u(0,0,0,2.39,Dt,.52),p(0,0,.34,2.09,"#485c89",0,2*te,.116),!g&&x>0&&p(0,0,.35,2.09,we,te/2-x*2*te,x*2*te,.135);for(let _=0;_<60;_++){let E=_*te/30,T=_%5===0?1.57:1.73;h(T*Math.cos(E),T*Math.sin(E),1.8*Math.cos(E),1.8*Math.sin(E),.38,le,.035)}if(g){let _=n==="\u6307\u9488\u65F6\u949F"?[10,8]:[9,0],E=Math.min(s,2)*te/30;n==="\u6307\u9488\u65F6\u949F"&&h(0,0,1.57*Math.sin(E),1.57*Math.cos(E),.54,rn,.044);for(let[T,A]of[[.8,(_[0]||0)*5+(_[1]||0)/12],[1.38,_[1]||0]])h(0,0,T*Math.sin(A*te/30),T*Math.cos(A*te/30),.48,we)}else u(2.09*Math.sin(x*2*te),2.09*Math.cos(x*2*te),.56,.18,rn);f(o,0,g?-.83:0,.69,g?.38:.79,"white",3);break}case"transfer":{let g=e.length,x=Math.min(2.49,6/(g-1)),_=E=>(E-(g-1)/2)*x;h(_(0),0,_(g-1),0,0,Dt,.18),s&&h(_(0),0,_(s),0,.08,we,.2),e.forEach((E,T)=>{u(_(T),0,.23,T===s?.68:.47,T===s?r:Dt,.54),f(String(T+1),_(T),0,.54,.48),l(_(T),-1.26,.24,x-.08,.76,.24,le),f(E.display,_(T),-1.26,.45,.4,Dt,x-.16)}),l(_(s),1.35,0,1.37,.84,.48,we),h(_(s)-.53,1.62,_(s),1.26,.26,Dt,.055),h(_(s)+.53,1.62,_(s),1.26,.26,Dt,.055);break}case"refresh":case"fuse":v(5.8,4.62),t==="refresh"&&(m(0,-.92,4.24,2),f(o,0,-.12,.34,.41,Dt));for(let g of[-1,1]){let x=t==="refresh"?.97:0;c(new Ls(.52,48,24),g===1?r:we,g*(s===1?1.33:.31),x,.52)}t==="fuse"&&y();break;case"rain":for(let g=0;g<5;g++){let x=(g-2)*1.31,_=Math.sin(g*2+s)*1.23+.42;l(x,_,.03,1.18,1.71,.28,Xs).rotation.z=Math.cos(g)*.18,u(x,_,.29,.32,rn)}y();break;case"avatar":case"call":case"glyph":case"ribbon":case"tile":case"palette":if(t==="avatar"||t==="call")u(0,.44,0,2.13,Mi[s%3],.42),f(t==="call"?"\u260E":o,0,.44,.26,1.72),t==="call"&&y(o,-1.81,s===1?"#008270":Xs);else{let g=t==="tile"&&!s?.01:.47;t==="tile"&&s===2&&l(.24,-.27,-.41,4.2,4.15,.31,Dt,g),l(0,0,0,4.22,4.22,.98,t==="palette"?s?Dt:De:n==="\u56FE\u5C42\u6E10\u663E"?[le,"#748bc0",r][s]:r,g),t==="ribbon"?(f("\u2726",0,0,.54,2.41),l(.94,.95,.64,3.27,.76,.19,[Dt,Xs,"#007259"][s]).rotation.z=-te/4,f(o,.94,.95,.76,.4).rotation.z=-te/4):f(o,0,0,.54,t==="glyph"?2.3:.86,t==="palette"&&!s?Dt:"white",3.72)}break;case"ruler":{let g=6+a*1.02;l(0,0,0,g,2,.54,rn);for(let x=-14;x<=14;x++)l(x*(g-.5)/28,.73,.31,.042,x%5?.33:.55,.08,Dt);f(o,0,-.32,.33,.72,Dt);break}case"grid":case"calendar":case"sheet":{let g=t==="grid",x=t==="calendar",_=x?7:3,E=3;v(x?7:5.56,4.78);for(let T=0;T<E*_;T++){let A=(T%_-(_-1)/2)*(x?.9:1.62),I=(1-Math.floor(T/_))*1.07-.47;if(n==="\u6BCF\u5468\u9996\u65E5"&&s&&T<6)continue;let b=n==="\u6BCF\u5468\u9996\u65E5"&&s?T-5:T+1,S=x?n==="\u6BCF\u5468\u9996\u65E5"?b===1:n==="\u8D77\u6B62\u65E5\u671F"?s>0&&T<(s===1?1:7):parseInt(o)===T+1:g?o.startsWith("\u9009\u4E2D")&&T<s:[0,2,8][s]===T,R=S?.49:.28;if(!(g&&o==="\u5DF2\u79FB\u9664"&&T===8))if(l(A,I,R,x?.79:1.46,.93,.24,S?r:g&&o!=="\u52A0\u8F7D\u4E2D"?Mi[(T+s)%4]:le),g){if(S)f("\u2713",A,I,R+.14,.53);else if(o!=="\u52A0\u8F7D\u4E2D"){if(o==="\u89C6\u9891"||o==="\u6DF7\u9009"&&T%2){d(A,I,R+.17,.33,De);continue}u(A-.36,I+.16,R+.13,.108,rn,.04),d(A+.12,I-.09,R+.14,.32,De,te/2)}}else f(x?String(b):"ABC"[T%3]+(1+Math.floor(T/3)),A,I,R+.14,.37,S?"white":Dt)}f(o,0,1.62,.31,.56,Dt);break}case"orientation":h(-1.75,0,1.65,0,0,r,.45),d(-1.62,0,0,1.17,r,te),i.rotation.z=s*te/2;break;case"photo":case"rotate":case"video":{v(4.46,3.42,r),t!=="photo"||s===1?(u(-1.33,.74,.29,.42,rn),d(.67,-.29,.32,1.29,we,te/2),d(-.67,-.56,.53,.89,De,te/2)):f(s?"\xD7":"\u2026",0,0,.36,1.45),t==="video"&&(u(0,0,.66,.69,Dt),s===1&&n==="\u77ED\u89C6\u9891\u5F55\u5236"?u(0,0,.86,.32,Xs):d(.03,0,.92,.38,De)),t==="rotate"?i.rotation.z=-s*te/2:y(o,-1.88);break}case"linked":case"tabs":case"sources":{if(v(),t==="linked")e.forEach((g,x)=>{l(-1.99,1.24-x*1.24,.41,2.04,.97,.33,s===x?r:le),f(g.display,-1.99,1.24-x*1.24,.61,.49,s===x?"white":Dt)}),e[s].result.split(" \xB7 ").forEach((g,x)=>{u(.03,.78-x*1.56,.39,.32,Mi[(s+x)%3]),f(g,1.52,.78-x*1.56,.4,.56,Dt)});else if(t==="sources")for(let g=1;g<4;g++){let x=2.61-g*1.29;l(0,x,.33,5.6,1.04,.23,s===g?r:le),f(e[g].display,0,x,.49,.53,s===g?"white":Dt)}else{let g=e.length,x=n==="\u6309\u94AE\u4E0E\u5206\u9875"?-1.51:1.51;e.forEach((_,E)=>{let T=(E-(g-1)/2)*5.98/g;f(_.display,T,x,.33,.48,E===s?r:Dt),s===E&&l(T,x-.42,.33,1.22,.091,.12,r)}),u(-1.96,x<0?.59:-.59,.31,.67,Mi[s]),m(.99,x<0?1:-.11,3.13)}break}case"adaptive":case"login":{if(v(5.66,4.84),t==="adaptive"){f(o,0,1.52,.23,.56,Dt),f("\u901A\u77E5",-1.32,.38,.23,.48,Dt);let g=s===1?"#685297":s===2?"#15834f":Dt;l(1.35,.38,.39,1.45,.85,.71,g,.34),u(s===0?1.08:1.63,.38,.79,.31,De),l(0,-1.23,.47,4.2,1,.8,g,s===1?.4:.13),f(s?"\u7EE7\u7EED":".ui",0,-1.23,.92,.51)}else{for(let g=0;g<2;g++){let x=1.33-g*1.19;l(0,x,.32,4.85,.91,.19,le),f(g?s?"\u9A8C\u8BC1\u7801":"\u2022\u2022\u2022\u2022\u2022\u2022":s?"\u624B\u673A\u53F7":"\u5E10\u53F7",-1.25,x,.45,.44,Dt,1.83)}y(o,-1.29)}break}case"gantt":v();for(let g=-2;g<=2;g++)h(g,-1.83,g,1.83,.17,le,.06);for(let g=0;g<3;g++)l(g-1,1.2-g*1.2,.3,3.11,.83,.27,g===1?r:le);s&&f(o,0,0,.46,.51),s===2&&l(-1.42,0,.51,.17,.76,.21,rn);break;case"portraits":for(let g=2;g>=0;g--){let x=g===0?0:g===1?2.08:-2.08;u(x,g?-.44:.26,g?-.26:.17,g?1.22:1.85,Mi[(g+s)%3],.41),f(e[(g+s)%3].display,x,g?-.44:.26,g?-.031:.41,g?.69:1.49)}break;case"drawer":{v(5.55,4.44,Dt);for(let x=0;x<3;x++)f(["\u6D88\u606F","\u8054\u7CFB\u4EBA","\u8BBE\u7F6E"][x],-1.72,1.23-x*1.15,.2,.42);let g=s?1.24:0;l(g,0,.47,s?3.26:5.61,4.42,.48,De,.2),f("\u4E3B\u9875",g,1.35,.74,.54,Dt);for(let x=0;x<4;x++)l(g,.36-x*.55,.77,s?2.47:4.52,.21,.12,x?le:r);break}case"array":for(let g=1;g<=3;g++){let x=2.38*(g-2);l(x,0,0,2.1,1.72,.61,g<=s?r:le),f(g<=s?e[g].display:"+",x,0,.34,.48,g<=s?"white":Dt),f("["+(g-1)+"]",x,-1.44,.1,.38,r)}break;case"deck":case"windows":for(let g=2;g>=0;g--){let x=(1-g)*.52,_=(g-1)*.57,E=-g*.43;if(l(x,_,E,5.69,3.4,.41,t==="deck"?Mi[(s+g)%3]:g?le:r,.21),!g){u(x-2.03,_+.93,E+.26,.31,rn),f(o,x,_,E+.26,.71);for(let T=0;T<4;T++)l(x-1.79+T*1.18,_-1,E+.25,.74,.12,.08,le)}}break;case"dialog":{v(6.2,4.36,Dt);let g=n==="\u534A\u5C4F\u8F6C\u573A",x=g?s*.36-1.8:0;if(l(0,x,.42,5.65,g?2.09:3.38,.46,De,.22),f(o,0,x+(g?0:.52),.68,.58,Dt),!g)for(let _ of[-1,1])l(_*1.33,-.83,.79,2.41,.89,.26,_<0?le:r),f(_<0?"\u53D6\u6D88":"\u786E\u5B9A",_*1.33,-.83,.95,.42,_<0?Dt:"white");break}case"keyboard":case"form":case"menu":case"bar":case"notice":case"list":case"feed":case"swipe":{v();let g=["bar","notice"].includes(t);if(["keyboard","form"].includes(t)){if(m(0,1.46,4.8,2),t==="keyboard"&&s)for(let _=0;_<18;_++)l((_%9-4)*.6,-.83-Math.floor(_/9)*.61,.34,.51,.49,.27,Dt);y(o,t==="keyboard"&&s?.21:-.97,o==="\u5DF2\u7981\u7528"?"#586b83":r)}else if(g)m(0,.15,4.91,4),y(o,t==="notice"&&s?-.36:1.33,r,5.92);else{if(t==="feed"&&!s&&o==="\u6682\u65E0\u5185\u5BB9"){l(0,.42,.44,1.9,1.32,.41,le),h(-.84,.87,0,.33,.71,Dt,.065),h(.84,.87,0,.33,.71,Dt,.065),f(o,0,-1.08,.31,.55,Dt);break}for(let _=0;_<3;_++){let E=1.31-_*1.31,T=t==="swipe"&&s===1&&_===0?-1.18:0;if(!_&&T&&l(2.25,E,.32,1.12,1,.24,Xs),!_&&t!=="feed")l(T,E,.52,5.61,1.09,.38,r),f(o,T,E,.74,.47);else{let A=t==="feed"&&!s;u(-2.17,E,.37,.4,A?le:Mi[(_+s)%3]),A?l(.55,E,.37,3.92,.41,.18,le):m(.44,E+.22,3.65,2)}}}break}default:throw Error("\u672A\u5B9E\u73B0\u7684\u6A21\u578B "+t)}}function Ph(i){let t=i.querySelector("canvas"),e=i.querySelector(".fallback"),n=i.querySelector("output"),s=i.querySelector(".act"),r=JSON.parse(i.dataset.demo);if(r.door)return Ih(i,r);let o=r.kind==="wheel",a=r.states.length,c=matchMedia("(prefers-reduced-motion: reduce)"),l=new En,u=new Ce,h=new Rn(-4,4,3,-3,.1,50);h.position.z=16;let p=new In(16776181,2.35);p.position.set(-4,7,6);let f=new In(12704511,1.2);f.position.set(4,-3,3),l.add(u,p,f,new fi(16777215,12111615,1.65));let y,v,m,d,g=!0,x=0,_=0,E=0,T=0;function A(){if(m=0,!g||!y)return;_=c.matches||d?E:_+(E-_)*.24;let q=r.kind==="database"?.32:o?.015:.12,ut=o?-.13:-.18;u.rotation.x=q,u.rotation.y=ut+T,v&&v(_),y.render(l,h),!d&&(Math.abs(_-E)>.001||Math.abs(T)>.001)&&(T*=.8,I())}function I(){!m&&g&&y&&(m=requestAnimationFrame(A))}function b(q,ut=!1){let St=x;E=q,x=(Math.round(q)%a+a)%a;let Ft=r.states[x];e.textContent=Ft.display,n.textContent=ut?(r.topic==="\u57CE\u5E02\u9009\u62E9"?"byResult \u2192 ":"\u5DF2\u8FD4\u56DE \xB7 ")+Ft.display:Ft.result,s.textContent=Ft.action,i.dataset.state=x,y&&!o&&St!==x&&(Sl(u),Go(u,r,x,i.dataset.color),T=c.matches||F?0:.16*Math.sign(x-St)),I()}let S=q=>Math.max(0,Math.min(a-1,q)),R=q=>b(Math.round(E)+q);function N(q){return r.states.reduce((ut,St,Ft)=>Math.abs(parseInt(St.display)-q)<Math.abs(parseInt(r.states[ut].display)-q)?Ft:ut,0)}let L={wheel:"\u4E0A\u4E0B\u62D6\u52A8\u6216\u6EDA\u52A8\u9009\u62E9",progress:"\u6CBF\u8FDB\u5EA6\u6761\u62D6\u52A8",slider:"\u6CBF\u5F27\u7EBF\u62D6\u52A8\u6ED1\u5757",step:"\u70B9\u6309\u6A21\u578B\u4E0A\u7684 \u2212 \u6216 +",linked:"\u70B9\u9009\u5DE6\u4FA7\u5206\u7C7B",tabs:"\u70B9\u9009\u680F\u76EE\u6216\u6ED1\u52A8",sources:"\u70B9\u9009\u76F8\u518C\u3001\u62CD\u6444\u6216\u53D6\u6D88",swipe:"\u5411\u5DE6\u6ED1\u52A8\u5217\u8868\u884C",refresh:"\u5411\u4E0B\u62D6\u52A8\u5237\u65B0"};function z(q){let ut=t.getBoundingClientRect(),St=((q.clientX-ut.left)/ut.width*2-1)*h.right,Ft=(1-(q.clientY-ut.top)/ut.height*2)*h.top;switch(r.kind){case"progress":return N((St+2.8)/5.6*100);case"slider":{let J=100*(.5+Math.atan2(St,Ft+.31)/(2*Math.PI-2.1));return N(J)}case"step":return S(x+Math.sign(St));case"tabs":return S(Math.floor((St/6+.5)*a));case"linked":return S(1-Math.round(Ft/1.24));case"sources":return 1+Math.max(0,Math.min(2,1-Math.round(Ft/1.29)))}}let F=["progress","slider"].includes(r.kind),B=()=>o?b(Math.round(E),!0):R(1);if(i.querySelector(".prev").onclick=()=>R(-1),i.querySelector(".next").onclick=()=>R(1),s.onclick=B,t.onkeydown=q=>{let ut={ArrowDown:()=>R(1),ArrowRight:()=>R(1),ArrowUp:()=>R(-1),ArrowLeft:()=>R(-1),Home:()=>b(0),Enter:B," ":B}[q.key];ut&&(q.preventDefault(),ut())},t.onpointerdown=q=>{!q.isPrimary||q.button!==0||(d={x:q.clientX,y:q.clientY,start:Math.round(E)},t.setPointerCapture(q.pointerId))},t.onpointermove=q=>{if(!d||!q.isPrimary)return;let ut=d.x-q.clientX,St=d.y-q.clientY;if(F){let Ft=z(q);Ft!==x&&b(Ft)}else o?b(d.start+St/(t.clientHeight*.2)):c.matches||(T=Math.max(-.4,Math.min(.4,-ut/260)),I())},t.onpointerup=q=>{if(!d||!q.isPrimary)return;let{x:ut,y:St,start:Ft}=d;d=null;let qt=Math.abs(ut-q.clientX)>Math.abs(St-q.clientY)?ut-q.clientX:St-q.clientY;if(F)return b(z(q));if(Math.abs(qt)<6){let J=z(q);if(Number.isInteger(J))return b(J);if(!o)return B();let et=(q.clientY-t.getBoundingClientRect().top)/t.clientHeight-.5;return Math.abs(et)<.1?B():b(Ft+(et<0?-1:1))}if(r.kind==="refresh"&&q.clientY>St)return R(1);b(o?Math.round(E):Ft+(qt<0?-1:1))},t.onlostpointercapture=()=>{d&&(d=null,b(Math.round(E)))},o){let q=0,ut=0;t.addEventListener("wheel",St=>{St.ctrlKey||(St.preventDefault(),St.timeStamp-ut>160&&(q=0),ut=St.timeStamp,q+=St.deltaY*(St.deltaMode?32:1),Math.abs(q)>=35&&(R(Math.sign(q)),q=0))},{passive:!1})}function G(){let q=t.clientWidth/Math.max(1,t.clientHeight),ut=Math.max(2.94,4.18/q);Object.assign(h,{top:ut,bottom:-ut,left:-ut*q,right:ut*q}),h.updateProjectionMatrix(),y.setSize(t.clientWidth,t.clientHeight,!1),I()}function H(q){i.classList.toggle("active",q),i.querySelector(".readout small").textContent=q?L[r.kind]||"\u70B9\u6309\u6A21\u578B\u6216\u62D6\u52A8\u5207\u6362":"\u4F7F\u7528\u6309\u94AE\u5207\u6362\u793A\u4F8B"}function it(q){let ut=r.states!==q.states;r=q,a=r.states.length,_=q.start||0,T=0,ut&&y&&(Sl(u),v=Go(u,r,_,i.dataset.color),x=_),b(_)}b(0);let Q=t.getContext("webgl2",{alpha:!0,antialias:!0});return Q?(y=new ji({canvas:t,context:Q,alpha:!0,antialias:!0}),y.setPixelRatio(Math.min(devicePixelRatio,2)),v=Go(u,r,0,i.dataset.color),t.addEventListener("webglcontextlost",()=>H(!1)),t.addEventListener("webglcontextrestored",()=>{H(!0),G()}),new ResizeObserver(G).observe(t),new IntersectionObserver(([q])=>{g=q.isIntersecting,I()}).observe(t),H(!0),G(),it):(H(!1),it)}function Lh(i){let t=document.querySelector(".stage");if(!t)return;let e=t.cloneNode(!0);Ph(t),Eh(e,Ph,i)}var Dh=new U,Lg=new tn,Uh=new U,Wo=class extends ve{constructor(t=document.createElement("div")){super(),this.isCSS3DObject=!0,this.element=t,this.element.style.position="absolute",this.element.style.pointerEvents="auto",this.element.style.userSelect="none",this.element.setAttribute("draggable",!1),this.addEventListener("removed",function(){this.traverse(function(e){e.element instanceof e.element.ownerDocument.defaultView.Element&&e.element.parentNode!==null&&e.element.remove()})})}copy(t,e){return super.copy(t,e),this.element=t.element.cloneNode(!0),this}};var fn=new re,Dg=new re,Xo=class{constructor(t={}){let e=this,n,s,r,o,a={camera:{style:""},objects:new WeakMap},c=t.element!==void 0?t.element:document.createElement("div");c.style.overflow="hidden",this.domElement=c;let l=document.createElement("div");l.style.transformOrigin="0 0",l.style.pointerEvents="none",c.appendChild(l);let u=document.createElement("div");u.style.transformStyle="preserve-3d",l.appendChild(u),this.getSize=function(){return{width:n,height:s}},this.render=function(m,d){let g=d.projectionMatrix.elements[5]*o;d.view&&d.view.enabled?(l.style.transform=`translate( ${-d.view.offsetX*(n/d.view.width)}px, ${-d.view.offsetY*(s/d.view.height)}px )`,l.style.transform+=`scale( ${d.view.fullWidth/d.view.width}, ${d.view.fullHeight/d.view.height} )`):l.style.transform="",m.matrixWorldAutoUpdate===!0&&m.updateMatrixWorld(),d.parent===null&&d.matrixWorldAutoUpdate===!0&&d.updateMatrixWorld();let x,_;d.isOrthographicCamera&&(x=-(d.right+d.left)/2,_=(d.top+d.bottom)/2);let E=d.view&&d.view.enabled?d.view.height/d.view.fullHeight:1,T=d.isOrthographicCamera?`scale( ${E} )scale(`+g+")translate("+h(x)+"px,"+h(_)+"px)"+p(d.matrixWorldInverse):`scale( ${E} )translateZ(`+g+"px)"+p(d.matrixWorldInverse),I=(d.isPerspectiveCamera?"perspective("+g+"px) ":"")+T+"translate("+r+"px,"+o+"px)";a.camera.style!==I&&(u.style.transform=I,a.camera.style=I),v(m,m,d,T)},this.setSize=function(m,d){n=m,s=d,r=n/2,o=s/2,c.style.width=m+"px",c.style.height=d+"px",l.style.width=m+"px",l.style.height=d+"px",u.style.width=m+"px",u.style.height=d+"px"};function h(m){return Math.abs(m)<1e-10?0:m}function p(m){let d=m.elements;return"matrix3d("+h(d[0])+","+h(-d[1])+","+h(d[2])+","+h(d[3])+","+h(d[4])+","+h(-d[5])+","+h(d[6])+","+h(d[7])+","+h(d[8])+","+h(-d[9])+","+h(d[10])+","+h(d[11])+","+h(d[12])+","+h(-d[13])+","+h(d[14])+","+h(d[15])+")"}function f(m){let d=m.elements;return"translate(-50%,-50%)"+("matrix3d("+h(d[0])+","+h(d[1])+","+h(d[2])+","+h(d[3])+","+h(-d[4])+","+h(-d[5])+","+h(-d[6])+","+h(-d[7])+","+h(d[8])+","+h(d[9])+","+h(d[10])+","+h(d[11])+","+h(d[12])+","+h(d[13])+","+h(d[14])+","+h(d[15])+")")}function y(m){m.isCSS3DObject&&(m.element.style.display="none");for(let d=0,g=m.children.length;d<g;d++)y(m.children[d])}function v(m,d,g,x){if(m.visible===!1){y(m);return}if(m.isCSS3DObject){let _=m.layers.test(g.layers)===!0,E=m.element;if(E.style.display=_===!0?"":"none",_===!0){m.onBeforeRender(e,d,g);let T;m.isCSS3DSprite?(fn.copy(g.matrixWorldInverse),fn.transpose(),m.rotation2D!==0&&fn.multiply(Dg.makeRotationZ(m.rotation2D)),m.matrixWorld.decompose(Dh,Lg,Uh),fn.setPosition(Dh),fn.scale(Uh),fn.elements[3]=0,fn.elements[7]=0,fn.elements[11]=0,fn.elements[15]=1,T=f(fn)):T=f(m.matrixWorld);let A=a.objects.get(m);if(A===void 0||A.style!==T){E.style.transform=T;let I={style:T};a.objects.set(m,I)}E.parentNode!==u&&u.appendChild(E),m.onAfterRender(e,d,g)}}for(let _=0,E=m.children.length;_<E;_++)v(m.children[_],d,g,x)}}};var qo=(i,t)=>Math.max(0,Math.min(i,t)),Nh=i=>String(i).padStart(2,"0");function Ug(i){if(i.includes("BRStringPicker")){let r=i.match(/\.byDataSource\(\s*(\[[^\]]*\])/)?.[1],o;try{o=JSON.parse(r)}catch{return null}if(!o.length||o.some(c=>typeof c!="string"))return null;let a=qo(Number(i.match(/\.bySelectedIndex\(\s*(\d+)/)?.[1]||0),o.length-1);return{title:"BRStringPicker",labels:["\u9009\u9879"],start:[a],limits:()=>[o.length-1],item:(c,l)=>o[l],result:([c])=>o[c]}}let t=new Date,e=t.getFullYear(),n=e-100;return{title:i.includes("BRDatePicker")?"BRDatePicker":"BRSystemDatePicker",labels:["\u5E74","\u6708","\u65E5"],start:[e-n,t.getMonth(),t.getDate()-1],limits:([r,o])=>[130,11,new Date(n+r,o+1,0).getDate()-1],item:(r,o)=>[n+o+"\u5E74",o+1+"\u6708",o+1+"\u65E5"][r],result:([r,o,a])=>[n+r,Nh(o+1),Nh(a+1)].join("-")}}function Fh(i,t){let e=Ug(t);if(!e)return i.textContent="\u6B64\u793A\u4F8B\u9700\u8981\u7531\u5BBF\u4E3B\u63D0\u4F9B\u6587\u672C\u9009\u9879\u3002",()=>i.replaceChildren();let n=t.includes(".awaitResult("),s=n?"awaitResult()":"byResult",r=t.match(/print\(\w+\)/)?.[0],o=matchMedia("(prefers-reduced-motion: reduce)"),a=document.createElement("div");a.className="brp",a.innerHTML='<div class="brp-bar"><button type="button">\u53D6\u6D88</button><strong></strong><button type="button">\u786E\u8BA4</button></div><div class="brp-wheel"></div><output aria-live="polite"></output>',i.append(a),a.querySelector("strong").textContent=e.title;let[c,l]=a.querySelectorAll("button"),u=a.querySelector(".brp-wheel"),h=a.querySelector("output"),p=new En,f=new Te,y=new Xo;y.domElement.setAttribute("aria-hidden","true"),u.append(y.domElement);let v=e.labels.map(()=>Array.from({length:7},()=>{let F=new Wo(document.createElement("span"));return p.add(F),F})),m=e.start.slice(),d=m.slice(),g=e.limits(m),x=0,_=null,E=e.labels.map((F,B)=>{let G=document.createElement("div");G.setAttribute("role","spinbutton"),G.setAttribute("aria-label",F),G.setAttribute("aria-valuemin","1"),G.tabIndex=0,u.append(G),G.onkeydown=Q=>{let q={ArrowDown:1,ArrowUp:-1,PageDown:5,PageUp:-5,Home:-1/0,End:1/0};if(Object.hasOwn(q,Q.key))A(B,m[B]+q[Q.key]);else if(Q.key==="ArrowRight"||Q.key==="ArrowLeft")E[qo(B+(Q.key==="ArrowRight"?1:-1),E.length-1)].focus();else if(Q.key==="Enter")l.click();else return;Q.preventDefault(),Q.stopPropagation()};let H=0,it=0;return G.addEventListener("wheel",Q=>{Q.ctrlKey||(Q.preventDefault(),(Q.timeStamp-H>150||it*Q.deltaY<0)&&(it=0),H=Q.timeStamp,it+=Q.deltaY*(Q.deltaMode?40:1),Math.abs(it)>=32&&(A(B,m[B]+Math.sign(it)),it=0))},{passive:!1}),G.onpointerdown=Q=>{!Q.isPrimary||Q.button!==0||(G.setPointerCapture(Q.pointerId),_={id:Q.pointerId,c:B,y:Q.clientY,from:m[B]})},G.onpointermove=Q=>{_?.id===Q.pointerId&&A(B,_.from+(_.y-Q.clientY)/I)},G.onpointerup=Q=>{if(_?.id!==Q.pointerId)return;let{from:q,y:ut}=_;_=null;let St=G.getBoundingClientRect(),Ft=(Q.clientY-St.top-St.height/2)/I;A(B,q+(Math.abs(ut-Q.clientY)<5?Ft:(ut-Q.clientY)/I))},G.onlostpointercapture=()=>{_=null,R()},G});function T(){E.forEach((F,B)=>{F.setAttribute("aria-valuemax",g[B]+1),F.setAttribute("aria-valuenow",m[B]+1),F.setAttribute("aria-valuetext",e.item(B,m[B]))}),h.textContent=n?"awaitResult() \u6B63\u5728\u7B49\u5F85\u9009\u62E9":"\u62D6\u52A8\u6216\u70B9\u9009\u6EDA\u8F6E\uFF0C\u786E\u8BA4\u540E\u89E6\u53D1 byResult"}function A(F,B){let G=qo(B,g[F]);m[F]=Math.round(G),g=e.limits(m),E.length===3&&(m[2]=Math.min(m[2],g[2])),_?.c===F&&(d[F]=G),T(),R()}l.onclick=()=>{let F=e.result(m);h.textContent=s+(r?" \xB7 "+r:"")+" \u2192 "+F+(E.length===3?"\uFF08\u672C\u5730\u65E5\u671F\uFF09":"")},c.onclick=()=>{e.start.forEach((F,B)=>m[B]=F),g=e.limits(m),T(),h.textContent=n?"awaitResult() \u629B\u51FA BRPickerAwaitError.cancelled":"\u5DF2\u53D6\u6D88\uFF0C\u672A\u89E6\u53D1 byResult",R()};let I=43,b=111,S=Math.asin(I/b);function R(){x||(x=requestAnimationFrame(N))}function N(){x=0;let F=u.clientWidth/E.length;v.forEach((B,G)=>{let H=m[G]-d[G];o.matches||Math.abs(H)<.005?d[G]=m[G]:_?.c!==G&&(d[G]+=H*.32,R()),B.forEach((it,Q)=>{let q=Math.round(d[G])+Q-3;if(it.visible=q>=0&&q<=g[G],!it.visible)return;let ut=(q-d[G])*S;it.position.set((G-(E.length-1)/2)*F,-b*Math.sin(ut),b*(Math.cos(ut)-1)),it.rotation.x=ut;let St=e.item(G,q);it.element.textContent!==St&&(it.element.textContent=St),it.element.classList.toggle("brp-selected",q===m[G]),it.element.style.opacity=qo(2.8-Math.abs(q-d[G]),1)*Math.cos(ut)})}),y.render(p,f)}function L(){let F=u.clientWidth,B=u.clientHeight;!F||!B||(f.position.z=720,f.aspect=F/B,f.fov=360/Math.PI*Math.atan(B/(2*f.position.z)),f.updateProjectionMatrix(),y.setSize(F,B),R())}let z=new ResizeObserver(L);return z.observe(u),T(),L(),()=>{z.disconnect(),cancelAnimationFrame(x),p.clear(),a.remove()}}Lh(Fh);})();

;
// 按简体原文索引，译文依次为繁、藏、英、日、法、西、德、俄、韩。未译的文档保留原文。
window.jobsSiteWords = {
  "本地查询": ["本機查詢","རང་སར་འཚོལ","Local query","ローカル検索","Requête locale","Consulta local","Lokale Abfrage","Локальный запрос","로컬 조회"],
  "打开连接": ["開啟連線","སྦྲེལ་སྒོ་ཕྱེ","Connect","接続","Se connecter","Conectar","Verbinden","Подключить","연결"],
  "指定沙盒文件和语句配置": ["指定沙盒檔案與陳述式設定","བྱེ་སྒམ་ཡིག་ཆ་དང་བཀའ་སྒྲིག","Choose sandbox file and statements","サンドボックスのファイルと文を指定","Choisir fichier isolé et requêtes","Elegir archivo local y sentencias","Sandbox-Datei und Anweisungen wählen","Указать файл и запросы","샌드박스 파일과 구문 지정"],
  "文件": ["檔案","ཡིག་ཆ","File","ファイル","Fichier","Archivo","Datei","Файл","파일"],
  "执行查询": ["執行查詢","འཚོལ","Run query","クエリ実行","Exécuter","Ejecutar consulta","Abfrage starten","Выполнить запрос","조회 실행"],
  "按配置打开数据库": ["依設定開啟資料庫","སྒྲིག་ལྟར་གཞི་མཛོད་ཕྱེ","Open the configured database","設定済み DB を開く","Ouvrir la base configurée","Abrir la base configurada","Konfigurierte Datenbank öffnen","Открыть настроенную БД","설정에 따라 DB 열기"],
  "已连接": ["已連線","མཐུད་ཟིན","Connected","接続済み","Connecté","Conectado","Verbunden","Подключено","연결됨"],
  "读取结果": ["讀取結果","འབྲས་བུ་ཀློག","Read result","結果を読む","Lire le résultat","Leer resultado","Ergebnis lesen","Прочитать результат","결과 읽기"],
  "执行注册的无参查询": ["執行已註冊的無參數查詢","ཞུགས་གྲངས་མེད་པའི་འཚོལ་བཤེར","Run the registered query without parameters","登録済みの引数なしクエリを実行","Exécuter la requête enregistrée sans paramètres","Ejecutar la consulta registrada sin parámetros","Registrierte Abfrage ohne Parameter starten","Запустить запрос без параметров","등록된 쿼리를 인수 없이 실행"],
  "关闭连接": ["關閉連接","སྦྲེལ་བ་གཅོད།","Disconnect","切断","Déconnecter","Desconectar","Trennen","Отключить","연결 해제"],
  "获得查询结果": ["取得查詢結果","འཚོལ་འབྲས་ཐོབ","Query result received","検索結果を取得","Résultat reçu","Resultado obtenido","Ergebnis erhalten","Результат получен","조회 결과 수신"],
  "查询结果": ["查詢結果","འཚོལ་འབྲས","Query result","検索結果","Résultat","Resultado","Ergebnis","Результат","조회 결과"],
  "返回起点": ["返回起點","འགོ་ལ་ལོག","Back to start","最初に戻る","Au début","Volver al inicio","Zum Anfang","В начало","처음으로"],
  "释放连接资源": ["釋放連線資源","སྦྲེལ་མཐུད་ཐོན་ཁུངས་གློད","Release connection resources","接続リソースを解放","Libérer les ressources de connexion","Liberar recursos de conexión","Verbindungsressourcen freigeben","Освободить ресурсы","연결 리소스 해제"],
  "已关闭": ["已關閉","བརྒྱབ་ཟིན","Closed","終了済み","Fermé","Cerrado","Geschlossen","Закрыто","닫힘"],
  "本地通知": ["本機通知","རང་སའི་བརྡ་ཐོ།","Local notifications","ローカル通知","Notifications locales","Avisos locales","Lokale Mitteilungen","Локальное уведомление","로컬 알림"],
  "本地数据库": ["本地數據庫","རང་སའི་གཞི་མཛོད།","Local database","ローカルデータベース","Base locale","Base de datos local","Lokale Datenbank","Локальная база данных","로컬 데이터베이스"],
  "图形验证码": ["圖形驗證碼","པར་རྟགས་ར་སྤྲོད་ཨང་།","Visual CAPTCHA","画像認証","CAPTCHA visuel","CAPTCHA visual","Bild-CAPTCHA","Графическая капча","이미지 인증 코드"],
  "语言切换": ["切換語言","སྐད་ཡིག་བརྗེ་བ།","Language","言語の切り替え","Changer de langue","Cambiar idioma","Sprache wechseln","Сменить язык","언어 변경"],
  "你好": ["你好","བདེ་མོ།","hello","こんにちは","Bonjour","Hola","Hallo","Привет.","안녕하세요"],
  "简体中文": ["簡體中文","རྒྱ་ཡིག་གསར་པ།","Simplified Chinese","簡体字中国語","Chinois simplifié","Chino simplificado","Chinesisch (vereinfacht)","Упрощённый китайский","중국어 간체"],
  "目录": ["目錄","དཀར་ཆག","Catalog","カタログ","Catalogue","Catálogo","Katalog","Каталог","목록"],
  "验证": ["驗證","ར་སྤྲོད།","Verify","検証","Vérifier","Autenticación","Authentifizierung","Проверить","검증"],
  "侧滑抽屉": ["側滑抽屜","ཟུར་འདྲེད་འཐེན་སྒྲོམ།","Side drawer","サイドドロワー","Tiroir latéral","Cajón lateral","Seitliches Menü","Боковая панель","사이드 드로어"],
  "显示提示": ["顯示提示","དྲན་སྐུལ་སྟོན།","Show message","メッセージを表示","Afficher le message","Mostrar aviso","Hinweis anzeigen","Показать сообщение","메시지 표시"],
  "正文": ["正文","གཞུང་ཡིག","Body text","本文","Corps du texte","Cuerpo del texto","Textinhalt","Основной текст","본문"],
  "移除": ["移除","བཏོན་","Remove","削除","Retirer","Quitar","Entfernen","Удалить","제거"],
  "连接中": ["連線中","སྦྲེལ་བཞིན་པ།","Connecting","接続中","Connexion…","Conectando…","Verbindung wird hergestellt","Подключение","연결 중"],
  "的": ["的","ཀྱི་","of","の","de","de","von","из","의"],
  "查询": ["查詢","འཚོལ་ཞིབ།","Query","検索","Rechercher","Consultar","Abfragen","Запрос","조회"],
  "是": ["是","ཡིན།","Yes","はい","Oui","Sí","Ja","Да","예"],
  "立即执行": ["立即執行","ད་ལྟ་ལག་བསྟར།","Run now","今すぐ実行","Exécuter maintenant","Ejecutar ahora","Jetzt ausführen","Выполнить сейчас","즉시 실행"],
  "跳过": ["跳過","མཆོང་།","Skip","スキップ","Passer","Omitir","Überspringen","Пропустить","건너뛰기"],
  "首页": ["首頁","གཙོ་ངོས།","Home","ホーム","Accueil","Inicio","Startseite","Главная","홈"],
  "下拉": ["下拉","མར་འཐེན།","drop down","下へ引く","Tirer vers le bas","Tira hacia abajo","Nach unten ziehen","Потяните вниз","아래로 당기기"],
  "其他": ["其他","གཞན།","Other","その他","Autres","Otros","Sonstiges","Другое","기타"],
  "演示": ["範例","དཔེ་སྟོན།","Demos","デモ","Démos","Ejemplos","Demos","Примеры","데모"],
  "当前": ["當前","ད་ལྟའི་","Current","現在","Actuel","Actual","Aktuell","Текущий","현재"],
  "兼容": ["兼容","མཐུན་སྒྲིག","Compatible","互換","Compatible","Compatible","Kompatibel","Совместимый","호환"],
  "轮播图": ["輪播圖","ཀ་རུསིལ་","Carousel","カルーセル","Carrousel","Carrusel","Karussell","Карусель","캐러셀"],
  "消息": ["消息","བརྡ་འཕྲིན་","Messages","メッセージ","Messages","Mensajes","Nachrichten","Сообщения","메시지"],
  "起点": ["起點","འགོ་ཚུགས།","Start","開始","Début","Inicio","Start","Начало","시작"],
  "发送": ["發送","གཏོང་བ།","Send","送信","Envoyer","Enviar","Senden","Отправить","전송"],
  "开始倒计时": ["開始倒計時","ཕྱིར་རྩིས་དུས་ཚོད་འགོ་འཛུགས།","Start Countdown","カウントダウンを開始","Lancer le compte à rebours","Iniciar cuenta atrás","Countdown starten","Начать обратный отсчёт","카운트다운 시작"],
  "选择照片": ["選擇相片","པར་འདེམས།","Choose photo","写真を選択","Choisir une photo","Elegir foto","Foto auswählen","Выбрать фото","사진 선택"],
  "仪表盘": ["儀錶盤","ཚད་སྟོན་སྡེ།","dashboard","ダッシュボード","Tableau de bord","Panel de control","Dashboard","Панель показателей","대시보드"],
  "服务": ["服務","ཞབས་ཞུ།","Service","サービス","Service","Servicio","Dienst","Сервис","서비스"],
  "开始录音": ["開始錄音","སྒྲ་ལེན་འགོ་འཛུགས།","Start recording","録音開始","Démarrer l’enregistrement","Iniciar grabación","Aufnahme starten","Начать запись","녹음 시작"],
  "加载中": ["載入中","འཇུག་བཞིན་པ།","Loading","読み込み中","Chargement","Cargando","Wird geladen","Загрузка","불러오는 중"],
  "无": ["無","མེད།","None","なし","Aucun","Ninguno","Keine","Нет","없음"],
  "设置": ["設定","སྒྲིག་འགོད།","Settings","設定","Réglages","Ajustes","Einstellungen","Настройки","설정"],
  "上海": ["上海","ཧྲང་ཧའེ།","Shanghai","上海","Shanghai","Shanghái","Shanghai","Шанхай","상하이"],
  "自定义": ["自定義","རང་མོས་སྒྲིག་འགོད།","Customize","カスタム","Personnaliser","Personalizado","Anpassen","Настройка","사용자 지정"],
  "九宫格": ["九宮格","དྲ་མིག་དགུ་ཅན།","Media grid","メディアの9分割グリッド","Grille de médias","Cuadrícula multimedia","Medienraster","Сетка медиафайлов","미디어 그리드"],
  "功能": ["功能","ནུས་པ།","Function","機能","Fonction","Función","Funktion","Функция","기능"],
  "功能实验室": ["功能實驗室","ནུས་པའི་ཚོད་ལྟ་ཁང་།","Feature Lab","機能ラボ","Laboratoire de fonctionnalités","Laboratorio de funciones","Funktionslabor","Лаборатория функций","기능 실험실"],
  "事件": ["事件","བྱུང་དོན།","Event","イベント","Événement","Evento","Ereignis","Событие","이벤트"],
  "视频": ["影片","བརྙན་ཐུང་།","Video","動画","Vidéo","Vídeo","Video","Видео","동영상"],
  "操作": ["操作","བྱ་བ།","Actions","操作","Actions","Acciones","Aktionen","Действия","동작"],
  "按钮": ["按鈕","མཐེབ་གཞོང་།","button","ボタン","bouton","botón","Schaltfläche","кнопка","버튼"],
  "提示": ["提示","བརྡ་སྟོན།","Tips","お知らせ","Information","Aviso","Hinweis","Подсказка","알림"],
  "日期": ["日期","ཚེས་གྲངས།","Date","日付","Date","Fecha","Datum","Дата","날짜"],
  "滚动": ["捲動","འགྲིལ།","Scroll","スクロール","Défiler","Desplazar","Scrollen","Прокрутка","스크롤"],
  "查找 Swift UIKit 的控件、媒体与基础能力，查看依赖、接入示例和验证记录。": ["查找 Swift UIKit 的控件、媒體與基礎能力，查看依賴、接入示例和驗證記錄。","Swift UIKit ཡི་ཆས་དང་སྨྱན་གཟུགས་འཚོལ། བརྟེན་ས་དང་སྦྲེལ་དཔེ། ཚོད་ལྟའི་ཟིན་ཐོ་ལྟ།","Explore Swift UIKit controls, media and core utilities. Check dependencies, integration examples and test results.","Swift UIKit のコントロール、メディア、基本機能を検索し、依存関係や導入例、検証結果を確認できます。","Explorez les contrôles, les médias et les outils de Swift UIKit. Consultez les dépendances, les exemples et les résultats des tests.","Explora los controles, medios y utilidades de Swift UIKit. Consulta las dependencias, los ejemplos y las pruebas.","Hier finden Sie Swift UIKit-Steuerelemente, Medien und Basisfunktionen mit Abhängigkeiten, Beispielen und Testergebnissen.","Найдите элементы управления, медиа и основные утилиты Swift UIKit. Изучите зависимости, примеры и результаты тестов.","Swift UIKit의 컨트롤, 미디어, 기본 기능을 찾아 의존성, 통합 예제, 테스트 결과를 확인하세요."],
  "{0} 个自建组件 · {1} 个手工接入组件": ["{0} 個自建組件 · {1} 個手工接入組件","རང་བཟོས་ {0} · ལག་སྦྲེལ་ {1}","{0} in-house · {1} manual integrations","自社開発 {0} 件 · 手動導入 {1} 件","{0} internes · {1} intégrations manuelles","{0} propios · {1} manuales","{0} eigene · {1} manuelle Integrationen","Собственные · {0}, ручные · {1}","자체 {0}개 · 수동 연결 {1}개"],
  "网页模拟 · 不运行原生代码或访问设备": ["網頁模擬 · 不運行原生代碼或訪問設備","དྲ་ངོས་ལད་ཟློས། སྒྲིག་ཆས་ལ་མི་སྦྲེལ།","Web simulation · No native code or device access","ウェブデモ · ネイティブコードの実行や端末へのアクセスなし","Simulation web · Aucun code natif ni accès à l’appareil","Simulación web · Sin código nativo ni acceso al dispositivo","Webdemo · Kein nativer Code oder Gerätezugriff","Веб-демо без запуска нативного кода и доступа к устройству","웹 데모 · 네이티브 코드 실행 및 기기 접근 없음"],
  "在新窗口查看 {0} · {1}": ["在新窗口查看 {0} · {1}","སྒེའུ་ཁུང་གསར་པར་ {0} · {1} ལྟ།","Open {0} · {1} in a new window","{0} · {1} を新規ウィンドウで開く","Ouvrir {0} · {1} dans une nouvelle fenêtre","Abrir {0} · {1} en otra ventana","{0} · {1} in neuem Fenster öffnen","Открыть {0} · {1} в новом окне","새 창에서 {0} · {1} 열기"],
  "离线 Markdown 阅读": ["離線 Markdown 閱讀","དྲ་མེད་ Markdown ཀློག","Offline Markdown reader","オフライン Markdown リーダー","Lecture Markdown hors ligne","Lector de Markdown sin conexión","Offline-Markdown-Reader","Чтение Markdown без сети","오프라인 Markdown 리더"],
  "Metal 采样与深度配置": ["Metal 採樣與深度配置","Metal དཔེ་ལེན་དང་གཏིང་ཚད།","Metal sampling and depth","Metal サンプリングと深度設定","Échantillonnage et profondeur Metal","Muestreo y profundidad en Metal","Metal-Sampling und Tiefe","Семплирование и глубина Metal","Metal 샘플링 및 깊이"],
  "WebSocket 长连接": ["WebSocket 長連接","WebSocket སྦྲེལ་མཐུད་རིང་པོ།","Persistent WebSocket","WebSocket 常時接続","WebSocket persistant","WebSocket persistente","Dauerhafte WebSocket-Verbindung","Постоянное WebSocket-соединение","WebSocket 지속 연결"],
  "外援 · GitHub": ["外援 · GitHub","ཕྱི་ནང་ · GitHub","External · GitHub","外部 · GitHub","Externe · GitHub","Externo · GitHub","Extern · GitHub","Сторонние · GitHub","외부 · GitHub"],
  "{0} 个手工接入组件": ["{0} 個手工接入組件","ལག་སྦྲེལ་ {0}","{0} manual integrations","手動導入 {0} 件","{0} intégrations manuelles","{0} integraciones manuales","{0} manuelle Integrationen","Ручная установка · {0}","수동 연결 {0}개"],
  "{0}　/　手工接入": ["{0}　/　手工接入","{0} / ལག་སྦྲེལ།","{0} / Manual setup","{0} / 手動導入","{0} / Intégration manuelle","{0} / Integración manual","{0} / Manuelle Einbindung","{0} / Ручная установка","{0} / 수동 연결"],
  "体验调用 · {0}": ["體驗調用 · {0}","ཚོད་ལྟ། · {0}","Try it · {0}","試す · {0}","Essayer · {0}","Probar · {0}","Testen · {0}","Запуск · {0}","실행 · {0}"],
  "UIKit 控件扩展": ["UIKit 控件擴展","UIKit ཚོད་འཛིན་ཆས་རྒྱ་བསྐྱེད།","UIKit extensions","UIKit コントロール拡張","Extensions UIKit","Extensiones de UIKit","UIKit-Erweiterungen","Расширения UIKit","UIKit 컨트롤 확장"],
  "系统来电与 VoIP": ["系統來電與 VoIP","མ་ལག་ཁ་པར་དང་ VoIP","System calls and VoIP","着信と VoIP","Appels et VoIP","Llamadas y VoIP","Systemanrufe und VoIP","Входящие вызовы и VoIP","시스템 수신 전화 및 VoIP"],
  "图片加载与视频缩略图": ["圖片加載與視頻縮略圖","པར་འཇུག་དང་བརྙན་ཐུང་པར།","Image loading and video thumbnails","画像読み込みと動画サムネイル","Images et vignettes vidéo","Imágenes y miniaturas de vídeo","Bilder und Videovorschau","Изображения и миниатюры видео","이미지 로드 및 동영상 썸네일"],
  "类型化闭包与对象工厂": ["類型化閉包與對象工廠","རིགས་ཅན་གྱི་ཁ་རྒྱག་དང་ཡུལ་བཟོ།","Typed closures and object factories","型付きクロージャとファクトリー","Fermetures typées et fabriques","Clausuras tipadas y fábricas","Typisierte Closures und Fabriken","Типизированные замыкания и фабрики","타입 클로저 및 객체 팩토리"],
  "Swift 节点布局": ["Swift 節點佈局","Swift ཚིགས་ཀྱི་བཀོད་པ།","Swift node layout","Swift ノード配置","Disposition des nœuds Swift","Diseño de nodos Swift","Swift-Knotenlayout","Разметка узлов Swift","Swift 노드 레이아웃"],
  "系统 API 封装": ["系統 API 封裝","མ་ལག་ API ཐུམ་སྒྲིལ།","System APIs","システム API","API système","API de sistema","System-APIs","Системные API","시스템 API"],
  "组件 README": ["組件 README","ལྷུ་ལག་ README","Component README","コンポーネント README","README du composant","README del componente","Komponenten-README","README компонента","구성 요소 README"],
  "点按模型或拖动切换": ["點按模型或拖動切換","དཔེ་དབྱིབས་མནན་ནམ་འདྲུད།","Tap or drag the model","タップまたはドラッグ","Touchez ou faites glisser le modèle","Toca o arrastra el modelo","Modell antippen oder ziehen","Нажмите или перетащите модель","모델을 누르거나 드래그"],
  "最低 iOS 版本": ["最低 iOS 版本","ཉུང་མཐའི་ iOS","Minimum iOS","最小 iOS バージョン","iOS minimum","iOS mínimo","iOS ab","Минимум iOS","최소 iOS"],
  "第三方控件与仪表盘": ["第三方控件與儀錶盤","ཕྱིའི་ཚོད་འཛིན་ཆས་དང་འཇལ་ཆས།","Third-party controls and gauges","外部 UI とメーター","Contrôles tiers et jauges","Controles externos e indicadores","Externe Steuerelemente und Anzeigen","Внешние элементы и индикаторы","외부 컨트롤과 게이지"],
  "滑动确认与图案输入": ["滑動確認與圖案輸入","བཤུད་ནས་གཏན་འཁེལ་དང་རི་མོ་འཇུག","Slide confirmation and pattern input","スライド確認とパターン入力","Validation par glissement et motifs","Confirmación por deslizamiento y patrones","Wischbestätigung und Mustereingabe","Подтверждение сдвигом и ввод узора","밀어서 확인 및 패턴 입력"],
  "网络请求与文件传输": ["網絡請求與文件傳輸","དྲ་བའི་རེ་ཞུ་དང་ཡིག་ཆ་སྐྱེལ།","Network requests and file transfers","通信とファイル転送","Requêtes réseau et transferts","Solicitudes de red y transferencias","Netzwerkanfragen und Dateitransfer","Сетевые запросы и передача файлов","네트워크 요청 및 파일 전송"],
  "启动分类与应用工具": ["啓動分類與應用工具","འགོ་འཛུགས་དང་ཉེར་སྤྱོད་ལག་ཆ།","Startup and app utilities","起動とアプリ用ツール","Démarrage et outils d’application","Inicio y utilidades","Start und App-Werkzeuge","Запуск и утилиты","시작 및 앱 도구"],
  "容错解码与基础工具": ["容錯解碼與基礎工具","ནོར་སེལ་གསང་འགྲོལ་དང་ལག་ཆ།","Fault-tolerant decoding and utilities","耐障害デコードとツール","Décodage tolérant aux erreurs","Decodificación tolerante a errores","Fehlertolerante Dekodierung","Устойчивое декодирование","오류 허용 디코딩 및 도구"],
  "小数精度与类型转换": ["小數精度與類型轉換","བཅུ་ཆའི་ཞིབ་ཚད་དང་རིགས་བརྗེ།","Decimal precision and conversions","小数精度と型変換","Précision et conversions","Precisión decimal y conversiones","Dezimalgenauigkeit und Konvertierung","Точность и преобразование типов","소수 정밀도 및 형 변환"],
  "系统权限与应用服务": ["系統權限與應用服務","མ་ལག་ཆོག་མཆན་དང་ཉེར་སྤྱོད་ཞབས་ཞུ།","System permissions and app services","権限とアプリサービス","Autorisations et services","Permisos y servicios","Berechtigungen und App-Dienste","Разрешения и службы приложений","권한 및 앱 서비스"],
  "视图推入与侧滑抽屉": ["視圖推入與側滑抽屜","ལྟ་ངོས་འཇུག་དང་གློ་སྒམ།","View transitions and drawers","画面遷移とドロワー","Transitions et volets","Transiciones y paneles","Übergänge und Schubladen","Переходы и боковые панели","화면 전환 및 서랍"],
  "语音播放与进度同步": ["語音播放與進度同步","སྒྲ་གཏོང་དང་འཕེལ་ཚད་མཉམ་སྒྲིག","Voice playback and progress","音声再生と進捗同期","Lecture et suivi audio","Reproducción y progreso de audio","Sprachwiedergabe und Fortschritt","Воспроизведение и прогресс","음성 재생 및 진행률"],
  "Timer 衍生": ["Timer 衍生","དུས་འཇལ་ཡོ་བྱད།","Timer utilities","タイマー関連","Minuteurs","Temporizadores","Timer","Таймеры","타이머"],
  "{0} 使用说明": ["{0} 使用說明","{0} སྤྱོད་སྟངས།","Using {0}","{0} の使い方","Utilisation de {0}","Uso de {0}","{0} verwenden","Как использовать {0}","{0} 사용법"],
  "查看验证记录 ↗": ["查看驗證記錄 ↗","ཞིབ་བཤེར་ཟིན་ཐོ་ལྟ། ↗","Test report ↗","検証記録 ↗","Rapport de test ↗","Ver pruebas ↗","Prüfbericht ↗","Отчёт ↗","검증 기록 ↗"],
  "使用按钮切换示例": ["使用按鈕切換示例","མཐེབ་ཀྱིས་དཔེ་བརྗེ།","Use the buttons to switch examples","ボタンで例を切り替え","Utilisez les boutons pour changer d’exemple","Usa los botones para cambiar de ejemplo","Beispiele mit Tasten wechseln","Меняйте примеры кнопками","버튼으로 예제 변경"],
  "构建环境图标绶带": ["構建環境圖標綬帶","བཟོ་སྐྲུན་ཁོར་ཡུག་མཚོན་རྟགས།","Build environment ribbon","ビルド環境リボン","Bandeau d’environnement","Cinta de entorno","Build-Umgebungsband","Лента среды сборки","빌드 환경 리본"],
  "PDF 阅读视图": ["PDF 閱讀視圖","PDF ཀློག་ཆས།","PDF viewer","PDF ビューア","Lecteur PDF","Visor de PDF","PDF-Anzeige","Просмотр PDF","PDF 뷰어"],
  "媒体来源选择面板": ["媒體來源選擇面板","སྨྱན་གཟུགས་ཁུངས་འདེམས།","Media source picker","メディア選択パネル","Sélection de source média","Selector de origen multimedia","Medienquelle wählen","Выбор источника медиа","미디어 출처 선택기"],
  "界面语义色与字体": ["界面語義色與字體","མཐུད་ངོས་ཁ་དོག་དང་ཡིག་གཟུགས།","Semantic colors and fonts","セマンティックカラーとフォント","Couleurs et polices sémantiques","Colores y fuentes semánticos","Semantische Farben und Schriften","Семантические цвета и шрифты","의미 기반 색상 및 글꼴"],
  "数组与标准库扩展": ["數組與標準庫擴展","གྲངས་ཚོགས་དང་ཚད་ལྡན་མཛོད་རྒྱ་བསྐྱེད།","Array and standard library extensions","配列と標準ライブラリの拡張","Extensions de tableaux et de bibliothèque","Extensiones de matrices y biblioteca estándar","Array- und Bibliothekserweiterungen","Расширения массивов и библиотеки","배열 및 표준 라이브러리 확장"],
  "计时器注册与去重": ["計時器注冊與去重","དུས་འཇལ་ཐོ་འགོད་དང་བསྐྱར་ཟློས་སེལ།","Timer registry and deduplication","タイマー登録と重複排除","Registre et dédoublonnage des minuteurs","Registro y deduplicación de temporizadores","Timer-Registrierung ohne Duplikate","Регистрация таймеров без дублей","타이머 등록 및 중복 제거"],
  "{0} 组件库": ["{0} 組件庫","{0} ལྷུ་ལག་མཛོད།","{0} components","{0} コンポーネント","Composants {0}","Componentes de {0}","{0} Komponenten","Компоненты {0}","{0} 구성 요소"],
  "自建 · 官网": ["自建 · 官網","རང་བཟོས་ · དྲ་ཚིགས།","In-house · Site","自社 · サイト","Interne · Site","Propio · Web","Eigen · Website","Свои · Сайт","자체 · 사이트"],
  "异步媒体九宫格": ["異步媒體九宮格","དུས་མི་མཉམ་པའི་སྨྱན་དྲ།","Async media grid","非同期メディアグリッド","Grille média asynchrone","Cuadrícula multimedia asíncrona","Asynchrones Medienraster","Асинхронная сетка медиа","비동기 미디어 그리드"],
  "系统照片选择器": ["系統照片選擇器","མ་ལག་པར་འདེམས།","System photo picker","システム写真ピッカー","Sélecteur de photos système","Selector de fotos del sistema","Systemfotoauswahl","Системный выбор фото","시스템 사진 선택기"],
  "图层与动画配置": ["圖層與動畫配置","རིས་རིམ་དང་འགུལ་རིས།","Layer and animation settings","レイヤーとアニメーション設定","Calques et animations","Capas y animaciones","Ebenen und Animationen","Слои и анимации","레이어 및 애니메이션 설정"],
  "通讯录字母索引": ["通訊錄字母索引","འབྲེལ་ཐོའི་ཡིག་འབྲུའི་དཀར་ཆག","Alphabetical contact index","連絡先の五十音索引","Index alphabétique des contacts","Índice alfabético de contactos","Alphabetischer Kontaktindex","Алфавитный указатель контактов","연락처 알파벳 색인"],
  "应用内调试面板": ["應用內調試面板","ཉེར་སྤྱོད་ནང་གི་ཚོད་སྒྲིག","In-app debug panel","アプリ内デバッグパネル","Panneau de débogage intégré","Panel de depuración interno","Debug-Panel in der App","Панель отладки приложения","앱 내 디버그 패널"],
  "列表空态与重试": ["列表空態與重試","ཐོ་སྟོང་དང་སླར་ཚོད་ལྟ།","Empty lists and retries","空リストと再試行","Liste vide et nouvel essai","Lista vacía y reintento","Leere Listen und Wiederholen","Пустые списки и повторы","빈 목록과 재시도"],
  "按压与刷新动画": ["按壓與刷新動畫","མནན་པ་དང་གསར་བརྗེའི་འགུལ་རིས།","Press and refresh animations","押下と更新アニメーション","Animations de pression et d’actualisation","Animaciones de pulsación y actualización","Druck- und Aktualisierungsanimationen","Анимации нажатия и обновления","누르기 및 새로 고침 애니메이션"],
  "语义图标与字体": ["語義圖標與字體","དོན་རྟགས་དང་ཡིག་གཟུགས།","Semantic icons and fonts","セマンティックアイコンとフォント","Icônes et polices sémantiques","Iconos y fuentes semánticos","Semantische Symbole und Schriften","Семантические значки и шрифты","의미 기반 아이콘 및 글꼴"],
  "页面与控件基类": ["頁面與控件基類","ཤོག་ངོས་དང་ཚོད་འཛིན་གྱི་རྨང་རིགས།","Base classes for pages and controls","画面と UI の基底クラス","Classes de base des vues","Clases base de vistas","Basisklassen für Ansichten","Базовые классы экранов и элементов","화면 및 컨트롤 기본 클래스"],
  "运行时语言切换": ["運行時語言切換","འཁོར་སྐབས་སྐད་བརྗེ།","Runtime language switching","実行時の言語切り替え","Changement de langue à la volée","Cambio de idioma en ejecución","Sprachwechsel zur Laufzeit","Смена языка во время работы","실행 중 언어 전환"],
  "单元格长按菜单": ["單元格長按菜單","མནན་ཡུན་རིང་པོའི་འདེམས་ཐོ།","Cell context menus","セルの長押しメニュー","Menus contextuels des cellules","Menús de celda","Kontextmenüs für Zellen","Контекстные меню ячеек","셀 길게 누르기 메뉴"],
  "单元格侧滑操作": ["單元格側滑操作","གློ་བཤུད་བྱ་བ།","Cell swipe actions","セルのスワイプ操作","Actions par balayage","Acciones al deslizar","Wischaktionen","Действия смахиванием","셀 스와이프 동작"],
  "设计稿尺寸换算": ["設計稿尺寸換算","ཇུས་འགོད་ཚད་བརྗེ།","Design scaling","デザイン寸法の変換","Mise à l’échelle","Escalado de diseño","Designskalierung","Масштабирование макета","디자인 크기 조정"],
  "视图截图与监听": ["視圖截圖與監聽","བརྙན་ཡོལ་པར་ལེན་དང་ཉན་པ།","Screenshots and capture events","画面キャプチャと監視","Captures et événements","Capturas y eventos","Bildschirmaufnahmen und Ereignisse","Снимки и события захвата","화면 캡처 및 감지"],
  "评论与嵌套回复": ["評論與嵌套回復","དཔྱད་མཆན་དང་ལན་བརྩེགས།","Comments and nested replies","コメントと入れ子の返信","Commentaires et réponses imbriquées","Comentarios y respuestas anidadas","Kommentare und Antworten","Комментарии и вложенные ответы","댓글 및 대댓글"],
  "国家与电话区号": ["國家與電話區號","རྒྱལ་ཁབ་དང་ཁ་པར་ས་ཨང་།","Countries and dialing codes","国と電話番号の国別コード","Pays et indicatifs","Países y prefijos","Länder und Vorwahlen","Страны и телефонные коды","국가 및 전화 코드"],
  "网页打开与导航": ["網頁打開與導航","དྲ་ངོས་ཁ་འབྱེད་དང་ཁ་ཕྱོགས།","Web navigation","ウェブナビゲーション","Navigation web","Navegación web","Webnavigation","Веб-навигация","웹 탐색"],
  "搜索与历史记录": ["搜索與歷史記錄","འཚོལ་བ་དང་ལོ་རྒྱུས།","Search and history","検索と履歴","Recherche et historique","Búsqueda e historial","Suche und Verlauf","Поиск и история","검색 및 기록"],
  "可跳过的开屏页": ["可跳過的開屏頁","མཆོང་ཆོག་པའི་འགོ་ཤོག","Skippable splash screen","スキップ可能な起動画面","Écran de démarrage facultatif","Pantalla de inicio omisible","Überspringbarer Startbildschirm","Пропускаемая заставка","건너뛸 수 있는 시작 화면"],
  "延迟与重复任务": ["延遲與重復任務","བར་འགྱངས་དང་བསྐྱར་ཟློས་ལས།","Delayed and repeating tasks","遅延・繰り返しタスク","Tâches différées et répétées","Tareas diferidas y repetidas","Verzögerte und wiederholte Aufgaben","Отложенные и повторяющиеся задачи","지연 및 반복 작업"],
  "长标题滚动显示": ["長標題滾動顯示","ཁ་བྱང་རིང་པོ་འདྲིལ་སྟོན།","Scrolling titles","長いタイトルのスクロール","Titres défilants","Títulos desplazables","Laufende Titel","Прокрутка длинных заголовков","긴 제목 스크롤"],
  "可观察值与订阅": ["可觀察值與訂閱","ལྟ་རུང་རིན་ཐང་དང་མངག་ཉོ།","Observable values and subscriptions","監視可能な値と購読","Valeurs observables et abonnements","Valores observables y suscripciones","Beobachtbare Werte und Abonnements","Наблюдаемые значения и подписки","관찰 가능한 값과 구독"],
  "评分从高到低": ["評分從高到低","སྐར་གྲངས་མཐོ་ནས་དམའ།","Highest score","評価の高い順","Note décroissante","Mayor puntuación","Höchste Bewertung","По убыванию оценки","높은 평점순"],
  "最低 iOS": ["最低 iOS","ཉུང་མཐའི་ iOS","Minimum iOS","最小 iOS","iOS minimum","iOS mínimo","iOS ab","Минимум iOS","최소 iOS"],
  "宿主依赖声明": ["宿主依賴聲明","གཙོ་བོའི་བརྟེན་ས།","Host dependencies","ホストの依存関係","Dépendances de l’hôte","Dependencias del proyecto","Abhängigkeiten der App","Зависимости проекта","호스트 의존성"],
  "查看组件目录": ["查看組件目錄","ལྷུ་ལག་དཀར་ཆག་ལྟ།","View catalog","一覧を表示","Voir le catalogue","Ver catálogo","Zum Katalog","В каталог","목록 보기"],
  "开始接入　↗": ["開始接入　↗","སྦྲེལ་འགོ་འཛུགས། ↗","Get started ↗","導入する ↗","Commencer ↗","Empezar ↗","Loslegen ↗","Начать ↗","시작하기 ↗"],
  "查看架构　↓": ["查看架構　↓","སྒྲོམ་གཞི་ལྟ། ↓","View architecture ↓","構成を見る ↓","Voir l’architecture ↓","Ver arquitectura ↓","Architektur ansehen ↓","Архитектура ↓","아키텍처 보기 ↓"],
  "{0} 版本": ["{0} 版本","{0} པར་གཞི།","{0} version","{0} バージョン","Version {0}","Versión de {0}","{0}-Version","Версия {0}","{0} 버전"],
  "异步图文渲染": ["異步圖文渲染","པར་ཡིག་དུས་མི་མཉམ་པར་མངོན།","Async text and image rendering","画像とテキストの非同期描画","Rendu asynchrone de texte et d’images","Renderizado asíncrono de texto e imágenes","Asynchrone Text- und Bilddarstellung","Асинхронная отрисовка текста и изображений","텍스트 및 이미지 비동기 렌더링"],
  "历史头像浏览": ["歷史頭像瀏覽","དེ་སྔའི་མགོ་པར་ལྟ།","Avatar history","プロフィール画像の履歴","Historique des avatars","Historial de avatares","Avatarverlauf","История аватаров","프로필 사진 기록"],
  "蓝牙外设通信": ["藍牙外設通信","Bluetooth ཕྱི་ཆས་འཕྲིན་གཏོང་།","Bluetooth peripherals","Bluetooth 周辺機器通信","Périphériques Bluetooth","Periféricos Bluetooth","Bluetooth-Peripherie","Устройства Bluetooth","블루투스 주변기기 통신"],
  "网页视图配置": ["網頁視圖配置","དྲ་ངོས་ལྟ་སྟངས་སྒྲིག","Web view configuration","ウェブビュー設定","Configuration de la vue web","Configuración de la vista web","Webansicht konfigurieren","Настройка веб-представления","웹 뷰 설정"],
  "验证码倒计时": ["驗證碼倒計時","ར་སྤྲོད་ཨང་གི་ལྡོག་རྩིས།","Verification code countdown","認証コードのカウントダウン","Décompte du code de vérification","Cuenta atrás del código de verificación","Countdown für Bestätigungscode","Отсчёт для кода подтверждения","인증 코드 카운트다운"],
  "本地数据加密": ["本地數據加密","རང་སའི་གཞི་གྲངས་གསང་སྒྲིལ།","Local data encryption","ローカルデータの暗号化","Chiffrement local","Cifrado local","Lokale Datenverschlüsselung","Шифрование локальных данных","로컬 데이터 암호화"],
  "场景窗口定位": ["場景窗口定位","འཆར་ངོས་སྒེའུ་ཁུང་འཚོལ།","Scene window lookup","シーンのウィンドウ検索","Fenêtres de scène","Buscar ventana de escena","Szenenfenster suchen","Поиск окна сцены","장면 창 찾기"],
  "图像旋转动画": ["圖像旋轉動畫","པར་བསྐོར་འགུལ་རིས།","Image rotation","画像の回転","Rotation d’image","Rotación de imagen","Bildrotation","Вращение изображения","이미지 회전"],
  "公告滚动视图": ["公告滾動視圖","བརྡ་ཁྱབ་འགུལ་སྟོན།","Scrolling notices","スクロール告知","Annonces défilantes","Avisos desplazables","Laufende Hinweise","Бегущие объявления","공지 스크롤"],
  "自定义导航栏": ["自定義導航欄","རང་སྒྲིག་ཁ་ཕྱོགས་སྡེ།","Custom navigation bar","カスタムナビゲーションバー","Barre de navigation personnalisée","Barra de navegación personalizada","Eigene Navigationsleiste","Панель навигации","사용자 지정 탐색 모음"],
  "可拖动进度条": ["可拖動進度條","འདྲུད་རུང་བའི་འཕེལ་ཚད།","Draggable progress bar","ドラッグ可能な進捗バー","Barre de progression interactive","Barra de progreso interactiva","Ziehbarer Fortschrittsbalken","Ползунок прогресса","드래그 진행 막대"],
  "离线文字识别": ["離線文字識別","དྲ་མེད་ཡིག་འབྲུ་ངོས་འཛིན།","Offline text recognition","オフライン文字認識","Reconnaissance de texte hors ligne","Reconocimiento sin conexión","Offline-Texterkennung","Распознавание текста без сети","오프라인 문자 인식"],
  "页面释放观察": ["頁面釋放觀察","ཤོག་ངོས་གློད་པར་ལྟ།","Page deallocation tracking","画面解放の監視","Suivi de libération des vues","Seguimiento de liberación de vistas","Freigabe von Ansichten prüfen","Отслеживание освобождения экранов","화면 해제 추적"],
  "设备环境报告": ["設備環境報告","སྒྲིག་ཆས་ཁོར་ཡུག་སྙན་ཞུ།","Device environment report","端末環境レポート","Rapport sur l’appareil","Informe del dispositivo","Geräteumgebungsbericht","Отчёт о среде устройства","기기 환경 보고서"],
  "链式控件配置": ["鏈式控件配置","རིམ་སྦྲེལ་ཚོད་འཛིན་སྒྲིག","Chained UI configuration","UI のチェーン設定","Configuration UI en chaîne","Configuración de UI encadenada","Verkettete UI-Konfiguration","Цепочка настроек интерфейса","체인 방식 UI 설정"],
  "双向滚动表格": ["雙向滾動表格","ཕྱོགས་གཉིས་འདྲིལ་རེའུ་མིག","Two-axis scrolling table","縦横スクロール表","Tableau à défilement bidirectionnel","Tabla con desplazamiento en dos ejes","In zwei Achsen scrollbare Tabelle","Таблица с прокруткой по двум осям","양방향 스크롤 표"],
  "分栏联动菜单": ["分欄聯動菜單","ཀ་ཐིག་སྦྲེལ་འདེམས་ཐོ།","Linked columns","連動カラムメニュー","Colonnes liées","Columnas vinculadas","Gekoppelte Spalten","Связанные столбцы","연동 메뉴"],
  "整数步进控件": ["整數步進控件","ཧྲིལ་གྲངས་གོམ་བགྲོད།","Integer stepper","整数ステッパー","Incrémenteur entier","Selector de enteros","Ganzzahlschrittregler","Целочисленный счётчик","정수 스테퍼"],
  "本地补丁管理": ["本地補丁管理","རང་སའི་ལྷན་པ་དོ་དམ།","Local patch management","ローカルパッチ管理","Correctifs locaux","Gestión de parches locales","Lokale Patchverwaltung","Локальные исправления","로컬 패치 관리"],
  "滚动视图刷新": ["滾動視圖刷新","འདྲིལ་ངོས་གསར་བརྗེ།","Scroll view refresh","スクロールビュー更新","Actualisation au défilement","Actualizar vista desplazable","Scrollansicht aktualisieren","Обновление при прокрутке","스크롤 뷰 새로 고침"],
  "多内核计时器": ["多內核計時器","ནང་སྙིང་མང་པོའི་དུས་འཇལ།","Multi-engine timer","マルチエンジンタイマー","Minuteur multimoteur","Temporizador multimotor","Timer mit mehreren Engines","Таймер с несколькими движками","멀티 엔진 타이머"],
  "钱包卡片堆叠": ["錢包卡片堆疊","དངུལ་ཁུག་བྱང་བུ་བརྩེགས།","Wallet card stack","ウォレットのカードスタック","Pile de cartes","Pila de tarjetas","Kartenstapel","Стопка карт кошелька","지갑 카드 스택"],
  "异步界面渲染": ["異步界面渲染","དུས་མི་མཉམ་པའི་མཐུད་ངོས་སྟོན།","Async UI rendering","非同期 UI 描画","Rendu d’interface asynchrone","Renderizado asíncrono","Asynchrone UI-Darstellung","Асинхронная отрисовка интерфейса","비동기 UI 렌더링"],
  "列表与导航": ["列表與導航","ཐོ་གཞུང་དང་ཁ་ཕྱོགས།","Lists & navigation","リストとナビ","Listes et navigation","Listas y navegación","Listen & Navigation","Списки и навигация","목록 및 탐색"],
  "媒体与渲染": ["媒體與渲染","སྨྱན་གཟུགས་དང་མངོན་སྟོན།","Media & rendering","メディアと描画","Médias et rendu","Medios y renderizado","Medien & Rendering","Медиа и отрисовка","미디어 및 렌더링"],
  "{0} 分": ["{0} 分","སྐར་མ་ {0}","{0} pts","{0} 点","{0} pts","{0} pts","{0} Pkt.","{0} балл.","{0}점"],
  "清单与来源": ["清單與來源","ཐོ་དང་ཁུངས།","Manifest & source","定義と提供元","Manifeste et source","Manifiesto y fuente","Manifest und Quelle","Манифест и исходники","명세 및 출처"],
  "接入就绪度": ["接入就緒度","སྦྲེལ་བའི་གྲ་སྒྲིག","Integration readiness","導入準備度","État de préparation","Preparación","Integrationsreife","Готовность к интеграции","통합 준비도"],
  "清单依赖数": ["清單依賴數","བརྟེན་སའི་གྲངས།","Dependencies","依存数","Dépendances","Dependencias","Abhängigkeiten","Зависимости","의존성 수"],
  "安装到宿主": ["安裝到宿主","གཙོ་བོར་སྒྲིག་འཇུག","Install in the host app","ホストに導入","Installer dans l’application","Instalar en la aplicación","In der App installieren","Установка в приложение","호스트에 설치"],
  "入口与授权": ["入口與授權","འཛུལ་ས་དང་ཆོག་མཆན།","Entry & license","入口とライセンス","Entrée et licence","Entrada y licencia","Einstieg und Lizenz","Вход и лицензия","진입점 및 라이선스"],
  "自动化验证": ["自動化驗證","རང་འགུལ་ཞིབ་བཤེར།","Automated tests","自動テスト","Tests automatisés","Pruebas automáticas","Automatische Tests","Автотесты","자동 테스트"],
  "滚轮选择器": ["滾輪選擇器","འཁོར་ལོས་འདེམས།","Wheel picker","ホイール選択","Sélecteur à molette","Selector de rueda","Auswahlrad","Барабан выбора","휠 선택기"],
  "红包雨动画": ["紅包雨動畫","ཤོག་དམར་ཆར་པའི་འགུལ་རིས།","Red envelope animation","お年玉アニメーション","Pluie d’enveloppes rouges","Lluvia de sobres rojos","Animation roter Umschläge","Анимация красных конвертов","홍바오 애니메이션"],
  "月历与周历": ["月曆與周歷","ཟླ་ཐོ་དང་གཟའ་ཐོ།","Month and week calendars","月・週カレンダー","Calendriers mensuel et hebdomadaire","Calendarios mensual y semanal","Monats- und Wochenkalender","Календарь на месяц и неделю","월간 및 주간 달력"],
  "富文本组合": ["富文本組合","རྣམ་ལྡན་ཡི་གེ་སྦྱོར།","Rich text composition","リッチテキスト合成","Composition de texte enrichi","Composición de texto enriquecido","Rich-Text-Erstellung","Форматированный текст","서식 텍스트 조합"],
  "收录组件": ["收錄組件","ལྷུ་ལག་ཚང་མ།","Components","収録数","Composants","Componentes","Komponenten","Компоненты","전체 구성 요소"],
  "本地自建": ["本地自建","རང་བཟོས།","In-house","自社開発","Internes","Propios","Eigenentwicklung","Свои","자체 개발"],
  "手工接入": ["手工接入","ལག་སྦྲེལ།","Manual setup","手動導入","Ajout manuel","Integración manual","Manuell","Вручную","수동 연결"],
  "界面控件": ["界面控件","མཐུད་ངོས།","UI controls","UI 部品","Contrôles","Controles","UI-Elemente","Интерфейс","화면 컨트롤"],
  "系统能力": ["系統能力","མ་ལག་ནུས་པ།","System services","システム機能","Services système","Servicios del sistema","Systemdienste","Система","시스템 기능"],
  "开发工具": ["開發工具","གསར་སྤེལ་ལག་ཆ།","Developer tools","開発ツール","Outils de développement","Herramientas de desarrollo","Entwicklertools","Инструменты","개발 도구"],
  "全部来源": ["全部來源","ཁུངས་ཚང་མ།","All sources","すべての提供元","Toutes les sources","Todas las fuentes","Alle Quellen","Все источники","모든 출처"],
  "筛选来源": ["篩選來源","ཁུངས་འདེམས།","Filter by source","提供元で絞り込み","Filtrer la source","Filtrar por fuente","Quelle filtern","По источнику","출처 필터"],
  "功能分类": ["功能分類","བྱེད་ནུས་རིགས།","Categories","機能分類","Catégories","Categorías","Kategorien","Категории","기능 분류"],
  "组件概览": ["組件概覽","ལྷུ་ལག་སྤྱི་བཤད།","Overview","概要","Aperçu","Resumen","Übersicht","Обзор","개요"],
  "本地版本": ["本地版本","རང་སའི་པར་གཞི།","Local version","ローカル版","Version locale","Versión local","Lokale Version","Локальная версия","로컬 버전"],
  "锁定版本": ["鎖定版本","གཏན་འཁེལ་པར་གཞི།","Locked version","固定バージョン","Version verrouillée","Versión fijada","Fixierte Version","Версия в lock-файле","고정 버전"],
  "切换示例": ["切換示例","དཔེ་བརྗེ།","Switch example","例を切り替え","Changer d’exemple","Cambiar ejemplo","Beispiel wechseln","Сменить пример","예제 전환"],
  "宿主清单": ["宿主清單","གཙོ་བོའི་ཐོ།","Host manifest","ホスト定義","Manifeste de l’hôte","Manifiesto principal","App-Manifest","Манифест проекта","호스트 명세"],
  "交互模拟": ["交互模擬","མཉམ་སྤྱོད་ལད་ཟློས།","Interactive demo","操作デモ","Démo interactive","Demo interactiva","Interaktive Demo","Демонстрация","대화형 데모"],
  "使用说明": ["使用說明","སྤྱོད་སྟངས།","Usage","使い方","Utilisation","Uso","Verwendung","Использование","사용법"],
  "本节主题": ["本節主題","ལེ་ཚན་གྱི་དོན་ཚན།","In this section","このセクション","Dans cette section","En esta sección","In diesem Abschnitt","В этом разделе","이 섹션"],
  "运行条件": ["運行條件","འཁོར་རྐྱེན།","Requirements","動作条件","Prérequis","Requisitos","Voraussetzungen","Требования","실행 조건"],
  "发布信息": ["發佈信息","དཔེ་འགྲེམས་ཆ་འཕྲིན།","Release details","リリース情報","Publication","Publicación","Veröffentlichung","Выпуск","릴리스 정보"],
  "应用联验": ["應用聯驗","ཉེར་སྤྱོད་མཉམ་བཤེར།","App integration tests","アプリ結合テスト","Tests d’intégration","Pruebas de integración","Integrationstests","Интеграционные тесты","앱 통합 테스트"],
  "宿主接入": ["宿主接入","གཙོ་བོར་སྦྲེལ།","Host integration","ホスト連携","Intégration","Integración","Einbindung","Интеграция","호스트 연결"],
  "清单依赖": ["清單依賴","ཐོའི་བརྟེན་ས།","Dependencies","依存関係","Dépendances","Dependencias","Abhängigkeiten","Зависимости","의존성"],
  "适应窗口": ["適應窗口","སྒེའུ་ཁུང་དང་མཐུན།","Fit to window","全体を表示","Ajuster","Ajustar","Einpassen","Вписать в окно","창에 맞춤"],
  "体验调用": ["體驗調用","ཚོད་ལྟ།","Try it","試す","Essayer","Probar","Testen","Запуск","실행"],
  "关闭体验": ["關閉體驗","ཚོད་ལྟ་ཁ་རྒྱག","Close demo","デモを閉じる","Fermer la démo","Cerrar demo","Demo schließen","Закрыть демо","데모 닫기"],
  "消息列表": ["消息列表","འཕྲིན་ཐོ།","Message list","メッセージ一覧","Liste des messages","Lista de mensajes","Nachrichtenliste","Список сообщений","메시지 목록"],
  "语音录制": ["語音錄制","སྒྲ་ཕབ།","Voice recording","音声録音","Enregistrement vocal","Grabación de voz","Sprachaufnahme","Запись голоса","음성 녹음"],
  "文字头像": ["文字頭像","ཡིག་རྟགས་མགོ་པར།","Text avatars","文字アバター","Avatars textuels","Avatares de texto","Textavatare","Текстовые аватары","텍스트 프로필"],
  "轻量提示": ["輕量提示","བརྡ་ཐུང་།","Toast messages","簡易通知","Messages brefs","Mensajes breves","Kurzmeldungen","Краткие уведомления","간단한 알림"],
  "选择分支": ["選擇分支","ཡན་ལག་འདེམས།","Choose a branch","ブランチを選択","Choisir une branche","Elegir una rama","Branch wählen","Выбрать ветку","브랜치 선택"],
  "架构图": ["架構圖","སྒྲོམ་གཞིའི་རི་མོ།","Architecture","構成図","Architecture","Arquitectura","Architektur","Архитектура","아키텍처"],
  "已选中": ["已選中","བདམས་ཟིན།","Selected","選択済み","Sélectionné","Seleccionado","Ausgewählt","Выбрано","선택됨"],
  "一致": ["一致","མཐུན།","Matches","一致","Identique","Coincide","Stimmt überein","Совпадает","일치"],
  "待核": ["待核","ཞིབ་བཤེར་བྱ་རྒྱུ།","Unverified","未確認","À vérifier","Sin verificar","Ungeprüft","Не проверено","미확인"],
  "章节": ["章節","ལེ་ཚན།","Sections","セクション","Sections","Secciones","Abschnitte","Разделы","섹션"],
  "用同一套弹层处理文字、日期与地区选择。": ["用同一套彈層處理文字、日期與地區選擇。",null,"Present string, date or region pickers in a shared sheet."],
  "将系统消息放进支持置顶和批量选择的列表。": ["將系統消息放進支持置頂和批量選擇的列表。",null,"Build a pinnable inbox with bulk selection."],
  "用稳定 ID 创建 JobsAdvancedMessageItem，设置标题、摘要和 byTap 回调。交给 JobsAdvancedMessageListViewController，刷新时沿用原 ID 以保留选择。": ["用穩定 ID 創建 JobsAdvancedMessageItem，設置標題、摘要和 byTap 回調。交給 JobsAdvancedMessageListViewController，刷新時沿用原 ID 以保留選擇。",null,"Create JobsAdvancedMessageItem values with stable IDs, titles and byTap callbacks. Pass them to JobsAdvancedMessageListViewController and reuse IDs when refreshing."],
  "复用登录、注册与找回密码的表单和转场。": ["復用登錄、注冊與找回密碼的表單和轉場。",null,"Reuse authentication forms and transitions."],
  "构建时给桌面图标加上可辨认的环境绶带。": ["構建時給桌面圖標加上可辨認的環境綬帶。",null,"Stamp environment ribbons on app icons at build time."],
  "编辑工程根目录 JobsAppIconRibbon.config 的 SOURCE_APPICONSET，核对各配置的 ASSETCATALOG_COMPILER_APPICON_NAME 与派生图标集同名。无须 Swift import。": ["編輯工程根目錄 JobsAppIconRibbon.config 的 SOURCE_APPICONSET，核對各配置的 ASSETCATALOG_COMPILER_APPICON_NAME 與派生圖標集同名。無須 Swift import。",null,"Set SOURCE_APPICONSET in JobsAppIconRibbon.config and match ASSETCATALOG_COMPILER_APPICON_NAME to each generated set. No Swift import is needed."],
  "让可编辑九宫格在后台准备媒体缩略图。": ["讓可編輯九宮格在後台準備媒體縮略圖。",null,"Prepare media grid thumbnails off the main thread."],
  "在原生 UIView 中异步准备文字和图片。": ["在原生 UIView 中異步準備文字和圖片。",null,"Prepare text and images asynchronously inside UIKit views."],
  "调用 JobsAsyncUIKitControls.renderView()，设置 byPlaceholderColor 和 byContent，再挂到容器并约束尺寸。已缩放的字体应关闭自动缩放。": ["調用 JobsAsyncUIKitControls.renderView()，設置 byPlaceholderColor 和 byContent，再掛到容器並約束尺寸。已縮放的字體應關閉自動縮放。",null,"Create JobsAsyncUIKitControls.renderView(), set byPlaceholderColor and byContent, and constrain the view. Disable automatic scaling when passing pre-scaled fonts."],
  "从按住说话到长录音，统一录制、保存和试听。": ["從按住說話到長錄音，統一錄制、保存和試聽。",null,"Record, store and preview short or long audio clips."],
  "用下拉展开的表头浏览头像历史。": ["用下拉展開的表頭瀏覽頭像歷史。",null,"Browse avatar history by pulling down the list header."],
  "创建 JobsAvatarHistoryHeader，调用 setContent(currentID:historyIDs:videoIDs:)。通过 configureAvatar 加载图像，在 onRequestDelete 成功后回填新列表。": ["創建 JobsAvatarHistoryHeader，調用 setContent(currentID:historyIDs:videoIDs:)。通過 configureAvatar 加載圖像，在 onRequestDelete 成功後回填新列表。",null,"Create JobsAvatarHistoryHeader, call setContent(currentID:historyIDs:videoIDs:) and load content in configureAvatar. Refresh after the host confirms onRequestDelete."],
  "为缺少照片的联系人生成文字头像。": ["為缺少照片的聯繫人生成文字頭像。",null,"Provide consistent initials for contacts without photos."],
  "给标签传入 JobsAvatarInitials.text(for:) 和 backgroundColor(for:) 的结果。姓名变化时同时更新文字与颜色，尺寸与圆角留给宿主。": ["給標籤傳入 JobsAvatarInitials.text(for:) 和 backgroundColor(for:) 的結果。姓名變化時同時更新文字與顏色，尺寸與圓角留給宿主。",null,"Use JobsAvatarInitials.text(for:) and backgroundColor(for:) on the label. Update both when the name changes and size the avatar in your view."],
  "用设备配置和命令模型组织 BLE 中心端通信。": ["用設備配置和命令模型組織 BLE 中心端通信。",null,"Drive BLE central communication through profiles and commands."],
  "给多个第三方界面库提供一致的调用入口。": ["給多個第三方界面庫提供一致的調用入口。",null,"Adapt third-party controls to shared Swift conventions."],
  "保留既有 PDFKit 视图的链式配置入口。": ["保留既有 PDFKit 視圖的鏈式配置入口。",null,"Keep fluent configuration available to existing PDFKit views."],
  "为系统照片选择器保留 Swift 配置扩展。": ["為系統照片選擇器保留 Swift 配置擴展。",null,"Retain configuration extensions for the system photo picker."],
  "把既有图层与动画扩展接到统一的 Swift DSL。": ["把既有圖層與動畫擴展接到統一的 Swift DSL。",null,"Connect existing layer and animation extensions to the shared DSL."],
  "集中提供 UIKit 控件工厂、事件与图片处理扩展。": ["集中提供 UIKit 控件工廠、事件與圖片處理擴展。",null,"Create UIKit controls, attach events and process images."],
  "保留 WKWebView 配置的兼容导入路径。": ["保留 WKWebView 配置的兼容導入路徑。",null,"Preserve the older import path for WKWebView configuration."],
  "给通讯录加上按字母和拼音跳转的侧边索引。": ["給通訊錄加上按字母和拼音跳轉的側邊索引。",null,"Navigate contacts by alphabet or pinyin."],
  "用 JobsContactIndexView.updateAvailable 同步分组，在选中回调中滚动列表，手动滚动时调用 showSelection。也可直接使用 JobsIndexedContactsViewController。": ["用 JobsContactIndexView.updateAvailable 同步分組，在選中回調中滾動列表，手動滾動時調用 showSelection。也可直接使用 JobsIndexedContactsViewController。",null,"Update JobsContactIndexView with updateAvailable. Scroll on selection and call showSelection while scrolling manually, or embed JobsIndexedContactsViewController."],
  "为发送验证码等操作绑定按钮计时状态。": ["為發送驗證碼等操作綁定按鈕計時狀態。",null,"Bind timed states to controls such as a resend button."],
  "为本地数据提供带版本标识的认证加密封装。": ["為本地數據提供帶版本標識的認證加密封裝。",null,"Wrap authenticated encryption in a versioned data format."],
  "将安全存储中取出的密钥交给 JobsAES，加密与解密均处理抛错路径。由宿主管理密钥生命周期，避免在源码或日志保留密钥。": ["將安全存儲中取出的密鑰交給 JobsAES，加密與解密均處理拋錯路徑。由宿主管理密鑰生命週期，避免在源碼或日誌保留密鑰。",null,"Pass keys from secure storage to JobsAES and handle errors in both directions. Keep key lifecycle in the host and keys out of source and logs."],
  "让开发包在应用内切换环境并执行调试动作。": ["讓開發包在應用內切換環境並執行調試動作。",null,"Switch environments and run utilities inside a debug build."],
  "为无内容或加载失败的列表提供重试视图。": ["為無內容或加載失敗的列表提供重試視圖。",null,"Show a retry view for an empty list or a failed load."],
  "把按压进度和下拉刷新动画做成可替换的视图。": ["把按壓進度和下拉刷新動畫做成可替換的視圖。",null,"Plug interchangeable animations into long presses and pull-to-refresh."],
  "提供滑动确认与网格手势两种输入界面。": ["提供滑動確認與網格手勢兩種輸入界面。",null,"Offer slide confirmation and pattern entry."],
  "按当前场景定位窗口、顶部页面与安全区。": ["按當前場景定位窗口、頂部頁面與安全區。",null,"Find the window, top controller and safe area in the active scene."],
  "优先从业务视图的 windowScene 获取 keyWindowCompat。场景尚未连接时延后展示，避免拿到另一窗口的方向或边距。": ["優先從業務視圖的 windowScene 獲取 keyWindowCompat。場景尚未連接時延後展示，避免拿到另一窗口的方向或邊距。",null,"Get keyWindowCompat from the presenting window scene. Defer presentation while disconnected to avoid borrowing orientation or insets from another scene."],
  "把字体图标与图片资源映射成语义化名称。": ["把字體圖標與圖片資源映射成語義化名稱。",null,"Address icon fonts and images by semantic name."],
  "让图片、图标或任意视图按指定方向旋转。": ["讓圖片、圖標或任意視圖按指定方向旋轉。",null,"Rotate an image, icon or arbitrary view."],
  "创建并持有 JobsImageRotator，传入 targetView，再调用 start。页面隐藏时 pause，恢复时 resume，结束时选择 stop(reset:) 的复位策略。": ["創建並持有 JobsImageRotator，傳入 targetView，再調用 start。頁面隱藏時 pause，恢復時 resume，結束時選擇 stop(reset:) 的復位策略。",null,"Retain a JobsImageRotator for the targetView and call start. Pause and resume with visibility, then choose the reset behavior in stop(reset:)."],
  "统一协调图片来源、缓存刷新与视频缩略图。": ["統一協調圖片來源、緩存刷新與視頻縮略圖。",null,"Coordinate image sources, cache refresh and video thumbnails."],
  "让页面和控件继承统一的导航与生命周期约定。": ["讓頁面和控件繼承統一的導航與生命週期約定。",null,"Share navigation and lifecycle conventions across pages and controls."],
  "业务页面继承 BaseVC，调用父类生命周期方法，跳转时传入标题。需要特定导航样式时检查页面出现阶段的默认处理。": ["業務頁面繼承 BaseVC，調用父類生命週期方法，跳轉時傳入標題。需要特定導航樣式時檢查頁面出現階段的默認處理。",null,"Subclass BaseVC, call superclass lifecycle methods and pass a title on navigation. Check appearance defaults when customizing the navigation bar."],
  "给表格与集合单元格添加系统长按菜单。": ["給表格與集合單元格添加系統長按菜單。",null,"Add native context menus to table and collection cells."],
  "为可复用单元格配置侧滑操作。": ["為可復用單元格配置側滑操作。",null,"Add swipe actions to reusable list cells."],
  "把提醒模型提交给本地通知中心。": ["把提醒模型提交給本地通知中心。",null,"Submit a reminder model to the local notification center."],
  "先由宿主申请授权。给 JobsLocalNotificationModel 设置唯一标识、标题和触发间隔，调用 JobsMakeLocalNotification().triggerLocalNotification，前台展示由代理决定。": ["先由宿主申請授權。給 JobsLocalNotificationModel 設置唯一標識、標題和觸發間隔，調用 JobsMakeLocalNotification().triggerLocalNotification，前台展示由代理決定。",null,"Request authorization in the host. Set an ID, title and interval on JobsLocalNotificationModel and call JobsMakeLocalNotification().triggerLocalNotification. Handle foreground display in the delegate."],
  "用可点击的下落动画实现红包雨。": ["用可點擊的下落動畫實現紅包雨。",null,"Animate a shower of tappable envelopes."],
  "将多条公告或卡片排成可滚动的展示区域。": ["將多條公告或卡片排成可滾動的展示區域。",null,"Scroll notices or cards through a shared viewport."],
  "编辑照片、动图与视频组成的三列九宫格。": ["編輯照片、動圖與視頻組成的三列九宮格。",null,"Edit photos, animated images and videos in three columns."],
  "在本地文件中离线写入并重开核对数据。": ["在本地文件中離線寫入並重開核對數據。","ས་གནས་ཡིག་ཆར་དྲ་མེད་གཞི་གྲངས་བྲིས་ཏེ་ཡང་བསྐྱར་ཁ་ཕྱེ་ནས་བརྟག","Persist offline writes and verify data after reopening.","ローカルファイルにオフラインで書き込み、開き直してデータを確認します。","Écrivez hors ligne dans un fichier local, puis rouvrez-le pour vérifier les données.","Escribe sin conexión en un archivo local y vuelve a abrirlo para verificar los datos.","Daten offline in eine lokale Datei schreiben und nach erneutem Öffnen prüfen.","Запишите данные в локальный файл без сети и откройте его снова для проверки.","로컬 파일에 오프라인으로 기록하고 다시 열어 확인합니다."],
  "在页面内布置带加载状态的自定义导航栏。": ["在頁面內佈置帶加載狀態的自定義導航欄。",null,"Lay out an in-page navigation bar with a loading state."],
  "将 JobsNavBar 放入安全区布局，先用 showLoadingTitle 设置初始标题，数据就绪后调用 jobsNavBarRefresh。页面跳转仍由导航控制器负责。": ["將 JobsNavBar 放入安全區佈局，先用 showLoadingTitle 設置初始標題，數據就緒後調用 jobsNavBarRefresh。頁面跳轉仍由導航控制器負責。",null,"Constrain JobsNavBar to the safe area, set showLoadingTitle and call jobsNavBarRefresh when data arrives. Keep routing with the navigation controller."],
  "组织请求、缓存、重试以及文件上传下载。": ["組織請求、緩存、重試以及文件上傳下載。",null,"Coordinate requests, caching, retries and file transfers."],
  "从底部选择拍摄或打开相册。": ["從底部選擇拍攝或打開相冊。",null,"Offer camera and library choices in a bottom sheet."],
  "显示可拖动、带数值气泡的进度条。": ["顯示可拖動、帶數值氣泡的進度條。",null,"Display draggable progress with a moving value bubble."],
  "创建 JobsProgressBar，选择方向与拖动策略。外部状态通过 byProgress(_:animated:) 更新，用户拖动时再同步业务数值。": ["創建 JobsProgressBar，選擇方向與拖動策略。外部狀態通過 byProgress(_:animated:) 更新，用戶拖動時再同步業務數值。",null,"Create JobsProgressBar, choose direction and drag behavior, and update with byProgress(_:animated:). Sync user scrubbing back to your model."],
  "通过本地桥接调用 Rust 文字识别核心。": ["通過本地橋接調用 Rust 文字識別核心。",null,"Run text recognition through a local Rust bridge."],
  "按设计稿与当前容器尺寸换算布局和字号。": ["按設計稿與當前容器尺寸換算佈局和字號。",null,"Scale layouts and typography from design dimensions to the current container."],
  "启动时用 JobsScale.setup 注册设计宽高，布局阶段传入实际容器。旋转或分屏变化后重新计算依赖尺寸的约束。": ["啓動時用 JobsScale.setup 注冊設計寬高，佈局階段傳入實際容器。旋轉或分屏變化後重新計算依賴尺寸的約束。",null,"Register design dimensions with JobsScale.setup. Supply the actual container and recalculate affected constraints after rotation or resizing."],
  "为指定视图截图，监听系统截屏并承载敏感内容。": ["為指定視圖截圖，監聽系統截屏並承載敏感內容。",null,"Capture a view, observe screenshots and host sensitive content."],
  "将启动分类、通用提示和列表注册组合为应用层工具。": ["將啓動分類、通用提示和列表注冊組合為應用層工具。",null,"Combine launch classification, common prompts and list registration."],
  "在统一启动入口调用 LaunchChecker.markAndClassifyThisLaunch 并分发结果。页面复用该结果，避免重复标记改变判断。": ["在統一啓動入口調用 LaunchChecker.markAndClassifyThisLaunch 並分發結果。頁面復用該結果，避免重復標記改變判斷。",null,"Call LaunchChecker.markAndClassifyThisLaunch once at startup and distribute the result to pages to avoid changing it through repeated writes."],
  "共享界面语义色、字体工厂与主题标识。": ["共享界面語義色、字體工廠與主題標識。",null,"Share semantic colors, font factories and theme identifiers."],
  "控件配置时选用 JobsCor 和 JobsFont。外观切换后重新生成已经解析为 CGColor 的图层颜色，并核对旧主题偏好。": ["控件配置時選用 JobsCor 和 JobsFont。外觀切換後重新生成已經解析為 CGColor 的圖層顏色，並核對舊主題偏好。",null,"Use JobsCor and JobsFont when configuring controls. Re-resolve layer CGColor values after an appearance change and check migrated preferences."],
  "封装容错解码、弱引用和页面常用行为。": ["封裝容錯解碼、弱引用和頁面常用行為。",null,"Handle forgiving decoding, weak references and common page behavior."],
  "共享强类型回调与保留原类型的对象工厂。": ["共享強類型回調與保留原類型的對象工廠。",null,"Share typed callbacks and factories that preserve concrete types."],
  "提供可切换月历与周历的日期选择视图。": ["提供可切換月曆與周歷的日期選擇視圖。",null,"Select dates in month and week layouts."],
  "将评论、嵌套回复和加载动作装配为讨论区。": ["將評論、嵌套回復和加載動作裝配為討論區。",null,"Compose discussions from comments, nested replies and loading actions."],
  "将接口数据转为 JobsSwiftCommentModel，用 JobsSwiftCommentConfig 绑定回复、刷新和加载回调，再交给 JobsSwiftCommentView 渲染。": ["將接口數據轉為 JobsSwiftCommentModel，用 JobsSwiftCommentConfig 綁定回復、刷新和加載回調，再交給 JobsSwiftCommentView 渲染。",null,"Map server results into JobsSwiftCommentModel. Bind reply and paging callbacks through JobsSwiftCommentConfig and render with JobsSwiftCommentView."],
  "从随包资源选择国家或地区及电话区号。": ["從隨包資源選擇國家或地區及電話區號。",null,"Pick a country or region and its dialing code from bundled resources."],
  "展示 JobsSwiftCountryCodeCtrl，在返回时读取可选的 selectedCountry，再更新区号输入控件。打包时保留 Pod 的国家资源。": ["展示 JobsSwiftCountryCodeCtrl，在返回時讀取可選的 selectedCountry，再更新區號輸入控件。打包時保留 Pod 的國家資源。",null,"Present JobsSwiftCountryCodeCtrl, read the optional selectedCountry on return and update the dialing field. Keep the Pod resources in the target."],
  "让不同 Apple 框架的配置操作沿同一对象连续书写。": ["讓不同 Apple 框架的配置操作沿同一對象連續書寫。",null,"Configure objects across Apple frameworks in fluent Swift chains."],
  "观察页面释放情况，帮助排查退出后的生命周期。": ["觀察頁面釋放情況，幫助排查退出後的生命週期。",null,"Observe view controller release during development."],
  "汇总设备运行环境信号，向宿主返回风险报告。": ["匯總設備運行環境信號，向宿主返回風險報告。",null,"Summarize runtime environment signals in a device report."],
  "用双向滚动的表格视图展示多列结构化数据。": ["用雙向滾動的表格視圖展示多列結構化數據。",null,"Display structured rows in a two-axis spreadsheet view."],
  "补齐 Foundation 中常用的精度和类型转换操作。": ["補齊 Foundation 中常用的精度和類型轉換操作。",null,"Add precision and conversion helpers to Foundation."],
  "绘制本地图形验证码并校验输入。": ["繪制本地圖形驗證碼並校驗輸入。",null,"Draw a local graphic captcha and validate input."],
  "让分栏菜单选择与内容区保持联动。": ["讓分欄菜單選擇與內容區保持聯動。",null,"Keep a split menu and its content in sync."],
  "在应用内阅读带目录和锚点的 Markdown 文档。": ["在應用內閱讀帶目錄和錨點的 Markdown 文檔。",null,"Read Markdown in-app with a table of contents and anchors."],
  "为 Metal 描述符提供可复用的配置预设。": ["為 Metal 描述符提供可復用的配置預設。",null,"Reuse configuration presets for Metal descriptors."],
  "目录名是 MetalKit@Pods，导入名为 JobsSwiftMetalKit。配合系统 Metal 调用 MTLSamplerDescriptor.videoLinearClamp(aniso:)，再由设备创建采样状态。": ["目錄名是 MetalKit@Pods，導入名為 JobsSwiftMetalKit。配合系統 Metal 調用 MTLSamplerDescriptor.videoLinearClamp(aniso:)，再由設備創建採樣狀態。",null,"The folder is MetalKit@Pods but the module is JobsSwiftMetalKit. Import Metal, call MTLSamplerDescriptor.videoLinearClamp(aniso:) and create the sampler state on a device."],
  "组合减号、整数输入和加号，统一处理数值边界。": ["組合減號、整數輸入和加號，統一處理數值邊界。",null,"Combine integer entry and step buttons with shared bounds."],
  "用 configure 或 setBounds 配置 JobsSwiftNumberStepper。监听 valueChanged 读取 value，移除上下限后可继续使用原控件。": ["用 configure 或 setBounds 配置 JobsSwiftNumberStepper。監聽 valueChanged 讀取 value，移除上下限後可繼續使用原控件。",null,"Set up JobsSwiftNumberStepper with configure or setBounds. Listen to valueChanged, read value and remove bounds if the same control should accept unrestricted values."],
  "为应用内网页和系统浏览器提供统一打开入口。": ["為應用內網頁和系統瀏覽器提供統一打開入口。",null,"Open links in an embedded browser or the system browser."],
  "在本地演示可撤销的方法返回值替换。": ["在本地演示可撤銷的方法返回值替換。",null,"Demonstrate reversible local changes to a method return value."],
  "给滚动视图安装纵向或横向刷新与加载。": ["給滾動視圖安裝縱向或橫向刷新與加載。",null,"Attach vertical or horizontal refresh and pagination to a scroll view."],
  "在同一个搜索视图中组织输入、历史与结果。": ["在同一個搜索視圖中組織輸入、歷史與結果。",null,"Manage query entry, history and results in one search view."],
  "用 JobsSwiftSearcherConfig 注册输入、提交和取消事件，为不同用户设置历史范围。将结果视图交给 JobsSwiftSearcherView 并同步 byResultCount。": ["用 JobsSwiftSearcherConfig 注冊輸入、提交和取消事件，為不同用戶設置歷史範圍。將結果視圖交給 JobsSwiftSearcherView 並同步 byResultCount。",null,"Set input, submit and cancel handlers in JobsSwiftSearcherConfig. Scope history per account, attach results to JobsSwiftSearcherView and update byResultCount."],
  "用图片、动图或视频呈现可跳过的开屏页。": ["用圖片、動圖或視頻呈現可跳過的開屏頁。",null,"Present a skippable image, GIF or video at launch."],
  "扩展数组构造、可选值处理与时长显示。": ["擴展數組構造、可選值處理與時長顯示。",null,"Extend array construction, optional values and duration display."],
  "需要条件组装列表时在 Array.build 闭包中连续调用 addBy。构造完成后传递结果数组，避免跨线程共享可变构造器。": ["需要條件組裝列表時在 Array.build 閉包中連續調用 addBy。構造完成後傳遞結果數組，避免跨線程共享可變構造器。",null,"Chain addBy inside Array.build for conditional lists. Pass the completed array onward and avoid sharing mutable builders across threads."],
  "将一次性和重复任务拆成执行计划、动作与等待。": ["將一次性和重復任務拆成執行計劃、動作與等待。",null,"Separate execution plans, work and waiting for one-off or repeating tasks."],
  "用相同生命周期管理四种计时内核。": ["用相同生命週期管理四種計時內核。",null,"Use one lifecycle across four timer engines."],
  "按业务标识集中管理多个计时器。": ["按業務標識集中管理多個計時器。",null,"Manage timers by business identifier."],
  "把权限、媒体选择、错误记录和跨引擎服务放在应用集成层。": ["把權限、媒體選擇、錯誤記錄和跨引擎服務放在應用集成層。",null,"Collect permissions, media selection, diagnostics and engine services at the app layer."],
  "在原生 UILabel 中处理固定宽度的长标题。": ["在原生 UILabel 中處理固定寬度的長標題。",null,"Fit long text into an existing UILabel."],
  "直接调用 label.byTextDisplayMode，滚动模式传入 JobsLabelScrollConfiguration。单元格复用时重设内容与展示模式。": ["直接調用 label.byTextDisplayMode，滾動模式傳入 JobsLabelScrollConfiguration。單元格復用時重設內容與展示模式。",null,"Call label.byTextDisplayMode directly and pass JobsLabelScrollConfiguration for scrolling. Reset both text and mode during cell reuse."],
  "管理基于 URLSession 的 WebSocket 长连接。": ["管理基於 URLSession 的 WebSocket 長連接。",null,"Manage a URLSession-backed WebSocket connection."],
  "观察数值变化并组合轻量的响应式任务。": ["觀察數值變化並組合輕量的響應式任務。",null,"Observe value changes and compose lightweight reactive work."],
  "以值语义拼接普通文本与富文本。": ["以值語義拼接普通文本與富文本。",null,"Compose plain and attributed strings with value semantics."],
  "在当前窗口展示短时提示。": ["在當前窗口展示短時提示。",null,"Show short messages in the current window."],
  "让内容从指定方向推入容器，或作为侧滑抽屉展示。": ["讓內容從指定方向推入容器，或作為側滑抽屜展示。",null,"Slide views into a container or present a side drawer."],
  "播放本地语音文件，同步顶部控制条与消息波形。": ["播放本地語音文件，同步頂部控制條與消息波形。",null,"Play local voice files with synchronized controls and message waveforms."],
  "用可展开的卡片堆叠展示钱包列表。": ["用可展開的卡片堆疊展示錢包列表。",null,"Display an expandable wallet card stack."],
  "在运行时切换应用语言并刷新界面文案。": ["在運行時切換應用語言並刷新界面文案。",null,"Switch languages at runtime and refresh interface text."],
  "把音视频邀请交给系统来电界面，协调接听、挂断与音频会话。": ["把音視頻邀請交給系統來電界面，協調接聽、掛斷與音頻會話。",null,"Send voice and video calls to the system call interface and coordinate answering, hangup and audio sessions."],
  "使用节点组织图片、文本与布局，让复杂列表可以异步准备内容。": ["使用節點組織圖片、文本與佈局，讓複雜列表可以異步準備內容。",null,"Use nodes to prepare images, text and layout asynchronously for complex lists."],
  "用 Swift 声明式语法组合 Texture 节点，减少嵌套布局代码。": ["用 Swift 聲明式語法組合 Texture 節點，減少嵌套佈局代碼。",null,"Compose Texture nodes with declarative Swift to reduce layout nesting."],
  "清单、入口、接入与说明共 70 分。可复核检查占 5 分，自动化通过率占 15 分，全过且无跳过再得 5 分，应用联验占 5 分。网页模拟不计分。": ["清單、入口、接入與說明共 70 分。可復核檢查佔 5 分，自動化通過率佔 15 分，全過且無跳過再得 5 分，應用聯驗佔 5 分。網頁模擬不計分。",null,"Manifest, entry point, integration and docs count for 70 points. Reproducible checks add 5, test pass rate adds up to 15, a clean run without skips adds 5 and integration testing adds 5. Web demos do not count."],
  "提供安装、调用、边界说明和两张可编辑图。": ["提供安裝、調用、邊界說明和兩張可編輯圖。",null,"Includes setup instructions, usage, limitations and two editable diagrams."],
  "使用范围": ["使用範圍",null,"Scope"],
  "最低系统按组件清单列出。宿主还需满足所选子模块及传递依赖的要求。": ["最低系統按組件清單列出。宿主還需滿足所選子模塊及傳遞依賴的要求。",null,"The manifest sets the minimum OS version. The host must also satisfy selected modules and transitive dependencies."],
  "在宿主 Podfile 的目标内声明本地路径，补齐本地依赖后运行 pod install，打开生成的工作空间。": ["在宿主 Podfile 的目標內聲明本地路徑，補齊本地依賴後運行 pod install，打開生成的工作空間。",null,"Declare the local path in the host Podfile target. Add local dependencies, run pod install and open the generated workspace."],
  "按本地包路径添加组件，保留仓库中的相对依赖。请勿在同一目标重复引入同名 Pod。": ["按本地包路徑添加組件，保留倉庫中的相對依賴。請勿在同一目標重復引入同名 Pod。",null,"Add the local package by path, keeping relative dependencies intact. Avoid adding a Pod of the same name to the same target."],
  "在 Swift UIKit 工程根目录运行。首次完整接入先执行": ["在 Swift UIKit 工程根目錄運行。首次完整接入先執行",null,"Run from the Swift UIKit project root. For the first complete setup, run"],
  "，再执行": ["，再執行",null,", followed by"],
  "此接入流程不要求独立的业务数据库。业务数据的持久化和迁移策略由宿主决定。": ["此接入流程不要求獨立的業務數據庫。業務數據的持久化和遷移策略由宿主決定。",null,"No separate database is needed. The host decides how to persist and migrate application data."],
  "{0} 标明版本和适用环境。": ["{0} 標明版本和適用環境。",null,"{0} lists the version and requirements."],
  "{0} 已出现在宿主依赖清单。": ["{0} 已出現在宿主依賴清單。",null,"{0} is listed in the host dependencies."],
  "{0} 可查。{1} 可查。": ["{0} 可查。{1} 可查。",null,"{0} and {1} are available."],
  "{0} 可查。": ["{0} 可查。",null,"{0} is available."],
  "包根未见独立许可证。": ["包根未見獨立許可證。",null,"No standalone license was found at the package root."],
  "{0}，加减键缩放，方向键平移，数字零复位": ["{0}，加減鍵縮放，方向鍵平移，數字零復位",null,"{0}. Press plus and minus to zoom, the arrow keys to pan and 0 to reset."],
  "{0}，点按或拖动切换状态，方向键切换，Home 复位": ["{0}，點按或拖動切換狀態，方向鍵切換，Home 復位",null,"{0}. Tap, drag or use arrow keys to change state. Press Home to reset."],
  "{0}，上下拖动选择，回车确认，方向键切换，Home 复位": ["{0}，上下拖動選擇，回車確認，方向鍵切換，Home 復位",null,"{0}. Drag vertically or use the arrow keys to select, Enter to confirm, Home to reset."],
  "{0}。使用方向键切换，回车操作，Home 重置。": ["{0}。使用方向鍵切換，回車操作，Home 重置。",null,"{0}. Use the arrow keys to switch, Enter to activate and Home to reset."],
  "设计目的与职责划分": ["設計目的與職責劃分",null,"Purpose and responsibilities"],
  "运行脉络": ["運行脈絡",null,"Execution flow"],
  "关键设计与边界": ["關鍵設計與邊界",null,"Design and limitations"],
  "阅读与重建顺序": ["閱讀與重建順序",null,"Reading and reconstruction order"],
  "依赖与编译入口：": ["依賴與編譯入口：",null,"Dependencies and build entry points"],
  "架构脉络与关键设计": ["架構脈絡與關鍵設計",null,"Architecture and design"],
  "生产交付与全量门禁": ["生產交付與全量門禁",null,"Production builds and release checks"],
  "运行合同与边界": ["運行合同與邊界",null,"Runtime contract and limitations"],
  "使用合同与边界": ["使用合同與邊界",null,"Usage contract and limitations"],
  "Jobs DSL 调用约定": ["Jobs DSL 調用約定",null,"Jobs DSL conventions"],
  "稳定性与编译验收": ["穩定性與編譯驗收",null,"Stability and build verification"],
  "明暗主题契约": ["明暗主題契約",null,"Light and dark theme behavior"],
  "本地自建 {0} 个，手工接入 {1} 个。自建组件页提供 CocoaPods、Swift Package Manager 和 Bazel 入口，子规格按包名合并。手工接入的第三方框架单独统计，保留原有接入说明。": ["本地自建 {0} 個，手工接入 {1} 個。自建組件頁提供 CocoaPods、Swift Package Manager 和 Bazel 入口，子規格按包名合併。手工接入的第三方框架單獨統計，保留原有接入說明。",null,"{0} in-house components, {1} manual integrations. In-house pages include CocoaPods, Swift Package Manager and Bazel setup. Subspecs are grouped by package. Third-party frameworks are listed separately with their integration notes."],
  "本地自建 {0} 个，共享引用 {1} 个。本地组件使用 SwiftUI 工程的清单和验证记录。共享项直接打开同级 Swift UIKit 工程中的组件官网，不复制源码或重复计数。": ["本地自建 {0} 個，共享引用 {1} 個。本地組件使用 SwiftUI 工程的清單和驗證記錄。共享項直接打開同級 Swift UIKit 工程中的組件官網，不複製源碼或重復計數。",null,"{0} local and {1} shared components. Local components use SwiftUI manifests and test results. Shared links open the Swift UIKit components without duplicating code or counts."],
  "手工接入 {0} 个。自建能力随主工程源码集成。这里仅列出通过本地路径接入的手工 Pod，不把空目录或远端依赖算作独立组件。": ["手工接入 {0} 個。自建能力隨主工程源碼集成。這裡僅列出通過本地路徑接入的手工 Pod，不把空目錄或遠端依賴算作獨立組件。",null,"{0} manual integrations. In-house features are part of the host source. Only local manual Pods are listed here. Empty folders and remote dependencies are excluded."],
  "本地自建 {0} 个。按目录中的 pubspec.yaml 逐包收录。鸿蒙专版与普通版合并计数，SDK 范围、原生能力与平台限制在各包官网列出。": ["本地自建 {0} 個。按目錄中的 pubspec.yaml 逐包收錄。鴻蒙專版與普通版合併計數，SDK 範圍、原生能力與平台限制在各包官網列出。",null,"{0} local packages from pubspec.yaml. HarmonyOS and standard variants count as one. Each package lists SDK requirements, native capabilities and platform limits."],
  "本目录读取组件清单生成静态页面，无需数据库。版本以各包的 {0} 为准。自建组件的分数反映接入就绪度，测试条件和存储方案见各组件官网。": ["本目錄讀取組件清單生成靜態頁面，無需數據庫。版本以各包的 {0} 為準。自建組件的分數反映接入就緒度，測試條件和存儲方案見各組件官網。",null,"This static catalog reads package manifests and needs no database. Each {0} provides the package version. Scores reflect integration readiness. See individual sites for test conditions and storage."],
}
window.jobsTraditional = {"万":"萬","与":"與","专":"專","业":"業","丢":"丟","两":"兩","严":"嚴","个":"個","临":"臨","为":"為","举":"舉","么":"麼","义":"義","乐":"樂","习":"習","书":"書","争":"爭","于":"於","产":"產","亲":"親","仅":"僅","从":"從","仓":"倉","仪":"儀","们":"們","价":"價","优":"優","会":"會","传":"傳","伦":"倫","伪":"偽","体":"體","侧":"側","偿":"償","储":"儲","关":"關","内":"內","册":"冊","写":"寫","农":"農","冲":"衝","决":"決","况":"況","冻":"凍","净":"淨","减":"減","凑":"湊","几":"幾","凭":"憑","击":"擊","刘":"劉","则":"則","创":"創","删":"刪","别":"別","办":"辦","务":"務","动":"動","励":"勵","势":"勢","匀":"勻","区":"區","协":"協","单":"單","占":"佔","卫":"衛","却":"卻","厂":"廠","历":"歷","压":"壓","参":"參","双":"雙","发":"發","变":"變","叠":"疊","叶":"葉","号":"號","后":"後","听":"聽","启":"啓","员":"員","响":"響","唤":"喚","团":"團","围":"圍","国":"國","图":"圖","圆":"圓","场":"場","坏":"壞","块":"塊","声":"聲","壳":"殼","处":"處","备":"備","复":"復","够":"夠","头":"頭","奖":"獎","妈":"媽","学":"學","宁":"寧","实":"實","审":"審","宫":"宮","宽":"寬","宾":"賓","对":"對","寻":"尋","导":"導","将":"將","尔":"爾","尝":"嘗","尽":"盡","层":"層","屉":"屜","属":"屬","帐":"帳","帜":"幟","带":"帶","帧":"幀","帮":"幫","幂":"冪","干":"乾","并":"並","广":"廣","库":"庫","应":"應","废":"廢","开":"開","异":"異","弃":"棄","张":"張","弥":"彌","弹":"彈","强":"強","归":"歸","当":"當","录":"錄","征":"徵","径":"徑","怀":"懷","态":"態","总":"總","恒":"恆","悬":"懸","惯":"慣","战":"戰","户":"戶","扑":"撲","执":"執","扩":"擴","扫":"掃","扰":"擾","抛":"拋","抢":"搶","护":"護","报":"報","担":"擔","拟":"擬","拥":"擁","拦":"攔","拨":"撥","择":"擇","挂":"掛","挡":"擋","损":"損","换":"換","据":"據","携":"攜","摄":"攝","摇":"搖","撑":"撐","敛":"斂","数":"數","断":"斷","无":"無","旧":"舊","时":"時","昵":"暱","显":"顯","晓":"曉","暂":"暫","术":"術","机":"機","杀":"殺","杂":"雜","权":"權","杆":"桿","杠":"槓","条":"條","来":"來","构":"構","栅":"柵","标":"標","栈":"棧","栏":"欄","树":"樹","样":"樣","档":"檔","桥":"橋","桩":"樁","检":"檢","槛":"檻","横":"橫","欢":"歡","残":"殘","毁":"毀","气":"氣","汇":"匯","汉":"漢","没":"沒","泄":"洩","浅":"淺","测":"測","浏":"瀏","温":"溫","湾":"灣","溃":"潰","滚":"滾","滞":"滯","满":"滿","滤":"濾","滥":"濫","滨":"濱","灯":"燈","灵":"靈","点":"點","热":"熱","状":"狀","独":"獨","狱":"獄","献":"獻","环":"環","现":"現","电":"電","画":"畫","盐":"鹽","监":"監","盖":"蓋","盘":"盤","着":"著","码":"碼","础":"礎","确":"確","碍":"礙","禄":"祿","离":"離","种":"種","积":"積","称":"稱","稳":"穩","穷":"窮","窝":"窩","竖":"竪","竞":"競","笔":"筆","筛":"篩","签":"簽","简":"簡","类":"類","紧":"緊","纠":"糾","红":"紅","约":"約","级":"級","纬":"緯","纯":"純","纳":"納","纵":"縱","纹":"紋","线":"線","练":"練","组":"組","细":"細","织":"織","终":"終","绍":"紹","经":"經","绑":"綁","结":"結","绕":"繞","绘":"繪","给":"給","络":"絡","绝":"絕","统":"統","继":"繼","绪":"緒","续":"續","维":"維","绶":"綬","综":"綜","绿":"綠","缀":"綴","缓":"緩","编":"編","缘":"緣","缩":"縮","网":"網","职":"職","联":"聯","肤":"膚","胜":"勝","胶":"膠","脉":"脈","脚":"腳","脱":"脫","舍":"捨","节":"節","苏":"蘇","苹":"蘋","范":"範","荐":"薦","获":"獲","蓝":"藍","虑":"慮","虚":"虛","衔":"銜","补":"補","装":"裝","见":"見","观":"觀","规":"規","视":"視","览":"覽","觉":"覺","触":"觸","计":"計","订":"訂","认":"認","讨":"討","让":"讓","议":"議","讯":"訊","记":"記","许":"許","论":"論","设":"設","访":"訪","证":"證","评":"評","识":"識","诊":"診","词":"詞","译":"譯","试":"試","话":"話","询":"詢","该":"該","详":"詳","语":"語","误":"誤","说":"說","请":"請","诺":"諾","读":"讀","谁":"誰","调":"調","谢":"謝","谱":"譜","贝":"貝","负":"負","贡":"貢","责":"責","败":"敗","账":"賬","质":"質","贴":"貼","费":"費","资":"資","赋":"賦","赖":"賴","赛":"賽","赞":"贊","趋":"趨","跃":"躍","踪":"蹤","车":"車","轨":"軌","转":"轉","轮":"輪","软":"軟","轴":"軸","轻":"輕","载":"載","较":"較","辅":"輔","辑":"輯","输":"輸","辞":"辭","边":"邊","达":"達","迁":"遷","过":"過","运":"運","还":"還","这":"這","进":"進","远":"遠","连":"連","迟":"遲","迹":"跡","适":"適","选":"選","递":"遞","逻":"邏","遗":"遺","邮":"郵","采":"採","释":"釋","鉴":"鑒","针":"針","钟":"鐘","钥":"鑰","钩":"鈎","钮":"鈕","钱":"錢","钳":"鉗","铰":"鉸","银":"銀","铺":"鋪","链":"鏈","销":"銷","锁":"鎖","错":"錯","锚":"錨","键":"鍵","镜":"鏡","长":"長","门":"門","闪":"閃","闭":"閉","问":"問","闰":"閏","闲":"閒","间":"間","闸":"閘","阅":"閱","阈":"閾","队":"隊","阴":"陰","阵":"陣","阶":"階","际":"際","险":"險","随":"隨","隐":"隱","静":"靜","韩":"韓","页":"頁","顶":"頂","项":"項","顺":"順","须":"須","顾":"顧","顿":"頓","预":"預","领":"領","颉":"頡","频":"頻","题":"題","颜":"顏","额":"額","颠":"顛","风":"風","饮":"飲","饰":"飾","饱":"飽","馈":"饋","马":"馬","驱":"驅","驻":"駐","验":"驗","骤":"驟","鲜":"鮮","鸣":"鳴","鸭":"鴨","鸿":"鴻","麦":"麥","黄":"黃","齐":"齊","龄":"齡"}

;
// 组件站共用同一份离线界面词典。站点专有词条和带参数的句子由各自的内容脚本提供。
;(() => {
  'use strict'
  const theme = document.querySelector('header #theme, header select[aria-label="主题"], header .theme select')
  if (!theme || document.querySelector('header #language-choice')) return
  const languages = new Map([
    ['zh-CN', '🇨🇳 简体中文'], ['zh-TW', '🇨🇳 繁體中文'], ['bo', '🇨🇳 བོད་ཡིག'],
    ['en', '🇬🇧 English'], ['ja', '🇯🇵 日本語'], ['fr', '🇫🇷 Français'],
    ['es', '🇪🇸 Español'], ['de', '🇩🇪 Deutsch'], ['ru', '🇷🇺 Русский'], ['ko', '🇰🇷 한국어'],
  ])
  const key = 'jobs-component-language'
  const words = {
    // 繁中、藏文、英文、日文、法文、西班牙文、德文、俄文、韩文
    "数据库与版本": ["資料庫與版本","གཞི་གྲངས་མཛོད་དང་པར་གཞི།","Databases and versions","データベースとバージョン","Bases de données et versions","Bases de datos y versiones","Datenbanken und Versionen","Базы данных и версии","데이터베이스 및 버전"],
    "复制": ["複製","འདྲ་བཤུས།","Copy","コピー","Copier","Copiar","Kopieren","Копировать","복사"],
    "主题": ["主題","མཐོང་སྣང་།","Theme","テーマ","Thème","Tema","Design","Тема","테마"],
    "跟随系统": ["跟隨系統","མ་ལག་ལྟར།","Follow system","システムに合わせる","Selon le système","Según el sistema","Wie im System","Как в системе","시스템 설정 따르기"],
    "白天": ["淺色","ཉིན་མོ།","Light","ライト","Clair","Claro","Hell","Светлая","밝게"],
    "黑夜": ["深色","མཚན་མོ།","Dark","ダーク","Sombre","Oscuro","Dunkel","Тёмная","어둡게"],
    "回到顶部": ["回到頂部","ཐོག་ལ་ལོག","Back to top","ページ上部へ","Retour en haut","Volver arriba","Nach oben","В начало","맨 위로"],
    "媒体九宫格": ["媒體九宮格","སྨྱན་སྦྱོར་དྲ་མིག","Media grid","メディアグリッド","Grille de médias","Cuadrícula multimedia","Medienraster","Сетка медиафайлов","미디어 그리드"],
    "到底部": ["到頁底","མཇུག་ཏུ་འགྲོ།","Go to bottom","ページ下部へ","Aller en bas","Ir al final","Nach unten","В конец","맨 아래로"],
    "登录": ["登錄","ནང་འཛུལ་བྱེད་","Log In","ログインする","Se connecter","Iniciar sesión","Anmelden","Войти","로그인"],
    "二维码与条形码": ["QR 碼與條碼","QR ཨང་དང་ཐིག་ཨང་།","QR codes and barcodes","QR コードとバーコード","QR codes et codes-barres","Códigos QR y de barras","QR- und Barcodes","QR- и штрихкоды","QR 코드 및 바코드"],
    "相册": ["相簿","པར་དེབ།","Photo library","写真ライブラリ","Photothèque","Galería","Galerie","Галерея","앨범"],
    "开始": ["開始","འགོ་འཛུགས།","Start","開始","Démarrer","Iniciar","Starten","Начать","시작"],
    "注册": ["註冊","ཐོ་འགོད།","Register","新規登録","S’inscrire","Registrarse","Registrieren","Регистрация","회원 가입"],
    "读取": ["讀取","ཀློག","Read","読み込む","Lire","Leer","Lesen","Прочитать","읽기"],
    "置顶": ["置頂","སྟེང་མཐར་འཇོག","Pin","上部に固定","Épingler en haut","Fijar arriba","Oben anheften","Закрепить сверху","상단 고정"],
    "重复确认": ["重複確認","བསྐྱར་ངེས་གཏན།","Confirm twice","2 回確認","Confirmer deux fois","Confirmar dos veces","Zweimal bestätigen","Подтвердить дважды","두 번 확인"],
    "暂停": ["暫停","མཚམས་འཇོག","Pause","一時停止","Pause","Pausar","Pause","Пауза","일시 정지"],
    "语言": ["語言","སྐད་ཡིག","Language","言語","Langue","Idioma","Sprache","Язык","언어"],
    "重置": ["重置","སླར་སྒྲིག","Reset","リセット","Réinitialiser","Restablecer","Zurücksetzen","Сбросить","초기화"],
    "取消": ["取消","འདོར་བ།","Cancel","キャンセル","Annuler","Cancelar","Abbrechen","Отмена","취소"],
    "预览": ["預覽","སྔོན་ལྟ།","Preview","プレビュー","Aperçu","Vista previa","Vorschau","Предпросмотр","미리보기"],
    "返回": ["返回","ཕྱིར་ལོག","Back","戻る","Retour","Atrás","Zurück","Назад","뒤로"],
    "下一页": ["下一頁","ཤོག་ངོས་རྗེས་མ།","Next","次へ","Suivant","Siguiente","Weiter","Вперёд","다음"],
    "上一页": ["上一頁","ཤོག་ངོས་སྔ་མ།","Previous","前へ","Précédent","Anterior","Zurück","Назад","이전"],
    "关闭": ["關閉","ཁ་རྒྱག","Close","閉じる","Fermer","Cerrar","Schließen","Закрыть","닫기"],
    "复制失败": ["複製失敗","འདྲ་བཤུས་བྱེད་མ་ཐུབ།","Copy failed","コピーできませんでした","Échec de la copie","No se pudo copiar","Kopieren fehlgeschlagen","Не удалось скопировать","복사 실패"],
    "示例": ["範例","དཔེ་མཚོན།","Example","例","Exemple","Ejemplo","Beispiel","Пример","예시"],
    "删除": ["刪除","སུབ་པ།","Delete","削除","Supprimer","Eliminar","Löschen","Удалить","삭제"],
    "搜索": ["搜尋","འཚོལ།","Search","検索","Rechercher","Buscar","Suchen","Поиск","검색"],
    "选择": ["選取","འདེམས།","Select","選択","Sélectionner","Seleccionar","Auswählen","Выбрать","선택"],
    "保存": ["保存","ཉར་ཚགས།","Save","保存","Enregistrer","Guardar","Speichern","Сохранить","저장"],
    "接入示例": ["接入範例","སྦྲེལ་མཐུད་དཔེ་གཞི།","Integration examples","導入例","Exemples d’intégration","Ejemplos de integración","Integrationsbeispiele","Примеры интеграции","연동 예제"],
    "组件目录": ["元件目錄","གྲུབ་ཆའི་དཀར་ཆག","Component catalog","コンポーネント一覧","Catalogue des composants","Catálogo de componentes","Komponentenkatalog","Каталог компонентов","구성 요소 목록"],
    "架构与流程": ["架構與流程","སྒྲོམ་གཞི་དང་རྒྱུད་རིམ།","Architecture and flow","構成とフロー","Architecture et flux","Arquitectura y flujo","Architektur und Ablauf","Архитектура и процессы","구조와 흐름"],
    "工程评分": ["工程評分","ལས་གཞིའི་སྐར་གྲངས།","Project score","プロジェクト評価","Note du projet","Puntuación del proyecto","Projektbewertung","Оценка проекта","프로젝트 평가"],
    "适用环境": ["適用環境","འོས་འཚམ་ཁོར་ཡུག","Requirements","動作環境","Prérequis","Requisitos","Voraussetzungen","Требования","요구 사항"],
    "放大": ["放大","ཆེར་གཏོང་།","Zoom in","拡大","Agrandir","Ampliar","Vergrößern","Увеличить","확대"],
    "缩小": ["縮小","ཆུང་དུ་གཏོང་།","Zoom out","縮小","Réduire","Reducir","Verkleinern","Уменьшить","축소"],
    "搜索组件": ["搜尋元件","གྲུབ་ཆ་འཚོལ།","Search components","コンポーネントを検索","Rechercher un composant","Buscar componentes","Komponenten suchen","Поиск компонентов","구성 요소 검색"],
    "Mermaid 源码": ["Mermaid 原始碼","Mermaid ཁུངས་ཨང་།","Mermaid source","Mermaid ソース","Source Mermaid","Código Mermaid","Mermaid-Quelltext","Исходный код Mermaid","Mermaid 소스"],
    "全部": ["全部","ཚང་མ།","All","すべて","Tout","Todo","Alle","Все","전체"],
    "组件版本": ["元件版本","གྲུབ་ཆའི་པར་གཞི།","Component version","バージョン","Version du composant","Versión del componente","Komponentenversion","Версия компонента","구성 요소 버전"],
    "关键流程": ["關鍵流程","གཙོ་བོའི་བརྒྱུད་རིམ།","Key flow","主な処理","Flux principal","Flujo principal","Kernablauf","Основной процесс","주요 흐름"],
    "清空筛选": ["清除篩選","འདེམས་སེལ་གཙང་སེལ།","Clear filters","絞り込みを解除","Effacer les filtres","Borrar filtros","Filter löschen","Сбросить фильтры","필터 초기화"],
    "数据与网络": ["資料與網路","གཞི་གྲངས་དང་དྲ་བ།","Data and networking","データと通信","Données et réseau","Datos y red","Daten und Netzwerk","Данные и сеть","데이터 및 네트워크"],
    "调用示例": ["呼叫範例","འབོད་སྤྱོད་དཔེ་གཞི།","Usage example","呼び出し例","Exemple d’appel","Ejemplo de uso","Aufrufbeispiel","Пример вызова","호출 예제"],
    "和": ["和","དང་།","and","と","et","y","und","и","및"],
    "上一项": ["上一項","གོང་མ།","Previous item","前の項目","Élément précédent","Anterior","Voriger Eintrag","Предыдущий элемент","이전 항목"],
    "下一项": ["下一項","རྗེས་མ།","Next item","次の項目","Élément suivant","Siguiente","Nächster Eintrag","Следующий элемент","다음 항목"],
    "统计概览": ["統計概覽","བསྡོམས་རྩིས་སྤྱི་བཤད།","Overview","統計概要","Vue d’ensemble","Resumen","Überblick","Обзор","통계 개요"],
    "收录说明": ["收錄說明","བསྡུ་རུབ་གསལ་བཤད།","Scope","収録範囲","Périmètre","Alcance","Umfang","Состав каталога","수록 범위"],
    "全部组件": ["全部元件","གྲུབ་ཆ་ཚང་མ།","All components","すべてのコンポーネント","Tous les composants","Todos los componentes","Alle Komponenten","Все компоненты","모든 구성 요소"],
    "按用途筛选": ["依用途篩選","བེད་སྤྱོད་ལྟར་འདེམས།","Filter by purpose","用途で絞り込み","Filtrer par usage","Filtrar por uso","Nach Zweck filtern","По назначению","용도별 필터"],
    "名称 A–Z": ["名稱 A–Z","མིང་ A–Z","Name A–Z","名前 A–Z","Nom A–Z","Nombre A–Z","Name A–Z","Имя A–Z","이름 A–Z"],
    "名称 Z–A": ["名稱 Z–A","མིང་ Z–A","Name Z–A","名前 Z–A","Nom Z–A","Nombre Z–A","Name Z–A","Имя Z–A","이름 Z–A"],
    "没有匹配的组件": ["沒有相符的元件","མཐུན་པའི་གྲུབ་ཆ་མི་འདུག","No matching components","該当なし","Aucun composant trouvé","Sin coincidencias","Keine Treffer","Ничего не найдено","일치하는 구성 요소 없음"],
    "试试其他关键词，或清除当前筛选条件。": ["請試試其他關鍵字，或清除篩選。","ཚིག་གཞན་འཚོལ་བའམ་འདེམས་སེལ་གསུབ།","Try another keyword or clear the filters.","別の語句を試すか、絞り込みを解除してください。","Modifiez la recherche ou effacez les filtres.","Prueba otra palabra o borra los filtros.","Anderen Suchbegriff wählen oder Filter löschen.","Измените запрос или сбросьте фильтры.","검색어를 바꾸거나 필터를 지우세요."],
    "显示全部": ["顯示全部","ཚང་མ་སྟོན།","Show all","すべて表示","Tout afficher","Mostrar todo","Alle anzeigen","Показать все","모두 표시"],
    "组件来源": ["元件來源","གྲུབ་ཆའི་ཁུངས།","Component source","提供元","Origine des composants","Origen de componentes","Komponentenquelle","Источник компонентов","구성 요소 출처"],
    "目录 README": ["目錄 README","དཀར་ཆག README","Catalog README","一覧 README","README du catalogue","README del catálogo","Katalog-README","README каталога","목록 README"],
    "页内导航": ["頁內導覽","ཤོག་ངོས་དཀར་ཆག","On this page","ページ内目次","Sur cette page","En esta página","Auf dieser Seite","На этой странице","페이지 목차"],
    "功能分类分布": ["功能分類分佈","བྱེད་ནུས་དབྱེ་བ།","Components by category","機能別の内訳","Répartition par catégorie","Distribución por categoría","Nach Kategorie","Распределение по категориям","기능별 분포"],
    "搜索名称、用途或依赖": ["搜尋名稱、用途或依賴","མིང་དང་བེད་སྤྱོད་དམ་བརྟེན་ཆ་འཚོལ།","Search name, purpose or dependency","名前・用途・依存関係で検索","Nom, usage ou dépendance","Nombre, uso o dependencia","Name, Zweck oder Abhängigkeit","Имя, назначение или зависимость","이름, 용도 또는 종속성 검색"],
    "排序方式": ["排序方式","རིམ་སྒྲིག་ཐབས།","Sort by","並べ替え","Trier par","Ordenar por","Sortieren nach","Сортировка","정렬 기준"],
    "卡片视图": ["卡片檢視","བྱང་བུ།","Card view","カード表示","Cartes","Tarjetas","Kartenansicht","Карточки","카드 보기"],
    "列表视图": ["清單檢視","ཐོ་གཞུང་།","List view","リスト表示","Liste","Lista","Listenansicht","Список","목록 보기"],
    "直接依赖": ["直接依賴","ཐད་ཀར་བརྟེན་ཆ།","Direct dependencies","直接依存","Dépendances directes","Dependencias directas","Direkte Abhängigkeiten","Прямые зависимости","직접 종속성"],
    "模块依赖": ["模組依賴","ལྷུ་ལག་བརྟེན་ཆ།","Module dependencies","モジュール依存関係","Dépendances des modules","Dependencias del módulo","Modulabhängigkeiten","Зависимости модуля","모듈 종속성"],
    "复验命令": ["複驗指令","ཡང་བསྐྱར་ཞིབ་བཤེར་བཀའ།","Retest commands","再検証コマンド","Commandes de vérification","Comandos de verificación","Prüfbefehle","Команды проверки","재검증 명령어"],
    "左滑": ["向左滑動","གཡོན་དུ་འདྲུད།","Swipe left","左にスワイプ","Balayer à gauche","Deslizar a la izquierda","Nach links wischen","Смахнуть влево","왼쪽으로 밀기"],
    "重开": ["重新開啟","ཡང་བསྐྱར་ཁ་ཕྱེ།","Reopen","再度開く","Rouvrir","Reabrir","Erneut öffnen","Открыть заново","다시 열기"],
    "已复制": ["已複製","བཤུས་ཟིན།","Copied","コピーしました","Copié","Copiado","Kopiert","Скопировано","복사됨"],
    "请手动复制": ["請手動複製","ལག་བཤུས་བྱེད་རོགས།","Copy manually","手動でコピー","Copier manuellement","Copiar manualmente","Manuell kopieren","Скопируйте вручную","직접 복사하세요"],
    "查看源码": ["檢視原始碼","ཁུངས་ཨང་ལ་ལྟ།","View source","ソースを見る","Voir le code","Ver código","Quelltext anzeigen","Исходный код","소스 보기"],
    "调用顺序": ["呼叫順序","འབོད་སྤྱོད་རིམ་པ།","Call sequence","呼び出し順","Ordre des appels","Secuencia de llamadas","Aufrufreihenfolge","Порядок вызовов","호출 순서"],
    "登录与注册": ["登入與註冊","ནང་འཛུལ་དང་ཐོ་འགོད།","Sign-in and registration","ログインと登録","Connexion et inscription","Acceso y registro","Anmeldung und Registrierung","Вход и регистрация","로그인 및 가입"],
    "计时器": ["計時器","དུས་ཚོད་འཇལ་ཆས།","Timer","タイマー","Minuteur","Temporizador","Timer","Таймер","타이머"],
    "确认": ["確認","གཏན་འཁེལ།","Confirm","確認","Confirmer","Confirmar","Bestätigen","Подтвердить","확인"],
    "高对比": ["高對比","ཁ་དོག་ཁྱད་པར་ཆེན་པོ།","High contrast","高コントラスト","Contraste élevé","Alto contraste","Hoher Kontrast","Высокая контрастность","고대비"],
    "浅色": ["淺色","ཉིན་མོ།","Light","ライト","Clair","Claro","Hell","Светлая","밝게"],
    "深色": ["深色","མཚན་མོ།","Dark","ダーク","Sombre","Oscuro","Dunkel","Тёмная","어둡게"],
    "回到页首": ["回到頂部","ཐོག་ལ་ལོག","Back to top","ページ上部へ","Retour en haut","Volver arriba","Nach oben","В начало","맨 위로"],
    "去页尾": ["到頁底","མཇུག་ཏུ་འགྲོ།","Go to bottom","ページ下部へ","Aller en bas","Ir al final","Nach unten","В конец","맨 아래로"],
    "复位": ["重置","སླར་སྒྲིག","Reset","リセット","Réinitialiser","Restablecer","Zurücksetzen","Сбросить","초기화"],
    "切换主题": ["主題","མཐོང་སྣང་།","Theme","テーマ","Thème","Tema","Design","Тема","테마"],
    "未找到组件": ["沒有相符的元件","མཐུན་པའི་གྲུབ་ཆ་མི་འདུག","No matching components","該当なし","Aucun composant trouvé","Sin coincidencias","Keine Treffer","Ничего не найдено","일치하는 구성 요소 없음"],
    "返回顶部": ["回到頂部","ཐོག་ལ་ལོག","Back to top","ページ上部へ","Retour en haut","Volver arriba","Nach oben","В начало","맨 위로"],
    "页首": ["回到頂部","ཐོག་ལ་ལོག","Back to top","ページ上部へ","Retour en haut","Volver arriba","Nach oben","В начало","맨 위로"],
    "页尾": ["到頁底","མཇུག་ཏུ་འགྲོ།","Go to bottom","ページ下部へ","Aller en bas","Ir al final","Nach unten","В конец","맨 아래로"],
    "与": ["和","དང་།","and","と","et","y","und","и","및"],
    "查看代码": ["檢視原始碼","ཁུངས་ཨང་ལ་ལྟ།","View source","ソースを見る","Voir le code","Ver código","Quelltext anzeigen","Исходный код","소스 보기"],
    "页面导航": ["頁內導覽","ཤོག་ངོས་དཀར་ཆག","On this page","ページ内目次","Sur cette page","En esta página","Auf dieser Seite","На этой странице","페이지 목차"],
    "本页目录": ["頁內導覽","ཤོག་ངོས་དཀར་ཆག","On this page","ページ内目次","Sur cette page","En esta página","Auf dieser Seite","На этой странице","페이지 목차"],
    ...window.jobsSiteWords,
  }
  const patterns = []
  for (const [source, row] of Object.entries(words)) {
    if (!/\{\d+\}/.test(source)) continue
    const order = []
    const pattern = source.split(/(\{\d+\})/).map(part => {
      if (!/^\{\d+\}$/.test(part)) return part.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
      order.push(part)
      return '(.+?)'
    }).join('')
    patterns.push({ test: new RegExp('^' + pattern + '$'), order, row })
  }
  const codes = [...languages.keys()]
  let locale, column
  function systemLanguage() {
    for (const entry of navigator.languages?.length ? navigator.languages : [navigator.language]) {
      const tag = entry.toLowerCase().replaceAll('_', '-')
      const base = tag.split('-')[0]
      if (base === 'zh') return /^zh-(hant|tw|hk|mo)(-|$)/.test(tag) ? 'zh-TW' : 'zh-CN'
      if (languages.has(base)) return base
    }
    return 'zh-CN'
  }
  function translate(source) {
    if (column < 0 || typeof source !== 'string') return source
    if (Object.hasOwn(words, source)) return words[source][column] || source
    if (!/[\u3400-\u9fff]/.test(source)) return source
    for (const { test, row, order } of patterns) {
      const match = test.exec(source)
      if (!match || !row[column]) continue
      return row[column].replace(/\{\d+\}/g, token => {
        const value = match[order.indexOf(token) + 1]
        return Object.hasOwn(words, value) ? words[value][column] || value : value
      })
    }
    if (locale === 'zh-TW' && window.jobsTraditional) {
      return window.jobsTraditional[source] || source.replace(/[\u3400-\u9fff]/g, ch => window.jobsTraditional[ch] || ch)
    }
    return source
  }
  window.jobsTranslate = translate
  const style = document.createElement('style')
  style.textContent = `
    header .site-preferences{display:inline-flex;flex:none;gap:8px;align-items:center;justify-self:end;white-space:nowrap}
    header .site-preferences label.site-choice{box-sizing:border-box;display:inline-flex;position:relative;align-items:center;justify-content:center;gap:7px;flex:none;margin:0;padding:0 10px;width:auto;height:40px;min-height:0;border:1px solid var(--line,currentColor);border-radius:9px;background:var(--panel,transparent);color:inherit;font:600 14px/1.3 system-ui,sans-serif;cursor:pointer}
    header .site-preferences .site-choice::before,header .site-preferences .site-choice::after{content:none}
    header .site-preferences .site-choice svg{width:18px;height:18px;flex:none;color:var(--accent,currentColor);pointer-events:none}
    header .site-preferences .site-choice .site-caption{display:inline;font:inherit;white-space:nowrap;pointer-events:none}
    header .site-preferences .site-choice .site-arrow{display:block;width:6px;height:6px;transform:rotate(45deg);margin:-3px 2px 0;border:solid currentColor;border-width:0 1.5px 1.5px 0}
    header .site-preferences label.site-choice select{display:block;position:absolute;inset:0;opacity:0;cursor:pointer;width:100%;height:100%;max-width:none;min-height:0;min-width:0;margin:0;padding:0;border:0;outline:0;font:16px system-ui,sans-serif}
    header .site-preferences label.site-choice:is(:hover,:focus-within){border-color:var(--accent,currentColor)}
    header .site-preferences label.site-choice:has(:focus-visible){outline:2px solid var(--accent,currentColor);outline-offset:2px;box-shadow:none}
    @media(max-width:1050px){header .site-preferences .site-theme :is(.site-caption,.site-arrow){display:none}}
    @media(max-width:720px){header .site-preferences {gap:6px}header .site-preferences label.site-choice{width:40px;padding:0}header .site-preferences .site-choice :is(.site-caption,.site-arrow){display:none}}
    @media(forced-colors:active){header .site-preferences label.site-choice:focus-within{outline:2px solid Highlight}}
    @media(prefers-reduced-motion:no-preference){header .site-preferences label.site-choice{transition:border-color .15s ease-out}}
    @supports (appearance:base-select) and selector(::picker(select)){
      header .site-preferences .site-choice select,header .site-preferences .site-choice select::picker(select){appearance:base-select}
      header .site-preferences label.site-choice select{opacity:1;font-size:0;color:transparent;background:none;outline:0;box-shadow:none}
      header .site-preferences .site-choice select::picker-icon{display:none}
      header .site-preferences .site-choice select::picker(select){
        inset:auto;top:anchor(bottom);right:anchor(right);margin:0;position-try-fallbacks:none;
        min-width:min(208px,calc(100vw - 88px));max-width:calc(100vw - 20px);max-height:min(70dvh,510px);overflow:auto;overscroll-behavior:contain;
        border:1px solid var(--line,ButtonBorder);border-radius:10px;background:var(--panel,Canvas);color:var(--ink,CanvasText);padding:5px;
        clip-path:inset(0 0 100%);transition:clip-path .14s ease-in,display .14s allow-discrete,overlay .14s allow-discrete
      }
      header .site-preferences .site-choice select::picker(select):popover-open{clip-path:inset(0);transition-timing-function:ease-out}
      @starting-style{header .site-preferences .site-choice select::picker(select):popover-open{clip-path:inset(0 0 100%)}}
      header .site-preferences .site-choice option{font:15px/1.45 system-ui,"Kailasa","Noto Sans Tibetan",sans-serif;color:var(--ink,CanvasText);border-radius:6px;padding:7px 10px;min-height:40px}
      header .site-preferences .site-choice option:checked{background:color-mix(in srgb,currentColor 11%,transparent);font-weight:650}
      header .site-preferences .site-choice option:is(:hover,:focus-visible){background:color-mix(in srgb,currentColor 17%,transparent)}
      @media(max-width:380px){
        header .site-preferences .site-theme select::picker(select){max-width:calc(100vw - 88px)}
        header .site-preferences .site-choice option{white-space:normal;overflow-wrap:anywhere}
      }
      @media(prefers-reduced-motion:reduce){header .site-preferences .site-choice select::picker(select){transition:none}}
    }
  `
  document.head.append(style)
  const language = document.createElement('select')
  language.id = 'language-choice'
  language.add(new Option('跟随系统', 'system'))
  for (const [code, name] of languages) {
    const option = new Option(name, code)
    option.lang = code
    language.add(option)
  }
  const pair = document.createElement('span')
  pair.className = 'site-preferences'
  pair.translate = false
  const previous = theme.closest('label') || theme
  previous.replaceWith(pair)
  // 移动原生控件，保留已有事件、键盘操作及宿主的主题存储逻辑。
  function choice(select, kind, shape) {
    const label = document.createElement('label')
    label.className = 'site-choice site-' + kind + (select === theme ? ' theme' : '')
    label.innerHTML = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" aria-hidden="true"><circle cx="12" cy="12" r="9"/>' + shape + '</svg><span class="site-caption" aria-hidden="true"></span><i class="site-arrow" aria-hidden="true"></i>'
    label.append(select)
    pair.append(label)
    return label.querySelector('.site-caption')
  }
  const mode = choice(theme, 'theme', '<path fill="currentColor" d="M12 3a9 9 0 0 1 0 18Z"/>')
  const name = choice(language, 'language', '<ellipse cx="12" cy="12" rx="4" ry="9"/><path d="M3 12h18"/>')
  const attributes = ['aria-label', 'title', 'placeholder', 'alt', 'aria-description', 'aria-valuetext']
  const ignore = 'pre,code,kbd,samp,script,style,textarea,svg,.mermaid,[translate="no"],[data-no-i18n]'
  const cache = new WeakMap()
  // 只记录文本节点及属性的原文。切换时保留筛选、焦点、折叠状态和演示对象。
  function localize(node, attr) {
    const current = attr ? node.getAttribute(attr) : node.data
    if (!current?.trim()) return
    const state = cache.get(node) || new Map()
    const saved = state.get(attr)
    const source = saved?.rendered === current ? saved.source : current
    const key = source.trim()
    const value = translate(key)
    if (value === key && !saved) return
    const rendered = source.replace(key, () => value)
    state.set(attr, { source, rendered })
    cache.set(node, state)
    if (current === rendered) return
    if (attr) node.setAttribute(attr, rendered)
    else node.data = rendered
  }
  function walk(node) {
    if (node.nodeType === Node.TEXT_NODE) return localize(node)
    if (node.nodeType !== Node.ELEMENT_NODE || node.matches(ignore)) return
    for (const attr of attributes) if (node.hasAttribute(attr)) localize(node, attr)
    for (const child of node.childNodes) walk(child)
  }
  const observer = new MutationObserver(records => {
    for (const record of records) {
      const parent = record.target.nodeType === Node.TEXT_NODE ? record.target.parentElement : record.target
      if (!parent?.isConnected || parent.closest(ignore)) continue
      if (record.type === 'attributes') localize(record.target, record.attributeName)
      else if (record.type === 'characterData') localize(record.target)
      else for (const node of record.addedNodes) walk(node)
    }
  })
  function captions() {
    mode.textContent = theme.selectedOptions[0]?.textContent || translate('跟随系统')
    name.textContent = languages.get(locale).split(' ').slice(1).join(' ')
    theme.parentNode.title = translate('主题') + ' · ' + mode.textContent
    language.parentNode.title = translate('语言') + ' · ' + language.selectedOptions[0].textContent
  }
  function apply() {
    locale = language.value === 'system' ? systemLanguage() : language.value
    column = codes.indexOf(locale) - 1
    document.documentElement.lang = locale
    observer.disconnect()
    language.setAttribute('aria-label', translate('语言'))
    theme.setAttribute('aria-label', translate('主题'))
    language.options[0].textContent = '🌐 ' + translate('跟随系统')
    for (const option of theme.options) {
      option.textContent = translate(({light:'白天', dark:'黑夜'})[option.value] || '跟随系统')
    }
    captions()
    walk(document.querySelector('title') || document.head)
    walk(document.body)
    observer.observe(document.body, { subtree:true, childList:true, characterData:true, attributeFilter:attributes })
    window.dispatchEvent(new CustomEvent('jobs-site-language', { detail:locale }))
  }
  function restore(value) {
    language.value = languages.has(value) ? value : 'system'
    apply()
  }
  theme.addEventListener('change', captions)
  language.addEventListener('change', () => {
    try { localStorage.setItem(key, language.value) } catch {}
    apply()
  })
  window.addEventListener('languagechange', () => { if (language.value === 'system') apply() })
  window.addEventListener('storage', event => {
    if (event.key === key || event.key === null) restore(event.newValue)
  })
  let saved
  try { saved = localStorage.getItem(key) } catch {}
  restore(saved)
})()
