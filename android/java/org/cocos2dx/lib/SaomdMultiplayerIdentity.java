package org.cocos2dx.lib;

import android.content.Context;
import android.app.ActivityManager;
import android.util.Log;
import android.util.AtomicFile;
import org.json.JSONArray;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.security.MessageDigest;
import org.json.JSONObject;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.lang.reflect.Method;
import java.lang.reflect.Modifier;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicBoolean;
import javax.net.ssl.HttpsURLConnection;

/** Fresh authenticated numeric mapping; never rewrites the native save. */
public final class SaomdMultiplayerIdentity implements Runnable {
    private static final String ENDPOINT =
        "https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-multiplayer/identity";
    private static final AtomicBoolean BUSY=new AtomicBoolean(false);
    private static volatile String cache="{\"ready\":false}";
    private static long lastAttempt;
    private static int attempts;
    private final Context app;
    private final boolean townOnly;
    private static final AtomicBoolean TOWN_BUSY=new AtomicBoolean(false);
    private SaomdMultiplayerIdentity(Context context){this(context,false);}
    private SaomdMultiplayerIdentity(Context context,boolean town){app=context;townOnly=town;}
    private static void startTownPreviewAsync(){
        if(!TOWN_BUSY.compareAndSet(false,true))return;
        try{
            Object value=Class.forName("android.app.ActivityThread").getMethod("currentApplication").invoke(null);
            if(!(value instanceof Context))throw new IllegalStateException();
            new Thread(new SaomdMultiplayerIdentity(((Context)value).getApplicationContext(),true),"SAOMD-Town-Promotions").start();
        }catch(Exception ignored){TOWN_BUSY.set(false);}
    }
    private static String originalTownImage(int master,int source){
        // Exact preserved banner.bin rows, not paths supplied by the server.
        if(master==10 && source==20023)return "images/lottery/002/20021_scout_banner.png";
        if(master==15 && source==20033)return "images/lottery/003/20033_scout_banner.png";
        if(master==2171195 && source==171195)return "images/lottery/119/171191_scout_banner.png";
        if(master==220371 && source==20371)return "images/lottery/037/20371_scout_banner.png";
        if(master==220591 && source==20591)return "images/lottery/059/20591_scout_banner.png";
        return null;
    }
    private static String digest(File file) throws Exception {
        MessageDigest d=MessageDigest.getInstance("SHA-256");
        try(InputStream in=new FileInputStream(file)){byte[] b=new byte[16384];int n;while((n=in.read(b))!=-1)d.update(b,0,n);}
        StringBuilder out=new StringBuilder(64);for(byte b:d.digest())out.append(String.format("%02x",b&255));return out.toString();
    }
    private void prepareTownPromotions() throws Exception {
        Class<?> g=Class.forName("org.cocos2dx.lib.SaomdStandaloneScoutGateway");
        g.getMethod("refreshPreviewCacheAsync").invoke(null);
        String raw=(String)g.getMethod("awaitCachedPreviewFromNative",int.class).invoke(null,1500);
        if(raw==null || raw.length()>524288)throw new IllegalStateException();
        JSONObject envelope=new JSONObject(raw),catalog=envelope.getJSONObject("catalog");
        if(!"r5-in-game-scout-preview".equals(envelope.getString("scope")) ||
           !"registered-live-scout-catalog".equals(catalog.getString("scope")) || catalog.getInt("build")!=555)throw new IllegalStateException();
        Method manifestMethod=g.getDeclaredMethod("fetchContentManifest");manifestMethod.setAccessible(true);
        JSONObject manifest=(JSONObject)manifestMethod.invoke(null);
        JSONArray assets=manifest.getJSONArray("assets"),banners=catalog.getJSONArray("banners"),ready=new JSONArray();
        if(assets.length()>128 || banners.length()>64)throw new IllegalStateException();
        Method sync=g.getDeclaredMethod("syncContentAsset",Context.class,JSONObject.class);sync.setAccessible(true);
        File external=app.getExternalFilesDir(null);if(external==null)throw new IllegalStateException();
        File root=new File(external,"town-promotions");String base=root.getCanonicalPath()+File.separator;
        for(int i=0;i<banners.length() && ready.length()<16;i++){
            JSONObject entry=banners.getJSONObject(i),promo=entry.optJSONObject("townPromo");if(promo==null)continue;
            String original=originalTownImage(promo.getInt("masterBannerId"),promo.getInt("sourceTargetId"));
            String cachePath=promo.getString("cachePath");
            if(original==null || !"scout".equals(promo.getString("actionKind")) ||
               !cachePath.matches("banner-preview/[A-Za-z0-9_-][A-Za-z0-9_.-]*\\.png") || cachePath.contains(".."))continue;
            JSONObject asset=null;
            for(int j=0;j<assets.length();j++)if(cachePath.equals(assets.getJSONObject(j).getString("path"))){asset=assets.getJSONObject(j);break;}
            if(asset==null)continue;
            String sha=asset.getString("sha256");int size=asset.getInt("size_bytes");
            if(!sha.matches("[0-9a-f]{64}") || size<1 || size>2097152)continue;
            sync.invoke(null,app,asset); // existing hash-verified immutable downloader
            File source=new File(external,cachePath),target=new File(root,original);
            if(!target.getCanonicalPath().startsWith(base) || !source.getCanonicalPath().startsWith(new File(external,"banner-preview").getCanonicalPath()+File.separator))continue;
            if(source.length()!=size || !sha.equals(digest(source)))continue;
            if(!target.isFile() || target.length()!=size || !sha.equals(digest(target))){
                File parent=target.getParentFile();if(!parent.isDirectory() && !parent.mkdirs())throw new IllegalStateException();
                AtomicFile atomic=new AtomicFile(target);FileOutputStream out=atomic.startWrite();
                try{
                    try(InputStream in=new FileInputStream(source)){byte[] b=new byte[16384];int n,total=0;while((n=in.read(b))!=-1){total+=n;if(total>size)throw new IllegalStateException();out.write(b,0,n);}if(total!=size)throw new IllegalStateException();}
                    atomic.finishWrite(out);out=null;
                }finally{if(out!=null)atomic.failWrite(out);}
                if(target.length()!=size || !sha.equals(digest(target)))throw new IllegalStateException();
            }
            ready.put(new JSONObject().put("townPromo",promo));
        }
        JSONObject result=new JSONObject().put("scope","r5-in-game-scout-preview").put("catalog",
            new JSONObject().put("scope","registered-live-scout-catalog").put("build",555).put("banners",ready));
        long now=System.currentTimeMillis();
        result.put("preparedForProcess",android.os.Process.myPid()).put("preparedAt",now).put("validUntil",now+300000L);
        byte[] published=result.toString().getBytes(StandardCharsets.UTF_8);
        if(published.length>524288)throw new IllegalStateException();
        AtomicFile metadata=new AtomicFile(new File(root,"catalog.json"));FileOutputStream metadataOut=metadata.startWrite();
        try{metadataOut.write(published);metadata.finishWrite(metadataOut);metadataOut=null;}
        finally{if(metadataOut!=null)metadata.failWrite(metadataOut);}
        Log.i("SAOMD_MP_IDENTITY","town-original-image-cache-ready count="+ready.length());
    }

