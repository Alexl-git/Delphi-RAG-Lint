unit uCtor;

interface

type
  TBase = class
  private
    OnHandQty: Integer;
    FValue: Integer;
  public
    constructor Create(Init: Boolean); overload;
    constructor Create; overload;
    constructor CreateNamed(const A: string); virtual;
    function CalcQty: Integer; virtual;
    procedure Init; virtual;
  end;
implementation
constructor TBase.Create(Init: Boolean);
begin
  if Init then Self.Init; // HIT virtual-method-in-constructor
end;
constructor TBase.Create;
begin
  OnHandQty := CalcQty; // HIT virtual-method-in-constructor
end;
constructor TBase.CreateNamed(const A: string);
begin
end;
function TBase.CalcQty: Integer; begin Result := FValue; end;
procedure TBase.Init; begin end;

end.
