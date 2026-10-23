package com.saomd.onboardingprobe.v101;

import android.app.Instrumentation;
import android.content.Context;
import android.os.Bundle;
import java.io.File;
import java.io.FileOutputStream;
import java.io.FileInputStream;
import org.cocos2dx.lib.SaomdOriginalFirstLogin;
import org.cocos2dx.lib.SaomdFirstLoginLedger;
import org.json.JSONObject;

/** Separate UID, no network permission, no game/native libraries or account. */
public final class OnboardingProbe extends Instrumentation {
    private int checks;
    private void check(boolean value){checks++;if(!value)throw new AssertionError("check "+checks);}
    @Override public void onCreate(Bundle arguments){super.onCreate(arguments);start();}
    @Override public void onStart(){
        Bundle result=new Bundle();
        try {
            Context app=getTargetContext();
            check("com.saomd.onboardingprobe.v101".equals(app.getPackageName()));
            File root=app.getNoBackupFilesDir(),credential=new File(root,"saomd-credential-v1.bin"),
                ledgerFile=new File(root,"saomd-first-login-v1.properties");
            check(!ledgerFile.exists()); // Refuse an already-used probe profile.
            try(FileOutputStream out=new FileOutputStream(credential)){out.write(1);}
            SaomdOriginalFirstLogin.beforeNativeLoad(app);
            check(!ledgerFile.exists());
            check(credential.delete());
            SaomdOriginalFirstLogin.beforeNativeLoad(app);
            check(ledgerFile.exists());
            String secret="AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA";
            String account="11111111-2222-4333-8444-555555555555";
            SaomdOriginalFirstLogin.credentialWritten(secret);
            SaomdOriginalFirstLogin.registered(secret,account,false);
            check(!new JSONObject(SaomdOriginalFirstLogin.cachedEligibilityFromNative()).getBoolean("ready"));
            SaomdOriginalFirstLogin.registered(secret,account,true);
            JSONObject value=new JSONObject(SaomdOriginalFirstLogin.cachedEligibilityFromNative());
            check(value.getBoolean("ready"));
            check(value.getJSONObject("registration").getString("playerId").equals(account));
            SaomdOriginalFirstLogin.registered(secret,"aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee",true);
            check(!new JSONObject(SaomdOriginalFirstLogin.cachedEligibilityFromNative()).getBoolean("ready"));
            SaomdOriginalFirstLogin.registered(secret,account,false);
            check(new JSONObject(SaomdOriginalFirstLogin.cachedEligibilityFromNative()).getBoolean("ready"));
            check(SaomdOriginalFirstLogin.tutorialCompletedFromNative(account));
            check(!new JSONObject(SaomdOriginalFirstLogin.cachedEligibilityFromNative()).getBoolean("ready"));
            final byte[] bytes=new android.util.AtomicFile(ledgerFile).readFully();
            SaomdFirstLoginLedger persisted=new SaomdFirstLoginLedger(new SaomdFirstLoginLedger.Store(){
                public byte[] read(){return bytes;}
                public void writeAtomic(byte[] ignored){throw new AssertionError("readback wrote ledger");}
            });
            check("COMPLETE".equals(persisted.phase()));
            result.putString("report",new JSONObject().put("passed",true).put("checks",checks)
                .put("package",app.getPackageName()).put("game_account_accessed",false).toString());
            finish(-1,result);
        }catch(Throwable failure){result.putString("failure",failure.toString());finish(0,result);}
    }
}