    public static synchronized boolean startAsyncFromNative() {
        if(cache.contains("\"ready\":true"))return true;
        long now=System.currentTimeMillis();
        if(attempts>=3 || now-lastAttempt<10000 || !BUSY.compareAndSet(false,true))return false;
        try {
            Class<?> activity=Class.forName("android.app.ActivityThread");
            Object value=activity.getMethod("currentApplication").invoke(null);
            if(!(value instanceof Context))throw new IllegalStateException();
            attempts++;lastAttempt=now;
            new Thread(new SaomdMultiplayerIdentity(((Context)value).getApplicationContext()),
                "SAOMD-Multiplayer-Identity").start();
            return true;
        }catch(Exception ignored){BUSY.set(false);return false;}
    }
    public static String cachedFromNative(){return cache;}
    private static native boolean acceptValidatedIdentity(long numericId);
    private static Object existing(Context app,String name,Class<?> result) throws Exception {
        // Invoke the already installed gateway; do not copy/recompile identity
        // or expose its credential to JNI, GumJS, files or logs.
        Class<?> gateway=Class.forName("org.cocos2dx.lib.SaomdStandaloneScoutGateway");
        Method method=gateway.getDeclaredMethod(name,Context.class);
        if(!Modifier.isPrivate(method.getModifiers()) || !Modifier.isStatic(method.getModifiers()) ||
           method.getReturnType()!=result)throw new IllegalStateException("Gateway ABI mismatch");
        method.setAccessible(true);return method.invoke(null,app);
    }
    private static byte[] readLimited(InputStream stream) throws Exception {
        ByteArrayOutputStream out=new ByteArrayOutputStream();byte[] b=new byte[1024];int n;
        while((n=stream.read(b))!=-1){if(out.size()+n>4096)throw new IllegalStateException();out.write(b,0,n);}
        return out.toByteArray();
    }
    public void run() {
        if(townOnly){
            try{
                while(!Thread.currentThread().isInterrupted()){
                    ActivityManager.RunningAppProcessInfo state=new ActivityManager.RunningAppProcessInfo();
                    ActivityManager.getMyMemoryState(state);
                    if(state.importance<=ActivityManager.RunningAppProcessInfo.IMPORTANCE_VISIBLE){
                        try{prepareTownPromotions();}catch(Exception ignored){Log.w("SAOMD_MP_IDENTITY","town-original-image-cache-unavailable");}
                    }
                    Thread.sleep(60000L);
                }
            }catch(InterruptedException ignored){Thread.currentThread().interrupt();}
            finally{TOWN_BUSY.set(false);}return;
        }
        // Town's original BannerWidget needs the same authenticated read-only
        // catalog as Scout before its first initialization. Start the existing
        // asynchronous worker here; do not wait on the game's rendering thread.
        try {
            Method prime=Class.forName("org.cocos2dx.lib.SaomdStandaloneScoutGateway")
                .getMethod("refreshPreviewCacheAsync");
            if(Modifier.isStatic(prime.getModifiers()) && prime.getReturnType()==boolean.class) {
                prime.invoke(null);
                Log.i("SAOMD_MP_IDENTITY","town-preview-prime-started");
            }
        }catch(Exception ignored){Log.w("SAOMD_MP_IDENTITY","town-preview-prime-unavailable");}
        try {
            JSONObject receipt=(JSONObject)existing(app,"existingPublicReceipt",JSONObject.class);
            String token=(String)existing(app,"existingCredential",String.class);
            HttpsURLConnection connection=(HttpsURLConnection)new URL(ENDPOINT).openConnection();
            try {
                connection.setConnectTimeout(5000);connection.setReadTimeout(10000);
                connection.setInstanceFollowRedirects(false);connection.setRequestMethod("POST");
                connection.setDoOutput(true);connection.setRequestProperty("Content-Type","application/json");
                connection.setRequestProperty("Authorization","Bearer "+token);
                byte[] request="{\"protocol\":1,\"client_build\":555}".getBytes(StandardCharsets.UTF_8);
                connection.setFixedLengthStreamingMode(request.length);
                try(java.io.OutputStream stream=connection.getOutputStream()){stream.write(request);}
                int status=connection.getResponseCode();
                if(status!=200){Log.w("SAOMD_MP_IDENTITY","mapping-http-"+status);return;}
                JSONObject identity;
                try(InputStream stream=connection.getInputStream()){
                    identity=new JSONObject(new String(readLimited(stream),StandardCharsets.UTF_8));
                }
                if(identity.getInt("version")!=1 || identity.getInt("build")!=555 ||
                   !"registered-multiplayer-identity".equals(identity.getString("scope")) ||
                   !identity.getBoolean("complete") ||
                   !receipt.getString("player_id").equals(identity.getString("player_id")) ||
                   !receipt.getString("player_code").equals(identity.getString("player_code")))
                    throw new IllegalStateException("Account mismatch");
                Object raw=identity.get("native_user_id");
                if(!(raw instanceof String) || !((String)raw).matches("[1-9][0-9]{8,9}"))
                    throw new IllegalStateException("Numeric identity malformed");
                long numeric=Long.parseLong((String)raw);
                if(numeric<100000000L || numeric>2147483647L)throw new IllegalStateException();
                if(!acceptValidatedIdentity(numeric))throw new IllegalStateException("Native handoff rejected");
                identity.put("ready",true);cache=identity.toString();
                Log.i("SAOMD_MP_IDENTITY","authenticated-mapping-ready; native-save-unchanged");
            }finally{connection.disconnect();}
        }catch(UnsatisfiedLinkError ignored){Log.w("SAOMD_MP_IDENTITY","native-identity-callback-unavailable; native-save-retained");}
        catch(Exception ignored){Log.w("SAOMD_MP_IDENTITY","mapping-unavailable; native-save-retained");}
        finally{BUSY.set(false);startTownPreviewAsync();try{Class.forName("org.cocos2dx.lib.SaomdFreeShop").getMethod("start",Context.class).invoke(null,app);}catch(Exception ignored){Log.w("SAOMD_MP_IDENTITY","free-shop-worker-unavailable");}
         try{Class.forName("org.cocos2dx.lib.SaomdQuestCoop").getMethod("start",Context.class).invoke(null,app);}catch(Exception ignored){Log.w("SAOMD_MP_IDENTITY","quest-worker-unavailable");}}
    }
}
