unit DLT.T3s3.Enumgen;

/// <summary>Twin of run_v164_enumgen.ps1. 1.64 lane ENUMGEN (PLAN-163 addendum E4, ORM3 enum helper generator), the arm that needs no compiler: the verb `repo enum-gen --in candidates.json --legacy Legacy.pas --output <unit>` writes the unit and its Tests unit (exit 0), reports the skipped candidate FIELD:VERDICT and the out-of-set value Z=1, and an input that is not enum-candidates/1 is exit 1.</summary>
/// <remarks>PARTIAL: 3 of the runner's 13 checks (V-1, V-2, V-4). The other ten: nine compile the generator harness and the generated round-trip tests with dcc64 and run them (H-0, H-1, R-0, R-1, R-1b, R-2, T-0, T-1, T-2 of tests\fixtures\v164\enumgen) and V-3 compares the verb's output with the harness-written GenEnums.pas: they need dcc / a compiled helper exe and are skipped (see skipped.lst, TWINNED.txt). Fixture tests\fixtures\v164\enumgen is copied into a scratch folder; the verb is a SPAWNED engine. Category t3s3.</remarks>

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
  DLT.Process;



procedure TDLT3s3EnumgenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s3enumgen');
  try
    Fx.CopyFixture('tests\fixtures\v164\enumgen', 'fix');
    var GenOut: string:= Fx.P('cli\Orm3Enums.pas');
    TDirectory.CreateDirectory(Fx.P('cli'));
    var O3: TDLProcResult:= TT3.Go(Fx, ['repo', 'enum-gen', '--in', Fx.P('fix\candidates.json'), '--legacy', Fx.P('fix\Legacy.pas'), '--output', GenOut]);
    FRec.Add('V-1 exit 0, the unit and its Tests unit are written', (O3.ExitCode = 0) and TFile.Exists(GenOut) and TFile.Exists(GenOut.Replace('.pas', 'Tests.pas')), '(rc ' + IntToStr(O3.ExitCode) + ') ' + O3.Both);
    FRec.Add('V-2 the report names TTktVerd as skipped and the out-of-set Z=1', C4Rx(O3.Both, 'skipped FIELD:VERDICT') and C4Rx(O3.Both, 'OUT OF SET.*Z=1'), O3.Both);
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
  TC4Registry.Add('T1EnumgenCheck', ['V-1 exit 0, the unit and its Tests unit are written',
    'V-2 the report names TTktVerd as skipped and the out-of-set Z=1', 'V-4 an input that is not enum-candidates/1 is exit 1']);
  TDUnitX.RegisterTestFixture(TDLT3s3EnumgenTest);

end.