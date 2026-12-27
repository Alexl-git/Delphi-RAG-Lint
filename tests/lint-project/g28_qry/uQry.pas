unit uQry;
interface
uses System.SysUtils, System.IOUtils, System.Classes, System.StrUtils, System.Math, Winapi.Windows, Xml.XMLIntf;
type
  TRow = record A: Integer; end;
  TRows = array of TRow;
  TBox = class
    FStream: TStream;
    FFile: TFileStream;
    FRows: TRows;
    FNode: IXMLNode;
    FName: string;
    procedure Save(const ABuf; ACount: Integer);
    procedure Walk;
    procedure WalkList(const AData: TRows);
    procedure Reset;
    function IsReady: Boolean;
    procedure Spin;
    procedure Copies(L: TStringList; const S: string; N, D: Integer);
    procedure Files(const A, B: string);
  end;
implementation
procedure TBox.Save(const ABuf; ACount: Integer);
var M: TMemoryStream;
begin
  FStream.Write(ABuf, ACount); // HIT stream-read-result-ignored
  FFile.Write(ABuf, ACount); // HIT stream-read-result-ignored
  M := TMemoryStream.Create;
  M.Write(ABuf, ACount); // OK stream-read-result-ignored
  M.Free;
end;
procedure TBox.Walk;
var I: Byte;
begin
  for I := 0 to High(FRows) do // HIT loop-var-too-narrow
    FRows[I].A := 0;
end;
procedure TBox.WalkList(const AData: TRows);
var I: SmallInt;
begin
  for I := 0 to High(AData) do // HIT loop-var-too-narrow
    FRows[I].A := AData[I].A;
end;
procedure TBox.Reset;
var N: IXMLNode; D: IDispatch; R: TRow;
begin
  FillChar(N, SizeOf(N), 0); // HIT wrong-size-memory-op
  FillChar(D, SizeOf(D), 0); // HIT wrong-size-memory-op
  FillChar(R, SizeOf(R), 0); // OK wrong-size-memory-op
end;
function TBox.IsReady: Boolean;
begin
  Result := FName <> '';
end;
procedure TBox.Spin;
var T: Cardinal;
begin
  T := GetTickCount;
  while GetTickCount() - T < 100 do ; // HIT empty-loop-body
  while not IsReady() do ; // HIT empty-loop-body
  while not FNode.HasAttribute('done') do ; // HIT empty-loop-body
end;
procedure TBox.Copies(L: TStringList; const S: string; N, D: Integer);
var P: PChar; T: string; V: Integer; X: string;
begin
  X := IfThen(L.Count > 0, L[0], ''); // HIT ifthen-both-branches
  V := IfThen(D <> 0, N div D, 0); // HIT ifthen-both-branches
  X := IfThen(FileExists(S), TFile.ReadAllText(S), ''); // HIT ifthen-both-branches
  X := IfThen(V > 0, S, T); // OK ifthen-both-branches
  if S = '' then V := 1;
  P := @S[1]; // HIT first-char-address
  SetLength(T, 10);
  P := @T[1]; // OK first-char-address
end;
procedure TBox.Files(const A, B: string);
begin
  if UpperCase(ExtractFileName(A)) = ExtractFileName(B) then Exit; // HIT filename-compare-case
  if UpperCase(ExtractFileName(A)) = UpperCase(ExtractFileName(B)) then Exit; // OK filename-compare-case
  if ExtractFileName(A) = ExtractFileName(B) then Exit; // HIT filename-compare-case
end;
end.