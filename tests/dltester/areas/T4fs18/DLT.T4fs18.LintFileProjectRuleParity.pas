unit DLT.T4fs18.LintFileProjectRuleParity;

/// <summary>Twin of run_lint_file_project_rule_parity.ps1: `lint &lt;file&gt; --db` reports the same project-aware rule ids as `lint-all` for that file (forward: nothing lint-all reports is missing; reverse: nothing more, so the off-by-default list stays shared), except the structurally-impossible set; unused-unit-in-uses is reported per file (D1) and by lint-all (D1b control); doc-drift is opt-in via --project-rules (D3) and absent without it (D3b control).</summary>
/// <remarks>Twin of run_lint_file_project_rule_parity.ps1. 7 checks, 1:1 with the runner (SANITY, D1, D1b, D2a, D2b, D3, D3b). Same two-unit fixture (uT4Lib: public routine nothing calls plus a doc naming a parameter that does not exist; uT4Main: imports uT4Lib and never uses it), same text parsing (rule id = the word after the closing bracket of a finding line, matched case-insensitively like -match), the repo's rules\ via --rules-dir, a neutral cwd. Spawned private engine on a scratch DB. Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_file_project_rule_parity.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18LintFileProjectRuleParityTest = class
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
    procedure T1S18LintFileParityCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

const
  Lib = 'unit uT4Lib;'#10#10'interface'#10#10'/// <summary>Adds two numbers.</summary>'#10 +
    '/// <param name="pA">first</param>'#10 +
    '/// <param name="pGhost">this parameter does not exist -- deliberate doc drift</param>'#10 +
    'function AddThem(const pA, pB: Integer): Integer;'#10#10'procedure PublicNeverCalled;'#10#10'implementation'#10#10 +
    'function AddThem(const pA, pB: Integer): Integer;'#10'begin'#10'  Result:= pA + pB;'#10'end;'#10#10 +
    'procedure PublicNeverCalled;'#10'begin'#10'end;'#10#10'end.'#10;
  Main = 'unit uT4Main;'#10#10'interface'#10#10'uses'#10'  uT4Lib;'#10#10'procedure DoNothingWithLib;'#10#10'implementation'#10#10 +
    'procedure DoNothingWithLib;'#10'begin'#10'end;'#10#10'end.'#10;
  Structural: array[0..6] of string = ('doc-drift', 'missing-doc', 'review-marker-unused', 'review-marker-stale',
    'duplicate-code', 'interface-reference-cycle', 'unit-not-in-dpr');
  FindingRx = '\]\s+([a-z0-9-]+):';

