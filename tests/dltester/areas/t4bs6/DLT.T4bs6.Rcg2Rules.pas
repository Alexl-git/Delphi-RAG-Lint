unit DLT.T4bs6.Rcg2Rules;

/// <summary>Twin of run_v167_RCG2_rules.ps1 (DTEST4B slice 6, 1.68): RC-G2 (PLAN-RULES-167 P2.2): five rules, all OFF by default (directive-not-restored, report-memory-leaks-in-release, case-without-else, manual-rounding, kdf-low-iterations) -- FIRE lines, near-miss lines, OFF plain lint, overlap, the near rules firing on their own directive lines, the catalog rows.</summary>
/// <remarks>Same 77 checks as the runner (one test per Check line); the case table and the per-rule logic live in DLT.T4bs6.Rcg. Every engine call is a SPAWNED engine (DLT.T3s1.Common). Category t4bs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_RCG2_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs6')]
  TDLT4bs6Rcg2RulesTest = class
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
    procedure T1Rcg2RulesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T4bs6.Rcg;

procedure TDLT4bs6Rcg2RulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs6rcg2');
  try
    var Cases: TArray<TRcgCase>:= [
      TT6Rcg.Mk('directive-not-restored', 'tests\fixtures\v167\rcg2\Directives.pas', '', 'other', 'hint', 3, False, ['checks-disabled-directive', 'warnings-off-not-restored'], '', ''),
      TT6Rcg.Mk('report-memory-leaks-in-release', 'tests\fixtures\v167\rcg2\Leaks.dpr', '', 'other', 'hint', 3, False, ['debug-display-placeholder'], '', ''),
      TT6Rcg.Mk('case-without-else', 'tests\fixtures\v167\rcg2\CaseElse.pas', '', 'structure', 'hint', 4, False,
        ['exhaustive-enum-case', 'case-with-too-few-branches', 'case-magic-numbers', 'case-same-branches'], '', ''),
      TT6Rcg.Mk('manual-rounding', 'tests\lint\manual-rounding.pas', '', 'bug-patterns', 'info', 2, False, [], '', ''),
      TT6Rcg.Mk('kdf-low-iterations', 'tests\lint\kdf-low-iterations.pas', '', 'security', 'warning', 3, False, ['weak-hash-for-secret'], '', '')];
    TT6Rcg.Cases(FRec, Fx, Cases, True, True);
    // the near rules DO fire on their own lines of Directives.pas
    var Dir: string:= TDLPaths.Repo('tests\fixtures\v167\rcg2\Directives.pas');
    var OwnCfg: string:= TT6Rcg.Cfg(Fx, 'own.json', '{ "enabled": ["directive-not-restored", "checks-disabled-directive", "warnings-off-not-restored"] }');
    var Own: TArray<string>:= TT6Rcg.Findings(Fx, Dir, OwnCfg);
    var Ln: Integer:= 0;
    var RLine: Integer:= 0;
    var WLine: Integer:= 0;
    for var L: string in TFile.ReadAllLines(Dir) do
    begin
      Inc(Ln);
      if L.StartsWith('{$R-}') then
        RLine:= Ln
      else if L.StartsWith('{$WARNINGS OFF}') then
        WLine:= Ln;
    end;
    FRec.Add('checks-disabled-directive fires on the {$R-} line L' + IntToStr(RLine), TT6Rcg.Has(TT6Rcg.LinesOf(Own, 'checks-disabled-directive'), RLine));
    FRec.Add('warnings-off-not-restored fires on the {$WARNINGS OFF} line L' + IntToStr(WLine), TT6Rcg.Has(TT6Rcg.LinesOf(Own, 'warnings-off-not-restored'), WLine));
    FRec.Add('directive-not-restored silent on both of those lines', not (TT6Rcg.Has(TT6Rcg.LinesOf(Own, 'directive-not-restored'), RLine) or TT6Rcg.Has(TT6Rcg.LinesOf(Own, 'directive-not-restored'), WLine)));
    TT6Rcg.Catalog(FRec, Fx, Cases, True);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs6Rcg2RulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs6Rcg2RulesTest.T1Rcg2RulesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

// positive-control: directive-not-restored
// positive-control: report-memory-leaks-in-release
// positive-control: case-without-else

