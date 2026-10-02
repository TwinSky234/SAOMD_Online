package org.cocos2dx.lib;

import android.content.Context;
import android.util.AtomicFile;
import android.util.Base64;
import android.util.Log;
import org.json.JSONArray;
import org.json.JSONObject;
import java.io.File;
import java.io.FileOutputStream;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.FileInputStream;
import java.io.OutputStream;
import java.lang.reflect.Method;
import java.lang.reflect.Modifier;
import java.net.URL;
import java.net.URLEncoder;
import javax.net.ssl.HttpsURLConnection;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * SOURCE-ONLY one-time Android gateway for future M8 Scout support.
 *
 * Native character Scout hooks can call these narrow methods. Each network
 * request stays INSIDE scoutApi(), so the existing
 * AndroidKeyStore-backed installation bearer never enters Frida/GumJS, native
 * logs, server-supplied banner JSON, or the draw journal.
 *
 * In-game content is fetched on EVERY Scout open: DB metadata/rates change
 * without another APK. A newly needed Java/native capability is a reviewed
 * one-time signed BASE+ARM64 update, not an executable hotpatch system.
 *
 * No call automatically makes a paid draw on launch/preview. The native
 * original CHARACTER Scout confirm callback alone may call confirmedDraw.
 */
public final class SaomdStandaloneScoutGateway {
    private static final String FILE = "saomd-registered-scout-pending-v1.json";
    private static final String OWNED_CACHE_FILE = "saomd-authenticated-owned-cache-v1.json";
    private static final Object LOCK = new Object();
    // Pre/post registered snapshots may each approach the bounded 1 MiB GET cap.
    private static final int MAX_JOURNAL_BYTES = 4 * 1024 * 1024;
    private static final Set<String> previewDigests = new HashSet<>();
    private static String previewPlayerId;
    // A strictly one-in-flight app-local HTTPS worker avoids blocking the
    // original Cocos/GL Scout menu and draw callback. Results are transferred
    // back only via the EXACT original Cocos2dxHelper.runOnGLThread(Runnable)
    // ABI, independently audited in installed signed v0.5a classes.dex.
    private static final Map<Integer,String> ASYNC_RESULTS = new HashMap<>();
    private static final Set<Integer> IN_FLIGHT = new HashSet<>();
    // Read-only preview cache used by the native Scout list callback when
    // Frida's Java bridge is unavailable on BlueStacks ARM64. The bearer
    // remains inside Java; native/GumJS receives only validated preview JSON.
    private static final AtomicBoolean PREVIEW_CACHE_IN_PROGRESS = new AtomicBoolean(false);
    private static final Object PREVIEW_CACHE_MONITOR = new Object();
    private static final AtomicBoolean ORIGINAL_VERIFIER_PROBE_IN_PROGRESS = new AtomicBoolean(false);
    private static final AtomicInteger AUTHENTICATED_OWNED_PROOF_EPOCH = new AtomicInteger(0);
    private static final long AUTHENTICATED_OWNED_PROOF_MAX_AGE_MS = 120000L;
    private static final class AuthenticatedOwnedProof {
        final int epoch;
        final long atMs;
        final String profileJson;
        AuthenticatedOwnedProof(int epoch, long atMs, String profileJson) {
            this.epoch=epoch;this.atMs=atMs;this.profileJson=profileJson;
        }
    }
    private static volatile AuthenticatedOwnedProof AUTHENTICATED_OWNED_PROOF;
    private static volatile String PREVIEW_CACHE;
    private static volatile long PREVIEW_CACHE_AT_MS;

    // P4.36 registered MAIN STORY progression. The bearer remains in Java.
    // Native receives only validated cleared/unlocked ID arrays and may submit
    // a bounded completion identity; all prerequisite authority stays server-side.
    private static final String STORY_CACHE_FILE =
        "saomd-main-story-progress-v1.json";
    private static final String STORY_PENDING_FILE =
        "saomd-main-story-pending-v1.json";
    private static final String STORY_API_BASE =
        "https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api";
    private static final int MAX_STORY_BYTES = 256 * 1024;
    private static final Object STORY_LOCK = new Object();
    private static final Object STORY_CACHE_MONITOR = new Object();
    private static final AtomicBoolean STORY_SYNC_IN_PROGRESS =
        new AtomicBoolean(false);
    private static volatile String STORY_CACHE;
    private static volatile long STORY_CACHE_AT_MS;

    // P4.26 one-time capability: immutable, hash-verified content updates are
    // fetched separately from the APK. This worker is READ-ONLY toward game
    // state/backend economy and may write only allowlisted app external files.
    private static final String CONTENT_TAG = "SAOMD_CONTENT";
    private static final String CONTENT_BASE =
        "https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-content";
    private static final int MAX_CONTENT_ASSETS = 128;
    private static final long MAX_CONTENT_BYTES = 64L * 1024L * 1024L;
    private static final int MAX_CONTENT_FILE_BYTES = 8 * 1024 * 1024;
    private static final AtomicBoolean CONTENT_SYNC_STARTED_THIS_PROCESS =
        new AtomicBoolean(false);
    private static final AtomicBoolean CONTENT_SYNC_IN_PROGRESS =
        new AtomicBoolean(false);
    private static volatile String CONTENT_SYNC_STATUS =
        "{\"scope\":\"saomd-content-sync-v1\",\"state\":\"idle\"}";

    private SaomdStandaloneScoutGateway() {}

    /** A code-only single-class nested worker; NO Frida token or HTTP URL. */
    private static final class ScoutNetworkTask implements Runnable {
        private final Context app;
        private final int id;
        private final String operation;
        private final int count;
        private final String digest;
        private final String ackKey;
        private final String ackReceipt;
        private final Runnable onOriginalGLThread;

        ScoutNetworkTask(Context app, int id, String operation,
                         int count, String digest, String key,
                         String receipt, Runnable callback) {
            this.app=app;this.id=id;this.operation=operation;this.count=count;
            this.digest=digest;this.ackKey=key;this.ackReceipt=receipt;
            this.onOriginalGLThread=callback;
        }
        @Override public void run() {
            if ("cache-preview".equals(operation)) {
                try {
                    String cached=preview(app);
                    if(cached == null || cached.length() < 2 ||
                            cached.length() > MAX_JOURNAL_BYTES)
                        throw new IllegalStateException("Scout preview cache bounds");
                    PREVIEW_CACHE=cached;
                    PREVIEW_CACHE_AT_MS=System.currentTimeMillis();
                } catch(Exception ignored) {
                    // Preserve last known-good preview; never mutate wallet.
                } finally {
                    PREVIEW_CACHE_IN_PROGRESS.set(false);
                    synchronized (PREVIEW_CACHE_MONITOR) {
                        PREVIEW_CACHE_MONITOR.notifyAll();
                    }
                }
                return;
            }
            String value;
            try {
                if ("preview".equals(operation)) {
                    value=preview(app);
                } else if ("draw".equals(operation)) {
                    value=confirmedDraw(app,count,digest);
                } else if ("ack".equals(operation)) {
                    boolean accepted=acknowledgeVerifiedNativeReadback(
                        app,ackKey,ackReceipt);
                    value=new JSONObject()
                        .put("scope","r5-scout-native-ack-result")
                        .put("acknowledged",accepted)
                        .put("requestKey",ackKey).toString();
                } else {
                    throw new IllegalStateException("Unexpected Scout worker operation");
                }
                if(value == null || value.length() < 2 ||
                        value.length() > MAX_JOURNAL_BYTES)
                    throw new IllegalStateException("Scout network response exceeds bound");
            } catch (Exception ignored) {
                // A charged result may have committed before HTTPS returned!
                // No automatic retry/new draw/native event/ACK deletion here.
                // AtomicFile journal and exact original key remain authoritative.
                value="{\"scope\":\"r5-scout-async-unavailable\",\"noAutomaticRetry\":true}";
            }
            synchronized (LOCK) {
                IN_FLIGHT.remove(id);
                ASYNC_RESULTS.put(id,value);
            }
            try {
                Class<?> original = Class.forName(
                    "org.cocos2dx.lib.Cocos2dxHelper");
                Method dispatch=original.getMethod("runOnGLThread",Runnable.class);
                if(!Modifier.isPublic(dispatch.getModifiers()) ||
                        !Modifier.isStatic(dispatch.getModifiers()) ||
                        dispatch.getReturnType()!=Void.TYPE)
                    throw new IllegalStateException("Original GL dispatcher ABI changed");
                // After the original GL callback executes, Frida calls
                // takeAsyncResult(id) exactly once. We NEVER call the
                // original C++ Scout GameApi native callback on HTTP worker.
                dispatch.invoke(null,onOriginalGLThread);
            }catch(Exception ignored){
                // Unsafe callback thread is NEVER substituted. This worker's
                // result remains unconsumed; after process restart the
                // durable draw journal protects wallet and ownership.
            }
        }
    }

    private static String contentSha256(File file) throws Exception {
        MessageDigest digest=MessageDigest.getInstance("SHA-256");
        try (InputStream in=new FileInputStream(file)) {
            byte[] buffer=new byte[16384];
            int n;
            while((n=in.read(buffer))!=-1) digest.update(buffer,0,n);
        }
        byte[] hash=digest.digest();
        StringBuilder out=new StringBuilder(64);
        for(byte b:hash) out.append(String.format("%02x",b & 0xff));
        return out.toString();
    }

    private static boolean validContentPath(String path) {
        return path != null &&
            path.matches("banner-preview/[A-Za-z0-9._-]+\\.png");
    }

