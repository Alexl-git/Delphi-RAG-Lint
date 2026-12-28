unit DLT.V300orm.Paths;

/// <summary>2.10: folders whose names have letters above 127. The journal of repo regen-build and the manifest of a generator run
/// name them as they are, so repo regen-build --discard and repo restore --run find the files; both wrote question marks before.</summary>
/// <remarks>Category v300orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.Process, DLT.T2c4.Common;

type
  /// <summary>Builds and generator runs in a folder with an umlaut and in one with Cyrillic letters.</summary>
  [TestFixture]
  [Category('v300orm')]
  TDLV300OrmPaths = class
  strict private
    FFx: TC4Fx;
    FEmbed: string;
    function Verb(const pArgs: TArray<string>): TDLProcResult;
    procedure Good(const pArgs: TArray<string>);
    function NewFolder(pIndex: Integer): string;
    procedure NewRepo;
    function Built(const pFolder: string): string;
    function Discard(const pTarget: string): TDLProcResult;
    function Generated(const pFolder: string): string;
  public
    /// <summary>A scratch folder and an embedded Firebird 4.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The journal names the new database; when the build failed, --discard deletes it.</summary>
    [Test] [TestCase('umlaut', '0')] [TestCase('Cyrillic', '1')] procedure FailedBuildIsDiscarded(pIndex: Integer);
    /// <summary>A build the driver refuses because of the path leaves a journal that names the path.</summary>
    [Test] procedure RefusedPathIsInTheJournal;
    /// <summary>A journal of 2.9 or older with question marks: --discard refuses, keeps the file and says why.</summary>
    [Test] [TestCase('umlaut', '0')] [TestCase('Cyrillic', '1')] procedure OldJournalIsExplained(pIndex: Integer);
    /// <summary>repo restore --run --apply deletes the units the run created there.</summary>
    [Test] [TestCase('umlaut', '0')] [TestCase('Cyrillic', '1')] procedure RunIsUndone(pIndex: Integer);
    /// <summary>A manifest of 2.9 or older, where a letter became a question mark or a similar one: restore refuses each file instead of calling it unchanged;
    /// verify-preserve ends with an error.</summary>
    [Test] [TestCase('umlaut', '0')] [TestCase('Cyrillic', '1')] procedure OldManifestIsExplained(pIndex: Integer);
    /// <summary>gen-orm without the base units in its folders says that it could not check them; with them beside it says nothing.</summary>
    [Test] procedure UncheckedBaseIsNamed;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, Winapi.Windows, DLT.T3s1.Common, DLT.T4e.Dcc;

