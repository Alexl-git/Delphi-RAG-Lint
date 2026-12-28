unit DLT.Fix.V167Rcf2;

/// <summary>Twin of tests\autotest\run_v167_RCF2.ps1 (lane v167 RC-F2): superfluous-semicolon, tab-character and
/// trailing-whitespace -- three text / token rules, each with a coded fixer routed through the compile gate.
/// tab-character is OFF by default, trailing-whitespace again since 2.11; superfluous-semicolon is ON by default since 1.67
/// (DEFAULTS167).</summary>
/// <remarks>Rules (tests\lint\&lt;rule&gt;.pas + .config.json): rules --json lists the id fixable and with the default_enabled
/// above; the fixture config gives the EXACT line:col findings; the same file with no config gives none for tab-character
/// (positive control: OFF) and exactly the same findings for the two ON rules; a tab width
/// of 4 is named in the tab-character message. Fixers (tests\fixtures\v167\autofix\&lt;rule&gt;, console project
/// RcfTwoDemo): before.pas fires; `lint --fix --apply` through the gate exits 0 with the build proof and leaves exactly
/// after.pas, no proof marker; a reindex finds nothing and a second fix changes no byte; decline.pas keeps its bytes
/// and runs no gate; a sibling copy's project makes the gate refuse (not-compiled). tab-character: tab width 4 with
/// --no-compile-gate writes after-w4.pas. The fixer cases pass as SKIPPED without rsvars.bat. Category fix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_v167_RCF2.ps1 twin: one rule case and one fixer case per rule id.</summary>
  [TestFixture]
  [Category('fix')]
  TDLFixV167Rcf2Test = class
  public
    /// <summary>R1-R3: catalog row, exact findings of the fixture, no config gives none for a rule that ships OFF and the same
    /// findings for a rule ON by default (DEFAULTS167).</summary>
    /// <param name="pRule">Rule id (fixture tests\lint\&lt;pRule&gt;.pas).</param>
    /// <param name="pExpect">The expected findings, 'line:col' joined with spaces, in line order.</param>
    [Test]
    [TestCase('superfluous-semicolon', 'superfluous-semicolon,21:3 22:7 23:10 25:3 26:9 33:5 36:5 38:10 42:5 43:9 45:13 52:3 54:21 57:19 68:3 69:7')]
    [TestCase('tab-character', 'tab-character,13:1 14:10 17:10 18:10')]
    [TestCase('trailing-whitespace', 'trailing-whitespace,13:10 14:13 19:10 20:1')]
    procedure RuleFindings(const pRule, pExpect: string);
    /// <summary>B-F: the gated fix of before.pas, idempotence, decline.pas, the not-compiled refusal.</summary>
    /// <param name="pRule">Rule id (folder under tests\fixtures\v167\autofix).</param>
    [Test]
    [TestCase('superfluous-semicolon', 'superfluous-semicolon')]
    [TestCase('tab-character', 'tab-character')]
    [TestCase('trailing-whitespace', 'trailing-whitespace')]
    procedure FixThroughTheGate(const pRule: string);
    /// <summary>R4 + W: thresholds "tab-character.tab-width" = 4 reaches the message and the fix.</summary>
    [Test]
    procedure TabWidthFour;
    /// <summary>R5: a sibling .dfm with TABs and trailing blanks draws no tab-character / trailing-whitespace finding, while the .pas line with a TAB reports both rules (the run is live).</summary>
    [Test]
    procedure SiblingDfmSilent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.StrUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Fix.Common;

const
  AUTOFIX = 'tests\fixtures\v167\autofix';
  LINT_DIR = 'tests\lint';
  RSVARS_BAT = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat';  // dl:ok hardcoded-absolute-path@c738 -- REVIEWED 2026-12-05 v167 RC-F2: the installed Delphi rsvars.bat, as in DLT.Fix.V167AutofixDcc and the twinned runner; the fixer cases pass as SKIPPED when it is absent
  UNIT_NAME = 'RcfTwoUnit.pas';
  PROOF = 'compile gate: proof: build 2 compiled every rewritten source file (1)';
  W4_CONFIG = '{ "enabled": ["tab-character"], "thresholds": { "tab-character.tab-width": 4 } }';
  COL_SPAN = 100000;  { line * COL_SPAN + col: a sort key; no fixture line is that long }

