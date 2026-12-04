unit EvMa;

interface

type
  TMaNotify = procedure(Sender: TObject) of object;
  TMaRunner = class
  private
    FOnTick: TMaNotify;
  public
    property OnTick: TMaNotify read FOnTick write FOnTick;
  end;
  TMaOwner = class
  public
    procedure Wire(pR: TMaRunner; pO: TMaOwner);
    procedure Tick(Sender: TObject);
  end;

procedure Helper(A: Integer);
function HelperAddr: Pointer;

implementation

procedure TMaOwner.Wire(pR: TMaRunner; pO: TMaOwner);
begin
  pR.OnTick := pO.Tick;
end;

procedure TMaOwner.Tick(Sender: TObject);
begin
end;

procedure Helper(A: Integer);
begin
end;

function HelperAddr: Pointer;
begin
  Result := @Helper;
end;

end.