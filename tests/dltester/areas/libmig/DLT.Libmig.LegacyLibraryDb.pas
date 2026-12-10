unit DLT.Libmig.LegacyLibraryDb;

/// <summary>Pins the 1.68 LIBMIGRATE owner ruling: a libraryDb in context-defaults.json that names
/// the pre-rename platform library (library-Win64.sqlite) and is missing falls back to the -D13
/// name beside it (library-Win64-D13.sqlite); the file is rewritten ONCE with a .bak beside it and
/// a one-line notice is emitted. Neither file present = today's behaviour, untouched.</summary>
/// <remarks>New area (no replaced .ps1). Category libmig. Every test builds its own scratch folder
/// (TDLTemp.NewTestDir), points LOCALAPPDATA there and clears DRAGLINT_CONTEXT_DEFAULTS for the
/// duration of the test, then restores both: the real %LOCALAPPDATA%\drag-lint is never read or
/// written. The "library DBs" are empty placeholder files; nothing opens them.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Legacy library DB names in the central defaults file: reader (LSP path) and CLI.</summary>
  [TestFixture]
  [Category('libmig')]
  TDLLibmigLegacyLibraryDb = class
  public
    /// <summary>Old name missing, -D13 present: the loaded default names -D13, the file on disk
    /// names -D13 and a .bak holds the original bytes.</summary>
    [Test] procedure LegacyNameMigratesToD13;
    /// <summary>A second load finds nothing to do: the file and its .bak keep their bytes.</summary>
    [Test] procedure MigrationRunsOnce;
    /// <summary>The loader's notice names the old path, the new path and the .bak; one line.</summary>
    [Test] procedure LoaderNoticeNamesBothPaths;
    /// <summary>Already -D13: no rewrite, no .bak, no notice.</summary>
    [Test] procedure AlreadyD13IsUntouched;
    /// <summary>Neither file present: the configured path is kept as written, no rewrite, no .bak
    /// (positive control: the fallback does not invent a library).</summary>
    [Test] procedure NeitherPresentKeepsToday;
    /// <summary>The CLI path: a lint run migrates the file and prints the notice on stderr.</summary>
    [Test] procedure CliPrintsNoticeOnStderr;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Project.ContextFile,
  DLT.Engine,
  DLT.Temp;

const
  FIXTURE      = 'TDLLibmigLegacyLibraryDb';
  OLD_NAME     = 'library-Win64.sqlite';
  NEW_NAME     = 'library-Win64-D13.sqlite';
  DEFAULTS_ENV = 'DRAGLINT_CONTEXT_DEFAULTS';
  LOCAL_ENV    = 'LOCALAPPDATA';

{ Sets AName to AValue; '' removes it. }
procedure SetOrClear(const AName, AValue: string);
begin
  if AValue = '' then SetEnvironmentVariable(PChar(AName), nil)
  else SetEnvironmentVariable(PChar(AName), PChar(AValue));
end;

type
  { One test's world: <dir>\lib (the library folder), <dir>\local (LOCALAPPDATA) and its
    drag-lint\context-defaults.json naming ALibName. Restores the environment on Free. }
  TScene = class
  private
    FLocal, FDefaults: string;
  public
    Dir, LibDir, DefaultsFile: string;
    constructor Create(const ATest, ALibName: string);
    procedure PlaceD13;
    destructor Destroy; override;
    function Bak: string;
    function Text: string;
  end;

