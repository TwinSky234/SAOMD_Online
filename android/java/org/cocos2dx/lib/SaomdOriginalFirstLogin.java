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
    public static String cachedEligibilityFromNative(){return cached;}
    /** Wire only to a verified original completion callback, not scene entry. */
    public static synchronized boolean tutorialCompletedFromNative(String account) {
        try{if(ledger!=null && ledger.complete(account)){cached="{\"ready\":false}";publish(false);return true;}}
        catch(Exception ignored){cached="{\"ready\":false}";}
        return false;
    }
}