type
  { one scratch copy of the fixture project with one variant as its unit }
  TRcfCopy = record
    Dir, Proj, UnitPath, Db: string;
  end;

function NewCopy(const pWork, pRule, pVariant, pTag: string): TRcfCopy;
begin
  Result.Dir:= TPath.Combine(pWork, pTag);
  TDirectory.CreateDirectory(Result.Dir);
  TFile.Copy(TDLPaths.Repo(TPath.Combine(AUTOFIX, 'RcfTwoDemo.dpr')), TPath.Combine(Result.Dir, 'RcfTwoDemo.dpr'), True);
  TFile.Copy(TDLPaths.Repo(TPath.Combine(AUTOFIX, 'RcfTwoDemo.dproj')), TPath.Combine(Result.Dir, 'RcfTwoDemo.dproj'), True);
  Result.UnitPath:= TPath.Combine(Result.Dir, UNIT_NAME);
  TFile.Copy(TDLPaths.Repo(TPath.Combine(AUTOFIX, TPath.Combine(pRule, pVariant + '.pas'))), Result.UnitPath, True);
  Result.Proj:= TPath.Combine(Result.Dir, 'RcfTwoDemo.dproj');
  Result.Db:= TPath.Combine(Result.Dir, 'p.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', '--project', Result.Proj, '--db', Result.Db, '--library-db', 'none'], Result.Dir);
  Assert.AreEqual(0, R.ExitCode, pTag + ': index of the copy: ' + R.Both);
end;

{ ON by default since 1.67 (DEFAULTS167); trailing-whitespace is OFF again since 2.11 (OPTIONS311); tab-character stays OFF }
function OnByDefault(const pRule: string): Boolean;
begin
  Result:= pRule = 'superfluous-semicolon';
end;

{ the findings of pRule in a lint --json stdout, as 'line:col' in source order joined with spaces }
function Positions(const pStdOut, pRule: string): string;
begin
  Result:= '';
  var Keys: TArray<Int64>:= nil;
  var V: TJSONValue:= TFix.JsonFrom(pStdOut, '[');
  try
    if V is not TJSONArray then Exit;
    for var E: TJSONValue in TJSONArray(V) do
      if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('rule', '') = pRule) then
        Keys:= Keys + [Int64(TJSONObject(E).GetValue<Integer>('start_line', 0)) * COL_SPAN +
          TJSONObject(E).GetValue<Integer>('start_col', 0)];
  finally
    V.Free;
  end;
  TArray.Sort<Int64>(Keys);
  for var K: Int64 in Keys do
    Result:= Result + (if Result = '' then '' else ' ') + Format('%d:%d', [K div COL_SPAN, K mod COL_SPAN]);
end;

function CountOf(const pCopy: TRcfCopy; const pRule: string): Integer;
begin
  var S: string:= Positions(TDLEngine.Run(['lint', '--in', pCopy.UnitPath, '--db', pCopy.Db, '--enable', pRule, '--rule', pRule,
    '--json'], pCopy.Dir).StdOut, pRule);
  Result:= if S = '' then 0 else Length(S.Split([' ']));
end;

function Fix(const pCopy: TRcfCopy; const pRule, pProj: string; const pExtra: TArray<string> = nil): TDLRunResult;
begin
  Result:= TDLEngine.Run(TFix.Args(['lint', '--in', pCopy.UnitPath, '--db', pCopy.Db, '--enable', pRule, '--fix', '--fix-rule',
    pRule, '--apply', '--no-backup', '--rsvars', RSVARS_BAT, '--project', pProj], pExtra), pCopy.Dir);
end;

