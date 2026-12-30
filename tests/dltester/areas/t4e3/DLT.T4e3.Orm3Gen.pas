unit DLT.T4e3.Orm3Gen;

/// <summary>Shared steps of the ORM3 lookup-generator twins (run_fieldrepo_lookup_orm3_compile / _cache): emit the generated units from
/// LookupOrm3Tests.exe, lay them out as the ORM3 test projects expect, msbuild a test project under the dcc gate.</summary>
/// <remarks>The ORM3 trees are read, never written; everything is built in the caller's scratch folder. Every compile goes through
/// DLT.T4e.Dcc (machine-wide gate, max 3 dcc). Category t4e3.</remarks>

interface

uses
  DLT.Process;

const
  ORM3_ROOT = 'C:\Projects\DB\ORM3';  // dl:ok hardcoded-absolute-path@7012 -- REVIEWED 2026-12-23 LINTSWEEP24: PS24-04: the runners' own $Orm3 default (read-only source tree)

type
  /// <summary>Static helpers for the ORM3 lookup-generator twins.</summary>
  TT4e3Orm3 = class
  public
    /// <summary>Repo-relative folder of the tier3-orm3 fixture.</summary>
    /// <returns>Absolute path.</returns>
    class function Fixture: string;
    /// <summary>Runs msbuild (Win64 Debug, minimal verbosity) on a project, under the dcc gate.</summary>
    /// <param name="pDir">Folder of the project (cwd).</param>
    /// <param name="pDproj">Project file name.</param>
    /// <returns>The run; Both holds the log, BUILD_EXITCODE=n is its last line.</returns>
    class function MsBuildWin64(const pDir, pDproj: string): TDLProcResult;
    /// <summary>True when a build log says BUILD_EXITCODE=0 and shows no dcc error.</summary>
    /// <param name="pLog">Combined output.</param>
    /// <returns>Verdict.</returns>
    class function LogOk(const pLog: string): Boolean;
    /// <summary>Copies the tracked DLLs of this checkout next to a test exe (the runners' DLL loop).</summary>
    /// <param name="pExe">The exe.</param>
    class procedure StageDlls(const pExe: string);
    /// <summary>Lays out the generated units and the fixture projects as the ORM3 test projects expect.</summary>
    /// <param name="pWork">Scratch folder holding gen\ (the --emit output).</param>
    /// <param name="pClient">True also prepares the CLIENT half.</param>
    /// <returns>Folder of the server test project (SERVER\Tests\DLLookupCache).</returns>
    class function Layout(const pWork: string; pClient: Boolean): string;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Compiler,
  DLT.Companions,
  DLT.Paths,
  DLT.T4e.Dcc;  // dl:unit DLT.T4e.Dcc accepted

class function TT4e3Orm3.Fixture: string;
begin
  Result:= TDLPaths.Repo('tests\fieldrepo\fixtures\lookupsrc\tier3-orm3');
end;

class function TT4e3Orm3.MsBuildWin64(const pDir, pDproj: string): TDLProcResult;
begin
  var Bat: string:= TPath.Combine(pDir, 't4e3_msb_' + TPath.GetFileNameWithoutExtension(pDproj) + '.bat');
  TFile.WriteAllText(Bat, '@echo off'#13#10 + StudioCall + #13#10'cd /D "' + pDir + '"'#13#10 +
    'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal ' + pDproj + #13#10'echo BUILD_EXITCODE=%errorlevel%'#13#10, TEncoding.ASCII);
  Result:= TT4eDcc.GatedRun('cmd.exe', ['/c', Bat], pDir, T4E_BUILD_TIMEOUT_MS);
end;

class function TT4e3Orm3.LogOk(const pLog: string): Boolean;
begin
  Result:= pLog.Contains('BUILD_EXITCODE=0') and not TRegEx.IsMatch(pLog, '\[dcc\w*\] Error|: error ');
end;

class procedure TT4e3Orm3.StageDlls(const pExe: string);
begin
  var Dir: string:= TDLPaths.Repo('third_party\dll-win64');
  if not TFile.Exists(TPath.Combine(Dir, 'sqlite3.dll')) then
    Exit;
  for var N: string in ['sqlite3.dll', 'tree-sitter.dll', 'tree-sitter-delphi13.dll', 'tree-sitter-dfm.dll'] do
    TDLCompanions.CopyShared(TPath.Combine(Dir, N), TPath.Combine(TPath.GetDirectoryName(pExe), N));
end;

procedure CopyFlat(const pFrom, pTo: string);
begin
  TDirectory.CreateDirectory(pTo);
  for var F: string in TDirectory.GetFiles(pFrom) do
    TFile.Copy(F, TPath.Combine(pTo, TPath.GetFileName(F)), True);
end;

procedure PatchText(const pFile, pFrom, pTo: string);
begin
  TFile.WriteAllText(pFile, TFile.ReadAllText(pFile).Replace(pFrom, pTo), TEncoding.ASCII);
end;

class function TT4e3Orm3.Layout(const pWork: string; pClient: Boolean): string;
begin
  var Fx: string:= Fixture;
  Result:= TPath.Combine(pWork, 'SERVER\Tests\DLLookupCache');
  TDirectory.CreateDirectory(Result);
  CopyFlat(TPath.Combine(pWork, 'gen\SERVER'), TPath.Combine(pWork, 'SERVER'));
  TFile.Copy(TPath.Combine(ORM3_ROOT, 'SERVER\uDatasetsDef.pas'), TPath.Combine(pWork, 'SERVER\uDatasetsDef.pas'), True);
  for var N: string in ['DLLookupCacheTests.dpr', 'DLLookupCacheTests.dproj'] do
    TFile.Copy(TPath.Combine(Fx, 'tests\' + N), TPath.Combine(Result, N), True);
  PatchText(TPath.Combine(Result, 'DLLookupCacheTests.dproj'), '..\..\..\COMMON', ORM3_ROOT + '\COMMON');
  if not pClient then
    Exit;
  var Cl: string:= TPath.Combine(pWork, 'CLIENT\Tests\DLLookupLayer');
  TDirectory.CreateDirectory(Cl);
  CopyFlat(TPath.Combine(pWork, 'gen\CLIENT'), TPath.Combine(pWork, 'CLIENT'));
  for var N: string in ['DLLookupLayerTests.dpr', 'DLLookupLayerTests.dproj'] do
    TFile.Copy(TPath.Combine(Fx, 'tests\' + N), TPath.Combine(Cl, N), True);
  PatchText(TPath.Combine(Cl, 'DLLookupLayerTests.dproj'), '<DCC_UnitSearchPath>..\..;', '<DCC_UnitSearchPath>..\..;' + ORM3_ROOT + '\CLIENT;');
end;

end.
