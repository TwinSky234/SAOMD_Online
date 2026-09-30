"""Static source regressions only; Java Android SDK compile runs separately.

Never confuse these with actual native Scout gameplay, verified JNI activity or
a charged real device test. Protect the future single-install in-app gateway's
narrow credentials and crash-safe default-banner sequence.
"""
import unittest
from pathlib import Path

ROOT=Path(__file__).resolve().parents[1]
IDENTITY=(ROOT/"android/java/org/cocos2dx/lib/SaomdStandaloneIdentity.java").read_text()
GATEWAY=(ROOT/"android/java/org/cocos2dx/lib/SaomdStandaloneScoutGateway.java").read_text()
TRANSPORT=(ROOT/"client/r5_scout_android_transport_source.js").read_text()
SCOUT=(ROOT/"client/r5_registered_scout_live.js").read_text()

class JavaGatewaySourceGuards(unittest.TestCase):
    def test_identity_first_launch_does_not_own_new_scout_network_transport(self):
        self.assertIn("registerInBackground(context.getApplicationContext())",IDENTITY)
        self.assertNotIn("scoutGatewayCredential(Context context)",IDENTITY)
        self.assertNotIn("scoutGatewayPublicReceipt(Context context)",IDENTITY)
        self.assertIn('getDeclaredMethod("credential", Context.class)',GATEWAY)
        self.assertIn('"readOnlySync", Context.class, String.class',GATEWAY)
        self.assertIn("existingPublicReceipt(app);",GATEWAY)
        self.assertNotIn('"Bearer "',IDENTITY)
        self.assertNotIn("scoutApi(Context",IDENTITY)

    def test_private_gateway_only_allows_own_default_banner_catalog_owned_draw(self):
        self.assertIn('endpoint = "/v1/scout/catalog"',GATEWAY)
        self.assertIn('endpoint = "/v1/owned-profile"',GATEWAY)
        self.assertIn('endpoint = "/v1/gacha/draw"',GATEWAY)
        self.assertIn('Unsupported private Scout route',GATEWAY)
        self.assertIn('"Bearer " + existingCredential(app)',GATEWAY)
        self.assertNotIn("SaomdStandaloneIdentity.scoutGatewayCredential",GATEWAY)
        self.assertIn('SaomdStandaloneProfile',GATEWAY)
        self.assertIn('refreshOriginalV05aVerifier(context);',GATEWAY)
        self.assertIn('"originalVerifierRefreshAttempted", true',GATEWAY)
        self.assertIn('setInstanceFollowRedirects(false)',GATEWAY)
        self.assertIn('!digest.matches("[0-9a-f]{64}")',GATEWAY)
        self.assertIn('"personal-client555".equals(drawRequest.getString("banner_id"))',GATEWAY)
        self.assertNotIn("new URL(operation)",GATEWAY)
        self.assertNotIn("new URL(drawRequest",GATEWAY)

    def test_atomic_exact_idempotency_intent_saved_before_paid_post(self):
        self.assertIn('getNoBackupFilesDir()',GATEWAY)
        self.assertIn('new AtomicFile(',GATEWAY)
        self.assertIn('new SecureRandom().nextBytes(random)',GATEWAY)
        start=GATEWAY.index("public static String confirmedDraw(")
        claim=GATEWAY.index("public static boolean claimNativeDelivery(")
        block=GATEWAY[start:claim]
        self.assertLess(block.index('persist(context, state);'),
                        block.index('scoutApi(\n                    context, "draw", request)'))
        self.assertIn('state.getString("key")',block)
        self.assertIn('state.getString("catalogDigest")',block)
        self.assertIn('nativeDeliveryAttempted',block)
        # An existing committed Scout receipt cannot create a new idempotency
        # key merely because the first native event has not been acknowledged.
        self.assertLess(block.index('JSONObject state = readPending(context);'),
                        block.index('new SecureRandom().nextBytes(random)'))

    def test_native_original_event_attempt_marked_before_native_callback(self):
        self.assertIn('state.put("nativeDeliveryAttempted", true);',GATEWAY)
        self.assertIn("persist(context, state);",GATEWAY)
        self.assertIn("transport.claimNativeDelivery(plan.requestKey)",SCOUT)
        self.assertLess(SCOUT.index("transport.claimNativeDelivery(plan.requestKey)"),
                        SCOUT.index("nativeResultEvent(api,plan.items,plan.balance,countType);"))
        self.assertIn("new Set(masters).size!==masters.length",TRANSPORT)
        self.assertIn("Java.performNow",TRANSPORT)
        self.assertIn("javaCall('claimNativeDelivery'",TRANSPORT)
        self.assertIn("acknowledgeAfterOriginalNativeReadbackAsync",TRANSPORT)
        self.assertNotIn("javaCall('acknowledgeVerifiedNativeReadback'",TRANSPORT)
        self.assertNotIn("SAOMDPrivateBackendToken",TRANSPORT)
        self.assertNotIn("Connect-BridgeProbe.ps1",TRANSPORT)

    def test_network_runs_off_original_gameplay_thread_and_returns_only_on_pinned_gl_dispatcher(self):
        # The original Cocos2dxHelper.runOnGLThread(Runnable) is PUBLIC STATIC
        # in the exact v0.5a installed classes.dex, independently verified.
        self.assertIn('private static final class ScoutNetworkTask implements Runnable',GATEWAY)
        self.assertIn('new Thread(new ScoutNetworkTask(',GATEWAY)
        self.assertIn('"SAOMD-Scout-HTTPS"',GATEWAY)
        self.assertIn('getMethod("runOnGLThread",Runnable.class)',GATEWAY)
        self.assertIn('dispatch.invoke(null,onOriginalGLThread);',GATEWAY)
        self.assertIn('public static boolean submitAsync(Context context',GATEWAY)
        self.assertIn('public static boolean submitAckAsync(Context context',GATEWAY)
        self.assertIn('public static String takeAsyncResult(int id)',GATEWAY)
        self.assertEqual(GATEWAY.count('private static final class ScoutNetworkTask'),1)
        self.assertNotIn('new Thread(new Runnable()',GATEWAY)
        self.assertIn('!IN_FLIGHT.isEmpty() || !ASYNC_RESULTS.isEmpty()',GATEWAY)
        self.assertIn('noAutomaticRetry',GATEWAY)
        self.assertIn('allowed=Boolean(Gateway.submitAsync(context,id,',TRANSPORT)
        self.assertIn("action==='init'?'preview':'draw'",TRANSPORT)
        self.assertIn('Java.perform(()=>',TRANSPORT)
        self.assertIn('Java.available===true',TRANSPORT)
        self.assertIn("JNI_GetCreatedJavaVMs",TRANSPORT)
        self.assertIn("refreshPreviewCacheAsync",GATEWAY)
        self.assertIn("cachedPreview()",GATEWAY)
        self.assertIn('"cache-preview".equals(operation)',GATEWAY)
        self.assertIn('"SAOMD-Scout-Preview-Cache"',GATEWAY)
        self.assertIn("scout-r44-jni-cache-path-enter",TRANSPORT)
        self.assertIn("scout-r44-cached-preview-verified",TRANSPORT)
        self.assertIn('Gateway.takeAsyncResult(id)',TRANSPORT)
        self.assertIn('asyncReceiverClass()',TRANSPORT)
        self.assertIn('public static boolean refreshOriginalVerifierAsyncFromNative()',GATEWAY)
        self.assertIn('public static int authenticatedOwnedProofEpochFromNative()',GATEWAY)
        self.assertIn('AUTHENTICATED_OWNED_PROOF_EPOCH.incrementAndGet()',GATEWAY)
        self.assertIn('SAOMD-Original-v05a-Probe',GATEWAY)
        self.assertIn('scoutApi(app, "owned", null)',GATEWAY)
        self.assertIn('AUTHENTICATED_OWNED_PROOF_EPOCH.incrementAndGet()',GATEWAY)
        self.assertNotIn('ORIGINAL_VERIFIER_PROOF_EPOCH.incrementAndGet()',GATEWAY)
        self.assertIn('public static String confirmedDrawFromNative(',GATEWAY)
        self.assertIn('public static boolean claimNativeDeliveryFromNative(',GATEWAY)
        self.assertIn('acknowledgeVerifiedNativeReadbackFromNative(',GATEWAY)
        self.assertIn("scout-r5-authenticated-owned-proof-epoch-zero",TRANSPORT)
        self.assertIn("scout-r5-original-verifier-probe-started",TRANSPORT)
        self.assertIn("scout-r5-authenticated-owned-proof-epoch-observed",TRANSPORT)
        self.assertIn("scout-r5-direct-jni-preview-draw-ready",TRANSPORT)
        self.assertIn("acceptPreview(rawCached,directAuthenticatedProofEpoch)",TRANSPORT)
        self.assertIn("originalV05aDrawReady:original!==null||directProofReady",TRANSPORT)
        self.assertIn("refreshOriginalVerifierAsyncFromNative",TRANSPORT)
        self.assertIn("authenticatedOwnedProofEpochFromNative",TRANSPORT)
        self.assertIn("scout-r5-jni-draw-methods-ready",TRANSPORT)
        self.assertIn("scout-r5-jni-single-draw-enter",TRANSPORT)
        self.assertIn("scout-r5-jni-precharge-authenticated-proof-ready",TRANSPORT)
        self.assertIn("scout-r5-jni-postdraw-authenticated-proof-observed",TRANSPORT)
        self.assertIn("jniConfirmedDraw(1,current.catalogDigest)",TRANSPORT)
        self.assertIn("raw.authenticatedOwnedProofEpoch<=initialProofEpoch",TRANSPORT)
        self.assertIn("postProofEpoch!==raw.authenticatedOwnedProofEpoch",TRANSPORT)
        self.assertIn("AUTHENTICATED_OWNED_PROOF_MAX_AGE_MS = 120000L",GATEWAY)
        self.assertIn("requireFreshAuthenticatedOwnedProof(now);",GATEWAY)
        self.assertIn("sameOwnedSnapshot(after, authenticatedAfter);",GATEWAY)
        self.assertIn("publishAuthenticatedOwnedProof(authenticatedAfter)",GATEWAY)
        self.assertIn('put("authenticatedOwnedProofEpoch", postDrawProofEpoch)',GATEWAY)
        direct_start=TRANSPORT.index("if(action==='draw'&&!javaAvailable)")
        direct_end=TRANSPORT.index("\n  let initial=null;",direct_start)
        direct_block=TRANSPORT[direct_start:direct_end]
        self.assertNotIn("verifiedOriginalFor(",direct_block)
        self.assertIn("jniAuthenticatedOwnedProofEpoch()",direct_block)
        self.assertIn("jniClaimNativeDelivery(requestKey)",TRANSPORT)
        self.assertIn("jniAcknowledgeNativeReadback(key,JSON.stringify(receipt))",TRANSPORT)
        self.assertIn("cachedOwnedProfileFromNative",GATEWAY)
        self.assertIn("saomd-authenticated-owned-cache-v1.json",GATEWAY)
        self.assertIn("persistOwnedCache(app, verifiedOwned);",GATEWAY)
        self.assertIn("pendingRecoveryFromNative",GATEWAY)
        self.assertIn("acknowledgeRecoveredNativeReadbackFromNative",GATEWAY)
        self.assertIn("direct-jni-authenticated-native-owned-recovery",GATEWAY)
        self.assertIn("scout-r5-pending-recovery-detected",TRANSPORT)
        self.assertIn("scout-r5-native-recovery-plan-published",TRANSPORT)
        self.assertIn("scout-r5-cached-owned-restore-plan-published",TRANSPORT)
        self.assertIn("SAOMDR5ScoutCachedOwnedRecoveryProvider",TRANSPORT)
        self.assertIn("jniCachedOwnedProfile()",TRANSPORT)
        self.assertIn("scout-r5-jni-recovery-acknowledged",TRANSPORT)
        self.assertIn("publishScoutRecovery(plan)",TRANSPORT)
        self.assertIn("transport.beginNativeRecovery(plan)",SCOUT)
        self.assertIn("native-animation-suppressed-recovery-hydration",SCOUT)
        self.assertIn("transport.requestAsync('init'",SCOUT)
        self.assertIn("transport.requestAsync('draw'",SCOUT)

    def test_native_ack_requires_all_authenticated_ids_and_new_masters(self):
        self.assertIn("acknowledgeVerifiedNativeReadback",GATEWAY)
        self.assertIn("originalV05aVerifierPassed",GATEWAY)
        self.assertIn('receipt.getJSONArray("nativeRows")',GATEWAY)
        self.assertIn("expected.keySet().equals(current.keySet())",GATEWAY)
        self.assertIn("newMasters.equals(actualNew)",GATEWAY)
        self.assertIn("journal(context).delete();",GATEWAY)
        self.assertIn('"ack".equals(operation)',GATEWAY)
        self.assertIn('acknowledgeVerifiedNativeReadback(',GATEWAY)
        self.assertIn('app,ackKey,ackReceipt',GATEWAY)
        self.assertIn('Gateway.submitAckAsync(',TRANSPORT)
        self.assertIn('acknowledgeAfterOriginalNativeReadbackAsync',TRANSPORT)
        self.assertIn('SAOMDR5ScoutNativeReadbackConsumer',SCOUT)
        self.assertNotIn('nativeDeliveryAttempted", false)) return true',GATEWAY)

if __name__=="__main__":
    unittest.main()
