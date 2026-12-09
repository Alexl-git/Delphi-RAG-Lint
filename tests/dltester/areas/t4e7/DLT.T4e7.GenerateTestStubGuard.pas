unit DLT.T4e7.GenerateTestStubGuard;

/// <summary>Twin of run_generate_test_stub_guard.ps1: `generate-test --framework dunitx` emits a whole unit that compiles
/// against RAD Studio's DUnitX, for a free routine in a dotted-name unit (no Subject of a unit segment, no invented expected
/// value), a real method (positive control: Subject of the class) and a procedure (no Actual).</summary>
/// <remarks>FIXDCC: engine-output checks compile-free (index + generate-test on the process route, stdout only, scratch DB);
/// each generated unit compiles through TT4e7.GatedBat (gated dcc64, the runner's line) in a TT4e7Fx scratch folder. The runner
/// has no SKIP. Its check names repeat per case, so the ids carry the case letter. 23 checks -> 23 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_generate_test_stub_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7GenerateTestStubGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7GenerateTestStubGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e7.Common;

const
  FIXTURE = 'tests\autotest\fixtures\teststub';
  DUNITX = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\source\DunitX'; // dl:ok hardcoded-absolute-path@89a1 -- REVIEWED 2026-12-06 DTEST4E t4e7: the RAD Studio 37.0 DUnitX source folder the runner compiles against
  C_IDX = 'fixture indexed into a scratch DB';
  A_GEN = 'A a stub was generated';
  A_UNIT = 'A B1.2 the output is a whole UNIT, not a fragment';
  A_1 = 'A B1.1 no variable is declared of the unit segment "Api"';
  A_2 = 'A B1.1 nothing is constructed from a unit segment';
  A_3 = 'A B1.1 the fixture class is not named after a unit segment';
  A_4 = 'A B1.1 a free routine gets no Subject at all';
  A_5 = 'A the routine is called, qualified by its unit';
  A_6 = 'A the parameters come from the stored signature';
  A_7 = 'A B1.3 no fabricated expected value is asserted';
  A_8 = 'A B1.3 the stub fails until a human writes it';
  A_CC = 'A B1.2 the generated unit compiles (dcc64, real DUnitX)';
  B_GEN = 'B a stub was generated';
  B_UNIT = 'B B1.2 the output is a whole UNIT, not a fragment';
  B_1 = 'B the method stub DOES declare a Subject of the real class';
  B_2 = 'B the method stub constructs and frees it';
  B_3 = 'B the method is called on the instance';
  B_4 = 'B both parameters are declared from the signature';
  B_5 = 'B the string return type is captured';
  B_CC = 'B B1.2 the generated unit compiles (dcc64, real DUnitX)';
  C_1 = 'C no Actual variable for a procedure (a stub was generated)';
  C_2 = 'C the call is a bare statement';
  C_CC = 'C B1.2 the generated unit compiles (dcc64, real DUnitX)';
  CASE_A: array[0..8] of string = (A_1, A_2, A_3, A_4, A_5, A_6, A_7, A_8, A_CC);
  CASE_B: array[0..5] of string = (B_1, B_2, B_3, B_4, B_5, B_CC);

function Ids: TArray<string>;
begin
  Result:= [C_IDX, A_GEN, A_UNIT, A_1, A_2, A_3, A_4, A_5, A_6, A_7, A_8, A_CC, B_GEN, B_UNIT, B_1, B_2, B_3, B_4, B_5, B_CC,
    C_1, C_2, C_CC];
end;

