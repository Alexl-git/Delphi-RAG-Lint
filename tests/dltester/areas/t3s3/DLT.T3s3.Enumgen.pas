unit DLT.T3s3.Enumgen;

/// <summary>Twin of run_v164_enumgen.ps1. 1.64 lane ENUMGEN (PLAN-163 addendum E4, ORM3 enum helper generator), the arm that needs no compiler: the verb `repo enum-gen --in candidates.json --legacy Legacy.pas --output <unit>` writes the unit and its Tests unit (exit 0), reports the skipped candidate FIELD:VERDICT and the out-of-set value Z=1, and an input that is not enum-candidates/1 is exit 1.</summary>
/// <remarks>Full twin (13 of 13 checks, 2.2 PSF22D2). V-1..V-4 drive the spawned engine verb. H-0 / H-1, R-0 / R-1 / R-1b / R-2 and T-0 / T-1 / T-2 compile the generator harness (EnumGenTests.dpr), the generated round-trip tests (GenRoundTrip.dpr, DUnitX from C:\Projects\DUnitX\Source) and TwoUnits.dpr with dcc64 through the DLT.T4e.Dcc gate (TT4eDcc.Dcc64: one slot per compile, scratch copy of tests\fixtures\v164\enumgen with the harness's relative src\sql path made absolute) and run them. A missing toolchain fails the compile checks (never a skip); a failed compile skips only its own dependents, as in the runner. V-3 compares the verb's output with the harness-written GenEnums.pas (Orm3Enums for GenEnums). Category t3s3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v164_enumgen.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s3')]
  TDLT3s3EnumgenTest = class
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
    procedure T1EnumgenCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc;  // dl:ok uses-global-census@7525 -- test unit: DLT.T4e.Dcc is the shared compile-support unit every DLTester area may use



