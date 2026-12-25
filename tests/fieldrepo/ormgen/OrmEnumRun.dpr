program OrmEnumRun;

{$APPTYPE CONSOLE}

{ drag-lint 1.65 lane ORMT-A1 (E2b) -- runs the units `repo gen-orm` writes for a table with two enumeration
  columns (STATUS stored as a byte, KIND as a SMALLINT), against the stub units of this folder. Contract:
  Initialize sets every enumeration to Low(T); a TComponent stream carries each enumeration as its BYTE
  (DefineProperties) and not by identifier (the published property is stored False), and reads it back.
  uORDERS_SERVER is in the uses so its Load / Save lines compile. One PASS / FAIL line per check, then
  "SUMMARY pass=N fail=M". }

uses
  System.SysUtils,
  System.Classes,
  MSCTYPES,
  uMicObjectBase,
  iORDERS,
  uORDERS,
  uORDERS_SERVER,
  IuMicObject in 'IuMicObject.pas',
  MStreams in 'MStreams.pas',
  uMicBinaryStream in 'uMicBinaryStream.pas';

type
  TOrdersAccess = class(TmcORDERS);

var
  GPass: Integer = 0;
  GFail: Integer = 0;

procedure Check(const pName: string; pOk: Boolean; const pDetail: string = '');
begin
  if pOk then
  begin
    Inc(GPass);
    Writeln('PASS ', pName);
  end
  else
  begin
    Inc(GFail);
    Writeln('FAIL ', pName, ' ', pDetail);
  end;
end;

function StreamText(pObj: TComponent): string;
var
  vBin, vTxt: TMemoryStream;
  vS: TStringStream;
begin
  vBin := TMemoryStream.Create;
  vTxt := TMemoryStream.Create;
  vS := TStringStream.Create('');
  try
    vBin.WriteComponent(pObj);
    vBin.Position := 0;
    ObjectBinaryToText(vBin, vTxt);
    vTxt.Position := 0;
    vS.CopyFrom(vTxt, vTxt.Size);
    Result := vS.DataString;
  finally
    vS.Free;
    vTxt.Free;
    vBin.Free;
  end;
end;

procedure Run;
var
  vA, vB: TmcORDERS;
  vBin: TMemoryStream;
  vText: string;
begin
  vA := TmcORDERS.Create(nil);
  vB := TmcORDERS.Create(nil);
  vBin := TMemoryStream.Create;
  try
    vA.STATUS := osDone;
    vA.KIND := okWholesale;
    TOrdersAccess(vA).Initialize;
    Check('E1 Initialize sets each enumeration to Low(T)', (vA.STATUS = Low(TOrderStatus)) and (vA.KIND = Low(TOrderKind)));
    vA.STATUS := osDone;
    vA.KIND := okRetail;
    vText := StreamText(vA);
    Check('E2 the stream carries each enumeration as its byte', vText.Contains('STATUSByte = 2') and vText.Contains('KINDByte = 1'), vText);
    Check('E3 the stream does not carry the identifier (stored False)', not vText.Contains('osDone') and not vText.Contains('okRetail'), vText);
    vBin.WriteComponent(vA);
    vBin.Position := 0;
    vBin.ReadComponent(vB);
    Check('E4 WriteComponent / ReadComponent round trip keeps both enumerations', (vB.STATUS = osDone) and (vB.KIND = okRetail),
      Format('%d %d', [Ord(vB.STATUS), Ord(vB.KIND)]));
  finally
    vBin.Free;
    vB.Free;
    vA.Free;
  end;
end;

begin
  try
    Run;
  except
    on E: Exception do
      Check('no exception', False, E.ClassName + ': ' + E.Message);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.