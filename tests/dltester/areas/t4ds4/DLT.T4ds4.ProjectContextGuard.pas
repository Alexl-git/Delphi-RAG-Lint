unit DLT.T4ds4.ProjectContextGuard;

/// <summary>Twin of run_project_context_guard.ps1: `project-context` writes &lt;base&gt;.dlcontext.json from a copy of src\cli\drag-lint.dproj (schema 1, no BOM, DEBUG / WIN64 defines follow config and platform), --check is fresh / stale / missing with the right exit code, --out writes elsewhere, a .dpr without .dproj exits 2 with the setup hint and with --platform and --config writes from built-ins.</summary>
/// <remarks>18 runner checks -> 18 tests, 1:1 (ids = the runner's Check names). Everything lives in the scratch folder; the real .dproj is only copied. Every engine call is a spawned engine, output = stdout + stderr. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_project_context_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4ProjectContextGuardTest = class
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
    procedure T1CtxCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..17] of string = (
    'write exits 0',
    'context file exists',
    'no BOM',
    'schema 1',
    'Debug has DEBUG (positive control)',
    'Win64 has WIN64',
    '--check fresh exits 0',
    '--check --json prints the context',
    '--check with another config is stale (exit 1)',
    'Release lacks DEBUG',
    'Release has RELEASE',
    'Win32 lacks WIN64',
    'touched .dproj -> stale exit 1 with reason',
    '--out writes elsewhere',
    'missing file -> exit 1 saying missing',
    '.dpr without .dproj exits 2 with hint',
    '.dpr with --platform/--config writes',
    '.dpr context never stale');

/// <summary>The runner's Defines: the lower-cased "defines" array of a context file as ",a,b,".</summary>
function Defines(const pFile: string): string;
begin
  Result:= ',';
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pFile, TEncoding.UTF8));
  try
    var A: TJSONValue:= (if J = nil then nil else J.FindValue('defines'));
    if A is TJSONArray then
      for var V: TJSONValue in TJSONArray(A) do
        Result:= Result + V.Value.ToLower + ',';
  finally
    J.Free;
  end;
end;

procedure TDLT4ds4ProjectContextGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4pctx');
  try
    var Dproj: string:= Fx.P('App.dproj');
    var Ctx: string:= Fx.P('App.dlcontext.json');
    TFile.Copy(TDLPaths.Repo('src\cli\drag-lint.dproj'), Dproj);
    var R: TDLProcResult:= TT3.Go(Fx, ['project-context', '--project', Dproj, '--platform', 'Win64', '--config', 'Debug']);
    FRec.Add(IDS[0], R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add(IDS[1], TFile.Exists(Ctx), '');
    var Bytes: TBytes:= (if TFile.Exists(Ctx) then TFile.ReadAllBytes(Ctx) else nil);
    FRec.Add(IDS[2], (Length(Bytes) > 0) and (Bytes[0] = Ord('{')), '');
    var Json: TJSONValue:= (if Length(Bytes) > 0 then TJSONObject.ParseJSONValue(TFile.ReadAllText(Ctx, TEncoding.UTF8)) else nil);
    try
      FRec.Add(IDS[3], (Json <> nil) and (Json.FindValue('schema') <> nil) and (Json.FindValue('schema').Value = '1'), '');
    finally
      Json.Free;
    end;
    FRec.Add(IDS[4], Defines(Ctx).Contains(',debug,'), '');
    FRec.Add(IDS[5], Defines(Ctx).Contains(',win64,'), '');
    R:= TT3.Go(Fx, ['project-context', '--project', Dproj, '--platform', 'Win64', '--config', 'Debug', '--check']);
    FRec.Add(IDS[6], R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['project-context', '--project', Dproj, '--platform', 'Win64', '--config', 'Debug', '--check', '--json']);
    FRec.Add(IDS[7], (R.ExitCode = 0) and TT4s4.Rx(R.Both, '"schema"'), 'exit=' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['project-context', '--project', Dproj, '--platform', 'Win64', '--config', 'Release', '--check']);
    FRec.Add(IDS[8], (R.ExitCode = 1) and TT4s4.Rx(R.Both, 'stale'), 'exit=' + IntToStr(R.ExitCode));
    TT3.Go(Fx, ['project-context', '--project', Dproj, '--platform', 'Win64', '--config', 'Release']);
    FRec.Add(IDS[9], not Defines(Ctx).Contains(',debug,'), '');
    FRec.Add(IDS[10], Defines(Ctx).Contains(',release,'), '');
    TT3.Go(Fx, ['project-context', '--project', Dproj, '--platform', 'Win32', '--config', 'Debug']);
    FRec.Add(IDS[11], not Defines(Ctx).Contains(',win64,'), '');
    TFile.AppendAllText(Dproj, ' ' + sLineBreak);
    R:= TT3.Go(Fx, ['project-context', '--project', Dproj, '--check']);
    FRec.Add(IDS[12], (R.ExitCode = 1) and TT4s4.Rx(R.Both, 'stale'), 'exit=' + IntToStr(R.ExitCode));
    var Out2: string:= Fx.P('other.json');
    R:= TT3.Go(Fx, ['project-context', '--project', Dproj, '--out', Out2]);
    FRec.Add(IDS[13], (R.ExitCode = 0) and TFile.Exists(Out2), 'exit=' + IntToStr(R.ExitCode));
    TFile.Delete(Ctx);
    R:= TT3.Go(Fx, ['project-context', '--project', Dproj, '--check']);
    FRec.Add(IDS[14], (R.ExitCode = 1) and TT4s4.Rx(R.Both, 'missing'), 'exit=' + IntToStr(R.ExitCode));
    var Dpr: string:= Fx.P('Solo.dpr');
    TFile.WriteAllText(Dpr, 'program Solo; begin end.' + sLineBreak);
    R:= TT3.Go(Fx, ['project-context', '--project', Dpr]);
    FRec.Add(IDS[15], (R.ExitCode = 2) and TT4s4.Rx(R.Both, 'no \.dproj: run dl-project-setup\.exe'), 'exit=' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['project-context', '--project', Dpr, '--platform', 'Win64', '--config', 'Debug']);
    FRec.Add(IDS[16], (R.ExitCode = 0) and TFile.Exists(Fx.P('Solo.dlcontext.json')), 'exit=' + IntToStr(R.ExitCode));
    R:= TT3.Go(Fx, ['project-context', '--project', Dpr, '--platform', 'Win64', '--config', 'Debug', '--check']);
    FRec.Add(IDS[17], R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4ProjectContextGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4ProjectContextGuardTest.T1CtxCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CtxCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4ProjectContextGuardTest);

end.
