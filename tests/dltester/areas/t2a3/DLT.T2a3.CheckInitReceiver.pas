unit DLT.T2a3.CheckInitReceiver;

/// <summary>check-init RECEIVER proof (lane HBRECV, 1.52): an instance-field read is SET when the call site's
/// receiver provably had its writer method called first (no re-assignment, no escape in between); any unproven site
/// keeps MAY-BE-UNSET and adds receiver-unproven naming the site. Per case: headline verdict, exit code, scope
/// instance, and per judged use the verdict, the exact reason codes and the why text. Every MAY case has a SET twin.</summary>
/// <remarks>Twin of tests\autotest\run_check_init_receiver.ps1 in its auto mode (114 checks -> 114 tests): the answers come
/// from the compiled RecvDriver (built here with dcc64, DLT.T2a3.HbDriver), as in the runner; the verb
/// check-init &lt;QName&gt; --db &lt;db&gt; --json supplies the CLI answer that is compared with the driver's. Per case:
/// exact, exit, byte-identical second driver run, CLI JSON equals the driver, CLI exit equals the driver (5 x 22)
/// + 2 fixture index tests + 2 comparator controls. Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2a3.Hb,
  DLT.T2a3.HbDriver;

type
  /// <summary>run_check_init_receiver.ps1 twin (cli mode).</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CheckInitReceiverTest = class
  strict private
    FWork: string;
    FSuite: TDLHbSuite;
    FOpts: TDLHbOpts;
    FDriver: TDLHbDriver;
    FDrv: TArray<string>;
    FDrv2: TArray<string>;
    FDrvCode: TArray<Integer>;
    procedure NeedDriver;
    function FirstWith(pSet: Boolean): Integer;
  public
    /// <summary>Copies and indexes both fixtures once, then asks every case once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the suite and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Per fixture: it indexes with exit 0.</summary>
    /// <param name="pIndex">Index into the distinct fixtures (in case-table order).</param>
    [Test]
    [TestCase('recv-local', '0')]
    [TestCase('recv-field', '1')]
    procedure FixtureIndexed(pIndex: Integer);
    /// <summary>Per case: the DRIVER's answer: verdict, scope, summary and every judged use match exactly.</summary>
    /// <param name="pIndex">Index into the case table.</param>
    [Test]
    [TestCase('local X.Init; X.Run SET', '0')]
    [TestCase('two objects MAY', '1')]
    [TestCase('two objects twin SET', '2')]
    [TestCase('escape between MAY', '3')]
    [TestCase('escape of another var SET', '4')]
    [TestCase('conditional Init MAY', '5')]
    [TestCase('conditional Run SET', '6')]
    [TestCase('re-assigned after Init MAY', '7')]
    [TestCase('re-assigned before Init SET', '8')]
    [TestCase('value parameter SET', '9')]
    [TestCase('var parameter MAY', '10')]
    [TestCase('Self Init; Run SET', '11')]
    [TestCase('Self Run; Init MAY', '12')]
    [TestCase('override skips write MAY', '13')]
    [TestCase('override calls inherited SET', '14')]
    [TestCase('Run in a closure MAY', '15')]
    [TestCase('Run after a closure SET', '16')]
    [TestCase('Run never called MAY', '17')]
    [TestCase('field receiver ctor SET', '18')]
    [TestCase('field receiver no Init MAY', '19')]
    [TestCase('field re-assigned MAY', '20')]
    [TestCase('field used in ctor MAY', '21')]
    procedure CaseExact(pIndex: Integer);
    /// <summary>Per case: the driver's exit code is the expected one (SET -> 0, otherwise 1).</summary>
    /// <param name="pIndex">Index into the case table.</param>
    [Test]
    [TestCase('local X.Init; X.Run SET', '0')]
    [TestCase('two objects MAY', '1')]
    [TestCase('two objects twin SET', '2')]
    [TestCase('escape between MAY', '3')]
    [TestCase('escape of another var SET', '4')]
    [TestCase('conditional Init MAY', '5')]
    [TestCase('conditional Run SET', '6')]
    [TestCase('re-assigned after Init MAY', '7')]
    [TestCase('re-assigned before Init SET', '8')]
    [TestCase('value parameter SET', '9')]
    [TestCase('var parameter MAY', '10')]
    [TestCase('Self Init; Run SET', '11')]
    [TestCase('Self Run; Init MAY', '12')]
    [TestCase('override skips write MAY', '13')]
    [TestCase('override calls inherited SET', '14')]
    [TestCase('Run in a closure MAY', '15')]
    [TestCase('Run after a closure SET', '16')]
    [TestCase('Run never called MAY', '17')]
    [TestCase('field receiver ctor SET', '18')]
    [TestCase('field receiver no Init MAY', '19')]
    [TestCase('field re-assigned MAY', '20')]
    [TestCase('field used in ctor MAY', '21')]
    procedure CaseExit(pIndex: Integer);
    /// <summary>Per case: a second driver run prints the same bytes.</summary>
    /// <param name="pIndex">Index into the case table.</param>
    [Test]
    [TestCase('local X.Init; X.Run SET', '0')]
    [TestCase('two objects MAY', '1')]
    [TestCase('two objects twin SET', '2')]
    [TestCase('escape between MAY', '3')]
    [TestCase('escape of another var SET', '4')]
    [TestCase('conditional Init MAY', '5')]
    [TestCase('conditional Run SET', '6')]
    [TestCase('re-assigned after Init MAY', '7')]
    [TestCase('re-assigned before Init SET', '8')]
    [TestCase('value parameter SET', '9')]
    [TestCase('var parameter MAY', '10')]
    [TestCase('Self Init; Run SET', '11')]
    [TestCase('Self Run; Init MAY', '12')]
    [TestCase('override skips write MAY', '13')]
    [TestCase('override calls inherited SET', '14')]
    [TestCase('Run in a closure MAY', '15')]
    [TestCase('Run after a closure SET', '16')]
    [TestCase('Run never called MAY', '17')]
    [TestCase('field receiver ctor SET', '18')]
    [TestCase('field receiver no Init MAY', '19')]
    [TestCase('field re-assigned MAY', '20')]
    [TestCase('field used in ctor MAY', '21')]
    procedure CaseDeterministic(pIndex: Integer);
    /// <summary>Per case: the CLI check-init --json answer equals the driver's (ms zeroed).</summary>
    /// <param name="pIndex">Index into the case table.</param>
    [Test]
    [TestCase('local X.Init; X.Run SET', '0')]
    [TestCase('two objects MAY', '1')]
    [TestCase('two objects twin SET', '2')]
    [TestCase('escape between MAY', '3')]
    [TestCase('escape of another var SET', '4')]
    [TestCase('conditional Init MAY', '5')]
    [TestCase('conditional Run SET', '6')]
    [TestCase('re-assigned after Init MAY', '7')]
    [TestCase('re-assigned before Init SET', '8')]
    [TestCase('value parameter SET', '9')]
    [TestCase('var parameter MAY', '10')]
    [TestCase('Self Init; Run SET', '11')]
    [TestCase('Self Run; Init MAY', '12')]
    [TestCase('override skips write MAY', '13')]
    [TestCase('override calls inherited SET', '14')]
    [TestCase('Run in a closure MAY', '15')]
    [TestCase('Run after a closure SET', '16')]
    [TestCase('Run never called MAY', '17')]
    [TestCase('field receiver ctor SET', '18')]
    [TestCase('field receiver no Init MAY', '19')]
    [TestCase('field re-assigned MAY', '20')]
    [TestCase('field used in ctor MAY', '21')]
    procedure CaseCliJson(pIndex: Integer);
    /// <summary>Per case: the CLI exit code equals the driver's.</summary>
    /// <param name="pIndex">Index into the case table.</param>
    [Test]
    [TestCase('local X.Init; X.Run SET', '0')]
    [TestCase('two objects MAY', '1')]
    [TestCase('two objects twin SET', '2')]
    [TestCase('escape between MAY', '3')]
    [TestCase('escape of another var SET', '4')]
    [TestCase('conditional Init MAY', '5')]
    [TestCase('conditional Run SET', '6')]
    [TestCase('re-assigned after Init MAY', '7')]
    [TestCase('re-assigned before Init SET', '8')]
    [TestCase('value parameter SET', '9')]
    [TestCase('var parameter MAY', '10')]
    [TestCase('Self Init; Run SET', '11')]
    [TestCase('Self Run; Init MAY', '12')]
    [TestCase('override skips write MAY', '13')]
    [TestCase('override calls inherited SET', '14')]
    [TestCase('Run in a closure MAY', '15')]
    [TestCase('Run after a closure SET', '16')]
    [TestCase('Run never called MAY', '17')]
    [TestCase('field receiver ctor SET', '18')]
    [TestCase('field receiver no Init MAY', '19')]
    [TestCase('field re-assigned MAY', '20')]
    [TestCase('field used in ctor MAY', '21')]
    procedure CaseCliExit(pIndex: Integer);
    /// <summary>Comparator control: a flipped verdict is reported.</summary>
    [Test] procedure ControlComparatorReportsFlip;
    /// <summary>Comparator control: a dropped receiver-unproven is reported.</summary>
    [Test] procedure ControlComparatorReportsDroppedReason;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.WorkDir;

