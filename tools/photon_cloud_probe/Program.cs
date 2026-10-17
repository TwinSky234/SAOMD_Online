using Photon.Client;
using Photon.Realtime;
using System.Diagnostics;

// Two temporary synthetic clients. Never reads game files or account credentials.
if (args.Length!=1 || !Guid.TryParse(args[0],out _)) {
    Console.Error.WriteLine("Supply your own Realtime App ID."); return 2;
}
string room="saomd-probe-"+Guid.NewGuid().ToString("N");
string payload=Guid.NewGuid().ToString("N");
var clients=new[]{new RealtimeClient(),new RealtimeClient()};
bool[] joining=new bool[2],received=new bool[2],sent=new bool[2];
var timer=Stopwatch.StartNew();
try {
    for(int i=0;i<2;i++) {
        int index=i;
        clients[i].NickName="SAOMD-test-"+i;
        // Exercise the legacy binary serializer used by the original native client.
        clients[i].RealtimePeer.SerializationProtocolType=SerializationProtocol.GpBinaryV16;
        Console.WriteLine($"client {i}: serializer {clients[i].RealtimePeer.SerializationProtocolType}");
        clients[i].StateChanged+=(oldState,state)=>Console.WriteLine($"client {index}: {state}");
        clients[i].EventReceived+=ev=>{
            if(ev.Code==190 && ev.CustomData is string s && s==payload) received[index]=true;
        };
        if(!clients[i].ConnectUsingSettings(new AppSettings {
            AppIdRealtime=args[0],AppVersion="saomd-isolated-probe-v1",FixedRegion="asia",
            Protocol=ConnectionProtocol.Udp
        })) throw new Exception("Connect request rejected locally");
    }
    while(timer.Elapsed.TotalSeconds<45) {
        for(int i=0;i<2;i++) {
            var client=clients[i];client.Service();
            if(client.State==ClientState.ConnectedToMasterServer && !joining[i]) {
                joining[i]=client.OpJoinOrCreateRoom(new EnterRoomArgs {
                    RoomName=room,RoomOptions=new RoomOptions {MaxPlayers=2,IsVisible=false,PlayerTtl=0,EmptyRoomTtl=0}
                });
            }
            if(client.InRoom && client.CurrentRoom.PlayerCount==2 && !sent[i])
                sent[i]=client.OpRaiseEvent(190,payload,RaiseEventArgs.Default,SendOptions.SendReliable);
        }
        if(received.All(x=>x)) {Console.WriteLine("PASS: two cloud clients joined one private room and exchanged reliable events both ways.");return 0;}
        if(clients.Any(c=>c.State==ClientState.Disconnected))
            throw new Exception(string.Join(", ",clients.Select(c=>c.DisconnectedCause)));
        Thread.Sleep(10);
    }
    throw new Exception("Timed out before bidirectional event exchange");
} catch(Exception error) {Console.Error.WriteLine("FAIL: "+error.Message);return 1;}
finally {
    foreach(var client in clients) client.Disconnect();
    var cleanup=Stopwatch.StartNew();
    while(cleanup.Elapsed.TotalSeconds<2) {foreach(var client in clients)client.Service();Thread.Sleep(10);}
}