    private static JSONObject fetchContentManifest() throws Exception {
        HttpsURLConnection conn=(HttpsURLConnection)new URL(
            CONTENT_BASE + "/manifest").openConnection();
        try {
            conn.setInstanceFollowRedirects(false);
            conn.setConnectTimeout(5000);
            conn.setReadTimeout(15000);
            conn.setRequestMethod("GET");
            conn.setRequestProperty("Accept","application/json");
            conn.setRequestProperty("Cache-Control","no-store");
            int status=conn.getResponseCode();
            if(status!=200)
                throw new IllegalStateException("Content manifest HTTP "+status);
            JSONObject manifest=new JSONObject(new String(
                readLimited(conn.getInputStream(),1024*1024),
                StandardCharsets.UTF_8));
            if(!"saomd-content-manifest-v1".equals(manifest.getString("scope")) ||
                    manifest.getInt("min_client_build")>555 ||
                    manifest.getInt("max_client_build")<555 ||
                    !manifest.has("assets"))
                throw new IllegalStateException("Content manifest compatibility rejected");
            JSONArray assets=manifest.getJSONArray("assets");
            if(assets.length()>MAX_CONTENT_ASSETS)
                throw new IllegalStateException("Content manifest asset count exceeds cap");
            long total=0;
            for(int i=0;i<assets.length();i++) {
                JSONObject asset=assets.getJSONObject(i);
                String path=asset.getString("path");
                String sha=asset.getString("sha256");
                int size=asset.getInt("size_bytes");
                if(!validContentPath(path) ||
                        !sha.matches("[0-9a-f]{64}") ||
                        size<1 || size>MAX_CONTENT_FILE_BYTES ||
                        !"image/png".equals(asset.getString("mime_type")))
                    throw new IllegalStateException("Content manifest asset rejected");
                total+=size;
                if(total>MAX_CONTENT_BYTES)
                    throw new IllegalStateException("Content manifest bytes exceed cap");
            }
            if(manifest.getLong("total_download_bytes")!=total)
                throw new IllegalStateException("Content manifest total mismatch");
            return manifest;
        } finally {
            conn.disconnect();
        }
    }

    private static boolean syncContentAsset(Context app, JSONObject asset)
            throws Exception {
        String path=asset.getString("path");
        String expectedSha=asset.getString("sha256");
        int expectedBytes=asset.getInt("size_bytes");
        if(!validContentPath(path) ||
                !expectedSha.matches("[0-9a-f]{64}") ||
                expectedBytes<1 || expectedBytes>MAX_CONTENT_FILE_BYTES)
            throw new IllegalStateException("Content asset contract rejected");

        File external=app.getExternalFilesDir(null);
        if(external==null) throw new IllegalStateException("External files unavailable");
        File root=new File(external,"banner-preview");
        if(!root.exists() && !root.mkdirs() && !root.isDirectory())
            throw new IllegalStateException("Content directory unavailable");
        File target=new File(root,new File(path).getName());

        if(target.isFile() && target.length()==expectedBytes &&
                expectedSha.equals(contentSha256(target)))
            return false;

        String encoded=URLEncoder.encode(path,"UTF-8");
        HttpsURLConnection conn=(HttpsURLConnection)new URL(
            CONTENT_BASE + "/asset?path=" + encoded).openConnection();
        AtomicFile atomic=new AtomicFile(target);
        FileOutputStream out=null;
        try {
            conn.setInstanceFollowRedirects(false);
            conn.setConnectTimeout(5000);
            conn.setReadTimeout(20000);
            conn.setRequestMethod("GET");
            conn.setRequestProperty("Accept","image/png");
            int status=conn.getResponseCode();
            if(status!=200)
                throw new IllegalStateException("Content asset HTTP "+status);
            int declared=conn.getContentLength();
            if(declared>=0 && declared!=expectedBytes)
                throw new IllegalStateException("Content asset length header mismatch");

            MessageDigest digest=MessageDigest.getInstance("SHA-256");
            int total=0;
            out=atomic.startWrite();
            try(InputStream in=conn.getInputStream()) {
                byte[] buffer=new byte[16384];
                int n;
                while((n=in.read(buffer))!=-1) {
                    total+=n;
                    if(total>expectedBytes)
                        throw new IllegalStateException("Content asset exceeds expected bytes");
                    out.write(buffer,0,n);
                    digest.update(buffer,0,n);
                }
            }
            if(total!=expectedBytes)
                throw new IllegalStateException("Content asset truncated");
            StringBuilder actual=new StringBuilder(64);
            for(byte b:digest.digest()) actual.append(String.format("%02x",b & 0xff));
            if(!expectedSha.equals(actual.toString()))
                throw new IllegalStateException("Content asset SHA-256 mismatch");
            atomic.finishWrite(out);
            out=null;
            if(!target.isFile() || target.length()!=expectedBytes ||
                    !expectedSha.equals(contentSha256(target)))
                throw new IllegalStateException("Installed content verification failed");
            return true;
        } catch(Exception failure) {
            if(out!=null) atomic.failWrite(out);
            throw failure;
        } finally {
            conn.disconnect();
        }
    }

    private static void setContentSyncStatus(String state, int revision,
                                              int downloaded, int skipped,
                                              long downloadedBytes) {
        try {
            CONTENT_SYNC_STATUS=new JSONObject()
                .put("scope","saomd-content-sync-v1")
                .put("state",state)
                .put("revision",revision)
                .put("downloaded",downloaded)
                .put("skipped",skipped)
                .put("downloadedBytes",downloadedBytes)
                .toString();
        } catch(Exception ignored) {
            CONTENT_SYNC_STATUS=
                "{\"scope\":\"saomd-content-sync-v1\",\"state\":\"status-error\"}";
        }
    }

    private static final class StoryNetworkTask implements Runnable {
        private final Context app;
        private final String operation;
        private final long questId;
        private final long nativeStageId;
        private final String clearKind;
        private final String requestKey;

        StoryNetworkTask(Context app, String operation, long questId,
                         long nativeStageId, String clearKind,
                         String requestKey) {
            this.app=app;this.operation=operation;this.questId=questId;
            this.nativeStageId=nativeStageId;this.clearKind=clearKind;
            this.requestKey=requestKey;
        }

        @Override public void run() {
            boolean retryPending=false;
            try {
                JSONObject result;
                if ("sync".equals(operation)) {
                    result=storyApi(app,"progress",null);
                } else if ("clear".equals(operation)) {
                    JSONObject body=new JSONObject()
                        .put("quest_id",questId)
                        .put("native_stage_id",
                            "battle".equals(clearKind)?nativeStageId:JSONObject.NULL)
                        .put("clear_kind",clearKind)
                        .put("request_key",requestKey);
                    result=storyApi(app,"clear",body);
                } else {
                    throw new IllegalStateException("Unexpected story worker operation");
                }
                validateStoryProgress(app,result);
                persistStoryCache(app,result);
                if ("clear".equals(operation)) {
                    synchronized(STORY_LOCK) {
                        JSONObject pending=readStoryPending(app);
                        if(pending!=null &&
                           requestKey.equals(pending.getString("request_key")))
                            clearStoryPending(app);
                    }
                } else {
                    retryPending=true;
                }
            } catch(Exception ignored) {
                // A POST may already have committed. Keep the exact durable
                // request key and retry only that same completion later.
            } finally {
                STORY_SYNC_IN_PROGRESS.set(false);
                // Chain a journaled clear BEFORE waking any native waiter.
                // Otherwise a waiter can observe the just-finished GET cache
                // during the tiny gap before the clear worker starts.
                if(retryPending) retryPendingStoryClearFromNative();
                synchronized(STORY_CACHE_MONITOR) {
                    STORY_CACHE_MONITOR.notifyAll();
                }
            }
        }
    }

        private static final class ContentSyncTask implements Runnable {
        private final Context app;
        ContentSyncTask(Context app) { this.app=app; }
        @Override public void run() {
            int revision=0,downloaded=0,skipped=0;
            long downloadedBytes=0;
            try {
                JSONObject manifest=fetchContentManifest();
                revision=manifest.getInt("revision");
                JSONArray assets=manifest.getJSONArray("assets");
                for(int i=0;i<assets.length();i++) {
                    JSONObject asset=assets.getJSONObject(i);
                    boolean changed=syncContentAsset(app,asset);
                    if(changed) {
                        downloaded++;
                        downloadedBytes+=asset.getInt("size_bytes");
                        Log.i(CONTENT_TAG,"p426-downloaded " + asset.getString("path"));
                    } else {
                        skipped++;
                        Log.i(CONTENT_TAG,"p426-current " + asset.getString("path"));
                    }
                }
                setContentSyncStatus("complete",revision,downloaded,skipped,downloadedBytes);
                Log.i(CONTENT_TAG,"p426-sync-complete revision=" + revision +
                    " downloaded=" + downloaded + " skipped=" + skipped +
                    " bytes=" + downloadedBytes);
            } catch(Exception ignored) {
                setContentSyncStatus("failed",revision,downloaded,skipped,downloadedBytes);
                Log.w(CONTENT_TAG,"p426-sync-failed");
            } finally {
                CONTENT_SYNC_IN_PROGRESS.set(false);
            }
        }
    }

