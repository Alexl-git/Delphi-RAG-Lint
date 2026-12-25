program OrmGenAssignRun;

{$APPTYPE CONSOLE}

{ drag-lint 1.54 lane TT-GENFIX -- runs code the ORM generator wrote (OrmGenTests --emit-fixture).
  The stub units of this folder stand in for ORM3. Contract: the generated Assign (object and Imc overload) / AssignTo copy
  every stored column; a list the generator owns (created in DB-RAD 14, freed in 15) is copied by
  content into the receiver's own list; since 1.65 ORMT-A2 (A9) a TPicture is owned too and copied by content, and the
  setter of an owned column copies the content (A5), so a test that needs a nil or shared field sets it through RTTI.
  One PASS / FAIL line per check, then "SUMMARY pass=N fail=M". }

uses
  System.SysUtils,
  System.Classes,
  System.Rtti,
  Vcl.Graphics,
  Data.SqlTimSt,
  Data.FmtBcd,
  MSCTYPES,
  MStreams,
  uMicObjectBase,
  iORMFIX,
  uORMFIX,
  iPLAINFIX,
  uPLAINFIX,
  iEMPTYFIX,
  uEMPTYFIX,
  uORMFIX_SERVER,
  uORMFIX_CLIENT,
  uPLAINFIX_SERVER,
  uPLAINFIX_CLIENT,
  uMicOrmRegister, { v170 REGSPLIT: compiled and linted with the units it registers; Register is the IDE's to call }
  uFixtureRegistry,
  IuMicObject in 'IuMicObject.pas',
  uMicBinaryStream in 'uMicBinaryStream.pas';

type
  TFixAccess = class(TmcORMFIX);
  TPlainAccess = class(TmcPLAINFIX);
  TFixChild = class(TmcORMFIX);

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

procedure Fill(pObj: TmcORMFIX);
begin
  pObj.ID := 77;
  pObj.NAME := 'alpha';
  pObj.ACTIVE := True;
  pObj.AMOUNT := 12.5;
  pObj.QTY := 5;
  pObj.SMALLN := 6;
  pObj.FLAG8 := 7;
  pObj.STATUS := osDone;
  pObj.STAMP := DateTimeToSQLTimeStamp(EncodeDate(2026, 11, 23));
  pObj.WHENAT := EncodeDate(2025, 1, 2);
  pObj.RAW := TBytes.Create(1, 2, 3);
  pObj.BCD := IntegerToBcd(42);
  pObj.MEMO.Text := 'note';
end;

function SameScalars(pA: TmcORMFIX): Boolean;
begin
  Result := (pA.ID = 77) and (pA.NAME = 'alpha') and pA.ACTIVE and (pA.AMOUNT = 12.5) and (pA.QTY = 5) and
    (pA.SMALLN = 6) and (pA.FLAG8 = 7) and (pA.STATUS = osDone) and (pA.STAMP.Year = 2026) and
    (pA.WHENAT = EncodeDate(2025, 1, 2)) and (Length(pA.RAW) = 3) and (BcdToInteger(pA.BCD) = 42);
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

{ sets the private field pField of pObj (the setter of an owned column copies the content since 1.65 ORMT-A2) }
procedure SetField(pObj: TObject; const pField: string; pValue: TObject);
var
  vCtx: TRttiContext;
begin
  vCtx.GetType(pObj.ClassType).GetField(pField).SetValue(pObj, pValue);
end;

{ the list the field held is the caller's to free once the field is nil }
procedure DropMemo(pObj: TmcORMFIX);
var
  vOld: TStringList;
begin
  vOld := pObj.MEMO;
  SetField(pObj, 'fMEMO', nil);
  vOld.Free;
end;

procedure TestAssign;
var
  vSrc, vDst, vByI: TmcORMFIX;
  vChild: TFixChild;
  vSrcI: ImcORMFIX;
begin
  vSrc := TmcORMFIX.Create(nil);
  vSrcI := vSrc;
  vDst := TmcORMFIX.Create(nil);
  vByI := TmcORMFIX.Create(nil);
  vChild := TFixChild.Create(nil);
  try
    Fill(vSrc);
    vDst.Modified := False;
    vDst.Assign(vSrc);
    Check('A1 Assign copies every scalar column', SameScalars(vDst));
    Check('A2 Assign leaves the source as it was', SameScalars(vSrc) and (vSrc.MEMO.Text = 'note'#13#10));
    Check('A3 Assign does not set Modified (fields, like Assign(Imc))', not vDst.Modified);
    vByI.Assign(vSrcI);
    Check('A4 owned list: same text, own instance', (vDst.MEMO <> vSrc.MEMO) and (vDst.MEMO.Text = vSrc.MEMO.Text));
    Check('A4b Assign(Imc): own instance, same text (owner ruling 2026-11-23)', (vByI.MEMO <> vSrc.MEMO) and (vByI.MEMO.Text = vSrc.MEMO.Text));
    vChild.Assign(vSrc);
    Check('A5 descendant receives the copy', SameScalars(vChild));
  finally
    vChild.Free;
    vByI.Free;
    vDst.Free;
    vSrcI := nil;
  end;
end;

procedure TestAssignTo;
var
  vSrc, vDst: TmcORMFIX;
begin
  vSrc := TmcORMFIX.Create(nil);
  vDst := TmcORMFIX.Create(nil);
  try
    Fill(vSrc);
    vDst.Modified := False;
    TFixAccess(vSrc).AssignTo(vDst);
    Check('T1 AssignTo copies every scalar column', SameScalars(vDst));
    Check('T2 AssignTo leaves Self as it was', SameScalars(vSrc) and (vSrc.MEMO.Text = 'note'#13#10));
    Check('T3 AssignTo sets Dest.Modified (property setters)', vDst.Modified);
    Check('T4 owned list: same text, own instance', (vDst.MEMO <> vSrc.MEMO) and (vDst.MEMO.Text = vSrc.MEMO.Text));
  finally
    vDst.Free;
    vSrc.Free;
  end;
end;

procedure TestOwnedList;
var
  vSrc, vDst: TmcORMFIX;
  vBefore: NativeUInt;
  vHit, I: Integer;
begin
  vSrc := TmcORMFIX.Create(nil);
  vDst := TmcORMFIX.Create(nil);
  try
    Fill(vSrc);
    vDst.Assign(vSrc);
    vSrc.MEMO.Text := 'changed';
    Check('O1 changing the source does not change the copy (Assign)', vDst.MEMO.Text = 'note'#13#10);
    vDst.MEMO.Text := 'other';
    Check('O2 changing the copy does not change the source', vSrc.MEMO.Text = 'changed'#13#10);
    TFixAccess(vSrc).AssignTo(vDst);
    vSrc.MEMO.Text := 'again';
    Check('O3 AssignTo: equal text, own instance, independent', (vDst.MEMO <> vSrc.MEMO) and (vDst.MEMO.Text = 'changed'#13#10));
    { nil source list: the copy is emptied, not nilled }
    DropMemo(vSrc);
    vDst.MEMO.Text := 'x';
    vDst.Assign(vSrc);
    Check('O4 nil source list empties the copy (Assign)', (vDst.MEMO <> nil) and (vDst.MEMO.Count = 0));
    vDst.MEMO.Text := 'x';
    TFixAccess(vSrc).AssignTo(vDst);
    Check('O5 nil source list empties the copy (AssignTo)', (vDst.MEMO <> nil) and (vDst.MEMO.Count = 0));
    { nil destination list }
    SetField(vSrc, 'fMEMO', TStringList.Create);
    vSrc.MEMO.Text := 'kept';
    DropMemo(vDst);
    vHit := 0;
    try
      vDst.Assign(vSrc);
    except
      Inc(vHit);
    end;
    try
      TFixAccess(vSrc).AssignTo(vDst);
    except
      Inc(vHit);
    end;
    Check('O6 nil destination list: no exception either way, nothing created', (vHit = 0) and (vDst.MEMO = nil));
    { self-assignment }
    vSrc.Assign(vSrc);
    TFixAccess(vSrc).AssignTo(vSrc);
    Check('O7 self-assignment keeps the list', vSrc.MEMO.Text = 'kept'#13#10);
  finally
    vDst.Free;
    vSrc.Free;
  end;
  { free both: no double free, no leak (the test objects own what they made) }
  vHit := 0;
  vBefore := HeapUsed;
  for I := 1 to 200 do
  try
    vSrc := TmcORMFIX.Create(nil);
    vDst := TmcORMFIX.Create(nil);
    Fill(vSrc);
    vDst.Assign(vSrc);
    TFixAccess(vSrc).AssignTo(vDst);
    vDst.Free;
    vSrc.Free;
  except
    Inc(vHit);
  end;
  Check('O8 freeing both raises nothing', vHit = 0);
  Check('O9 no leak over 200 Assign / AssignTo / Free rounds', HeapUsed <= vBefore + 4096);
end;

procedure TestNotOwned;
var
  vSrc, vDst: TmcORMFIX;
  vPic: TPicture;
begin
  vSrc := TmcORMFIX.Create(nil);
  vDst := TmcORMFIX.Create(nil);
  vPic := TPicture.Create;
  try
    vSrc.PIC := vPic;
    Check('N0 the TPicture setter keeps the own instance (1.65 A9)', (vSrc.PIC <> nil) and (vSrc.PIC <> vPic));
    vDst.Assign(vSrc);
    Check('N1 the TPicture column is owned: Assign keeps the own instance (1.65 A9)', (vDst.PIC <> nil) and (vDst.PIC <> vSrc.PIC) and (vDst.PIC <> vPic));
    TFixAccess(vSrc).AssignTo(vDst);
    Check('N2 same for AssignTo', (vDst.PIC <> nil) and (vDst.PIC <> vSrc.PIC));
  finally
    vPic.Free;
    vDst.Free;
    vSrc.Free;
  end;
end;

{ the stream column STRM: pMode 0 = Assign(object), 1 = AssignTo, 2 = Assign(Imc). The caller holds both objects by an interface }
procedure CopyBy(pMode: Integer; pSrc, pDst: TmcORMFIX);
begin
  case pMode of
    0: pDst.Assign(pSrc);
    1: TFixAccess(pSrc).AssignTo(pDst);
  else
    pDst.Assign(pSrc as ImcORMFIX);
  end;
end;

procedure FillStrm(pObj: TmcORMFIX);
var
  vB: TBytes;
begin
  vB := TBytes.Create(9, 8, 7);
  pObj.STRM.Size := 0;
  pObj.STRM.WriteBuffer(vB[0], 3);
  pObj.STRM.Position := 1;
end;

function SameBytes(pA, pB: TStream): Boolean;
begin
  Result := (pA.Size = pB.Size) and CompareMem(TMemoryStream(pA).Memory, TMemoryStream(pB).Memory, pA.Size);
end;

procedure DropStrm(pObj: TmcORMFIX);
var
  vOld: TABZMemoryStream;
begin
  vOld := pObj.STRM;
  SetField(pObj, 'fSTRM', nil);
  vOld.Free;
end;

procedure TestStreamColumn;
const
  CNames: array [0 .. 2] of string = ('Assign', 'AssignTo', 'Assign(Imc)');
var
  vSrc, vDst: TmcORMFIX;
  vSrcI, vDstI: ImcORMFIX;
  vMode: Integer;
  vHit: Integer;
begin
  for vMode := 0 to 2 do
  begin
    vSrc := TmcORMFIX.Create(nil);
    vSrcI := vSrc;
    vDst := TmcORMFIX.Create(nil);
    vDstI := vDst;
    try
      FillStrm(vSrc);
      vDst.STRM.WriteBuffer(vSrc.STRM.Memory^, 1);
      CopyBy(vMode, vSrc, vDst);
      Check('M' + IntToStr(vMode) + 'a ' + CNames[vMode] + ' stream: own instance, same bytes, old bytes gone',
        (vDst.STRM <> vSrc.STRM) and SameBytes(vSrc.STRM, vDst.STRM));
      Check('M' + IntToStr(vMode) + 'b ' + CNames[vMode] + ' stream: source Position kept (1), copy at Position 0',
        (vSrc.STRM.Position = 1) and (vDst.STRM.Position = 0));
      vSrc.STRM.Size := 0;
      Check('M' + IntToStr(vMode) + 'c emptying the source leaves the copy', vDst.STRM.Size = 3);
      { nil source stream: the copy is emptied }
      DropStrm(vSrc);
      CopyBy(vMode, vSrc, vDst);
      Check('M' + IntToStr(vMode) + 'd nil source stream empties the copy', (vDst.STRM <> nil) and (vDst.STRM.Size = 0));
      { nil destination stream: skipped }
      SetField(vSrc, 'fSTRM', TABZMemoryStream.Create);
      FillStrm(vSrc);
      DropStrm(vDst);
      vHit := 0;
      try
        CopyBy(vMode, vSrc, vDst);
      except
        Inc(vHit);
      end;
      Check('M' + IntToStr(vMode) + 'e nil destination stream: no exception, nothing created', (vHit = 0) and (vDst.STRM = nil));
      { self }
      CopyBy(vMode, vSrc, vSrc);
      Check('M' + IntToStr(vMode) + 'f self: stream kept', (vSrc.STRM.Size = 3) and (vSrc.STRM.Position = 1));
    finally
      vDstI := nil;
      vSrcI := nil;
    end;
  end;
end;

procedure TestAssignI;
var
  vSrc, vDst: TmcORMFIX;
  vSrcI, vDstI: ImcORMFIX;
  vBefore: NativeUInt;
  vHit, I: Integer;
  vShared: TStringList;
begin
  vSrc := TmcORMFIX.Create(nil);
  vSrcI := vSrc;
  vDst := TmcORMFIX.Create(nil);
  vDstI := vDst;
  try
    Fill(vSrc);
    vDst.Assign(vSrcI);
    Check('I1 Assign(Imc): own instance, same text', (vDst.MEMO <> vSrc.MEMO) and (vDst.MEMO.Text = 'note'#13#10));
    vSrc.MEMO.Text := 'changed';
    Check('I2 changing the source does not change the copy', vDst.MEMO.Text = 'note'#13#10);
    DropMemo(vSrc);
    vDst.Assign(vSrcI);
    Check('I3 nil source list empties the copy', (vDst.MEMO <> nil) and (vDst.MEMO.Count = 0));
    SetField(vSrc, 'fMEMO', TStringList.Create);
    vSrc.MEMO.Text := 'kept';
    DropMemo(vDst);
    vHit := 0;
    try
      vDst.Assign(vSrcI);
    except
      Inc(vHit);
    end;
    Check('I4 nil destination list: no exception, nothing created', (vHit = 0) and (vDst.MEMO = nil));
    { both objects hold one list instance (only RTTI can share it since 1.65) }
    vShared := vSrc.MEMO;
    SetField(vDst, 'fMEMO', vShared);
    vHit := 0;
    try
      vDst.Assign(vSrcI);
    except
      Inc(vHit);
    end;
    Check('I5 aliased list: skipped, content intact', (vHit = 0) and (vShared.Text = 'kept'#13#10));
    SetField(vDst, 'fMEMO', nil);
    vSrc.Assign(vSrcI);
    Check('I6 Assign(Imc) from an interface of Self keeps the list', vSrc.MEMO.Text = 'kept'#13#10);
  finally
    vDstI := nil;
    vSrcI := nil;
  end;
  vHit := 0;
  vBefore := HeapUsed;
  for I := 1 to 200 do
  try
    vSrc := TmcORMFIX.Create(nil);
    vSrcI := vSrc;
    vDst := TmcORMFIX.Create(nil);
    vDstI := vDst;
    Fill(vSrc);
    vDst.Assign(vSrcI);
    vDstI := nil;
    vSrcI := nil;
  except
    Inc(vHit);
  end;
  Check('I8 freeing both raises nothing', vHit = 0);
  Check('I9 no leak over 200 Assign(Imc) / release rounds (delta ' + IntToStr(Int64(HeapUsed) - Int64(vBefore)) + ')', HeapUsed <= vBefore + 4096);
end;

{ The overload set Assign(TPersistent) / Assign(Imc) on a reference-counted base (stub modelled on TMicObjectBase:
  FRefCount from 0, _Release frees). MicDestroyCount counts destructors. }
procedure TestOverloads;
var
  vSrc, vDst: TmcORMFIX;
  vOther: TmcPLAINFIX;
  vSrcI, vDstI, vNilI: ImcORMFIX;
  vP, vNilP: TPersistent;
  vD0, vHit: Integer;
  vList: TStringList;
begin
  { object to object, both held only by object references: neither may be freed by the call }
  vD0 := MicDestroyCount;
  vSrc := TmcORMFIX.Create(nil);
  vDst := TmcORMFIX.Create(nil);
  Fill(vSrc);
  vDst.Assign(vSrc);
  Check('O1 object to object: copied', SameScalars(vDst));
  Check('O1b object to object: no destructor ran (no temporary interface)', MicDestroyCount = vD0);
  vDst.Assign(vDst);
  Check('O1c self assignment by object: still alive', (MicDestroyCount = vD0) and SameScalars(vDst));
  vDst.Free;
  vSrc.Free;
  Check('O1d both objects freed by their owner, exactly two destructors', MicDestroyCount = vD0 + 2);
  { interface to interface }
  vD0 := MicDestroyCount;
  vSrc := TmcORMFIX.Create(nil);
  vSrcI := vSrc;
  vDst := TmcORMFIX.Create(nil);
  vDstI := vDst;
  Fill(vSrc);
  vDstI.Assign(vSrcI);
  Check('O2 interface to interface: copied', SameScalars(vDst) and (MicDestroyCount = vD0));
  { interface receiver, object argument: the argument is converted to the interface, so it must be held by one }
  vDst.ID := 1;
  vDstI.Assign(vSrc);
  Check('O3 interface to object (object held by an interface): copied, nothing freed', (vDst.ID = 77) and (MicDestroyCount = vD0));
  { object receiver, interface argument }
  vDst.ID := 2;
  vDst.Assign(vSrcI);
  Check('O4 object to interface parameter: copied, nothing freed', (vDst.ID = 77) and (MicDestroyCount = vD0));
  { TPersistent reference: virtual dispatch to the class overload }
  vDst.ID := 3;
  vP := vDst;
  vP.Assign(vSrc);
  Check('O5 TPersistent reference: copied through the override, nothing freed', (vDst.ID = 77) and (MicDestroyCount = vD0));
  { unrelated classes }
  vHit := 0;
  vList := TStringList.Create;
  vOther := TmcPLAINFIX.Create(nil);
  try
    try
      vDst.Assign(vList);
    except
      on E: EConvertError do
        Inc(vHit);
    end;
    try
      vDst.Assign(TPersistent(vOther));
    except
      on E: EConvertError do
        Inc(vHit);
    end;
  finally
    vOther.Free;
    vList.Free;
  end;
  Check('O6 unrelated class (TStringList, another table object): EConvertError', vHit = 2);
  Inc(vD0); { the TmcPLAINFIX of O6 was destroyed }
  { nil: the literal and a nil TPersistent go to the class overload (EConvertError, as TPersistent.Assign(nil));
    a nil interface is refused by the Imc overload with the same exception (2.3; before that an EAccessViolation) }
  vHit := 0;
  try
    vDst.Assign(nil);
  except
    on E: EConvertError do
      Inc(vHit);
  end;
  vNilP := nil;
  try
    vDst.Assign(vNilP);
  except
    on E: EConvertError do
      Inc(vHit);
  end;
  Check('O7 literal nil and nil TPersistent: EConvertError from the class overload', vHit = 2);
  vNilI := nil;
  vHit := 0;
  try
    vDst.Assign(vNilI);
  except
    on E: EConvertError do
      Inc(vHit);
  end;
  Check('O8 nil interface: EConvertError from the Imc overload, nothing freed', (vHit = 1) and (MicDestroyCount = vD0));
  vDstI := nil;
  vSrcI := nil;
  Check('O9 releasing the interfaces frees both objects', MicDestroyCount = vD0 + 2);
end;
procedure TestForeign;
var
  vDst: TmcORMFIX;
  vOther: TStringList;
  vHit: Integer;
begin
  vDst := TmcORMFIX.Create(nil);
  vOther := TStringList.Create;
  vHit := 0;
  try
    try
      vDst.Assign(vOther);
    except
      on E: EConvertError do
        Inc(vHit);
    end;
    try
      TFixAccess(vDst).AssignTo(vOther);
    except
      on E: EConvertError do
        Inc(vHit);
    end;
    Check('F1 a foreign class still goes to inherited (EConvertError, both directions)', vHit = 2);
  finally
    vOther.Free;
    vDst.Free;
  end;
end;

procedure TestPlainAndEmpty;
var
  vA, vB: TmcPLAINFIX;
  vE, vF: TmcEMPTYFIX;
begin
  vA := TmcPLAINFIX.Create(nil);
  vB := TmcPLAINFIX.Create(nil);
  vE := TmcEMPTYFIX.Create(nil);
  vF := TmcEMPTYFIX.Create(nil);
  try
    vA.LINE_NO := 9;
    vA.CODE := 'x';
    vB.Assign(vA);
    Check('P1 Assign on a table without class-typed columns', (vB.LINE_NO = 9) and (vB.CODE = 'x'));
    vA.CODE := 'y';
    TPlainAccess(vA).AssignTo(vB);
    Check('P2 AssignTo on it', vB.CODE = 'y');
    vE.Assign(vF);
    Check('P3 table without stored columns: Assign does nothing and raises nothing', True);
  finally
    vF.Free;
    vE.Free;
    vB.Free;
    vA.Free;
  end;
end;

procedure TestStream;
var
  vA, vB: TmcORMFIX;
  vS: TABZMemoryStream;
begin
  vA := TmcORMFIX.Create(nil);
  vB := TmcORMFIX.Create(nil);
  vS := TABZMemoryStream.Create;
  try
    vA.STATUS := osOpen;
    vA.FLAG8 := 0;
    Check('S1 Writer', vA.Writer(vS));
    vS.Position := 0;
    Check('S2 Reader reads the enumeration through its own local', vB.Reader(vS) and (vB.STATUS = osOpen));
  finally
    vS.Free;
    vB.Free;
    vA.Free;
  end;
end;

{ v170 REGSPLIT (owner 2026-12-06, ORMGEN8): the one design-time Register hands every generated Tmc class to the IDE's
  palette hook, on the Micronite page; the runtime units register nothing (the IDE would see each class once) }
var
  GPage: string;
  GRegistered: TArray<string>;

procedure CaptureRegistration(const pPage: string; const pClasses: array of TComponentClass);
begin
  GPage := pPage;
  for var C: TComponentClass in pClasses do
    GRegistered := GRegistered + [C.ClassName];
end;

procedure TestRegister;
begin
  RegisterComponentsProc := CaptureRegistration;
  try
    uMicOrmRegister.Register;
  finally
    RegisterComponentsProc := nil;
  end;
  Check('R1 uMicOrmRegister.Register puts the three generated classes on the Micronite page, each once',
    (GPage = 'Micronite') and (string.Join(',', GRegistered) = 'TmcEMPTYFIX,TmcORMFIX,TmcPLAINFIX'));
end;

begin
  try
    Check('registry: the fixture registers its four data services', Length(RegisteredServices) = 4);  // dl:ok magic-literal@4f2f -- REVIEWED 2026-11-29 NITS: test data (number of services the fixture registers, asserted by name in the message)
    TestAssign;
    TestAssignTo;
    TestOwnedList;
    TestNotOwned;
    TestAssignI;
    TestOverloads;
    TestStreamColumn;
    TestForeign;
    TestPlainAndEmpty;
    TestStream;
    TestRegister;
  except
    on E: Exception do
    begin
      Inc(GFail);
      Writeln('FAIL unexpected ', E.ClassName, ': ', E.Message);
    end;
  end;
  Writeln('SUMMARY pass=', GPass, ' fail=', GFail);
  if GFail > 0 then
    Halt(1);
end.
