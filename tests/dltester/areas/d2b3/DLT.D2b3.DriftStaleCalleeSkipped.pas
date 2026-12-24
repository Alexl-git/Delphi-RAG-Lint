unit DLT.D2b3.DriftStaleCalleeSkipped;

/// <summary>The doc-drift lint rule does not grade exception/facts drift from a callee file's text at line numbers the index no longer describes (run_doc_drift_stale_callee_skipped.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_drift_stale_callee_skipped.ps1 (9 tests, same expectations). Category d2b3.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Identifies one recorded check of the fixture.</summary>
  TChkId = (ckP0LintParsed,  // dl:ok duplicate-global-decl@f3b6 -- REVIEWED 2026-12-04 DLINT: one check-id enum per fixture unit; the members differ per unit (each lists that fixture's own checks), so these are seven different enums that share a name, not one ported twice
    ckP1NoDriftOnUseAlpha,
    ckP1ParamFindingOnBadParam,
    ckP2WrongTagIsDrift,
    ckR1StaleNoDrift,
    ckR2StderrNamesCore,
    ckC1BadParamStillReported,
    ckR3FixKeepsTag,
    ckR4ReindexNoDrift);

  /// <summary>Core.pas is shifted by 6 lines without a reindex; lint, lint --fix and a reindex follow.</summary>
  [TestFixture]
  [Category('d2b3')]
  TDLD2b3DriftStaleCalleeSkippedTest = class
  strict private
    FWork: string;
    FFlags: array[TChkId] of Boolean;
    FMsgs: array[TChkId] of string;
    procedure Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
    procedure Pass(pIdx: TChkId);
  public
    /// <summary>Runs the whole sequence once; the tests read the results.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P0 lint output parsed (non-empty).</summary>
    [Test] procedure P0LintParsed;
    /// <summary>P1 fresh: no doc-drift on UseAlpha.</summary>
    [Test] procedure P1NoDriftOnUseAlpha;
    /// <summary>P1 fresh: doc-param-not-in-signature on BadParam.</summary>
    [Test] procedure P1ParamFindingOnBadParam;
    /// <summary>P2 fresh: wrong EGamma tag on UseGamma2 is doc-drift.</summary>
    [Test] procedure P2WrongTagIsDrift;
    /// <summary>R1 stale callee: no doc-drift on UseAlpha.</summary>
    [Test] procedure R1StaleNoDrift;
    /// <summary>R2 stale callee: stderr names Core.pas and a reindex.</summary>
    [Test] procedure R2StderrNamesCore;
    /// <summary>C1 stale callee: BadParam finding still reported.</summary>
    [Test] procedure C1BadParamStillReported;
    /// <summary>R3 stale callee: --fix --apply keeps the EAlpha tag.</summary>
    [Test] procedure R3FixKeepsTag;
    /// <summary>R4 after reindex: no doc-drift on UseAlpha.</summary>
    [Test] procedure R4ReindexNoDrift;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.Process,
  DLT.WorkDir;

const
  CCore = '''
unit Core;
interface
uses SysUtils;
type
  EAlpha = class(Exception);
  EBeta = class(Exception);
  EGamma = class(Exception);
procedure Gamma(const A: Integer);
procedure Beta(const A: Integer);
procedure Alpha(const A: Integer);
implementation
procedure Gamma(const A: Integer);
begin
  if A > 0 then
    raise EGamma.Create('gamma');
end;
procedure Beta(const A: Integer);
begin
  if A > 0 then
    raise EBeta.Create('beta');
end;
procedure Alpha(const A: Integer);
begin
  if A > 0 then
    raise EAlpha.Create('alpha');
end;
end.
''';
  CApp = '''
unit App;
interface
procedure UseAlpha(const A: Integer);
/// <summary>Has a documented parameter the signature lost.</summary>
/// <param name="Nope">Gone.</param>
procedure BadParam;
/// <summary>Calls Alpha but claims EGamma.</summary>
/// <param name="A">Value.</param>
/// <exception cref="EGamma">Never raised here.</exception>
procedure UseGamma2(const A: Integer);
implementation
uses Core;
procedure UseAlpha(const A: Integer);
begin
  Alpha(A);
end;
procedure BadParam;
begin
end;
procedure UseGamma2(const A: Integer);
begin
  Alpha(A);
end;
end.
''';
  CDpr = '''
program Fx;
uses
  Core in 'Core.pas',
  App in 'App.pas';
begin
end.
''';

