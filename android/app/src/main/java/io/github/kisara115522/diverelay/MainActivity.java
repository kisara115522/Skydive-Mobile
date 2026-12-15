package io.github.kisara115522.diverelay;

import android.Manifest;
import android.app.Activity;
import android.content.pm.ActivityInfo;
import android.content.pm.PackageManager;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.os.*;
import android.text.InputType;
import android.view.*;
import android.view.inputmethod.InputMethodManager;
import android.widget.*;
import com.google.mlkit.vision.codescanner.GmsBarcodeScanning;
import java.util.Locale;

public final class MainActivity extends Activity {
    static final int MINT=0xff83f1c6, DARK=0xff0b1113, WHITE=0xfff2f8fa, DIM=0xff99afb6;
    static final int MATCH=-1, WRAP=-2;
    final Handler ui=new Handler(Looper.getMainLooper());
    FrameLayout root;
    LinearLayout home,top,bottom;
    SurfaceView surface;
    EditText address;
    TextView help,status,details,talk,rotate,modeText;
    Link link;
    int width=16,height=10;
    boolean chrome=true,pressed,live;
    int screenId;
    double x=.5,y=.5,z=1;
    long lastView;
    String audio="off";
    final Runnable hide=()->{if(link!=null&&!pressed&&wide())bars(false);};
    final Runnable finalView=()->{if(link!=null) link.view(x,y,z);};

