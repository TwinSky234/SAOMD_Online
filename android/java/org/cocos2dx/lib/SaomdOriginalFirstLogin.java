package org.cocos2dx.lib;

import android.content.Context;
import android.util.AtomicFile;
import android.util.Log;
import java.io.File;
import java.io.FileOutputStream;
import java.security.MessageDigest;
import org.json.JSONObject;

/** Pre-native-load observer and enrollment callback handoff; no UI forcing. */
public final class SaomdOriginalFirstLogin {
    private static SaomdFirstLoginLedger ledger;
    private static volatile String cached="{\"ready\":false}";
    private static File resourceRoot;
    private static Context application;
    private static final java.util.concurrent.atomic.AtomicBoolean tutorialBusy=new java.util.concurrent.atomic.AtomicBoolean();
    private static native boolean nativeTutorialBind();
    private static native void nativeTutorialResponse(int operation,String result);
    private static native void nativePublishEligibility(boolean eligible);
    private static native void nativePublishResourceRoot(String root);
    private static boolean publish(boolean eligible) {
        try{
            if(eligible){if(resourceRoot==null)return false;nativePublishResourceRoot(resourceRoot.getAbsolutePath());}
            nativePublishEligibility(eligible);return true;
        }
        catch(LinkageError absent){Log.i("SAOMD_FIRST_LOGIN","native mode library unavailable; metadata only");return false;}
    }
    private SaomdOriginalFirstLogin(){}
    private static boolean exists(File parent,String name){
        return new File(parent,name).exists() || new File(parent,name+".bak").exists();
    }
    private static boolean any(File directory) {
        File[] files=directory.listFiles();return files==null || files.length!=0;
    }
    private static boolean party(File directory) {
        File[] files=directory.listFiles();if(files==null)return true;
        for(File file:files)if(file.getName().startsWith("selected-party-"))return true;
        return false;
    }
    /** Inject before System.loadLibrary in Cocos2dxActivity.onLoadNativeLibraries. */
    public static synchronized void beforeNativeLoad(Context context) {
        if(ledger!=null || context==null)return;
        application=context.getApplicationContext();
        try {
            final File root=context.getNoBackupFilesDir();
            final File file=new File(root,"saomd-first-login-v1.properties");
            boolean prior=exists(root,file.getName());
            // Existing installations without a pre-native observation return
            // before creating any new metadata. A bound ledger may resume,
            // but only its exact credential/account can pass registered().
            if(!prior && (exists(root,"saomd-credential-v1.bin") || exists(root,"saomd-public-player-v1.json"))){
                Log.i("SAOMD_FIRST_LOGIN","existing-account bypass");return;
            }
            File external=context.getExternalFilesDir(null);
            if(!prior && (external==null || party(external) || any(context.getFilesDir()) || any(external)))return;
            ledger=new SaomdFirstLoginLedger(new SaomdFirstLoginLedger.Store(){
                public byte[] read() throws Exception {
                    return exists(root,file.getName())?new AtomicFile(file).readFully():null;
                }
                public void writeAtomic(byte[] bytes) throws Exception {
                    AtomicFile atomic=new AtomicFile(file);FileOutputStream out=atomic.startWrite();
                    try{out.write(bytes);atomic.finishWrite(out);}catch(Exception e){atomic.failWrite(out);throw e;}
                }
            });
            if(prior) {
                if(!"CREDENTIAL_WRITTEN".equals(ledger.phase()) && !"ACCOUNT_BOUND".equals(ledger.phase()))ledger=null;
            } else if(!ledger.observe(true,false,false,false,false))ledger=null;
            if(ledger!=null){
                resourceRoot=new File(context.getFilesDir(),"download");
                Log.i("SAOMD_FIRST_LOGIN","pre-native enrollment observed: "+ledger.phase());
            }
        }catch(Exception ignored){ledger=null;Log.w("SAOMD_FIRST_LOGIN","observation unavailable; existing flow retained");}
    }
    private static String fingerprint(String secret) throws Exception {
        byte[] raw=MessageDigest.getInstance("SHA-256").digest(secret.getBytes("US-ASCII"));
        StringBuilder text=new StringBuilder(64);for(byte b:raw)text.append(String.format("%02x",b&255));return text.toString();
    }
    public static synchronized void credentialWritten(String secret) {
        try{if(ledger!=null && ledger.credentialWritten(fingerprint(secret)))
            Log.i("SAOMD_FIRST_LOGIN","fresh credential bound");}
        catch(Exception ignored){cached="{\"ready\":false}";}
    }
    public static synchronized void registered(String secret,String account,boolean created) {
        try {
            if(ledger==null || !ledger.registered(fingerprint(secret),account,created)){
                cached="{\"ready\":false}";publish(false);return;
            }
            String enrollment=ledger.enrollment();
            JSONObject observation=new JSONObject().put("version",1).put("observedBeforeNativeBoot",true)
                .put("existingCredential",false).put("existingPublicIdentity",false)
                .put("nativeSavePresent",false).put("selectedPartyPresent",false).put("enrollmentId",enrollment);
            JSONObject registration=new JSONObject().put("enrollmentId",enrollment).put("authenticated",true)
                .put("created",true).put("playerId",ledger.boundAccount());
            cached=new JSONObject().put("ready",true).put("observation",observation)
                .put("registration",registration).toString();
            boolean nativeReady=publish(true);
            if(nativeReady)nativeTutorialBind();
            Log.i("SAOMD_FIRST_LOGIN","authenticated fresh account bound; native handoff "+(nativeReady?"published":"unavailable"));
        }catch(Exception ignored){cached="{\"ready\":false}";publish(false);}
    }
    public static void registeredFromResponse(String secret,JSONObject response) {
        try{registered(secret,response.getString("player_id"),response.getBoolean("created"));}
        catch(Exception ignored){cached="{\"ready\":false}";}
    }
    /** Report only known public errors; never log response bodies or credentials. */
    public static void registrationFailed(java.net.HttpURLConnection connection) {
        try {
            java.io.InputStream input=connection.getErrorStream();
            if(input==null)return;
            java.io.ByteArrayOutputStream bytes=new java.io.ByteArrayOutputStream();
            try {
                for(int b;(b=input.read())!=-1;){
                    if(bytes.size()>=512)return;
                    bytes.write(b);
                }
            }finally{input.close();}
            String error=new JSONObject(bytes.toString("UTF-8")).optString("error","");
            String reason="unclassified";
            if("Registration capacity reached".equals(error))reason="capacity";
            else if("New registration is not enabled".equals(error))reason="disabled";
            else if("Registration rate limiting is not configured".equals(error))reason="configuration";
            else if("Registration temporarily rate limited".equals(error))reason="rate-limit";
            else if("Bootstrap unavailable".equals(error))reason="service";
            Log.w("SAOMD_FIRST_LOGIN","registration blocked: "+reason);
        }catch(Exception ignored){Log.w("SAOMD_FIRST_LOGIN","registration error unavailable");}
    }
    public static boolean requestTutorialFromNative(int operation) {
        if((operation!=1&&operation!=2)||application==null||ledger==null||!cached.contains("\"ready\":true")||!tutorialBusy.compareAndSet(false,true))return false;
        new Thread(new TutorialRequest(operation),"SAOMD-Tutorial-Scout").start();return true;
    }
    private static final class TutorialRequest implements Runnable {
        private final int operation;
        TutorialRequest(int value){operation=value;}
        public void run(){String result="{\"error\":\"Tutorial Scout request failed\"}";
            try {
                Class<?> gateway=Class.forName("org.cocos2dx.lib.SaomdStandaloneScoutGateway");
                java.lang.reflect.Method credential=gateway.getDeclaredMethod("existingCredential",Context.class);credential.setAccessible(true);
                String token=(String)credential.invoke(null,application);
                java.net.URL url=new java.net.URL("https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-tutorial-scout/"+(operation==1?"catalog":"claim"));
                javax.net.ssl.HttpsURLConnection connection=(javax.net.ssl.HttpsURLConnection)url.openConnection();
                JSONObject response;
                try{
                    connection.setConnectTimeout(5000);connection.setReadTimeout(15000);connection.setInstanceFollowRedirects(false);
                    connection.setRequestProperty("Authorization","Bearer "+token);
                    if(operation==2){
                        byte[] payload="{\"protocol\":1,\"build\":555,\"revision\":\"approximate-seven-v1\"}".getBytes("UTF-8");
                        connection.setRequestMethod("POST");connection.setRequestProperty("Content-Type","application/json");connection.setDoOutput(true);connection.setFixedLengthStreamingMode(payload.length);
                        try(java.io.OutputStream out=connection.getOutputStream()){out.write(payload);}
                    }
                    if(connection.getResponseCode()!=200)throw new java.io.IOException();
                    java.io.ByteArrayOutputStream bytes=new java.io.ByteArrayOutputStream();
                    try(java.io.InputStream input=connection.getInputStream()){
                        byte[] buffer=new byte[2048];for(int count;(count=input.read(buffer))!=-1;){if(bytes.size()+count>32768)throw new java.io.IOException();bytes.write(buffer,0,count);}
                    }
                    response=new JSONObject(bytes.toString("UTF-8"));
                }finally{connection.disconnect();}
                if(!ledger.boundAccount().equals(response.getString("player_id"))||response.getInt("build")!=555||response.getInt("version")!=1||response.getInt("cost")!=0||!"reconstructed-free-tutorial-scout".equals(response.getString("scope")))throw new IllegalStateException();
                if(operation==2){
                    java.lang.reflect.Method owned=gateway.getDeclaredMethod("scoutApi",Context.class,String.class,JSONObject.class);owned.setAccessible(true);
                    JSONObject profile=(JSONObject)owned.invoke(null,application,"owned",null);
                    if(!ledger.boundAccount().equals(profile.getJSONObject("player").getString("id")))throw new IllegalStateException();
                    java.lang.reflect.Method persist=gateway.getDeclaredMethod("persistOwnedCache",Context.class,JSONObject.class);persist.setAccessible(true);persist.invoke(null,application,profile);
                    response.put("owned_profile",profile);
                }
                result=response.toString();Log.i("SAOMD_FIRST_LOGIN","tutorial Scout response ready operation="+operation);
            }catch(Exception ignored){Log.w("SAOMD_FIRST_LOGIN","tutorial Scout request unavailable; claim remains retryable");}
            try{Class.forName("org.cocos2dx.lib.Cocos2dxHelper").getMethod("runOnGLThread",Runnable.class).invoke(null,new TutorialResponse(operation,result));}
            catch(Exception ignored){tutorialBusy.set(false);Log.w("SAOMD_FIRST_LOGIN","tutorial Scout GL handoff unavailable");}
        }
    }
    private static final class TutorialResponse implements Runnable {
        private final int operation;private final String result;
        TutorialResponse(int value,String payload){operation=value;result=payload;}
        public void run(){tutorialBusy.set(false);nativeTutorialResponse(operation,result);}
    }
    public static String cachedEligibilityFromNative(){return cached;}
    /** Wire only to a verified original completion callback, not scene entry. */
    public static synchronized boolean tutorialCompletedFromNative(String account) {
        try{if(ledger!=null && ledger.complete(account)){cached="{\"ready\":false}";publish(false);return true;}}
        catch(Exception ignored){cached="{\"ready\":false}";}
        return false;
    }
}
