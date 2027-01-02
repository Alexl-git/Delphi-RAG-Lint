unit DLT.V317small.BdsLib;

/// <summary>A library path entry written with $(BDSLIB) is walked: it is RootDir\lib of the Studio.</summary>
/// <remarks>Category v317small. The registry is a fixture file (DRAGLINT_TEST_BDS_REGISTRY) with its RootDir inside
/// the work folder.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Macros of the library path.</summary>
  [TestFixture]
  [Category('v317small')]
  TDLTV317BdsLibTest = class
  private
    FWork: string;
    FStudio: string;
    FOldFixture: string;
    FRun: string;
    class procedure WriteUnit(const pFolder, pName: string); static;
    function IndexLibrary(const pPlatform, pSearchPath: string): string;
    function FilesNamed(const pDb, pFileName: string): string;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    /// <summary>A unit under $(BDSLIB)\$(Platform)\release is in the library index, as is one under $(BDS).</summary>
    [Test] procedure BdsLib_Entry_IsWalked;
    /// <summary>The same for the Win64 library: $(Platform) behind $(BDSLIB) follows the platform.</summary>
    [Test] procedure BdsLib_Entry_IsWalked_Win64;
    /// <summary>A literal entry is walked as before, and an unknown macro drops its own entry only.</summary>
    [Test] procedure LiteralEntry_And_UnknownMacro;
    /// <summary>One folder written several ways (and under its own parent) gives one row per file.</summary>
    [Test] procedure TwoSpellings_OneFolder_IndexedOnce;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Engine,
  DLT.WorkDir;

const
  FIXTURE_VAR = 'DRAGLINT_TEST_BDS_REGISTRY';
  UNIT_TEXT = 'unit %s;' + sLineBreak + 'interface' + sLineBreak + 'procedure %sProc;' + sLineBreak +
    'implementation' + sLineBreak + 'procedure %sProc; begin end;' + sLineBreak + 'end.' + sLineBreak;

function Json(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '\\');
end;

procedure TDLTV317BdsLibTest.Setup;
begin
  FWork:= TDLWorkDir.New('v317bdslib');
  FStudio:= TPath.Combine(FWork, 'studio');
  FOldFixture:= GetEnvironmentVariable(FIXTURE_VAR);
end;

procedure TDLTV317BdsLibTest.TearDown;
begin
  if FOldFixture = '' then SetEnvironmentVariable(FIXTURE_VAR, nil)
  else SetEnvironmentVariable(FIXTURE_VAR, PChar(FOldFixture));
  TDLWorkDir.Drop(FWork);
end;

class procedure TDLTV317BdsLibTest.WriteUnit(const pFolder, pName: string);
begin
  TDirectory.CreateDirectory(pFolder);
  TFile.WriteAllText(TPath.Combine(pFolder, pName + '.pas'), Format(UNIT_TEXT, [pName, pName, pName]), TEncoding.ASCII);
end;

/// <summary>Indexes the fixture Studio's library of pPlatform with that Search Path and returns the database.</summary>
function TDLTV317BdsLibTest.IndexLibrary(const pPlatform, pSearchPath: string): string;
begin
  var Fixture: string:= TPath.Combine(FWork, 'registry.json');
  TFile.WriteAllText(Fixture, '{"37.0":{"RootDir":"' + Json(FStudio) + '","Library":{"' + pPlatform +
    '":{"Search Path":"' + Json(pSearchPath) + '"}}}}', TEncoding.ASCII);
  var Config: string:= TPath.Combine(FWork, 'manifest.json');
  TFile.WriteAllText(Config, '{"isolated":true,"settings":{"studio":"37.0","defaultPlatform":"' + pPlatform +
    '"},"indexes":{"outDir":"' + Json(FWork) + '","sections":[{"name":"Library","db":"' +
    Json(TPath.Combine(FWork, 'library-{platform}.sqlite')) + '","source":"registry-libraries","platforms":["' +
    pPlatform + '"]}]}}', TEncoding.ASCII);
  SetEnvironmentVariable(FIXTURE_VAR, PChar(Fixture));
  var Run:= TDLEngine.Run(['index', '--all', '--config', Config, '--only', 'Library', '--platform', pPlatform.ToLower,
    '--rule-cache-warm', 'off'], FWork);
  Assert.AreEqual(0, Run.ExitCode, Run.Both);
  FRun:= Run.Both;
  Result:= TPath.Combine(FWork, 'library-' + pPlatform + '.sqlite');
end;

/// <summary>The rows of the files table that end in pFileName, as the sql verb prints their number.</summary>
function TDLTV317BdsLibTest.FilesNamed(const pDb, pFileName: string): string;
begin
  Result:= TDLEngine.Run(['sql', '--db', pDb, '--json', '--query',
    'select ''rows='' || count(*) from files where lower(path) like ''%\' + pFileName.ToLower + ''''], FWork).StdOut;
end;

procedure TDLTV317BdsLibTest.BdsLib_Entry_IsWalked;
begin
  WriteUnit(TPath.Combine(FStudio, 'lib\Win32\release'), 'UnderBdsLib');
  WriteUnit(TPath.Combine(FStudio, 'extra'), 'UnderBds');
  var Db: string:= IndexLibrary('Win32', '$(BDSLIB)\$(Platform)\release;$(BDS)\extra');
  Assert.Contains(FilesNamed(Db, 'UnderBds.pas'), 'rows=1', 'control: ' + FRun);
  Assert.Contains(FilesNamed(Db, 'UnderBdsLib.pas'), 'rows=1', FRun);
end;

procedure TDLTV317BdsLibTest.BdsLib_Entry_IsWalked_Win64;
begin
  WriteUnit(TPath.Combine(FStudio, 'lib\Win64\release'), 'UnderBdsLib');
  WriteUnit(TPath.Combine(FStudio, 'lib\Win32\release'), 'OtherPlatform');
  var Db: string:= IndexLibrary('Win64', '$(BDSLIB)\$(Platform)\release');
  Assert.Contains(FilesNamed(Db, 'UnderBdsLib.pas'), 'rows=1', FRun);
  Assert.Contains(FilesNamed(Db, 'OtherPlatform.pas'), 'rows=0', FRun);
end;

procedure TDLTV317BdsLibTest.LiteralEntry_And_UnknownMacro;
begin
  WriteUnit(TPath.Combine(FStudio, 'literal'), 'Literal');
  WriteUnit(TPath.Combine(FStudio, 'lib'), 'NotNamed');
  var Db: string:= IndexLibrary('Win32', '$(DLNOSUCHMACRO)\lib;' + TPath.Combine(FStudio, 'literal'));
  Assert.Contains(FilesNamed(Db, 'Literal.pas'), 'rows=1', FRun);
  Assert.Contains(FilesNamed(Db, 'NotNamed.pas'), 'rows=0', FRun);
end;

procedure TDLTV317BdsLibTest.TwoSpellings_OneFolder_IndexedOnce;
begin
  var Release: string:= TPath.Combine(FStudio, 'lib\Win32\release');
  WriteUnit(Release, 'UnderBdsLib');
  var Db: string:= IndexLibrary('Win32', '$(BDSLIB)\Win32\release;$(BDS)\lib\Win32\release;$(BDS)\lib\Win32\release\;' +
    '$(bdslib)/win32/release;$(BDSLIB)\Win32\..\Win32\release;' + Release.ToUpper + ';$(BDSLIB);$(BDSLIB)\');
  Assert.Contains(FilesNamed(Db, 'UnderBdsLib.pas'), 'rows=1', FRun);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV317BdsLibTest);

end.
