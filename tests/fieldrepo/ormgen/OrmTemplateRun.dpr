program OrmTemplateRun;

{$APPTYPE CONSOLE}

{ drag-lint 1.65 lane ORMT-A2 -- runs the units `repo gen-orm` writes for the fixture table SHAPES of
  tests\autotest\run_v165_ORMT_A2.ps1 (ORM-redo T1, Template spec 1.3 items A5, A7, A9-A11, A13, A14) against the
  stub units (the _SERVER units are in the uses so their Load / Save lines compile) of this folder; MStreams carries data the way the ORM3 unit does.
  One PASS / FAIL line per check, then "SUMMARY pass=N fail=M". }

uses
  System.SysUtils,
  System.Classes,
  Vcl.Graphics,
  Data.SqlTimSt,
  MSCTYPES,
  MStreams,
  iSHAPES,
  uSHAPES,
  uSHAPES_SERVER,
  iEK,
  uEK,
  uEK_SERVER;

var
  GPass: Integer = 0;
  GFail: Integer = 0;

procedure Check(const pName: string; pCond: Boolean);
begin
  if pCond then
    Inc(GPass)
  else
    Inc(GFail);
  Writeln(if pCond then 'PASS ' else 'FAIL ', pName);
end;

{ bytes the memory manager holds allocated now }
function HeapUsed: NativeUInt;
var
  vState: TMemoryManagerState;
  I: Integer;
begin
  GetMemoryManagerState(vState);
  Result := vState.TotalAllocatedMediumBlockSize + vState.TotalAllocatedLargeBlockSize;
  for I := Low(vState.SmallBlockTypeStates) to High(vState.SmallBlockTypeStates) do
    Result := Result + vState.SmallBlockTypeStates[I].UseableBlockSize * vState.SmallBlockTypeStates[I].AllocatedBlockCount;
end;

procedure Fill(pObj: TmcSHAPES);
begin
  pObj.ID := 7;
  pObj.NAME := 'alpha';
  pObj.QTY := 5;
  pObj.FLAG := True;
  pObj.AMOUNT := 2.5;
  pObj.WHENAT := EncodeDate(2026, 12, 2);
  pObj.STAMP := DateTimeToSQLTimeStamp(EncodeDate(2026, 12, 2));
  pObj.RAW := TBytes.Create(1, 2, 3);
  pObj.STATUS := osDone;
  pObj.NOTES.Text := 'note';
end;

procedure TestSetters;
var
  vObj: TmcSHAPES;
  vList: TStringList;
  vBytes: TBytes;
  vPic: TPicture;
  vBefore: NativeUInt;
  I: Integer;
begin
  vObj := TmcSHAPES.Create(nil);
  vList := TStringList.Create;
  vPic := TPicture.Create;
  try
    vList.Text := 'given';
    vObj.NOTES := vList;
    Check('A5a setter copies the list content into the own list', (vObj.NOTES <> vList) and (vObj.NOTES.Text = vList.Text));
    vList.Text := 'changed';
    Check('A5b changing the caller''s list leaves the object', vObj.NOTES.Text = 'given'#13#10);
    vObj.NOTES := nil;
    Check('A5c nil empties the own list, the list stays', (vObj.NOTES <> nil) and (vObj.NOTES.Count = 0));
    vObj.Modified := False;
    vObj.NOTES := vObj.NOTES;
    Check('A5d self-assignment keeps the list', vObj.NOTES <> nil);
    vBefore := HeapUsed;
    for I := 1 to 200 do
      vObj.NOTES := vList;
    Check('A5e no leak over 200 setter calls', HeapUsed <= vBefore + 4096);
    vBytes := TBytes.Create(4, 5);
    vObj.RAW := vBytes;
    vBytes[0] := 9;
    Check('A7a TBytes setter copies the array (Copy)', vObj.RAW[0] = 4);
    Check('A9a TPicture column created by the constructor', vObj.PIC <> nil);
    vObj.PIC := vPic;
    Check('A9b TPicture setter keeps the own instance', vObj.PIC <> vPic);
  finally
    vPic.Free;
    vList.Free;
    vObj.Free;
  end;
end;

procedure TestStream;
var
  vA, vB: TmcSHAPES;
  vS: TABZMemoryStream;
  vList: TStringList;
  vBefore: NativeUInt;
  vOk: Boolean;
  I: Integer;
begin
  vA := TmcSHAPES.Create(nil);
  vB := TmcSHAPES.Create(nil);
  vS := TABZMemoryStream.Create;
  try
    Fill(vA);
    Check('A7b Writer with three bytes', vA.Writer(vS));
    vS.Position := 0;
    vList := vB.NOTES;
    vB.Modified := False;
    vOk := vB.Reader(vS);
    Check('A7c Reader round trip: bytes back', vOk and (Length(vB.RAW) = 3) and (vB.RAW[2] = 3));
    Check('A7d Reader round trip: every column after the bytes', (vB.STATUS = osDone) and (vB.WHENAT = EncodeDate(2026, 12, 2)) and
      (vB.NAME = 'alpha') and (vB.QTY = 5));
    Check('A10a Reader fills the own list (same instance, same text)', (vB.NOTES = vList) and (vB.NOTES.Text = 'note'#13#10));
    Check('A11 Reader does not set Modified (fields, not setters)', not vB.Modified);
    vS.Clear;
    vA.RAW := nil;
    Check('A7e Writer with an empty byte array', vA.Writer(vS));
    vS.Position := 0;
    Check('A7f Reader of an empty byte array', vB.Reader(vS) and (Length(vB.RAW) = 0) and (vB.STATUS = osDone));
    vS.Clear;
    Check('A9c Writer / Reader with the created TPicture', vA.Writer(vS));
    vBefore := HeapUsed;
    for I := 1 to 200 do
    begin
      vS.Position := 0;
      vB.Reader(vS);
    end;
    Check('A10b no leak over 200 Reader calls', HeapUsed <= vBefore + 4096);
  finally
    vS.Free;
    vB.Free;
    vA.Free;
  end;
end;

procedure TestInitialize;
var
  vObj: TmcSHAPES;
begin
  vObj := TmcSHAPES.Create(nil);
  try
    Fill(vObj);
    vObj.Initialize;
    Check('A13a Initialize resets every scalar column', (vObj.ID = 0) and (vObj.NAME = '') and (vObj.QTY = 0) and not vObj.FLAG and
      (vObj.AMOUNT = 0) and (vObj.STAMP.Year = 0) and (vObj.STATUS = osNew));
    Check('A13b Initialize empties the list and the bytes, keeps the instances', (vObj.NOTES <> nil) and (vObj.NOTES.Count = 0) and
      (Length(vObj.RAW) = 0) and (vObj.PIC <> nil));
    Check('A14 a zero-time TDateTime default starts at 0', vObj.WHENAT = 0);
  finally
    vObj.Free;
  end;
end;

begin
  try
    TestSetters;
    TestStream;
    TestInitialize;
  except
    on E: Exception do
      Check('no exception: ' + E.ClassName + ': ' + E.Message, False);
  end;
  Writeln(Format('SUMMARY pass=%d fail=%d', [GPass, GFail]));
  if GFail > 0 then
    ExitCode := 1;
end.