    int dp(int v){return Math.round(v*getResources().getDisplayMetrics().density);}
    boolean wide(){return root.getWidth()>root.getHeight();}
    GradientDrawable bg(int color,int r) {
        GradientDrawable d=new GradientDrawable();
        d.setColor(color);d.setCornerRadius(dp(r));return d;
    }
    LinearLayout box(boolean column) {
        LinearLayout l=new LinearLayout(this);
        l.setGravity(Gravity.CENTER_VERTICAL);
        l.setOrientation(column?LinearLayout.VERTICAL:LinearLayout.HORIZONTAL);
        return l;
    }
    TextView text(String label,int sp,int color,boolean bold) {
        TextView v=new TextView(this);
        v.setText(label);v.setTextColor(color);v.setTextSize(sp);
        v.setTypeface(Typeface.create(bold?"sans-serif-medium":"sans-serif",Typeface.NORMAL));
        v.setIncludeFontPadding(false);
        return v;
    }
    TextView button(String label,boolean main,View.OnClickListener action) {
        TextView b=text(label,main?16:14,main?DARK:WHITE,true);
        b.setGravity(Gravity.CENTER);
        b.setBackground(bg(main?MINT:0xee243034,14));
        b.setPadding(dp(14),dp(10),dp(14),dp(10));
        b.setMinHeight(dp(main?54:44));
        b.setOnClickListener(action);
        b.setFocusable(true);
        return b;
    }
    LinearLayout.LayoutParams lp(int w,int h,int top) {
        var p=new LinearLayout.LayoutParams(w,h);p.topMargin=dp(top);return p;
    }
    void gap(LinearLayout l,int size) {l.addView(new Space(this),dp(size),1);}
    void grow(LinearLayout l,View v) {l.addView(v,new LinearLayout.LayoutParams(0,WRAP,1));}
    void toast(String msg){Toast.makeText(this,msg,Toast.LENGTH_SHORT).show();}

    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        root=new FrameLayout(this);
        root.setBackgroundColor(Color.BLACK);
        root.addOnLayoutChangeListener((v,l,t,r,b,ol,ot,or,ob)->{
            if(live && (r-l!=or-ol || b-t!=ob-ot)){
                layoutVideo();
                bars(true);
            }
        });
        setContentView(root);
        showHome("");
    }
    void immersive(boolean enabled) {
        if(Build.VERSION.SDK_INT>=30) {
            WindowInsetsController c=getWindow().getInsetsController();
            if(c==null)return;
            c.setSystemBarsBehavior(WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
            if(enabled)c.hide(WindowInsets.Type.systemBars());else c.show(WindowInsets.Type.systemBars());
        } else {
            root.setSystemUiVisibility(enabled?View.SYSTEM_UI_FLAG_HIDE_NAVIGATION|
                View.SYSTEM_UI_FLAG_FULLSCREEN|View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY:0);
        }
    }
    void showHome(String error) {
        ++screenId;
        live=false;pressed=false;audio="off";width=16;height=10;
        ui.removeCallbacks(hide);ui.removeCallbacks(finalView);
        getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED);
        immersive(false);
        root.removeAllViews();
        root.setBackgroundColor(DARK);
        ScrollView scroll=new ScrollView(this);
        scroll.setFillViewport(true);
        root.addView(scroll,MATCH,MATCH);
        home=box(true);home.setPadding(dp(25),dp(58),dp(25),dp(44));
        scroll.addView(home,MATCH,WRAP);
        LinearLayout brand=box(false);
        ImageView mark=new ImageView(this);mark.setImageResource(R.drawable.icon);
        brand.addView(mark,dp(40),dp(40));gap(brand,10);
        brand.addView(text("DiveRelay",22,WHITE,true));home.addView(brand);
        home.addView(text("SKYDIVE   /   ANDROID",12,MINT,true),lp(MATCH,WRAP,48));
        home.addView(text("连接你的 Mac",34,WHITE,true),lp(MATCH,WRAP,10));
        home.addView(text("扫描 Mac 上的一次性二维码，或粘贴完整配对链接。连接后按住说话。",15,DIM,false),lp(MATCH,WRAP,12));
        home.addView(button("扫描配对码",true,v->scan()),lp(MATCH,WRAP,32));
        address=new EditText(this);
        address.setHint("https://…/#配对码");
        address.setHintTextColor(0xff889899);address.setTextColor(WHITE);address.setTextSize(15);
        address.setSingleLine();address.setSaveEnabled(false);
        address.setInputType(InputType.TYPE_CLASS_TEXT|InputType.TYPE_TEXT_VARIATION_PASSWORD);
        address.setImportantForAutofill(View.IMPORTANT_FOR_AUTOFILL_NO);
        address.setBackground(bg(0xff172125,12));
        address.setPadding(dp(15),dp(15),dp(15),dp(15));
        home.addView(address,lp(MATCH,WRAP,22));
        home.addView(button("使用链接连接  ↗",false,v->connect(address.getText().toString())),lp(MATCH,dp(50),10));
        help=text(error.isEmpty()?"配对链接 5 分钟有效 · 请勿分享":error,13,error.isEmpty()?DIM:0xffffac93,false);
        home.addView(help,lp(MATCH,WRAP,18));
        TextView privacy=text("只有按住时才采集手机声音。断开串流后，请在 Mac 单独停止 Skydive 的监听与操作。",13,DIM,false);
        home.addView(privacy,lp(MATCH,WRAP,36));
    }

    void scan() {
        GmsBarcodeScanning.getClient(this).startScan()
            .addOnSuccessListener(code->{if(code.getRawValue()!=null)connect(code.getRawValue());})
            .addOnFailureListener(e->help.setText("扫码服务不可用，请粘贴完整链接。"));
    }
    void connect(String raw) {
        if(link!=null || live || isFinishing())return;
        if(raw.isBlank()){help.setText("请先粘贴 Mac 生成的配对链接");return;}
        getSystemService(InputMethodManager.class).hideSoftInputFromWindow(address.getWindowToken(),0);
        address.getText().clear();
        live=true;
        int generation=++screenId;
        root.removeAllViews();root.setBackgroundColor(Color.BLACK);
        immersive(true);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        surface=new SurfaceView(this);
        root.addView(surface,new FrameLayout.LayoutParams(MATCH,MATCH,Gravity.CENTER));
        surface.getHolder().addCallback(new SurfaceHolder.Callback(){
            public void surfaceCreated(SurfaceHolder holder){
                if(screenId!=generation || link!=null) return;
                try {link=new Link(raw,holder.getSurface(),new Listener(generation));}
                catch(RuntimeException e){ui.post(()->{if(screenId==generation)showHome("链接无效，请复制完整的 HTTPS 配对链接。");});}
            }
            public void surfaceChanged(SurfaceHolder h,int fmt,int w,int hgt){}
            public void surfaceDestroyed(SurfaceHolder h){if(screenId==generation)disconnect("画面已关闭");}
        });
        top=box(false);
        top.setBackground(bg(0xb6131b1e,18));
        top.setPadding(dp(10),dp(6),dp(6),dp(6));
        status=text("连接中…",14,MINT,true);
        grow(top,status);
        rotate=button("横屏",false,v->{
            setRequestedOrientation(wide()?ActivityInfo.SCREEN_ORIENTATION_PORTRAIT:ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE);
            bars(true);
        });
        rotate.setOnLongClickListener(v->{setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED);toast("已跟随系统旋转");return true;});
        top.addView(button("自动",false,v->{
            setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED);
            bars(true);
        }));gap(top,5);
        top.addView(rotate);gap(top,6);
        TextView leave=button("断开",false,v->disconnect("已结束串流。请在 Mac 确认 Skydive 已停止。"));
        leave.setTextColor(0xffffb19b);top.addView(leave);
        var t=new FrameLayout.LayoutParams(MATCH,WRAP,Gravity.TOP);
        t.setMargins(dp(14),dp(22),dp(14),0);root.addView(top,t);
        bottom=box(false);bottom.setPadding(dp(8),dp(8),dp(8),dp(8));
        bottom.setBackground(bg(0xcc111a1d,18));
        LinearLayout meta=box(true);
        modeText=text("等待画面",13,WHITE,true);details=text("H.264",11,DIM,false);
        meta.addView(modeText);meta.addView(details,lp(MATCH,WRAP,5));
        grow(bottom,meta);
        bottom.addView(button("全景",false,v->{setView(.5,.5,1);bars(true);}));
        gap(bottom,8);
        talk=button("按住说话",true,v->{});
        talk.setEnabled(false);talk.setAlpha(.5f);
        talk.setOnTouchListener((v,e)->{
            switch(e.getActionMasked()){
                case MotionEvent.ACTION_DOWN:
                    if(checkSelfPermission(Manifest.permission.RECORD_AUDIO)!=PackageManager.PERMISSION_GRANTED){
                        requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO},60);return true;
                    }
                    if(link!=null){pressed=true;ui.removeCallbacks(hide);link.down();talk.setBackground(bg(0xffffa186,14));}
                    break;
                case MotionEvent.ACTION_UP:case MotionEvent.ACTION_CANCEL:case MotionEvent.ACTION_POINTER_DOWN:release();break;
            }
            return true;
        });
        bottom.addView(talk,dp(118),dp(56));
        var b=new FrameLayout.LayoutParams(MATCH,WRAP,Gravity.BOTTOM);
        b.setMargins(dp(14),0,dp(14),dp(24));root.addView(bottom,b);
        x=y=.5;z=1;chrome=true;
        gestures();
        root.post(this::layoutVideo);
    }

    final class Listener implements Link.UI {
        final int generation;
        Listener(int id){generation=id;}
        void post(Runnable action){ui.post(()->{if(generation==screenId)action.run();});}
        public void size(int w,int h){
            post(()->{width=w;height=h;layoutVideo();bars(true);});
        }
        public void finish(String reason){post(()->{link=null;showHome(reason);});}
        public void rect(double cx,double cy,double zoom){post(()->{
            if(Link.now()-lastView>60){x=cx;y=cy;z=zoom;}
        });}
        public void audioError(){post(()->{release();toast("音频未送达，请检查权限或连接");});}
        public void status(String mode,int fps,int level,boolean active) {
            post(()->{
                audio=mode;
                boolean enabled=!mode.equals("off");
                status.setText("●  "+(active?"正在送音":mode.equals("meter")?"仅测音":enabled?"BlackHole":"仅观看"));
                modeText.setText(active?"电平  "+(level*100/32768)+"%":width+" × "+height);
                details.setText(String.format(Locale.ROOT,"%d fps   ·   %.1f×",fps,z));
                talk.setEnabled(enabled);talk.setAlpha(enabled?1:.5f);
                talk.setText(!enabled?"仅观看":pressed?"松开停止":mode.equals("meter")?"按住测音":"按住说话");
            });
        }
    }
    void release() {
        if (link!=null) link.release();
        if(pressed){pressed=false;talk.setBackground(bg(MINT,14));bars(true);}
    }
    void bars(boolean visible){
        chrome=visible;
        ui.removeCallbacks(hide);
        top.setVisibility(visible?View.VISIBLE:View.GONE);
        bottom.setVisibility(visible?View.VISIBLE:View.GONE);
        if(visible && !pressed && wide())ui.postDelayed(hide,4300);
    }
    void disconnect(String reason){if(link!=null)link.fail(reason);}
    void layoutVideo(){
        if(!live || root.getWidth()==0 || root.getHeight()==0 || surface==null || width<1 || height<1)return;
        double s=Math.min(root.getWidth()/(double)width,root.getHeight()/(double)height);
        FrameLayout.LayoutParams p=new FrameLayout.LayoutParams((int)(width*s),(int)(height*s),Gravity.CENTER);
        surface.setLayoutParams(p);
        rotate.setText(wide()?"竖屏":"横屏");
        int inset=dp(wide()?42:14);
        for(View bar:new View[]{top,bottom}){
            FrameLayout.LayoutParams q=(FrameLayout.LayoutParams)bar.getLayoutParams();
            q.leftMargin=q.rightMargin=inset;bar.setLayoutParams(q);
        }
    }
    @Override public void onConfigurationChanged(android.content.res.Configuration c){
        super.onConfigurationChanged(c);
        if(live) {release();root.post(()->{if(live){layoutVideo();bars(true);}});}
    }
    void setView(double cx,double cy,double scale) {
        if(link==null)return;
        z=Math.max(1,Math.min(scale,4));
        double edge=.5/z;
        x=Math.max(edge,Math.min(1-edge,cx));y=Math.max(edge,Math.min(1-edge,cy));
        long now=Link.now();ui.removeCallbacks(finalView);
        if (now-lastView>=105) {lastView=now;link.view(x,y,z);}
        else ui.postDelayed(finalView,115);
    }
    void gestures(){
        var zoom=new ScaleGestureDetector(this,new ScaleGestureDetector.SimpleOnScaleGestureListener(){
            @Override public boolean onScale(ScaleGestureDetector d) {
                double dz=Math.max(1,Math.min(4,z*d.getScaleFactor()));
                double dx=(d.getFocusX()-root.getWidth()/2.)/surface.getWidth();
                double dy=(d.getFocusY()-root.getHeight()/2.)/surface.getHeight();
                setView(x+dx*(1/z-1/dz),y+dy*(1/z-1/dz),dz);
                return true;
            }
        });
        zoom.setQuickScaleEnabled(false);
        var g=new GestureDetector(this,new GestureDetector.SimpleOnGestureListener(){
            public boolean onDown(MotionEvent e){return true;}
            public boolean onSingleTapConfirmed(MotionEvent e){if(live)bars(!chrome);return true;}
            public boolean onDoubleTap(MotionEvent e) {
                if(z>1.05)setView(.5,.5,1);
                else setView(.5+(e.getX()-root.getWidth()/2.)/surface.getWidth(),
                     .5+(e.getY()-root.getHeight()/2.)/surface.getHeight(),2);
                return true;
            }
            public boolean onScroll(MotionEvent a,MotionEvent b,float dx,float dy){
                if(!zoom.isInProgress() && z>1) setView(x+dx/(surface.getWidth()*z),y+dy/(surface.getHeight()*z),z);
                return true;
            }
        });
        root.setOnTouchListener((v,e)->{
            if(!live)return false;
            zoom.onTouchEvent(e);g.onTouchEvent(e);return true;
        });
    }
    @Override public void onWindowFocusChanged(boolean focus){
        super.onWindowFocusChanged(focus);
        if(!focus)release();else if(live)immersive(true);
    }
    @Override protected void onPause(){release();super.onPause();}
    @Override protected void onStop(){disconnect("应用已退到后台，请重新配对。");super.onStop();}
    @Override protected void onDestroy(){screenId++;disconnect("已断开");super.onDestroy();}
    @Override public void onBackPressed(){if(live)disconnect("已断开");else super.onBackPressed();}
}
