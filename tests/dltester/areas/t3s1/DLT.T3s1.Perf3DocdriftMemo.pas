unit DLT.T3s1.Perf3DocdriftMemo;

/// <summary>Twin of run_v162_perf3_docdrift_memo.ps1: doc-drift reads each file ONCE, not once per documented declaration; under DRAGLINT_PROFILE the doc-drift phase prints its ExistingDocFor line and "n file read(s) for m decl(s)".</summary>
/// <remarks>Same three checks as the runner (SANITY, D1, D2 -> 3 tests). The unit is the runner's here-string, kept verbatim as tests\dltester\areas\t3s1\fixtures\p3ddmemo_1.txt. The engine is SPAWNED with --rules-dir at the repo rules; DRAGLINT_PROFILE is set around the lint-all call only; stdout and stderr are merged as the runner's 2&gt;&amp;1. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v162_perf3_docdrift_memo.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1Perf3DocdriftMemoTest = class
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
    procedure T1Perf3DocdriftMemoCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common;

procedure TDLT3s1Perf3DocdriftMemoTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1ddmemo');
  try
    TT3.PutFix(Fx, 'p3ddmemo_1.txt', 'proj\uDocs.pas');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('proj'), '--db', Fx.P('dd.sqlite')]);
    FRec.Add('SANITY: fixture indexed', Ix.ExitCode = 0, Ix.Both);
    var Out1: string:= TT3.Profiled(Fx, ['lint-all', '--db', Fx.P('dd.sqlite'), '--rules-dir', TDLPaths.Repo('rules'), '--rule', 'doc-drift']);
    FRec.Add('D1  CONTROL: the doc-drift phase ran ExistingDocFor', TRegEx.IsMatch(Out1, 'ExistingDocFor\s+\d'), 'no ExistingDocFor profile line');
    var M: TMatch:= TRegEx.Match(Out1, '(\d+) file read\(s\) for (\d+) decl\(s\)');
    var Reads: Integer:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
    var Decls: Integer:= (if M.Success then StrToInt(M.Groups[2].Value) else -1);
    FRec.Add('D2  one file read for the unit''s 3 documented decls', (Reads = 1) and (Decls = 3),  // dl:ok magic-literal@782e -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      'profile "<n> file read(s) for <m> decl(s)" missing or not 1 for 3: ' + IntToStr(Reads) + ' for ' + IntToStr(Decls));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1Perf3DocdriftMemoTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1Perf3DocdriftMemoTest.T1Perf3DocdriftMemoCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Perf3DocdriftMemoCheck', ['SANITY: fixture indexed', 'D1  CONTROL: the doc-drift phase ran ExistingDocFor', 'D2  one file read for the unit''s 3 documented decls']);
  TDUnitX.RegisterTestFixture(TDLT3s1Perf3DocdriftMemoTest);

end.
