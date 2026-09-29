package org.cocos2dx.lib;

import android.content.Context;
import android.util.AtomicFile;
import android.util.Base64;
import org.json.JSONArray;
import org.json.JSONObject;
import java.io.File;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.util.HashMap;
import java.util.HashSet;
import java.util.Map;
import java.util.Set;

/**
 * SOURCE-ONLY one-time Android gateway for future M8 Scout support.
 *
 * Native character Scout hooks can call these narrow methods. Each network
 * request stays INSIDE SaomdStandaloneIdentity.scoutApi(), so the existing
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
    private static final Object LOCK = new Object();
    private static final int MAX_JOURNAL_BYTES = 1024 * 1024;
    private static String previewDigest;
    private static String previewPlayerId;

    private SaomdStandaloneScoutGateway() {}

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

    private static void sameAccount(JSONObject left, JSONObject right) throws Exception {
        JSONObject a = left.getJSONObject("player"), b = right.getJSONObject("player");
        if (!a.getString("id").equals(b.getString("id")) ||
                !a.getString("player_code").equals(b.getString("player_code")))
            throw new IllegalStateException("Scout transaction crossed registered accounts");
    }

    /** READ ONLY. Invoke when the user opens in-game Scout, never draw here. */
    public static String preview(Context context) throws Exception {
        synchronized (LOCK) {
            JSONObject owner = SaomdStandaloneIdentity.scoutApi(context, "owned", null);
            JSONObject catalog = SaomdStandaloneIdentity.scoutApi(context, "catalog", null);
            JSONObject pending = readPending(context);
            if (pending != null) sameAccount(owner, pending.getJSONObject("before"));
            previewDigest = catalog.getString("catalogDigest");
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
            JSONObject now = SaomdStandaloneIdentity.scoutApi(context, "owned", null);
            String account = now.getJSONObject("player").getString("id");
            JSONObject state = readPending(context);
            boolean reused = state != null;
            if (state == null) {
                if (!account.equals(previewPlayerId) ||
                        !displayedDigest.equals(previewDigest))
                    throw new IllegalStateException("Open Scout to obtain a fresh in-game quote");
                JSONObject latest = SaomdStandaloneIdentity.scoutApi(context, "catalog", null);
                if (!displayedDigest.equals(latest.getString("catalogDigest")))
                    throw new IllegalStateException("Scout banner changed; reopen the menu");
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
                JSONObject response = SaomdStandaloneIdentity.scoutApi(
                    context, "draw", request);
                state.put("draw", response);
                persist(context, state);
            }
            // If a native event may already have run, never automatically
            // replay an original C++ animation or native vector append.
            JSONObject after = SaomdStandaloneIdentity.scoutApi(
                context, "owned", null);
            sameAccount(state.getJSONObject("before"), after);
            state.put("after", after);
            persist(context, state);
            return new JSONObject()
                .put("scope", "r5-in-game-scout-prepared-pending-native-readback")
                .put("requestKey", state.getString("key"))
                .put("before", state.getJSONObject("before"))
                .put("draw", state.getJSONObject("draw"))
                .put("after", after).put("replayedIntent", reused)
                .put("nativeDeliveryAttempted",
                    state.optBoolean("nativeDeliveryAttempted", false))
                .toString();
        }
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
            JSONObject latest = SaomdStandaloneIdentity.scoutApi(context, "owned", null);
            sameAccount(before, latest);
            Map<Long, JSONObject> oldOwned = ownedByMaster(before);
            Map<Long, JSONObject> expected = ownedByMaster(after);
            Map<Long, JSONObject> current = ownedByMaster(latest);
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
                long expectedId = master == 11001 ? 1 :
                    source == null ? -1 : source.getLong("backend_owned_id");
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
