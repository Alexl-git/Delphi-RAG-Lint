unit DLT.T4gs1.ReconcileOnlySelection;

/// <summary>Twin of run_reconcile_only_selection.ps1: reconcile-project --only narrows the MISSING list and the apply to the selected units (text and --json), leaves STALE unfiltered, writes .dpr and .dproj in step, reports an unmatched name (stderr text and the json `unmatched` key) and matches names case-insensitively.</summary>
/// <remarks>Same 18 checks as the runner (one test per Check line; positive control 4 beside 3b). The fixture is tests\fixtures\reconcile copied into one scratch folder per phase (the runner's FreshCopy). The engine is SPAWNED (DLT.T3s1.Common). Category t4gs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reconcile_only_selection.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs1')]
  TDLT4gs1ReconcileOnlySelectionTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ReconcileOnlySelectionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4gs1.Common;

/// <summary>The runner's MissingBlock: the lines between "MISSING (" and the next "EXTRA (" / "STALE (" heading.</summary>
function MissingBlock(const pReport: string): string;
begin
  Result:= '';
  var InBlock: Boolean:= False;
  for var L: string in pReport.Replace(#13#10, #10).Split([#10]) do
  begin
    if TT4g.Rx(L, '^MISSING \(') then
    begin
      InBlock:= True;
      Continue;
    end;
    if TT4g.Rx(L, '^(EXTRA|STALE) \(') then
      InBlock:= False;
    if InBlock then
      Result:= Result + (if Result = '' then '' else #10) + L;
  end;
end;

/// <summary>Runs reconcile-project on the copy's App.dpr with extra arguments.</summary>
function RunRec(pFx: TC4Fx; const pSub: string; const pExtra: array of string): TDLProcResult;
begin
  var A: TArray<string>:= ['reconcile-project', pFx.P(pSub + '\App.dpr')];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= TT3.Go(pFx, A);
end;

/// <summary>Runs reconcile-project and returns stdout + stderr (the runner's 2>&1).</summary>
function Reconcile(pFx: TC4Fx; const pSub: string; const pExtra: array of string; out pExit: Integer): string;
begin
  var R: TDLProcResult:= RunRec(pFx, pSub, pExtra);
  pExit:= R.ExitCode;
  Result:= R.Both;
end;

/// <summary>Runs reconcile-project and parses stdout only (the runner's 2>$null); nil when unparsable; pExit is the exit code.</summary>
function ReconcileJson(pFx: TC4Fx; const pSub: string; const pExtra: array of string; out pExit: Integer): TJSONValue;
begin
  var R: TDLProcResult:= RunRec(pFx, pSub, pExtra);
  pExit:= R.ExitCode;
  Result:= TT4g.AsJson(R.StdOut);
end;
/// <summary>True when the json value's `unmatched` array holds the name.</summary>
function UnmatchedHas(pJ: TJSONValue; const pName: string): Boolean;
begin
  Result:= False;
  if pJ is TJSONObject then
  begin
    var V: TJSONValue:= TJSONObject(pJ).GetValue('unmatched');
    if V is TJSONArray then
      for var E: TJSONValue in TJSONArray(V) do
        if SameText(E.Value, pName) then
          Result:= True;
  end;
end;

procedure TDLT4gs1ReconcileOnlySelectionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4gs1reconly');
  try
    var Ex: Integer:= 0;
    Fx.CopyFixture('tests\fixtures\reconcile', 'w1');
    var All: string:= Reconcile(Fx, 'w1', [], Ex);
    FRec.Add('1 baseline: three units are MISSING', TT4g.Rx(All, 'MISSING \(3\)'), 'got: ' + All);
    var Plain: TJSONValue:= ReconcileJson(Fx, 'w1', ['--json'], Ex);
    try
      FRec.Add('1b --json WITHOUT --only still works (regression: AV on the common path)', (Ex = 0) and (Plain <> nil), 'exit=' + IntToStr(Ex));
    finally
      Plain.Free;
    end;
    var One: string:= Reconcile(Fx, 'w1', ['--only', 'uHelper'], Ex);
    FRec.Add('2a --only narrows MISSING to the selected unit', TT4g.Rx(One, 'MISSING \(1\)'), 'got: ' + One);
    FRec.Add('2b and it is the one that was asked for', TT4g.Rx(One, 'uHelper'), 'the single remaining entry must be uHelper');
    var OneMissing: string:= MissingBlock(One);
    FRec.Add('2c the deselected units are gone from the MISSING block',
      not TT4g.Rx(OneMissing, 'uFoo_OLD_20230828') and not TT4g.Rx(OneMissing, 'uData_20240101'), 'block was: ' + OneMissing);
    FRec.Add('2d and STALE is deliberately NOT filtered (advisory, not actionable)', TT4g.Rx(One, 'STALE[\s\S]*uFoo_OLD_20230828'));

    Fx.CopyFixture('tests\fixtures\reconcile', 'w3');
    Reconcile(Fx, 'w3', ['--only', 'uHelper', '--apply'], Ex);
    FRec.Add('3 apply with --only exits 0', Ex = 0, 'exit ' + IntToStr(Ex));
    var Dpr: string:= TFile.ReadAllText(Fx.P('w3\App.dpr'), TEncoding.ASCII);
    FRec.Add('3a the selected unit WAS added', TT4g.Rx(Dpr, 'uHelper\s+in\s+''uHelper\.pas'''), 'selection was not applied');
    FRec.Add('3b the deselected units were NOT added', not TT4g.Rx(Dpr, 'uFoo_OLD_20230828') and not TT4g.Rx(Dpr, 'uData_20240101'),
      'all-or-nothing behaviour survived -- --only did not restrict the write');
    var Dproj: string:= TFile.ReadAllText(Fx.P('w3\App.dproj'), TEncoding.ASCII);
    FRec.Add('3c the .dproj moved in step with the .dpr', TT4g.Rx(Dproj, 'DCCReference Include="uHelper\.pas"') and not TT4g.Rx(Dproj, 'uFoo_OLD_20230828'),
      'the two project files must never disagree about the member list');

    Fx.CopyFixture('tests\fixtures\reconcile', 'w4');
    Reconcile(Fx, 'w4', ['--apply'], Ex);
    var DprAll: string:= TFile.ReadAllText(Fx.P('w4\App.dpr'), TEncoding.ASCII);
    FRec.Add('4 positive control: no --only still adds all three',
      TT4g.Rx(DprAll, 'uHelper') and TT4g.Rx(DprAll, 'uFoo_OLD_20230828') and TT4g.Rx(DprAll, 'uData_20240101'), 'if this fails, 3b proves nothing');

    Fx.CopyFixture('tests\fixtures\reconcile', 'w5');
    var None: string:= Reconcile(Fx, 'w5', ['--only', 'NoSuchUnitHere', '--apply'], Ex);
    var DprNone: string:= TFile.ReadAllText(Fx.P('w5\App.dpr'), TEncoding.ASCII);
    FRec.Add('5a an unmatched --only writes nothing', not TT4g.Rx(DprNone, 'uHelper') and not TT4g.Rx(DprNone, 'uFoo_OLD_20230828'),
      'a typo in a unit name must not silently apply everything');
    FRec.Add('5b and it names what it could not match', TT4g.Rx(None, 'NoSuchUnitHere'), 'a typo must be reported');

    Fx.CopyFixture('tests\fixtures\reconcile', 'w6');
    Reconcile(Fx, 'w6', ['--only', 'uHelper,uData_20240101', '--apply'], Ex);
    var Dpr2: string:= TFile.ReadAllText(Fx.P('w6\App.dpr'), TEncoding.ASCII);
    FRec.Add('6 a comma-separated selection applies exactly those',
      TT4g.Rx(Dpr2, 'uHelper') and TT4g.Rx(Dpr2, 'uData_20240101') and not TT4g.Rx(Dpr2, 'uFoo_OLD_20230828'), 'two selected, one not');

    Fx.CopyFixture('tests\fixtures\reconcile', 'w7');
    Reconcile(Fx, 'w7', ['--only', 'UHELPER', '--apply'], Ex);
    var Dpr3: string:= TFile.ReadAllText(Fx.P('w7\App.dpr'), TEncoding.ASCII);
    FRec.Add('7 --only matches unit names case-insensitively', TT4g.Rx(Dpr3, 'uHelper\s+in\s+''uHelper\.pas'''), 'Pascal identifiers are case-insensitive');

    Fx.CopyFixture('tests\fixtures\reconcile', 'w8');
    var Parsed: TJSONValue:= ReconcileJson(Fx, 'w8', ['--only', 'NoSuchUnitHere', '--json'], Ex);
    try
      FRec.Add('8a --only with --json still emits parseable JSON', Parsed <> nil, 'commentary on stdout ahead of the document breaks every machine caller');
      FRec.Add('8b and the unmatched name is IN the document', UnmatchedHas(Parsed, 'NoSuchUnitHere'), 'a stdout-only caller must learn of a typo');
    finally
      Parsed.Free;
    end;
    Fx.CopyFixture('tests\fixtures\reconcile', 'w9');
    var ParsedOk: TJSONValue:= ReconcileJson(Fx, 'w9', ['--only', 'uHelper', '--json'], Ex);
    try
      FRec.Add('8c a matching selection reports no unmatched names', (ParsedOk <> nil) and (TT4g.CountOf(ParsedOk, 'unmatched') = 0),
        'unmatched count=' + IntToStr(TT4g.CountOf(ParsedOk, 'unmatched')));
    finally
      ParsedOk.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4gs1ReconcileOnlySelectionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs1ReconcileOnlySelectionTest.T1ReconcileOnlySelectionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ReconcileOnlySelectionCheck', ['1 baseline: three units are MISSING',
    '1b --json WITHOUT --only still works (regression: AV on the common path)',
    '2a --only narrows MISSING to the selected unit',
    '2b and it is the one that was asked for',
    '2c the deselected units are gone from the MISSING block',
    '2d and STALE is deliberately NOT filtered (advisory, not actionable)',
    '3 apply with --only exits 0',
    '3a the selected unit WAS added',
    '3b the deselected units were NOT added',
    '3c the .dproj moved in step with the .dpr',
    '4 positive control: no --only still adds all three',
    '5a an unmatched --only writes nothing',
    '5b and it names what it could not match',
    '6 a comma-separated selection applies exactly those',
    '7 --only matches unit names case-insensitively',
    '8a --only with --json still emits parseable JSON',
    '8b and the unmatched name is IN the document',
    '8c a matching selection reports no unmatched names']);
  TDUnitX.RegisterTestFixture(TDLT4gs1ReconcileOnlySelectionTest);

end.
