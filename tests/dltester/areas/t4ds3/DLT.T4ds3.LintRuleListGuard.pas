unit DLT.T4ds3.LintRuleListGuard;

/// <summary>Twin of run_lint_rule_list_guard.ps1: `--rule` on a default-OFF rule enables it for the run, `--rule a,b` takes a comma list (both enabled, report limited to the two, an unknown id exits 2, --disable still wins); each OFF rule is silent without --rule / --enable.</summary>
/// <remarks>All 8 checks (1:1). lint-all on a one-unit scratch index with --rules-dir pointing at the tree's rules folder; the ids are the sorted distinct rules of the --json findings. Spawned engine. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_rule_list_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3LintRuleListGuardTest = class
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
    procedure T1LintRuleListGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4ds3.Common;

/// <summary>The distinct rule ids of a lint-all --json answer, sorted and comma-joined (the runner's Ids).</summary>
function IdsOf(const pStdout: string): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var F: TTwinFind in TTwinKit.FindsOf(pStdout) do
      if not L.Contains(F.Rule) then
        L.Add(F.Rule);
    L.Sort;
    Result:= string.Join(',', L.ToArray);
  finally
    L.Free;
  end;
end;

procedure TDLT4ds3LintRuleListGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3rulelist');
  try
    Fx.Put('src\uRuleList.pas', TT43.Fix('rule_list_guard\uRuleList.pas.txt'));
    var Rules: string:= TDLPaths.Repo('rules');
    var Db: string:= Fx.P('g.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db, '--rules-dir', Rules]);
    var L: TFunc<TArray<string>, TDLProcResult>:=
      function(pMore: TArray<string>): TDLProcResult
      begin
        var A: TArray<string>:= ['lint-all', '--db', Db, '--rules-dir', Rules, '--json'];
        Result:= TT3.Go(Fx, A + pMore);
      end;
    FRec.Add('control: OFF rules silent by default', not TT43.Rx(IdsOf(L([]).StdOut), 'magic-literal|nil-comparison'));
    FRec.Add('control: --enable finds both', TT43.Rx(IdsOf(L(['--enable', 'magic-literal,nil-comparison']).StdOut), 'magic-literal'));
    FRec.Add('item1: --rule on OFF rule returns it', IdsOf(L(['--rule', 'magic-literal']).StdOut) = 'magic-literal');
    FRec.Add('item2: --rule a,b returns both', IdsOf(L(['--rule', 'magic-literal,nil-comparison']).StdOut) = 'magic-literal,nil-comparison');
    FRec.Add('item2: list excludes a third OFF rule', not TT43.Rx(IdsOf(L(['--rule', 'magic-literal,unused-local']).StdOut), 'nil-comparison'));
    FRec.Add('item2: --disable still wins', IdsOf(L(['--rule', 'magic-literal,nil-comparison', '--disable', 'nil-comparison']).StdOut) = 'magic-literal');
    var R7: TDLProcResult:= L(['--rule', 'magic-literal,no-such-rule']);
    FRec.Add('item2: unknown id in list exits 2', R7.ExitCode = 2, 'exit=' + IntToStr(R7.ExitCode));
    var R8: TDLProcResult:= L(['--rule', 'no-such-rule']);
    FRec.Add('unknown single id exits 2', R8.ExitCode = 2, 'exit=' + IntToStr(R8.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3LintRuleListGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3LintRuleListGuardTest.T1LintRuleListGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintRuleListGuardCheck', ['control: OFF rules silent by default', 'control: --enable finds both', 'item1: --rule on OFF rule returns it',
    'item2: --rule a,b returns both', 'item2: list excludes a third OFF rule', 'item2: --disable still wins', 'item2: unknown id in list exits 2',
    'unknown single id exits 2']);
  TDUnitX.RegisterTestFixture(TDLT4ds3LintRuleListGuardTest);

end.