    /**
     * Starts at most one immutable-content sync per process. Existing P4.20
     * ARM64 already calls refreshPreviewCacheAsync() during ordinary boot, so
     * P4.26 needs only a BASE/classes2.dex update; the proven Scout ARM64
     * remains byte-identical.
     */
    public static boolean startContentSyncFromNative() {
        if(!CONTENT_SYNC_STARTED_THIS_PROCESS.compareAndSet(false,true))
            return false;
        final Context app;
        try {
            app=processApp();
        } catch(Exception unavailable) {
            CONTENT_SYNC_STARTED_THIS_PROCESS.set(false);
            return false;
        }
        if(!CONTENT_SYNC_IN_PROGRESS.compareAndSet(false,true)) {
            CONTENT_SYNC_STARTED_THIS_PROCESS.set(false);
            return false;
        }
        setContentSyncStatus("running",0,0,0,0);
        Log.i(CONTENT_TAG,"p426-sync-start");
        try {
            new Thread(new ContentSyncTask(app),"SAOMD-Content-Sync").start();
            return true;
        } catch(Exception failure) {
            CONTENT_SYNC_IN_PROGRESS.set(false);
            CONTENT_SYNC_STARTED_THIS_PROCESS.set(false);
            setContentSyncStatus("failed",0,0,0,0);
            return false;
        }
    }

    public static String contentSyncStatusFromNative() {
        return CONTENT_SYNC_STATUS;
    }

    /**
     * Dedicated read-only proof worker. It invokes the exact installed v0.5a
     * verifier, then independently requires a fresh same-account authenticated
     * /owned-profile validation with the existing private installation
     * credential. The original readOnlySync() returns void and may absorb
     * failures internally, so its return alone is intentionally NEVER treated
     * as proof. No draw, wallet or journal write occurs here.
     */
    private static final class OriginalVerifierProbeTask implements Runnable {
        private final Context app;
        OriginalVerifierProbeTask(Context app) { this.app=app; }
        @Override public void run() {
            try {
                refreshOriginalV05aVerifier(app);
                JSONObject verifiedOwned=scoutApi(app, "owned", null);
                persistOwnedCache(app, verifiedOwned);
                publishAuthenticatedOwnedProof(verifiedOwned);
            } catch (Exception ignored) {
                // Failed verifier attempts do not advance proof state.
            } finally {
                ORIGINAL_VERIFIER_PROBE_IN_PROGRESS.set(false);
            }
        }
    }

    private static Context processApp() throws Exception {
        Class<?> activityThread=Class.forName("android.app.ActivityThread");
        Method current=activityThread.getMethod("currentApplication");
        Object value=current.invoke(null);
        if(!(value instanceof Context))
            throw new IllegalStateException("Android application Context unavailable");
        return ((Context)value).getApplicationContext();
    }

    /**
     * Starts a READ-ONLY authenticated preview refresh without any callback
     * object crossing JNI. This exists specifically for the ARM64 native
     * Scout path where Frida Java.available is false. No draw/write occurs.
     */
    public static boolean refreshPreviewCacheAsync() {
        // P4.26 content and P4.36 main-story sync piggyback on the already
        // proven P4.20 boot-time cache prime. Both are background-only.
        startContentSyncFromNative();
        startStoryProgressSyncFromNative();
        if(!PREVIEW_CACHE_IN_PROGRESS.compareAndSet(false,true)) return false;
        final Context app;
        try {
            app=processApp();
        } catch(Exception unavailable) {
            PREVIEW_CACHE_IN_PROGRESS.set(false);
            return false;
        }
        try {
            new Thread(new ScoutNetworkTask(app,0,"cache-preview",0,null,
                null,null,null),"SAOMD-Scout-Preview-Cache").start();
            return true;
        } catch(Exception failure) {
            PREVIEW_CACHE_IN_PROGRESS.set(false);
            return false;
        }
    }

    /**
     * Fast, network-free getter for the original native Scout GL callback.
     * A stale value is withheld rather than silently presenting old pricing.
     */
    public static String cachedPreview() {
        String value=PREVIEW_CACHE;
        long at=PREVIEW_CACHE_AT_MS;
        if(value == null || at <= 0) return null;
        long age=System.currentTimeMillis()-at;
        if(age < 0 || age > 120000L) return null;
        return value;
    }

    public static long cachedPreviewAgeMs() {
        long at=PREVIEW_CACHE_AT_MS;
        if(at <= 0) return -1L;
        long age=System.currentTimeMillis()-at;
        return age < 0 ? -1L : age;
    }

    /**
     * P4.3 first-open fallback. HTTPS still runs only on the app-owned preview
     * worker; the original Scout GL callback may wait only for an already
     * running cache refresh, bounded to <=1500 ms. No network request is
     * initiated by this method.
     */
    public static String awaitCachedPreviewFromNative(int timeoutMs) throws Exception {
        if (timeoutMs < 0 || timeoutMs > 1500)
            throw new IllegalArgumentException("Scout cache wait outside bounded limit");
        String value=cachedPreview();
        if (value != null || timeoutMs == 0) return value;
        long deadline=System.currentTimeMillis()+timeoutMs;
        synchronized (PREVIEW_CACHE_MONITOR) {
            while (PREVIEW_CACHE_IN_PROGRESS.get()) {
                long remaining=deadline-System.currentTimeMillis();
                if (remaining <= 0) break;
                PREVIEW_CACHE_MONITOR.wait(remaining);
                value=cachedPreview();
                if (value != null) return value;
            }
        }
        return cachedPreview();
    }

    /**
     * Restore the last same-account authenticated owned snapshot as a
     * process-local precharge baseline. This does NOT authorize a charge by
     * itself: confirmedDraw() immediately fetches fresh /owned-profile and
     * requireFreshAuthenticatedOwnedProof() demands exact snapshot equality
     * before any new intent or POST can be created.
     */
    public static int restoreCachedOwnedProofEpochFromNative() throws Exception {
        JSONObject cached=readOwnedCache(processApp());
        if (cached == null) return 0;
        return publishAuthenticatedOwnedProof(cached);
    }

    private static AtomicFile storyCache(Context context) {
        return new AtomicFile(new File(app(context).getNoBackupFilesDir(),
            STORY_CACHE_FILE));
    }

    private static AtomicFile storyPending(Context context) {
        return new AtomicFile(new File(app(context).getNoBackupFilesDir(),
            STORY_PENDING_FILE));
    }

    private static void atomicWriteJson(AtomicFile target, JSONObject value)
            throws Exception {
        byte[] bytes=value.toString().getBytes(StandardCharsets.UTF_8);
        if(bytes.length<2 || bytes.length>MAX_STORY_BYTES)
            throw new IllegalStateException("Story JSON exceeds safe bounds");
        FileOutputStream out=target.startWrite();
        try {
            out.write(bytes);
            target.finishWrite(out);
        } catch(Exception e) {
            target.failWrite(out);
            throw e;
        }
    }

    private static void validateStoryIdArray(JSONArray values, String name)
            throws Exception {
        if(values.length()>512)
            throw new IllegalStateException("Story "+name+" exceeds safe count");
        long previous=-1;
        Set<Long> seen=new HashSet<>();
        for(int i=0;i<values.length();i++) {
            long id=values.getLong(i);
            if(id<1 || !seen.add(id) || id<previous)
                throw new IllegalStateException("Story "+name+" invalid");
            previous=id;
        }
    }

    private static void validateStoryProgress(Context context, JSONObject value)
            throws Exception {
        if(!"registered-main-story-progress".equals(value.getString("scope")) ||
           value.getInt("version")!=1 || value.getInt("build")!=555 ||
           !value.getBoolean("complete") ||
           value.getLong("missionUnlockQuestId")!=1002001L)
            throw new IllegalStateException("Registered main-story response invalid");
        JSONArray worlds=value.getJSONArray("worldIds");
        if(worlds.length()!=3 || worlds.getInt(0)!=1001 ||
           worlds.getInt(1)!=1002 || worlds.getInt(2)!=1003)
            throw new IllegalStateException("Main-story world scope invalid");
        validateStoryIdArray(value.getJSONArray("clearedQuestIds"),"cleared");
        validateStoryIdArray(value.getJSONArray("unlockedQuestIds"),"unlocked");
        validateStoryIdArray(value.getJSONArray("lockedQuestIds"),"locked");
        validateStoryIdArray(value.getJSONArray("unlockedStageIds"),"stages");
        JSONObject registration=existingPublicReceipt(app(context));
        if(registration==null ||
           !registration.getString("player_id").equals(value.getString("playerId")))
            throw new IllegalStateException("Main-story account mismatch");
        boolean mission=value.getBoolean("missionUnlocked");
        JSONArray cleared=value.getJSONArray("clearedQuestIds");
        boolean contains=false;
        for(int i=0;i<cleared.length();i++)
            if(cleared.getLong(i)==1002001L){contains=true;break;}
        if(mission!=contains)
            throw new IllegalStateException("Mission unlock disagrees with cleared Quest 2-1");
    }

    private static JSONObject storyApi(Context context, String operation,
                                       JSONObject payload) throws Exception {
        Context application=app(context);
        existingPublicReceipt(application);
        final boolean post;
        final String endpoint;
        if("progress".equals(operation)) {
            post=false;endpoint="/v1/story/progress";
            if(payload!=null) throw new IllegalArgumentException("Story GET body forbidden");
        } else if("clear".equals(operation)) {
            post=true;endpoint="/v1/story/clear";
            if(payload==null || payload.length()!=4 ||
               !payload.getString("clear_kind").matches("battle|story") ||
               !payload.getString("request_key").matches(
                    "story_[A-Za-z0-9_-]{20,90}"))
                throw new IllegalArgumentException("Story clear payload invalid");
        } else {
            throw new IllegalArgumentException("Unsupported story route");
        }
        HttpsURLConnection conn=(HttpsURLConnection)new URL(
            STORY_API_BASE+endpoint).openConnection();
        try {
            conn.setInstanceFollowRedirects(false);
            conn.setConnectTimeout(5000);
            conn.setReadTimeout(15000);
            conn.setRequestMethod(post?"POST":"GET");
            conn.setRequestProperty("Accept","application/json");
            conn.setRequestProperty("Cache-Control","no-store");
            conn.setRequestProperty("Authorization",
                "Bearer "+existingCredential(application));
            if(post) {
                byte[] bytes=payload.toString().getBytes(StandardCharsets.UTF_8);
                if(bytes.length>4096)
                    throw new IllegalStateException("Story clear request too large");
                conn.setDoOutput(true);
                conn.setRequestProperty("Content-Type","application/json");
                conn.setFixedLengthStreamingMode(bytes.length);
                try(OutputStream out=conn.getOutputStream()){out.write(bytes);}
            }
            int status=conn.getResponseCode();
            if(status!=200)
                throw new IllegalStateException("Restricted Story API HTTP "+status);
            JSONObject result=new JSONObject(new String(
                readLimited(conn.getInputStream(),MAX_STORY_BYTES),
                StandardCharsets.UTF_8));
            validateStoryProgress(application,result);
            return result;
        } finally {
            conn.disconnect();
        }
    }

