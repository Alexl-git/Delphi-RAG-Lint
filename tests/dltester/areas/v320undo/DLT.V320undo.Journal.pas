unit DLT.V320undo.Journal;

/// <summary>2.20: `--undo` of `repo setup-like` and `form-realign` in a folder that is a copy, or was moved, works on the files of that
/// folder; an undo file of 2.19.0 still works in its own place.</summary>
/// <remarks>Every test makes a real run in the folder A and looks at the bytes of A and B afterwards. Category v320undo.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>The undo file beside a form and beside an index.</summary>
  [TestFixture]
  [Category('v320undo')]
  TDLV320JournalTest = class
  strict private
    FDir: string;
    FOld: array[0..1] of string; // form and unit before the run
    FNew: array[0..1] of string; // and after it
    function Path(const pFile: string): string;
    function TextOf(const pFile: string): string;
    procedure Put(const pFile, pText: string);
    procedure LikeRun;
    function LikeUndo(const pTo: string; pExit: Integer; const pMore: TArray<string> = nil): string;
    procedure Holds(const pFolder: string; const pTexts: array of string);
    procedure MakeOld(const pJournal: string);
    procedure Realign(const pHome: string; const pMore: TArray<string>; pExit: Integer; const pSays: string = '');
  public
    /// <summary>The fixture forms in the folder A.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Control: in its own place both files get their old bytes, with the undo file of today and with one of 2.19.0.</summary>
    /// <param name="pOldFile">True = as 2.19.0 wrote it.</param>
    [Test]
    [TestCase('2.20', 'False')]
    [TestCase('2.19.0', 'True')]
    procedure Like_OwnPlace(pOldFile: Boolean);
    /// <summary>In a copied folder the copy is taken back and the first folder stays as it is; the message names both.</summary>
    /// <param name="pOldFile">True = as 2.19.0 wrote it.</param>
    [Test]
    [TestCase('2.20', 'False')]
    [TestCase('2.19.0', 'True')]
    procedure Like_CopiedFolder(pOldFile: Boolean);
    /// <summary>In a moved folder the files are found.</summary>
    /// <param name="pOldFile">True = as 2.19.0 wrote it.</param>
    [Test]
    [TestCase('2.20', 'False')]
    [TestCase('2.19.0', 'True')]
    procedure Like_MovedFolder(pOldFile: Boolean);
    /// <summary>The copy was edited after the run: refused, and the first folder is not touched either.</summary>
    [Test] procedure Like_EditedCopy;
    /// <summary>The first folder was edited after the run: that does not matter for the copy, and the edit stays.</summary>
    [Test] procedure Like_EditedFirst;
    /// <summary>Only the form was copied with the undo file, without its unit and backups: refused, nothing written.</summary>
    [Test] procedure Like_PartOfTheFolder;
    /// <summary>A path from the work folder, one with / and one in other letters name the same form.</summary>
    /// <param name="pKind">How the path is written.</param>
    [Test]
    [TestCase('relative', 'relative')]
    [TestCase('slash', 'slash')]
    [TestCase('case', 'case')]
    procedure Like_WaysToWriteThePath(const pKind: string);
    /// <summary>The form and its undo file were copied under another name in the same folder: refused, the first form stays.</summary>
    /// <param name="pOldFile">True = as 2.19.0 wrote it.</param>
    [Test]
    [TestCase('2.20', 'False')]
    [TestCase('2.19.0', 'True')]
    procedure Like_OtherName(pOldFile: Boolean);
    /// <summary>A run that also changed a file of another folder: in the copy refused as a whole with the name of that file; in its own
    /// place taken back as a whole.</summary>
    [Test] procedure Like_FileOfAnotherFolder;
    /// <summary>A backup with other content than before the run is not written into the form.</summary>
    [Test] procedure Like_OtherBackup;
    /// <summary>--dry-run makes the same checks and names the files, and writes nothing.</summary>
    [Test] procedure Like_DryRun;
    /// <summary>form-realign: own place, copied and moved project folder, with the index in it or in _D-RAG.</summary>
    /// <param name="pIndexFolder">Folder of the index below the project, with a backslash behind it, or ''.</param>
    /// <param name="pOldFile">True = as 2.19.0 wrote it.</param>
    [Test]
    [TestCase('2.20', ',False')]
    [TestCase('2.19.0', ',True')]
    [TestCase('2.20 _D-RAG', '_D-RAG\,False')]
    [TestCase('2.19.0 _D-RAG', '_D-RAG\,True')]
    procedure Realign_Folders(const pIndexFolder: string; pOldFile: Boolean);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir;

