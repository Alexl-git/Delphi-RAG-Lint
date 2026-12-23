unit DLT.V240clibugs24a.Cli;

/// <summary>2.4 CLIBUGS24-A: (a) `query find --no-docs|--doc-contains|--doc-tag ... --unit U` returned every symbol of
/// the index because --unit was read by the parser and never applied on those paths; it now keeps only the symbols
/// whose qualified name starts with `U.`. (b) `query regions` with no --db listed the regions of EVERY database the
/// manifest names (another project's too); with neither --db nor --in it now reads only the index(es) that hold a file
/// under the current folder, and says so when none does.</summary>
/// <remarks>Fixture: units Ua / Ub, each with one undocumented routine, one documented routine ("zebra") and one
/// {$REGION}; project Pab (both units) for find, projects Pa and Pb (one unit each) for regions; a scratch manifest
/// named by --manifest (isolated, no real manifest is read). Spawned engine. Category v240clibugs24a.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The --unit filter of query find and the cwd scope of query regions.</summary>
  [TestFixture]
  [Category('v240clibugs24a')]
  TDLV240clibugs24aCliTest = class
  strict private
    FDir: string;
    FManifest: string;
  public
    /// <summary>Writes the fixture, the manifest and indexes the three projects.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>find --no-docs --unit Ua lists Ua symbols and no Ub symbol.</summary>
    [Test] procedure Find_NoDocs_Unit_KeepsOnlyThatUnit;
    /// <summary>find --doc-contains zebra --unit Ub lists only Ub.Zebra.</summary>
    [Test] procedure Find_DocContains_Unit_KeepsOnlyThatUnit;
    /// <summary>Controls: without --unit both units are listed; a unit with no match gives exit 1.</summary>
    [Test] procedure Find_Controls_UnfilteredListsAll_UnknownUnitNone;
    /// <summary>regions with no --db run in folder a lists Ua only; in folder b Ub only.</summary>
    [Test] procedure Regions_NoDb_ReadsOnlyTheCwdProject;
    /// <summary>Controls: --db and --in are unchanged (they name what to read); a folder no index holds lists nothing.</summary>
    [Test] procedure Regions_Controls_ExplicitDbAndInUnchanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  PROC_MS = 180000;

