unit DLT.V313ormui.FontReplace;

/// <summary>font-replace with several --from in one plan, and --backup-dir, on tests\lint-project\fontreplace-many.</summary>
/// <remarks>Category v313ormui. Each test has its own copy of the project.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>Several fonts, one plan, one backup per file.</summary>
  [TestFixture]
  [Category('v313ormui')]
  TDLTV313FontReplaceTest = class
  strict private
    FWork: string;
    function Path(const pName: string): string;
    function Plan(const pMore: TArray<string>; pExitCode: Integer = 0): TJSONObject;
    function BesideTheSources: TArray<string>;
  public
    /// <summary>Copies the project.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Removes the copy.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>One plan names all places of the three fonts, and leaves a fourth font alone.</summary>
    [Test]
    procedure OnePlan;
    /// <summary>The order of the --from gives no other plan, a font given twice counts once.</summary>
    [Test]
    procedure OrderDoesNotMatter;
    /// <summary>Without --backup-dir: one backup beside each file, also when the file had three of the fonts.</summary>
    [Test]
    procedure OneBackupPerFile;
    /// <summary>With --backup-dir: nothing beside the sources; the backups have the old bytes, below the folders of the files, and a file outside the
    /// project folder has its whole path.</summary>
    [Test]
    procedure BackupFolder;
    /// <summary>A second run with the same folder keeps the first backup.</summary>
    [Test]
    procedure SecondRunKeepsTheFirstBackup;
    /// <summary>--include-alike works for each font.</summary>
    [Test]
    procedure AlikeOfEachFont;
    /// <summary>Refused: --to is one of the --from; --backup-dir is a file. Nothing is written.</summary>
    [Test]
    [TestCase('SameFont', '--from|Tahoma|--from|Arial|--to|Arial|--apply', ';')]
    [TestCase('BackupDirIsFile', '--from|Tahoma|--to|Arial|--apply|--backup-dir|app\App.dpr', ';')]
    procedure Refused(const pLine: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v313ormui';
  FORM = 'app\forms\uMain.dfm';
  SHARED = 'shared\uShared.pas';
  THREE = '--from|Segoe UI|--from|Segoe UI Semibold|--from|Tahoma';

function TDLTV313FontReplaceTest.Path(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
end;

procedure TDLTV313FontReplaceTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\fontreplace-many'), FWork);
end;

procedure TDLTV313FontReplaceTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

function TDLTV313FontReplaceTest.Plan(const pMore: TArray<string>; pExitCode: Integer): TJSONObject;
begin
  var Arguments: TArray<string>:= ['font-replace', '--project', Path('app\App.dpr'), '--to', 'Arial', '--json'];
  var Answer:= TDLEngine.Run(Arguments + pMore, FWork);
  Assert.AreEqual(pExitCode, Answer.ExitCode, Answer.Both);
  Result:= TJSONObject.ParseJSONValue(Answer.StdOut) as TJSONObject;
end;

{ Files that are no source. }
function TDLTV313FontReplaceTest.BesideTheSources: TArray<string>;
begin
  Result:= nil;
  for var Folder in ['app', 'shared'] do
    for var Name in TDirectory.GetFiles(Path(Folder), '*', TSearchOption.soAllDirectories) do
      if not MatchText(TPath.GetExtension(Name), ['.pas', '.dfm', '.dpr']) then
        Result:= Result + [Name];
end;

procedure TDLTV313FontReplaceTest.OnePlan;
begin
  var Doc:= Plan(THREE.Split(['|']));
  try
    Assert.AreEqual('["Segoe UI","Segoe UI Semibold","Tahoma"]', Doc.GetValue('from_fonts').ToJSON);
    Assert.AreEqual(4, Doc.GetValue<Integer>('chosen'));
    Assert.AreEqual(2, Doc.GetValue<Integer>('files'));
    Assert.DoesNotContain(Doc.GetValue('changes').ToJSON, 'Courier');
  finally
    Doc.Free;
  end;
  Assert.Contains(TDLEngine.Run(['font-replace', '--project', Path('app\App.dpr'), '--from', 'Segoe UI', '--from', 'Tahoma', '--to', 'Arial'], FWork).StdOut,
    'font-replace: ''Segoe UI'', ''Tahoma'' -> ''Arial'' in ');
end;

procedure TDLTV313FontReplaceTest.OrderDoesNotMatter;
begin
  var First:= Plan(['--from', 'Segoe UI', '--from', 'Tahoma']);
  try
    var Second:= Plan(['--from', 'Tahoma', '--from', 'Segoe UI', '--from', 'Tahoma']);
    try
      Assert.AreEqual(First.GetValue<string>('plan'), Second.GetValue<string>('plan'));
    finally
      Second.Free;
    end;
  finally
    First.Free;
  end;
end;

procedure TDLTV313FontReplaceTest.OneBackupPerFile;
begin
  Plan((THREE + '|--apply').Split(['|'])).Free;
  Assert.AreEqual<Integer>(2, Length(BesideTheSources), string.Join(sLineBreak, BesideTheSources));
  var Text:= TFile.ReadAllText(Path(FORM));
  Assert.DoesNotContain(Text, 'Segoe');
  Assert.DoesNotContain(Text, 'Tahoma');
  Assert.Contains(Text, 'Courier New');
end;

procedure TDLTV313FontReplaceTest.BackupFolder;
begin
  var OldForm:= TFile.ReadAllText(Path(FORM));
  var OldCode:= TFile.ReadAllText(Path(SHARED));
  var Doc:= Plan((THREE + '|--apply|--backup-dir|' + Path('kept\today')).Split(['|']));
  try
    Assert.AreEqual(2, Doc.GetValue<TJSONArray>('backups').Count);
  finally
    Doc.Free;
  end;
  Assert.AreEqual<Integer>(0, Length(BesideTheSources), string.Join(sLineBreak, BesideTheSources));
  Assert.AreEqual(OldForm, TFile.ReadAllText(Path('kept\today\forms\uMain.dfm.bak')));
  Assert.AreEqual(OldCode, TFile.ReadAllText('\\?\' + Path('kept\today\outside\' + Path(SHARED).Replace(':', '') + '.bak')));  // dl:ok hardcoded-absolute-path@a169 -- REVIEWED 2026-12-29 ORMUI313: the prefix of long paths, no path of one PC
  Assert.Contains(TFile.ReadAllText(Path(SHARED)), 'AFont.Name:= ''Arial'';');
end;

procedure TDLTV313FontReplaceTest.SecondRunKeepsTheFirstBackup;
begin
  var OldForm:= TFile.ReadAllText(Path(FORM));
  Plan(['--from', 'Tahoma', '--apply', '--backup-dir', Path('kept')]).Free;
  Plan(['--from', 'Segoe UI', '--apply', '--backup-dir', Path('kept')]).Free;
  Assert.AreEqual(OldForm, TFile.ReadAllText(Path('kept\forms\uMain.dfm.bak')));
  Assert.Contains(TFile.ReadAllText(Path('kept\forms\uMain.dfm.2.bak')), 'Segoe UI''');
end;

procedure TDLTV313FontReplaceTest.AlikeOfEachFont;
begin
  var Doc:= Plan(['--from', 'courier new', '--from', 'segoe ui', '--include-alike']);
  try
    Assert.AreEqual(2, Doc.GetValue<Integer>('chosen'));
  finally
    Doc.Free;
  end;
end;

procedure TDLTV313FontReplaceTest.Refused(const pLine: string);
begin
  var Before:= TFile.ReadAllText(Path(FORM));
  var Arguments: TArray<string>:= ['font-replace', '--project', Path('app\App.dpr')];
  Assert.AreEqual(2, TDLEngine.Run(Arguments + pLine.Split(['|']), FWork).ExitCode);
  Assert.AreEqual(Before, TFile.ReadAllText(Path(FORM)));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV313FontReplaceTest);

end.
