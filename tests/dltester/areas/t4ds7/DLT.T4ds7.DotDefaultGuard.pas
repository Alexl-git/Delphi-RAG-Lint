unit DLT.T4ds7.DotDefaultGuard;

/// <summary>Twin of run_v167_dot_default_guard.ps1: the last step of the Graphviz dot.exe walk is the installer default %ProgramFiles%\Graphviz\bin\dot.exe, never a developer machine's own folder: no shipped unit carries the developer path, and with no dot anywhere the site verb fails naming the %ProgramFiles% candidate and not the dev path.</summary>
/// <remarks>The runner takes one of two B1 branches by whether Graphviz is installed in %ProgramFiles%: 4 checks here (no Graphviz), 3 on a machine with it; the ids of the branch not taken pass as SKIP (SKIP-ONLY). Engine runs with a private APPDATA, DRAGLINT_DOT unset and PATH = System32 (environment saved and restored around the call). Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_dot_default_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7DotDefaultGuardTest = class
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
    procedure T1DotDefaultGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  Winapi.Windows;

function SetEnv(const pName, pValue: string; pClear: Boolean): string;  // dl:ok boolean-flag-parameter@9713 -- REVIEWED 2026-12-06 DTEST4D: mirrors the runner own set-or-clear switch
begin
  Result:= GetEnvironmentVariable(pName);
  if pClear then
    SetEnvironmentVariable(PChar(pName), nil)
  else
    SetEnvironmentVariable(PChar(pName), PChar(pValue));
end;

procedure TDLT4ds7DotDefaultGuardTest.SetupFixture;
const
  CDevPath = 'C:\Projects\GraphWiz';  // dl-hyg:ok the developer path whose ABSENCE from the shipped sources and the engine output the runner checks; nothing is read or written there  // dl:ok hardcoded-absolute-path@806f -- REVIEWED 2026-12-06 DTEST4D: path copied from the runner: a control input or a tool location, never created or written
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7dotdef');
  try
    // S1: the shipped source
    var Hits: string:= '';
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('src'), '*.pas', TSearchOption.soAllDirectories) do
      if TFile.ReadAllText(F, TEncoding.ANSI).Contains(CDevPath) then
        Hits:= Hits + F + ' ';
    FRec.Add('S1 no src\**\*.pas carries the developer Graphviz path', Hits = '', Hits);
    // the isolated engine run: private APPDATA, DRAGLINT_DOT unset, PATH = System32
    var AppData: string:= Fx.P('appdata');
    var Out: string:= Fx.P('site');
    TDirectory.CreateDirectory(AppData);
    TDirectory.CreateDirectory(Out);
    var Db: string:= Fx.P('empty.sqlite');
    TFile.WriteAllBytes(Db, nil);
    var Sys32: string:= GetEnvironmentVariable('SystemRoot') + '\System32';
    var OldDot: string:= SetEnv('DRAGLINT_DOT', '', True);
    var OldApp: string:= SetEnv('APPDATA', AppData, False);
    var OldPath: string:= SetEnv('PATH', Sys32, False);
    var R: TDLProcResult;
    try
      R:= TT3.Go(Fx, ['site', '--db', Db, '--output', Out], False, 120000);  // dl:ok large-magic-number@a917, magic-literal@a917 -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
    finally
      if OldPath <> '' then SetEnv('PATH', OldPath, False);
      if OldApp <> '' then SetEnv('APPDATA', OldApp, False);
      if OldDot <> '' then SetEnv('DRAGLINT_DOT', OldDot, False);
    end;
    var Text: string:= R.StdOut + #10 + R.StdErr;
    var NeedDot: Boolean:= Text.Contains('the charts need Graphviz dot.exe');
    var Want: string:= GetEnvironmentVariable('ProgramFiles') + '\Graphviz\bin\dot.exe';
    if TFile.Exists(Want) then
    begin
      FRec.Add('B1 Graphviz installed -> site takes it (no dot error)', (R.ExitCode <> -1) and not NeedDot, 'exit=' + IntToStr(R.ExitCode) + ' ' + Text.Trim);
      FRec.Add('B1 no dot anywhere -> site refuses with the dot error', True, 'SKIP: Graphviz is installed on this machine (the runner takes its other branch too)');
      FRec.Add('B1 the error names the Graphviz default install', True, 'SKIP: Graphviz is installed on this machine');
    end
    else
    begin
      FRec.Add('B1 Graphviz installed -> site takes it (no dot error)', True, 'SKIP: no Graphviz on this machine');
      FRec.Add('B1 no dot anywhere -> site refuses with the dot error', (R.ExitCode <> 0) and NeedDot, 'exit=' + IntToStr(R.ExitCode) + ' text=' + Text.Trim);
      FRec.Add('B1 the error names the Graphviz default install', Text.ToLower.Contains(Want.ToLower), Text.Trim);
    end;
    FRec.Add('B1 the output does not name the developer Graphviz path', not Text.ToLower.Contains(CDevPath.ToLower), Text.Trim);
  finally
    Fx.Free;
  end;
end;


procedure TDLT4ds7DotDefaultGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7DotDefaultGuardTest.T1DotDefaultGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DotDefaultGuardCheck', [
    'S1 no src\**\*.pas carries the developer Graphviz path',
    'B1 Graphviz installed -> site takes it (no dot error)',
    'B1 no dot anywhere -> site refuses with the dot error',
    'B1 the error names the Graphviz default install',
    'B1 the output does not name the developer Graphviz path']);
  TDUnitX.RegisterTestFixture(TDLT4ds7DotDefaultGuardTest);

end.