    private static void persistStoryCache(Context context, JSONObject progress)
            throws Exception {
        validateStoryProgress(context,progress);
        atomicWriteJson(storyCache(context),progress);
        STORY_CACHE=progress.toString();
        STORY_CACHE_AT_MS=System.currentTimeMillis();
    }

    private static JSONObject readStoryCache(Context context) throws Exception {
        String memory=STORY_CACHE;
        if(memory!=null) {
            JSONObject value=new JSONObject(memory);
            validateStoryProgress(context,value);
            return value;
        }
        AtomicFile source=storyCache(context);
        File file=source.getBaseFile();
        if(!file.exists()&&!new File(file.getPath()+".bak").exists())return null;
        byte[] bytes=source.readFully();
        if(bytes.length<2||bytes.length>MAX_STORY_BYTES)
            throw new IllegalStateException("Story cache corrupted");
        JSONObject value=new JSONObject(new String(bytes,StandardCharsets.UTF_8));
        validateStoryProgress(context,value);
        STORY_CACHE=value.toString();
        STORY_CACHE_AT_MS=System.currentTimeMillis();
        return value;
    }

    private static JSONObject readStoryPending(Context context) throws Exception {
        AtomicFile source=storyPending(context);
        File file=source.getBaseFile();
        if(!file.exists()&&!new File(file.getPath()+".bak").exists())return null;
        byte[] bytes=source.readFully();
        if(bytes.length<30||bytes.length>4096)
            throw new IllegalStateException("Story pending journal corrupted");
        JSONObject value=new JSONObject(new String(bytes,StandardCharsets.UTF_8));
        String kind=value.getString("clear_kind");
        long quest=value.getLong("quest_id");
        long stage=value.isNull("native_stage_id")?0:value.getLong("native_stage_id");
        if(value.getInt("version")!=1 ||
           !"registered-main-story-clear-intent".equals(value.getString("scope")) ||
           quest<1 || (!"battle".equals(kind)&&!"story".equals(kind)) ||
           ("battle".equals(kind)&&stage<1) ||
           ("story".equals(kind)&&stage!=0) ||
           !value.getString("request_key").matches("story_[A-Za-z0-9_-]{20,90}"))
            throw new IllegalStateException("Story pending journal invalid");
        return value;
    }

    private static void clearStoryPending(Context context) {
        AtomicFile file=storyPending(context);
        file.delete();
    }

    public static boolean startStoryProgressSyncFromNative() {
        if(!STORY_SYNC_IN_PROGRESS.compareAndSet(false,true))return false;
        final Context application;
        try{application=processApp();}
        catch(Exception e){STORY_SYNC_IN_PROGRESS.set(false);return false;}
        try {
            new Thread(new StoryNetworkTask(application,"sync",0,0,null,null),
                "SAOMD-Story-Sync").start();
            return true;
        } catch(Exception e) {
            STORY_SYNC_IN_PROGRESS.set(false);
            return false;
        }
    }

    public static String cachedStoryProgressFromNative() throws Exception {
        JSONObject value=readStoryCache(processApp());
        if(value==null)return "{\"cached\":false}";
        return new JSONObject().put("cached",true)
            .put("progress",value).toString();
    }

    public static boolean submitStoryClearFromNative(long questId,
            long nativeStageId, String clearKind) {
        if(questId<1 || (!"battle".equals(clearKind)&&!"story".equals(clearKind)) ||
           ("battle".equals(clearKind)&&nativeStageId<1) ||
           ("story".equals(clearKind)&&nativeStageId!=0))
            return false;
        final Context application;
        try{application=processApp();}
        catch(Exception e){return false;}
        try {
            // Durably journal FIRST. If the boot-time GET is still running,
            // its finally block will retry this exact request key.
            final JSONObject pending;
            synchronized(STORY_LOCK) {
                JSONObject previous=readStoryPending(application);
                if(previous!=null) {
                    long oldStage=previous.isNull("native_stage_id")?0:
                        previous.getLong("native_stage_id");
                    if(previous.getLong("quest_id")!=questId ||
                       !previous.getString("clear_kind").equals(clearKind) ||
                       oldStage!=nativeStageId)
                        return false;
                    pending=previous;
                } else {
                    byte[] random=new byte[18];
                    new SecureRandom().nextBytes(random);
                    String key="story_"+Base64.encodeToString(random,
                        Base64.URL_SAFE|Base64.NO_PADDING|Base64.NO_WRAP);
                    pending=new JSONObject()
                        .put("version",1)
                        .put("scope","registered-main-story-clear-intent")
                        .put("quest_id",questId)
                        .put("native_stage_id",
                            "battle".equals(clearKind)?nativeStageId:JSONObject.NULL)
                        .put("clear_kind",clearKind)
                        .put("request_key",key);
                    atomicWriteJson(storyPending(application),pending);
                }
            }
            if(!STORY_SYNC_IN_PROGRESS.compareAndSet(false,true))
                return true; // durable pending intent will be retried, not lost
            try {
                long stage=pending.isNull("native_stage_id")?0:
                    pending.getLong("native_stage_id");
                new Thread(new StoryNetworkTask(application,"clear",
                    pending.getLong("quest_id"),stage,
                    pending.getString("clear_kind"),
                    pending.getString("request_key")),
                    "SAOMD-Story-Clear").start();
                return true;
            } catch(Exception e) {
                STORY_SYNC_IN_PROGRESS.set(false);
                return true; // journal remains for bounded later retry
            }
        } catch(Exception e) {
            return false;
        }
    }

    public static boolean submitStoryBattleClearFromNative(long questId,
                                                            long nativeStageId) {
        return submitStoryClearFromNative(questId,nativeStageId,"battle");
    }

    public static boolean submitStoryReadClearFromNative(long questId) {
        return submitStoryClearFromNative(questId,0,"story");
    }

    public static boolean retryPendingStoryClearFromNative() {
        if(STORY_SYNC_IN_PROGRESS.get())return false;
        final Context application;
        try{application=processApp();}catch(Exception e){return false;}
        try {
            JSONObject pending=readStoryPending(application);
            if(pending==null)return false;
            long stage=pending.isNull("native_stage_id")?0:
                pending.getLong("native_stage_id");
            return submitStoryClearFromNative(pending.getLong("quest_id"),stage,
                pending.getString("clear_kind"));
        } catch(Exception e) {
            return false;
        }
    }

    public static String awaitStoryProgressFromNative(int timeoutMs)
            throws Exception {
        if(timeoutMs<0 || timeoutMs>1500)
            throw new IllegalArgumentException("Story cache wait outside bounded limit");
        final Context application=processApp();
        JSONObject value=readStoryCache(application);
        JSONObject pending=readStoryPending(application);
        if(timeoutMs==0 || (value!=null && pending==null))
            return value==null?"{\"cached\":false}":
                new JSONObject().put("cached",true).put("progress",value).toString();

        // A durable clear may have been journaled while the boot GET was
        // finishing, or a prior worker launch may have failed. Start only the
        // SAME pending idempotent request; never invent a replacement key.
        if(pending!=null && !STORY_SYNC_IN_PROGRESS.get())
            retryPendingStoryClearFromNative();

        long deadline=System.currentTimeMillis()+timeoutMs;
        synchronized(STORY_CACHE_MONITOR) {
            while(true) {
                pending=readStoryPending(application);
                if(pending==null && !STORY_SYNC_IN_PROGRESS.get()) {
                    value=readStoryCache(application);
                    break;
                }
                long remaining=deadline-System.currentTimeMillis();
                if(remaining<=0)break;
                STORY_CACHE_MONITOR.wait(remaining);
                value=readStoryCache(application);
            }
        }
        return value==null?"{\"cached\":false}":
            new JSONObject().put("cached",true).put("progress",value).toString();
    }

    public static long storyCacheAgeMsFromNative() {
        long at=STORY_CACHE_AT_MS;
        if(at<=0)return -1L;
        long age=System.currentTimeMillis()-at;
        return age<0?-1L:age;
    }

    /** Nonblocking entry on the original Cocos native UI/GL thread. */
    public static boolean submitAsync(Context context, int id, String operation,
                                      int count, String digest,
                                      Runnable onOriginalGLThread) throws Exception {
        if(id < 1 || id > 0x7fffffff || onOriginalGLThread == null ||
                (!"preview".equals(operation) && !"draw".equals(operation)) ||
                ("draw".equals(operation) && ((count != 1 && count != 11) ||
                   digest == null || !digest.matches("[0-9a-f]{64}"))))
            throw new IllegalArgumentException("Invalid scoped in-game Scout async operation");
        Context app=app(context);
        synchronized(LOCK){
            if(!IN_FLIGHT.isEmpty() || !ASYNC_RESULTS.isEmpty() ||
                    !IN_FLIGHT.add(id))
                return false;
        }
        try {
            new Thread(new ScoutNetworkTask(app,id,operation,count,digest,
                null,null,onOriginalGLThread),"SAOMD-Scout-HTTPS").start();
            return true;
        }catch(Exception failure){
            synchronized(LOCK){IN_FLIGHT.remove(id);}
            return false;
        }
    }

