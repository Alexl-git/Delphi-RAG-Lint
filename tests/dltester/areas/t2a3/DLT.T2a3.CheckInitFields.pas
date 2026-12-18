unit DLT.T2a3.CheckInitFields;

/// <summary>check-init on instance FIELDS (lane HBFIELDS, 1.52): per case the headline verdict, the exit code, scope
/// instance, the limits and summary it names, and per judged use (found by its // USE-... marker line) the verdict,
/// the reason codes and the witness hops. Every MAY case has a SET twin that differs by one line, one receiver or one
/// class (constructors, Init helpers, virtual call in an ancestor constructor, subclass chains, no constructor, Self
/// escape, overload).</summary>
/// <remarks>Twin of tests\autotest\run_check_init_fields.ps1 (107 checks -> 107 tests: 6 index, per case exact / exit /
/// second run / CLI json = driver / CLI exit = driver, 1 comparator control). The runner's compiled SolveDriver is run
/// in-process (CheckInit + HbAnswerJson with budget ms zeroed, exit HbExitCode); the exact and exit checks read the verb's
/// answer, which the two equality checks pin to the driver's. Category t2a3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2a3.Hb;

type
  /// <summary>run_check_init_fields.ps1 twin.</summary>
  [TestFixture]
  [Category('t2a3')]
  TDLT2a3CheckInitFieldsTest = class
  strict private
    FWork: string;
    FSuite: TDLHbSuite;
    FDrv1: TArray<string>;
    FDrv2: TArray<string>;
    FDrvCode: TArray<Integer>;
  public
    /// <summary>Copies and indexes every fixture once, then asks every case once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the suite and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One fixture was staged and indexed with exit 0.</summary>
    /// <param name="pFix">Fixture folder name.</param>
    [Test]
    [TestCase('fields-ctor', 'fields-ctor')]
    [TestCase('fields-escape', 'fields-escape')]
    [TestCase('fields-initrun', 'fields-initrun')]
    [TestCase('fields-noctor', 'fields-noctor')]
    [TestCase('fields-subclass', 'fields-subclass')]
    [TestCase('fields-virtual-in-ctor', 'fields-virtual-in-ctor')]
    procedure FixtureIndexed(const pFix: string);
    /// <summary>Per case: verdict, scope, limits, summary and every judged use match exactly.</summary>
    /// <param name="pIndex">Index into the case table.</param>
    [Test]
    [TestCase('ctor all SET', '0')]
    [TestCase('ctor half MAY', '1')]
    [TestCase('ctor helper SET', '2')]
    [TestCase('receiver Self SET', '3')]
    [TestCase('receiver other MAY', '4')]
    [TestCase('read before write MAY', '5')]
    [TestCase('write first SET', '6')]
    [TestCase('init/run MAY', '7')]
    [TestCase('init in ctor SET uses', '8')]
    [TestCase('virtual in ancestor MAY', '9')]
    [TestCase('virtual not called SET', '10')]
    [TestCase('subclass chains SET', '11')]
    [TestCase('subclass skips MAY', '12')]
    [TestCase('no ctor MAY', '13')]
    [TestCase('no writer NEVER-SET', '14')]
    [TestCase('declared ctor SET', '15')]
    [TestCase('Self escapes MAY', '16')]
    [TestCase('Self after write SET', '17')]
    [TestCase('overload ctor MAY', '18')]
    [TestCase('no overload SET', '19')]
    procedure CaseExact(pIndex: Integer);
    /// <summary>Per case: the exit code is the expected one (SET -> 0, otherwise 1).</summary>
    /// <param name="pIndex">Index into the case table.</param>
    [Test]
    [TestCase('ctor all SET', '0')]
    [TestCase('ctor half MAY', '1')]
    [TestCase('ctor helper SET', '2')]
    [TestCase('receiver Self SET', '3')]
    [TestCase('receiver other MAY', '4')]
    [TestCase('read before write MAY', '5')]
    [TestCase('write first SET', '6')]
    [TestCase('init/run MAY', '7')]
    [TestCase('init in ctor SET uses', '8')]
    [TestCase('virtual in ancestor MAY', '9')]
    [TestCase('virtual not called SET', '10')]
    [TestCase('subclass chains SET', '11')]
    [TestCase('subclass skips MAY', '12')]
    [TestCase('no ctor MAY', '13')]
    [TestCase('no writer NEVER-SET', '14')]
    [TestCase('declared ctor SET', '15')]
    [TestCase('Self escapes MAY', '16')]
    [TestCase('Self after write SET', '17')]
    [TestCase('overload ctor MAY', '18')]
    [TestCase('no overload SET', '19')]
    procedure CaseExit(pIndex: Integer);
    /// <summary>Per case: the in-process driver gives the same JSON twice (budget ms zeroed).</summary>
    /// <param name="pIndex">Index into the case table.</param>
    [Test]
    [TestCase('ctor all SET', '0')]
    [TestCase('ctor half MAY', '1')]
    [TestCase('ctor helper SET', '2')]
    [TestCase('receiver Self SET', '3')]
    [TestCase('receiver other MAY', '4')]
    [TestCase('read before write MAY', '5')]
    [TestCase('write first SET', '6')]
    [TestCase('init/run MAY', '7')]
    [TestCase('init in ctor SET uses', '8')]
    [TestCase('virtual in ancestor MAY', '9')]
    [TestCase('virtual not called SET', '10')]
    [TestCase('subclass chains SET', '11')]
    [TestCase('subclass skips MAY', '12')]
    [TestCase('no ctor MAY', '13')]
    [TestCase('no writer NEVER-SET', '14')]
    [TestCase('declared ctor SET', '15')]
    [TestCase('Self escapes MAY', '16')]
    [TestCase('Self after write SET', '17')]
    [TestCase('overload ctor MAY', '18')]
    [TestCase('no overload SET', '19')]
    procedure CaseSecondRun(pIndex: Integer);
    /// <summary>Per case: the verb's JSON (ms normalised) equals the driver's.</summary>
    /// <param name="pIndex">Index into the case table.</param>
    [Test]
    [TestCase('ctor all SET', '0')]
    [TestCase('ctor half MAY', '1')]
    [TestCase('ctor helper SET', '2')]
    [TestCase('receiver Self SET', '3')]
    [TestCase('receiver other MAY', '4')]
    [TestCase('read before write MAY', '5')]
    [TestCase('write first SET', '6')]
    [TestCase('init/run MAY', '7')]
    [TestCase('init in ctor SET uses', '8')]
    [TestCase('virtual in ancestor MAY', '9')]
    [TestCase('virtual not called SET', '10')]
    [TestCase('subclass chains SET', '11')]
    [TestCase('subclass skips MAY', '12')]
    [TestCase('no ctor MAY', '13')]
    [TestCase('no writer NEVER-SET', '14')]
    [TestCase('declared ctor SET', '15')]
    [TestCase('Self escapes MAY', '16')]
    [TestCase('Self after write SET', '17')]
    [TestCase('overload ctor MAY', '18')]
    [TestCase('no overload SET', '19')]
    procedure CaseCliJsonEqualsDriver(pIndex: Integer);
    /// <summary>Per case: the verb's exit code equals the driver's.</summary>
    /// <param name="pIndex">Index into the case table.</param>
    [Test]
    [TestCase('ctor all SET', '0')]
    [TestCase('ctor half MAY', '1')]
    [TestCase('ctor helper SET', '2')]
    [TestCase('receiver Self SET', '3')]
    [TestCase('receiver other MAY', '4')]
    [TestCase('read before write MAY', '5')]
    [TestCase('write first SET', '6')]
    [TestCase('init/run MAY', '7')]
    [TestCase('init in ctor SET uses', '8')]
    [TestCase('virtual in ancestor MAY', '9')]
    [TestCase('virtual not called SET', '10')]
    [TestCase('subclass chains SET', '11')]
    [TestCase('subclass skips MAY', '12')]
    [TestCase('no ctor MAY', '13')]
    [TestCase('no writer NEVER-SET', '14')]
    [TestCase('declared ctor SET', '15')]
    [TestCase('Self escapes MAY', '16')]
    [TestCase('Self after write SET', '17')]
    [TestCase('overload ctor MAY', '18')]
    [TestCase('no overload SET', '19')]
    procedure CaseCliExitEqualsDriver(pIndex: Integer);
    /// <summary>Comparator control: a flipped verdict is reported.</summary>
    [Test] procedure ControlComparatorReportsFlip;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.RegularExpressions,
  DLT.T2a3.HbDriver,
  DLT.WorkDir;