procedure TDLT3s3EnumgenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3enumgen');
  try
    Fx.CopyFixture('tests\fixtures\v164\enumgen', 'fix');
    var Src: string:= TDLPaths.Repo('src\sql');
    var Fix: string:= Fx.P('fix');
    var Wd: string:= Fx.P('wd');
    TDirectory.CreateDirectory(Wd);
    // the harness names the generator unit by a path relative to the fixture folder: make it absolute in the scratch copy
    TFile.WriteAllText(Fix + '\EnumGenTests.dpr', TFile.ReadAllText(Fix + '\EnumGenTests.dpr').Replace('''..\..\..\..\src\sql\', '''' + Src + '\'), TEncoding.ASCII);
    const Ns = '-NSSystem;Winapi;System.Win;Data ';
    var Rh: TDLProcResult:= TT4eDcc.Dcc64(Fix, 'EnumGenTests.dpr', Ns + '-U"' + Src + '" -I"' + Src + '"');
    var OkH: Boolean:= TT4eDcc.BuildOk(Rh.Both, ['BUILD_EXITCODE=0'], '');
    FRec.Add('H-0 the generator harness compiles', OkH, Rh.Both);
    if OkH then
    begin
      var Rn: TDLProcResult:= TDLProcess.Run(Fix + '\bin\EnumGenTests.exe', [Fix, Wd], Wd, T4E_BUILD_TIMEOUT_MS);
      FRec.Add('H-1 the harness passed (no FAIL line, PASS summary)', not C4Rx(Rn.Both, '\[FAIL\]') and C4Rx(Rn.Both, '(?m)^PASS \('), Rn.Both);
    end;
    var HaveGen: Boolean:= TFile.Exists(Wd + '\GenEnums.pas') and TFile.Exists(Wd + '\GenEnumsTests.pas');
    FRec.Add('R-0 the harness wrote GenEnums.pas and GenEnumsTests.pas', HaveGen);
    if HaveGen then
    begin
      var Rg: TDLProcResult:= TT4eDcc.Dcc64(Fix, 'GenRoundTrip.dpr', Ns + '-U"' + Wd + ';C:\Projects\DUnitX\Source" -I"' + Wd + ';C:\Projects\DUnitX\Source"');
      var OkG: Boolean:= TT4eDcc.BuildOk(Rg.Both, ['BUILD_EXITCODE=0'], '');
      FRec.Add('R-1 the generated unit and tests compile (dcc64, no error)', OkG, Rg.Both);
      FRec.Add('R-1b the generated unit compiles with 0 W1023 (signed/unsigned compare, FIX165b)', OkG and not C4Rx(Rg.Both, 'GenEnums.*W1023'), Rg.Both);
      if OkG then
      begin
        var R2: TDLProcResult:= TDLProcess.Run(Fix + '\bin\GenRoundTrip.exe', [], Fix, T4E_BUILD_TIMEOUT_MS);
        FRec.Add('R-2 the generated DUnitX tests ran and all passed (4 fixtures x 5 tests = 20)', (R2.ExitCode = 0) and C4Rx(R2.Both, 'Tests Passed\s*:\s*20') and
          C4Rx(R2.Both, 'Tests Failed\s*:\s*0') and C4Rx(R2.Both, 'Tests Errored\s*:\s*0'), '(rc ' + R2.ExitCode.ToString + ') ' + R2.Both);
      end;
    end;
    var HaveTwo: Boolean:= TFile.Exists(Wd + '\GenEnumsA.pas') and TFile.Exists(Wd + '\GenEnumsB.pas');
    FRec.Add('T-0 the harness wrote GenEnumsA.pas and GenEnumsB.pas', HaveTwo);
    if HaveTwo then
    begin
      var Rt: TDLProcResult:= TT4eDcc.Dcc64(Fix, 'TwoUnits.dpr', Ns + '-U"' + Wd + '" -I"' + Wd + '"');
      var OkT: Boolean:= TT4eDcc.BuildOk(Rt.Both, ['BUILD_EXITCODE=0'], '');
      FRec.Add('T-1 both units compile in one program (dcc64, no error)', OkT, Rt.Both);
      if OkT then
      begin
        var R5: TDLProcResult:= TDLProcess.Run(Fix + '\bin\TwoUnits.exe', [], Fix, T4E_BUILD_TIMEOUT_MS);
        FRec.Add('T-2 each unit raises its OWN range exception class (two distinct classes)', (R5.ExitCode = 0) and C4Rx(R5.Both, 'TWOUNITS OK'), R5.Both);
      end;
    end;
    var GenOut: string:= Fx.P('cli\Orm3Enums.pas');
    TDirectory.CreateDirectory(Fx.P('cli'));
    var O3: TDLProcResult:= TT3.Go(Fx, ['repo', 'enum-gen', '--in', Fx.P('fix\candidates.json'), '--legacy', Fx.P('fix\Legacy.pas'), '--output', GenOut]);
    FRec.Add('V-1 exit 0, the unit and its Tests unit are written', (O3.ExitCode = 0) and TFile.Exists(GenOut) and TFile.Exists(GenOut.Replace('.pas', 'Tests.pas')), '(rc ' + IntToStr(O3.ExitCode) + ') ' + O3.Both);
    FRec.Add('V-2 the report names TTktVerd as skipped and the out-of-set Z=1', C4Rx(O3.Both, 'skipped FIELD:VERDICT') and C4Rx(O3.Both, 'OUT OF SET.*Z=1'), O3.Both);
    FRec.Add('V-3 the verb writes the same code as the library', TFile.Exists(GenOut) and TFile.Exists(Wd + '\GenEnums.pas') and
      (TFile.ReadAllText(GenOut) = TFile.ReadAllText(Wd + '\GenEnums.pas').Replace('GenEnums', 'Orm3Enums')));
    var O4: TDLProcResult:= TT3.Go(Fx, ['repo', 'enum-gen', '--in', Fx.P('fix\Legacy.pas')]);
    FRec.Add('V-4 an input that is not enum-candidates/1 is exit 1', O4.ExitCode = 1, O4.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s3EnumgenTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s3EnumgenTest.T1EnumgenCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1EnumgenCheck', ['H-0 the generator harness compiles', 'H-1 the harness passed (no FAIL line, PASS summary)', 'R-0 the harness wrote GenEnums.pas and GenEnumsTests.pas',
    'R-1 the generated unit and tests compile (dcc64, no error)', 'R-1b the generated unit compiles with 0 W1023 (signed/unsigned compare, FIX165b)',
    'R-2 the generated DUnitX tests ran and all passed (4 fixtures x 5 tests = 20)', 'T-0 the harness wrote GenEnumsA.pas and GenEnumsB.pas',
    'T-1 both units compile in one program (dcc64, no error)', 'T-2 each unit raises its OWN range exception class (two distinct classes)',
    'V-3 the verb writes the same code as the library', 'V-1 exit 0, the unit and its Tests unit are written',
    'V-2 the report names TTktVerd as skipped and the out-of-set Z=1', 'V-4 an input that is not enum-candidates/1 is exit 1']);
  TDUnitX.RegisterTestFixture(TDLT3s3EnumgenTest);

end.