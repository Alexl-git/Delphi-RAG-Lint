unit uStoreOk;

interface

type
  TSpot = record
    X: Integer;
    Y: Integer;
  end;

  TQuery = class
  private
    FOn: Boolean;
    procedure SetFiltered(AValue: Boolean);
  public
    property Filtered: Boolean read FOn write SetFiltered;
  end;

procedure Again(AQuery: TQuery);
function MakeSpot: TSpot;
function MakeTwo(var AOther: TSpot): TSpot;
function Ask(AKind: Integer; out ABuf): Integer;
procedure Clear(out ABuf; const ASize: Integer);

implementation

procedure TQuery.SetFiltered(AValue: Boolean);
begin
  FOn := AValue;
  Writeln('filter');
end;

procedure Again(AQuery: TQuery);
begin
  AQuery.Filtered := False; // OK overwrite-before-read
  AQuery.Filtered := True;
end;

function MakeSpot: TSpot; // OK function-result-not-set
begin
  with Result do
  begin
    X := 1;
    Y := 2;
  end;
end;

function MakeTwo(var AOther: TSpot): TSpot; // OK function-result-not-set
begin
  with AOther, Result do
  begin
    X := 1;
    Y := 2;
  end;
end;

function Ask(AKind: Integer; out ABuf): Integer; // OK out-param-not-set
begin
  Result := 1;
  if AKind = 1 then
  begin
    Integer(ABuf) := 1;
    Result := 0;
  end;
end;

procedure Clear(out ABuf; const ASize: Integer); // OK out-param-not-set
begin
  if ASize > 0 then
    FillChar(ABuf, ASize, 0);
end;

{ The caller names the kind of the buffer it passes. }
procedure FillByKind(AKind: Integer; out ABuf); // OK out-param-not-set
begin
  case AKind of
    1: Integer(ABuf) := 1;
    2: Double(ABuf) := 1.5;
  end;
end;

end.
