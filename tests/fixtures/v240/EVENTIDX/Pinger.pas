unit Pinger;

{ EVENTIDX24 fixture: a component class with a FORWARD declaration (TPingEvent needs the
  name before the class body), so the index holds two `class` rows named TPinger in this
  file. Its event property OnPing is backed by FOnPing, which Ping calls (PINGCALL). }

interface

uses
  System.Classes;

type
  TPinger = class;

  TPingEvent = procedure(pSender: TPinger) of object;

  TPinger = class(TComponent)
  private
    FOnPing: TPingEvent;
  public
    procedure Ping;
  published
    property OnPing: TPingEvent read FOnPing write FOnPing;
  end;

implementation

procedure TPinger.Ping;
begin
  if Assigned(FOnPing) then
    FOnPing(Self); { PINGCALL }
end;

end.
