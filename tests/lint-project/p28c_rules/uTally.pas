unit uTally;

interface

type
  TEdge = record
    A, B: string;
  end;

  TTally = class
  private
    FItems: array of Integer;
    FNames: array of string;
    FTaken: Integer;
    function GetItem(const AKey: string): Integer;
    procedure SetItem(const AKey: string; AValue: Integer);
  public
    function Take: Integer;
    function InOrder: Boolean;
    property Items[const AKey: string]: Integer read GetItem write SetItem; default;
  end;

procedure CountEnds(const AEdges: TArray<TEdge>; const ATally: TTally);

implementation

function TTally.GetItem(const AKey: string): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 0 to High(FItems) do
    if FNames[I] = AKey then Exit(FItems[I]);
end;

procedure TTally.SetItem(const AKey: string; AValue: Integer);
begin
  SetLength(FItems, Length(FItems) + 1);
  SetLength(FNames, Length(FNames) + 1);
  FNames[High(FNames)] := AKey;
  FItems[High(FItems)] := AValue;
end;

procedure CountEnds(const AEdges: TArray<TEdge>; const ATally: TTally);
begin
  for var E in AEdges do
  begin
    ATally[E.A] := ATally[E.A] + 1;
    ATally[E.B] := ATally[E.B] - 1;
  end;
end;

{ the control: two calls that count on, side by side }
function TTally.Take: Integer;
begin
  Inc(FTaken);
  Result := FTaken;
end;

function TTally.InOrder: Boolean;
begin
  Result := Take <= Take; // HIT
end;

end.
