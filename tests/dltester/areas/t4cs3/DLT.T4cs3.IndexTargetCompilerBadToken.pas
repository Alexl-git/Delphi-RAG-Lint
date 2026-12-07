unit DLT.T4cs3.IndexTargetCompilerBadToken;

/// <summary>Twin of run_index_target_compiler_bad_token.ps1: `index --target-compiler <token>` refuses a version token it cannot resolve with exit 2 (as lint / lint-all / rules always did): 99 gives exit 2, the refusal on stderr and no database; controls: 12 exits 0, and `auto` on a .dpr with no ProjectVersion exits 0 (an unmappable auto stays silent).</summary>
/// <remarks>3 runner checks -> 3 tests, 1:1 (ids = the runner Check names). Three spawned hermetic engine calls with --rule-cache-warm off. Category t4cs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_target_compiler_bad_token.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs3')]
  TDLT4cs3IndexTargetCompilerBadTokenTest = class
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
    procedure T1IndexTargetCompilerBadTokenCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T4cs3.Common;

const
  ID_BAD = '1. --target-compiler 99: exit 2, refused, no database made';
  ID_12 = '2. CONTROL: --target-compiler 12: exit 0';
  ID_AUTO = '3. CONTROL: --target-compiler auto on a .dpr: exit 0';

/// <summary>Runs `index --project` with one --target-compiler token.</summary>
function RunTok(pFx: TC4Fx; const pDpr, pTok, pDb: string): TDLProcResult;
begin
  Result:= TT4cs3.Eng(pFx, ['index', '--project', pDpr, '--db', pDb, '--rule-cache-warm', 'off', '--target-compiler', pTok]);
end;


procedure TDLT4cs3IndexTargetCompilerBadTokenTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs3tcbad');
  try
    TFile.WriteAllText(Fx.P('Tc.dpr'), 'program Tc;'#13#10#13#10'uses'#13#10'  UTc in ''UTc.pas'';'#13#10#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('UTc.pas'), TT4cs3.TinyUnit('UTc'), TEncoding.ASCII);
    var Dpr: string:= Fx.P('Tc.dpr');
    var Bad: string:= Fx.P('bad.sqlite');
    var R: TDLProcResult:= RunTok(Fx, Dpr, '99', Bad);
    FRec.Add(ID_BAD, (R.ExitCode = 2) and TT4cs3.Rx(R.Both, 'drag-lint: ') and not TFile.Exists(Bad), 'exit=' + IntToStr(R.ExitCode) + ' out=' + Trim(R.Both));
    R:= RunTok(Fx, Dpr, '12', Fx.P('ok12.sqlite'));
    FRec.Add(ID_12, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    R:= RunTok(Fx, Dpr, 'auto', Fx.P('auto.sqlite'));
    FRec.Add(ID_AUTO, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs3IndexTargetCompilerBadTokenTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs3IndexTargetCompilerBadTokenTest.T1IndexTargetCompilerBadTokenCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexTargetCompilerBadTokenCheck', [
    ID_BAD,
    ID_12,
    ID_AUTO]);
  TDUnitX.RegisterTestFixture(TDLT4cs3IndexTargetCompilerBadTokenTest);

end.