procedure TDLD2b3DriftStaleCalleeSkippedTest.Chk(pIdx: TChkId; pOk: Boolean; const pMsg: string);
begin
  FFlags[pIdx]:= pOk;
  FMsgs[pIdx]:= pMsg;
end;

procedure TDLD2b3DriftStaleCalleeSkippedTest.Pass(pIdx: TChkId);
begin
  Assert.IsTrue(FFlags[pIdx], FMsgs[pIdx]);
end;

procedure TDLD2b3DriftStaleCalleeSkippedTest.SetupFixture;
type
  TFinding = record
    Rule: string;
    Line: Integer;
  end;
var
  Db, Dpr, Core, App: string;
  Err: string;

  function LintApp: TArray<TFinding>;
  begin
    Result:= nil;
    // --no-reindex: since 2.4 lint refreshes a stale project index first; these checks are about the index left stale
    var R: TDLProcResult:= TD1.Spawn(['lint', App, '--db', Db, '--project-rules', '--json', '--no-reindex'], FWork);
    Err:= R.StdErr;
    var A: Integer:= R.StdOut.IndexOf('[');
    var B: Integer:= R.StdOut.LastIndexOf(']');
    if (A < 0) or (B <= A) then Exit;
    var Arr: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Substring(A, B - A + 1));
    try
      if Arr is TJSONArray then
        for var E: TJSONValue in TJSONArray(Arr) do
        begin
          var F: TFinding;
          F.Rule:= E.GetValue<string>('rule', '');
          F.Line:= E.GetValue<Integer>('start_line', 0);
          Result:= Result + [F];
        end;
    finally
      Arr.Free;
    end;
  end;

  // A finding belongs to routine pSym when its start_line falls in the routine's
  // interface doc block .. declaration line of App.pas.
  function Has(const pFindings: TArray<TFinding>; const pRule, pSym: string): Boolean;
  begin
    Result:= False;
    var Ls: TArray<string>:= TD1.Lines(TD1.Get(App));
    var Decl: Integer:= -1;
    for var I: Integer:= 0 to High(Ls) do
      if TD1.M(Ls[I], '^procedure ' + pSym + '\b') then
      begin
        Decl:= I;
        Break;
      end;
    if Decl < 0 then raise EInvalidOpException.Create('no declaration of ' + pSym + ' in App.pas');
    var First: Integer:= Decl;
    while (First > 0) and TD1.M(Ls[First - 1], '^///') do Dec(First);
    for var F: TFinding in pFindings do
      if (F.Rule = pRule) and (F.Line >= First + 1) and (F.Line <= Decl + 1) then Exit(True);
  end;

  procedure Reindex;
  begin
    var R: TDLRunResult:= TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork);
    if R.ExitCode <> 0 then raise EInvalidOpException.Create('fixture index failed: ' + R.StdOut + R.StdErr);
  end;

