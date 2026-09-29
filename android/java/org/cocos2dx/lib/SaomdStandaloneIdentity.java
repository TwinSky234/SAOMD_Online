package org.cocos2dx.lib;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.AtomicFile;
import android.util.Base64;
import android.util.Log;
import android.widget.Toast;
import org.json.JSONObject;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import java.security.SecureRandom;
import java.util.Arrays;
import java.util.concurrent.atomic.AtomicBoolean;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import javax.net.ssl.HttpsURLConnection;

/**
 * Anonymous per-installation identity. Invoked from a verified Android
 * process-start lifecycle callback, BEFORE the Link Start title-screen tap.
 * Never rewrites the original game's local native profile or save.
 * Stores a new random credential BEFORE the first HTTPS POST, then retries
 * in the background with that same credential until registration succeeds.
 */
public final class SaomdStandaloneIdentity {
    private static final String TAG = "SAOMD_IDENTITY";
    private static final String KEY_ALIAS = "saomd_installation_identity_v1";
    private static final String SECRET_FILE = "saomd-credential-v1.bin";
    private static final String PUBLIC_FILE = "saomd-public-player-v1.json";
    private static final String ENROLL_URL = "https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-bootstrap/register";
    private static final AtomicBoolean IN_PROGRESS = new AtomicBoolean(false);
    private static final AtomicBoolean APP_BOOT_CALLED = new AtomicBoolean(false);

    private SaomdStandaloneIdentity() {}

    private static SecretKey appKey() throws Exception {
        KeyStore ks = KeyStore.getInstance("AndroidKeyStore");
        ks.load(null);
        if (ks.containsAlias(KEY_ALIAS)) return (SecretKey) ks.getKey(KEY_ALIAS, null);
        KeyGenerator kg = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
        kg.init(new KeyGenParameterSpec.Builder(KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true).build());
        return kg.generateKey();
    }

