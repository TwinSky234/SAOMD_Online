package org.cocos2dx.lib;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.util.Properties;
import java.util.UUID;

/** Persisted new-install proof. No native save, party, grants or network calls. */
public final class SaomdFirstLoginLedger {
    public interface Store {
        byte[] read() throws Exception; // null only when no ledger exists
        void writeAtomic(byte[] bytes) throws Exception;
    }
    private final Store store;
    private Properties state;
    public SaomdFirstLoginLedger(Store value) throws Exception {
        store=value;
        byte[] saved=store.read();
        if(saved==null)return;
        if(saved.length>4096)throw new IllegalStateException("Oversized first-login ledger");
        Properties loaded=new Properties();loaded.load(new ByteArrayInputStream(saved));
        if(!"1".equals(loaded.getProperty("version")) ||
           !loaded.getProperty("enrollment", "").matches("[a-f0-9]{32}") ||
           !loaded.getProperty("phase", "").matches("OBSERVED|CREDENTIAL_WRITTEN|ACCOUNT_BOUND|COMPLETE"))
            throw new IllegalStateException("Invalid first-login ledger");
        String phase=loaded.getProperty("phase");
        if(!phase.equals("OBSERVED") && !loaded.getProperty("fingerprint", "").matches("[a-f0-9]{64}"))
            throw new IllegalStateException("Missing enrollment binding");
        if((phase.equals("ACCOUNT_BOUND") || phase.equals("COMPLETE")) && !isUuid(loaded.getProperty("account", "")))
            throw new IllegalStateException("Missing account binding");
        state=loaded;
    }
    private static boolean isUuid(String value) {
        return value!=null && value.matches("[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}");
    }
    private void commit(Properties next) throws Exception {
        ByteArrayOutputStream out=new ByteArrayOutputStream();next.store(out,"SAOMD first-login metadata");
        store.writeAtomic(out.toByteArray());state=next;
    }
    private Properties copy(){Properties next=new Properties();next.putAll(state);return next;}
    /** Must run synchronously before the first native load, not on a timer. */
    public synchronized boolean observe(boolean beforeNativeLoad, boolean credential,
            boolean publicIdentity, boolean nativeFiles, boolean partySelection) throws Exception {
        if(!beforeNativeLoad || credential || publicIdentity || nativeFiles || partySelection)return false;
        if(state!=null)return true;
        Properties next=new Properties();next.setProperty("version","1");
        next.setProperty("phase","OBSERVED");
        next.setProperty("enrollment",UUID.randomUUID().toString().replace("-",""));
        commit(next);return true;
    }
    public synchronized boolean credentialWritten(String fingerprint) throws Exception {
        if(state==null || fingerprint==null || !fingerprint.matches("[a-f0-9]{64}"))return false;
        if(!state.getProperty("phase").equals("OBSERVED"))
            return fingerprint.equals(state.getProperty("fingerprint"));
        Properties next=copy();next.setProperty("fingerprint",fingerprint);
        next.setProperty("phase","CREDENTIAL_WRITTEN");commit(next);return true;
    }
    /** A lost first registration response is ambiguous; do not invent created=true. */
    public synchronized boolean registered(String fingerprint,String account,boolean created) throws Exception {
        if(state==null || fingerprint==null || !fingerprint.equals(state.getProperty("fingerprint")) || !isUuid(account))return false;
        if(state.getProperty("phase").equals("COMPLETE"))return false;
        if(state.getProperty("phase").equals("ACCOUNT_BOUND"))return account.equals(state.getProperty("account"));
        if(!created || !state.getProperty("phase").equals("CREDENTIAL_WRITTEN"))return false;
        Properties next=copy();next.setProperty("account",account);next.setProperty("phase","ACCOUNT_BOUND");
        commit(next);return true;
    }
    public synchronized String enrollment(){return state==null?null:state.getProperty("enrollment");}
    public synchronized String boundAccount(){return state==null?null:state.getProperty("account");}
    public synchronized String phase(){return state==null?null:state.getProperty("phase");}
    public synchronized boolean complete(String account) throws Exception {
        if(state==null || !isUuid(account) || !account.equals(state.getProperty("account")))return false;
        if(state.getProperty("phase").equals("COMPLETE"))return true;
        if(!state.getProperty("phase").equals("ACCOUNT_BOUND"))return false;
        Properties next=copy();next.setProperty("phase","COMPLETE");commit(next);return true;
    }
}
