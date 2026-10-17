package org.cocos2dx.lib;

import android.content.Context;
import android.util.Log;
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
    private SaomdMultiplayerIdentity(Context context){app=context;}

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
        finally{BUSY.set(false);}
    }
}
