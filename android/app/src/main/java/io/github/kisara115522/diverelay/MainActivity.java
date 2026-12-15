package io.github.kisara115522.diverelay;

import static io.github.kisara115522.diverelay.Language.tr;

import android.Manifest;
import android.content.Intent;
import android.provider.MediaStore;
import android.app.Activity;
import android.content.pm.ActivityInfo;
import android.content.pm.PackageManager;
import android.graphics.*;
import android.graphics.drawable.GradientDrawable;
import android.os.*;
import android.text.InputType;
import android.view.*;
import android.widget.*;
import com.google.mlkit.vision.codescanner.GmsBarcodeScanning;
import java.util.Locale;

public final class MainActivity extends Activity {
    static final int MINT=0xff83f1c6, DARK=0xff0b1113, WHITE=0xfff2f8fa, DIM=0xff99afb6;
    static final int MATCH=-1, WRAP=-2;
    final Handler ui=new Handler(Looper.getMainLooper());
    FrameLayout root;
    LinearLayout home,top,bottom,actions;
    ScrollView landing;
    TextView connectButton;
    boolean connecting,homeKnown,homeLocked;
    SurfaceView surface;
    FrameLayout offline;
    TextView reconnectButton,returnHome,connectionIssue;
    TextView help,status,details,talk,rotate,modeText,operate;
    boolean controlling;
    Link link;
    MacLoginDialog desktop;
    String verifiedOrigin,verifiedPeer;
    long lockedAt;
    int width=16,height=10;
    boolean chrome=true,live,floating;
    int heldPress;
    int screenId,retries;
    boolean foreground,wantsConnection;
    final RemoteLogin.ReturnCheck loginReturn=new RemoteLogin.ReturnCheck();
    boolean lockNotice;
    boolean loginRequested;
    boolean checkOnce;
    Boolean screenSharing,tailnet;
    final Runnable retry=()->{if(wantsConnection && foreground && !live && !connecting)connect(null);};
    void cancelRetry(){wantsConnection=false;retries=0;ui.removeCallbacks(retry);}
    void scheduleRetry(){
        if(!foreground || !wantsConnection || live || connecting || retries>=5 || Pairing.saved(this).isEmpty())return;
        ui.removeCallbacks(retry);
        int delay=Math.min(16,1<<retries++);
        help.setText(tr("等待 ")+delay+tr(" 秒后重连 · 点此取消"));
        help.setOnClickListener(v->{cancelRetry();showHome(tr("已取消重连"));});
        ui.postDelayed(retry,delay*1000L);
    }
    double x=.5,y=.5,z=1;
    long lastView;
    String audio="off";
    final Runnable hide=()->{if(live&&link!=null&&heldPress==0&&wide())bars(false);};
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
        b.setMaxLines(1);
        b.setAutoSizeTextTypeUniformWithConfiguration(11,main?16:14,1,android.util.TypedValue.COMPLEX_UNIT_SP);
        var ripple=new android.graphics.drawable.RippleDrawable(
            android.content.res.ColorStateList.valueOf(main?0x33112a22:0x22ffffff),bg(main?MINT:0xee20292d,16),null);
        b.setBackground(ripple);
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
        Language.initialize(this);
        getWindow().setNavigationBarColor(DARK);
        root=new FrameLayout(this);
        root.setBackgroundColor(Color.BLACK);
        root.addOnLayoutChangeListener((v,l,t,r,b,ol,ot,or,ob)->{
            if(live && (r-l!=or-ol || b-t!=ob-ot)){
                layoutVideo();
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
        loginRequested=false;live=false;heldPress=0;controlling=false;audio="off";width=16;height=10;
        ui.removeCallbacks(hide);ui.removeCallbacks(finalView);
        getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_PORTRAIT);
        immersive(false);
        boolean known=!Pairing.saved(this).isEmpty();
        boolean reuse=offline==null && connecting && homeKnown==known && !homeLocked && !lockNotice;
        offline=null;
        connecting=false;
        if(surface!=null){root.removeView(surface);surface=null;}
        root.setOnTouchListener(null);
        if(reuse) {
            setConnecting(false);
            help.setText(error);
            help.setTextColor(0xffffad98);
            return;
        }
        root.removeAllViews();
        root.setBackgroundColor(DARK);
        homeKnown=known;
        homeLocked=lockNotice;
        landing=new ScrollView(this);
        landing.setFillViewport(true);
        landing.setBackgroundColor(DARK);
        root.addView(landing,MATCH,MATCH);
        if(known)getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_SECURE);
        home=box(true);
        home.setGravity(Gravity.CENTER_HORIZONTAL);
        home.setPadding(dp(26),dp(40),dp(26),dp(28));
        landing.addView(home,MATCH,WRAP);
        LinearLayout brand=box(false);
        ImageView mark=new ImageView(this);
        mark.setImageResource(R.drawable.icon);
        brand.addView(mark,dp(34),dp(34));gap(brand,10);
        brand.addView(text("Skydive Mobile",19,WHITE,true));home.addView(brand,lp(WRAP,WRAP,12));
        home.addView(new Space(this),new LinearLayout.LayoutParams(1,dp(10),1));
        if(lockNotice && known) {
            ImageView lock=new ImageView(this);
            lock.setImageResource(R.drawable.lock);
            home.addView(lock,lp(dp(112),dp(112),0));
        } else home.addView(new DevicesView(this),lp(MATCH,dp(170),0));
        TextView title=text(known?(lockNotice?tr("Mac 已锁定"):tr("你的 Mac")):tr("连接你的 Mac"),30,WHITE,true);
        home.addView(title,lp(WRAP,WRAP,10));
        TextView line=text(known?java.net.URI.create(Pairing.saved(this)).getHost():tr("扫描 Mac 上的二维码，只需配对一次"),15,known?MINT:DIM,false);
        line.setGravity(Gravity.CENTER);
        home.addView(line,lp(MATCH,WRAP,10));
        if(lockNotice && known) {
            String guidance=Boolean.FALSE.equals(screenSharing) ?
                tr("未检测到系统屏幕共享。请先在 Mac 上开启，仅允许自己的账户。") :
                screenSharing==null ? tr("请点「检查并重连」，重新获取 Mac 状态。") :
                !Boolean.TRUE.equals(tailnet) ? tr("内置登录需要在 Mac 选择「外出 · Tailscale」并重新配对。") :
                verifiedOrigin==null ? tr("登录会话已结束。请点「检查并重连」确认 Mac 当前状态。") :
                verifiedPeer==null || verifiedPeer.isEmpty() ? tr("请更新 Mac 主机并确认 Tailscale 已连接，再点「检查并重连」。") :
                tr("画面与语音已暂停。登录正在运行 Skydive 的 Mac 用户后，可切回高清。");
            TextView state=text(guidance,15,WHITE,false);
            state.setGravity(Gravity.CENTER);
            home.addView(state,lp(MATCH,WRAP,18));
        }
        home.addView(new Space(this),new LinearLayout.LayoutParams(1,dp(22),1.3f));
        actions=box(true);
        int panelWidth=Math.min(dp(390),getResources().getDisplayMetrics().widthPixels-dp(56));
        home.addView(actions,lp(Math.max(dp(200),panelWidth),WRAP,0));
        if(known) {
            boolean canLaunch=canSignIn();
            if(canLaunch)actions.addView(button(tr("在 App 内登录 Mac"),true,v->confirmLogin()),lp(MATCH,dp(56),0));
            connectButton=button(lockNotice?tr("检查并重连"):tr("连接 Mac"),!canLaunch,v->{
                if(connecting){cancelConnect();return;}
                cancelRetry();checkOnce=lockNotice;connect(null);
            });
            actions.addView(connectButton,lp(MATCH,dp(56),canLaunch?12:0));
            LinearLayout row=box(false);
            grow(row,button(canLaunch && hasViewer()?tr("其他查看器"):lockNotice?tr("登录设置"):tr("远程登录"),false,v->{
                if(lockNotice)loginGuide();else requestLogin();
            }));gap(row,10);
            grow(row,button(tr("管理配对"),false,v->manage()));
            actions.addView(row,lp(MATCH,dp(52),12));
        } else {
            connectButton=button(tr("扫描配对码"),true,v->{if(connecting)cancelConnect();else scan();});
            actions.addView(connectButton,lp(MATCH,dp(56),0));
            LinearLayout row=box(false);
            grow(row,button(tr("从相册识别"),false,v->pickImage()));gap(row,10);
            grow(row,button(tr("粘贴链接"),false,v->pasteLink()));
            actions.addView(row,lp(MATCH,dp(52),12));
        }
        help=text(error.isEmpty()?(lockNotice?tr("解锁后再连接 · 麦克风保持关闭"):tr("仅在按住时发送语音")):error,13,error.isEmpty()?DIM:0xffffad98,false);
        help.setGravity(Gravity.CENTER);
        help.setMinHeight(dp(42));
        home.addView(help,lp(MATCH,WRAP,10));
        TextView language=button(Language.english()?"Language · EN":"语言 · 中文",false,v->chooseLanguage());
        language.setTextSize(13);
        language.setTextColor(MINT);
        language.setBackgroundColor(Color.TRANSPARENT);
        home.addView(language,lp(WRAP,dp(44),0));
        actions.addView(button(tr("图文教程"),false,v->{
            cancelRetry();
            try {new SetupGuide(this).open();}
            catch(Exception e){toast(tr("请在 Mac 打开「新手引导」"));}
        }),lp(MATCH,dp(46),12));
    }