const
  NDC = 'no-declared-ctor,receiver-unproven';
  SET_BY = 'SET by receiver: *';

function ReceiverCases: TArray<TDLHbCase>;
begin
  // Per use: '<file>#<marker>=<VERDICT>|<reasons exact>|<why wildcard>'; {SITE-X} stands for <file>:<line> of the // SITE-X marker.
  Result:= [
    TDLHb.Mk('local X.Init; X.Run SET', 'recv-local', 'rlWork.TLocal.FData', 'SET', 0, ['rlWork.pas#USE-LOCAL=SET||SET by receiver: *rlWork.TLocal.Init*'],
      'Summary=(receiver-proven:*'),
    TDLHb.Mk('two objects MAY', 'recv-local', 'rlWork.TTwo.FData', 'MAY-BE-UNSET', 1, [
      'rlWork.pas#USE-TWO=MAY-BE-UNSET|' + NDC + '|*receiver-unproven: {SITE-TWO}*no writer method*']),
    TDLHb.Mk('two objects twin SET', 'recv-local', 'rlWork.TTwoOk.FData', 'SET', 0, ['rlWork.pas#USE-TWOOK=SET||' + SET_BY]),
    TDLHb.Mk('escape between MAY', 'recv-local', 'rlWork.TEsc.FData', 'MAY-BE-UNSET', 1, [
      'rlWork.pas#USE-ESC=MAY-BE-UNSET|' + NDC + '|*receiver-unproven: {SITE-ESC}*escapes*']),
    TDLHb.Mk('escape of another var SET', 'recv-local', 'rlWork.TEscOk.FData', 'SET', 0, ['rlWork.pas#USE-ESCOK=SET||' + SET_BY]),
    TDLHb.Mk('conditional Init MAY', 'recv-local', 'rlWork.TCond.FData', 'MAY-BE-UNSET', 1, [
      'rlWork.pas#USE-COND=MAY-BE-UNSET|' + NDC + '|*receiver-unproven: {SITE-COND}*every path*']),
    TDLHb.Mk('conditional Run SET', 'recv-local', 'rlWork.TCondOk.FData', 'SET', 0, ['rlWork.pas#USE-CONDOK=SET||' + SET_BY]),
    TDLHb.Mk('re-assigned after Init MAY', 'recv-local', 'rlWork.TReas.FData', 'MAY-BE-UNSET', 1, [
      'rlWork.pas#USE-REAS=MAY-BE-UNSET|' + NDC + '|*receiver-unproven: {SITE-REAS}*re-assigned*']),
    TDLHb.Mk('re-assigned before Init SET', 'recv-local', 'rlWork.TReasOk.FData', 'SET', 0, ['rlWork.pas#USE-REASOK=SET||' + SET_BY]),
    TDLHb.Mk('value parameter SET', 'recv-local', 'rlWork.TParam.FData', 'SET', 0, ['rlWork.pas#USE-PARAM=SET||SET by receiver: *pX*']),
    TDLHb.Mk('var parameter MAY', 'recv-local', 'rlWork.TParamVar.FData', 'MAY-BE-UNSET', 1, [
      'rlWork.pas#USE-PARAMVAR=MAY-BE-UNSET|' + NDC + '|*receiver-unproven: {SITE-PARAMVAR}*var*parameter*']),
    TDLHb.Mk('Self Init; Run SET', 'recv-local', 'rlWork.TSelfy.FData', 'SET', 0, ['rlWork.pas#USE-SELFY=SET||SET by receiver: *Self*']),
    TDLHb.Mk('Self Run; Init MAY', 'recv-local', 'rlWork.TSelfyBad.FData', 'MAY-BE-UNSET', 1, [
      'rlWork.pas#USE-SELFYBAD=MAY-BE-UNSET|' + NDC + '|*receiver-unproven: {SITE-SELFYBAD}*']),
    TDLHb.Mk('override skips write MAY', 'recv-local', 'rlWork.TVirt.FData', 'MAY-BE-UNSET', 1, [
      'rlWork.pas#USE-VIRT=MAY-BE-UNSET|' + NDC + '|*receiver-unproven: {SITE-VIRT}*no writer method*']),
    TDLHb.Mk('override calls inherited SET', 'recv-local', 'rlWork.TVirt2.FData', 'SET', 0, ['rlWork.pas#USE-VIRT2=SET||' + SET_BY]),
    TDLHb.Mk('Run in a closure MAY', 'recv-local', 'rlWork.TClos.FData', 'MAY-BE-UNSET', 1, [
      'rlWork.pas#USE-CLOS=MAY-BE-UNSET|' + NDC + '|*receiver-unproven: {SITE-CLOS}*anonymous method*']),
    TDLHb.Mk('Run after a closure SET', 'recv-local', 'rlWork.TClosOk.FData', 'SET', 0, ['rlWork.pas#USE-CLOSOK=SET||' + SET_BY]),
    TDLHb.Mk('Run never called MAY', 'recv-local', 'rlWork.TNoCall.FData', 'MAY-BE-UNSET', 1, [
      'rlWork.pas#USE-NOCALL=MAY-BE-UNSET|' + NDC + '|*receiver-unproven: *unordered root*']),
    TDLHb.Mk('field receiver ctor SET', 'recv-field', 'rfOwner.TFw.FData', 'SET', 0, [
      'rfOwner.pas#USE-FW=SET||SET by receiver: *rfOwner.TOwner.FW*'], 'Summary=(receiver-proven:*'),
    TDLHb.Mk('field receiver no Init MAY', 'recv-field', 'rfOwner.TFwB.FData', 'MAY-BE-UNSET', 1, [
      'rfOwner.pas#USE-FWB=MAY-BE-UNSET|' + NDC + '|*receiver-unproven: {SITE-FWB}*does not call a writer method*']),
    TDLHb.Mk('field re-assigned MAY', 'recv-field', 'rfOwner.TFwR.FData', 'MAY-BE-UNSET', 1, [
      'rfOwner.pas#USE-FWR=MAY-BE-UNSET|' + NDC + '|*receiver-unproven: {SITE-FWR}*outside*constructor*']),
    TDLHb.Mk('field used in ctor MAY', 'recv-field', 'rfOwner.TFwC.FData', 'MAY-BE-UNSET', 1, [
      'rfOwner.pas#USE-FWC=MAY-BE-UNSET|' + NDC + '|*receiver-unproven: {SITE-FWC}*constructor*'])];
