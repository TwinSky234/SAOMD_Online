package com.saomd.nativeticktest;
import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
public final class TestActivity extends Activity {
  private static native int nativeSelfTest();
  public void onCreate(Bundle state) {
    super.onCreate(state);
    System.loadLibrary("saomd_party_tick_test");
    int result=nativeSelfTest();
    Log.i("SAOMD_NATIVE_TICK", "SELFTEST_RESULT="+result);
    finish();
  }
}