procedure TDLFixV167Rcf2Test.RuleFindings(const pRule, pExpect: string);
begin
  var Cat: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['rules', '--json']).StdOut, '{');
  try
    var Row: TJSONObject:= nil;
    var Rules: TJSONArray:= nil;
    if (Cat is TJSONObject) and TJSONObject(Cat).TryGetValue<TJSONArray>('rules', Rules) then
      for var E: TJSONValue in Rules do
        if (E is TJSONObject) and (TJSONObject(E).GetValue<string>('id', '') = pRule) then Row:= TJSONObject(E);
    Assert.IsNotNull(Row, pRule + ': R1 rules --json lists the id');
    Assert.AreEqual(OnByDefault(pRule), Row.GetValue<Boolean>('default_enabled', not OnByDefault(pRule)),
      pRule + ': R1 default_enabled (ON since 1.67 for superfluous-semicolon, OFF for tab-character and, since 2.11, trailing-whitespace)');
    Assert.IsTrue(Row.GetValue<Boolean>('fixable', False), pRule + ': R1 fixable');
  finally
    Cat.Free;
  end;
  var Src: string:= TDLPaths.Repo(TPath.Combine(LINT_DIR, pRule + '.pas'));
  var Cfg: string:= TDLPaths.Repo(TPath.Combine(LINT_DIR, pRule + '.config.json'));
  var Work: string:= TDLWorkDir.New('v167rcf2r');
  try
    Assert.AreEqual(pExpect, Positions(TDLEngine.Run(['lint', Src, '--config', Cfg, '--json'], Work).StdOut, pRule),
      pRule + ': R2 exact findings of the fixture');
    if OnByDefault(pRule) then
      Assert.AreEqual(pExpect, Positions(TDLEngine.Run(['lint', Src, '--json'], Work).StdOut, pRule),
        pRule + ': R3 no config (ON by default since 1.67): the same exact findings')
    else
      Assert.AreEqual('', Positions(TDLEngine.Run(['lint', Src, '--json'], Work).StdOut, pRule),
        pRule + ': R3 positive control: rule OFF -> no finding');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLFixV167Rcf2Test.FixThroughTheGate(const pRule: string);
begin
  if not TFile.Exists(RSVARS_BAT) then
  begin
    Assert.Pass('SKIP: no rsvars.bat');
    Exit;
  end;
  var After: string:= TDLPaths.Repo(TPath.Combine(AUTOFIX, TPath.Combine(pRule, 'after.pas')));
  var Work: string:= TDLWorkDir.New('v167rcf2f');
  try
    var C: TRcfCopy:= NewCopy(Work, pRule, 'before', 'c');
    Assert.IsTrue(CountOf(C, pRule) >= 1, pRule + ': B fires on before.pas');
    var R: TDLRunResult:= Fix(C, pRule, C.Proj);
    Assert.AreEqual(0, R.ExitCode, pRule + ': C exit 0: ' + R.Both);
    Assert.Contains(R.Both, PROOF, pRule + ': C proof line');
    Assert.IsTrue(TFix.SameFile(C.UnitPath, After), pRule + ': C byte-identical to after.pas: ' + TFix.FirstDiff(C.UnitPath, After));
    Assert.DoesNotContain(TFix.Text(C.UnitPath), 'dlgp-', pRule + ': C no proof line left');
    TDLEngine.Run(['index', '--project', C.Proj, '--db', C.Db, '--library-db', 'none'], C.Dir);
    Assert.AreEqual(0, CountOf(C, pRule), pRule + ': D rule silent on the fixed unit');
    R:= Fix(C, pRule, C.Proj);
    Assert.IsTrue((R.ExitCode = 0) and TFix.SameFile(C.UnitPath, After), pRule + ': D second fix changes no byte: ' + R.Both);
    var D: TRcfCopy:= NewCopy(Work, pRule, 'decline', 'd');
    var Declined: string:= TPath.Combine(Work, 'decline.orig');
    TFile.Copy(D.UnitPath, Declined, True);
    var N: Integer:= CountOf(D, pRule);
    if pRule = 'tab-character' then Assert.IsTrue(N >= 1, pRule + ': E decline.pas fires (the FIXER declines it)')
    else Assert.AreEqual(0, N, pRule + ': E decline.pas: the rule''s own exclusion keeps it silent');
    R:= Fix(D, pRule, D.Proj);
    Assert.IsTrue(TFix.SameFile(D.UnitPath, Declined), pRule + ': E decline.pas keeps its bytes');
    Assert.DoesNotContain(R.Both, 'compile gate: build 1', pRule + ': E no gate run');
    var A: TRcfCopy:= NewCopy(Work, pRule, 'before', 'a');
    var B: TRcfCopy:= NewCopy(Work, pRule, 'before', 'b');
    var Orig: string:= TPath.Combine(Work, 'a.orig');
    TFile.Copy(A.UnitPath, Orig, True);
    R:= Fix(A, pRule, B.Proj);
    Assert.AreEqual(1, R.ExitCode, pRule + ': F the gate refuses: exit 1: ' + R.Both);
    Assert.Contains(R.Both, 'REFUSED (not-compiled)', pRule + ': F REFUSED (not-compiled)');
    Assert.IsTrue(TFix.SameFile(A.UnitPath, Orig), pRule + ': F unit byte-identical after the refusal');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLFixV167Rcf2Test.TabWidthFour;