initialization
  TC4Registry.Add('T1Rcg2RulesCheck', [
    'fires Directives L20',
    'fires Directives L25',
    'fires Directives L39',
    'directive-not-restored silent elsewhere in Directives (3 FIRE line(s))',
    'near-miss Directives L5 silent',
    'near-miss Directives L30 silent',
    'near-miss Directives L36 silent',
    'near-miss Directives L37 silent',
    'near-miss Directives L44 silent',
    'directive-not-restored has firing controls (3 >= 3)',
    'directive-not-restored OFF by default: a plain lint reports 0',
    'overlap directive-not-restored L20: near rules silent (others: none)',
    'overlap directive-not-restored L25: near rules silent (others: none)',
    'overlap directive-not-restored L39: near rules silent (others: none)',
    'fires Leaks L9',
    'fires Leaks L11',
    'fires Leaks L22',
    'report-memory-leaks-in-release silent elsewhere in Leaks (3 FIRE line(s))',
    'near-miss Leaks L14 silent',
    'near-miss Leaks L17 silent',
    'near-miss Leaks L19 silent',
    'near-miss Leaks L20 silent',
    'near-miss Leaks L24 silent',
    'near-miss Leaks L28 silent',
    'report-memory-leaks-in-release has firing controls (3 >= 3)',
    'report-memory-leaks-in-release OFF by default: a plain lint reports 0',
    'overlap report-memory-leaks-in-release L9: near rules silent (others: none)',
    'overlap report-memory-leaks-in-release L11: near rules silent (others: none)',
    'overlap report-memory-leaks-in-release L22: near rules silent (others: none)',
    'fires CaseElse L25',
    'fires CaseElse L35',
    'fires CaseElse L43',
    'fires CaseElse L73',
    'case-without-else silent elsewhere in CaseElse (4 FIRE line(s))',
    'near-miss CaseElse L51 silent',
    'near-miss CaseElse L63 silent',
    'near-miss CaseElse L71 silent',
    'case-without-else has firing controls (4 >= 4)',
    'case-without-else OFF by default: a plain lint reports 0',
    'overlap case-without-else L25: near rules silent (others: none)',
    'overlap case-without-else L35: near rules silent (others: none)',
    'overlap case-without-else L43: near rules silent (others: none)',
    'overlap case-without-else L73: near rules silent (others: none)',
    'fires manual-rounding L20',
    'fires manual-rounding L25',
    'manual-rounding silent elsewhere in manual-rounding (2 FIRE line(s))',
    'near-miss manual-rounding L30 silent',
    'near-miss manual-rounding L35 silent',
    'near-miss manual-rounding L40 silent',
    'near-miss manual-rounding L45 silent',
    'near-miss manual-rounding L50 silent',
    'manual-rounding has firing controls (2 >= 2)',
    'manual-rounding OFF by default: a plain lint reports 0',
    'overlap manual-rounding L20: near rules silent (others: none)',
    'overlap manual-rounding L25: near rules silent (others: none)',
    'fires kdf-low-iterations L33',
    'fires kdf-low-iterations L34',
    'fires kdf-low-iterations L38',
    'kdf-low-iterations silent elsewhere in kdf-low-iterations (3 FIRE line(s))',
    'near-miss kdf-low-iterations L35 silent',
    'near-miss kdf-low-iterations L36 silent',
    'near-miss kdf-low-iterations L37 silent',
    'near-miss kdf-low-iterations L39 silent',
    'near-miss kdf-low-iterations L40 silent',
    'kdf-low-iterations has firing controls (3 >= 3)',
    'kdf-low-iterations OFF by default: a plain lint reports 0',
    'overlap kdf-low-iterations L33: near rules silent (others: none)',
    'overlap kdf-low-iterations L34: near rules silent (others: large-magic-number)',
    'overlap kdf-low-iterations L38: near rules silent (others: large-magic-number)',
    'checks-disabled-directive fires on the {$R-} line L36',
    'warnings-off-not-restored fires on the {$WARNINGS OFF} line L37',
    'directive-not-restored silent on both of those lines',
    'rules lists directive-not-restored (other, hint, enabled=False)',
    'rules lists report-memory-leaks-in-release (other, hint, enabled=False)',
    'rules lists case-without-else (structure, hint, enabled=False)',
    'rules lists manual-rounding (bug-patterns, info, enabled=False)',
    'rules lists kdf-low-iterations (security, warning, enabled=False)']);
  TDUnitX.RegisterTestFixture(TDLT4bs6Rcg2RulesTest);

end.