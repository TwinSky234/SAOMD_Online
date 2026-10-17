package com.saomd.photoncompat;
import android.app.Activity;
import android.os.Bundle;
import android.widget.TextView;
public final class ProbeActivity extends Activity {
  @Override public void onCreate(Bundle state) {
    super.onCreate(state);
    TextView text=new TextView(this);
    text.setText("SAOMD native Photon compatibility test\nSynthetic player only. No game account access.");
    text.setPadding(24,48,24,24);setContentView(text);
    new Thread(() -> {
      try {System.loadLibrary("cocos2dcpp");System.loadLibrary("saomd_gadget");}
      catch(Throwable error){android.util.Log.e("SAOMD_NATIVE_SDK","Loader failure",error);}
    },"native-sdk-probe").start();
  }
}