end;

function TDLT2a3CheckInitReceiverTest.FirstWith(pSet: Boolean): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(FSuite.Cases) do
    if (FSuite.Cases[I].Verdict = 'SET') = pSet then
      Exit(I);
end;

procedure TDLT2a3CheckInitReceiverTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2a3-hbrecv');
  FOpts:= Default(TDLHbOpts);
  FOpts.Instance:= True;
  FOpts.ReasonsExact:= True;
  FOpts.ThirdIsWhy:= True;
  FOpts.StrictMarker:= True;
  FSuite:= TDLHbSuite.Create(FWork, ReceiverCases, FOpts);
  FDriver:= TDLHbDriver.Create(TPath.Combine(FWork, 'drv'), 'recv-driver', 'RecvDriver');
  if FDriver.Exe = '' then
    Exit;
  var Cases: TArray<TDLHbCase>:= FSuite.Cases;
  SetLength(FDrv, Length(Cases));
  SetLength(FDrv2, Length(Cases));
  SetLength(FDrvCode, Length(Cases));
  for var I: Integer:= 0 to High(Cases) do
  begin
    var Code2: Integer;
    FDrv[I]:= FDriver.Answer(FSuite.DbOf(Cases[I].Fix), Cases[I].Target, Cases[I].Max, FWork, FDrvCode[I]);
    FDrv2[I]:= FDriver.Answer(FSuite.DbOf(Cases[I].Fix), Cases[I].Target, Cases[I].Max, FWork, Code2);
  end;
