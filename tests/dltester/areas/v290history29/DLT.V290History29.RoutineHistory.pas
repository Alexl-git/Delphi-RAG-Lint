unit DLT.V290History29.RoutineHistory;

/// <summary>`routine-history` on small repositories made here, with git and with hg, and the hover card, the site, the repair order and @since that use it.</summary>
/// <remarks>Category v290history29. Three invented people. UWork: Alpha was never changed after its first commit; Beta was changed by a second
/// person under two spellings; Gamma holds an edit that is not committed. UMoved was UBefore. Loose is not tracked. Needs git and hg on PATH.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The verb and its readers.</summary>
  [TestFixture]
  [Category('v290history29')]
  TDLV290RoutineHistoryTest = class
  private
    FFx: TC4Fx;
    FDbs: array[0..2] of string;
    { what the run on stderr said: how many files were read }
    FSaid: string;
    function Ask(const pDb: string; pExit: Integer; const pMore: array of string): string;
    function Routine(const pDb, pName: string): string;
    procedure MakeProject(const pFolder, pTool: string);
    procedure Replace(const pFile, pOld, pNew: string);
    procedure NoNameIn(const pText, pWhere: string);
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Per routine: day and person of the last change, number of changes and people, lines not committed. A renamed unit keeps its people.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure Table_LastChangePerRoutine(pDb: Integer);
    /// <summary>A second run reads no file: it only asks which commit the working copy stands on.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure Store_UnchangedFilesAreNotReadAgain(pDb: Integer);
    /// <summary>The same text can get another history: a pending edit is committed, a change is taken back. Only the files of those commits are read again.</summary>
    [Test] [TestCase('git', 'git')] [TestCase('hg', 'hg')]
    procedure Store_SameTextOtherHistory(const pTool: string);
    /// <summary>A change of the .mailmap reads everything again; a damaged store counts as none.</summary>
    [Test] procedure Store_MailmapAndDamage;
    /// <summary>The commits a team told git blame to pass over are passed over; a setting that stops git is named, not taken for "no history".</summary>
    [Test] procedure Git_CommitsToPassOver;
    /// <summary>A file changed after it was indexed has no answer until it is indexed.</summary>
    [Test] procedure Store_StaleFile;
    /// <summary>--max-files stops, says so, and the next run goes on.</summary>
    [Test] [TestCase('git', 'git')] [TestCase('hg', 'hg')]
    procedure Limit_NextRunGoesOn(const pTool: string);
    /// <summary>With --no-names no form of the answer holds a name; the store holds no address.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure NoNames_NothingLeaks(pDb: Integer);
    /// <summary>The same repository gives the same bytes, from git and from the store.</summary>
    [Test] procedure Answer_IsStable;
    /// <summary>A folder without a repository: exit 1 and the reason.</summary>
    [Test] procedure NoHistory_ExitsOne;
    /// <summary>--name and --in narrow the list; wrong flags are refused.</summary>
    [Test] procedure Usage_FiltersAndRefusals;
    /// <summary>The hover card has the line once the history was read, and loses it when the text has changed.</summary>
    [Test] [TestCase('git', 'git')] [TestCase('hg', 'hg')]
    procedure Hover_LastChanged(const pTool: string);
    /// <summary>`site --history` shows it, --no-names shows letters, and without the flag there is nothing.</summary>
    [Test] procedure Site_LastChanged;
    /// <summary>The repair order rates a routine by the commits of its own lines and says so; the unit keeps those of the file.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure RepairOrder_RoutineHasItsOwnChange(pDb: Integer);
    /// <summary>Where the file could not be read line by line the routine has the value of the file, and says so.</summary>
    [Test] procedure RepairOrder_FileValueIsNamed;
    /// <summary>`document --since` dates a declaration in an hg working copy, and not one that is not committed.</summary>
    [Test] procedure Since_Hg;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T4fs2.Common;

