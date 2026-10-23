import org.cocos2dx.lib.SaomdFirstLoginLedger;
import java.util.Arrays;

public class FirstLoginLedgerTest {
    static final String FP=new String(new char[64]).replace('\0','a');
    static final String OTHER_FP=new String(new char[64]).replace('\0','b');
    static final String ACCOUNT="11111111-2222-4333-8444-555555555555";
    static final String OTHER="aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee";
    static int checks;
    static void check(boolean value){checks++;if(!value)throw new AssertionError("check "+checks);}
    static class Memory implements SaomdFirstLoginLedger.Store {
        byte[] bytes;int writes;boolean fail;
        public byte[] read(){return bytes==null?null:bytes.clone();}
        public void writeAtomic(byte[] value) throws Exception {
            if(fail)throw new Exception("simulated interruption");bytes=value.clone();writes++;
        }
    }
    public static void main(String[] args) throws Exception {
        for(int flag=0;flag<5;flag++) {
            Memory m=new Memory();SaomdFirstLoginLedger ledger=new SaomdFirstLoginLedger(m);
            check(!ledger.observe(flag!=0,flag==1,flag==2,flag==3,flag==4));
            check(m.writes==0 && ledger.enrollment()==null);
        }
        Memory m=new Memory();SaomdFirstLoginLedger ledger=new SaomdFirstLoginLedger(m);
        check(ledger.observe(true,false,false,false,false));String enrollment=ledger.enrollment();
        check(ledger.credentialWritten(FP));check(!ledger.registered(FP,ACCOUNT,false));
        check(!ledger.registered(OTHER_FP,ACCOUNT,true));check(!ledger.registered(FP,"100000001",true));
        check(ledger.registered(FP,ACCOUNT,true));
        ledger=new SaomdFirstLoginLedger(m);check(enrollment.equals(ledger.enrollment()));
        check(ledger.registered(FP,ACCOUNT,false));check(!ledger.registered(FP,OTHER,true));
        check(ACCOUNT.equals(ledger.boundAccount()));check(!ledger.complete(OTHER));
        check(ledger.complete(ACCOUNT));ledger=new SaomdFirstLoginLedger(m);
        check(!ledger.registered(FP,ACCOUNT,true));check("COMPLETE".equals(ledger.phase()));
        Memory interrupted=new Memory();ledger=new SaomdFirstLoginLedger(interrupted);
        check(ledger.observe(true,false,false,false,false));byte[] old=interrupted.read();
        interrupted.fail=true;try{ledger.credentialWritten(FP);throw new AssertionError();}catch(Exception expected){}
        check(Arrays.equals(old,interrupted.read()));check("OBSERVED".equals(ledger.phase()));
        Memory corrupt=new Memory();corrupt.bytes="version=broken".getBytes("US-ASCII");
        try{new SaomdFirstLoginLedger(corrupt);throw new AssertionError();}catch(IllegalStateException expected){}
        check(corrupt.writes==0);
        System.out.println("{\"ledger_checks\":"+checks+",\"passed\":true}");
    }
}