    void chooseLanguage(){
        if(live || connecting || desktop!=null)return;
        cancelRetry();
        String[] values={"system","zh","en"};
        int current=java.util.Arrays.asList(values).indexOf(Language.selection(this));
        new android.app.AlertDialog.Builder(this).setTitle(tr("选择语言"))
            .setSingleChoiceItems(new String[]{tr("跟随系统"),"简体中文","English"},current,(dialog,index)->{
                dialog.dismiss();
                if(live || connecting || desktop!=null)return;
                Language.select(this,values[index]);
                showHome("");
            }).setNegativeButton(tr("取消"),null).show();
    }

    void setConnecting(boolean pending){
        connectButton.setText(pending?tr("取消连接"):homeKnown?(homeLocked?tr("检查并重连"):tr("连接 Mac")):tr("扫描配对码"));
        for(int i=0;i<actions.getChildCount();i++){
            View child=actions.getChildAt(i);
            if(child==connectButton)continue;
            child.setEnabled(!pending);
            child.setAlpha(pending ? .5f : 1f);
            if(child instanceof LinearLayout row) {
                for(int j=0;j<row.getChildCount();j++)row.getChildAt(j).setEnabled(!pending);
            }
        }
        help.setOnClickListener(null);
        help.setClickable(false);
        if(pending){help.setText(tr("正在连接 Mac，等待画面…"));help.setTextColor(MINT);}
    }

