package org.cocos2dx.lib;

import android.app.Activity;
import android.app.ActivityManager;
import android.app.AlertDialog;
import android.content.Context;
import android.content.DialogInterface;
import android.os.Handler;
import android.os.Looper;
import android.util.AtomicFile;
import android.util.Log;
import android.widget.Toast;
import org.json.JSONObject;
import org.json.JSONArray;
import java.io.*;
import java.lang.reflect.Method;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;
import javax.net.ssl.HttpsURLConnection;

/** Account-backed personal free Shop. No store credentials or payment receipts. */
public final class SaomdFreeShop implements Runnable {
 private static final String URL_BASE="https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-shop";
 private static final AtomicBoolean STARTED=new AtomicBoolean(),BUSY=new AtomicBoolean();
 private static final int[] AMOUNTS={5,25,50,125,250,360,700};
 private final Context app;
 private long seenNonce,lastRefresh;
 private SaomdFreeShop(Context context){app=context.getApplicationContext();}
 public static void start(Context context){if(STARTED.compareAndSet(false,true))new Thread(new SaomdFreeShop(context),"SAOMD-Free-Shop").start();}
 private File external(String name)throws Exception{
  File base=app.getExternalFilesDir(null);if(base==null)throw new IOException();
  File folder=new File(base,"free-shop");if(!folder.isDirectory()&&!folder.mkdirs())throw new IOException();
  return new File(folder,name);
 }
 private static byte[] read(InputStream in,int max)throws Exception{
  ByteArrayOutputStream out=new ByteArrayOutputStream();byte[] b=new byte[4096];int n;
  while((n=in.read(b))!=-1){if(out.size()+n>max)throw new IOException();out.write(b,0,n);}return out.toByteArray();
 }
 private static void write(File path,JSONObject value)throws Exception{
  AtomicFile file=new AtomicFile(path);FileOutputStream out=null;
  try{out=file.startWrite();out.write(value.toString().getBytes(StandardCharsets.UTF_8));file.finishWrite(out);out=null;}
  finally{if(out!=null)file.failWrite(out);}
 }
 private Object gateway(String name,Class<?> returnType)throws Exception{
  Method m=Class.forName("org.cocos2dx.lib.SaomdStandaloneScoutGateway").getDeclaredMethod(name,Context.class);
  if(m.getReturnType()!=returnType)throw new IllegalStateException();m.setAccessible(true);return m.invoke(null,app);
 }
 private JSONObject account()throws Exception{return (JSONObject)gateway("existingPublicReceipt",JSONObject.class);}
 private JSONObject request(String path,JSONObject body)throws Exception{
  String token=(String)gateway("existingCredential",String.class);
  HttpsURLConnection c=(HttpsURLConnection)new URL(URL_BASE+path).openConnection();
  try{
   c.setConnectTimeout(5000);c.setReadTimeout(12000);c.setInstanceFollowRedirects(false);
   c.setRequestProperty("Authorization","Bearer "+token);c.setRequestProperty("Content-Type","application/json");
   if(body!=null){c.setRequestMethod("POST");c.setDoOutput(true);byte[] b=body.toString().getBytes(StandardCharsets.UTF_8);
    c.setFixedLengthStreamingMode(b.length);try(OutputStream out=c.getOutputStream()){out.write(b);}}
   if(c.getResponseCode()!=200)throw new IOException("Shop request failed");
   try(InputStream in=c.getInputStream()){return new JSONObject(new String(read(in,32768),StandardCharsets.UTF_8));}
  }finally{c.disconnect();}
 }
 private JSONObject refresh()throws Exception{
  JSONObject owner=account(),catalog=request("/catalog",null);
  if(catalog.getInt("version")!=1||catalog.getInt("build")!=555||!"registered-free-diamond-shop".equals(catalog.getString("scope"))||
     !owner.getString("player_id").equals(catalog.getString("player_id"))||!owner.getString("player_code").equals(catalog.getString("player_code")))throw new IllegalStateException();
  long balance=catalog.getLong("diamonds");if(balance<0||balance>2147483647L)throw new IllegalStateException();
  JSONArray products=catalog.getJSONArray("products");if(products.length()!=AMOUNTS.length)throw new IllegalStateException();
  for(int i=0;i<AMOUNTS.length;i++){JSONObject p=products.getJSONObject(i);int amount=AMOUNTS[i];
   if(!("md-"+amount).equals(p.getString("id"))||p.getInt("diamonds")!=amount||p.getInt("cost")!=0||!"FREE".equals(p.getString("price_label")))throw new IllegalStateException();}
  File root=app.getExternalFilesDir(null),card=new File(root,"town-promotions/images/diamond_shop/list_ver_1_16/free.png");
  if(!card.getParentFile().isDirectory()&&!card.getParentFile().mkdirs())throw new IOException();
  if(!card.isFile())try(InputStream in=app.getAssets().open("free-shop-card.png");OutputStream out=new FileOutputStream(card)){out.write(read(in,1048576));}
  long now=System.currentTimeMillis();catalog.put("preparedForProcess",android.os.Process.myPid()).put("preparedAt",now).put("validUntil",now+300000L);
  write(external("catalog.json"),catalog);
  write(external("wallet.json"),new JSONObject().put("version",1).put("scope","verified-free-shop-wallet").put("player_id",owner.getString("player_id"))
    .put("diamonds",balance).put("preparedForProcess",android.os.Process.myPid()).put("preparedAt",now).put("validUntil",now+300000L));
  lastRefresh=now;Log.i("SAOMD_FREE_SHOP","catalog-ready count="+products.length());return catalog;
 }
 private Activity activity()throws Exception{
  try{Object value=Class.forName("org.cocos2dx.lib.Cocos2dxHelper").getMethod("getActivity").invoke(null);if(value instanceof Activity)return (Activity)value;}catch(Exception ignored){}
  Object value=Class.forName("org.cocos2dx.lib.Cocos2dxActivity").getMethod("getContext").invoke(null);if(!(value instanceof Activity))throw new IllegalStateException();return (Activity)value;
 }
 private void notifyUser(final String text){new Handler(Looper.getMainLooper()).post(new Runnable(){public void run(){Toast.makeText(app,text,Toast.LENGTH_LONG).show();}});}
 private void confirm(final String product,final long nonce)throws Exception{
  int amount=0;for(int n:AMOUNTS)if(("md-"+n).equals(product))amount=n;if(amount==0)throw new IllegalStateException();
  final Activity host=activity();final int credit=amount;
  if(!BUSY.compareAndSet(false,true))return;
  host.runOnUiThread(new Runnable(){public void run(){
   if(host.isFinishing()){BUSY.set(false);return;}
   new AlertDialog.Builder(host).setTitle("Confirm").setMessage("Add "+credit+" Memory Diamonds to your account for free?")
    .setNegativeButton("Cancel",new DialogInterface.OnClickListener(){public void onClick(DialogInterface d,int which){BUSY.set(false);}})
    .setPositiveButton("Claim",new DialogInterface.OnClickListener(){public void onClick(DialogInterface d,int which){
     new Thread(new Runnable(){public void run(){try{claim(product,nonce);}catch(Exception ignored){notifyUser("Claim not confirmed. Tap the same pack to retry safely.");Log.w("SAOMD_FREE_SHOP","claim-pending-retained");}finally{BUSY.set(false);}}},"SAOMD-Free-Shop-Claim").start();
    }}).setOnCancelListener(new DialogInterface.OnCancelListener(){public void onCancel(DialogInterface d){BUSY.set(false);}}).show();
  }});
 }
 private void claim(String product,long nonce)throws Exception{
  JSONObject scout=new JSONObject((String)Class.forName("org.cocos2dx.lib.SaomdStandaloneScoutGateway").getMethod("pendingStatus",Context.class).invoke(null,app));
  if(scout.getBoolean("pending")){notifyUser("Finish the pending Scout recovery before claiming diamonds.");return;}
  JSONObject owner=account();AtomicFile file=new AtomicFile(new File(app.getFilesDir(),"free-shop-pending.json"));JSONObject pending;
  if(file.getBaseFile().exists()||new File(file.getBaseFile()+".bak").exists()){
   byte[] bytes=file.readFully();if(bytes.length>4096)throw new IOException();pending=new JSONObject(new String(bytes,StandardCharsets.UTF_8));
   if(!owner.getString("player_id").equals(pending.getString("player_id"))||!product.equals(pending.getString("product_id")))throw new IllegalStateException();
  }else{
   pending=new JSONObject().put("player_id",owner.getString("player_id")).put("product_id",product).put("request_key",UUID.randomUUID().toString());
   write(file.getBaseFile(),pending);
  }
  String key=pending.getString("request_key");if(!key.matches("[0-9a-f-]{36}"))throw new IllegalStateException();
  JSONObject receipt=request("/claim",new JSONObject().put("protocol",1).put("client_build",555).put("product_id",product).put("request_key",key));
  if(receipt.getInt("version")!=1||!"registered-free-diamond-claim".equals(receipt.getString("scope"))||
    !owner.getString("player_id").equals(receipt.getString("player_id"))||!product.equals(receipt.getString("product_id"))||!key.equals(receipt.getString("request_key")))throw new IllegalStateException();
  JSONObject current=refresh();long now=System.currentTimeMillis();
  write(external("wallet.json"),new JSONObject().put("version",1).put("scope","verified-free-shop-wallet").put("player_id",owner.getString("player_id"))
    .put("diamonds",current.getLong("diamonds")).put("preparedForProcess",android.os.Process.myPid()).put("preparedAt",now).put("validUntil",now+300000L));
  file.delete();
  try{Class.forName("org.cocos2dx.lib.SaomdStandaloneScoutGateway").getMethod("refreshOriginalVerifierAsyncFromNative").invoke(null);}catch(Exception ignored){}
  Log.i("SAOMD_FREE_SHOP","claim-confirmed");notifyUser("Memory Diamonds added. Balance: "+current.getLong("diamonds"));
 }
 public void run(){
  try{while(!Thread.currentThread().isInterrupted()){
   try{
    ActivityManager.RunningAppProcessInfo state=new ActivityManager.RunningAppProcessInfo();ActivityManager.getMyMemoryState(state);
    if(state.importance<=ActivityManager.RunningAppProcessInfo.IMPORTANCE_VISIBLE){
     if(System.currentTimeMillis()-lastRefresh>60000L)try{refresh();}catch(Exception ignored){lastRefresh=System.currentTimeMillis();Log.w("SAOMD_FREE_SHOP","catalog-unavailable");}
     File command=external("request.json");if(command.isFile()&&command.length()<1024){JSONObject value;
      try(InputStream in=new FileInputStream(command)){value=new JSONObject(new String(read(in,1024),StandardCharsets.UTF_8));}
      long nonce=value.getLong("nonce");if(value.getInt("preparedForProcess")==android.os.Process.myPid()&&nonce>seenNonce&&Math.abs(System.currentTimeMillis()-nonce)<30000L){seenNonce=nonce;confirm(value.getString("product_id"),nonce);}
     }
    }
   }catch(Exception ignored){Log.w("SAOMD_FREE_SHOP","command-unavailable");}
   Thread.sleep(250L);
  }}catch(InterruptedException ignored){Thread.currentThread().interrupt();}finally{STARTED.set(false);}
 }
}

