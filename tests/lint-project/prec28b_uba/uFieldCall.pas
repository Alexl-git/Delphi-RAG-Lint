unit uFieldCall;

{ used-before-assignment: High / Low / SizeOf of a field ask the compiler, and a method of a record field fills that field
  (PREC28-B). }

interface

type
  TCell = record
  private
    FValue: Integer;
  public
    procedure Clear;
    property Value: Integer read FValue;
  end;

  TMessage = record
    Id: Integer;
    Data: TCell;
  end;

  TPart = record
    R, G: Byte;
  end;
  PPart = ^TPart;

function Colour(ARed: Double): Integer;
function ColourOf(ARed: Double): Integer;
function ThroughPointer(ARed: Double): Integer;
procedure Fetch(out AMessage: TMessage);
function FetchId: Integer;

implementation

procedure TCell.Clear;
begin
  FValue := 0;
end;

function Colour(ARed: Double): Integer;
var
  Temp: TPart;
begin
  Temp.R := Round(ARed * High(Temp.R));
  Temp.G := 0;
  Result := Temp.R + Temp.G;
end;

function ColourOf(ARed: Double): Integer;
var
  Temp: TPart;
begin
  Temp.R := Round(ARed * Temp.G); // HIT
  Result := Temp.R;
end;

function ThroughPointer(ARed: Double): Integer;
var
  Temp: PPart;
begin
  Temp.R := Round(ARed * High(Temp.R)); // HIT
  Result := 0;
end;

procedure Fetch(out AMessage: TMessage);
var
  Local: TMessage;
begin
  Local.Data.Clear;
  Local.Id := 1;
  AMessage := Local;
end;

function FetchId: Integer;
var
  Local: TMessage;
begin
  Result := Local.Data.Value; // HIT
end;

end.