const
  FOLDERS: array [0 .. 1] of string = ('Gr'#$00F6#$00DF'e', #$041F#$0430#$043F#$043A#$0430' 1');
  REPO_FILE = 'r.dlrepo';
  LOGIN = ';User_Name=SYSDBA;Password=masterkey';
  JOURNAL = 'plan\journal.txt';
  OLD_VERSION = '2.9 or older';
  BASE_UNIT = 'uMicObjectBase.PAS';
  APPLY = '--apply';
  MSG_LEN = 1500;
  REFUSED = 2;
  LAST_ASCII = #126;

{ the text as a version up to 2.9 wrote it }
function Lossy(const pText: string): string;
begin
  Result:= pText;
  for var I: Integer:= 1 to Length(Result) do
    if Result[I] > LAST_ASCII then
      Result[I]:= '?';
end;

procedure MakeLossy(const pFile: string);
begin
  TFile.WriteAllText(pFile, Lossy(TFile.ReadAllText(pFile, TEncoding.UTF8)), TEncoding.ASCII);
end;

procedure TDLV300OrmPaths.Setup;
begin
  FFx:= TC4Fx.Create('v300ormpaths');
  FEmbed:= TT4eDcc.FirebirdEmbed(FFx.P('fb'));
  if FEmbed <> '' then
    SetEnvironmentVariable('FIREBIRD', PChar(FEmbed));
end;

procedure TDLV300OrmPaths.TearDown;
begin
  SetEnvironmentVariable('FIREBIRD', nil);
  FreeAndNil(FFx);
end;

function TDLV300OrmPaths.Verb(const pArgs: TArray<string>): TDLProcResult;
begin
  var All: TArray<string>:= ['repo'];
  Result:= TT3.Go(FFx, All + pArgs);
end;

procedure TDLV300OrmPaths.Good(const pArgs: TArray<string>);
begin
  var R: TDLProcResult:= Verb(pArgs);
  Assert.AreEqual(0, Integer(R.ExitCode), string.Join(' ', pArgs) + ': ' + Copy(R.Both, 1, MSG_LEN));
end;

function TDLV300OrmPaths.NewFolder(pIndex: Integer): string;
begin
  Result:= FFx.P(FOLDERS[pIndex]);
  TDirectory.CreateDirectory(Result);
end;

procedure TDLV300OrmPaths.NewRepo;
begin
  FFx.Put('in.sql', 'CREATE TABLE AA (ID INTEGER NOT NULL, NAME VARCHAR(9), CONSTRAINT PK_AA PRIMARY KEY (ID));');
  Good(['init', '--repo', FFx.P(REPO_FILE)]);
  Good(['seed-fb', '--repo', FFx.P(REPO_FILE), '--ddl', FFx.P('in.sql'), APPLY]);
end;

{ a new database in the folder, its journal ending as after a verify with findings: that is what --discard is for }
function TDLV300OrmPaths.Built(const pFolder: string): string;
begin
  NewRepo;
  Result:= TPath.Combine(pFolder, 'new.fdb');
  Good(['regen-plan', '--repo', FFx.P(REPO_FILE), '--output', FFx.P('plan')]);
  { the Firebird driver takes no path outside the code page of Windows: such a database is built beside and moved }
  var InCodePage: Boolean:= pFolder.EndsWith(FOLDERS[0]);
  var First: string:= if InCodePage then Result else FFx.P('new.fdb');
  Good(['regen-build', '--plan-dir', FFx.P('plan'), '--target', 'Database=' + First + LOGIN, APPLY]);
  Assert.IsTrue(TFile.Exists(First), 'control: the database was built');
  if not InCodePage then
  begin
    TFile.Move(First, Result);
    TFile.WriteAllBytes(FFx.P(JOURNAL), TEncoding.UTF8.GetBytes(TFile.ReadAllText(FFx.P(JOURNAL), TEncoding.UTF8).Replace(First, Result)));
  end;
  TFile.AppendAllText(FFx.P(JOURNAL), '2026-12-27 12:00:00 FAILED regen-verify: 1 finding(s)'#13#10, TEncoding.ASCII);
end;

function TDLV300OrmPaths.Discard(const pTarget: string): TDLProcResult;
begin
  Result:= Verb(['regen-build', '--plan-dir', FFx.P('plan'), '--target', 'Database=' + pTarget + LOGIN, '--discard']);
end;

procedure TDLV300OrmPaths.FailedBuildIsDiscarded(pIndex: Integer);
begin
  if FEmbed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
  var Target: string:= Built(NewFolder(pIndex));
  Assert.Contains(TFile.ReadAllText(FFx.P(JOURNAL), TEncoding.UTF8), 'target=' + Target);
  var R: TDLProcResult:= Discard(Target);
  Assert.AreEqual(0, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.IsFalse(TFile.Exists(Target));
  Assert.AreEqual(REFUSED, Integer(Discard(Target).ExitCode), 'the journal says DISCARDED');
end;

procedure TDLV300OrmPaths.RefusedPathIsInTheJournal;
begin
  if FEmbed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
  NewRepo;
  var Target: string:= TPath.Combine(NewFolder(1), 'new.fdb');
  Good(['regen-plan', '--repo', FFx.P(REPO_FILE), '--output', FFx.P('plan')]);
  Verb(['regen-build', '--plan-dir', FFx.P('plan'), '--target', 'Database=' + Target + LOGIN, APPLY]);
  Assert.Contains(TFile.ReadAllText(FFx.P(JOURNAL), TEncoding.UTF8), 'target=' + Target);
end;

procedure TDLV300OrmPaths.OldJournalIsExplained(pIndex: Integer);
begin
  if FEmbed = '' then
    Assert.Pass('SKIP: no Firebird 4 installed');
  var Target: string:= Built(NewFolder(pIndex));
  MakeLossy(FFx.P(JOURNAL));
  var R: TDLProcResult:= Discard(Target);
  Assert.AreEqual(REFUSED, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(TFile.Exists(Target));
  Assert.IsTrue(R.Both.Contains(OLD_VERSION), Copy(R.Both, 1, MSG_LEN));
end;

{ gen-orm into the folder; the manifest of the run }
function TDLV300OrmPaths.Generated(const pFolder: string): string;
begin
  NewRepo;
  Good(['gen-orm', '--repo', FFx.P(REPO_FILE), '--code-dir', pFolder, APPLY]);
  Assert.IsTrue(TFile.Exists(TPath.Combine(pFolder, 'uAA.PAS')), 'control: the unit was written');
  var Found: TArray<string>:= TDirectory.GetFiles(FFx.P('dl-orm-runs'), 'manifest.json', TSearchOption.soAllDirectories);
  Assert.AreEqual(1, Integer(Length(Found)), 'control: one manifest');
  Result:= Found[0];
end;

procedure TDLV300OrmPaths.RunIsUndone(pIndex: Integer);
begin
  var Folder: string:= NewFolder(pIndex);
  var Manifest: string:= Generated(Folder);
  Good(['verify-preserve', '--run', Manifest]);
  Good(['restore', '--run', Manifest, APPLY]);
  Assert.IsFalse(TFile.Exists(TPath.Combine(Folder, 'uAA.PAS')), 'the run created the unit, restore deletes it');
end;

procedure TDLV300OrmPaths.OldManifestIsExplained(pIndex: Integer);
begin
  var Folder: string:= NewFolder(pIndex);
  var Manifest: string:= Generated(Folder);
  { TEncoding.ASCII, as those versions wrote it: u for the umlaut, ? for the others }
  TFile.WriteAllText(Manifest, TFile.ReadAllText(Manifest, TEncoding.UTF8), TEncoding.ASCII);
  var R: TDLProcResult:= Verb(['restore', '--run', Manifest, APPLY]);
  Assert.AreEqual(1, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.Both.Contains(OLD_VERSION), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(TFile.Exists(TPath.Combine(Folder, 'uAA.PAS')));
  R:= Verb(['verify-preserve', '--run', Manifest]);
  Assert.AreNotEqual(0, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.Both.Contains(OLD_VERSION), Copy(R.Both, 1, MSG_LEN));
end;

procedure TDLV300OrmPaths.UncheckedBaseIsNamed;
begin
  NewRepo;
  TDirectory.CreateDirectory(FFx.P('a\orm'));
  var Args: TArray<string>:= ['gen-orm', '--repo', FFx.P(REPO_FILE), '--code-dir', FFx.P('a\orm')];
  var R: TDLProcResult:= Verb(Args);
  Assert.AreEqual(0, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.IsTrue(R.Both.Contains('not checked: ' + BASE_UNIT), Copy(R.Both, 1, MSG_LEN));
  FFx.Put('a\' + BASE_UNIT, 'unit uMicObjectBase;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
  FFx.Put('a\IuMicObject.PAS', 'unit IuMicObject;'#13#10'interface'#13#10'type'#13#10'  IMicObject = interface'#13#10 +
    '    function WriteTo: Integer;'#13#10'    function ReadFrom: Integer;'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10);
  R:= Verb(Args);
  Assert.AreEqual(0, Integer(R.ExitCode), Copy(R.Both, 1, MSG_LEN));
  Assert.IsFalse(R.Both.Contains('not checked: '), Copy(R.Both, 1, MSG_LEN));
  TFile.Delete(FFx.P('a\' + BASE_UNIT));
  R:= Verb(Args + ['--stream-form', 'both']);
  Assert.IsFalse(R.Both.Contains('not checked: '), 'the older form needs nothing of the base: ' + Copy(R.Both, 1, MSG_LEN));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV300OrmPaths);

end.