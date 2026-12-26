unit uHandOver;

{ virtual-method-in-constructor: a procedure given as an argument is stored, not called (PREC28-B). }

interface

type
  TOnMessage = procedure(var AMessage: Integer) of object;

  TListener = class
  private
    FHandle: Integer;
  protected
    procedure Handle(var AMessage: Integer); virtual;
    function Capacity: Integer; virtual;
  public
    constructor Create;
  end;

implementation

function Register(AHandler: TOnMessage; ACount: Integer): Integer;
begin
  Result := ACount;
end;

constructor TListener.Create;
begin
  inherited Create;
  FHandle := Register(Handle, 1);
  FHandle := Register(nil, Capacity); // HIT
end;

procedure TListener.Handle(var AMessage: Integer);
begin
  AMessage := 0;
end;

function TListener.Capacity: Integer;
begin
  Result := 1;
end;

end.