/// <summary>Generate: stdout of generate-test, from the first `unit ` line to the last `end.` line (whole output when either
/// is missing).</summary>
function Generate(pFx: TT4e7Fx; const pQName, pDb: string): string;
begin
  var Raw: string:= pFx.Run(['generate-test', '--qname', pQName, '--framework', 'dunitx', '--db', pDb]).Out;
  var L: TArray<string>:= Raw.Replace(#13#10, #10).Split([#10]);
  var Start: Integer:= -1;
  for var I: Integer:= 0 to High(L) do
    if (Start < 0) and TRegEx.IsMatch(L[I], '^unit ', [roIgnoreCase]) then
      Start:= I;
  if Start < 0 then
    Exit(Raw.Trim);
  var EndIdx: Integer:= -1;
  for var I: Integer:= High(L) downto 0 do
    if (EndIdx < 0) and (L[I].Trim = 'end.') then
      EndIdx:= I;
  if EndIdx < 0 then
    Exit(Raw.Trim);
  Result:= string.Join(#13#10, L, Start, EndIdx - Start + 1);
end;

/// <summary>CompileUnit: gated dcc64 of a bare unit against the fixture and the real DUnitX; ok = BUILD_EXITCODE=0, no Error.</summary>
function CompileUnit(pFx: TT4e7Fx; const pPath, pTag: string; out pLog: string): Boolean;  // dl:ok parameter-type-too-wide@f1e3 -- REVIEWED 2026-12-08 DTEST4E-LINT: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  var OutDir: string:= pFx.P('out_' + pTag);
  TDirectory.CreateDirectory(OutDir);
  var R: TDLProcResult:= TT4e7.GatedBat(pFx.Work, 'build_' + pTag + '.bat', ['cd /d "' + pFx.Work + '"',
    'dcc64 -CC -U"' + TDLPaths.Repo(FIXTURE) + '";"' + DUNITX + '" -N0"' + OutDir + '" -E"' + OutDir + '" "' + pPath + '"']);
  Result:= C4Rx(R.StdOut, 'BUILD_EXITCODE=0') and not C4Rx(R.StdOut, '\bError\b');
  pLog:= '';
  for var Ln: string in TT4e7.Lines(R.StdOut) do
    if C4Rx(Ln, 'Error|Fatal|BUILD_EXITCODE') then
      pLog:= pLog + Ln + ' | ';
end;

procedure TDLT4e7GenerateTestStubGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7teststub');
  try
    try
      Fx.OutOnly:= True;
      var Db: string:= Fx.P('teststub.sqlite');
      Fx.Run(['index', TDLPaths.Repo(FIXTURE), '--db', Db]);
      FRec.Add(C_IDX, TFile.Exists(Db));
      if not TFile.Exists(Db) then
      begin
        TT4e7.NotReached(FRec, Ids, FRec.Count, 'FATAL: index produced no DB (the runner exits 1)');
        Exit;
      end;
      var Log: string;

      var FreeSrc: string:= Generate(Fx, 'Dotted.Sample.Api.AddNumbers', Db);
      FRec.Add(A_GEN, FreeSrc.Trim <> '');
      FRec.Add(A_UNIT, C4Rx(FreeSrc, '(?m)^unit '));
      if FreeSrc.Trim = '' then
      begin
        for var Id: string in CASE_A do
          FRec.Add(Id, False, 'not reached: no stub generated');
      end
      else
      begin
        var FreePath: string:= Fx.P('Test.AddNumbers.pas');
        TFile.WriteAllText(FreePath, FreeSrc, TEncoding.ASCII);
        FRec.Add(A_1, not C4Rx(FreeSrc, '(?m)^\s*Subject\s*:\s*Api\s*;'));
        FRec.Add(A_2, not C4Rx(FreeSrc, 'Api\.Create'));
        FRec.Add(A_3, not C4Rx(FreeSrc, 'TApiAddNumbersTests'));
        FRec.Add(A_4, not C4Rx(FreeSrc, '(?m)^\s*Subject\s*:'));
        FRec.Add(A_5, C4Rx(FreeSrc, 'Dotted\.Sample\.Api\.AddNumbers\('));
        FRec.Add(A_6, C4Rx(FreeSrc, '(?m)^\s*A\s*:\s*Integer;') and C4Rx(FreeSrc, '(?m)^\s*B\s*:\s*Integer;'));
        FRec.Add(A_7, not C4Rx(FreeSrc, 'AreEqual'));
        FRec.Add(A_8, C4Rx(FreeSrc, 'Assert\.Fail'));
        FRec.Add(A_CC, CompileUnit(Fx, FreePath, 'free', Log), Log);
      end;

      var MethSrc: string:= Generate(Fx, 'Dotted.Sample.Api.TSampleWorker.Describe', Db);  // dl:ok duplicate-code@6ab3 -- REVIEWED 2026-12-06 DTEST4E t4e7: cases A and B of the runner repeat the same write-and-assert block on purpose
      FRec.Add(B_GEN, MethSrc.Trim <> '');
      FRec.Add(B_UNIT, C4Rx(MethSrc, '(?m)^unit '));
      if MethSrc.Trim = '' then
      begin
        for var Id: string in CASE_B do
          FRec.Add(Id, False, 'not reached: no stub generated');
      end
      else
      begin
        var MethPath: string:= Fx.P('Test.TSampleWorker.Describe.pas');
        TFile.WriteAllText(MethPath, MethSrc, TEncoding.ASCII);
        FRec.Add(B_1, C4Rx(MethSrc, '(?m)^\s*Subject\s*:\s*TSampleWorker\s*;'));
        FRec.Add(B_2, C4Rx(MethSrc, 'TSampleWorker\.Create') and C4Rx(MethSrc, 'Subject\.Free'));
        FRec.Add(B_3, C4Rx(MethSrc, 'Subject\.Describe\('));
        FRec.Add(B_4, C4Rx(MethSrc, '(?m)^\s*AName\s*:\s*string;') and C4Rx(MethSrc, '(?m)^\s*ACount\s*:\s*Integer;'));
        FRec.Add(B_5, C4Rx(MethSrc, '(?m)^\s*Actual\s*:\s*string;'));
        FRec.Add(B_CC, CompileUnit(Fx, MethPath, 'method', Log), Log);
      end;

      var ProcSrc: string:= Generate(Fx, 'Dotted.Sample.Api.LogSomething', Db);
      if ProcSrc.Trim = '' then
      begin
        FRec.Add(C_1, False, 'generate-test produced nothing');
        FRec.Add(C_2, False, 'generate-test produced nothing');
        FRec.Add(C_CC, False, 'generate-test produced nothing');
      end
      else
      begin
        FRec.Add(C_1, not C4Rx(ProcSrc, '(?m)^\s*Actual\s*:'));
        FRec.Add(C_2, not C4Rx(ProcSrc, 'Actual :='));
        var ProcPath: string:= Fx.P('Test.LogSomething.pas');
        TFile.WriteAllText(ProcPath, ProcSrc, TEncoding.ASCII);
        FRec.Add(C_CC, CompileUnit(Fx, ProcPath, 'proc', Log), Log);
      end;
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7GenerateTestStubGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7GenerateTestStubGuardTest.TT4e7GenerateTestStubGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7GenerateTestStubGuardCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7GenerateTestStubGuardTest);

end.