    /** Original GL thread consumes its own specific worker response ONCE. */
    public static String takeAsyncResult(int id) {
        synchronized(LOCK){
            String value=ASYNC_RESULTS.remove(id);
            if(value == null)throw new IllegalStateException(
                "No completed matching original Scout GL operation");
            return value;
        }
    }

    private static byte[] readLimited(InputStream source, int maxBytes) throws Exception {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buffer = new byte[4096];
        int n;
        while ((n = source.read(buffer)) != -1) {
            if (out.size() + n > maxBytes)
                throw new IllegalStateException("Scout response exceeds safe size");
            out.write(buffer, 0, n);
        }
        return out.toByteArray();
    }

    /**
     * This exact v0.5a signed BASE already has a PRIVATE STATIC
     * SaomdStandaloneIdentity.credential(Context):String.
     * DO NOT recompile/replace the existing identity class: the historical
     * repo's similarly named Java source is NOT bytecode/ABI equivalent to
     * the real installed DEX. Invoke the original pinned method INSIDE Java;
     * never return it to Frida/GumJS or include it in log/receipt/catalgoue.
     */
    private static String existingCredential(Context context) throws Exception {
        Context app = app(context);
        // A previously saved public receipt must exist BEFORE touching the
        // original private credential method (it can otherwise make a NEW
        // first-install secret). Never generate/rotate identity for Scout.
        existingPublicReceipt(app);
        Class<?> original = Class.forName(
            "org.cocos2dx.lib.SaomdStandaloneIdentity");
        Method method = original.getDeclaredMethod("credential", Context.class);
        if (!Modifier.isPrivate(method.getModifiers()) ||
                !Modifier.isStatic(method.getModifiers()) ||
                method.getReturnType() != String.class)
            throw new IllegalStateException("Pinned installed credential ABI changed");
        method.setAccessible(true);
        Object value = method.invoke(null, app);
        if (!(value instanceof String) ||
                !((String) value).matches("[A-Za-z0-9_-]{43}"))
            throw new IllegalStateException("Existing registered Scout credential invalid");
        return (String) value;
    }

    private static JSONObject existingPublicReceipt(Context context) throws Exception {
        Context app = app(context);
        File receiptFile = new File(app.getNoBackupFilesDir(),
            "saomd-public-player-v1.json");
        if (!receiptFile.exists() &&
                !new File(receiptFile.getPath() + ".bak").exists())
            throw new IllegalStateException("Existing registration not complete");
        byte[] bytes = new AtomicFile(receiptFile).readFully();
        if (bytes.length < 30 || bytes.length > 2048)
            throw new IllegalStateException("Existing public registration invalid");
        JSONObject info = new JSONObject(new String(bytes, StandardCharsets.UTF_8));
        if (!info.getString("player_code").matches("SAO-[0-9A-F]{20}") ||
                !info.getString("player_id").matches(
                    "[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}"))
            throw new IllegalStateException("Existing public registration format invalid");
        return info;
    }

    /**
     * ORIGINAL v0.5a verified refresh, not an independent/forged Boolean:
     * installed SaomdStandaloneProfile.readOnlySync(Context,String) performs
     * /me, /player-state and OwnedProfile.readOnly against the same secret.
     * The existing Frida same-thread v0.5a hook MUST independently publish
     * a newer verified owned generation or the Scout native client refuses
     * to deliver/ACK the charged result. The original method itself returns
     * void and may catch network failures; a return alone is NEVER proof.
     */
    private static void refreshOriginalV05aVerifier(Context context) throws Exception {
        Context app = app(context);
        Class<?> original = Class.forName(
            "org.cocos2dx.lib.SaomdStandaloneProfile");
        Method method = original.getDeclaredMethod(
            "readOnlySync", Context.class, String.class);
        if (!Modifier.isPublic(method.getModifiers()) ||
                !Modifier.isStatic(method.getModifiers()) ||
                method.getReturnType() != Void.TYPE)
            throw new IllegalStateException("Pinned original v0.5a verifier ABI changed");
        method.invoke(null, app, existingCredential(app));
    }

    private static JSONObject scoutApi(Context context, String operation,
                                           JSONObject drawRequest) throws Exception {
        if (context == null) throw new IllegalArgumentException("Missing app Context");
        Context app = context.getApplicationContext();
        JSONObject registration = existingPublicReceipt(app);
        if (registration == null) throw new IllegalStateException("Registration not complete");
        final String endpoint;
        final boolean post;
        if ("catalog".equals(operation)) {
            endpoint = "/v1/scout/catalog"; post = false;
        } else if ("owned".equals(operation)) {
            endpoint = "/v1/owned-profile"; post = false;
        } else if ("draw".equals(operation)) {
            endpoint = "/v1/gacha/draw"; post = true;
        } else {
            throw new IllegalArgumentException("Unsupported private Scout route");
        }
        if (!post && drawRequest != null)
            throw new IllegalArgumentException("GET cannot change Scout state");
        JSONObject payload = null;
        if (post) {
            // Only one explicit/default character banner is enabled during M8.
            // The action must originate from the separately scoped original
            // in-game confirmation hook and an atomic on-device draw journal.
            if (drawRequest == null || drawRequest.length() != 4 ||
                    !"personal-client555".equals(drawRequest.getString("banner_id")))
                throw new IllegalArgumentException("Invalid default Scout draw payload");
            int count = drawRequest.getInt("count");
            String key = drawRequest.getString("request_key");
            String digest = drawRequest.getString("expected_catalog_digest");
            if ((count != 1 && count != 11) ||
                    !key.matches("[A-Za-z0-9_-]{8,100}") ||
                    !digest.matches("[0-9a-f]{64}"))
                throw new IllegalArgumentException("Invalid quoted Scout draw");
            payload = new JSONObject()
                    .put("banner_id", "personal-client555").put("count", count)
                    .put("request_key", key).put("expected_catalog_digest", digest);
        }
        HttpsURLConnection conn = (HttpsURLConnection) new URL(
            "https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-api" +
            endpoint).openConnection();
        try {
            conn.setInstanceFollowRedirects(false);
            conn.setConnectTimeout(5000); conn.setReadTimeout(15000);
            conn.setRequestMethod(post ? "POST" : "GET");
            conn.setRequestProperty("Accept", "application/json");
            conn.setRequestProperty("Cache-Control", "no-store");
            conn.setRequestProperty("Authorization", "Bearer " + existingCredential(app));
            if (post) {
                byte[] bytes = payload.toString().getBytes(StandardCharsets.UTF_8);
                conn.setDoOutput(true);
                conn.setRequestProperty("Content-Type", "application/json");
                conn.setFixedLengthStreamingMode(bytes.length);
                try (java.io.OutputStream out = conn.getOutputStream()) {
                    out.write(bytes);
                }
            }
            int status = conn.getResponseCode();
            if (status != 200)
                throw new IllegalStateException("Restricted Scout API HTTP " + status);
            JSONObject result = new JSONObject(new String(
                    readLimited(conn.getInputStream(), 1024 * 1024),
                    StandardCharsets.UTF_8));
            if ("owned".equals(operation)) {
                if (!"registered-owned-profile".equals(result.getString("scope")) ||
                        result.getInt("build") != 555 ||
                        !result.getBoolean("complete") ||
                        !registration.getString("player_code").equals(
                            result.getJSONObject("player").getString("player_code")) ||
                        !registration.getString("player_id").equals(
                            result.getJSONObject("player").getString("id")))
                    throw new IllegalStateException("Scout owned profile/registration mismatch");
            } else if ("catalog".equals(operation)) {
                if (!"registered-live-scout-catalog".equals(result.getString("scope")) ||
                        result.getInt("build") != 555 ||
                        !"personal-client555".equals(result.getString("defaultBannerId")) ||
                        !result.has("drawsEnabled") ||
                        !result.getString("catalogDigest").matches("[0-9a-f]{64}"))
                    throw new IllegalStateException("Default Scout live catalogue unavailable");
            } else if (!"personal-client555".equals(result.getString("banner_id")) ||
                    !payload.getString("expected_catalog_digest").equals(
                        result.getString("expected_catalog_digest"))) {
                throw new IllegalStateException("Scout draw confirmation/revision mismatch");
            }
            return result;
        } finally {
            conn.disconnect();
        }
    }

    private static Context app(Context context) {
        if (context == null) throw new IllegalArgumentException("App Context required");
        return context.getApplicationContext();
    }

    private static AtomicFile journal(Context context) {
        return new AtomicFile(new File(app(context).getNoBackupFilesDir(), FILE));
    }

    private static JSONObject readPending(Context context) throws Exception {
        AtomicFile source = journal(context);
        File file = source.getBaseFile();
        if (!file.exists() && !new File(file.getPath() + ".bak").exists()) return null;
        byte[] bytes = source.readFully();
        if (bytes.length < 10 || bytes.length > MAX_JOURNAL_BYTES)
            throw new IllegalStateException("Scout draw journal corrupted; never discard a pending charge");
        JSONObject value = new JSONObject(new String(bytes, StandardCharsets.UTF_8));
        if (!"r5-registered-scout-intent".equals(value.getString("scope")) ||
                value.getInt("version") != 1 ||
                !value.getString("key").matches("scout_[A-Za-z0-9_-]{24,64}") ||
                !value.getString("catalogDigest").matches("[0-9a-f]{64}") ||
                (value.getInt("count") != 1 && value.getInt("count") != 11) ||
                !"personal-client555".equals(value.getString("bannerId")) ||
                !value.has("before"))
            throw new IllegalStateException("Unexpected persisted Scout intent; no new charge allowed");
        return value;
    }

