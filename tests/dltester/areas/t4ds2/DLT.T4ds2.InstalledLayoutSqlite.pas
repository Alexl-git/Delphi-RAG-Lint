unit DLT.T4ds2.InstalledLayoutSqlite;

/// <summary>Twin of run_installed_layout_sqlite.ps1: the engine must work with ONLY what the installer ships (drag-lint.exe, tree-sitter*.dll, sqlite3.dll). The engine loads sqlite3.dll dynamically; on a clean VM `info` once said FTS5=False and `index` died with "-314 Cannot load vendor library". Run from a fresh folder with PATH stripped of every directory holding a sqlite3.dll: with sqlite3.dll `info` reports FTS5=True, `index` exits 0 and `query` finds the indexed symbol; the positive control, the same copy WITHOUT sqlite3.dll, shows FTS5=False and a failing index, so the guard can fail.</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner's Check names). The two layouts are copies of the lane engine's drag-lint.exe, tree-sitter*.dll and (first one only) sqlite3.dll under the scratch folder, spawned by path with a PATH stripped of sqlite3.dll folders for those calls only (restored in a finally). Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_installed_layout_sqlite.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2InstalledLayoutSqliteTest = class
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
    procedure T1SqliteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

const
  ID_INFO = 'with sqlite3.dll: info reports FTS5=True';
  ID_INDEX = 'with sqlite3.dll: index exits 0';
  ID_QUERY = 'with sqlite3.dll: query finds the indexed symbol';
  ID_C_INFO = 'CONTROL without sqlite3.dll: info names the missing file';
  ID_C_INDEX = 'CONTROL without sqlite3.dll: index fails';
  PROBE_SRC = 'unit SqliteProbeUnit;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TSqliteProbeWidget = class'#13#10'  public'#13#10'    procedure Spin;'#13#10 +
    '  end;'#13#10#13#10'implementation'#13#10#13#10'procedure TSqliteProbeWidget.Spin;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;

/// <summary>The runner's cleanPath: the current PATH without any directory that holds a sqlite3.dll.</summary>
function CleanPath(const pPath: string): string;
begin
  Result:= '';
  for var D: string in pPath.Split([';']) do
    if (D <> '') and not TFile.Exists(TPath.Combine(D, 'sqlite3.dll')) then
      Result:= Result + (if Result = '' then '' else ';') + D;
end;

/// <summary>The runner's New-Layout: drag-lint.exe, tree-sitter*.dll, optionally sqlite3.dll, and src\SqliteProbeUnit.pas.</summary>
procedure NewLayout(const pEngineDir, pRoot: string; pWithSqlite: Boolean);  // dl:ok boolean-flag-parameter@dc9e -- REVIEWED 2026-12-06 DTEST4D: mirrors the runner New-Layout switch that builds the layout with and without sqlite3.dll
begin
  TDirectory.CreateDirectory(TPath.Combine(pRoot, 'src'));
  TFile.Copy(TPath.Combine(pEngineDir, 'drag-lint.exe'), TPath.Combine(pRoot, 'drag-lint.exe'), True);
  for var F: string in TDirectory.GetFiles(pEngineDir, 'tree-sitter*.dll') do
    TFile.Copy(F, TPath.Combine(pRoot, ExtractFileName(F)), True);
  if pWithSqlite then
    TFile.Copy(TPath.Combine(pEngineDir, 'sqlite3.dll'), TPath.Combine(pRoot, 'sqlite3.dll'), True);
  TFile.WriteAllText(TPath.Combine(pRoot, 'src\SqliteProbeUnit.pas'), PROBE_SRC, TEncoding.ASCII);
end;

procedure TDLT4ds2InstalledLayoutSqliteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2sqlite');
  var OldPath: string:= GetEnvironmentVariable('PATH');
  try
    var EngineDir: string:= ExcludeTrailingPathDelimiter(ExtractFileDir(TT3.Exe));
    var WithDir: string:= Fx.P('with');
    var WithoutDir: string:= Fx.P('without');
    NewLayout(EngineDir, WithDir, True);
    NewLayout(EngineDir, WithoutDir, False);
    SetEnvironmentVariable('PATH', PChar(CleanPath(OldPath)));
    var ExeWith: string:= TPath.Combine(WithDir, 'drag-lint.exe');
    var Db: string:= TPath.Combine(WithDir, 'probe.sqlite');
    var R: TDLProcResult:= TDLProcess.Run(ExeWith, ['info'], WithDir, 120000);  // dl:ok large-magic-number@78b3, magic-literal@78b3 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(ID_INFO, R.Both.Contains('FTS5=True'), R.Both.Trim);
    R:= TDLProcess.Run(ExeWith, ['index', TPath.Combine(WithDir, 'src'), '--db', Db], WithDir, 180000);  // dl:ok large-magic-number@d077, magic-literal@d077 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(ID_INDEX, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both.Trim);
    R:= TDLProcess.Run(ExeWith, ['query', '--name', 'TSqliteProbeWidget', '--db', Db], WithDir, 120000);  // dl:ok large-magic-number@98b4, magic-literal@98b4 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(ID_QUERY, (R.ExitCode = 0) and R.Both.Contains('TSqliteProbeWidget'), R.Both.Trim);
    var ExeWithout: string:= TPath.Combine(WithoutDir, 'drag-lint.exe');
    R:= TDLProcess.Run(ExeWithout, ['info'], WithoutDir, 120000);  // dl:ok large-magic-number@a3c3, magic-literal@a3c3 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(ID_C_INFO, (R.ExitCode <> 0) and R.Both.Contains('sqlite3.dll is missing'), 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both.Trim);
    R:= TDLProcess.Run(ExeWithout, ['index', TPath.Combine(WithoutDir, 'src'), '--db', TPath.Combine(WithoutDir, 'probe.sqlite')], WithoutDir, 180000);  // dl:ok large-magic-number@7c43, magic-literal@7c43 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(ID_C_INDEX, R.ExitCode <> 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both.Trim);
  finally
    SetEnvironmentVariable('PATH', PChar(OldPath));
    Fx.Free;
  end;
end;

procedure TDLT4ds2InstalledLayoutSqliteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2InstalledLayoutSqliteTest.T1SqliteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SqliteCheck', [ID_INFO, ID_INDEX, ID_QUERY, ID_C_INFO, ID_C_INDEX]);
  TDUnitX.RegisterTestFixture(TDLT4ds2InstalledLayoutSqliteTest);

end.