    void cancelConnect(){
        cancelRetry();
        if(link!=null){link.fail(tr("已取消连接"));link=null;}
        showHome(tr("已取消连接"));
    }

    void requestLogin(){
        if(!foreground || live || link!=null || connecting || desktop!=null)return;
        cancelRetry();
        if(RemoteLogin.host(Pairing.saved(this),null)==null){loginGuide();return;}
        checkOnce=true;loginRequested=true;connect(null);
        if(connecting)help.setText(tr("正在检查 Mac，已解锁时直接进入桌面…"));
        else loginRequested=false;
    }

    boolean canSignIn(){
        return foreground && lockNotice && Boolean.TRUE.equals(screenSharing)
            && Boolean.TRUE.equals(tailnet) && verifiedOrigin!=null && verifiedPeer!=null && !verifiedPeer.isEmpty()
            && verifiedOrigin.equals(Pairing.saved(this)) && Link.now()-lockedAt<120000
            && RemoteLogin.host(verifiedOrigin,true)!=null;
    }
    void confirmLogin(){
        cancelRetry();
        if(!canSignIn()){requestLogin();return;}
        String origin=verifiedOrigin;
        new android.app.AlertDialog.Builder(this)
            .setTitle(tr("连接 Mac 屏幕共享"))
            .setMessage(RemoteLogin.host(origin,true)+tr("\n\n请确认这是你自己的 Mac。登录组件通过 Tailscale 直连此主机，仅本次使用密码。解锁后自动切回高清。断开或切到后台可能使 Mac 重新锁屏。"))
            .setPositiveButton(tr("继续"),(d,i)->{
                if(!canSignIn() || !origin.equals(verifiedOrigin) || desktop!=null){
                    toast(tr("状态已变化，请重新检查 Mac"));return;
                }
                try{
                    desktop=new MacLoginDialog(this,origin,verifiedPeer,new MacLoginDialog.Events(){
                        public void checkDesktop(){
                            if(!foreground || !origin.equals(Pairing.saved(MainActivity.this))) {
                                endLogin();return;
                            }
                            cancelRetry();checkOnce=true;
                            connect(null);
                        }
                        public void ended(String reason){
                            desktop=null;verifiedOrigin=verifiedPeer=null;cancelRetry();
                            if(link!=null)link.fail(reason);
                            else showHome(reason);
                        }
                    });
                    desktop.open();
                }catch(RuntimeException e){endLogin();toast(tr("登录组件不可用，请更新 Android System WebView 或使用其他查看器。"));}
            })
            .setNegativeButton(tr("取消"),null).show();
    }
    void endLogin(){
        if(desktop!=null){desktop.close();desktop=null;verifiedOrigin=verifiedPeer=null;}
    }

    void loginGuide() {
        cancelRetry();
        String saved=Pairing.saved(this);
        String host=RemoteLogin.host(saved,tailnet);
        boolean available=host!=null && Boolean.TRUE.equals(screenSharing) && hasViewer();
        String info=tr("在 Mac 打开「系统设置 → 通用 → 共享 → 屏幕共享」，仅允许自己的账号。")
            +tr("\n\n请先检查 Mac 状态。锁屏时使用内置登录，已解锁时直接进入桌面。");
        if(host==null)info+=tr("\n\n外出连接需要先在 Mac 旁通过 Tailscale 配对。");
        else info+="\n\n"+host+"  ·  5900";
        android.app.AlertDialog.Builder guide=new android.app.AlertDialog.Builder(this)
            .setTitle(available?tr("使用远程桌面登录"):tr("远程登录准备")).setMessage(info)
            .setNegativeButton(tr("关闭"),null);
        if(host!=null)guide.setNeutralButton(tr("复制地址"),(d,i)->{
            getSystemService(android.content.ClipboardManager.class)
                .setPrimaryClip(android.content.ClipData.newPlainText("Mac",host));
        });
        if(available)guide.setPositiveButton(tr("选择应用"),(d,i)->openViewer(saved));
        else if(host!=null)guide.setPositiveButton(canSignIn()?tr("在 App 内登录"):tr("检查并重连"),(d,i)->{
            if(canSignIn())confirmLogin();else requestLogin();
        });
        guide.show();
    }
    private static final String[] VIEWERS={"com.gaurav.avnc","com.iiordanov.freebVNC","com.iiordanov.bVNC"};
    boolean hasViewer(){
        for(String name:VIEWERS)if(getPackageManager().getLaunchIntentForPackage(name)!=null)return true;
        return false;
    }
    void openViewer(String origin){
        String destination=RemoteLogin.viewerAddress(origin,tailnet);
        if(destination==null || !origin.equals(Pairing.saved(this)))return;
        String[] packages=VIEWERS;
        var names=new java.util.ArrayList<String>();
        var targets=new java.util.ArrayList<Intent>();
        for(String name:packages){
            Intent view=new Intent(Intent.ACTION_VIEW,android.net.Uri.parse(destination)).setPackage(name);
            if(view.resolveActivity(getPackageManager())==null)
                view=getPackageManager().getLaunchIntentForPackage(name);
            if(view==null)continue;
            targets.add(view);
            names.add((name.equals(packages[0])?"AVNC":name.equals(packages[1])?"bVNC":"bVNC Pro")+
                      (view.getData()==null?tr(" · 手动选择 Mac"):""));
        }
        if(targets.isEmpty()){
            new android.app.AlertDialog.Builder(this).setTitle(tr("未找到兼容的查看器"))
                .setMessage(tr("可自行安装支持 Mac 用户认证的可信远程桌面应用。已有其他应用时，复制地址后手动连接。"))
                .setPositiveButton(tr("复制 Mac 地址"),(d,i)->getSystemService(android.content.ClipboardManager.class)
                    .setPrimaryClip(android.content.ClipData.newPlainText("Mac",RemoteLogin.host(origin,tailnet))))
                .setNegativeButton(tr("关闭"),null).show();
            return;
        }
        new android.app.AlertDialog.Builder(this).setTitle(tr("选择你信任的查看器"))
            .setItems(names.toArray(new String[0]),(d,i)->{
                if(!origin.equals(Pairing.saved(this)))return;
                loginReturn.opening(origin);
                try {startActivity(targets.get(i));}
                catch(android.content.ActivityNotFoundException|SecurityException ex){
                    loginReturn.cancel();toast(tr("无法打开查看器，请复制地址手动连接"));
                }
            }).setNegativeButton(tr("取消"),null).show();
    }