    private static void persist(Context context, JSONObject record) throws Exception {
        byte[] bytes = record.toString().getBytes(StandardCharsets.UTF_8);
        if (bytes.length > MAX_JOURNAL_BYTES)
            throw new IllegalStateException("Scout draw journal exceeds safe size");
        AtomicFile target = journal(context);
        FileOutputStream out = target.startWrite();
        try {
            out.write(bytes); target.finishWrite(out);
        } catch (Exception e) {
            target.failWrite(out);
            throw e;
        }
    }

    private static AtomicFile ownedCache(Context context) {
        return new AtomicFile(new File(app(context).getNoBackupFilesDir(), OWNED_CACHE_FILE));
    }

    private static void persistOwnedCache(Context context, JSONObject profile) throws Exception {
        if (!"registered-owned-profile".equals(profile.getString("scope")) ||
                profile.getInt("build") != 555 || !profile.getBoolean("complete"))
            throw new IllegalStateException("Authenticated owned cache profile invalid");
        ownedByMaster(profile);
        JSONObject registration=existingPublicReceipt(context);
        JSONObject player=profile.getJSONObject("player");
        if (!registration.getString("player_id").equals(player.getString("id")) ||
                !registration.getString("player_code").equals(
                    player.getString("player_code")))
            throw new IllegalStateException("Authenticated owned cache account mismatch");
        byte[] bytes=profile.toString().getBytes(StandardCharsets.UTF_8);
        if (bytes.length < 30 || bytes.length > MAX_JOURNAL_BYTES)
            throw new IllegalStateException("Authenticated owned cache exceeds safe size");
        AtomicFile target=ownedCache(context);
        FileOutputStream out=target.startWrite();
        try {
            out.write(bytes); target.finishWrite(out);
        } catch(Exception e) {
            target.failWrite(out);
            throw e;
        }
    }

    private static JSONObject readOwnedCache(Context context) throws Exception {
        AtomicFile source=ownedCache(context);
        File file=source.getBaseFile();
        if (!file.exists() && !new File(file.getPath()+".bak").exists()) return null;
        byte[] bytes=source.readFully();
        if (bytes.length < 30 || bytes.length > MAX_JOURNAL_BYTES)
            throw new IllegalStateException("Authenticated owned cache corrupted");
        JSONObject profile=new JSONObject(new String(bytes,StandardCharsets.UTF_8));
        if (!"registered-owned-profile".equals(profile.getString("scope")) ||
                profile.getInt("build") != 555 || !profile.getBoolean("complete"))
            throw new IllegalStateException("Authenticated owned cache format invalid");
        ownedByMaster(profile);
        JSONObject registration=existingPublicReceipt(context);
        JSONObject player=profile.getJSONObject("player");
        if (!registration.getString("player_id").equals(player.getString("id")) ||
                !registration.getString("player_code").equals(
                    player.getString("player_code")))
            throw new IllegalStateException("Authenticated owned cache account changed");
        return profile;
    }

    public static String cachedOwnedProfileFromNative() throws Exception {
        JSONObject profile=readOwnedCache(processApp());
        if (profile == null) return "{\"cached\":false}";
        return new JSONObject().put("cached",true)
            .put("ownedProfile",profile).toString();
    }

    private static void sameAccount(JSONObject left, JSONObject right) throws Exception {
        JSONObject a = left.getJSONObject("player"), b = right.getJSONObject("player");
        if (!a.getString("id").equals(b.getString("id")) ||
                !a.getString("player_code").equals(b.getString("player_code")))
            throw new IllegalStateException("Scout transaction crossed registered accounts");
    }

    private static void sameOwnedSnapshot(JSONObject expected,
                                               JSONObject actual) throws Exception {
        if (!"registered-owned-profile".equals(expected.getString("scope")) ||
                !"registered-owned-profile".equals(actual.getString("scope")) ||
                !expected.getBoolean("complete") || !actual.getBoolean("complete"))
            throw new IllegalStateException("Authenticated complete owned profile required");
        sameAccount(expected, actual);
        Map<Long,JSONObject> left=ownedByMaster(expected);
        Map<Long,JSONObject> right=ownedByMaster(actual);
        if (!left.keySet().equals(right.keySet()))
            throw new IllegalStateException("Authenticated owned master set changed");
        for (Long master : left.keySet()) {
            JSONObject a=left.get(master), b=right.get(master);
            if (a.getLong("backend_owned_id") != b.getLong("backend_owned_id") ||
                    a.getInt("copies") != b.getInt("copies") ||
                    a.getInt("level") != b.getInt("level"))
                throw new IllegalStateException("Authenticated owned row changed");
        }
    }

    private static int publishAuthenticatedOwnedProof(JSONObject profile) throws Exception {
        if (!"registered-owned-profile".equals(profile.getString("scope")) ||
                !profile.getBoolean("complete"))
            throw new IllegalStateException("Authenticated owned-profile proof unavailable");
        // Parse through the normal owned-row validator before publishing.
        ownedByMaster(profile);
        int epoch=AUTHENTICATED_OWNED_PROOF_EPOCH.incrementAndGet();
        AUTHENTICATED_OWNED_PROOF=new AuthenticatedOwnedProof(
            epoch,System.currentTimeMillis(),profile.toString());
        return epoch;
    }

    private static int requireFreshAuthenticatedOwnedProof(JSONObject current)
                                                throws Exception {
        AuthenticatedOwnedProof proof=AUTHENTICATED_OWNED_PROOF;
        if (proof == null || proof.epoch < 1)
            throw new IllegalStateException(
                "Open Scout and wait for authenticated ownership proof before charging");
        long age=System.currentTimeMillis()-proof.atMs;
        if (age < 0 || age > AUTHENTICATED_OWNED_PROOF_MAX_AGE_MS)
            throw new IllegalStateException(
                "Authenticated ownership proof expired; reopen Scout");
        JSONObject proven=new JSONObject(proof.profileJson);
        sameOwnedSnapshot(proven,current);
        return proof.epoch;
    }

    private static Set<String> catalogDigests(JSONObject catalog) throws Exception {
        String menuDigest=catalog.getString("catalogDigest");
        if (!menuDigest.matches("[0-9a-f]{64}"))
            throw new IllegalStateException("Invalid Scout menu digest");
        JSONArray banners=catalog.getJSONArray("banners");
        if (banners.length() < 1 || banners.length() > 128)
            throw new IllegalStateException("Invalid Scout menu size");
        Set<String> result=new HashSet<>();
        for (int i=0;i<banners.length();i++) {
            JSONObject banner=banners.getJSONObject(i);
            String value=banner.optString("catalogDigest", "");
            if (value.length()==0 && banners.length()==1) value=menuDigest;
            if (!value.matches("[0-9a-f]{64}") || !result.add(value))
                throw new IllegalStateException("Invalid/duplicate Scout banner digest");
        }
        return result;
    }

    /** READ ONLY. Invoke when the user opens in-game Scout, never draw here. */
    public static String preview(Context context) throws Exception {
        synchronized (LOCK) {
            JSONObject owner = scoutApi(context, "owned", null);
            JSONObject catalog = scoutApi(context, "catalog", null);
            JSONObject pending = readPending(context);
            if (pending != null) sameAccount(owner, pending.getJSONObject("before"));
            Set<String> digests=catalogDigests(catalog);
            previewDigests.clear();
            previewDigests.addAll(digests);
            previewPlayerId = owner.getJSONObject("player").getString("id");
            return new JSONObject().put("scope", "r5-in-game-scout-preview")
                .put("catalog", catalog).put("ownedProfile", owner)
                .put("pendingDrawRequiresReconciliation", pending != null)
                .toString();
        }
    }

