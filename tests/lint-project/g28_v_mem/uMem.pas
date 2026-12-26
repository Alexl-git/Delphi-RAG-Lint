unit uMem;
interface
uses Winapi.Windows, System.SysUtils;
type
  PRec = ^TRec;
  TRec = record
    Name: string;
    City: string;
  end;
  TBase = class
    procedure Note(AHandle: THandle); virtual;
  end;
  TDerived = class(TBase)
    procedure Signal;
  end;
function MakeRec: PRec;
procedure Paint(DC: HDC; AOldPen: HPEN);
function Digest: TBytes;
implementation
procedure TBase.Note(AHandle: THandle);
begin
end;
procedure TDerived.Signal;
var H: THandle;
begin
  H := CreateEvent(nil, True, False, nil);
  SetEvent(H);
  inherited Note(H);
end;
function MakeRec: PRec;
var P: PRec;
begin
  GetMem(P, SizeOf(TRec)); // HIT managed-type-raw-memory
  Pointer(P.Name) := nil;
  P.City := 'x';
  Result := P;
end;
procedure Paint(DC: HDC; AOldPen: HPEN);
var Pen: HPEN; Brush: HBRUSH;
begin
  Pen := CreatePen(PS_SOLID, 1, 0);
  SelectObject(DC, Pen);
  Brush := CreateSolidBrush(0); // HIT handle-leak
  FillRect(DC, Rect(0, 0, 10, 10), Brush);
  DeleteObject(SelectObject(DC, AOldPen));
end;
function Sum(P: PByte): TBytes;
begin
  SetLength(Result, 1);
  Result[0] := P^;
end;
function Digest: TBytes;
var P: PByte;
begin
  GetMem(P, 64); // HIT raw-memory-leak
  P^ := 1;
  Result := Sum(P);
end;
function MakeWhole: PRec;
var P: PRec;
begin
  GetMem(P, SizeOf(TRec)); // OK managed-type-raw-memory
  Pointer(P.Name) := nil;
  Pointer(P.City) := nil;
  P.City := 'x';
  Result := P;
end;
procedure PaintBoth(DC: HDC);
var Pen, OldPen: HPEN; Brush, OldBrush: HBRUSH;
begin
  Pen := CreatePen(PS_SOLID, 1, 0); // OK handle-leak
  Brush := CreateSolidBrush(0); // OK handle-leak
  OldPen := SelectObject(DC, Pen);
  OldBrush := SelectObject(DC, Brush);
  FillRect(DC, Rect(0, 0, 10, 10), Brush);
  DeleteObject(SelectObject(DC, OldPen));
  DeleteObject(SelectObject(DC, OldBrush));
end;
function Wrap(P: PByte): TBase;
begin
  Result := TBase.Create;
end;
function MakeBase: TBase;
var P: PByte;
begin
  GetMem(P, 64); // OK raw-memory-leak
  P^ := 1;
  Result := Wrap(P);
end;
end.