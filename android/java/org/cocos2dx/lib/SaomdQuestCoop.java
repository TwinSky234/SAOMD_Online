package org.cocos2dx.lib;
import android.content.Context;
import android.app.ActivityManager;
import android.util.AtomicFile;
import android.util.Log;
import org.json.JSONObject;
import java.io.*;
import java.lang.reflect.Method;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;
import javax.net.ssl.HttpsURLConnection;

/** Existing registered credential -> isolated development party directory. */
public final class SaomdQuestCoop implements Runnable {
 private static final AtomicBoolean STARTED=new AtomicBoolean();
 private final Context app;
 private final String session=UUID.randomUUID().toString();
 private long seen,lastHost;
 private String advertised,member;
 private SaomdQuestCoop(Context c){app=c.getApplicationContext();}
 public static void start(Context c){if(STARTED.compareAndSet(false,true)){SaomdQuestRewards.start(c);new Thread(new SaomdQuestCoop(c),"SAOMD-Quest-Coop").start();}}
 private File file(String name)throws Exception{
  File root=app.getExternalFilesDir(null);if(root==null)throw new IOException();
  File folder=new File(root,"quest-coop");if(!folder.isDirectory()&&!folder.mkdirs())throw new IOException();return new File(folder,name);
 }
 private static byte[] read(InputStream in,int max)throws Exception{
  ByteArrayOutputStream out=new ByteArrayOutputStream();byte[] b=new byte[4096];int n;
  while((n=in.read(b))!=-1){if(out.size()+n>max)throw new IOException();out.write(b,0,n);}return out.toByteArray();
 }
 private JSONObject local(String name)throws Exception{
  JSONObject value;try(InputStream in=new FileInputStream(file(name))){value=new JSONObject(new String(read(in,4096),StandardCharsets.UTF_8));}
  long age=System.currentTimeMillis()-value.getLong("preparedAt");
  if(value.getInt("preparedForProcess")!=android.os.Process.myPid()||age<0||age>15000)throw new IOException();return value;
 }
 private JSONObject request(JSONObject input)throws Exception{
  JSONObject body=new JSONObject(input.toString());body.put("protocol",1).put("client_build",555).put("session_id",session);
  Method getter=Class.forName("org.cocos2dx.lib.SaomdStandaloneScoutGateway").getDeclaredMethod("existingCredential",Context.class);getter.setAccessible(true);
  String token=(String)getter.invoke(null,app);if(token==null||!token.matches("[A-Za-z0-9_-]{43}"))throw new IOException();
  HttpsURLConnection c=(HttpsURLConnection)new URL("https://dwttylsjxqgpukszxayf.supabase.co/functions/v1/saomd-coop/directory").openConnection();
  try{
   c.setConnectTimeout(4000);c.setReadTimeout(8000);c.setInstanceFollowRedirects(false);c.setRequestMethod("POST");c.setDoOutput(true);
   c.setRequestProperty("Authorization","Bearer "+token);c.setRequestProperty("Content-Type","application/json");
   byte[] bytes=body.toString().getBytes(StandardCharsets.UTF_8);c.setFixedLengthStreamingMode(bytes.length);try(OutputStream out=c.getOutputStream()){out.write(bytes);}
   int status=c.getResponseCode();if(status!=200)return new JSONObject().put("ok",false).put("status",status);
   JSONObject result;try(InputStream in=c.getInputStream()){result=new JSONObject(new String(read(in,131072),StandardCharsets.UTF_8));}
   if(result.getInt("version")!=1||result.getInt("build")!=555||!"development-quest-party-directory".equals(result.getString("scope")))throw new IOException();
   return result.put("ok",true);
  }finally{c.disconnect();}
 }
 private void response(long nonce,String action,JSONObject value)throws Exception{
  long now=System.currentTimeMillis();value.put("nonce",nonce).put("action",action).put("preparedForProcess",android.os.Process.myPid()).put("preparedAt",now).put("validUntil",now+30000);
  AtomicFile f=new AtomicFile(file("response.json"));FileOutputStream out=null;
  try{out=f.startWrite();out.write(value.toString().getBytes(StandardCharsets.UTF_8));f.finishWrite(out);out=null;}finally{if(out!=null)f.failWrite(out);}
 }
 private void command()throws Exception{
  JSONObject command=local("request.json");long nonce=command.getLong("nonce");if(nonce<=seen)return;seen=nonce;
  String action=command.getString("action");JSONObject body=new JSONObject().put("action",action);
  if("search".equals(action))body.put("quest_id",command.getInt("quest_id"));
  else if("join".equals(action))body.put("room_number",command.getString("room_number"));else throw new IOException();
  JSONObject result;try{result=request(body);}catch(Exception ignored){result=new JSONObject().put("ok",false).put("status",503);}
  response(nonce,action,result);Log.i("SAOMD_QUEST_COOP","directory-"+action+"-result ok="+result.optBoolean("ok"));
 }
 private void host()throws Exception{
  long now=System.currentTimeMillis();if(now-lastHost<5000)return;lastHost=now;
  JSONObject state;try{state=local("host.json");}catch(Exception ignored){state=null;}
  String number=state!=null&&state.optBoolean("open")?state.optString("room_number",""):null;
  if(number!=null&&!number.matches("[0-9]{5}"))number=null;
  if(advertised!=null&&!advertised.equals(number)){
   request(new JSONObject().put("action","close").put("room_number",advertised));advertised=null;
  }
  if(number==null)return;
  JSONObject body=new JSONObject().put("action",number.equals(advertised)?"heartbeat":"publish").put("room_number",number);
  if(!number.equals(advertised))body.put("quest_id",state.getInt("quest_id")).put("difficulty",state.getInt("difficulty")).put("native_difficulty",state.getInt("native_difficulty"));
  JSONObject result=request(body);if(result.optBoolean("ok")){advertised=number;Log.i("SAOMD_QUEST_COOP","host-directory-lease-ready");}
  else {advertised=null;Log.w("SAOMD_QUEST_COOP","host-directory-unavailable status="+result.optInt("status"));}
 }
 private void member()throws Exception{
  JSONObject state;try{state=local("member.json");}catch(Exception ignored){state=null;}
  String number=state!=null&&state.optBoolean("open")?state.optString("room_number",""):null;
  if(number!=null&&!number.matches("[0-9]{5}"))number=null;
  if(member!=null&&!member.equals(number)){request(new JSONObject().put("action","leave").put("room_number",member));member=null;}
  if(number!=null){JSONObject result=request(new JSONObject().put("action","heartbeat").put("room_number",number));if(result.optBoolean("ok"))member=number;}
 }
 public void run(){
  try{file("ready");Log.i("SAOMD_QUEST_COOP","directory-worker-ready");}catch(Exception ignored){return;}
  long memberAt=0;while(true){
   try{ActivityManager.RunningAppProcessInfo info=new ActivityManager.RunningAppProcessInfo();ActivityManager.getMyMemoryState(info);
    if(info.importance==ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND){try{command();}catch(Exception ignored){}try{host();}catch(Exception ignored){Log.w("SAOMD_QUEST_COOP","host-directory-request-failed");}
     if(System.currentTimeMillis()-memberAt>5000){memberAt=System.currentTimeMillis();try{member();}catch(Exception ignored){Log.w("SAOMD_QUEST_COOP","member-directory-request-failed");}}}}
   catch(Exception ignored){}
   try{Thread.sleep(200);}catch(InterruptedException ignored){return;}
  }
 }
}