/// <summary>The sorted distinct rule ids of the finding lines of pText (only the lines naming pLeaf when it is not empty), without the structural set.</summary>
function RuleIds(const pText, pLeaf: string): TArray<string>;
begin
  var Ids: TList<string>:= TList<string>.Create;
  try
    for var Line: string in pText.Split([#10]) do
    begin
      var L: string:= Line.TrimRight([#13]);
      if (pLeaf <> '') and not TRegEx.IsMatch(L, TRegEx.Escape(pLeaf), [roIgnoreCase]) then Continue;
      var M: TMatch:= TRegEx.Match(L, FindingRx, [roIgnoreCase]);
      if not M.Success then Continue;
      var Id: string:= M.Groups[1].Value;
      var Skip: Boolean:= False;
      for var S: string in Structural do
        if SameText(S, Id) then Skip:= True;
      var Known: Boolean:= False;
      for var K: string in Ids do
        if SameText(K, Id) then Known:= True;
      if not Skip and not Known then Ids.Add(Id);
    end;
    Ids.Sort;
    Result:= Ids.ToArray;
  finally
    Ids.Free;
  end;
end;

/// <summary>Ids of pA that are not in pB (case-insensitive).</summary>
function Minus(const pA, pB: TArray<string>): string;
begin
  Result:= '';
  for var A: string in pA do
  begin
    var Found: Boolean:= False;
    for var B: string in pB do
      if SameText(A, B) then Found:= True;
    if not Found then Result:= Result + (if Result = '' then '' else ', ') + A;
  end;
end;

/// <summary>The number of doc-drift finding lines of a lint text.</summary>
function DocDriftFindings(const pText: string): Integer;
begin
  Result:= 0;
  for var Line: string in pText.Split([#10]) do
    if TRegEx.IsMatch(Line.TrimRight([#13]), '\]\s+doc-drift:', [roIgnoreCase]) then
      Inc(Result);
end;

procedure TDLT4fs18LintFileProjectRuleParityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-lintparity');
  try
    Fx.Put('proj\uT4Lib.pas', Lib);
    Fx.Put('proj\uT4Main.pas', Main);
    TDirectory.CreateDirectory(Fx.P('cwd'));
    Fx.Cwd:= Fx.P('cwd');
    var Db: string:= Fx.P('t4.sqlite');
    var Rules: string:= TDLPaths.Repo('rules');
    var MainPas: string:= Fx.P('proj\uT4Main.pas');
    var LibPas: string:= Fx.P('proj\uT4Lib.pas');

    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('proj'), '--db', Db]);
    FRec.Add('SANITY: fixture indexed with no errors', (Idx.ExitCode = 0) and not TRegEx.IsMatch(Idx.Both, '\b[1-9]\d* errors\b', [roIgnoreCase]), Idx.Both);

    var AllOut: string:= Fx.P('all.txt');
    TT3.Go(Fx, ['lint-all', '--db', Db, '--rules-dir', Rules, '--output', AllOut]);
    var AllTxt: string:= if TFile.Exists(AllOut) then TFile.ReadAllText(AllOut) else '';

    var PerFile: string:= TT3.Go(Fx, ['lint', MainPas, '--db', Db, '--rules-dir', Rules]).Both;

    FRec.Add('D1  the 25% rule -- unused-unit-in-uses is now reported PER FILE', TRegEx.IsMatch(PerFile, 'unused-unit-in-uses', [roIgnoreCase]),
      'uT4Main imports uT4Lib and never uses it; lint-all reports this and the per-file verb must too');
    FRec.Add('D1b CONTROL: lint-all reports it too (the fixture really does trigger it)', TRegEx.IsMatch(AllTxt, 'unused-unit-in-uses', [roIgnoreCase]),
      'if lint-all does not report it either, the fixture is wrong and D1 proves nothing');

    var AllIds: TArray<string>:= RuleIds(AllTxt, 'uT4Main.pas');
    var FileIds: TArray<string>:= RuleIds(PerFile, '');
    var Missing: string:= Minus(AllIds, FileIds);
    var Extra: string:= Minus(FileIds, AllIds);
    FRec.Add('D2a FORWARD: every lint-all rule id for this file is reported per-file', Missing = '', 'missing from the per-file run: ' + Missing);
    FRec.Add('D2b REVERSE: the per-file run reports NOTHING lint-all does not', Extra = '',
      'extra in the per-file run: ' + Extra + ' -- the off-by-default list must be SHARED, not kept per verb');

    var WithDoc: string:= TT3.Go(Fx, ['lint', LibPas, '--db', Db, '--rules-dir', Rules, '--project-rules']).Both;
    var NoDoc: string:= TT3.Go(Fx, ['lint', LibPas, '--db', Db, '--rules-dir', Rules]).Both;
    FRec.Add('D3  --project-rules turns doc-drift ON for the file', DocDriftFindings(WithDoc) >= 1,
      'the doc names a parameter pGhost that does not exist; with the opt-in this must be reported');
    FRec.Add('D3b CONTROL: without --project-rules the SAME file does not report it', DocDriftFindings(NoDoc) = 0,
      'if it reports either way the flag is doing nothing and D3 is vacuous');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs18LintFileProjectRuleParityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18LintFileProjectRuleParityTest.T1S18LintFileParityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18LintFileParityCheck', ['SANITY: fixture indexed with no errors', 'D1  the 25% rule -- unused-unit-in-uses is now reported PER FILE',
    'D1b CONTROL: lint-all reports it too (the fixture really does trigger it)', 'D2a FORWARD: every lint-all rule id for this file is reported per-file',
    'D2b REVERSE: the per-file run reports NOTHING lint-all does not', 'D3  --project-rules turns doc-drift ON for the file',
    'D3b CONTROL: without --project-rules the SAME file does not report it']);
  TDUnitX.RegisterTestFixture(TDLT4fs18LintFileProjectRuleParityTest);
end.