function FieldCases: TArray<TDLHbCase>;
begin
  // Per use: '<file>#<marker>=<VERDICT>|<reasons>|<witness routines root first>' ('*' = not asserted).
  Result:= [
    TDLHb.Mk('ctor all SET', 'fields-ctor', 'fcData.TBoth.FList', 'SET', 0, ['fcData.pas#USE-LIST=SET||'],
      'Limit=instance-by-constructors~NoLimit=use-after-free-not-judged*~Summary=(every instance: all 3 constructors set it before they return)'),
    TDLHb.Mk('ctor half MAY', 'fields-ctor', 'fcData.TBoth.FHalf', 'MAY-BE-UNSET', 1, [
      'fcData.pas#USE-HALF=MAY-BE-UNSET|ctor-misses-field,receiver-unproven|fcData.TBoth.CreateFor > fcData.TBoth.Run']),
    TDLHb.Mk('ctor helper SET', 'fields-ctor', 'fcData.TBoth.FHelped', 'SET', 0, ['fcData.pas#USE-HELPED=SET||']),
    TDLHb.Mk('receiver Self SET', 'fields-ctor', 'fcData.TPeer.FData', 'SET', 0, ['fcData.pas#USE-PEER=SET||']),
    TDLHb.Mk('receiver other MAY', 'fields-ctor', 'fcData.TPeerBad.FData', 'MAY-BE-UNSET', 1, [
      'fcData.pas#USE-PEERBAD=MAY-BE-UNSET|ctor-misses-field,receiver-unproven|fcData.TPeerBad.Create > fcData.TPeerBad.Show']),
    TDLHb.Mk('read before write MAY', 'fields-ctor', 'fcData.TEarly.FLog', 'MAY-BE-UNSET', 1, [
      'fcData.pas#USE-EARLY=MAY-BE-UNSET|writer-after-use-same-routine|fcData.TEarly.Create > fcData.TEarly.Peek']),
    TDLHb.Mk('write first SET', 'fields-ctor', 'fcData.TEarly2.FLog', 'SET', 0, ['fcData.pas#USE-EARLY2-CTOR=SET||',
      'fcData.pas#USE-EARLY2=SET||']),
    TDLHb.Mk('init/run MAY', 'fields-initrun', 'fiRunner.TRunner.FQueue', 'MAY-BE-UNSET', 1, [
      'fiRunner.pas#USE-RUN=MAY-BE-UNSET|ctor-misses-field,receiver-unproven|fiRunner.TRunner.Create > fiRunner.TRunner.Run'],
      'Summary=*fiRunner.TRunner.Init (not called by every constructor)*'),
    TDLHb.Mk('init in ctor SET uses', 'fields-initrun', 'fiRunner.TRunner2.FQueue', 'MAY-BE-UNSET', 1, [
      'fiRunner.pas#USE-DESTROY=MAY-BE-UNSET|writer-conditional|fiRunner.TRunner2.Destroy', 'fiRunner.pas#USE-FREE=SET||',
      'fiRunner.pas#USE-RUN2=SET||'],
      'Limit=use-after-free-not-judged fiRunner.pas:70~Summary=*fiRunner.TRunner2.Init (called by every constructor)*'),
    TDLHb.Mk('virtual in ancestor MAY', 'fields-virtual-in-ctor', 'fvShapes.TDerived.FItems', 'MAY-BE-UNSET', 1, [
      'fvShapes.pas#USE-VIRT=MAY-BE-UNSET|virtual-call-in-ancestor-ctor|fvShapes.TBase.Create > fvShapes.TDerived.Setup',
      'fvShapes.pas#USE-PLAIN=SET||']),
    TDLHb.Mk('virtual not called SET', 'fields-virtual-in-ctor', 'fvShapes.TDerived2.FItems', 'SET', 0, ['fvShapes.pas#USE-VIRT2=SET||']),
    TDLHb.Mk('subclass chains SET', 'fields-subclass', 'fsTree.TParent.FName', 'SET', 0, ['fsTree.pas#USE-GOOD=SET||']),
    TDLHb.Mk('subclass skips MAY', 'fields-subclass', 'fsTree.TParent2.FName', 'MAY-BE-UNSET', 1, [
      'fsTree.pas#USE-SKIP=MAY-BE-UNSET|subclass-ctor-skips,receiver-unproven|fsTree.TSkip.CreateSkip > fsTree.TParent2.Show']),
    TDLHb.Mk('no ctor MAY', 'fields-noctor', 'fnPlain.TPlain.FValue', 'MAY-BE-UNSET', 1, [
      'fnPlain.pas#USE-NOCTOR=MAY-BE-UNSET|no-declared-ctor,receiver-unproven|fnPlain.TPlain > fnPlain.TPlain.Show']),
    TDLHb.Mk('no writer NEVER-SET', 'fields-noctor', 'fnPlain.TPlain.FNever', 'NEVER-SET', 1, ['fnPlain.pas#USE-NEVER=NEVER-SET||']),
    TDLHb.Mk('declared ctor SET', 'fields-noctor', 'fnPlain.TPlain2.FValue', 'SET', 0, ['fnPlain.pas#USE-CTOR=SET||']),
    TDLHb.Mk('Self escapes MAY', 'fields-escape', 'feEsc.TEsc.FData', 'MAY-BE-UNSET', 1, [
      'feEsc.pas#USE-ESC=MAY-BE-UNSET|self-escapes-in-ctor|feEsc.TEsc.Create > feEsc.TEsc.Show']),
    TDLHb.Mk('Self after write SET', 'fields-escape', 'feEsc.TEsc2.FData', 'SET', 0, ['feEsc.pas#USE-ESC2=SET||']),
    TDLHb.Mk('overload ctor MAY', 'fields-escape', 'feEsc.TOver.FN', 'MAY-BE-UNSET', 1, [
      'feEsc.pas#USE-OVER=MAY-BE-UNSET|ctor-misses-field,receiver-unproven|feEsc.TOver.Create > feEsc.TOver.Show']),
    TDLHb.Mk('no overload SET', 'fields-escape', 'feEsc.TOver2.FN', 'SET', 0, ['feEsc.pas#USE-OVER2=SET||'])];