const
  TOOL_MS = 120000;
  VERB = 'routine-history';
  TOLERANCE = 0.0006;
  GIT_DB = 0;
  NO_VCS_DB = 2;
  ADA = 'Ada North';
  BEN = 'Ben South';
  CLEO = 'Cl'#233'o West';
  FOLDERS: array[0..2] of string = ('g', 'h', 'n');
  TOOLS: array[0..2] of string = ('git', 'hg', '');
  SECRETS: array[0..5] of string = ('North', 'South', 'West', 'Ada', 'bsouth', 'example.invalid');
  WORK_UNIT = 'unit UWork;'#13#10'interface'#13#10'procedure Alpha;'#13#10'procedure Beta;'#13#10'procedure Gamma;'#13#10'implementation'#13#10
    + 'procedure Alpha;'#13#10'begin'#13#10'  Beta;'#13#10'end;'#13#10
    + 'procedure Beta;'#13#10'begin'#13#10'  Gamma;'#13#10'  Gamma;'#13#10'end;'#13#10
    + 'procedure Gamma;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;

function RunTool(const pDir, pTool: string; const pArgs: array of string): string;
begin
  var R:= TDLProcess.Run(pTool + '.exe', pArgs, pDir, TOOL_MS);
  if R.ExitCode <> 0 then
    raise EInvalidOpException.Create(pTool + ' failed in ' + pDir + ': ' + R.Both);
  Result:= R.StdOut.Trim;
end;

procedure Commit(const pDir, pTool, pDay, pWho, pMail: string);
begin
  if pTool = 'git' then
  begin
    RunTool(pDir, 'git', ['add', '-A', '--', '.']);
    Winapi.Windows.SetEnvironmentVariable('GIT_AUTHOR_DATE', PChar(pDay + 'T12:00:00+0000'));
    Winapi.Windows.SetEnvironmentVariable('GIT_COMMITTER_DATE', PChar(pDay + 'T12:00:00+0000'));
    try
      RunTool(pDir, 'git', ['commit', '-q', '--author', pWho + ' <' + pMail + '>', '-m', 'change by ' + pWho]);
    finally
      Winapi.Windows.SetEnvironmentVariable('GIT_AUTHOR_DATE', nil);
      Winapi.Windows.SetEnvironmentVariable('GIT_COMMITTER_DATE', nil);
    end;
  end
  else
  begin
    RunTool(pDir, 'hg', ['addremove', '-q']);
    RunTool(pDir, 'hg', ['commit', '-q', '-u', pWho + ' <' + pMail + '>', '-d', pDay + ' 12:00 +0000', '-m', 'change by ' + pWho]);
  end;
end;

procedure TDLV290RoutineHistoryTest.Replace(const pFile, pOld, pNew: string);
begin
  var Path:= FFx.P(pFile);
  var Text:= TFile.ReadAllText(Path, TEncoding.ASCII);
  Assert.IsTrue(Text.Contains(pOld), pOld + ' in ' + pFile);
  TFile.WriteAllText(Path, Text.Replace(pOld, pNew), TEncoding.ASCII);
end;