/// <summary>Writes one fixture unit: a documented (zebra) and an undocumented routine, one region.</summary>
procedure WriteUnit(const pFolder, pUnit: string);
begin
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pFolder, pUnit + '.pas'),
    'unit ' + pUnit + ';'#10#10 +
    'interface'#10#10 +
    '/// <summary>zebra</summary>'#10 +
    'procedure Zebra' + pUnit + ';'#10 +
    'procedure Bare' + pUnit + ';'#10#10 +
    'implementation'#10#10 +
    '{$REGION ''R' + pUnit + '''}'#10 +
    'procedure Zebra' + pUnit + ';'#10'begin'#10'end;'#10 +
    'procedure Bare' + pUnit + ';'#10'begin'#10'end;'#10 +
    '{$ENDREGION}'#10#10'end.'#10);
end;

/// <summary>Writes a .dpr and a .dproj naming the given units.</summary>
procedure WriteProject(const pFolder, pName: string; const pUnits: TArray<string>);
begin
  var UsesParts: TArray<string>:= nil;
  var RefParts: TArray<string>:= nil;
  for var U: string in pUnits do
  begin
    UsesParts:= UsesParts + ['  ' + U + ' in ''' + U + '.pas'''];
    RefParts:= RefParts + ['<DCCReference Include="' + U + '.pas"/>'];
  end;
  var UsesText: string:= string.Join(','#10, UsesParts);
  var Refs: string:= string.Join('', RefParts);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pFolder, pName + '.dpr'),
    'program ' + pName + ';'#10#10'uses'#10 + UsesText + ';'#10#10'begin'#10'end.'#10);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pFolder, pName + '.dproj'),
    '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>' + pName +
    '.dpr</MainSource><Platform Condition="''$(Platform)''==''''">Win32</Platform></PropertyGroup><ItemGroup>' + Refs +
    '</ItemGroup></Project>'#10);
end;

/// <summary>Runs the engine; returns stdout, sets the exit code and stderr.</summary>
function Run(const pArgs: array of string; const pCwd: string; out pExit: Integer;
  out pErr: string): string;
begin
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, pCwd, PROC_MS);
  pExit:= R.ExitCode;
  pErr:= R.StdErr;
  Result:= R.StdOut;
end;

procedure TDLV240clibugs24aCliTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v240clibugs24a');
  for var F: string in ['a', 'b', 'ab', 'none'] do
  begin
    TDirectory.CreateDirectory(TPath.Combine(FDir, F));
  end;
  WriteUnit(TPath.Combine(FDir, 'a'), 'Ua');
  WriteUnit(TPath.Combine(FDir, 'b'), 'Ub');
  WriteUnit(TPath.Combine(FDir, 'ab'), 'Ua');
  WriteUnit(TPath.Combine(FDir, 'ab'), 'Ub');
  WriteProject(TPath.Combine(FDir, 'a'), 'Pa', ['Ua']);
  WriteProject(TPath.Combine(FDir, 'b'), 'Pb', ['Ub']);
  WriteProject(TPath.Combine(FDir, 'ab'), 'Pab', ['Ua', 'Ub']);
  FManifest:= TPath.Combine(FDir, 'drag-lint.json');
  var Esc: string:= FDir.Replace('\', '\\');
  TDLWorkDir.WriteAsciiCrlf(FManifest,
    '{"isolated":true,"settings":{"studio":"37.0","defaultPlatform":"Win32"},"indexes":{"outDir":"' + Esc + '","sections":['#10 +
    '{"name":"A","db":"' + Esc + '\\Pa.sqlite","include":["' + Esc + '\\a\\Pa.dproj"]},'#10 +
    '{"name":"B","db":"' + Esc + '\\Pb.sqlite","include":["' + Esc + '\\b\\Pb.dproj"]}]}}'#10);
  for var P: string in ['a\Pa', 'b\Pb', 'ab\Pab'] do
  begin
    var Db: string:= TPath.Combine(FDir, ExtractFileName(P) + '.sqlite');
    var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', TPath.Combine(FDir, P + '.dproj'),
      '--db', Db, '--library-db', 'none'], FDir, PROC_MS);
    Assert.AreEqual(0, R.ExitCode, 'FATAL: index ' + P + ': ' + R.StdOut + R.StdErr);
  end;
end;

procedure TDLV240clibugs24aCliTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

procedure TDLV240clibugs24aCliTest.Find_NoDocs_Unit_KeepsOnlyThatUnit;
begin
  var X: Integer;
  var E: string;
  var O: string:= Run(['query', 'find', '--no-docs', '--unit', 'Ua', '--db', TPath.Combine(FDir, 'Pab.sqlite')], FDir, X, E);
  Assert.AreEqual(0, X, E);
  Assert.Contains(O, 'Ua.BareUa', 'positive: the unit''s own undocumented routine is listed');
  Assert.DoesNotContain(O, 'Ub.', 'the other unit is not listed');
end;

procedure TDLV240clibugs24aCliTest.Find_DocContains_Unit_KeepsOnlyThatUnit;
begin
  var X: Integer;
  var E: string;
  var O: string:= Run(['query', 'find', '--doc-contains', 'zebra', '--unit', 'Ub', '--db', TPath.Combine(FDir, 'Pab.sqlite')], FDir, X, E);
  Assert.AreEqual(0, X, E);
  Assert.Contains(O, 'Ub.ZebraUb');
  Assert.DoesNotContain(O, 'Ua.', 'the other unit is not listed');
end;

procedure TDLV240clibugs24aCliTest.Find_Controls_UnfilteredListsAll_UnknownUnitNone;
begin
  var X: Integer;
  var E: string;
  var Db: string:= TPath.Combine(FDir, 'Pab.sqlite');
  var O: string:= Run(['query', 'find', '--no-docs', '--db', Db], FDir, X, E);
  Assert.Contains(O, 'Ua.BareUa', 'unfiltered still lists unit a');
  Assert.Contains(O, 'Ub.BareUb', 'unfiltered still lists unit b');
  var O2: string:= Run(['query', 'find', '--no-docs', '--unit', 'NoSuchUnit', '--db', Db], FDir, X, E);
  Assert.AreEqual(1, X, 'a unit with no symbol: exit 1 (none)');
  Assert.DoesNotContain(O2, 'BareU');
end;

procedure TDLV240clibugs24aCliTest.Regions_NoDb_ReadsOnlyTheCwdProject;
begin
  var X: Integer;
  var E: string;
  var A: string:= Run(['query', 'regions', '--manifest', FManifest], TPath.Combine(FDir, 'a'), X, E);
  Assert.AreEqual(0, X, E);
  Assert.Contains(A, 'Ua.pas', 'positive: folder a reads its own index');
  Assert.DoesNotContain(A, 'Ub.pas', 'the other project''s regions are not listed');
  var B: string:= Run(['query', 'regions', '--manifest', FManifest], TPath.Combine(FDir, 'b'), X, E);
  Assert.Contains(B, 'Ub.pas');
  Assert.DoesNotContain(B, 'Ua.pas');
end;

procedure TDLV240clibugs24aCliTest.Regions_Controls_ExplicitDbAndInUnchanged;
begin
  var X: Integer;
  var E: string;
  var O1: string:= Run(['query', 'regions', '--db', TPath.Combine(FDir, 'Pb.sqlite')], TPath.Combine(FDir, 'a'), X, E);
  Assert.Contains(O1, 'Ub.pas', 'explicit --db is honoured whatever the folder');
  var O2: string:= Run(['query', 'regions', '--in', 'Ub.pas', '--manifest', FManifest], TPath.Combine(FDir, 'a'), X, E);
  Assert.Contains(O2, 'Ub.pas', '--in names the unit: no folder scope');
  var O3: string:= Run(['query', 'regions', '--manifest', FManifest], TPath.Combine(FDir, 'none'), X, E);
  Assert.AreEqual(1, X, 'a folder no index holds: nothing listed, exit 1');
  Assert.DoesNotContain(O3, '.pas');
  Assert.Contains(E, 'current folder', 'and the run says why');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240clibugs24aCliTest);

end.