    void manage(){
        cancelRetry();
        endLogin();
        new android.app.AlertDialog.Builder(this).setTitle(tr("管理配对"))
            .setItems(new String[]{tr("扫描新配对码"),tr("从相册识别"),tr("粘贴新配对链接"),tr("忘记此 Mac")},(d,i)->{
                if(i==0)scan();
                if(i==1)pickImage();
                if(i==2)pasteLink();
                if(i==3)new android.app.AlertDialog.Builder(this)
                    .setMessage(tr("忘记后，需要在电脑旁重新扫码。"))
                    .setPositiveButton(tr("忘记"),(dialog,k)->{Pairing.forget(this);loginReturn.cancel();lockNotice=false;screenSharing=null;tailnet=null;showHome(tr("已忘记 Mac"));})
                    .setNegativeButton(tr("取消"),null).show();
            }).show();
    }
    void pasteLink(){
        var clip=getSystemService(android.content.ClipboardManager.class).getPrimaryClip();
        CharSequence value=clip!=null && clip.getItemCount()>0 ? clip.getItemAt(0).getText():null;
        if(value==null || value.length()>2048){help.setText(tr("请先复制 Mac 上的配对链接"));return;}
        confirmHost(value.toString());
    }
    void confirmHost(String raw){
        if(isFinishing() || isDestroyed() || connecting || live)return;
        try{
            String address=new Pairing(this,raw).origin;
            new android.app.AlertDialog.Builder(this).setTitle(tr("确认 Mac 地址"))
                .setMessage(address+"\n"+(homeKnown?tr("连接成功后将替换已配对的 Mac。"):tr("确认这是你自己 Mac 上的地址。")))
                .setPositiveButton(tr("连接"),(d,i)->connect(raw))
                .setNegativeButton(tr("取消"),null).show();
        }catch(RuntimeException e){help.setText(tr("请使用 Mac 主机生成的完整配对链接"));}
    }

    private static final int PICK_IMAGE=128;
    void pickImage() {
        Intent choose=new Intent(Build.VERSION.SDK_INT>=33 ? MediaStore.ACTION_PICK_IMAGES : Intent.ACTION_OPEN_DOCUMENT);
        choose.setType("image/*");
        if(choose.resolveActivity(getPackageManager())==null) {
            choose=new Intent(Intent.ACTION_OPEN_DOCUMENT).setType("image/*");
        }
        try {startActivityForResult(choose,PICK_IMAGE);}
        catch(android.content.ActivityNotFoundException ex){help.setText(tr("未找到照片选择器，请粘贴链接。"));}
    }
    @Override protected void onActivityResult(int code,int result,Intent data) {
        super.onActivityResult(code,result,data);
        if(code!=PICK_IMAGE || result!=RESULT_OK || data==null || live)return;
        int generation=screenId;
        help.setText(tr("正在本机识别…"));
        new Thread(()->{
            try {
                String text=Gallery.read(getContentResolver(),data.getData());
                var uri=java.net.URI.create(text);
                if(uri.getHost()==null || uri.getRawUserInfo()!=null ||
                   !("https".equals(uri.getScheme()) ||
                    ("http".equals(uri.getScheme()) && "127.0.0.1".equals(uri.getHost()))))
                    throw new IllegalArgumentException();
                ui.post(()->{
                    if(isFinishing() || isDestroyed() || generation!=screenId)return;
                    help.setText(tr("仅在按住时发送语音"));
                    confirmHost(text);
                });
            } catch (Exception ex) {
                ui.post(()->{if(generation==screenId)help.setText(tr("请选一张只含一个清晰配对码的图片"));});
            }
        },"Local QR").start();
    }

