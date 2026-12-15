package io.github.kisara115522.diverelay;

import android.app.Activity;
import android.app.Instrumentation;
import android.content.Intent;
import android.os.Bundle;
import android.util.Base64;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;

/** Runs only in the test APK. A memory-only transport, no sockets, real accounts or clipboard. */
public final class LoginInstrument extends Instrumentation {
    private final LinkedBlockingQueue<String> replies=new LinkedBlockingQueue<>();
    private LoginCanvas canvas;
    private MainActivity app;
    @Override public void onCreate(Bundle b){super.onCreate(b);start();}
    private void check(boolean ok,String why){if(!ok)throw new AssertionError(why);}
    private void send(String raw){runOnMainSync(()->canvas.deliver(raw));}
    private void send(byte[] bytes){send("data:"+Base64.encodeToString(bytes,Base64.NO_WRAP));}
    private String read() throws Exception {
        String value=replies.poll(8,TimeUnit.SECONDS);
        check(value!=null,"message timeout");
        return value;
    }
    private String eval(String js) throws Exception {
        LinkedBlockingQueue<String> result=new LinkedBlockingQueue<>();
        runOnMainSync(()->canvas.evaluateJavascript(js,result::add));
        return result.poll(4,TimeUnit.SECONDS);
    }
    private void load() throws Exception {
        replies.clear();
        runOnMainSync(()->{
            canvas=new LoginCanvas(app,replies::add);
            app.root.addView(canvas,-1,-1);
            canvas.setWebChromeClient(new android.webkit.WebChromeClient(){
                @Override public boolean onConsoleMessage(android.webkit.ConsoleMessage msg){
                    if (msg.messageLevel()==android.webkit.ConsoleMessage.MessageLevel.ERROR)
                        replies.add("ERROR "+msg.message().substring(0,Math.min(120,msg.message().length())));
                    return true;
                }
            });
            try {canvas.load();} catch(Exception ignored){replies.add("loadError");}
        });
        String boot=read();
        check("ready".equals(boot),"offline bootstrap "+boot+" "+eval("[isSecureContext,document.readyState,typeof window.SkyVNC,location.origin,document.URL,document.title]"));
        check("true".equals(eval("window.isSecureContext && !!crypto.subtle")),"WebCrypto unavailable");
        send("open");
        check("next".equals(read()),"initial receive");
        send("RFB 003.008\n".getBytes(StandardCharsets.US_ASCII));
        check(read().startsWith("data:"),"version response");
        check("next".equals(read()),"read security list");
    }
    private void dispose(){
        runOnMainSync(()->{
            if(canvas!=null) {app.root.removeView(canvas);canvas.dispose();canvas=null;}
        });
    }
    private void waitFor(String kind) throws Exception {
        for(int i=0;i<24;i++){
            String value=read();
            if(value.equals(kind))return;
            check(value.startsWith("data:") || value.equals("next"),"unexpected viewer transition");
        }
        throw new AssertionError("expected "+kind);
    }

    private void syntheticDesktop() throws Exception {
        // Memory-only test fixture. The peer discards all output, there is no
        // network connection, real account, or password validation.
        java.security.KeyPairGenerator g=java.security.KeyPairGenerator.getInstance("DH");
        g.initialize(1024);
        var pub=(javax.crypto.interfaces.DHPublicKey)g.generateKeyPair().getPublic();
        var params=pub.getParams();
        java.nio.ByteBuffer fixture=java.nio.ByteBuffer.allocate(260);
        fixture.putShort(params.getG().shortValue()).putShort((short)128);
        for(var n:new java.math.BigInteger[]{params.getP(),pub.getY()}){
            byte[] b=n.toByteArray();
            int size=Math.min(128,b.length);
            fixture.position(fixture.position()+128-size);
            fixture.put(b,b.length-size,size);
        }
        send(fixture.array());
        waitFor("next");
        check("true".equals(eval("document.getElementById('account').value='sample';"+
            "document.getElementById('pass').value='test-only';"+
            "document.getElementById('submit').click(); document.getElementById('pass').value===''")),
            "form was not cleared");
        check(read().startsWith("data:"),"expected library output");
        send(new byte[4]);
        waitFor("next");
        byte[] name="Synthetic".getBytes(StandardCharsets.US_ASCII);
        java.nio.ByteBuffer init=java.nio.ByteBuffer.allocate(24+name.length);
        init.putShort((short)16).putShort((short)16).putInt(0x20180001);
        init.putShort((short)255).putShort((short)255).putShort((short)255);
        init.put(new byte[]{16,8,0,0,0,0}).putInt(name.length).put(name);
        send(init.array());
        waitFor("authenticated");
        waitFor("next");
        check("true".equals(eval("!document.getElementById('desktop').hidden")),"desktop not visible");
        waitFor("resume");
        send("show");
        check(read().startsWith("data:"),"no repaint after failed handoff");
        eval("document.getElementById('resume').click()");
        waitFor("resume");
        send("hide");
    }
    private void verify() throws Exception {
        for (byte type:new byte[]{1,2}) {
            load();
            send(new byte[]{1,type});
            check("unsupported".equals(read()),"weak security was accepted");
            dispose();
        }
        load();
        send(new byte[]{3,1,2,30});
        check("data:Hg==".equals(read()),"Apple authentication not selected");
        check("next".equals(read()),"client stopped");
        check("true".equals(eval("!document.getElementById('login').hidden && document.getElementById('pass').type==='password'")),
            "missing local account prompt");
        check(replies.poll(250,TimeUnit.MILLISECONDS)==null,"sent without confirmation");
        syntheticDesktop();
        send("close");
        check("closed".equals(read()),"explicit close");
        dispose();
    }
    @Override public void onStart(){
        Bundle result=new Bundle();
        try {
            Intent start=new Intent(getTargetContext(),MainActivity.class);
            start.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            app=(MainActivity)startActivitySync(start);
            verify();
            result.putString("login","PASS offline page, ARD-only, explicit consent, simulated desktop, display handoff, teardown");
            finish(Activity.RESULT_OK,result);
        }catch(Throwable t){
            dispose();
            result.putString("login","FAIL "+(t instanceof AssertionError?t.getMessage():t.getClass().getSimpleName()));
            finish(Activity.RESULT_CANCELED,result);
        }
    }
}