    private static byte[] encrypted(String secret) throws Exception {
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.ENCRYPT_MODE, appKey());
        byte[] iv = cipher.getIV();
        if (iv.length != 12) throw new IllegalStateException("Unexpected AES-GCM IV length");
        byte[] ciphertext = cipher.doFinal(secret.getBytes(StandardCharsets.US_ASCII));
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        out.write(1); out.write(iv); out.write(ciphertext);
        return out.toByteArray();
    }

    private static String decrypted(byte[] saved) throws Exception {
        if (saved.length < 30 || saved[0] != 1)
            throw new IllegalStateException("Identity file invalid; never silently create a replacement");
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.DECRYPT_MODE, appKey(),
                new GCMParameterSpec(128, Arrays.copyOfRange(saved, 1, 13)));
        String token = new String(cipher.doFinal(saved, 13, saved.length - 13), StandardCharsets.US_ASCII);
        if (!token.matches("[A-Za-z0-9_-]{43}"))
            throw new IllegalStateException("Saved identity invalid; refusing account replacement");
        return token;
    }

    private static void atomicWrite(File file, byte[] bytes) throws Exception {
        AtomicFile destination = new AtomicFile(file);
        FileOutputStream stream = destination.startWrite();
        try {
            stream.write(bytes);
            destination.finishWrite(stream);
        } catch (Exception e) {
            destination.failWrite(stream);
            throw e;
        }
    }

    private static synchronized String credential(Context app) throws Exception {
        File file = new File(app.getNoBackupFilesDir(), SECRET_FILE);
        AtomicFile atomic = new AtomicFile(file);
        if (file.exists() || new File(file.getPath() + ".bak").exists())
            return decrypted(atomic.readFully());
        File publicFile = new File(app.getNoBackupFilesDir(), PUBLIC_FILE);
        if (publicFile.exists() || new File(publicFile.getPath() + ".bak").exists())
            throw new IllegalStateException("Public identity exists without its secret; refusing replacement");
        byte[] bytes = new byte[32];
        new SecureRandom().nextBytes(bytes);
        String secret = Base64.encodeToString(bytes, Base64.URL_SAFE | Base64.NO_PADDING | Base64.NO_WRAP);
        atomicWrite(file, encrypted(secret));
        Log.i(TAG, "v0.3 identity-created-locally"); // Never log the token.
        return secret;
    }

    private static JSONObject publicInfo(Context app) throws Exception {
        File file = new File(app.getNoBackupFilesDir(), PUBLIC_FILE);
        if (!file.exists() && !new File(file.getPath() + ".bak").exists()) return null;
        JSONObject info = new JSONObject(new String(new AtomicFile(file).readFully(), StandardCharsets.UTF_8));
        if (!info.getString("player_code").matches("SAO-[0-9A-F]{20}"))
            throw new IllegalStateException("Invalid saved public identity");
        return info;
    }

    private static byte[] readLimited(InputStream stream, int maxBytes) throws Exception {
        ByteArrayOutputStream result = new ByteArrayOutputStream();
        byte[] buffer = new byte[1024];
        int length;
        while ((length = stream.read(buffer)) != -1) {
            if (result.size() + length > maxBytes) throw new IllegalStateException("Oversized response");
            result.write(buffer, 0, length);
        }
        return result.toByteArray();
    }

    private static void showCode(final Context app, final String code) {
        new Handler(Looper.getMainLooper()).post(new Runnable() {
            @Override public void run() {
                Toast.makeText(app, "SAOMD Player Code: " + code, Toast.LENGTH_LONG).show();
            }
        });
    }

    /** Call once when a valid app Context exists during ordinary game boot. */
    public static void onAppStart(Context context) {
        if (context == null || !APP_BOOT_CALLED.compareAndSet(false, true)) return;
        registerInBackground(context.getApplicationContext());
    }

    /** Optional subsequent connectivity/lifecycle retry; no new account is generated. */
    public static void retryPending(Context context) {
        if (context != null) registerInBackground(context.getApplicationContext());
    }

    private static void registerInBackground(final Context app) {
        if (!IN_PROGRESS.compareAndSet(false, true)) return;
        new Thread(new Runnable() {
            @Override public void run() {
                try {
                    String secret = credential(app);
                    JSONObject previous = publicInfo(app);
                    Log.i(TAG, previous == null ? "v0.3 first-launch-enrollment" :
                            "v0.3 installation-identity-reused");
                    HttpsURLConnection conn = (HttpsURLConnection)new URL(ENROLL_URL).openConnection();
                    try {
                        conn.setConnectTimeout(5000); conn.setReadTimeout(5000);
                        conn.setInstanceFollowRedirects(false);
                        conn.setRequestMethod("POST"); conn.setDoOutput(true);
                        conn.setRequestProperty("Content-Type", "application/json");
                        byte[] request = new JSONObject().put("credential", secret)
                                .put("protocol", 1).put("client_build", 555)
                                .toString().getBytes(StandardCharsets.UTF_8);
                        conn.setFixedLengthStreamingMode(request.length);
                        try (java.io.OutputStream body = conn.getOutputStream()) { body.write(request); }
                        int status = conn.getResponseCode();
                        if (status != 200 && status != 201) {
                            Log.w(TAG, "v0.3 enrollment-http-" + status);
                            return; // Keep identical saved credential across timeouts/failures.
                        }
                        JSONObject result = new JSONObject(new String(readLimited(conn.getInputStream(),2048),
                                StandardCharsets.UTF_8));
                        String code = result.getString("player_code");
                        String playerId = result.getString("player_id");
                        if (!code.matches("SAO-[0-9A-F]{20}") || !playerId.matches("[0-9a-fA-F-]{36}"))
                            throw new IllegalStateException("Unexpected enrollment response");
                        if (previous != null) {
                            if (!code.equals(previous.getString("player_code")) ||
                                    !playerId.equals(previous.getString("player_id"))) {
                                Log.e(TAG,"v0.3 identity-server-mismatch; native save retained");
                                return;
                            }
                            Log.i(TAG,"v0.3 enrollment-confirmed-existing");
                        } else {
                            JSONObject pub = new JSONObject().put("player_code",code).put("player_id",playerId);
                            atomicWrite(new File(app.getNoBackupFilesDir(),PUBLIC_FILE),
                                    pub.toString().getBytes(StandardCharsets.UTF_8));
                            Log.i(TAG,"v0.3 first-launch-enrollment-saved");
                            showCode(app,code);
                        }
                    } finally { conn.disconnect(); }
                } catch (Exception ignored) {
                    Log.w(TAG,"v0.3 enrollment-error (credential retained)");
                } finally { IN_PROGRESS.set(false); }
            }
        }, "SAOMD-Identity").start();
    }
    /**
     * Restricted HTTPS gateway for the FUTURE one-time in-game Scout engine.
     * The secret remains in the existing Android Keystore-backed installation
     * identity. The Frida/native layer receives ONLY backend JSON, never the
     * bearer token. No new credential is created for Scout or for each update.
     *
     * Source-only until a separately signed/reviewed BASE is installed. The
     * currently working v0.5a BASE must not be modified by ordinary banner
     * changes; those are handled by GET /v1/scout/catalog at menu opening.
     */
    static synchronized JSONObject scoutApi(Context context, String operation,
                                           JSONObject drawRequest) throws Exception {
        if (context == null) throw new IllegalArgumentException("Missing app Context");
        Context app = context.getApplicationContext();
        JSONObject registration = publicInfo(app);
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
            conn.setRequestProperty("Authorization", "Bearer " + credential(app));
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

}
