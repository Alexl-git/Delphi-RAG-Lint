unit DLT.T170g.LintallRuleEnables;

/// <summary>Twin of run_lintall_rule_enables.ps1 (D4): `lint-all --rule &lt;id&gt;` means what `lint &lt;file&gt; --rule &lt;id&gt;` means. For lint-all, --rule
/// opts an OFF-by-default rule (magic-literal) in and narrows the report to that rule; each assertion has its control (the bare run still omits the OFF
/// rule and still reports the others).</summary>
/// <remarks>All 8 checks of the runner (C1-C3, D4a-D4e), one test case each. Only a scratch folder is written; the index is a scratch DB. Category t170g.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lintall_rule_enables.ps1 twin.</summary>
  [TestFixture]
  [Category('t170g')]
  TDLT170gLintallRuleEnablesTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RuleEnablesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T170g.LintAll;

const
  CTimeoutMs = 600000;
  CMagic = 'magic-literal';
  CFloatEq = 'float-equality-comparison';

function LintAll(const pExe, pDb, pWork, pTag: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['lint-all', '--db', pDb, '--output', TPath.Combine(pWork, 'report-' + pTag + '.txt'), '--quiet'];
  for var E: string in pExtra do
    Args:= Args + [E];
  Result:= TDLProcess.Run(pExe, Args, pWork, CTimeoutMs).Both;
end;

/// <summary>The line:col part of every finding line, trimmed and sorted, joined with a bar (the runner's singleLines / allLines).</summary>
function Positions(const pText: string): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var F: string in TLA170.FindingLines(pText) do
      L.Add(TRegEx.Replace(F, '^.*?:(\d+:\d+)', '$1').Trim);
    L.Sort;
    Result:= string.Join('|', L.ToArray);
  finally
    L.Free;
  end;
end;

procedure TDLT170gLintallRuleEnablesTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1RuleEnablesCheck');
  var Work: string:= TDLWorkDir.New('larule');
  try
    var Exe: string:= TT3.HermeticExe;
    TDirectory.CreateDirectory(TPath.Combine(Work, 'src'));
    var Pas: string:= TPath.Combine(Work, 'src\uLaRule.pas');
    TDLWorkDir.WriteAsciiCrlf(Pas, 'unit uLaRule;'#10'interface'#10'function IsHalf(const AValue: Double): Boolean;'#10'procedure ReadsUnset;'#10 +
      'implementation'#10'function IsHalf(const AValue: Double): Boolean;'#10'begin'#10'  Result:= AValue = 1.5;'#10'end;'#10'procedure ReadsUnset;'#10 +
      'var'#10'  X, Y: Integer;'#10'begin'#10'  Y:= X + 1;'#10'  Writeln(Y);'#10'end;'#10'end.'#10);
    var Db: string:= TLA170.IndexSection(Exe, Work, 'SecLaRule', 'larule.sqlite');
    if Db = '' then
      Db:= TPath.Combine(Work, 'out\larule.sqlite');
    var Bare: string:= LintAll(Exe, Db, Work, 'bare', []);
    var OffOne: string:= LintAll(Exe, Db, Work, 'off', ['--rule', CMagic]);
    var OnOne: string:= LintAll(Exe, Db, Work, 'on', ['--rule', CFloatEq]);
    var Single: string:= TDLProcess.Run(Exe, ['lint', Pas, '--db', Db, '--library-db', 'none', '--rule', CMagic, '--quiet'], Work, CTimeoutMs).Both;

    FRec.Add('C1 bare lint-all reports findings (the run is alive)', Length(TLA170.FindingLines(Bare)) >= 2,
      'rules: ' + string.Join(' ', TLA170.RulesIn(Bare)));
    FRec.Add('C2 bare lint-all does NOT report magic-literal (it still ships OFF)', not TLA170.Has(TLA170.RulesIn(Bare), CMagic),
      'RED here means the fix flipped a default, not honoured --rule');
    FRec.Add('C3 lint <file> --rule magic-literal reports it (the contract lint-all must match)', TLA170.Has(TLA170.RulesIn(Single), CMagic));
    FRec.Add('D4a lint-all --rule magic-literal reports magic-literal', TLA170.Has(TLA170.RulesIn(OffOne), CMagic),
      'RED means lint-all still needs --enable as well');
    var AlsoOff: TArray<string>:= TLA170.Others(TLA170.RulesIn(OffOne), [CMagic]);
    FRec.Add('D4b and reports NOTHING else', Length(AlsoOff) = 0, 'also: ' + string.Join(' ', AlsoOff));
    FRec.Add('D4c the same finding lines as lint <file> --rule magic-literal', Positions(Single) = Positions(OffOne),
      'lint: ' + Positions(Single) + '  lint-all: ' + Positions(OffOne));
    FRec.Add('D4d lint-all --rule float-equality-comparison reports it', TLA170.Has(TLA170.RulesIn(OnOne), CFloatEq));
    var AlsoOn: TArray<string>:= TLA170.Others(TLA170.RulesIn(OnOne), [CFloatEq]);
    FRec.Add('D4e and reports nothing else (the bare run had other rules to leak)', Length(AlsoOn) = 0, 'also: ' + string.Join(' ', AlsoOn));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170gLintallRuleEnablesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170gLintallRuleEnablesTest.T1RuleEnablesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RuleEnablesCheck', ['C1 bare lint-all reports findings (the run is alive)',
    'C2 bare lint-all does NOT report magic-literal (it still ships OFF)', 'C3 lint <file> --rule magic-literal reports it (the contract lint-all must match)',
    'D4a lint-all --rule magic-literal reports magic-literal', 'D4b and reports NOTHING else', 'D4c the same finding lines as lint <file> --rule magic-literal',
    'D4d lint-all --rule float-equality-comparison reports it', 'D4e and reports nothing else (the bare run had other rules to leak)']);
  TDUnitX.RegisterTestFixture(TDLT170gLintallRuleEnablesTest);

end.