begin
  var Work: string:= TDLWorkDir.New('v167rcf2w');
  try
    var Cfg: string:= TPath.Combine(Work, 'w4.config.json');
    TDLWorkDir.WriteAsciiCrlf(Cfg, W4_CONFIG);
    var Txt: string:= TDLEngine.Run(['lint', TDLPaths.Repo(TPath.Combine(LINT_DIR, 'tab-character.pas')), '--config', Cfg,
      '--json'], Work).StdOut;
    Assert.AreEqual('13:1 14:10 17:10 18:10', Positions(Txt, 'tab-character'), 'R4 the four findings with tab width 4');
    Assert.Contains(Txt, 'tab width 4', 'R4 tab width 4 named in the message');
    if not TFile.Exists(RSVARS_BAT) then Exit;
    var W: TRcfCopy:= NewCopy(Work, 'tab-character', 'before', 'w');
    var R: TDLRunResult:= Fix(W, 'tab-character', W.Proj, ['--config', Cfg, '--no-compile-gate']);
    var Want: string:= TDLPaths.Repo(TPath.Combine(AUTOFIX, 'tab-character\after-w4.pas'));
    Assert.IsTrue(TFix.SameFile(W.UnitPath, Want), 'W the fix writes after-w4.pas: ' + TFix.FirstDiff(W.UnitPath, Want) + ' ' + R.Both);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLFixV167Rcf2Test.SiblingDfmSilent;
begin
  var Work: string:= TDLWorkDir.New('v167rcf2d');
  try
    var Pas: string:= TPath.Combine(Work, 'FrmRcf.pas');
    TDLWorkDir.WriteAsciiCrlf(Pas, 'unit FrmRcf;'#10#10'interface'#10#10'implementation'#10#10'{$R *.dfm}'#10#9#10'end.'#10);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Work, 'FrmRcf.dfm'), 'object Form1: TForm1'#10#9'Left = 0  '#10'  Top = 0'#9#10'end'#10);
    var Cfg: string:= TPath.Combine(Work, 'tt.config.json');
    TDLWorkDir.WriteAsciiCrlf(Cfg, '{ "enabled": ["tab-character", "trailing-whitespace"] }');
    var OnPas: Integer:= 0;
    var OnDfm: Integer:= 0;
    var V: TJSONValue:= TFix.JsonFrom(TDLEngine.Run(['lint', Pas, '--config', Cfg, '--json'], Work).StdOut, '[');
    try
      if V is TJSONArray then
        for var E: TJSONValue in TJSONArray(V) do
          if (E is TJSONObject) and MatchText(TJSONObject(E).GetValue<string>('rule', ''), ['tab-character', 'trailing-whitespace']) then
          begin
            var Path: string:= TJSONObject(E).GetValue<string>('file_path', '');
            if Path.EndsWith('.pas', True) then Inc(OnPas)
            else if Path.EndsWith('.dfm', True) then Inc(OnDfm);
          end;
    finally
      V.Free;
    end;
    Assert.AreEqual(2, OnPas, 'R5 the .pas line with a TAB reports both rules (the run is live)');
    Assert.AreEqual(0, OnDfm, 'R5 no tab-character / trailing-whitespace finding on the sibling .dfm');
  finally
    TDLWorkDir.Drop(Work);
  end;
end;
initialization
  TDUnitX.RegisterTestFixture(TDLFixV167Rcf2Test);

end.
