package io.github.kisara115522.diverelay;

import android.app.Dialog;
import android.view.*;
import android.widget.*;
import android.os.Handler;
import android.os.Looper;

/** Keeps Screen Sharing connected, read-only and idle during H.264 playback. */
final class MacLoginDialog {
    interface Events {
        void checkDesktop();
        void ended(String message);
    }
    private final MainActivity app;
    private final String origin,peer;
    private final Dialog dialog;
    private final LoginCanvas canvas;
    private final TextView status;
    private final DesktopPipe pipe;
    private DesktopWatch watch;
    private final Events events;
    private final Handler main=new Handler(Looper.getMainLooper());
    private boolean closed,connected,checking,playing;
    private final Runnable timeout=()->end("登录超时。请重新检查 Mac 屏幕共享。");

    MacLoginDialog(MainActivity app,String origin,String peer,Events events) {
        this.peer=peer;
        this.app=app;this.origin=origin;this.events=events;
        String host=RemoteLogin.host(origin,true);
        if(host==null || !origin.equals(Pairing.saved(app))) throw new IllegalArgumentException();
        dialog=new Dialog(app,android.R.style.Theme_Material_NoActionBar);
        dialog.requestWindowFeature(Window.FEATURE_NO_TITLE);
        var window=dialog.getWindow();
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE|WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
        LinearLayout content=app.box(true);
        content.setBackgroundColor(MainActivity.DARK);
        content.setOnApplyWindowInsetsListener((v,insets)->{
            if(android.os.Build.VERSION.SDK_INT>=30){
                var safe=insets.getInsets(WindowInsets.Type.systemBars()|WindowInsets.Type.displayCutout());
                v.setPadding(safe.left,safe.top,safe.right,safe.bottom);
            }
            return insets;
        });
        var top=app.box(false);
        top.setPadding(app.dp(14),app.dp(8),app.dp(12),app.dp(8));
        var titles=app.box(true);
        status=app.text("Mac 用户登录",16,MainActivity.MINT,true);
        titles.addView(status);
        var name=app.text(host,12,MainActivity.DIM,false);
        name.setMaxLines(2);
        titles.addView(name);
        app.grow(top,titles);
        top.addView(app.button("关闭",false,v->end("已结束远程桌面连接")));
        content.addView(top,MainActivity.MATCH,MainActivity.WRAP);
        canvas=new LoginCanvas(app,this::event);
        content.addView(canvas,new LinearLayout.LayoutParams(-1,0,1));
        dialog.setContentView(content);
        dialog.setOnCancelListener(d->end("已取消登录"));
        pipe=new DesktopPipe(msg->main.post(()->{
            if(closed)return;
            if(msg.equals("open")){
                main.removeCallbacks(timeout);main.postDelayed(timeout,120000);
            }
            canvas.deliver(msg);
        }),()->main.post(()->end("屏幕共享连接中断，请检查 Tailscale 和 Mac 设置。")));
    }

    void open(){
        dialog.show();
        dialog.getWindow().setLayout(-1,-1);
        main.postDelayed(timeout,16000);
        try {canvas.load();} catch(Exception e) {end("无法载入登录组件，可使用外部查看器。");}
    }

    private void event(String message) {
        if(closed)return;
        if(message.startsWith("data:")){
            pipe.write(message.substring(5));return;
        }
        switch(message) {
            case "ready":
                if(!origin.equals(Pairing.saved(app))){end("配对已变更");return;}
                if(watch!=null){end("请重新确认 Mac 连接。");return;}
                try {
                    watch=new DesktopWatch(app,origin,peer,()->{if(!closed)pipe.open(origin,peer);},
                        ()->end("Mac 登录授权已断开，请确认主机已更新并重新连接。"));
                } catch(RuntimeException e){end("请重新检查 Mac 配对和主机状态。");}
                break;
            case "next":pipe.read();break;
            case "authenticated":
                connected=true;
                status.setText("共享桌面 · 完成登录后切回高清");
                main.removeCallbacks(timeout);
                main.postDelayed(timeout,300000);
                break;
            case "resume":
                if(!connected||checking||playing)return;
                checking=true;
                status.setText("正在检查 Mac 桌面…");
                events.checkDesktop();break;
            case "closed":end("屏幕共享已结束");break;
            case "viewerTimeout":end("登录页加载超时，请点「检查并重连」后重试。");break;
            case "unsupported":end("Mac 屏幕共享未提供兼容的账户认证方式。请检查共享设置与 Mac 用户权限。");break;
            case "failure":end("登录未完成。请确认 Mac 账户和共享权限。");break;
            default:end("登录组件异常");
        }
    }

    boolean matches(String host,String address){return origin.equals(host) && peer.equals(address);}
    boolean checking(){return checking && !closed;}
    void firstFrame(){
        if(!checking())return;
        checking=false;
        playing=true;
        main.removeCallbacks(timeout);
        canvas.deliver("hide");
        dialog.hide();
        app.toast("高清画面已恢复。断开时会一并关闭远程桌面。");
    }

    void showAgain(String message){
        if(!checking())return;
        checking=false;
        status.setText("继续完成 Mac 登录");
        canvas.deliver("show");
        app.toast(message);
    }

    private void end(String text){
        if(closed)return;
        close();
        events.ended(text);
    }
    void close(){
        if(closed)return;
        closed=true;
        main.removeCallbacksAndMessages(null);
        if(watch!=null)watch.close();
        pipe.close();
        dialog.dismiss();
        ViewParent parent=canvas.getParent();
        if(parent instanceof ViewGroup)((ViewGroup)parent).removeView(canvas);
        canvas.dispose();
    }
}
