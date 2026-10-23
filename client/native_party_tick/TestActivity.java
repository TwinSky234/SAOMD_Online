package com.saomd.nativeticktest;
import android.app.Activity;
import android.os.Bundle;
import android.util.Log;
public final class TestActivity extends Activity {
  private static native int nativeSelfTest();
  private static native int nativeBindJniTest();
  private static native int nativeJniResult();
  private static native void nativeRender();
  public void onCreate(Bundle state) {
    super.onCreate(state);
    System.loadLibrary("saomd_party_tick_test");
    if(getIntent().getBooleanExtra("jni",false) || getIntent().getBooleanExtra("threadstress",false)) {
      int bind=nativeBindJniTest();
      Log.i("SAOMD_NATIVE_TICK","JNI_BIND_RESULT="+bind);
      if(bind!=0){finish();return;}
      if(getIntent().getBooleanExtra("threadstress",false)) {
        new Thread(()->{
          for(int batch=0;batch<12;batch++) {
            Thread renderer=new Thread(()->{
              for(int frame=0;frame<50;frame++) nativeRender();
            },"isolated-recreated-render-"+batch);
            renderer.start();
            try {renderer.join();} catch(InterruptedException error) {return;}
          }
          Log.i("SAOMD_NATIVE_TICK","JNI_12_THREADS_600_FRAMES_RESULT="+nativeJniResult());
          runOnUiThread(()->finish());
        },"isolated-render-coordinator").start();
        return;
      }
      new Thread(()->{
        for(int i=0;i<600;i++) {
          nativeRender();
          try {Thread.sleep(16);} catch(InterruptedException error) {return;}
        }
        Log.i("SAOMD_NATIVE_TICK","JNI_600_FRAMES_RESULT="+nativeJniResult());
        runOnUiThread(()->finish());
      },"isolated-render-thread").start();
      return;
    }
    int result=nativeSelfTest();
    Log.i("SAOMD_NATIVE_TICK", "SELFTEST_RESULT="+result);
    finish();
  }
}
