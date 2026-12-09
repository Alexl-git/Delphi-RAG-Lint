unit DLT.T4e4.PpTraceEnv;

/// <summary>Twin of run_pp_trace_env.ps1 (151 PP): DRAGLINT_PP_TRACE has one reader used by the IF evaluator and the directive lint rules; '' = off, 1 / true / yes (any case) = a flag (trace to %TEMP%\drag-lint-pp-trace.log plus one stderr NOTE), anything else = a file path.</summary>
/// <remarks>9 runner checks -> 9 tests: the flag arm (values '1' and 'TRUE', 3 checks each), the path arm (2) and the off arm (1). The runner's ids repeat for the two flag values; the twin prefixes them "[1]" / "[TRUE]". Each arm runs index + lint-all in its own scratch cwd with TEMP and TMP of the TEST PROCESS pointed at a scratch folder for the two child runs only (restored in a finally), so the engine's %TEMP% log never lands in the real TEMP. The engine is a SPAWNED engine (TT3.Exe). Category t4e4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_pp_trace_env.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e4')]
  TDLT4e4PpTraceEnvTest = class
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
    procedure T1PpTraceEnvCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLT.T3s1.Common,  // dl:ok uses-global-census@6464 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.Process,
  DLT.T4e4.Common,
  Winapi.Windows;


type
  /// <summary>What one arm left behind (the runner's Run-Arm result).</summary>
  TArm = record
    CwdFiles: TArray<string>;
    HasTempLog: Boolean;
    TempLog: string;
    PathText: string;
    Stderr: string;
  end;

const
  FLAG_VALUES: array[0..1] of string = ('1', 'TRUE');
  ID_FLAG_A = '%s no file named ''%s'' in cwd';
  ID_FLAG_B = '[%s] TEMP log has an IF line (index) and a pp-directives line (lint-all)';
  ID_FLAG_C = '[%s] a stderr NOTE names the log';
  ID_PATH_A = 'path: trace file has an IF line and a pp-directives line';
  ID_PATH_B = 'path: no TEMP log, no NOTE';
  ID_OFF = 'off: no TEMP log, no trace file in cwd';

function FlagA(const pV: string): string;
begin
  Result:= Format(ID_FLAG_A, ['[' + pV + ']', pV]);
end;

/// <summary>Runs index and lint-all for one arm with DRAGLINT_PP_TRACE and TEMP set for the children only.</summary>
function RunArm(pFx: TC4Fx; const pProj, pName, pValue, pPathFile: string): TArm;
begin
  var Cwd: string:= pFx.P('cwd-' + pName);
  var Tmp: string:= pFx.P('tmp-' + pName);
  TDirectory.CreateDirectory(Cwd);
  TDirectory.CreateDirectory(Tmp);
  var Db: string:= TPath.Combine(Cwd, 'p.sqlite');
  var SavedTemp: string:= GetEnvironmentVariable('TEMP');  // dl-hyg:ok saves the process TEMP so the twin can redirect it into its own tmp- dir and restore it
  var SavedTmp: string:= GetEnvironmentVariable('TMP');  // dl-hyg:ok saves the process TMP (restored after the run)
  SetEnvironmentVariable('TEMP', PChar(Tmp));
  SetEnvironmentVariable('TMP', PChar(Tmp));
  if pValue <> '' then
    SetEnvironmentVariable('DRAGLINT_PP_TRACE', PChar(pValue))
  else
    SetEnvironmentVariable('DRAGLINT_PP_TRACE', nil);
  try
    var R1: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', '--project', pProj, '--db', Db], Cwd, T4E4_CHILD_TIMEOUT_MS);
    var R2: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint-all', '--db', Db, '--project', pProj, '--rule', 'ifdef-undefined-symbol', '--json'], Cwd, T4E4_CHILD_TIMEOUT_MS);
    Result.Stderr:= R1.StdErr + R2.StdErr;
  finally
    SetEnvironmentVariable('DRAGLINT_PP_TRACE', nil);
    SetEnvironmentVariable('TEMP', PChar(SavedTemp));
    SetEnvironmentVariable('TMP', PChar(SavedTmp));
  end;
  Result.CwdFiles:= nil;
  for var F: string in TDirectory.GetFiles(Cwd) do
    Result.CwdFiles:= Result.CwdFiles + [ExtractFileName(F)];
  var Log: string:= TPath.Combine(Tmp, 'drag-lint-pp-trace.log');
  Result.HasTempLog:= TFile.Exists(Log);
  Result.TempLog:= (if Result.HasTempLog then TFile.ReadAllText(Log) else '');
  Result.PathText:= (if (pPathFile <> '') and TFile.Exists(pPathFile) then TFile.ReadAllText(pPathFile) else '');
