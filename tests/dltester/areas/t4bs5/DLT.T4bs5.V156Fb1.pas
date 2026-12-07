unit DLT.T4bs5.V156Fb1;

/// <summary>Twin of run_v156_FB1.ps1 (1.56 FB1 field-lineage chart / answer checks (A..G arms; the H arm needs -BaseExe and is a SKIP)).</summary>
/// <remarks>Wrapper twin: the subject is a PowerShell tool / graph pipeline, so the twin runs the runner script in a pwsh child (TDLProcess, -Exe = the lane engine) and records each PASS / FAIL line as one check (28 checks, one test each; ids are the check names of the runner). A SKIP line records nothing. Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_FB1.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5V156Fb1Test = class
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
    procedure T1V156Fb1Check(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs5.Common;

procedure TDLT4bs5V156Fb1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5v156fb1');
  try
    var DotExe: string:= 'C:\Projects\GraphWiz\Graphviz-16.1.0-win64\bin\dot.exe';  // dl:ok hardcoded-absolute-path@7498 -- REVIEWED 2026-12-06 DTEST4B: literal data of the runner check (fixture text or tool path the runner names), not opened as a path by the twin
    SetEnvironmentVariable('DRAGLINT_DOT', PChar(DotExe));
    try
      var R: TDLProcResult:= TT5.Pwsh(Fx, 'tests\autotest\run_v156_FB1.ps1', ['-Exe', TT3.Exe]);
      TT5.RecordChecks(FRec, R.Both, '^.*?(?=\s{2,}|$)');
    finally
    SetEnvironmentVariable('DRAGLINT_DOT', nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5V156Fb1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5V156Fb1Test.T1V156Fb1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V156Fb1Check', [
    'P0 the fixture index holds value rows AND pre-1.56 rows', 'A1 answered, exit 0', 'A2 step 1 = the two fields of the product',
    'A3 four rows, all four VALUE rows, no pre-1.56 row', 'A4 classes follow the declarations: 2 float (FPrice, pPrice), 2 int (FQty, pQty)',
    'A5 the index tracks values; every row clickable', 'A6 the two parameters are reported as not followed', 'A7 rows name the far end and its class',
    'A8 one edge per row, pointing at the selection', 'A9 no not-tracked note on a tracking index', 'B1 six rows',
    'B2 the caller''s argument is the result of Twice, then its parameter',
    'B3 all six are ValueRows: the pre-1.56 row of Twice has a classed twin and is drawn once',
    'B4 POSITIVE CONTROL of FlowRows: a string field has one row, without a class', 'C1 answered, exit 0',
    'C2 step 1 = FTotal, FLabel, the IntToStr argument', 'C3 six rows, all value rows (IntToStr argument and GLastTotal have classed twins)',
    'C4 step 2: three CURRENCY values (FTotal is Currency) reach a Boolean field, a unit variable and a result; the tag says VALUE, never the Boolean field''s type',
    'C5 a callee outside the index is drawn by name and not followed', 'C6 edges point away from the selection',
    'C7 a string compared: one BOOL value row beside the int result and two class-less rows', 'D1 answered with zero rows',
    'D2 the focus says why: a write site and no row', 'E1 the callee''s parameter, then the callee''s result',
    'F1 a procedure has no value: exit 1, and the answer says so', 'F2 no chart was answered', 'G1 step 1 still counts three, one is hidden and said',
    'run_v156_FB1']);
  TDUnitX.RegisterTestFixture(TDLT4bs5V156Fb1Test);

end.