constructor TScene.Create(const ATest, ALibName: string);
begin
  inherited Create;
  Dir:= TDLTemp.NewTestDir(FIXTURE, ATest);
  LibDir:= TPath.Combine(Dir, 'lib');
  TDirectory.CreateDirectory(LibDir);
  var Local: string:= TPath.Combine(Dir, 'local');
  DefaultsFile:= TPath.Combine(Local, 'drag-lint\context-defaults.json');
  TDirectory.CreateDirectory(ExtractFileDir(DefaultsFile));
  TFile.WriteAllText(DefaultsFile,
    '{"schema": 1, "platform": "Win64", "libraries": {"Win64": {"libraryDb": "'
    + StringReplace(TPath.Combine(LibDir, ALibName), '\', '\\', [rfReplaceAll])
    + '", "libraryRoots": []}}}', TEncoding.ASCII);
  FLocal:= GetEnvironmentVariable(LOCAL_ENV);
  FDefaults:= GetEnvironmentVariable(DEFAULTS_ENV);
  SetOrClear(LOCAL_ENV, Local);
  SetOrClear(DEFAULTS_ENV, '');
end;

destructor TScene.Destroy;
begin
  SetOrClear(LOCAL_ENV, FLocal);
  SetOrClear(DEFAULTS_ENV, FDefaults);
  inherited;
end;

procedure TScene.PlaceD13;
begin
  TFile.WriteAllText(TPath.Combine(LibDir, NEW_NAME), '');
end;

function TScene.Bak: string;
begin
  Result:= DefaultsFile + '.bak';
end;

function TScene.Text: string;
begin
  Result:= TFile.ReadAllText(DefaultsFile);
end;

{ The Win64 libraryDb of a fresh load of the central defaults. }
function LoadedWin64Db: string;
var
  D: TContextDefaults;
begin
  Result:= '';
  if not TryLoadContextDefaults(D) then Exit;
  for var L: TLibraryDefault in D.Libraries do
    if SameText(L.PlatformName, 'Win64') then Exit(L.LibraryDb);
end;

procedure TDLLibmigLegacyLibraryDb.LegacyNameMigratesToD13;
begin
  var S:= TScene.Create('LegacyNameMigratesToD13', OLD_NAME);
  try
    S.PlaceD13;
    var Before: string:= S.Text;
    Assert.AreEqual(TPath.Combine(S.LibDir, NEW_NAME), LoadedWin64Db, 'the loaded default');
    Assert.IsTrue(S.Text.Contains(NEW_NAME), 'the file now names -D13: ' + S.Text);
    Assert.IsFalse(S.Text.Contains(OLD_NAME), 'the old name is gone from the file: ' + S.Text);
    Assert.IsTrue(TFile.Exists(S.Bak), '.bak beside the file');
    Assert.AreEqual(Before, TFile.ReadAllText(S.Bak), '.bak holds the original bytes');
  finally
    S.Free;
  end;
end;

procedure TDLLibmigLegacyLibraryDb.MigrationRunsOnce;
begin
  var S:= TScene.Create('MigrationRunsOnce', OLD_NAME);
  try
    S.PlaceD13;
    LoadedWin64Db;
    Assert.IsTrue(TFile.Exists(S.Bak), 'first load wrote the .bak');
    var AfterFirst: string:= S.Text;
    var BakFirst: string:= TFile.ReadAllText(S.Bak);
    var BakTime:= TFile.GetLastWriteTime(S.Bak);
    var FileTime:= TFile.GetLastWriteTime(S.DefaultsFile);
    Assert.AreEqual(TPath.Combine(S.LibDir, NEW_NAME), LoadedWin64Db, 'second load');
    Assert.AreEqual(AfterFirst, S.Text, 'file bytes unchanged by the second load');
    Assert.AreEqual(BakFirst, TFile.ReadAllText(S.Bak), '.bak bytes unchanged');
    Assert.IsTrue(BakTime = TFile.GetLastWriteTime(S.Bak), '.bak not rewritten');
    Assert.IsTrue(FileTime = TFile.GetLastWriteTime(S.DefaultsFile), 'file not rewritten');
  finally
    S.Free;
  end;
end;

procedure TDLLibmigLegacyLibraryDb.LoaderNoticeNamesBothPaths;
var
  D: TContextDefaults;
  Notices: TArray<string>;
begin
  var S:= TScene.Create('LoaderNoticeNamesBothPaths', OLD_NAME);
  try
    S.PlaceD13;
    Assert.IsTrue(TryLoadContextDefaults(D, Notices), 'loads');
    Assert.AreEqual(1, Integer(Length(Notices)), 'one notice');
    Assert.IsFalse(Notices[0].Contains(sLineBreak), 'one line: ' + Notices[0]);
    Assert.IsTrue(Notices[0].Contains(TPath.Combine(S.LibDir, OLD_NAME)), 'names the old path: ' + Notices[0]);
    Assert.IsTrue(Notices[0].Contains(TPath.Combine(S.LibDir, NEW_NAME)), 'names the new path: ' + Notices[0]);
    Assert.IsTrue(Notices[0].Contains(S.Bak), 'names the .bak: ' + Notices[0]);
    Assert.IsTrue(TryLoadContextDefaults(D, Notices), 'second load');
    Assert.AreEqual(0, Integer(Length(Notices)), 'no notice once migrated');
  finally
    S.Free;
  end;
end;

procedure TDLLibmigLegacyLibraryDb.AlreadyD13IsUntouched;
var
  D: TContextDefaults;
  Notices: TArray<string>;
begin
  var S:= TScene.Create('AlreadyD13IsUntouched', NEW_NAME);
  try
    S.PlaceD13;
    var Before: string:= S.Text;
    Assert.IsTrue(TryLoadContextDefaults(D, Notices), 'loads');
    Assert.AreEqual(0, Integer(Length(Notices)), 'no notice');
    Assert.AreEqual(TPath.Combine(S.LibDir, NEW_NAME), LoadedWin64Db, 'the configured -D13 path');
    Assert.AreEqual(Before, S.Text, 'file bytes unchanged');
    Assert.IsFalse(TFile.Exists(S.Bak), 'no .bak');
  finally
    S.Free;
  end;
end;

procedure TDLLibmigLegacyLibraryDb.NeitherPresentKeepsToday;
begin
  var S:= TScene.Create('NeitherPresentKeepsToday', OLD_NAME);
  try
    var Before: string:= S.Text;
    Assert.AreEqual(TPath.Combine(S.LibDir, OLD_NAME), LoadedWin64Db, 'the configured path, as written');
    Assert.AreEqual(Before, S.Text, 'file bytes unchanged');
    Assert.IsFalse(TFile.Exists(S.Bak), 'no .bak');
  finally
    S.Free;
  end;
end;

procedure TDLLibmigLegacyLibraryDb.CliPrintsNoticeOnStderr;
begin
  var S:= TScene.Create('CliPrintsNoticeOnStderr', OLD_NAME);
  try
    S.PlaceD13;
    var Src: string:= TPath.Combine(S.Dir, 'U.pas');
    TFile.WriteAllText(Src, 'unit U;' + sLineBreak + 'interface' + sLineBreak + 'implementation'
      + sLineBreak + 'end.' + sLineBreak, TEncoding.ASCII);
    var R: TDLRunResult:= TDLEngine.Run(['lint', Src], S.Dir);
    Assert.IsTrue(R.StdErr.Contains(TPath.Combine(S.LibDir, NEW_NAME)), 'stderr names the new path: ' + R.StdErr);
    Assert.IsTrue(S.Text.Contains(NEW_NAME), 'the CLI rewrote the file: ' + S.Text);
    Assert.IsTrue(TFile.Exists(S.Bak), '.bak beside the file');
  finally
    S.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLLibmigLegacyLibraryDb);

end.
