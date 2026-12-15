// Local renderer and protocol adapter. noVNC owns the RFB negotiation, security
// exchange, framebuffer and input. Native code supplies only a fixed byte pipe.
import RFB from '@novnc/novnc';
import {initLogging} from './node_modules/@novnc/novnc/core/util/logging.js';
import {encodings} from './node_modules/@novnc/novnc/core/encodings.js';
import {monitors} from './displays.mjs';
initLogging("none");

const el = id => document.getElementById(id);
const ios=window.webkit?.messageHandlers?.skydive;
let port=null, session=null, closed=false, authenticated=false, hidden=false, submitted=false;
let pendingLogin=false, handoffTimer=null, locked=null;
let hostDisplays=null, chosen=0;

const send=s=>{
    if(ios) ios.postMessage(s);
    else if(port) port.postMessage(s);
};

function erase() {
    for (const id of ['account','pass','keys']) el(id).value='';
    if (session) session._rfbCredentials={};
}
function finish(op) {
    if (closed) return;
    closed=true;
    clearTimeout(handoffTimer);
    erase();
    channel.readyState=3;
    try { session?.disconnect(); } catch {}
    session=null;
    el('display').replaceChildren();
    el('login').hidden=el('desktop').hidden=true;
    send(op);
}
function keycode(n) {
    if (authenticated && !hidden && !closed) session.sendKey(n);
}
const channel={
    binaryType:'arraybuffer', protocol:'',readyState:1,
    onopen:null,onmessage:null,onerror:null,onclose:null,
    close(){finish(authenticated?'closed':'failure');},
    send(bytes) {
        if (closed) return;
        const view=new Uint8Array(bytes.buffer,bytes.byteOffset,bytes.byteLength);
        let s='';
        for(let i=0;i<view.length;i+=8192)s+=String.fromCharCode(...view.subarray(i,i+8192));
        send('data:'+btoa(s));
    }
};

// These hooks are deliberately pinned to the reviewed noVNC version. No fallback
// to classic VNC, guest access, or anonymous RFB, even on older protocol versions.
const ARD=30;
class MacSession extends RFB {
    _handleExtendedDesktopSize() {
        const sock=this._sock;
        if(!sock.rQwait('displays',4)) {
            const count=sock.rQpeek8(), size=4+count*16;
            if(count<=8 && !sock.rQwait('display list',size)) {
                const bytes=sock.rQpeekBytes(size);
                const data=new DataView(bytes.buffer,bytes.byteOffset,bytes.byteLength);
                this.remoteDisplays=Array.from({length:count},(_,i)=>
                    [8,10,12,14].map(offset=>data.getUint16(16*i+offset)));
            }
        }
        const done=super._handleExtendedDesktopSize();
        if(done)this.fitMonitor();
        return done;
    }
    screens() {
        return monitors(hostDisplays,this.remoteDisplays,this._fbWidth,this._fbHeight);
    }
    _updateClip() {
        const screens=this.screens();
        el('screen').hidden=screens.length<2;
        if(chosen>screens.length)chosen=0;
        el('screen').textContent=chosen===screens.length?'全部屏幕':'屏幕 '+(chosen+1)+'/'+screens.length;
        const display=this._display;
        if(!display || !screens[chosen] || !this.scaleViewport)return super._updateClip();
        const [x,y,w,h]=screens[chosen];
        // Use the viewer's own viewport, scale and input mapping. Leave the
        // actual framebuffer intact; no image copy and no remote resizing.
        display.clipViewport=true;
        display.viewportChangeSize(w,h);
        display.viewportChangePos(x-display._viewportLoc.x,y-display._viewportLoc.y);
        this._setClippingViewport(true);
    }
    fitMonitor() {
        if(!this._display || !this._fbWidth)return;
        this._updateClip();
        this._updateScale();
    }

    _isSupportedSecurityType(type) {return type===ARD && super._isSupportedSecurityType(type);}
    _negotiateSecurity() {
        if (this._rfbVersion < 3.7) {finish('unsupported');return false;}
        return super._negotiateSecurity();
    }
    _negotiateAuthentication() {
        if(this._rfbAuthScheme!==ARD){finish('unsupported');return false;}
        return super._negotiateAuthentication();
    }
    _fail(reason) {
        if (!submitted && String(reason).includes("Unsupported security")) {
            finish("unsupported");
            return false;
        }
        return super._fail(reason);
    }
    _handleServerCutText() {
        // Drop server clipboard messages without requesting or exposing contents.
        if(this._sock.rQwait('header',7,1))return false;
        this._sock.rQskipBytes(3);
        const n=Math.abs(this._sock.rQshift32()|0);
        if(n>1024*1024){finish("failure");return false;}
        if(this._sock.rQwait('body',n,8))return false;
        this._sock.rQskipBytes(n);
        return true;
    }
}
const enc=RFB.messages.clientEncodings;
RFB.messages.clientEncodings=(socket,list)=>enc(socket,list.filter(id=>
    id!==encodings.pseudoEncodingExtendedClipboard &&
    id!==encodings.pseudoEncodingContinuousUpdates &&
    id!==encodings.pseudoEncodingXvp));
const request=RFB.messages.fbUpdateRequest;
RFB.messages.fbUpdateRequest=(...args)=>{if(!hidden&&!closed)request(...args);};

