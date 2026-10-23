package org.cocos2dx.lib;

import android.util.Log;

/** An obsolete analytics connection failure must only terminate its own worker. */
public final class SaomdLegacyTelemetryGuard implements Thread.UncaughtExceptionHandler {
 private final Thread.UncaughtExceptionHandler previous;
 private SaomdLegacyTelemetryGuard(Thread.UncaughtExceptionHandler handler){previous=handler;}
 public static synchronized void install(){
  Thread.UncaughtExceptionHandler handler=Thread.getDefaultUncaughtExceptionHandler();
  if(handler==null||handler instanceof SaomdLegacyTelemetryGuard)return;
  Thread.setDefaultUncaughtExceptionHandler(new SaomdLegacyTelemetryGuard(handler));
  Log.i("SAOMD_TELEMETRY_GUARD","legacy-telemetry-guard-installed");
 }
 static boolean expectedFailure(Thread thread,Throwable failure){
  if(thread==null||failure==null||!"growthbeat-thread".equals(thread.getName())||
    !"com.growthbeat.GrowthbeatException".equals(failure.getClass().getName())||
    !"Failed create HttpURLConnection".equals(failure.getMessage()))return false;
  boolean connection=false,worker=false;
  for(StackTraceElement frame:failure.getStackTrace()){
   connection|="com.growthbeat.http.BaseHttpClient".equals(frame.getClassName())&&"generateHttpURLConnection".equals(frame.getMethodName());
   worker|="com.growthbeat.Growthbeat$1".equals(frame.getClassName())&&"run".equals(frame.getMethodName());
  }
  return connection&&worker;
 }
 @Override public void uncaughtException(Thread thread,Throwable failure){
  if(expectedFailure(thread,failure)){
   Log.w("SAOMD_TELEMETRY_GUARD","obsolete-analytics-connection-failed-worker-stopped");
   return;
  }
  previous.uncaughtException(thread,failure);
 }
}