    /**
     * Explicit confirmed normal CHARACTER Scout only. No automatic redraw.
     * This may block the caller on HTTPS; only use after a scoped original UI
     * confirmation until a tested async/main-thread result dispatcher exists.
     */
    public static String confirmedDraw(Context context, int count,
                                       String displayedDigest) throws Exception {
        if (count != 1 && count != 11)
            throw new IllegalArgumentException("Only one/eleven character Scout allowed");
        if (displayedDigest == null || !displayedDigest.matches("[0-9a-f]{64}"))
            throw new IllegalArgumentException("Invalid displayed Scout revision");
        synchronized (LOCK) {
            JSONObject now = scoutApi(context, "owned", null);
            String account = now.getJSONObject("player").getString("id");
            JSONObject state = readPending(context);
            boolean reused = state != null;
            if (state == null) {
                // P4 fail-closed gate: a NEW paid intent is allowed only when
                // P3's direct native-visible authenticated proof is recent and
                // exactly matches the fresh server-owned snapshot above.
                requireFreshAuthenticatedOwnedProof(now);
                if (!account.equals(previewPlayerId) ||
                        !previewDigests.contains(displayedDigest))
                    throw new IllegalStateException("Open Scout to obtain a fresh in-game quote");
                JSONObject latest = scoutApi(context, "catalog", null);
                if (!catalogDigests(latest).contains(displayedDigest))
                    throw new IllegalStateException("Scout banner changed; reopen the menu");
                if (!latest.getBoolean("drawsEnabled"))
                    throw new IllegalStateException(
                        "Default Scout currently preview-only; no new charged intent");
                byte[] random = new byte[18];
                new SecureRandom().nextBytes(random);
                String key = "scout_" + Base64.encodeToString(random,
                    Base64.URL_SAFE | Base64.NO_PADDING | Base64.NO_WRAP);
                // Account, the ENTIRE original verified pre-draw owned profile,
                // request key and current quote are atomic BEFORE the POST.
                state = new JSONObject()
                    .put("version", 1).put("scope", "r5-registered-scout-intent")
                    .put("bannerId", "personal-client555").put("count", count)
                    .put("key", key).put("catalogDigest", displayedDigest)
                    .put("before", now).put("nativeDeliveryAttempted", false);
                persist(context, state);
            } else {
                sameAccount(now, state.getJSONObject("before"));
                if (state.getInt("count") != count)
                    throw new IllegalStateException("Resolve existing pending count; do not charge again");
                // Persisted revision/key always win during recovery; admin may
                // have updated the current menu in the meantime.
            }

            if (!state.has("draw")) {
                JSONObject request = new JSONObject()
                    .put("banner_id", "personal-client555")
                    .put("count", count)
                    .put("request_key", state.getString("key"))
                    .put("expected_catalog_digest", state.getString("catalogDigest"));
                // Lost response => SAME durable key on explicit recovery, never
                // another random key. Server request-key idempotency owns charge.
                JSONObject response = scoutApi(
                    context, "draw", request);
                state.put("draw", response);
                persist(context, state);
            }
            // If a native event may already have run, never automatically
            // replay an original C++ animation or native vector append.
            JSONObject after = scoutApi(
                context, "owned", null);
            sameAccount(state.getJSONObject("before"), after);
            state.put("after", after);
            persist(context, state);
            // Only now, once the post-draw registered profile is durably
            // journaled, run the EXACT original v0.5a /me→/player-state→
            // OwnedProfile verification chain on the same attached Java
            // caller. The native addon will check a NEW original successful
            // same-thread generation and matching N-owned identities before
            // any C++ append; a failed/absent refresh leaves the charged
            // intent safely pending under the SAME request key.
            refreshOriginalV05aVerifier(context);
            // readOnlySync() returns void and is not itself treated as proof.
            // Require a fresh complete authenticated profile after that call,
            // require it to match the durably journaled post-draw snapshot,
            // then publish a strictly newer process-local proof epoch.
            JSONObject authenticatedAfter=scoutApi(context, "owned", null);
            sameOwnedSnapshot(after, authenticatedAfter);
            persistOwnedCache(context, authenticatedAfter);
            int postDrawProofEpoch=publishAuthenticatedOwnedProof(authenticatedAfter);
            return new JSONObject()
                .put("scope", "r5-in-game-scout-prepared-pending-native-readback")
                .put("requestKey", state.getString("key"))
                .put("catalogDigest", state.getString("catalogDigest"))
                .put("before", state.getJSONObject("before"))
                .put("draw", state.getJSONObject("draw"))
                .put("after", after).put("originalVerifierRefreshAttempted", true)
                .put("authenticatedOwnedProofEpoch", postDrawProofEpoch)
                .put("replayedIntent", reused)
                .put("nativeDeliveryAttempted",
                    state.optBoolean("nativeDeliveryAttempted", false))
                .toString();
        }
    }

    /**
     * Direct-JNI entry used only on BlueStacks builds where Frida's Java
     * bridge is unavailable but the original Scout/Cocos thread has a proven
     * attached JNIEnv. This is the controlled R5 single-draw pilot path.
     * Credential and HTTPS still remain entirely inside this Java gateway.
     */
    /**
     * READ ONLY P1 proof. Start the exact installed v0.5a verifier on a
     * background thread. The native layer independently observes its exact
     * SAOMD_PROFILE success log. No draw, wallet write, or journal mutation.
     */
    public static boolean refreshOriginalVerifierAsyncFromNative() throws Exception {
        final Context app=processApp();
        if(!ORIGINAL_VERIFIER_PROBE_IN_PROGRESS.compareAndSet(false,true))
            return false;
        try {
            new Thread(new OriginalVerifierProbeTask(app),
                "SAOMD-Original-v05a-Probe").start();
            return true;
        } catch (Exception failure) {
            ORIGINAL_VERIFIER_PROBE_IN_PROGRESS.set(false);
            throw failure;
        }
    }

    /**
     * Process-local epoch advanced only after the original verifier probe is
     * followed by a fresh, complete, same-account authenticated owned-profile
     * validation. This deliberately does NOT claim that the void
     * readOnlySync() return proves original verifier success.
     */
    public static int authenticatedOwnedProofEpochFromNative() {
        AuthenticatedOwnedProof proof=AUTHENTICATED_OWNED_PROOF;
        return proof == null ? 0 : proof.epoch;
    }

    public static String confirmedDrawFromNative(int count,
                String displayedDigest) throws Exception {
        return confirmedDraw(processApp(), count, displayedDigest);
    }

    /**
     * P4.2 crash-safe recovery for an ALREADY COMMITTED and ALREADY CLAIMED
     * Scout delivery. This never creates a draw request and never replays the
     * original result animation. It refreshes the exact original verifier,
     * requires the journaled post-draw profile to match a fresh authenticated
     * server profile, and publishes a new process-local proof epoch for the
     * native recovery hydrator.
     */
    public static String pendingRecoveryFromNative() throws Exception {
        Context app=processApp();
        synchronized (LOCK) {
            JSONObject state=readPending(app);
            if (state == null)
                return "{\"pending\":false}";
            if (!state.has("draw") || !state.has("after") ||
                    !state.optBoolean("nativeDeliveryAttempted", false))
                throw new IllegalStateException(
                    "Pending Scout is not an already-claimed recovery");
            JSONObject after=state.getJSONObject("after");
            JSONObject latest=scoutApi(app, "owned", null);
            sameOwnedSnapshot(after, latest);
            refreshOriginalV05aVerifier(app);
            JSONObject authenticated=scoutApi(app, "owned", null);
            sameOwnedSnapshot(after, authenticated);
            persistOwnedCache(app, authenticated);
            int proofEpoch=publishAuthenticatedOwnedProof(authenticated);
            return new JSONObject()
                .put("scope", "r5-in-game-scout-prepared-pending-native-readback")
                .put("requestKey", state.getString("key"))
                .put("catalogDigest", state.getString("catalogDigest"))
                .put("before", state.getJSONObject("before"))
                .put("draw", state.getJSONObject("draw"))
                .put("after", after)
                .put("originalVerifierRefreshAttempted", true)
                .put("authenticatedOwnedProofEpoch", proofEpoch)
                .put("replayedIntent", true)
                .put("nativeDeliveryAttempted", true)
                .toString();
        }
    }

    /**
     * Final ACK used only by P4.2 direct-JNI recovery. Unlike the older
     * Frida-verifier receipt, this receipt names the authenticated proof epoch
     * explicitly. Java independently checks that epoch, the exact journaled
     * post-draw profile, a fresh server profile, and every native identity
     * before deleting the AtomicFile journal.
     */
    public static boolean acknowledgeRecoveredNativeReadbackFromNative(
                String key, String receiptJson) throws Exception {
        Context app=processApp();
        synchronized (LOCK) {
            JSONObject state=readPending(app);
            if (state == null || !state.getString("key").equals(key) ||
                    !state.has("draw") || !state.has("after") ||
                    !state.optBoolean("nativeDeliveryAttempted", false))
                return false;
            JSONObject receipt=new JSONObject(receiptJson);
            if (!"direct-jni-authenticated-native-owned-recovery".equals(
                    receipt.optString("scope")) ||
                    !key.equals(receipt.optString("requestKey")) ||
                    !state.getJSONObject("draw").getString("draw_id").equals(
                        receipt.optString("drawId")))
                return false;
            AuthenticatedOwnedProof proof=AUTHENTICATED_OWNED_PROOF;
            int claimedEpoch=receipt.optInt("authenticatedOwnedProofEpoch", -1);
            if (proof == null || proof.epoch < 1 || claimedEpoch != proof.epoch)
                return false;
            long age=System.currentTimeMillis()-proof.atMs;
            if (age < 0 || age > AUTHENTICATED_OWNED_PROOF_MAX_AGE_MS)
                return false;
            JSONObject after=state.getJSONObject("after");
            JSONObject proven=new JSONObject(proof.profileJson);
            sameOwnedSnapshot(after, proven);
            JSONObject latest=scoutApi(app, "owned", null);
            sameOwnedSnapshot(after, latest);

            JSONObject before=state.getJSONObject("before");
            Map<Long, JSONObject> oldOwned=ownedByMaster(before);
            Map<Long, JSONObject> expected=ownedByMaster(after);
            Map<Long, Long> expectedLocal=nativeLocalIds(expected);
            if (receipt.optInt("authenticatedOwnedCount", -1) != expected.size() ||
                    receipt.optInt("nativeOwnedCount", -1) != expected.size())
                return false;
            JSONArray nativeRows=receipt.getJSONArray("nativeRows");
            Set<Long> nativeMasters=new HashSet<>(), nativeIds=new HashSet<>();
            if (nativeRows.length() != expected.size()) return false;
            for (int i=0;i<nativeRows.length();i++) {
                JSONObject row=nativeRows.getJSONObject(i);
                long master=row.getLong("masterId");
                long local=row.getLong("localId");
                int actualLevel=row.getInt("protectedNativeLevel");
                JSONObject source=expected.get(master);
                long expectedId=source == null ? -1 :
                    expectedLocal.get(master);
                if (source == null || local != expectedId ||
                        actualLevel < 1 || actualLevel > 1000 ||
                        !nativeMasters.add(master) || !nativeIds.add(local))
                    return false;
            }
            Set<Long> newMasters=new HashSet<>(expected.keySet());
            newMasters.removeAll(oldOwned.keySet());
            JSONArray claimedNew=receipt.getJSONArray("newMasterIds");
            if (claimedNew.length() != newMasters.size()) return false;
            Set<Long> actualNew=new HashSet<>();
            for (int i=0;i<claimedNew.length();i++)
                if (!actualNew.add(claimedNew.getLong(i))) return false;
            if (!newMasters.equals(actualNew)) return false;
            journal(app).delete();
            return true;
        }
    }

