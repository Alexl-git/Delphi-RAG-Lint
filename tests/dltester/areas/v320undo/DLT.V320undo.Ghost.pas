unit DLT.V320undo.Ghost;

/// <summary>2.20: `ghost-recover` deletes no saved text that it did not put back, and writes nothing outside its own folder.</summary>
/// <remarks>docs\wiki\ghost-recover.md. The controls are `Control_IsRestored` and the areas v260known26 and t4fs7. Category v320undo.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>What an interrupted `ghost-check --in-place` left in a project folder.</summary>
  [TestFixture]
  [Category('v320undo')]
  TDLV320GhostTest = class
  strict private
    FDir: string;
    function Path(const pFile: string): string;
    procedure Put(const pFile, pText: string);
    procedure Holds(const pFile, pText: string);
    procedure Interrupted(const pHome: string);
    function Recover(const pHome: string; pExit: Integer): TDLRunResult;
    procedure Kept(const pRun: TDLRunResult; const pFile, pWhy: string);
  public
    /// <summary>An empty work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Control: in its own folder, with the unit there, the saved text comes back, journal and copy go, exit 0.</summary>
    [Test] procedure Control_IsRestored;
    /// <summary>The unit was renamed since: saved text and journal stay, both are named, exit 1.</summary>
    [Test] procedure UnitRenamed_KeepsTheText;
    /// <summary>A journal that is empty, cut off or names two units: nothing is deleted or written, exit 1.</summary>
    /// <param name="pJournal">The text of the journal; HOME stands for the folder.</param>
    [Test]
    [TestCase('empty', '', '|')]
    [TestCase('no unit', 'orig=HOME\_D-RAG\U.pas.ghost-orig', '|')]
    [TestCase('no saved text', 'unit=HOME\U.pas', '|')]
    [TestCase('cut off', 'unit=HOME\U.pa', '|')]
    [TestCase('two units', 'unit=HOME\V.pas' + #13#10 + 'unit=HOME\U.pas' + #13#10 + 'orig=HOME\_D-RAG\U.pas.ghost-orig', '|')]
    procedure BadJournal_KeepsTheText(const pJournal: string);
    /// <summary>A saved text without a journal is named, exit 1.</summary>
    [Test] procedure NoJournal_NamesTheText;
    /// <summary>A journal whose saved text is gone: the unit stays as it is, the message says what it can hold, exit 1.</summary>
    [Test] procedure NoText_LeavesTheUnit;
    /// <summary>In a copy of the folder nothing of the first folder is written or deleted, and the text of the copy stays.</summary>
    [Test] procedure CopiedFolder_LeavesTheFirstAlone;
    /// <summary>In a folder that was moved nothing is lost.</summary>
    [Test] procedure MovedFolder_KeepsTheText;
    /// <summary>The unsaved text of an earlier crash is not written over by the one of a later crash.</summary>
    [Test] procedure CrashBuffer_IsNotWrittenOver;
    /// <summary>A new check with --in-place does not write over the saved text that an interrupted one left.</summary>
    [Test] procedure NewCheck_KeepsTheOldText;
    /// <summary>The plugin: a state is shown once at the start, always when asked for, again when it changed, and can be read in a
    /// file; when nothing is left the file goes.</summary>
    [Test] procedure Plugin_ShowsEachStateOnce;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DragLint.Plugin.GhostDfm,
  DLT.WorkDir;

const
  SAVED = 'unit U; // saved'#13#10;
  BUFFER = 'unit U; // unsaved'#13#10;
  HOME = 'HOME';
  SAVED_FILE = '\_D-RAG\U.pas.ghost-orig';
  JOURNAL = '\_D-RAG\U.pas.ghost-journal';
  CRASH = '\_D-RAG\U.pas.crash-buffer';

procedure TDLV320GhostTest.Setup;
begin
  FDir := TDLWorkDir.New('v320undo');
end;

procedure TDLV320GhostTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV320GhostTest.Path(const pFile: string): string;
begin
  Result := TPath.Combine(FDir, pFile);
end;

procedure TDLV320GhostTest.Put(const pFile, pText: string);
begin
  TDirectory.CreateDirectory(ExtractFileDir(Path(pFile)));
  TFile.WriteAllText(Path(pFile), pText, TEncoding.ASCII);
end;

procedure TDLV320GhostTest.Holds(const pFile, pText: string);
begin
  Assert.IsTrue(TFile.Exists(Path(pFile)), pFile + ' is there');
  Assert.AreEqual(pText, TFile.ReadAllText(Path(pFile), TEncoding.ASCII), pFile);
end;

{ The state after a crash: the unit holds the unsaved text, the saved one lies in _D-RAG. }
procedure TDLV320GhostTest.Interrupted(const pHome: string);
begin
  Put(pHome + '\U.pas', BUFFER);
  Put(pHome + SAVED_FILE, SAVED);
  Put(pHome + JOURNAL, 'unit=' + Path(pHome + '\U.pas') + #13#10'orig=' + Path(pHome + SAVED_FILE) + #13#10);
end;

function TDLV320GhostTest.Recover(const pHome: string; pExit: Integer): TDLRunResult;
begin
  Result := TDLEngine.Run(['ghost-recover', Path(pHome)], FDir);
  Assert.AreEqual<Integer>(pExit, Result.ExitCode, Result.Both);
end;

procedure TDLV320GhostTest.Kept(const pRun: TDLRunResult; const pFile, pWhy: string);
begin
  Assert.Contains(pRun.Both, 'ghost-recover: KEPT ' + Path(pFile) + ' -- NOT restored: ');
  Assert.Contains(pRun.Both, pWhy);
end;

procedure TDLV320GhostTest.Control_IsRestored;
begin
  Interrupted('A');
  Assert.DoesNotContain(Recover('A', 0).Both, 'ghost-recover: KEPT');
  Holds('A\U.pas', SAVED);
  Holds('A' + CRASH, BUFFER);
  Assert.IsFalse(TFile.Exists(Path('A' + SAVED_FILE)), 'the copy is done');
  Assert.IsFalse(TFile.Exists(Path('A' + JOURNAL)), 'the journal is done');
end;

procedure TDLV320GhostTest.UnitRenamed_KeepsTheText;
var
  VRun: TDLRunResult;
  VTime: Integer;
begin
  Interrupted('A');
  TFile.Move(Path('A\U.pas'), Path('A\UNew.pas'));
  for VTime := 1 to 2 do
  begin
    VRun := Recover('A', 1);
    Kept(VRun, 'A' + SAVED_FILE, 'the unit is not there any more');
    Assert.Contains(VRun.Both, Path('A' + JOURNAL));
    Holds('A' + SAVED_FILE, SAVED);
    Assert.IsTrue(TFile.Exists(Path('A' + JOURNAL)), 'the journal stays');
    Holds('A\UNew.pas', BUFFER);
  end;
  TFile.Move(Path('A\UNew.pas'), Path('A\U.pas'));
  Recover('A', 0);
  Holds('A\U.pas', SAVED);
end;

procedure TDLV320GhostTest.BadJournal_KeepsTheText(const pJournal: string);
begin
  Interrupted('A');
  Put('A' + JOURNAL, pJournal.Replace(HOME, Path('A')));
  Kept(Recover('A', 1), 'A' + SAVED_FILE, 'journal');
  Holds('A' + SAVED_FILE, SAVED);
  Holds('A\U.pas', BUFFER);
  Assert.IsTrue(TFile.Exists(Path('A' + JOURNAL)), 'the journal stays');
end;

procedure TDLV320GhostTest.NoJournal_NamesTheText;
begin
  Interrupted('A');
  TFile.Delete(Path('A' + JOURNAL));
  Kept(Recover('A', 1), 'A' + SAVED_FILE, 'no journal');
  Holds('A' + SAVED_FILE, SAVED);
end;

procedure TDLV320GhostTest.NoText_LeavesTheUnit;
begin
  Interrupted('A');
  TFile.Delete(Path('A' + SAVED_FILE));
  Kept(Recover('A', 1), 'A' + JOURNAL, 'the unit can hold the unsaved text');
  Holds('A\U.pas', BUFFER);
end;

procedure TDLV320GhostTest.CopiedFolder_LeavesTheFirstAlone;
begin
  Interrupted('A');
  TDirectory.Copy(Path('A'), Path('B'));
  Kept(Recover('B', 1), 'B' + SAVED_FILE, 'this folder is a copy or was moved');
  Holds('A\U.pas', BUFFER);
  Holds('A' + SAVED_FILE, SAVED);
  Holds('B\U.pas', BUFFER);
  Holds('B' + SAVED_FILE, SAVED);
  Recover('A', 0);
  Holds('A\U.pas', SAVED);
end;

procedure TDLV320GhostTest.MovedFolder_KeepsTheText;
begin
  Interrupted('A');
  TDirectory.Move(Path('A'), Path('B'));
  Kept(Recover('B', 1), 'B' + SAVED_FILE, 'this folder is a copy or was moved');
  Holds('B' + SAVED_FILE, SAVED);
  Holds('B\U.pas', BUFFER);
  Assert.IsFalse(TDirectory.Exists(Path('A')), 'the old folder is not made again');
end;

procedure TDLV320GhostTest.CrashBuffer_IsNotWrittenOver;
const
  EARLIER = 'unsaved, of an earlier crash';
begin
  Interrupted('A');
  Put('A' + CRASH, EARLIER);
  Recover('A', 0);
  Holds('A' + CRASH, EARLIER);
  Holds('A\_D-RAG\U.pas.2.crash-buffer', BUFFER);
end;

procedure TDLV320GhostTest.NewCheck_KeepsTheOldText;
const
  SOURCE = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
var
  VRun: TDLRunResult;
begin
  Interrupted('A');
  TFile.Delete(Path('A' + JOURNAL));
  Put('A\U.pas', SOURCE);
  Put('A\buffer.txt', SOURCE + '// typed'#13#10);
  Put('A\P.dpr', 'program P;'#13#10'uses'#13#10'  U in ''U.pas'';'#13#10'begin'#13#10'end.'#13#10);
  Put('A\P.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10'  <PropertyGroup><MainSource>P.dpr</MainSource></PropertyGroup>'#13#10 +
    '  <ItemGroup><DCCReference Include="U.pas"/></ItemGroup>'#13#10'</Project>'#13#10);
  VRun := TDLEngine.Run(['ghost-check', Path('A\P.dproj'), '--unit', Path('A\U.pas'), '--buffer', Path('A\buffer.txt'), '--in-place'], Path('A'));
  Holds('A' + SAVED_FILE, SAVED);
  Holds('A\U.pas', SOURCE);
  Assert.IsFalse(TFile.Exists(Path('A\_D-RAG\U.pas.2.ghost-orig')), 'the check cleans up after itself: ' + VRun.Both);
end;

procedure TDLV320GhostTest.Plugin_ShowsEachStateOnce;
const
  FIRST = 'ghost-recover: KEPT C:\a';
  SECOND = 'FAILED to recover C:\b';
  OTHER = #13#10'ghost-recover: 0 file(s) restored.'#13#10;
begin
  Assert.AreEqual(0, Integer(Length(GhostRecoverLines(OTHER, FDir, False))), 'control: nothing to say');
  Assert.AreEqual(FIRST, string.Join('|', GhostRecoverLines(FIRST + OTHER, FDir, False)));
  Assert.Contains(TFile.ReadAllText(Path(GHOST_RECOVER_NOTE), TEncoding.UTF8), FIRST);
  Assert.AreEqual('', string.Join('|', GhostRecoverLines(FIRST + OTHER, FDir, False)), 'the same state at the next start');
  Assert.AreEqual(FIRST, string.Join('|', GhostRecoverLines(FIRST + OTHER, FDir, True)), 'the user asked');
  Assert.AreEqual(FIRST + '|' + SECOND, string.Join('|', GhostRecoverLines(FIRST + #13#10 + SECOND + OTHER, FDir, False)), 'another state');
  Assert.AreEqual(0, Integer(Length(GhostRecoverLines(OTHER, FDir, False))));
  Assert.IsFalse(TFile.Exists(Path(GHOST_RECOVER_NOTE)), 'nothing is left');
  Assert.AreEqual(FIRST, string.Join('|', GhostRecoverLines(FIRST, FDir, False)), 'it came back');
  Assert.StartsWith(FIRST + '|' + Path('none\ghost-recover.txt') + ': ', string.Join('|', GhostRecoverLines(FIRST, Path('none'), False)), 'the note cannot be written');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV320GhostTest);

end.
