package org.cocos2dx.lib;

import android.app.ActivityManager;
import android.content.Context;
import android.util.AtomicFile;
import android.util.Log;
import java.io.*;
import java.lang.reflect.Method;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicBoolean;
import javax.net.ssl.HttpsURLConnection;
import org.json.JSONObject;

/** Authenticated earned-item snapshot. Credentials remain inside Java. */
public final class SaomdQuestRewards implements Runnable {
 private static final AtomicBoolean STARTED=new AtomicBoolean();
 private static final String ITEM_HASH="8f6bdcdf0a1862e0348ab60dbbe2280853523b29803a6b2429a1ccf970a395e9";
 private final Context app;
 private SaomdQuestRewards(Context context){app=context.getApplicationContext();}
 public static void start(Context context){SaomdLegacyTelemetryGuard.install();if(STARTED.compareAndSet(false,true))new Thread(new SaomdQuestRewards(context),"SAOMD-Quest-Rewards").start();}
 private File folder()throws Exception {
  File external=app.getExternalFilesDir(null);if(external==null)throw new IOException();
  File folder=new File(external,"quest-rewards");if(!folder.isDirectory()&&!folder.mkdirs())throw new IOException();return folder;
 }
 private static byte[] read(InputStream input)throws Exception {
  ByteArrayOutputStream out=new ByteArrayOutputStream();byte[] bytes=new byte[4096];int n;
  while((n=input.read(bytes))!=-1){if(out.size()+n>262144)throw new IOException();out.write(bytes,0,n);}return out.toByteArray();
 }
 private void refresh()throws Exception {
  Class<?> gateway=Class.forName("org.cocos2dx.lib.SaomdStandaloneScoutGateway");
  Method credential=gateway.getDeclaredMethod("existingCredential",Context.class);credential.setAccessible(true);
  Method receipt=gateway.getDeclaredMethod("existingPublicReceipt",Context.class);receipt.setAccessible(true);
  JSONObject owner=(JSONObject)receipt.invoke(null,app);
  String token=(String)credential.invoke(null,app);if(token==null||!token.matches("[A-Za-z0-9_-]{43}"))throw new IOException();
  HttpsURLConnection connection=(HttpsURLConnection)new URL("https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-quest-runs/inventory").openConnection();
  try {
   connection.setConnectTimeout(4000);connection.setReadTimeout(8000);connection.setInstanceFollowRedirects(false);connection.setRequestMethod("GET");connection.setRequestProperty("Authorization","Bearer "+token);
   if(connection.getResponseCode()!=200)throw new IOException();
   JSONObject value;try(InputStream input=connection.getInputStream()){value=new JSONObject(new String(read(input),StandardCharsets.UTF_8));}
   if(value.getInt("version")!=1||value.getInt("build")!=555||!"registered-earned-item-inventory".equals(value.getString("scope"))||!value.getBoolean("complete")||
     !owner.getString("player_id").equals(value.getString("player_id"))||!ITEM_HASH.equals(value.getString("item_source_sha256"))||value.getBoolean("formation_changes")||value.getBoolean("rewards_granted")||value.getJSONArray("items").length()>4096)throw new IOException();
   long mapped=Long.parseLong(value.getString("native_user_id"));if(mapped<100000000L||mapped>2147483647L)throw new IOException();
   long previous=0;for(int i=0;i<value.getJSONArray("items").length();i++){
    JSONObject row=value.getJSONArray("items").getJSONObject(i);long id=row.getLong("item_id"),amount=row.getLong("amount");
    if(id<=previous||id>2147483647L||amount<0||amount>2147483647L)throw new IOException();previous=id;
   }
   long now=System.currentTimeMillis();value.put("preparedForProcess",android.os.Process.myPid()).put("preparedAt",now).put("validUntil",now+30000L);
   AtomicFile target=new AtomicFile(new File(folder(),"inventory.json"));FileOutputStream output=null;
   try{output=target.startWrite();output.write(value.toString().getBytes(StandardCharsets.UTF_8));target.finishWrite(output);output=null;}finally{if(output!=null)target.failWrite(output);}
   Log.i("SAOMD_QUEST_REWARDS","earned-item-snapshot-ready count="+value.getJSONArray("items").length());
  }finally{connection.disconnect();}
 }
 public void run(){
  try{folder();}catch(Exception ignored){return;}
  long last=0;while(true){
   try{ActivityManager.RunningAppProcessInfo state=new ActivityManager.RunningAppProcessInfo();ActivityManager.getMyMemoryState(state);
    if(state.importance<=ActivityManager.RunningAppProcessInfo.IMPORTANCE_VISIBLE&&System.currentTimeMillis()-last>=10000L){last=System.currentTimeMillis();try{refresh();}catch(Exception ignored){Log.w("SAOMD_QUEST_REWARDS","earned-item-snapshot-unavailable");}}
    Thread.sleep(250);
   }catch(InterruptedException ignored){return;}catch(Exception ignored){}
  }
 }
}
