unit uFilledBy;

{ used-before-assignment: an overload with an untyped var parameter, with on a field, a type constant asked through a
  variable, a record without fields (PREC28-B). }

interface

uses
  Winapi.Windows, Vendor.Doors;

type
  TKind = (kiSmall, kiLarge);

  TKindHelper = record helper for TKind
    class function FromInteger(AValue: Integer): TKind; static;
    function Next: TKind;
  end;

  TNothing = record
  end;

  TRange = record
    First, Last: Integer;
  end;

  THead = record
    Sign: Integer;
    Range: TRange;
  end;

  TLoader = class
  private
    procedure Load(ACount: Integer; ABuffer: TArray<Byte>); overload;
    procedure Load(ACount: Integer; var ABuffer); overload;
    procedure Keep(ANothing: TNothing; ARange: TRange);
  public
    function SignOf: Integer;
    function LastOf(ACount: Integer): Integer;
    function LastRead: Integer;
    function Biggest: Double;
    function Sum: Double;
    procedure Store;
    function SignWhen(ACount: Integer): Integer;
    function WidthOf(ADC: HDC): Integer;
    function HeightOf(ATop: Integer): Integer;
    function LowPart: Integer;
    function Kind(AIndex: Integer): Integer;
    function Guarded(AIndex: Integer): Integer;
    function Named(AIndex: Integer): Integer;
  end;

var
  LastRange: TRange;

implementation

class function TKindHelper.FromInteger(AValue: Integer): TKind;
begin
  Result := TKind(AValue);
end;

function TKindHelper.Next: TKind;
begin
  Result := Succ(Self);
end;

procedure TLoader.Load(ACount: Integer; ABuffer: TArray<Byte>);
begin
  if ACount > Length(ABuffer) then
    Beep(400, 10);
end;

procedure TLoader.Load(ACount: Integer; var ABuffer);
begin
  FillChar(ABuffer, ACount, 1);
end;

procedure TLoader.Keep(ANothing: TNothing; ARange: TRange);
begin
  if ARange.Last > 4 then
    Beep(400, 10);
end;

function TLoader.SignOf: Integer;
var
  Head: THead;
begin
  Load(SizeOf(Integer), Head.Sign);
  Result := Head.Sign;
end;

function TLoader.LastOf(ACount: Integer): Integer;
var
  Head: THead;
begin
  with Head.Range do
  begin
    First := 1;
    Last := First + ACount;
  end;
  Result := Head.Range.Last;
end;

function TLoader.LastRead: Integer;
var
  Head: THead;
begin
  Result := Head.Range.Last; // HIT
end;

function TLoader.Biggest: Double;
var
  Top: Double;
begin
  Top := Top.MaxValue;
  Result := Top;
end;

function TLoader.Sum: Double;
var
  Top: Double;
begin
  Top := Top + 1; // HIT
  Result := Top;
end;

procedure TLoader.Store;
var
  Nothing: TNothing;
  Range: TRange;
begin
  Range.First := 1;
  Range.Last := 2;
  Keep(Nothing, Range);
end;

{ the fill runs under a test, so the read below it may find nothing }
function TLoader.SignWhen(ACount: Integer): Integer;
var
  Head: THead;
begin
  if ACount > 3 then
  begin
    Load(SizeOf(Integer), Head.Sign);
    Beep(400, Head.Sign);
  end;
  Result := Head.Sign; // HIT
end;

function TLoader.WidthOf(ADC: HDC): Integer;
var
  Metrics: TGlyphMetrics;
begin
  GetGlyphOutline(ADC, 65, GGO_METRICS, Metrics, 0, nil, Default(TMat2));
  Result := Metrics.gmCellIncX;
end;

{ Vendor.Doors only repeats the name: TDoorFrame = Vendor.Frame.TDoorFrame }
function TLoader.HeightOf(ATop: Integer): Integer;
var
  Clip: TDoorFrame;
begin
  with Clip do
  begin
    Top := ATop;
    if Top < 0 then
      Top := 0;
    Bottom := Top + 4;
  end;
  Result := Clip.Bottom - Clip.Top;
end;

{ nothing says what these two do with their argument, so nothing is proven }
function TLoader.Named(AIndex: Integer): Integer;
var
  Head: THead;
  Name: array[0..15] of AnsiChar;
begin
  AskTheHost(Name, SizeOf(Name));
  AskTheDevice(AIndex, Head.Range);
  Result := Head.Range.Last + Ord(Name[0]);
end;

{ the E of the handler is not the local E }
function TLoader.Guarded(AIndex: Integer): Integer;
var
  E: TLoader;
begin
  Result := 0;
  try
    AskTheDevice(AIndex, Result);
    E := Self;
    Result := E.SignOf;
  except
    on E: TObject do
      Beep(Length(E.ClassName), 10);
  end;
end;

{ the helper makes the value; Next reads it }
function TLoader.Kind(AIndex: Integer): Integer;
var
  First, Second: TKind;
begin
  First := First.FromInteger(AIndex);
  Second := Second.Next; // HIT
  Result := Ord(First) + Ord(Second);
end;

function TLoader.LowPart: Integer;
var
  Part: Integer absolute LastRange;
begin
  Result := Part + 1;
end;

end.
