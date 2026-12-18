unit DLT.T170l.V166Gh31;

/// <summary>Twin of run_v166_GH31.ps1 (GH #31, 1.66): query verbs (query find-callers, wiring, outline, usages, context ...) print no "no drag-lint.json found"
/// lint warning, while index, lint and lint-all keep it (positive controls). Runs a COPY of the engine (exe + dlls) with no manifest beside it, APPDATA
/// pointing at an empty folder and DRAGLINT_MANIFEST cleared.</summary>
/// <remarks>All 10 checks of the runner, one test case each (the ids are the runner's messages; the runner prints the find-callers label twice, the twin
/// numbers the second). Only a scratch folder is written. Category t170l.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v166_GH31.ps1 twin.</summary>
  [TestFixture]
  [Category('t170l')]
  TDLT170lV166Gh31Test = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V166Gh31Check(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CWarn = 'no drag-lint\.json found';
  CUnit = 'unit UA;'#10#10'interface'#10#10'procedure PA;'#10#10'implementation'#10#10'procedure PA;'#10'begin'#10'end;'#10#10'end.'#10;

/// <summary>Runs the bare engine copy with APPDATA at an empty folder and no DRAGLINT_MANIFEST (the runner's Invoke-Bare).</summary>
function RunBare(const pExe, pWork, pAppData: string; const pArgs: array of string): TDLProcResult;
begin
  var OldApp: string:= GetEnvironmentVariable('APPDATA');
  var OldMan: string:= GetEnvironmentVariable('DRAGLINT_MANIFEST');
  SetEnvironmentVariable('APPDATA', PChar(pAppData));
  SetEnvironmentVariable('DRAGLINT_MANIFEST', nil);
  try
    Result:= TDLProcess.Run(pExe, pArgs, pWork, CTimeoutMs);
  finally
    SetEnvironmentVariable('APPDATA', PChar(OldApp));
    if OldMan <> '' then
      SetEnvironmentVariable('DRAGLINT_MANIFEST', PChar(OldMan));
  end;
end;

procedure TDLT170lV166Gh31Test.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1V166Gh31Check');
  var Work: string:= TDLWorkDir.New('gh31');
  try
    var EngDir: string:= TPath.Combine(Work, 'engine');
    var AppData: string:= TPath.Combine(Work, 'appdata');
    var Src: string:= TPath.Combine(Work, 'src');
    TDirectory.CreateDirectory(EngDir);
    TDirectory.CreateDirectory(AppData);
    TDirectory.CreateDirectory(Src);
    var Real: string:= TT3.Exe;
    for var F: string in TDirectory.GetFiles(ExtractFilePath(Real)) do
    begin
      var Ext: string:= LowerCase(ExtractFileExt(F));
      if (Ext = '.exe') or (Ext = '.dll') then
        TFile.Copy(F, TPath.Combine(EngDir, ExtractFileName(F)), True);
    end;
    var Exe: string:= TPath.Combine(EngDir, 'drag-lint.exe');
    var Db: string:= TPath.Combine(Work, 'fx.sqlite');
    var UaPath: string:= TPath.Combine(Src, 'UA.pas');
    TDLWorkDir.WriteAsciiCrlf(UaPath, CUnit);
    var R: TDLProcResult:= RunBare(Exe, Work, AppData, ['index', Src, '--db', Db]);
    FRec.Add('control: index keeps the warning', (R.ExitCode = 0) and TRegEx.IsMatch(R.StdErr, CWarn), R.StdErr);
    var Qs: TArray<TArray<string>>:= [['query', 'find-callers', '--name', 'PA'], ['query', 'find-callers', '--name', 'PA', '--resolved'],
      ['wiring', '--qname', 'UA.PA'], ['query', '--name', 'PA'], ['outline', '--in', UaPath], ['usages', '--name', 'PA'], ['context', '--task', 'modify UA.PA']];
    var Seen: Integer:= 0;
    for var Q: TArray<string> in Qs do
    begin
      R:= RunBare(Exe, Work, AppData, Q + ['--db', Db]);
      var Base: string:= Q[0] + ' ' + Q[1] + ': no manifest warning';
      if Base = 'query find-callers: no manifest warning' then
        Inc(Seen);
      var Id: string:= (if (Base = 'query find-callers: no manifest warning') and (Seen > 1) then Base + ' (2)' else Base);
      FRec.Add(Id, not TRegEx.IsMatch(R.StdErr, CWarn), R.StdErr);
    end;
    R:= RunBare(Exe, Work, AppData, ['lint', UaPath, '--db', Db]);
    FRec.Add('control: lint keeps the warning', TRegEx.IsMatch(R.StdErr, CWarn), R.StdErr);
    R:= RunBare(Exe, Work, AppData, ['lint-all', '--db', Db]);
    FRec.Add('control: lint-all keeps the warning', TRegEx.IsMatch(R.StdErr, CWarn), R.StdErr);
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170lV166Gh31Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170lV166Gh31Test.T1V166Gh31Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V166Gh31Check', ['control: index keeps the warning', 'query find-callers: no manifest warning', 'query find-callers: no manifest warning (2)',
    'wiring --qname: no manifest warning', 'query --name: no manifest warning', 'outline --in: no manifest warning', 'usages --name: no manifest warning',
    'context --task: no manifest warning', 'control: lint keeps the warning', 'control: lint-all keeps the warning']);
  TDUnitX.RegisterTestFixture(TDLT170lV166Gh31Test);

end.