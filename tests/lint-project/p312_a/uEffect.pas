unit uEffect;

interface

uses
  System.Variants;

type
  TBox = record
    FSize: Integer;
    class operator Initialize(out ABox: TBox);
    class operator Finalize(var ABox: TBox); // OK var-param-never-written
  end;

  TRow = class
  private
    FCells: array of Variant;
    FDone: Boolean;
    function GetCell(AIndex: Integer): Variant;
  public
    procedure Grow(const AWidth: Integer; Amount: Extended); // OK money-as-float
    function Count(const AZoom: Variant): Integer;
    property Cells[AIndex: Integer]: Variant read GetCell;
    property Done: Boolean read FDone;
  end;

procedure Fill(var ASize: Integer; AStep: Integer);

implementation

class operator TBox.Initialize(out ABox: TBox);
begin
  ABox.FSize := 0;
end;

class operator TBox.Finalize(var ABox: TBox); // OK var-param-never-written
begin
  if ABox.FSize > 0 then
    Writeln(ABox.FSize);
end;

function TRow.GetCell(AIndex: Integer): Variant;
begin
  Result := FCells[AIndex];
end;

procedure TRow.Grow(const AWidth: Integer; Amount: Extended); // OK money-as-float
begin
  SetLength(FCells, AWidth);
  Writeln(AWidth * Amount);
end;

function TRow.Count(const AZoom: Variant): Integer;
begin
  Result := 0;
  if AZoom = False then // OK boolean-comparison-true
    Inc(Result);
  if Cells[1] = True then // OK boolean-comparison-true
    Inc(Result);
  if True = Self.Cells[2] then // OK boolean-comparison-true
    Inc(Result);
  if Done = True then // HIT boolean-comparison-true
    Inc(Result);
  if Self.Done = False then // HIT boolean-comparison-true
    Inc(Result);
end;

procedure Fill(var ASize: Integer; AStep: Integer); // HIT var-param-never-written
begin
  Writeln(ASize + AStep);
end;

end.
