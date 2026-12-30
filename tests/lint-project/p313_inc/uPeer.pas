unit uPeer;

interface

procedure Peer(ACode: Integer);

implementation

uses
  uHost;

procedure Peer(ACode: Integer);
begin
  case ACode of
    ERR_ONE, ERR_TWO, ERR_THREE: Host;
    ERR_FOUR, ERR_FIVE, ERR_SIX: Host;
  end;
end;

end.