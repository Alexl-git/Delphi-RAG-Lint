unit DLT.T3s1.Perf3PtwScope;

/// <summary>Twin of run_v162_perf3_ptw_scope.ps1: `lint &lt;file&gt;` plans only the file's own routines for parameter-type-too-wide (profile "parameter-type-too-wide: n routine(s) planned"); lint-all plans every routine with a parameter and reports both files.</summary>
/// <remarks>Same six checks as the runner (SANITY, P1, P2, P2b, P3, P3b -> 6 tests). Fixture: uBase (TBase, TDerived) and uA / uB each with one routine taking a TDerived (generated here, as the runner does). The engine is SPAWNED with --rules-dir at the repo rules; DRAGLINT_PROFILE is set around each call; stdout and stderr merged as the runner's 2&gt;&amp;1. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_perf3_ptw_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1Perf3PtwScopeTest = class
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
    procedure T1Perf3PtwScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common;

/// <summary>The "parameter-type-too-wide: n routine(s) planned" profile number, -1 when the line is missing.</summary>
function Planned(const pText: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pText, 'parameter-type-too-wide:\s+(\d+) routine\(s\) planned');
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

procedure TDLT3s1Perf3PtwScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1ptw');
  try
    Fx.Put('proj\uBase.pas', 'unit uBase;'#10#10'interface'#10#10'type'#10'  TBase = class'#10'  public'#10'    procedure Ping;'#10'  end;'#10#10 +
      '  TDerived = class(TBase)'#10'  public'#10'    procedure Pong;'#10'  end;'#10#10'implementation'#10#10 +
      'procedure TBase.Ping;'#10'begin'#10'end;'#10#10'procedure TDerived.Pong;'#10'begin'#10'end;'#10#10'end.'#10);
    for var N: string in ['A', 'B'] do
      Fx.Put('proj\u' + N + '.pas', 'unit u' + N + ';'#10#10'interface'#10#10'uses'#10'  uBase;'#10#10'procedure Use' + N + '(p: TDerived);'#10#10'implementation'#10#10 +
        'procedure Use' + N + '(p: TDerived);'#10'begin'#10'  p.Ping;'#10'end;'#10#10'end.'#10);
    var Db: string:= Fx.P('ptw.sqlite');
    var Rules: string:= TDLPaths.Repo('rules');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('proj'), '--db', Db]);
    FRec.Add('SANITY: fixture indexed', Ix.ExitCode = 0, Ix.Both);

    var A: string:= TT3.Profiled(Fx, ['lint', Fx.P('proj\uA.pas'), '--db', Db, '--rules-dir', Rules, '--rule', 'parameter-type-too-wide']);
    FRec.Add('P1  CONTROL: lint uA.pas reports UseA p (TDerived -> TBase)', TRegEx.IsMatch(A, 'Parameter p of \S*UseA is declared TDerived'), 'no parameter-type finding for UseA');
    FRec.Add('P2  lint uA.pas does not report UseB', not A.Contains('UseB'));
    FRec.Add('P2b lint uA.pas plans only uA''s routines', Planned(A) = 1, 'profile line "parameter-type-too-wide: <n> routine(s) planned" missing or not 1: ' + IntToStr(Planned(A)));

    var All: string:= TT3.Profiled(Fx, ['lint-all', '--db', Db, '--rules-dir', Rules, '--rule', 'parameter-type-too-wide']);
    FRec.Add('P3  lint-all reports UseA and UseB', TRegEx.IsMatch(All, 'Parameter p of \S*UseA') and TRegEx.IsMatch(All, 'Parameter p of \S*UseB'));
    FRec.Add('P3b lint-all plans every routine with a parameter', Planned(All) = 2, IntToStr(Planned(All)));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1Perf3PtwScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1Perf3PtwScopeTest.T1Perf3PtwScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Perf3PtwScopeCheck', ['SANITY: fixture indexed', 'P1  CONTROL: lint uA.pas reports UseA p (TDerived -> TBase)', 'P2  lint uA.pas does not report UseB',
    'P2b lint uA.pas plans only uA''s routines', 'P3  lint-all reports UseA and UseB', 'P3b lint-all plans every routine with a parameter']);
  TDUnitX.RegisterTestFixture(TDLT3s1Perf3PtwScopeTest);

end.