const
  FORM = 'uNew.dfm';
  FORM_UNIT = 'uNew.pas';
  JOURNAL = '.setup-like-undo.json';
  LATER = '// later'#13#10;
  FORM_UNITS: array[0..1] of string = (FORM, FORM_UNIT);
  REALIGN_FIXTURE = 'tests\lint-project\visualrealign\';
  MOVES = 'uMoves.dfm';

{ ---------- files ---------- }

procedure TDLV320JournalTest.Setup;
begin
  FDir := TDLWorkDir.New('v320undo');
end;

procedure TDLV320JournalTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV320JournalTest.Path(const pFile: string): string;
begin
  Result := TPath.Combine(FDir, pFile);
end;

function TDLV320JournalTest.TextOf(const pFile: string): string;
begin
  Result := TFile.ReadAllText(Path(pFile), TEncoding.ANSI);
end;

procedure TDLV320JournalTest.Put(const pFile, pText: string);
begin
  TFile.WriteAllText(Path(pFile), pText, TEncoding.ANSI);
end;

procedure TDLV320JournalTest.Holds(const pFolder: string; const pTexts: array of string);
var
  VI: Integer;
begin
  for VI := 0 to 1 do
    Assert.AreEqual(pTexts[VI], TextOf(pFolder + '\' + FORM_UNITS[VI]), pFolder + '\' + FORM_UNITS[VI]);
end;

{ Takes out what 2.19.0 did not write. }
procedure TDLV320JournalTest.MakeOld(const pJournal: string);
var
  VRoot: TJSONObject;
  VItem: TJSONValue;
begin
  VRoot := TJSONObject.ParseJSONValue(TFile.ReadAllText(Path(pJournal), TEncoding.UTF8)) as TJSONObject;
  try
    VRoot.RemovePair('journal').Free;
    for VItem in VRoot.GetValue<TJSONArray>('files') do
      (VItem as TJSONObject).RemovePair('backup_sha256').Free;
    TFile.WriteAllText(Path(pJournal), VRoot.ToJSON, TEncoding.ASCII);
  finally
    VRoot.Free;
  end;
end;

{ ---------- running ---------- }

procedure TDLV320JournalTest.LikeRun;
var
  VRun: TDLRunResult;
  VI: Integer;
begin
  TDirectory.Copy(TDLPaths.Repo('tests\fixtures\fieldrepo\like314'), Path('A'));
  for VI := 0 to 1 do
    FOld[VI] := TextOf('A\' + FORM_UNITS[VI]);
  VRun := TDLEngine.Run(['repo', 'setup-like', '--from', 'uSrc.dfm', '--dataset', 'qA', '--to', FORM, '--to-dataset', 'qN', '--apply'], Path('A'));
  Assert.AreEqual<Integer>(0, VRun.ExitCode, VRun.Both);
  for VI := 0 to 1 do
  begin
    FNew[VI] := TextOf('A\' + FORM_UNITS[VI]);
    Assert.AreNotEqual(FOld[VI], FNew[VI], 'control: the run wrote ' + FORM_UNITS[VI]);
  end;
end;

function TDLV320JournalTest.LikeUndo(const pTo: string; pExit: Integer; const pMore: TArray<string>): string;
var
  VArguments: TArray<string>;
  VRun: TDLRunResult;
begin
  VArguments := ['repo', 'setup-like', '--undo', '--to', pTo];
  VRun := TDLEngine.Run(VArguments + pMore, FDir);
  Result := VRun.Both;
  Assert.AreEqual<Integer>(pExit, VRun.ExitCode, Result);
end;

procedure TDLV320JournalTest.Like_OwnPlace(pOldFile: Boolean);
begin
  LikeRun;
  if pOldFile then
    MakeOld('A\' + FORM + JOURNAL);
  Assert.DoesNotContain(LikeUndo(Path('A\' + FORM), 0), 'note: the undo file');
  Holds('A', FOld);
  Assert.Contains(LikeUndo(Path('A\' + FORM), 1), 'no run to take back');
end;

procedure TDLV320JournalTest.Like_CopiedFolder(pOldFile: Boolean);
var
  VSaid: string;
begin
  LikeRun;
  if pOldFile then
    MakeOld('A\' + FORM + JOURNAL);
  TDirectory.Copy(Path('A'), Path('B'));
  VSaid := LikeUndo(Path('B\' + FORM), 0);
  Holds('B', FOld);
  Holds('A', FNew);
  Assert.Contains(VSaid, 'was written in ' + Path('A') + ' and lies in ' + Path('B'));
  Assert.Contains(VSaid, 'restored: ' + Path('B\' + FORM));
  Assert.DoesNotContain(VSaid, 'restored: ' + Path('A'));
  LikeUndo(Path('A\' + FORM), 0);
  Holds('A', FOld);
end;

procedure TDLV320JournalTest.Like_MovedFolder(pOldFile: Boolean);
begin
  LikeRun;
  if pOldFile then
    MakeOld('A\' + FORM + JOURNAL);
  TDirectory.Move(Path('A'), Path('B'));
  LikeUndo(Path('B\' + FORM), 0);
  Holds('B', FOld);
  Assert.IsFalse(TDirectory.Exists(Path('A')));
end;

procedure TDLV320JournalTest.Like_EditedCopy;
begin
  LikeRun;
  TDirectory.Copy(Path('A'), Path('B'));
  Put('B\' + FORM_UNIT, FNew[1] + LATER);
  Assert.Contains(LikeUndo(Path('B\' + FORM), 1), 'was changed after the run');
  Holds('B', [FNew[0], FNew[1] + LATER]);
  Holds('A', FNew);
end;

procedure TDLV320JournalTest.Like_EditedFirst;
begin
  LikeRun;
  TDirectory.Copy(Path('A'), Path('B'));
  Put('A\' + FORM_UNIT, FNew[1] + LATER);
  LikeUndo(Path('B\' + FORM), 0);
  Holds('B', FOld);
  Holds('A', [FNew[0], FNew[1] + LATER]);
  Assert.Contains(LikeUndo(Path('A\' + FORM), 1), 'was changed after the run');
  Holds('A', [FNew[0], FNew[1] + LATER]);
end;

procedure TDLV320JournalTest.Like_PartOfTheFolder;
begin
  LikeRun;
  TDirectory.CreateDirectory(Path('B'));
  TFile.Copy(Path('A\' + FORM), Path('B\' + FORM));
  TFile.Copy(Path('A\' + FORM + JOURNAL), Path('B\' + FORM + JOURNAL));
  Assert.Contains(LikeUndo(Path('B\' + FORM), 1), 'is not there any more');
  Assert.AreEqual(FNew[0], TextOf('B\' + FORM));
  Holds('A', FNew);
end;

procedure TDLV320JournalTest.Like_WaysToWriteThePath(const pKind: string);
var
  VPath: string;
begin
  LikeRun;
  TDirectory.Copy(Path('A'), Path('B'));
  VPath := if pKind = 'relative' then 'B\' + FORM else if pKind = 'slash' then Path('B\' + FORM).Replace('\', '/') else Path('B\' + FORM).ToUpper;
  LikeUndo(VPath, 0);
  Holds('B', FOld);
  Holds('A', FNew);
  LikeUndo(VPath.Replace('B\' + FORM, 'A\' + FORM).Replace('B/' + FORM, 'A/' + FORM).Replace('B\' + FORM.ToUpper, 'A\' + FORM.ToUpper), 0);
  Holds('A', FOld);
end;

procedure TDLV320JournalTest.Like_OtherName(pOldFile: Boolean);
begin
  LikeRun;
  if pOldFile then
    MakeOld('A\' + FORM + JOURNAL);
  TFile.Copy(Path('A\' + FORM), Path('A\uOther.dfm'));
  TFile.Copy(Path('A\' + FORM + JOURNAL), Path('A\uOther.dfm' + JOURNAL));
  Assert.Contains(LikeUndo(Path('A\uOther.dfm'), 1), 'was written for another form');
  Holds('A', FNew);
end;

procedure TDLV320JournalTest.Like_FileOfAnotherFolder;
const
  SHARED = 'Shared\uShared.pas';
var
  VRoot: TJSONObject;
  VUnit, VShared: TJSONObject;
begin
  LikeRun;
  { a third file, as a command that also writes a shared unit would note it: the unit under another name }
  TDirectory.CreateDirectory(Path('Shared'));
  Put(SHARED, FNew[1]);
  Put(SHARED + '.before', FOld[1]);
  VRoot := TJSONObject.ParseJSONValue(TFile.ReadAllText(Path('A\' + FORM + JOURNAL), TEncoding.UTF8)) as TJSONObject;
  try
    VUnit := VRoot.GetValue<TJSONArray>('files').Items[1] as TJSONObject;
    VShared := TJSONObject.Create;
    VShared.AddPair('file', Path(SHARED)).AddPair('backup', Path(SHARED + '.before')).AddPair('sha256', VUnit.GetValue<string>('sha256'));
    VRoot.GetValue<TJSONArray>('files').AddElement(VShared);
    TFile.WriteAllText(Path('A\' + FORM + JOURNAL), VRoot.ToJSON, TEncoding.ASCII);
  finally
    VRoot.Free;
  end;
  TDirectory.Copy(Path('A'), Path('B'));
  Assert.Contains(LikeUndo(Path('B\' + FORM), 1), 'the run also changed ' + Path(SHARED));
  Holds('B', FNew);
  Holds('A', FNew);
  Assert.AreEqual(FNew[1], TextOf(SHARED));
  LikeUndo(Path('A\' + FORM), 0);
  Holds('A', FOld);
  Assert.AreEqual(FOld[1], TextOf(SHARED), 'in its own place the whole run is taken back');
end;

procedure TDLV320JournalTest.Like_OtherBackup;
var
  VBackup: string;
begin
  LikeRun;
  for VBackup in TDirectory.GetFiles(Path('A'), FORM + '.before-*') do
    TFile.WriteAllText(VBackup, 'something else', TEncoding.ASCII);
  Assert.Contains(LikeUndo(Path('A\' + FORM), 1), 'does not hold the content from before the run');
  Holds('A', FNew);
end;

procedure TDLV320JournalTest.Like_DryRun;
begin
  LikeRun;
  TDirectory.Copy(Path('A'), Path('B'));
  Assert.Contains(LikeUndo(Path('B\' + FORM), 0, ['--dry-run']), 'would restore: ' + Path('B\' + FORM));
  Holds('B', FNew);
  Put('B\' + FORM_UNIT, FNew[1] + LATER);
  Assert.Contains(LikeUndo(Path('B\' + FORM), 1, ['--dry-run']), 'was changed after the run');
  Holds('A', FNew);
end;

{ ---------- form-realign ---------- }

procedure TDLV320JournalTest.Realign(const pHome: string; const pMore: TArray<string>; pExit: Integer; const pSays: string);
var
  VArguments: TArray<string>;
  VRun: TDLRunResult;
begin
  VArguments := ['form-realign', '--db', Path(pHome + 'p.sqlite'), '--library-db', Path('lib.sqlite')];
  VRun := TDLEngine.Run(VArguments + pMore, FDir);
  Assert.AreEqual<Integer>(pExit, VRun.ExitCode, VRun.Both);
  if pSays <> '' then
    Assert.Contains(VRun.Both, pSays);
end;

procedure TDLV320JournalTest.Realign_Folders(const pIndexFolder: string; pOldFile: Boolean);
var
  VOld, VNew: string;
begin
  TDirectory.Copy(TDLPaths.Repo(REALIGN_FIXTURE + 'app'), Path('A'));
  TDirectory.CreateDirectory(Path('A\' + pIndexFolder));
  Assert.AreEqual<Integer>(0, TDLEngine.Run(['index', TDLPaths.Repo(REALIGN_FIXTURE + 'lib'), '--db', Path('lib.sqlite')], FDir).ExitCode);
  Assert.AreEqual<Integer>(0, TDLEngine.Run(['index', Path('A'), '--db', Path('A\' + pIndexFolder + 'p.sqlite')], FDir).ExitCode);
  VOld := TextOf('A\' + MOVES);
  Realign('A\' + pIndexFolder, ['--apply'], 0);
  VNew := TextOf('A\' + MOVES);
  Assert.AreNotEqual(VOld, VNew, 'control: the run wrote');
  if pOldFile then
    MakeOld('A\' + pIndexFolder + 'p.sqlite.form-realign-undo.json');
  TDirectory.Copy(Path('A'), Path('B'));
  TDirectory.Copy(Path('A'), Path('C'));
  Realign('B\' + pIndexFolder, ['--undo'], 0, 'lies in ' + Path('B'));
  Assert.AreEqual(VOld, TextOf('B\' + MOVES), 'the copy is taken back');
  Assert.AreEqual(VNew, TextOf('A\' + MOVES), 'the first folder stays');
  Put('C\' + MOVES, VNew + ' ');
  Realign('C\' + pIndexFolder, ['--undo'], 1);
  Assert.AreEqual(VNew + ' ', TextOf('C\' + MOVES), 'work done since stays');
  Assert.AreEqual(VNew, TextOf('A\' + MOVES), 'the first folder stays');
  Realign('A\' + pIndexFolder, ['--undo'], 0);
  Assert.AreEqual(VOld, TextOf('A\' + MOVES), 'own place');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320JournalTest);

end.