end;

procedure TDLT2a3CheckInitReceiverTest.NeedDriver;
begin
  Assert.AreEqual('', FDriver.Note, 'the RecvDriver build');
end;

procedure TDLT2a3CheckInitReceiverTest.TearDownFixture;
begin
  FDriver.Free;
  FSuite.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CheckInitReceiverTest.FixtureIndexed(pIndex: Integer);
begin
  Assert.IsFalse(FSuite.IndexBad.Contains(FSuite.Fixtures[pIndex] + '(exit'), 'index ' + FSuite.Fixtures[pIndex] + ' (exit 0)');
end;

procedure TDLT2a3CheckInitReceiverTest.CaseExact(pIndex: Integer);
begin
  NeedDriver;
  if (pIndex < 0) or (pIndex > High(FDrv)) then
    raise ERangeError.CreateFmt('case index %d out of range', [pIndex]);
  var Bad: TArray<string>;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(FDrv[pIndex]);
  try
    Bad:= TDLHb.Compare(FSuite.Cases[pIndex], V as TJSONObject, FSuite.FixDir(FSuite.Cases[pIndex].Fix), FOpts);
  finally
    V.Free;
  end;
  Assert.AreEqual('', string.Join(' ;; ', Bad), FSuite.Cases[pIndex].Name + ': ' + FSuite.Cases[pIndex].Target + ' exact');