procedure TDLV290RoutineHistoryTest.MakeProject(const pFolder, pTool: string);
begin
  FFx.Put(pFolder + '\UWork.pas', WORK_UNIT);
  if pTool = '' then
    Exit;
  var Dir:= FFx.P(pFolder);
  if pTool = 'git' then
  begin
    RunTool(Dir, 'git', ['init', '-q']);
    RunTool(Dir, 'git', ['config', 'user.name', 'committer']);
    RunTool(Dir, 'git', ['config', 'user.email', 'committer@build.invalid']);
    RunTool(Dir, 'git', ['config', 'core.autocrlf', 'false']);
    RunTool(Dir, 'git', ['config', 'commit.gpgsign', 'false']);
  end
  else
    RunTool(Dir, 'hg', ['init']);
  TFile.WriteAllBytes(FFx.P(pFolder + '\.mailmap'), TEncoding.UTF8.GetBytes(BEN + ' <ben@example.invalid> <bsouth@example.invalid>'#10));
  FFx.Put(pFolder + '\UBefore.pas', WORK_UNIT.Replace('unit UWork', 'unit UBefore').Replace('Alpha', 'First').Replace('Beta', 'Second').Replace('Gamma', 'Third'));
  Commit(Dir, pTool, '2024-01-10', ADA, 'ada@example.invalid');
  Replace(pFolder + '\UWork.pas', '  Gamma;'#13#10'  Gamma;', '  Gamma;'#13#10'  Gamma; { twice }');
  Commit(Dir, pTool, '2024-03-01', BEN, 'ben@example.invalid');
  Replace(pFolder + '\UWork.pas', '  Gamma;'#13#10'  Gamma; {', '  Gamma; { once }'#13#10'  Gamma; {');
  Commit(Dir, pTool, '2025-05-01', 'bsouth', 'bsouth@example.invalid');
  TFile.Move(FFx.P(pFolder + '\UBefore.pas'), FFx.P(pFolder + '\UMoved.pas'));
  if pTool = 'hg' then
    RunTool(Dir, 'hg', ['mv', '--after', 'UBefore.pas', 'UMoved.pas']);
  Replace(pFolder + '\UMoved.pas', 'unit UBefore', 'unit UMoved');
  Replace(pFolder + '\UMoved.pas', 'begin'#13#10'end;', 'begin'#13#10'  { by Cleo }'#13#10'end;');
  Commit(Dir, pTool, '2025-06-01', CLEO, 'cleo@example.invalid');
end;

procedure TDLV290RoutineHistoryTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290history29');
  for var I:= 0 to High(FOLDERS) do
  begin
    MakeProject(FOLDERS[I], TOOLS[I]);
    { edited and not committed; and a file nobody told git or hg about }
    Replace(FOLDERS[I] + '\UWork.pas', 'procedure Gamma;'#13#10'begin'#13#10, 'procedure Gamma;'#13#10'begin'#13#10'  { new }'#13#10);
    FFx.Put(FOLDERS[I] + '\ULoose.pas', 'unit ULoose;'#13#10'interface'#13#10'procedure Loose;'#13#10'implementation'#13#10
      + 'procedure Loose;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
    FDbs[I]:= FFx.P(FOLDERS[I] + '.sqlite');
    FFx.Index(FFx.P(FOLDERS[I]), FDbs[I]);
  end;
end;

procedure TDLV290RoutineHistoryTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV290RoutineHistoryTest.Ask(const pDb: string; pExit: Integer; const pMore: array of string): string;
begin
  var Args: TArray<string>:= [VERB, '--db', pDb];
  for var A in pMore do
    Args:= Args + [A];
  var R:= TDLProcess.Run(TS2.Exe, Args, FFx.Work, TOOL_MS);
  Assert.AreEqual(pExit, R.ExitCode, R.Both);
  FSaid:= R.Both.Substring(0, R.Both.Length).Replace(R.StdOut, '');
  Result:= R.StdOut;
end;

{ 'day|person|changes|people|lines not committed', '' when the routine is not in the answer }
function TDLV290RoutineHistoryTest.Routine(const pDb, pName: string): string;
begin
  Result:= '';
  var Doc:= TJSONObject.ParseJSONValue(Ask(pDb, 0, ['--json', '--top', '0']));
  try
    Assert.IsTrue(Doc is TJSONObject, 'one JSON object');
    for var V in Doc.GetValue<TJSONArray>('routines') do
      if V.GetValue<string>('name') = pName then
        Result:= string.Join('|', [V.GetValue<string>('last_changed', '-'), V.GetValue<string>('last_author', '-'), V.GetValue<string>('changes'),
          V.GetValue<string>('people'), V.GetValue<string>('lines_not_committed')]);
  finally
    Doc.Free;
  end;
end;

procedure TDLV290RoutineHistoryTest.NoNameIn(const pText, pWhere: string);
begin
  for var Secret in SECRETS do
    Assert.IsFalse(pText.Contains(Secret), Secret + ' in ' + pWhere);
end;

procedure TDLV290RoutineHistoryTest.Table_LastChangePerRoutine(pDb: Integer);
begin
  var Db:= FDbs[pDb];
  Assert.AreEqual('2024-01-10|Ada North|1|1|0', Routine(Db, 'UWork.Alpha'));
  Assert.AreEqual('2025-05-01|Ben South|3|2|0', Routine(Db, 'UWork.Beta'), 'two spellings of one person');
  Assert.AreEqual('2024-01-10|Ada North|1|1|1', Routine(Db, 'UWork.Gamma'), 'one line is not committed');
  Assert.AreEqual('2024-01-10|Ada North|1|1|0', Routine(Db, 'UMoved.First'), 'the rename changed no line of it');
  Assert.AreEqual('2025-06-01|' + CLEO + '|2|2|0', Routine(Db, 'UMoved.Third'));
  Assert.AreEqual('', Routine(Db, 'ULoose.Loose'), 'not tracked');
  var Text:= Ask(Db, 0, []);
  Assert.Contains(Text, 'UWork.Beta  2025-05-01 by Ben South; 3 changes by 2 people in its lines');
  Assert.Contains(Text, 'UWork.Gamma  2024-01-10 by Ada North; 1 change by 1 person in its lines; 1 line not committed');
  Assert.Contains(Text, 'history: ' + TOOLS[pDb] + '; 6 routine(s) with a history, 1 without');
  Assert.Contains(Text, 'one that only removed lines leaves no trace');
  Assert.IsTrue(Text.IndexOf('UMoved.Third') < Text.IndexOf('UWork.Beta'), 'the newest change first');
end;

procedure TDLV290RoutineHistoryTest.Store_UnchangedFilesAreNotReadAgain(pDb: Integer);
begin
  Ask(FDbs[pDb], 0, []);
  Ask(FDbs[pDb], 0, []);
  { one start for the commit, one for the list of files because ULoose is not in the store }
  Assert.Contains(FSaid, '0 file(s) read, 2 from the store, 2 start(s) of git or hg');
  TFile.Delete(FDbs[pDb] + '.routine-history.txt');
  Ask(FDbs[pDb], 0, []);
  { positive control: git needs a start per file, hg one for both }
  Assert.Contains(FSaid, Format('2 file(s) read, 0 from the store, %d start(s) of git or hg', [if TOOLS[pDb] = 'git' then 4 else 3]));
end;

procedure TDLV290RoutineHistoryTest.Store_SameTextOtherHistory(const pTool: string);
begin
  var Folder:= 's' + pTool;
  var Dir:= FFx.P(Folder);
  var Db:= FFx.P(Folder + '.sqlite');
  MakeProject(Folder, pTool);
  Replace(Folder + '\UWork.pas', '  Beta;', '  Beta; { a }');
  FFx.Index(Dir, Db);
  Assert.AreEqual('2024-01-10|Ada North|1|1|1', Routine(Db, 'UWork.Alpha'));
  { the pending edit is committed: not one byte of the file changes }
  Commit(Dir, pTool, '2025-07-01', CLEO, 'cleo@example.invalid');
  Assert.AreEqual('2025-07-01|' + CLEO + '|2|2|0', Routine(Db, 'UWork.Alpha'));
  Assert.Contains(FSaid, '1 file(s) read, 1 from the store');
  { another text and back again: the line now comes from the commit that took the change back }
  Replace(Folder + '\UWork.pas', '{ a }', '{ b }');
  Commit(Dir, pTool, '2025-08-01', BEN, 'ben@example.invalid');
  Replace(Folder + '\UWork.pas', '{ b }', '{ a }');
  Commit(Dir, pTool, '2025-09-01', ADA, 'ada@example.invalid');
  Assert.AreEqual('2025-09-01|Ada North|2|1|0', Routine(Db, 'UWork.Alpha'));
  Assert.Contains(FSaid, '1 file(s) read, 1 from the store');
  { a history that was written anew: the commit of the store is gone }
  var Store:= Db + '.routine-history.txt';
  var Text:= TFile.ReadAllText(Store, TEncoding.UTF8);
  var Head:= Text.Split([#10])[1].Split([#9])[2];
  TFile.WriteAllBytes(Store, TEncoding.UTF8.GetBytes(Text.Replace(Head, StringOfChar('1', Head.Length))));
  Assert.AreEqual('2025-09-01|Ada North|2|1|0', Routine(Db, 'UWork.Alpha'));
  Assert.Contains(FSaid, '2 file(s) read, 0 from the store');
end;

procedure TDLV290RoutineHistoryTest.Store_MailmapAndDamage;
begin
  MakeProject('m', 'hg');
  var Db:= FFx.P('m.sqlite');
  FFx.Index(FFx.P('m'), Db);
  Assert.AreEqual('2025-05-01|Ben South|3|2|0', Routine(Db, 'UWork.Beta'));
  TFile.Delete(FFx.P('m\.mailmap'));
  Assert.AreEqual('2025-05-01|bsouth|3|3|0', Routine(Db, 'UWork.Beta'), 'without the .mailmap');
  Assert.Contains(FSaid, '2 file(s) read, 0 from the store');
  var Store:= Db + '.routine-history.txt';
  TFile.WriteAllText(Store, TFile.ReadAllText(Store, TEncoding.UTF8) + 'f'#9'half a line', TEncoding.ASCII);
  Assert.AreEqual('2025-05-01|bsouth|3|3|0', Routine(Db, 'UWork.Beta'));
  Assert.Contains(FSaid, '2 file(s) read, 0 from the store');
end;

procedure TDLV290RoutineHistoryTest.Git_CommitsToPassOver;
begin
  MakeProject('b', 'git');
  var Dir:= FFx.P('b');
  var Db:= FFx.P('b.sqlite');
  FFx.Index(Dir, Db);
  RunTool(Dir, 'git', ['config', 'blame.ignoreRevsFile', 'pass-over']);
  Ask(Db, 2, []); // a failing git is no answer
  Assert.Contains(FSaid, 'pass-over', 'git says what is wrong with the setting');
  FFx.Put('b\pass-over', RunTool(Dir, 'git', ['log', '--no-mailmap', '--format=%H', '--author=bsouth']) + #10);
  Assert.AreEqual('2024-03-01|Ben South|2|2|0', Routine(Db, 'UWork.Beta'));
end;

procedure TDLV290RoutineHistoryTest.Store_StaleFile;
begin
  MakeProject('t', 'git');
  var Db:= FFx.P('t.sqlite');
  FFx.Index(FFx.P('t'), Db);
  FFx.Put('t\UWork.pas', '// one more line'#13#10 + TFile.ReadAllText(FFx.P('t\UWork.pas'), TEncoding.ASCII));
  Assert.AreEqual('', Routine(Db, 'UWork.Beta'), 'the lines of the index are not the lines of the file');
  Assert.Contains(FSaid, '1 file(s) changed after they were indexed: reindex first');
  Assert.AreEqual('2025-06-01|' + CLEO + '|2|2|0', Routine(Db, 'UMoved.Third'), 'the other file is not affected');
  FFx.Index(FFx.P('t'), Db);
  Assert.AreEqual('2025-05-01|Ben South|3|2|0', Routine(Db, 'UWork.Beta'));
end;

procedure TDLV290RoutineHistoryTest.Limit_NextRunGoesOn(const pTool: string);
begin
  var Folder:= 'l' + pTool;
  MakeProject(Folder, pTool);
  var Db:= FFx.P(Folder + '.sqlite');
  FFx.Index(FFx.P(Folder), Db);
  Ask(Db, 0, ['--max-files', '1']);
  Assert.Contains(FSaid, '1 file(s) read, 0 from the store');
  Assert.Contains(FSaid, '1 file(s) left for the next run');
  Ask(Db, 0, ['--max-files', '1']);
  Assert.Contains(FSaid, '1 file(s) read, 1 from the store');
  Assert.IsFalse(FSaid.Contains('left for the next run'), FSaid);
end;

procedure TDLV290RoutineHistoryTest.NoNames_NothingLeaks(pDb: Integer);
begin
  for var Form in ['--json', '--top'] do
  begin
    var More: TArray<string>:= [Form];
    if Form = '--top' then
      More:= More + ['0'];
    { positive control: the same search finds the names without the switch }
    Assert.IsTrue(Ask(FDbs[pDb], 0, More).Contains('North'), Form);
    var Hidden:= Ask(FDbs[pDb], 0, More + ['--no-names']);
    NoNameIn(Hidden + FSaid, Form);
    Assert.IsTrue(Hidden.Contains('A1') and Hidden.Contains('A3'), 'letters: ' + Hidden);
  end;
  var Store:= TFile.ReadAllText(FDbs[pDb] + '.routine-history.txt', TEncoding.UTF8);
  Assert.IsTrue(Store.Contains(ADA), 'the store holds the names');
  Assert.IsFalse(Store.Contains('example.invalid'), 'but no address');
end;

procedure TDLV290RoutineHistoryTest.Answer_IsStable;
begin
  var Db:= FDbs[GIT_DB];
  for var Form in ['--json', '--no-names'] do
  begin
    TFile.Delete(Db + '.routine-history.txt');
    var First:= Ask(Db, 0, [Form]);
    Assert.AreEqual(First, Ask(Db, 0, [Form]), Form);
  end;
end;

procedure TDLV290RoutineHistoryTest.NoHistory_ExitsOne;
begin
  Assert.AreEqual('', Ask(FDbs[NO_VCS_DB], 1, []).Trim);
  Assert.Contains(FSaid, '2 file(s) without a history (not tracked, or in no working copy)');
end;

procedure TDLV290RoutineHistoryTest.Usage_FiltersAndRefusals;
begin
  var Db:= FDbs[GIT_DB];
  var Text:= Ask(Db, 0, ['--name', 'moved.']);
  Assert.IsTrue(Text.Contains('UMoved.Third') and not Text.Contains('UWork.'), Text);
  Text:= Ask(Db, 0, ['--in', FFx.P('g\UWork')]);
  Assert.IsTrue(Text.Contains('UWork.Beta') and not Text.Contains('UMoved.'), Text);
  Assert.Contains(Ask(Db, 0, ['--top', '1']), 'the newest 1 of 6 (--top 0 = all)');
  Ask(Db, 1, ['--name', 'NoSuchRoutine']);
  Ask(Db, 2, ['--top', 'many']);
  Ask(Db, 2, ['--name']);
  Ask(FFx.P('none.sqlite'), 2, []);
  Ask(Db, 3, ['--colour']);
  { a narrowed run keeps what the store holds of the other files }
  Ask(Db, 0, []);
  Assert.Contains(FSaid, '0 file(s) read, 2 from the store');
end;

procedure TDLV290RoutineHistoryTest.Hover_LastChanged(const pTool: string);
begin
  var Folder:= 'v' + pTool;
  MakeProject(Folder, pTool);
  var Db:= FFx.P(Folder + '.sqlite');
  FFx.Index(FFx.P(Folder), Db);
  FFx.OutOnly:= True;
  for var Form in ['md', 'json'] do
    Assert.IsFalse(FFx.Run(['hover', '--qname', 'UWork.Beta', '--db', Db, '--format', Form]).Out.Contains('Last changed'), 'nothing was read yet: ' + Form);
  Ask(Db, 0, []);
  for var Form in ['md', 'json'] do
    Assert.Contains(FFx.Run(['hover', '--qname', 'UWork.Beta', '--db', Db, '--format', Form]).Out, 'Last changed: 2025-05-01 by Ben South; 3 changes by 2 people in its lines');
  { a line above Beta: the store does not fit the text of the index any more }
  Replace(Folder + '\UWork.pas', 'procedure Alpha;'#13#10'begin', 'procedure Alpha;'#13#10'{ more }'#13#10'begin');
  FFx.Index(FFx.P(Folder), Db);
  Assert.IsFalse(FFx.Run(['hover', '--qname', 'UWork.Beta', '--db', Db, '--format', 'md']).Out.Contains('Last changed'), 'no answer is better than a wrong one');
end;

procedure TDLV290RoutineHistoryTest.Site_LastChanged;

  function PageText(const pMore: array of string): string;
  begin
    var Dir:= FFx.P('site');
    var Args: TArray<string>:= ['site', '--db', FDbs[GIT_DB], '--output', Dir];
    for var A in pMore do
      Args:= Args + [A];
    var R:= FFx.Run(Args);
    Assert.AreEqual(0, R.Code, R.Out);
    Result:= '';
    for var F in TDirectory.GetFiles(Dir, '*.html', TSearchOption.soAllDirectories) do
      Result:= Result + TFile.ReadAllText(F, TEncoding.UTF8);
  end;

begin
  Assert.Contains(PageText(['--history']), 'last changed</span> 2025-05-01 by Ben South; 3 changes by 2 people in its lines');
  var Hidden:= PageText(['--history', '--no-names']);
  Assert.IsTrue(Hidden.Contains('last changed</span> 2025-05-01 by A'), 'letters');
  NoNameIn(Hidden, 'the pages');
  Assert.IsFalse(PageText([]).Contains('last changed'), 'only when asked for');
  Assert.AreEqual(2, FFx.Run(['site', '--db', FDbs[GIT_DB], '--output', FFx.P('site'), '--no-names']).Code);
end;

procedure TDLV290RoutineHistoryTest.RepairOrder_RoutineHasItsOwnChange(pDb: Integer);
begin
  FFx.OutOnly:= True;
  var Path:= FFx.P(FOLDERS[pDb] + '\UWork.pas').Replace('\', '\\');
  var Findings:= FOLDERS[pDb] + '-findings.json';
  FFx.Put(Findings, Format('[{"rule":"made-up","severity":"warning","file_path":"%0:s","start_line":9,"message":"in Alpha"},'
    + '{"rule":"made-up","severity":"warning","file_path":"%0:s","start_line":13,"message":"in Beta"}]', [Path]));
  var Args: TArray<string>:= ['metrics', '--repair-order', '--db', FDbs[pDb], '--findings', FFx.P(Findings)];
  var Answer:= FFx.Run(Args + ['--json']);
  Assert.AreEqual(0, Answer.Code, Answer.Out);
  var Doc:= TJSONObject.ParseJSONValue(Answer.Out);
  try
    { newest commit 2025-06-01, half-life 90 days, half 10: Alpha has one commit 508 days old, Beta also those 457 and 31 days old }
    var First:= Doc.GetValue<TJSONObject>('routines[0]');
    var Second:= Doc.GetValue<TJSONObject>('routines[1]');
    Assert.AreEqual('UWork.Beta', First.GetValue<string>('name'), 'the routine that was changed comes first');
    Assert.AreEqual('routine', First.GetValue<string>('change_from'));
    Assert.AreEqual(3, Integer(First.GetValue<TJSONArray>('commits').Count));
    Assert.AreEqual('routine', Second.GetValue<string>('change_from'));
    Assert.AreEqual(1, Integer(Second.GetValue<TJSONArray>('commits').Count));
    Assert.AreEqual(0.020 / 10.020, Second.GetValue<Double>('factors.change'), TOLERANCE);
    Assert.AreEqual(3, Integer(Doc.GetValue<TJSONArray>('units[0].commits').Count), 'the unit has the commits of its file');
  finally
    Doc.Free;
  end;
  var Text:= FFx.Run(Args).Out;
  Assert.Contains(Text, 'its lines come from 1 commit, 0 of them in the last 90 days');
  Assert.Contains(Text, 'For a routine s = the commits its lines come from');
  Assert.Contains(FFx.Run(Args + ['--html']).Out, 'Commits of the routine');
end;

procedure TDLV290RoutineHistoryTest.RepairOrder_FileValueIsNamed;
begin
  FFx.OutOnly:= True;
  MakeProject('f', 'git');
  var Db:= FFx.P('f.sqlite');
  FFx.Index(FFx.P('f'), Db);
  FFx.Put('f-findings.json', Format('[{"rule":"made-up","severity":"warning","file_path":"%s","start_line":9,"message":"in Alpha"}]',
    [FFx.P('f\UWork.pas').Replace('\', '\\')]));
  Replace('f\UWork.pas', 'unit UWork;', 'unit UWork; { edited }');
  var Text:= FFx.Run(['metrics', '--repair-order', '--db', Db, '--findings', FFx.P('f-findings.json')]).Out;
  Assert.Contains(Text, 'not read line by line, its file has 3 commits');
  Assert.Contains(Text, 'note: history: 1 file(s) changed after they were indexed; their routines have the C of the file');
end;

procedure TDLV290RoutineHistoryTest.Since_Hg;
begin
  MakeProject('d', 'hg');
  Replace('d\UWork.pas', 'procedure Gamma;'#13#10'implementation', 'procedure Gamma;'#13#10'procedure Delta;'#13#10'implementation');
  Replace('d\UWork.pas', 'end.', 'procedure Delta;'#13#10'begin'#13#10'end;'#13#10'end.');
  var Db:= FFx.P('d.sqlite');
  FFx.Index(FFx.P('d'), Db);
  var Args: TArray<string>:= ['document', '--unit', FFx.P('d\UWork.pas'), '--db', Db, '--apply', '--since', '--no-backup'];
  var R:= FFx.Run(Args);
  Assert.AreEqual(0, R.Code, R.Out);
  var Text:= TFile.ReadAllText(FFx.P('d\UWork.pas'), TEncoding.ASCII);
  Assert.AreEqual(3, Integer(Length(Text.Split(['<since>2024-01-10</since>']))) - 1, 'Alpha, Beta and Gamma, not Delta: ' + Text);
  Assert.AreEqual(3, Integer(Length(Text.Split(['<since>']))) - 1, 'nothing else');
  { the comments moved the declarations: the dates stay }
  FFx.Index(FFx.P('d'), Db);
  FFx.Run(Args);
  Assert.AreEqual(Text, TFile.ReadAllText(FFx.P('d\UWork.pas'), TEncoding.ASCII), 'a second run changes nothing');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290RoutineHistoryTest);

end.