end;

function HasBoth(const pText: string): Boolean;
begin
  Result:= (pText <> '') and ContainsText(pText, 'pp-directives: ') and ContainsText(pText, 'NOWHERE_A');
end;

procedure TDLT4e4PpTraceEnvTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4e4pptraceenv');
  try
    Fx.Put('P.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'    <PropertyGroup><MainSource>P.dpr</MainSource></PropertyGroup>'#10 +
      '    <ItemGroup><DCCReference Include="U.pas"/></ItemGroup>'#10'    <ProjectExtensions><BorlandProject><Platforms>'#10 +
      '        <Platform value="Win64">True</Platform>'#10'    </Platforms></BorlandProject></ProjectExtensions>'#10'</Project>'#10);
    Fx.Put('P.dpr', TT4.L(['program P;', 'uses U in ''U.pas'';', 'begin', 'end.']));
    Fx.Put('U.pas', TT4.L(['unit U;', '', 'interface', '', '{$IF Defined(NOWHERE_A) and (CompilerVersion > 20)}', 'const A = 1;', '{$ENDIF}',
      '{$IFDEF NOWHERE_B}', 'const B = 2;', '{$ENDIF}', '', 'implementation', '', 'end.']));
    var Proj: string:= Fx.P('P.dproj');
    for var V: string in FLAG_VALUES do
    begin
      var Arm: TArm:= RunArm(Fx, Proj, 'flag' + V, V, '');
      FRec.Add(FlagA(V), not TT4.Has(Arm.CwdFiles, V), 'cwd=' + string.Join(',', Arm.CwdFiles));
      FRec.Add(Format(ID_FLAG_B, [V]), HasBoth(Arm.TempLog), 'TEMP log: ' + Arm.TempLog);
      FRec.Add(Format(ID_FLAG_C, [V]), C4Rx(Arm.Stderr, 'NOTE: DRAGLINT_PP_TRACE') and C4Rx(Arm.Stderr, 'drag-lint-pp-trace\.log'), Arm.Stderr);
    end;
    var PathFile: string:= Fx.P('mytrace.tsv');
    var PathArm: TArm:= RunArm(Fx, Proj, 'path', PathFile, PathFile);
    FRec.Add(ID_PATH_A, HasBoth(PathArm.PathText), 'trace file: ' + PathArm.PathText);
    FRec.Add(ID_PATH_B, (not PathArm.HasTempLog) and not C4Rx(PathArm.Stderr, 'NOTE: DRAGLINT_PP_TRACE'), PathArm.Stderr);
    var Off: TArm:= RunArm(Fx, Proj, 'off', '', '');
    var Traced: Integer:= 0;
    for var F: string in Off.CwdFiles do
      if ContainsText(F, 'trace') and not SameText(F, 'stderr.txt') then
        Inc(Traced);
    FRec.Add(ID_OFF, (not Off.HasTempLog) and (Traced = 0), 'cwd=' + string.Join(',', Off.CwdFiles));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e4PpTraceEnvTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e4PpTraceEnvTest.T1PpTraceEnvCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [];
  for var V: string in FLAG_VALUES do
    Result:= Result + [FlagA(V), Format(ID_FLAG_B, [V]), Format(ID_FLAG_C, [V])];
  Result:= Result + [ID_PATH_A, ID_PATH_B, ID_OFF];
end;

initialization
  TC4Registry.Add('T1PpTraceEnvCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e4PpTraceEnvTest);

end.