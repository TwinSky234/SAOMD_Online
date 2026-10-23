package org.cocos2dx.lib;
import com.growthbeat.GrowthbeatException;
public final class TelemetryGuardCheck {
 static void check(boolean yes){if(!yes)throw new AssertionError();}
 static GrowthbeatException failure(String message,boolean worker){
  GrowthbeatException e=new GrowthbeatException(message);
  e.setStackTrace(new StackTraceElement[]{new StackTraceElement("com.growthbeat.http.BaseHttpClient","generateHttpURLConnection","X",1),new StackTraceElement(worker?"com.growthbeat.Growthbeat$1":"other.Worker","run","X",1)});return e;
 }
 public static void main(String[] args){
  Thread legacy=new Thread("growthbeat-thread"),main=new Thread("main");
  check(SaomdLegacyTelemetryGuard.expectedFailure(legacy,failure("Failed create HttpURLConnection",true)));
  check(!SaomdLegacyTelemetryGuard.expectedFailure(main,failure("Failed create HttpURLConnection",true)));
  check(!SaomdLegacyTelemetryGuard.expectedFailure(legacy,failure("another fault",true)));
  check(!SaomdLegacyTelemetryGuard.expectedFailure(legacy,failure("Failed create HttpURLConnection",false)));
  check(!SaomdLegacyTelemetryGuard.expectedFailure(legacy,new IllegalStateException("Failed create HttpURLConnection")));
  Thread.UncaughtExceptionHandler before=Thread.getDefaultUncaughtExceptionHandler();final int[] delegated={0};
  try{
   Thread.setDefaultUncaughtExceptionHandler((t,e)->delegated[0]++);SaomdLegacyTelemetryGuard.install();
   Thread.UncaughtExceptionHandler guard=Thread.getDefaultUncaughtExceptionHandler();SaomdLegacyTelemetryGuard.install();check(guard==Thread.getDefaultUncaughtExceptionHandler());
   guard.uncaughtException(legacy,failure("Failed create HttpURLConnection",true));check(delegated[0]==0);
   guard.uncaughtException(main,failure("Failed create HttpURLConnection",true));guard.uncaughtException(legacy,new OutOfMemoryError());check(delegated[0]==2);
  }finally{Thread.setDefaultUncaughtExceptionHandler(before);}
  System.out.println("Telemetry guard: 9 scope/delegation/idempotence checks passed");
 }
}
