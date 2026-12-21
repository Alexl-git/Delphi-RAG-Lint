unit DLT.V210g08.Obsidian;

/// <summary>`graph --format obsidian --output <dir>`: one Markdown note per unit with wikilinks, the community as a tag.</summary>
/// <remarks>Two groups of five units (A1..A5, B1..B5), each unit using the later ones of its group; A5 uses B1. A1 declares
/// the documented class TThing. Category v210g08.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4e7.Common;

type
  /// <summary>Obsidian vault export of the graph verb.</summary>
  [TestFixture]
  [Category('v210g08')]
  TDLV210G08ObsidianTest = class
  strict private
    FFx: TT4e7Fx;
    function Vault(const pDir: string; const pExtra: array of string): Integer;
    function Note(const pDir, pName: string): string;
    function VaultText(const pDir: string): string;
  public
    /// <summary>Writes the ten units and indexes them.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>One note per unit, index.md and one note per community.</summary>
    [Test] procedure OneNotePerUnitAndIndexes;
    /// <summary>The [[links]] of the Uses sections number as many as the links of the json graph; Used by mirrors Uses.</summary>
    [Test] procedure LinkCountEqualsEdges;
    /// <summary>Front matter (folder, community, fan-in, fan-out), the community tag, the class and its summary.</summary>
    [Test] procedure FrontMatterTagAndClasses;
    /// <summary>Two runs give the same bytes.</summary>
    [Test] procedure SameBytesTwice;
    /// <summary>A non-empty folder is refused with exit code 2 and nothing is written; --force writes beside the old file; an empty folder is fine.</summary>
    [Test] procedure NonEmptyFolderIsRefused;
    /// <summary>No --output, a graphify-only flag and --help: exit code 2 or the verb is listed.</summary>
    [Test] procedure WrongUsageIsRefusedAndHelpListsIt;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Types,
  System.Generics.Collections,
  DLT.T2c4.Common;

const
  GROUP_SIZE = 5;
  UNIT_COUNT = 10;
  NOTE_COUNT = UNIT_COUNT + 1 + 2;
  CLASS_SUMMARY = 'Holds the thing.';
  TAG_ID_LENGTH = 1;
  TAG_PREFIX = 'tags:'#10'  - community-';