end;

procedure TDLT2a3CheckInitFieldsTest.SetupFixture;
var
  Opts: TDLHbOpts;
begin
  FWork:= TDLWorkDir.New('t2a3-hbfields');
  Opts:= Default(TDLHbOpts);
  Opts.Instance:= True;
  Opts.StrictMarker:= True;
  FSuite:= TDLHbSuite.Create(FWork, FieldCases, Opts);
  SetLength(FDrv1, Length(FSuite.Cases));
  SetLength(FDrv2, Length(FSuite.Cases));
  SetLength(FDrvCode, Length(FSuite.Cases));
  for var I: Integer:= 0 to High(FSuite.Cases) do
  begin
    var Code: Integer;
    FDrv1[I]:= TDLHbInProc.Answer(FSuite.DbOf(FSuite.Cases[I].Fix), FSuite.Cases[I].Target, FSuite.Cases[I].Max, FDrvCode[I]);
    FDrv2[I]:= TDLHbInProc.Answer(FSuite.DbOf(FSuite.Cases[I].Fix), FSuite.Cases[I].Target, FSuite.Cases[I].Max, Code);
  end;
end;

procedure TDLT2a3CheckInitFieldsTest.TearDownFixture;
begin
  FSuite.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2a3CheckInitFieldsTest.FixtureIndexed(const pFix: string);