function open() {
    if(session || closed || !window.crypto?.subtle) {finish('failure');return;}
    session=new MacSession(el('display'),channel,{shared:true});
    session.resizeSession=false;
    session.scaleViewport=true;
    session.focusOnClick=false;
    session.qualityLevel=5;
    session.addEventListener("credentialsrequired",e=>{
        if(session._rfbAuthScheme!==ARD || !e.detail.types.includes('username') ||
            !e.detail.types.includes('password')) {finish('unsupported');return;}
        if(submitted) {finish("failure");return;}
        pendingLogin=true;
        el('waiting').hidden=true;
        el('login').hidden=false;
    });
    session.addEventListener("connect",()=>{
        if (!submitted || session._rfbAuthScheme!==ARD){finish('unsupported');return;}
        erase();
        authenticated=true;
        el('waiting').hidden=el('login').hidden=true;
        el('desktop').hidden=false;
        send("authenticated");
        session.fitMonitor();
        // On older hosts, retain the initial one-shot check. Current hosts
        // notify us when macOS unlocks, even after a second login prompt.
        if(locked===false)checkDesktop();
        else if(locked===null)handoffTimer=setTimeout(checkDesktop,1250);
    });
    session.addEventListener("disconnect",()=>finish(authenticated?'closed':'failure'));
    session.addEventListener("securityfailure",()=>finish("failure"));
    send('next');
}
function view(visible) {
    if(!authenticated || !session || closed)return;
    hidden=!visible;
    session.viewOnly=hidden;
    el('keybox').hidden=true;
    el("keys").blur();
    erase();
    if(visible) request(session._sock,false,0,0,session._fbWidth,session._fbHeight);
}
function receive(value) {
    if(closed || typeof value!=='string')return;
    if(value==="open")open();
    else if(value==="close")finish("closed");
    else if(value==="check")checkDesktop();
    else if(value.startsWith("status:")) {
        const status=JSON.parse(value.slice(7));
        if(Array.isArray(status.displays)){
            hostDisplays=status.displays;
            chosen=0;
            if(authenticated)session.fitMonitor();
        }
        if(typeof status.locked==="boolean"){
            clearTimeout(handoffTimer);
            const unlocked=locked!==false && !status.locked;
            locked=status.locked;
            if(unlocked)checkDesktop();
        }
    }
    else if(value==="show"||value==="hide"){
        if(value==="show" && locked!==null)locked=true;
        view(value==="show");
    }
    else if(value.startsWith("data:") && session) {
        const raw=atob(value.slice(5));
        const b=Uint8Array.from(raw,c=>c.charCodeAt(0));
        channel.onmessage({data:b.buffer});
        if(!closed)send("next");
    }
}

el('submit').onclick=()=>{
    if (!pendingLogin || submitted || !session || closed)return;
    const user=el('account').value.trim(),pass=el('pass').value;
    const valid=str=>str.length>0 && !str.includes('\0') && new TextEncoder().encode(str).length<=63;
    if(!valid(user)||!valid(pass)){
        el('hint').textContent='请检查账户和密码。此认证方式每项最多 63 个 UTF-8 字节。';
        return;
    }
    submitted=true;
    pendingLogin=false;
    el('pass').blur();el('account').blur();
    el('account').value=el('pass').value='';
    el('login').hidden=true;
    el('waiting').hidden=false;
    el('waiting').querySelector('h1').textContent="正在验证";
    el('waiting').querySelector('p').textContent="等待 Mac 确认…";
    session.sendCredentials({username:user,password:pass});
};
function checkDesktop() {
    clearTimeout(handoffTimer);
    if(authenticated && !closed && !hidden){view(false);send('resume');}
}
el('desktop').addEventListener('pointerdown',()=>clearTimeout(handoffTimer),true);
el('resume').onclick=checkDesktop;
el('screen').onclick=()=>{
    if(!session || !authenticated || hidden)return;
    const screens=session.screens();
    chosen=(chosen+1)%(screens.length+1);
    session.dragViewport=false;
    session.clipViewport=false;
    session.scaleViewport=true;
    el('scale').textContent='原尺寸';
    session.fitMonitor();
};
el('scale').onclick=()=>{
    const scale=!session.scaleViewport;
    session.scaleViewport=scale;
    session.clipViewport=!scale;
    session.dragViewport=!scale;
    el('scale').textContent=scale?"原尺寸":"适应窗口";
};
el('keyboard').onclick=()=>{
    el('keybox').hidden=!el('keybox').hidden;
    if(!el('keybox').hidden) el('keys').focus();
};
el('keys').onbeforeinput=e=>{
    if(e.inputType==="deleteContentBackward") {e.preventDefault();keycode(0xff08);}
};
el('keys').onkeydown=e=>{
    if(e.key==='Enter'){e.preventDefault();keycode(0xff0d);}
};
el('keys').oninput=e=>{
    if(e.isComposing)return;
    const text=el('keys').value;
    el('keys').value='';
    for(const char of text) {
        const n=char.codePointAt(0);
        if (n>=32)keycode(n<=255?n:0x01000000+n);
    }
};
el('backspace').onclick=()=>keycode(0xff08);
el('enter').onclick=()=>keycode(0xff0d);
for(const type of ['copy','cut','paste','drop','contextmenu'])document.addEventListener(type,e=>e.preventDefault());
window.addEventListener('pagehide',()=>finish('closed'));
window.addEventListener('unhandledrejection',event=>{event.preventDefault();finish('failure');});
window.addEventListener('error',event=>{event.preventDefault();finish('failure');});
window.SkyVNC=Object.freeze({receive});
function setupAndroid(e) {
    if (ios || port || !e.ports?.[0] || e.data!=='skydive-port') return;
    port=e.ports[0];
    port.onmessage=({data})=>receive(data);
    send("ready");
}
window.addEventListener("message",setupAndroid);
if(ios)send('ready');
else window.SkyVNCAndroidReady=true;
