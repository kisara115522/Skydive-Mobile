package io.github.kisara115522.diverelay;

import android.annotation.SuppressLint;
import android.media.AudioFormat;
import android.media.AudioRecord;
import android.media.MediaRecorder;
import android.os.SystemClock;
import android.view.Surface;
import java.net.URI;
import java.nio.ByteBuffer;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;
import okhttp3.*;
import okio.ByteString;
import org.json.JSONObject;

final class Link extends WebSocketListener implements Decoder.Listener {
    interface UI {
        void size(int w,int h);
        void status(String mode,int fps,int level,boolean active);
        void finish(String msg);
        void rect(double x,double y,double zoom);
        void audioError();
    }

    private static final OkHttpClient HTTP = new OkHttpClient.Builder()
        .followRedirects(false).followSslRedirects(false).retryOnConnectionFailure(false)
        .connectTimeout(7,TimeUnit.SECONDS).build();
    private final UI ui;
    private final ScheduledExecutorService timer=Executors.newSingleThreadScheduledExecutor();
    private final AtomicInteger frames=new AtomicInteger();
    private final Decoder decoder;
    private volatile WebSocket socket;
    private volatile int beacon,press;
    private volatile boolean closed;
    private volatile String mode="off";
    private volatile long last=now();
    private long fpsTime=now(),lastKey=0;
    private volatile long first=now();
    private int fps, serial;
    private String token;

    static long now() {return SystemClock.elapsedRealtime();}

    Link(String raw, Surface surface, UI ui) {
        URI uri=URI.create(raw.trim());
        String scheme=uri.getScheme();
        String host=uri.getHost();
        String path=uri.getRawPath();
        if (host==null || uri.getUserInfo()!=null || uri.getRawQuery()!=null
            || !(path.isEmpty()||path.equals("/")) || uri.getPort()<1 || uri.getPort()>65535
            || !("https".equals(scheme) || ("http".equals(scheme) && "127.0.0.1".equals(host)))
            || uri.getRawFragment()==null || !uri.getRawFragment().matches("[A-Za-z0-9_-]{32}"))
            throw new IllegalArgumentException();
        String origin=scheme+"://"+uri.getRawAuthority();
        Request req=new Request.Builder().url(origin+"/stream").header("Origin",origin).build();
        this.ui=ui;
        token=uri.getRawFragment();
        decoder=new Decoder(surface,this);
        socket=HTTP.newWebSocket(req,this);
        timer.scheduleWithFixedDelay(()->{
            long gap=now()-last;
            if (gap>450) release();
            if (gap>(beacon==0?12000:2200)) fail("连接超时，请重新配对");
        },100,100,TimeUnit.MILLISECONDS);
    }
    @Override public void onOpen(WebSocket ws,Response r) {
        if (!closed) ws.send(token);
        token=null;
    }
    @Override public void onMessage(WebSocket ws,ByteString packet) {
        if (closed) return;
        if (packet.size()<14 || packet.size()>10_000_000) {fail("视频包格式异常");return;}
        byte[] data=packet.toByteArray();
        long seq=ByteBuffer.wrap(data).getInt() & 0xffffffffL;
        decoder.enqueue(data,()->ws.send("ack:"+seq));
    }
    @Override public void onMessage(WebSocket ws,String s) {
        if (closed) return;
        try {
            JSONObject j=new JSONObject(s);
            switch(j.getString("type")) {
                case "tick":
                    last=now();
                    beacon=j.getInt("beacon");
                    mode=j.getString("mode");
                    ws.send("{\"type\":\"pong\",\"beacon\":"+beacon+",\"press\":"+press+"}");
                    if (last-fpsTime>=1000) {
                        fps=(int)Math.round(frames.getAndSet(0)*1000.0/(last-fpsTime));
                        fpsTime=last;
                    }
                    if (first>0 && last-first>10000) { fail("未收到可解码画面，请检查 Mac 录屏权限");return; }
                    ui.status(mode,fps,j.optInt("peak"),j.optInt("press")!=0);
                    break;
                case "gate":
                    if (press!=0 && j.optInt("denied")==press) {release();ui.audioError();}
                    break;
                case "view":
                    var r=j.getJSONArray("rect");
                    ui.rect(r.getDouble(0),r.getDouble(1),r.getDouble(2));
                    break;
            }
        } catch (Exception e) {fail("主机响应异常");}
    }

    @Override public void onFailure(WebSocket ws,Throwable error,Response response) {
        fail(response!=null && response.code()==403?"配对码已使用或设备不匹配":"无法连接，请检查网络、证书与 Mac 服务");
    }
    @Override public void onClosing(WebSocket ws,int code,String reason) {
        ws.close(code,null);
        fail(code==1008?"配对链接已过期或无效":"Mac 已断开");
    }
    @Override public void onClosed(WebSocket ws,int code,String reason) {fail("连接已结束");}
    @Override public void size(int w,int h) {ui.size(w,h);}
    @Override public void frame() {first=0;frames.incrementAndGet();}
    @Override public void requestKey() {
        if (now()-lastKey>280) {lastKey=now();socket.send("{\"type\":\"key\"}");}
    }
    void view(double x,double y,double zoom) {
        if (!closed) socket.send("{\"type\":\"view\",\"x\":"+x+",\"y\":"+y+",\"zoom\":"+zoom+"}");
    }
    synchronized void down() {
        if (closed || mode.equals("off") || press!=0 || now()-last>350) return;
        int p=++serial;
        press=p;
        socket.send("{\"type\":\"down\",\"press\":"+p+",\"beacon\":"+beacon+"}");
        new Thread(()->record(p),"PhoneMic").start();
    }
    @SuppressLint("MissingPermission")
    private void record(int p) {
        android.os.Process.setThreadPriority(android.os.Process.THREAD_PRIORITY_AUDIO);
        AudioRecord mic=null;
        try {
            int channel=AudioFormat.CHANNEL_IN_MONO,format=AudioFormat.ENCODING_PCM_16BIT;
            int min=AudioRecord.getMinBufferSize(48000,channel,format);
            if (min<=0) throw new IllegalStateException();
            mic=new AudioRecord(MediaRecorder.AudioSource.VOICE_RECOGNITION,48000,channel,format,Math.max(min,3840));
            if (press!=p || closed) return;
            mic.startRecording();
            if (mic.getRecordingState()!=AudioRecord.RECORDSTATE_RECORDING) throw new IllegalStateException();
            byte[] bytes=new byte[972];
            ByteBuffer header=ByteBuffer.wrap(bytes);
            int seq=0;
            while(!closed && press==p) {
                int n=mic.read(bytes,12,960,AudioRecord.READ_BLOCKING);
                if (n<=0) throw new IllegalStateException();
                if (n!=960 || socket.queueSize()>4096 || now()-last>350) continue;
                header.position(0);header.putInt(p).putInt(seq++).putInt(beacon);
                synchronized(this) {
                    if (press==p && !closed) socket.send(ByteString.of(bytes));
                }
            }
        } catch (RuntimeException ex) {
            if (p==press) {release();ui.audioError();}
        } finally {
            if (mic!=null) mic.release();
        }
    }
    synchronized void release() {
        int old=press;press=0;
        if (old!=0) socket.send("{\"type\":\"up\",\"press\":"+old+"}");
    }
    @Override public synchronized void fail(String reason) {
        if (closed) return;
        closed=true;
        release();
        timer.shutdownNow();
        decoder.close();
        if (socket!=null) {
            socket.send("{\"type\":\"close\"}");
            socket.close(1000,null);
        }
        ui.finish(reason);
    }
}
