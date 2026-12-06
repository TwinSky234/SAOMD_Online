"""Guard the intended first-launch-only startup wiring contract.

These checks are static source regressions, not an Android device execution test.
"""
from pathlib import Path

SOURCE=(Path(__file__).resolve().parents[1] /
        "android/java/org/cocos2dx/lib/SaomdStandaloneIdentity.java").read_text("utf-8")

def test_registration_starts_at_app_boot_not_link_start():
    assert "public static void onAppStart(Context context)" in SOURCE
    assert "onLinkStart(Context context)" not in SOURCE
    assert "APP_BOOT_CALLED.compareAndSet(false, true)" in SOURCE
    assert "registerInBackground(context.getApplicationContext())" in SOURCE

def test_first_enrollment_saves_private_identity_before_any_request():
    assert "getNoBackupFilesDir()" in SOURCE
    assert "AndroidKeyStore" in SOURCE
    assert "AES/GCM/NoPadding" in SOURCE
    assert SOURCE.index("atomicWrite(file, encrypted(secret));") < SOURCE.index("new URL(ENROLL_URL).openConnection()")
    assert "Public identity exists without its secret" in SOURCE

def test_relaunch_is_idempotent_and_does_not_silently_replace_account():
    assert "retryPending(Context context)" in SOURCE
    assert "String secret = credential(app);" in SOURCE
    assert "installation-identity-reused" in SOURCE
    assert "identity-server-mismatch" in SOURCE
    assert "first-launch-enrollment-saved" in SOURCE

def test_does_not_block_android_main_thread_or_embed_existing_player_token():
    assert "new Thread(new Runnable()" in SOURCE
    assert 'setConnectTimeout(5000)' in SOURCE
    assert '"POST"' in SOURCE
    assert "Toast.makeText" in SOURCE
    assert '"Bearer "' not in SOURCE