procedure TDLV210G08ObsidianTest.Setup;
begin
  FFx:= TT4e7Fx.Create('v210g08');
  var Listed: TArray<string>;
  for var Group in ['A', 'B'] do
    for var I:= 1 to GROUP_SIZE do
    begin
      var Deps: string:= '';
      var Calls: string:= '';
      for var J:= I + 1 to GROUP_SIZE do
      begin
        Deps:= Deps + (if Deps = '' then '' else ', ') + Group + IntToStr(J);
        Calls:= Calls + '  P' + Group + IntToStr(J) + ';'#10;
      end;
      if (Group = 'A') and (I = GROUP_SIZE) then
      begin
        Deps:= 'B1';
        Calls:= '  PB1;'#10;
      end;
      var Name: string:= Group + IntToStr(I);
      var Thing: string:= if Name = 'A1' then 'type'#10'  /// <summary>' + CLASS_SUMMARY + '</summary>'#10'  TThing = class'#10'  end;'#10 else '';
      FFx.Put('src\' + Name + '.pas', 'unit ' + Name + ';'#10'interface'#10 + (if Deps = '' then '' else 'uses ' + Deps + ';'#10) + Thing +
        'procedure P' + Name + ';'#10'implementation'#10'procedure P' + Name + ';'#10'begin'#10 + Calls + 'end;'#10'end.'#10);
      Listed:= Listed + ['  ' + Name + ' in ''' + Name + '.pas'''];
    end;
  FFx.Put('src\App.dpr', 'program App;'#10'uses'#10 + string.Join(','#10, Listed) + ';'#10'begin'#10'end.'#10);
  var R: TC4Res:= FFx.IndexProj(FFx.P('src\App.dpr'), FFx.Db, ['--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'index: ' + R.Out);
end;

procedure TDLV210G08ObsidianTest.TearDown;
begin
  FFx.Free;
end;

{ Runs graph --format obsidian into pDir (relative to the scratch folder) and returns the exit code. }
function TDLV210G08ObsidianTest.Vault(const pDir: string; const pExtra: array of string): Integer;
begin
  var Args: TArray<string>:= ['graph', '--db', FFx.Db, '--format', 'obsidian', '--output', FFx.P(pDir)];
  for var Extra in pExtra do Args:= Args + [Extra];
  Result:= FFx.Run(Args).Code;
end;

function TDLV210G08ObsidianTest.Note(const pDir, pName: string): string;
begin
  Result:= TFile.ReadAllText(TPath.Combine(FFx.P(pDir), pName + '.md'), TEncoding.UTF8);
end;

{ Every file of the vault, name then text, in name order. }
function TDLV210G08ObsidianTest.VaultText(const pDir: string): string;
begin
  var Files: TStringDynArray:= TDirectory.GetFiles(FFx.P(pDir), '*.md', TSearchOption.soAllDirectories);
  TArray.Sort<string>(Files);
  Result:= '';
  for var Path in Files do Result:= Result + Path.Substring(Length(FFx.P(pDir))) + #10 + TFile.ReadAllText(Path, TEncoding.UTF8);
end;

procedure TDLV210G08ObsidianTest.OneNotePerUnitAndIndexes;
begin
  Assert.AreEqual(0, Vault('v1', []), 'vault');
  var Written: Integer:= Length(TDirectory.GetFiles(FFx.P('v1'), '*.md', TSearchOption.soAllDirectories));
  Assert.AreEqual(NOTE_COUNT, Written, 'ten units + index + two communities');
  for var Group in ['A', 'B'] do
    for var I:= 1 to GROUP_SIZE do
      Assert.IsTrue(TFile.Exists(FFx.P('v1\' + Group + IntToStr(I) + '.md')), Group + IntToStr(I));
  Assert.IsTrue(TFile.Exists(FFx.P('v1\index.md')), 'index.md');
  Assert.Contains(Note('v1', 'index'), '[[_communities/community-0|Community 0]]');
  var Members: string:= Note('v1', '_communities\community-0') + Note('v1', '_communities\community-1');
  Assert.Contains(Members, '[[A1]]');
  Assert.Contains(Members, '[[B5]]');
end;

procedure TDLV210G08ObsidianTest.LinkCountEqualsEdges;
begin
  Assert.AreEqual(0, Vault('v1', []), 'vault');
  FFx.OutOnly:= True;
  var Json: string:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'json']).Out;
  FFx.OutOnly:= False;
  var Edges: Integer:= (Length(Json) - Length(Json.Replace('"from":"', ''))) div Length('"from":"');
  Assert.IsTrue(Edges > 0, 'control: the json graph has edges');
  var Links: Integer:= 0;
  var Mirrored: Integer:= 0;
  for var Group in ['A', 'B'] do
    for var I:= 1 to GROUP_SIZE do
    begin
      var Text: string:= Note('v1', Group + IntToStr(I));
      var UsesAt: Integer:= Text.IndexOf('## Uses');
      var UsedAt: Integer:= Text.IndexOf('## Used by');
      var UsesBlock: string:= Text.Substring(UsesAt, UsedAt - UsesAt);
      Inc(Links, (Length(UsesBlock) - Length(UsesBlock.Replace('[[', ''))) div 2);
      var UsedBlock: string:= Text.Substring(UsedAt);
      Inc(Mirrored, (Length(UsedBlock) - Length(UsedBlock.Replace('[[', ''))) div 2);
    end;
  Assert.AreEqual(Edges, Links, 'uses links = edges of the json graph');
  Assert.AreEqual(Links, Mirrored, 'used-by links mirror the uses links');
  Assert.Contains(Note('v1', 'A1'), '- [[A2]]');
  Assert.Contains(Note('v1', 'A2'), '- [[A1]]');
end;

procedure TDLV210G08ObsidianTest.FrontMatterTagAndClasses;
begin
  Assert.AreEqual(0, Vault('v1', []), 'vault');
  var A1: string:= Note('v1', 'A1');
  Assert.IsTrue(A1.StartsWith('---'#10'unit: A1'#10'folder: "src"'#10'community: '), 'front matter: ' + A1.Substring(0, 60));
  Assert.Contains(A1, #10'fan_in: 0'#10'fan_out: 4'#10);
  Assert.Contains(Note('v1', 'A2'), #10'fan_in: 1'#10);
  var Tag: string:= A1.Substring(A1.IndexOf(TAG_PREFIX), Length(TAG_PREFIX) + TAG_ID_LENGTH);
  Assert.Contains(Note('v1', 'A2'), Tag);
  Assert.IsFalse(Note('v1', 'B1').Contains(Tag), 'the other group has the other community');
  Assert.Contains(A1, '## Classes'#10#10'- `TThing` -- ' + CLASS_SUMMARY);
  Assert.IsFalse(Note('v1', 'A2').Contains('## Classes'), 'control: no class, no section');
end;

procedure TDLV210G08ObsidianTest.SameBytesTwice;
begin
  Assert.AreEqual(0, Vault('v1', []), 'first');
  Assert.AreEqual(0, Vault('v2', []), 'second');
  Assert.AreEqual(VaultText('v1'), VaultText('v2'));
end;

procedure TDLV210G08ObsidianTest.NonEmptyFolderIsRefused;
begin
  TDirectory.CreateDirectory(FFx.P('empty'));
  Assert.AreEqual(0, Vault('empty', []), 'control: an empty folder is fine');
  FFx.Put('old\keep.txt', 'mine');
  var R: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'obsidian', '--output', FFx.P('old')]);
  Assert.AreEqual(2, R.Code, 'refused: ' + R.Out);
  Assert.Contains(R.Out, 'is not empty');
  var Entries: Integer:= Length(TDirectory.GetFileSystemEntries(FFx.P('old')));
  Assert.AreEqual(1, Entries, 'nothing written');
  Assert.AreEqual(0, Vault('old', ['--force']), 'forced');
  Assert.IsTrue(TFile.Exists(FFx.P('old\A1.md')) and TFile.Exists(FFx.P('old\keep.txt')), 'notes written, the old file kept');
end;

procedure TDLV210G08ObsidianTest.WrongUsageIsRefusedAndHelpListsIt;
begin
  var R: TC4Res:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'obsidian']);
  Assert.AreEqual(2, R.Code, 'no --output: ' + R.Out);
  Assert.Contains(R.Out, 'needs --output');
  R:= FFx.Run(['graph', '--db', FFx.Db, '--format', 'obsidian', '--with-report', '--output', FFx.P('x')]);
  Assert.AreEqual(2, R.Code, 'with-report: ' + R.Out);
  Assert.IsFalse(TDirectory.Exists(FFx.P('x')), 'no folder');
  R:= FFx.Run(['--help']);
  Assert.Contains(R.Out, 'cypher|obsidian');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210G08ObsidianTest);

end.