end;

procedure TDLT2a3CheckInitReceiverTest.CaseExit(pIndex: Integer);
begin
  NeedDriver;
  if (pIndex < 0) or (pIndex > High(FDrv)) then
    raise ERangeError.CreateFmt('case index %d out of range', [pIndex]);
  Assert.AreEqual(FSuite.Cases[pIndex].WantExit, FDrvCode[pIndex], FSuite.Cases[pIndex].Name + ': exit');
end;

procedure TDLT2a3CheckInitReceiverTest.CaseDeterministic(pIndex: Integer);
begin
  NeedDriver;
  if (pIndex < 0) or (pIndex > High(FDrv)) then
    raise ERangeError.CreateFmt('case index %d out of range', [pIndex]);
  Assert.AreEqual(FDrv[pIndex], FDrv2[pIndex], FSuite.Cases[pIndex].Name + ': byte-identical JSON on a second run');
end;

procedure TDLT2a3CheckInitReceiverTest.CaseCliJson(pIndex: Integer);
begin
  NeedDriver;
  if (pIndex < 0) or (pIndex > High(FDrv)) then
    raise ERangeError.CreateFmt('case index %d out of range', [pIndex]);
  Assert.AreEqual(FDrv[pIndex], TDLHbDriver.NormMs(FSuite.Texts[pIndex]), FSuite.Cases[pIndex].Name + ': CLI check-init --json equals the driver');
end;

procedure TDLT2a3CheckInitReceiverTest.CaseCliExit(pIndex: Integer);
begin
  NeedDriver;
  if (pIndex < 0) or (pIndex > High(FDrv)) then
    raise ERangeError.CreateFmt('case index %d out of range', [pIndex]);
  Assert.AreEqual(FDrvCode[pIndex], FSuite.Codes[pIndex], FSuite.Cases[pIndex].Name + ': CLI exit equals the driver');
end;
procedure TDLT2a3CheckInitReceiverTest.ControlComparatorReportsFlip;
begin
  var I: Integer:= FirstWith(True);
  var Flip: TDLHbCase:= FSuite.Cases[I];
  Flip.Verdict:= 'MAY-BE-UNSET';
  Assert.IsTrue(Length(FSuite.CompareWith(Flip, I)) >= 1, 'a flipped verdict was not reported');
end;

procedure TDLT2a3CheckInitReceiverTest.ControlComparatorReportsDroppedReason;
begin
  var I: Integer:= FirstWith(False);
  var Drop: TDLHbCase:= FSuite.Cases[I];
  for var K: Integer:= 0 to High(Drop.UseList) do
    Drop.UseList[K]:= Drop.UseList[K].Replace(',receiver-unproven', '');
  Assert.IsTrue(Length(FSuite.CompareWith(Drop, I)) >= 1, 'a missing receiver-unproven was not reported');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CheckInitReceiverTest);

end.