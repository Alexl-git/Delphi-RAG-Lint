unit DLT.T2a3.CheckInitReceiver;

/// <summary>check-init RECEIVER proof (lane HBRECV, 1.52): an instance-field read is SET when the call site's
/// receiver provably had its writer method called first (no re-assignment, no escape in between); any unproven site
/// keeps MAY-BE-UNSET and adds receiver-unproven naming the site. Per case: headline verdict, exit code, scope
/// instance, and per judged use the verdict, the exact reason codes and the why text. Every MAY case has a SET twin.</summary>
/// <remarks>Twin of tests\autotest\run_check_init_receiver.ps1 in its cli mode: answers come from the verb
/// check-init &lt;QName&gt; --db &lt;db&gt; --json in-process, not from the compiled RecvDriver. The driver-only checks
/// (byte-identical second run, idempotence, CLI-equals-driver) are not twinned. 22 cases x 2 checks + 1 index test
/// (2 fixtures) + 2 comparator controls. Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2a3.Hb;

type
  /// <summary>run_check_init_receiver.ps1 twin (cli mode).</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CheckInitReceiverTest = class
  strict private
    FWork: string;
    FSuite: TDLHbSuite;
    function FirstWith(pSet: Boolean): Integer;
  public
    /// <summary>Copies and indexes both fixtures once, then asks every case once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the suite and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Every fixture indexes with exit 0.</summary>
    [Test] procedure FixturesIndexed;
    /// <summary>Per case: verdict, scope, summary and every judged use match exactly.</summary>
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
    /// <summary>Per case: the exit code is the expected one (SET -> 0, otherwise 1).</summary>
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
    /// <summary>Comparator control: a flipped verdict is reported.</summary>
    [Test] procedure ControlComparatorReportsFlip;
    /// <summary>Comparator control: a dropped receiver-unproven is reported.</summary>
    [Test] procedure ControlComparatorReportsDroppedReason;
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir;

const
  FIX_COUNT: Integer = 2;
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
var
  Opts: TDLHbOpts;
begin
  FWork:= TDLWorkDir.New('t2a3-hbrecv');
  Opts:= Default(TDLHbOpts);
  Opts.Instance:= True;
  Opts.ReasonsExact:= True;
  Opts.ThirdIsWhy:= True;
  Opts.StrictMarker:= True;
  FSuite:= TDLHbSuite.Create(FWork, ReceiverCases, Opts);
end;

procedure TDLT2a3CheckInitReceiverTest.TearDownFixture;
begin
  FSuite.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CheckInitReceiverTest.FixturesIndexed;
begin
  Assert.AreEqual<Integer>(FIX_COUNT, Length(FSuite.Fixtures), 'fixture count');
  Assert.AreEqual('', FSuite.IndexBad, 'fixtures whose index did not exit 0');
end;

procedure TDLT2a3CheckInitReceiverTest.CaseExact(pIndex: Integer);
begin
  Assert.AreEqual('', FSuite.Exact(pIndex), FSuite.Cases[pIndex].Name + ': ' + FSuite.Cases[pIndex].Target + ' exact');
end;

procedure TDLT2a3CheckInitReceiverTest.CaseExit(pIndex: Integer);
begin
  Assert.AreEqual(FSuite.Cases[pIndex].WantExit, FSuite.Codes[pIndex], FSuite.Cases[pIndex].Name + ': exit');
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