begin
  FWork:= TDLWorkDir.New('d2b3stalecallee');
  Core:= FWork + '\Core.pas';
  App:= FWork + '\App.pas';
  Dpr:= FWork + '\Fx.dpr';
  Db:= FWork + '\fx.sqlite';
  TD1.Put(Core, CCore);
  TD1.Put(App, CApp);
  TD1.Put(Dpr, CDpr);
  Reindex;
  var D: TDLProcResult:= TD1.Spawn(['document', '--qname', 'App.UseAlpha', '--db', Db, '--apply', '--no-backup'], FWork);
  if (D.ExitCode <> 0) or not TD1.M(TD1.Get(App), '<exception cref="EAlpha">') then
    raise EInvalidOpException.Create('fixture document failed: ' + D.StdOut + D.StdErr);
  Reindex;
  var P: TArray<TFinding>:= LintApp;
  Chk(ckP0LintParsed, Length(P) > 0, 'count ' + Length(P).ToString);
  Chk(ckP1NoDriftOnUseAlpha, not Has(P, 'doc-drift', 'UseAlpha') and not Has(P, 'doc-engine-refresh', 'UseAlpha'), 'fresh index reports drift on UseAlpha');
  Chk(ckP1ParamFindingOnBadParam, Has(P, 'doc-param-not-in-signature', 'BadParam'), 'rule did not run');
  Chk(ckP2WrongTagIsDrift, Has(P, 'doc-drift', 'UseGamma2'), 'exception check did not fire');
  // shift Core's implementation 6 lines: every indexed callee range now covers the routine BEFORE it
  TD1.Put(Core, TD1.Get(Core).Replace('implementation'#13#10, 'implementation'#13#10'// 1'#13#10'// 2'#13#10'// 3'#13#10'// 4'#13#10'// 5'#13#10'// 6'#13#10));
  var R: TArray<TFinding>:= LintApp;
  Chk(ckR1StaleNoDrift, not Has(R, 'doc-drift', 'UseAlpha') and not Has(R, 'doc-engine-refresh', 'UseAlpha'), 'stale callee graded');
  Chk(ckR2StderrNamesCore, TD1.M(Err, 'doc-drift[^\r\n]*Core\.pas[^\r\n]*[Rr]eindex'), Err.Trim);
  Chk(ckC1BadParamStillReported, Has(R, 'doc-param-not-in-signature', 'BadParam'), 'BadParam finding lost on the stale index');
  var Fx: TDLProcResult:= TD1.Spawn(['lint', App, '--db', Db, '--project-rules', '--fix', '--apply', '--no-backup'], FWork);
  Chk(ckR3FixKeepsTag, TD1.M(TD1.Get(App), '<exception cref="EAlpha">'), 'exit ' + Fx.ExitCode.ToString);
  Reindex;
  var R4: TArray<TFinding>:= LintApp;
  Chk(ckR4ReindexNoDrift, not Has(R4, 'doc-drift', 'UseAlpha') and not Has(R4, 'doc-engine-refresh', 'UseAlpha'), 'drift after reindex');
end;

procedure TDLD2b3DriftStaleCalleeSkippedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLD2b3DriftStaleCalleeSkippedTest.P0LintParsed;
begin
  Pass(ckP0LintParsed);
end;

procedure TDLD2b3DriftStaleCalleeSkippedTest.P1NoDriftOnUseAlpha;
begin
  Pass(ckP1NoDriftOnUseAlpha);
end;

procedure TDLD2b3DriftStaleCalleeSkippedTest.P1ParamFindingOnBadParam;
begin
  Pass(ckP1ParamFindingOnBadParam);
end;

procedure TDLD2b3DriftStaleCalleeSkippedTest.P2WrongTagIsDrift;
begin
  Pass(ckP2WrongTagIsDrift);
end;

procedure TDLD2b3DriftStaleCalleeSkippedTest.R1StaleNoDrift;
begin
  Pass(ckR1StaleNoDrift);
end;

procedure TDLD2b3DriftStaleCalleeSkippedTest.R2StderrNamesCore;
begin
  Pass(ckR2StderrNamesCore);
end;

procedure TDLD2b3DriftStaleCalleeSkippedTest.C1BadParamStillReported;
begin
  Pass(ckC1BadParamStillReported);
end;

procedure TDLD2b3DriftStaleCalleeSkippedTest.R3FixKeepsTag;
begin
  Pass(ckR3FixKeepsTag);
end;

procedure TDLD2b3DriftStaleCalleeSkippedTest.R4ReindexNoDrift;
begin
  Pass(ckR4ReindexNoDrift);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b3DriftStaleCalleeSkippedTest);

end.
