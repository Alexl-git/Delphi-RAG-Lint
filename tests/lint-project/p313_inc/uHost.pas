unit uHost;

interface

{$I uHost.inc}

procedure Host;

implementation

uses
  uPeer;

procedure Host;
begin
  Peer(ERR_ONE);
end;

end.