    void scan() {
        GmsBarcodeScanning.getClient(this).startScan()
            .addOnSuccessListener(code->{if(code.getRawValue()!=null)confirmHost(code.getRawValue());})
            .addOnFailureListener(e->{
                if(isFinishing() || isDestroyed() || connecting || live)return;
                new android.app.AlertDialog.Builder(this).setTitle(tr("换种方式配对"))
                    .setMessage(tr("扫码需要 Google Play 服务。也可以选一张 Mac 配对码截图，或粘贴配对链接。"))
                    .setPositiveButton(tr("从相册识别"),(d,i)->pickImage())
                    .setNeutralButton(tr("粘贴链接"),(d,i)->pasteLink())
                    .setNegativeButton(tr("取消"),null).show();
            });
    }
    @Override public void onRequestPermissionsResult(int code,String[] permissions,int[] results){
        super.onRequestPermissionsResult(code,permissions,results);
        if(code!=60 || !live || isFinishing() || isDestroyed())return;
        if(results.length>0 && results[0]==PackageManager.PERMISSION_GRANTED){
            toast(tr("麦克风已就绪，重新按住即可说话"));return;
        }
        new android.app.AlertDialog.Builder(this).setTitle(tr("开启手机麦克风"))
            .setMessage(tr("在「权限 → 麦克风」选择「仅在使用中允许」，回到画面后再按住说话。"))
            .setPositiveButton(tr("打开本机设置"),(d,i)->SetupGuide.openSettings(this))
            .setNegativeButton(tr("继续观看"),null).show();
    }
    void connect(String raw) {
        if(link!=null || live || connecting || isFinishing() || isDestroyed())return;
        if(raw!=null && raw.isBlank()){help.setText(tr("请先粘贴 Mac 生成的配对链接"));return;}
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        final Pairing pair;
        try{pair=new Pairing(this,raw);}catch(RuntimeException e){
            if(offline!=null)leavePlayer(tr("请重新配对这台 Mac"));else help.setText(tr("无效的配对链接"));
            return;
        }
        ui.removeCallbacks(retry);
        if(raw!=null)checkOnce=false;
        wantsConnection=raw==null && !checkOnce;
        connecting=true;
        int generation=++screenId;
        if(offline!=null){
            reconnectButton.setEnabled(false);
            reconnectButton.setText(tr("正在重连…"));
            connectionIssue.setText(tr("正在等待 Mac 画面"));
            try {link=new Link(pair,surface.getHolder().getSurface(),new Listener(generation));}
            catch(RuntimeException e){showOffline(tr("请确认主机在线后重试"));}
            return;
        }
        setConnecting(true);
        // Decode behind the opaque home screen. Keep it mounted across retries.
        surface=new SurfaceView(this);
        SurfaceView target=surface;
        root.addView(surface,0,new FrameLayout.LayoutParams(MATCH,MATCH,Gravity.CENTER));
        surface.getHolder().addCallback(new SurfaceHolder.Callback(){
            public void surfaceCreated(SurfaceHolder holder){
                if(screenId!=generation || link!=null) return;
                try {link=new Link(pair,holder.getSurface(),new Listener(generation));}
                catch(RuntimeException e){ui.post(()->{if(screenId==generation){endLogin();showHome(tr("无法连接，请检查配对信息。"));}});}
            }
            public void surfaceChanged(SurfaceHolder h,int fmt,int w,int hgt){}
            public void surfaceDestroyed(SurfaceHolder h){
                if(surface==target && link!=null)link.fail(tr("已暂停，返回后会自动重连。"));
            }
        });
    }