    /**
     * Direct-JNI atomic native-event claim. No network and no credential
     * leaves Java; this only persists the one-time delivery bit.
     */
    public static boolean claimNativeDeliveryFromNative(String key) throws Exception {
        return claimNativeDelivery(processApp(), key);
    }

    /**
     * Call and persist BEFORE attempting original GameApi native result event.
     * False means a prior app execution might already have appended the model:
     * reconcile original vector/registered ownership, NEVER blindly resend.
     */
    public static boolean claimNativeDelivery(Context context, String key) throws Exception {
        synchronized (LOCK) {
            JSONObject state = readPending(context);
            if (state == null || !state.getString("key").equals(key) ||
                    !state.has("draw") || !state.has("after") ||
                    state.optBoolean("nativeDeliveryAttempted", false))
                return false;
            state.put("nativeDeliveryAttempted", true);
            persist(context, state);
            return true;
        }
    }

    private static Map<Long, JSONObject> ownedByMaster(JSONObject profile) throws Exception {
        JSONArray inventory = profile.getJSONArray("inventory");
        if (inventory.length() < 1 || inventory.length() > 4096)
            throw new IllegalStateException("Invalid complete Scout owned profile");
        Map<Long, JSONObject> rows = new HashMap<>();
        for (int i = 0; i < inventory.length(); i++) {
            JSONObject row = inventory.getJSONObject(i);
            long master = row.getLong("character_id");
            long backendId = row.getLong("backend_owned_id");
            if (master < 1 || master > 0xffffffffL ||
                    backendId < 1 || backendId > 0x7fffffffL ||
                    rows.put(master, row) != null)
                throw new IllegalStateException("Invalid or duplicated owned character");
        }
        return rows;
    }

    /**
     * UserCharacter+0x10 is a compact game-local namespace, not a backend ID.
     * Kirito is always 1. Other owned characters are ordered by immutable
     * backend acquisition identity and receive 2..N.
     */
    private static Map<Long, Long> nativeLocalIds(
                Map<Long, JSONObject> owned) throws Exception {
        if (owned == null || owned.size() < 1 || owned.size() > 4096 ||
                !owned.containsKey(11001L))
            throw new IllegalStateException("Invalid compact native owner set");
        List<Long> backendIds = new ArrayList<>();
        Map<Long, Long> masterByBackend = new HashMap<>();
        for (Map.Entry<Long, JSONObject> entry : owned.entrySet()) {
            long master = entry.getKey();
            if (master == 11001L) continue;
            long backendId = entry.getValue().getLong("backend_owned_id");
            if (masterByBackend.put(backendId, master) != null)
                throw new IllegalStateException("Duplicated backend owner identity");
            backendIds.add(backendId);
        }
        Collections.sort(backendIds);
        Map<Long, Long> result = new HashMap<>();
        result.put(11001L, 1L);
        long local=2L;
        for (Long backendId : backendIds)
            result.put(masterByBackend.get(backendId), local++);
        if (result.size() != owned.size() || local > 4098L)
            throw new IllegalStateException("Compact native owner map mismatch");
        return result;
    }

    /**
     * Only after a scoped original C++ N-owned vector AND a fresh original
     * same-account v0.5a proof have been compared. The signed source must call
     * this with exact original master/local/real-level readback, NOT just the
     * result animation. Never trust a client-reported count by itself.
     */
    public static boolean acknowledgeVerifiedNativeReadback(Context context,
                String key, String receiptJson) throws Exception {
        synchronized (LOCK) {
            JSONObject state = readPending(context);
            if (state == null || !state.getString("key").equals(key) ||
                    !state.has("after") ||
                    !state.optBoolean("nativeDeliveryAttempted", false))
                return false;
            JSONObject receipt = new JSONObject(receiptJson);
            JSONObject after = state.getJSONObject("after");
            JSONObject before = state.getJSONObject("before");
            JSONObject latest = scoutApi(context, "owned", null);
            sameAccount(before, latest);
            Map<Long, JSONObject> oldOwned = ownedByMaster(before);
            Map<Long, JSONObject> expected = ownedByMaster(after);
            Map<Long, JSONObject> current = ownedByMaster(latest);
            Map<Long, Long> expectedLocal = nativeLocalIds(expected);
            if (expected.size() != current.size() ||
                    !expected.keySet().equals(current.keySet()))
                return false;
            for (Map.Entry<Long, JSONObject> row : expected.entrySet()) {
                JSONObject value = current.get(row.getKey());
                if (row.getValue().getLong("backend_owned_id") !=
                        value.getLong("backend_owned_id") ||
                        row.getValue().getLong("copies") != value.getLong("copies"))
                    return false;
            }
            if (!"original-authenticated-native-owned-readback".equals(
                    receipt.optString("scope")) ||
                    !receipt.optBoolean("originalV05aVerifierPassed", false) ||
                    !receipt.optBoolean("sameRegisteredAccount", false) ||
                    !key.equals(receipt.optString("requestKey")) ||
                    !state.getJSONObject("draw").getString("draw_id").equals(
                        receipt.optString("drawId")) ||
                    receipt.optInt("authenticatedOwnedCount", -1) != expected.size() ||
                    receipt.optInt("nativeOwnedCount", -1) != expected.size())
                return false;
            JSONArray nativeRows = receipt.getJSONArray("nativeRows");
            Set<Long> nativeMasters = new HashSet<>(), nativeIds = new HashSet<>();
            if (nativeRows.length() != expected.size()) return false;
            for (int i = 0; i < nativeRows.length(); i++) {
                JSONObject row = nativeRows.getJSONObject(i);
                long master = row.getLong("masterId");
                long local = row.getLong("localId");
                int actualLevel = row.getInt("protectedNativeLevel");
                JSONObject source = expected.get(master);
                long expectedId = source == null ? -1 :
                    expectedLocal.get(master);
                if (source == null || local != expectedId ||
                        actualLevel < 1 || actualLevel > 1000 ||
                        !nativeMasters.add(master) || !nativeIds.add(local))
                    return false;
                // Kirito genuine LV70 and other valid default/max native
                // gameplay levels are explicitly accepted for Scout-first.
            }
            Set<Long> newMasters = new HashSet<>(expected.keySet());
            newMasters.removeAll(oldOwned.keySet());
            JSONArray claimedNew = receipt.getJSONArray("newMasterIds");
            if (claimedNew.length() != newMasters.size()) return false;
            Set<Long> actualNew = new HashSet<>();
            for (int i = 0; i < claimedNew.length(); i++)
                if (!actualNew.add(claimedNew.getLong(i))) return false;
            if (!newMasters.equals(actualNew)) return false;
            // AFTER complete authoritative and native identity readback only:
            // clear the pending intent. AtomicFile keeps all earlier failures.
            journal(context).delete();
            return true;
        }
    }

    /**
     * Direct-JNI final ACK for the controlled R5 pilot. It performs the same
     * authoritative post-draw profile comparison before journal deletion.
     */
    public static boolean acknowledgeVerifiedNativeReadbackFromNative(
                String key, String receiptJson) throws Exception {
        return acknowledgeVerifiedNativeReadback(processApp(), key, receiptJson);
    }

    /**
     * Schedule the FINAL verified native ownership ACK on the SAME reviewed
     * app-local worker class used by preview/draw. The caller returns
     * immediately; completion is delivered only on original Cocos GL.
     */
    public static boolean submitAckAsync(Context context, int id,
                String key, String receiptJson,
                Runnable onOriginalGLThread) throws Exception {
        if (id < 1 || id > 0x7fffffff || onOriginalGLThread == null ||
                key == null || !key.matches("scout_[A-Za-z0-9_-]{24,64}") ||
                receiptJson == null || receiptJson.length() < 20 ||
                receiptJson.length() > MAX_JOURNAL_BYTES)
            throw new IllegalArgumentException("Invalid Scout native ACK request");
        JSONObject receipt = new JSONObject(receiptJson);
        if (!"original-authenticated-native-owned-readback".equals(
                    receipt.optString("scope")) ||
                !key.equals(receipt.optString("requestKey")))
            throw new IllegalArgumentException("Invalid Scout native ACK envelope");
        Context app=app(context);
        synchronized(LOCK){
            if(!IN_FLIGHT.isEmpty() || !ASYNC_RESULTS.isEmpty() ||
                    !IN_FLIGHT.add(id))
                return false;
        }
        try {
            new Thread(new ScoutNetworkTask(app,id,"ack",0,null,key,
                receiptJson,onOriginalGLThread),"SAOMD-Scout-HTTPS").start();
            return true;
        }catch(Exception failure){
            synchronized(LOCK){IN_FLIGHT.remove(id);}
            return false;
        }
    }

    public static String pendingStatus(Context context) throws Exception {
        synchronized (LOCK) {
            JSONObject state = readPending(context);
            if (state == null) return "{\"pending\":false}";
            return new JSONObject().put("pending", true)
                .put("requestKey", state.getString("key"))
                .put("responseSaved", state.has("draw"))
                .put("nativeDeliveryAttempted",
                    state.optBoolean("nativeDeliveryAttempted", false))
                .toString();
        }
    }
}