begin
  var Staged: Boolean:= False;
  for var F: string in FSuite.Fixtures do
    Staged:= Staged or (F = pFix);
  Assert.IsTrue(Staged, 'fixture staged: ' + pFix);
  Assert.IsFalse(FSuite.IndexBad.Contains(pFix + '(exit'), 'index ' + pFix + ' (exit 0): ' + FSuite.IndexBad);
end;

procedure TDLT2a3CheckInitFieldsTest.CaseExact(pIndex: Integer);
begin
  Assert.AreEqual('', FSuite.Exact(pIndex), FSuite.Cases[pIndex].Name + ': ' + FSuite.Cases[pIndex].Target + ' exact');
end;

procedure TDLT2a3CheckInitFieldsTest.CaseExit(pIndex: Integer);
begin
  Assert.AreEqual(FSuite.Cases[pIndex].WantExit, FSuite.Codes[pIndex], FSuite.Cases[pIndex].Name + ': exit');
end;

procedure TDLT2a3CheckInitFieldsTest.CaseSecondRun(pIndex: Integer);
begin
  if not InRange(pIndex, 0, High(FDrv2)) then
    raise ERangeError.Create('case index');
  Assert.AreEqual(FDrv1[pIndex], FDrv2[pIndex], FSuite.Cases[pIndex].Name + ': byte-identical JSON on a second run');
end;

procedure TDLT2a3CheckInitFieldsTest.CaseCliJsonEqualsDriver(pIndex: Integer);
begin
  if not InRange(pIndex, 0, High(FDrv1)) then
    raise ERangeError.Create('case index');
  Assert.AreEqual(FDrv1[pIndex], TRegEx.Replace(FSuite.Texts[pIndex], '"ms":\d+', '"ms":0'),
    FSuite.Cases[pIndex].Name + ': CLI check-init --json equals the driver');
end;

procedure TDLT2a3CheckInitFieldsTest.CaseCliExitEqualsDriver(pIndex: Integer);
begin
  if not InRange(pIndex, 0, High(FDrvCode)) then
    raise ERangeError.Create('case index');
  Assert.AreEqual(FDrvCode[pIndex], FSuite.Codes[pIndex], FSuite.Cases[pIndex].Name + ': CLI exit equals the driver');
end;

procedure TDLT2a3CheckInitFieldsTest.ControlComparatorReportsFlip;
begin
  var Flip: TDLHbCase:= FSuite.Cases[0];
  Flip.Verdict:= (if Flip.Verdict = 'SET' then 'MAY-BE-UNSET' else 'SET');
  Assert.IsTrue(Length(FSuite.CompareWith(Flip, 0)) >= 1, 'a flipped verdict was not reported');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2a3CheckInitFieldsTest);

end.