    void showPlayer(){
        connecting=false;
        live=true;
        if(offline!=null){
            root.removeView(offline);
            offline=null;
        }else{
            root.removeView(landing);
            setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED);
        }
        root.setBackgroundColor(Color.BLACK);
        immersive(true);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        top=box(false);
        top.setBackground(bg(0xb6131b1e,18));
        top.setPadding(dp(10),dp(6),dp(6),dp(6));
        status=text(tr("连接中…"),14,MINT,true);
        status.setOnClickListener(v->{
            Link current=link;
            if(current==null || !current.canControl())return;
            release();
            ui.removeCallbacks(hide);
            new android.app.AlertDialog.Builder(this).setTitle("Skydive")
                .setItems(new String[]{tr("打开 Skydive"),tr("开始监听"),tr("结束监听")},(dialog,index)->{
                    if(current==link)current.skydive(new String[]{"open","listen","end"}[index]);
                }).setOnDismissListener(d->{if(live)bars(true);}).show();
        });
        status.setGravity(Gravity.CENTER_VERTICAL);
        status.setMinHeight(dp(44));
        status.setSingleLine(true);
        status.setAutoSizeTextTypeUniformWithConfiguration(10,14,1,android.util.TypedValue.COMPLEX_UNIT_SP);
        grow(top,status);
        rotate=button(tr("横屏"),false,v->{
            setRequestedOrientation(wide()?ActivityInfo.SCREEN_ORIENTATION_PORTRAIT:ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE);
            bars(true);
        });
        rotate.setOnLongClickListener(v->{setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED);toast(tr("已跟随系统旋转"));return true;});
        top.addView(button(tr("自动"),false,v->{
            setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED);
            bars(true);
        }));gap(top,5);
        top.addView(rotate);gap(top,6);
        TextView leave=button(tr("断开"),false,v->requestDisconnect());
        leave.setTextColor(0xffffb19b);top.addView(leave);
        var t=new FrameLayout.LayoutParams(MATCH,WRAP,Gravity.TOP);
        t.setMargins(dp(14),dp(22),dp(14),0);root.addView(top,t);
        bottom=box(false);bottom.setPadding(dp(8),dp(8),dp(8),dp(8));
        bottom.setBackground(bg(0xcc111a1d,18));
        LinearLayout meta=box(true);
        modeText=text(tr("等待画面"),13,WHITE,true);details=text("H.264",11,DIM,false);
        meta.addView(modeText);meta.addView(details,lp(MATCH,WRAP,5));
        grow(bottom,meta);
        bottom.addView(button(tr("全景"),false,v->{setView(.5,.5,1);bars(true);}));
        gap(bottom,8);
        talk=button(tr("按住说话"),true,v->{});
        talk.setEnabled(false);talk.setAlpha(.5f);
        talk.setSingleLine(true);talk.setAutoSizeTextTypeWithDefaults(TextView.AUTO_SIZE_TEXT_TYPE_NONE);
        talk.setOnTouchListener((v,e)->{
            switch(e.getActionMasked()){
                case MotionEvent.ACTION_DOWN:
                    if(!v.isEnabled() || !live || link==null || !link.hasFrame())return true;
                    if(checkSelfPermission(Manifest.permission.RECORD_AUDIO)!=PackageManager.PERMISSION_GRANTED){
                        requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO},60);return true;
                    }
                    if(heldPress!=0)return true;
                    heldPress=link.down();
                    if(heldPress==0){toast(tr("连接还没就绪，请稍后再按住说话"));return true;}
                    ui.removeCallbacks(hide);styleTalk();
                    if(floating)bars(false);
                    break;
                case MotionEvent.ACTION_UP:case MotionEvent.ACTION_CANCEL:case MotionEvent.ACTION_POINTER_DOWN:release();break;
            }
            return true;
        });
        floating=false;
        bottom.addView(talk,dp(118),dp(56));
        var b=new FrameLayout.LayoutParams(MATCH,WRAP,Gravity.BOTTOM);
        b.setMargins(dp(14),0,dp(14),dp(24));root.addView(bottom,b);
        x=y=.5;z=1;chrome=true;
        operate=button(tr("操控"),false,v->{
            if(!controlling && (link==null || !link.canClick())){
                toast(tr("请在 Mac 主机「设置」允许已配对手机点击共享屏幕"));
                return;
            }
            release();
            setControl(!controlling);
            bars(!controlling);
        });
        var o=new FrameLayout.LayoutParams(WRAP,dp(44),Gravity.BOTTOM|Gravity.START);
        o.setMargins(dp(16),0,0,dp(104));
        root.addView(operate,o);
        gestures();
        layoutVideo();
    }

    final class Listener implements Link.UI {
        final int generation;
        Listener(int id){generation=id;}
        void post(Runnable action){ui.post(()->{if(generation==screenId)action.run();});}
        public void locked(Boolean sharing,Boolean privateNetwork,String verified,String peer){post(()->{
            boolean requested=loginRequested;
            loginRequested=false;
            verifiedPeer=peer;
            cancelRetry();link=null;
            lockNotice=true;screenSharing=sharing;tailnet=privateNetwork;
            lockedAt=Link.now();verifiedOrigin=verified;
            checkOnce=false;
            if (desktop!=null && (!desktop.checking() || !canSignIn() || !desktop.matches(verified,peer)))endLogin();
            showHome("");
            if(desktop!=null)desktop.showAgain(tr("Mac 仍处于锁屏状态，请在当前桌面完成登录。"));
            else if(requested && canSignIn())confirmLogin();
        });}
        public void firstFrame(){post(()->{
            if(!connecting || link==null || !link.hasFrame() || !foreground)return;
            loginRequested=false;lockNotice=false;checkOnce=false;screenSharing=null;tailnet=null;
            wantsConnection=true;retries=0;
            showPlayer();
            if(desktop!=null) desktop.firstFrame();
        });}
        public void size(int w,int h){
            post(()->{width=w;height=h;layoutVideo();});
        }
        public void finish(String reason,boolean rejected){post(()->{
            link=null;
            if(rejected) {
                cancelRetry();verifiedOrigin=null;lockNotice=false;
            }
            if(desktop!=null && desktop.checking()){
                cancelRetry();endLogin();
                verifiedOrigin=verifiedPeer=null;
                showHome(tr("已关闭登录会话。")+reason);
                return;
            }
            boolean interrupted=(live || offline!=null) && wantsConnection && foreground && !lockNotice && !rejected
                && !Pairing.saved(MainActivity.this).isEmpty();
            if(desktop!=null){cancelRetry();endLogin();}
            if(interrupted){showOffline(reason);return;}
            showHome(reason);
            scheduleRetry();
        });}
        public void rect(double cx,double cy,double zoom){post(()->{
            if(Link.now()-lastView>60){x=cx;y=cy;z=zoom;}
        });}
        public void skyMessage(String message){post(()->toast(message));}
        public void audioError(int id){post(()->{
            if(heldPress!=id)return;
            release();
            toast(tr("送音已中断，请检查麦克风权限和连接后重新按住"));
        });}
        public void status(String mode,int fps,int level,boolean active) {
            post(()->{
                audio=mode;
                if(!live)return;
                boolean enabled=!mode.equals("off");
                if(controlling && (link==null || !link.canClick()))setControl(false);
                boolean hasMenu=link!=null && link.canControl();
                status.setText(hasMenu ? (active?tr("送音中 ▾"):"Skydive ▾") :
                        "●  "+(active?tr("正在送音"):mode.equals("meter")?tr("仅测音"):enabled?tr("已连接"):tr("仅观看")));
                status.setEnabled(hasMenu);
                modeText.setText(active?tr("电平  ")+(level*100/32768)+"%":width+" × "+height);
                details.setText(String.format(Locale.ROOT,"%d fps   ·   %.1f×",fps,z));
                talk.setEnabled(enabled);talk.setAlpha(enabled?1:.5f);
                talk.setVisibility(floating && !enabled ? View.GONE:View.VISIBLE);
                talk.setText(!enabled?tr("仅观看"):heldPress!=0?tr("松开停止"):mode.equals("meter")?tr("按住测音"):tr("按住说话"));
            });
        }
    }
    // Keep the secure video surface mounted, with no gestures, mic or controls
    // until an explicit reconnect has decoded its own first frame.
    void showOffline(String reason){
        ++screenId;
        cancelRetry();
        live=connecting=controlling=false;
        heldPress=0;
        audio="off";
        ui.removeCallbacks(hide);ui.removeCallbacks(finalView);
        getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        if(offline==null){
            root.setOnTouchListener(null);
            for(View v:new View[]{top,bottom,operate,talk})root.removeView(v);
            offline=new FrameLayout(this);
            offline.setBackgroundColor(0x85000000);
            offline.setClickable(true);
            var card=box(true);
            card.setGravity(Gravity.CENTER_HORIZONTAL);
            card.setBackground(bg(0xf5131b1e,20));
            card.setPadding(dp(18),dp(20),dp(18),dp(12));
            card.addView(text(tr("连接已断开"),20,WHITE,true));
            connectionIssue=text("",13,DIM,false);
            connectionIssue.setGravity(Gravity.CENTER);
            card.addView(connectionIssue,lp(MATCH,WRAP,10));
            reconnectButton=button(tr("重新连接"),true,v->{if(!connecting && offline!=null)connect(null);});
            returnHome=button(tr("返回首页"),false,v->leavePlayer(tr("已返回首页")));
            card.addView(reconnectButton,lp(MATCH,WRAP,18));
            card.addView(returnHome,lp(MATCH,WRAP,8));
            offline.addView(card,new FrameLayout.LayoutParams(Math.min(dp(320),
                Math.min(root.getWidth(),root.getHeight())-dp(24)),WRAP,Gravity.CENTER));
            root.addView(offline,MATCH,MATCH);
        }
        connectionIssue.setText(reason);
        reconnectButton.setEnabled(true);
        reconnectButton.setText(tr("重新连接"));
    }
    void leavePlayer(String reason){
        cancelRetry();endLogin();
        if(link!=null){link.fail(reason);link=null;}
        showHome(reason);
    }
    void release() {
        if (link!=null) link.release();
        if(heldPress!=0){heldPress=0;styleTalk();if(!floating)bars(true);}
    }
    void styleTalk(){
        boolean pressed=heldPress!=0;
        GradientDrawable pill=bg(pressed?0xffffa186:floating?0x750b1419:MINT,floating?24:14);
        if(floating && !pressed)pill.setStroke(dp(1),0x66ffffff);
        talk.setBackground(pill);
        talk.setTextColor(floating && !pressed ? WHITE:DARK);
        talk.setTextSize(floating || Language.english() ? 14:16);
        talk.setCompoundDrawablesWithIntrinsicBounds(floating && !pressed ? R.drawable.voice:0,0,0,0);
        talk.setCompoundDrawablePadding(dp(6));
        talk.setText(!talk.isEnabled()?tr("仅观看"):pressed?tr("松开停止"):audio.equals("meter")?tr("按住测音"):tr("按住说话"));
    }
    void placeTalk(){
        boolean landscape=wide();
        if(landscape==floating)return;
        release();
        ((ViewGroup)talk.getParent()).removeView(talk);
        floating=landscape;
        if(floating)root.addView(talk,new FrameLayout.LayoutParams(dp(Language.english()?148:132),dp(48),Gravity.BOTTOM|Gravity.CENTER_HORIZONTAL));
        else bottom.addView(talk,dp(118),dp(56));
        talk.setVisibility(floating && audio.equals("off") ? View.GONE:View.VISIBLE);
        styleTalk();
        bars(!landscape,false);
    }
    void setControl(boolean enabled){
        controlling=enabled;
        operate.setText(enabled?tr("退出操控"):tr("操控"));
        operate.setTextColor(enabled?DARK:WHITE);
        operate.setBackground(bg(enabled?MINT:0xbb17232a,18));
        operate.setVisibility(chrome || controlling ? View.VISIBLE:View.GONE);
    }
    void bars(boolean visible){bars(visible,true);}
    void bars(boolean visible,boolean animate){
        chrome=visible;
        operate.setVisibility(visible || controlling ? View.VISIBLE:View.GONE);
        ui.removeCallbacks(hide);
        for(View bar:new View[]{top,bottom}){
            bar.animate().cancel();
            if(!animate){
                bar.setAlpha(visible?1:0);
                bar.setVisibility(visible?View.VISIBLE:View.GONE);
                continue;
            }
            if(visible)bar.setVisibility(View.VISIBLE);
            bar.animate().alpha(visible?1:0).setDuration(145)
                .withEndAction(()->{if(!visible)bar.setVisibility(View.GONE);}).start();
        }
        if(visible && heldPress==0 && wide())ui.postDelayed(hide,2700);
    }
    void requestDisconnect(){
        if(desktop!=null)desktop.requestDisconnect();
        else disconnect(tr("已结束串流。请在 Mac 确认 Skydive 已停止。"));
    }
    void disconnect(String reason){cancelRetry();endLogin();if(link!=null)link.fail(reason);}
    void layoutVideo(){
        if(!live || root.getWidth()==0 || root.getHeight()==0 || surface==null || width<1 || height<1)return;
        double s=Math.min(root.getWidth()/(double)width,root.getHeight()/(double)height);
        FrameLayout.LayoutParams p=new FrameLayout.LayoutParams((int)(width*s),(int)(height*s),Gravity.CENTER);
        surface.setLayoutParams(p);
        placeTalk();
        rotate.setText(wide()?tr("竖屏"):tr("横屏"));
        int inset=dp(wide()?42:14);
        var panel=(FrameLayout.LayoutParams)bottom.getLayoutParams();
        panel.width=MATCH;
        panel.bottomMargin=dp(24);
        if(floating){
            WindowInsets insets=root.getRootWindowInsets();
            int safe=insets==null ? 0 : Build.VERSION.SDK_INT>=30 ?
                insets.getInsetsIgnoringVisibility(WindowInsets.Type.systemBars()|WindowInsets.Type.displayCutout()).bottom :
                insets.getStableInsetBottom();
            var pill=(FrameLayout.LayoutParams)talk.getLayoutParams();
            pill.bottomMargin=Math.max(dp(16),safe+dp(8));
            talk.setLayoutParams(pill);
            int available=(root.getWidth()-pill.width)/2-inset-dp(12);
            if(available>=dp(200)){
                panel.width=Math.min(dp(250),available);
                panel.bottomMargin=pill.bottomMargin;
            }else panel.bottomMargin=pill.bottomMargin+pill.height+dp(10);
        }
        FrameLayout.LayoutParams o=(FrameLayout.LayoutParams)operate.getLayoutParams();
        o.leftMargin=inset;
        o.bottomMargin=panel.bottomMargin+dp(80);
        operate.setLayoutParams(o);
        for(View bar:new View[]{top,bottom}){
            FrameLayout.LayoutParams q=(FrameLayout.LayoutParams)bar.getLayoutParams();
            q.leftMargin=q.rightMargin=inset;bar.setLayoutParams(q);
        }
    }
    @Override public void onConfigurationChanged(android.content.res.Configuration c){
        super.onConfigurationChanged(c);
        if(live) {release();root.post(()->{if(live)layoutVideo();});}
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
        int generation=screenId;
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
            public boolean onSingleTapConfirmed(MotionEvent e){
                if(!live || generation!=screenId || heldPress!=0)return true;
                double px=(e.getX()-surface.getLeft())/surface.getWidth();
                double py=(e.getY()-surface.getTop())/surface.getHeight();
                if(controlling && px>=0 && px<=1 && py>=0 && py<=1){
                    if(link!=null)link.click(px,py);
                } else bars(!chrome);
                return true;
            }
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
    @Override protected void onPause(){
        foreground=false;release();
        if(live && controlling)setControl(false);
        super.onPause();
    }
    @Override protected void onResume(){
        super.onResume();foreground=true;
        if(connecting && link!=null && link.hasFrame())new Listener(screenId).firstFrame();
        if(loginReturn.consume(Pairing.saved(this)) && !live && !connecting) {
            cancelRetry();checkOnce=true;connect(null);
        } else if(wantsConnection && !live && !connecting) scheduleRetry();
    }
    @Override protected void onStop(){
        foreground=false;loginReturn.background();verifiedOrigin=verifiedPeer=null;ui.removeCallbacks(retry);
        if(desktop!=null){cancelRetry();endLogin();}
        if(offline!=null)leavePlayer(tr("已暂停连接"));
        else if (link!=null)link.fail(tr("已暂停，返回后会自动重连。"));
        else if(connecting)showHome(tr("已暂停连接"));
        super.onStop();
    }
    @Override protected void onDestroy(){endLogin();screenId++;disconnect(tr("已断开"));super.onDestroy();}
    @Override public void onBackPressed(){if(offline!=null)leavePlayer(tr("已返回首页"));else if(live)requestDisconnect();else if(connecting)cancelConnect();else super.onBackPressed();}
}
