unit DLT.V290Knowmap29.KnowledgeMap;

/// <summary>`ask knowledge-map` on a small repository made here, once with git and once with hg: who changed each unit, and which units depend on one person.</summary>
/// <remarks>Category v290knowmap29. Three invented people, six units and one generated unit; every expected number can be counted in MakeProject.
/// UBase: 90 % Ada, the other person only long ago -> single owner. UBusy: 90 % Cleo, but Ada changed it last month -> no single owner.
/// UNew was UOldName; UIdle moved out of a folder in a commit over 40 files. Needs git and hg on PATH.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The map as text, JSON and page, and the explorer measure.</summary>
  [TestFixture]
  [Category('v290knowmap29')]
  TDLV290KnowledgeMapTest = class
  private
    FFx: TC4Fx;
    FDbs: array[0..3] of string;
    function Ask(pDb, pExit: Integer; const pMore: array of string): string;
    function Json(pDb: Integer; const pMore: array of string): TJSONObject;
    class function Table(pDoc: TJSONObject): string;
    class function Joined(pDoc: TJSONObject; const pPath: string): string;
    procedure NoNameIn(const pText, pWhere: string);
    procedure NoPathIn(const pText, pWhere: string);
    procedure MakeProject(const pFolder, pTool: string);
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Per unit: users, people, commits, commits of the last 12 months, last day. The renamed unit keeps its older commits.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure Table_PeoplePerUnit(pDb: Integer);
    /// <summary>The most used unit with a single owner is first; 90 % with a second person in the last year is no single owner.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure SingleOwner_MostUsedFirst(pDb: Integer);
    /// <summary>--if-leaves lists the units that nobody else changed, and none for a person who shares every unit.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure IfLeaves_UnitsWithoutOtherAuthor(pDb: Integer);
    /// <summary>A name the history does not hold is refused with exit 1 and the names it knows; with --no-names without any name.</summary>
    [Test] procedure IfLeaves_UnknownPerson;
    /// <summary>With --no-names no form of the answer and no file of the bundle holds a name, an address, a drive letter or a user folder.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure NoNames_NothingLeaks(pDb: Integer);
    /// <summary>Units of two repositories and of none under one folder: with --no-names each path starts in its repository, or is a file name.</summary>
    [Test] procedure NoNames_PathsStartInTheRepository;
    /// <summary>A letter of an earlier answer can be given to --if-leaves.</summary>
    [Test] procedure NoNames_LetterLeaves;
    /// <summary>The generated unit and the commit over 40 files are left out and counted; the renames are counted.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure LeftOut_IsCounted(pDb: Integer);
    /// <summary>--since reads only later commits; the units without one are named, not hidden.</summary>
    [Test] procedure Since_UnitsWithoutHistory;
    /// <summary>A folder without a repository is refused: exit 1 and the reason.</summary>
    [Test] procedure Refusal_NoHistory;
    /// <summary>The same repository gives the same bytes as JSON and as page.</summary>
    [Test] procedure Answer_IsStable;
    /// <summary>The text says what the map is, what the numbers cannot tell and how each is made; it has no total per person.</summary>
    [Test] procedure Text_LimitsAndFormulas;
    /// <summary>The page fetches nothing, follows light and dark, holds no full path and is 7-bit.</summary>
    [Test] procedure Page_StandsAlone;
    /// <summary>The flags of the map are refused for another question, and --json with --html.</summary>
    [Test] procedure Usage_Refusals;
    /// <summary>`explorer --owners` adds the number of authors, without a name; without the flag there is none.</summary>
    [Test] [TestCase('git', '0')] [TestCase('hg', '1')]
    procedure Explorer_NumberOfAuthors(pDb: Integer);
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.Process;

const
  TOOL_MS = 120000;
  GIT_DB = 0;
  NO_VCS_DB = 2;
  ALL_DB = 3;
  BULK_FILES = 45;
  BASE_TOUCHES = 8;
  QUESTION = 'knowledge-map';
  ADA = 'Ada North';
  BEN = 'Ben South';
  CLEO = 'Cl'#233'o West';
  FOLDERS: array[0..2] of string = ('g', 'h', 'n');
  TOOLS: array[0..2] of string = ('git', 'hg', '');
  { every part of a name and an address used in the repository }
  SECRETS: array[0..6] of string = ('North', 'South', 'West', 'Ada', 'bsouth', 'cwest', 'example.invalid');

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

{ A unit long enough that a new name in line 1 leaves it the same file for git. }
function UnitText(const pName, pUses: string): string;
begin
  Result:= 'unit ' + pName + ';'#13#10'interface'#13#10;
  if pUses <> '' then
    Result:= Result + 'uses ' + pUses + ';'#13#10;
  Result:= Result + 'procedure Work(A: Integer);'#13#10'procedure Rest;'#13#10'implementation'#13#10
    + 'procedure Work(A: Integer);'#13#10'begin'#13#10'  if A > 1 then'#13#10'    Rest;'#13#10'end;'#13#10
    + 'procedure Rest;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
end;

procedure TDLV290KnowledgeMapTest.MakeProject(const pFolder, pTool: string);

  procedure Put(const pUnit, pUses: string);
  begin
    FFx.Put(pFolder + '\' + pUnit + '.pas', UnitText(ExtractFileName(pUnit), pUses));
  end;

  procedure Touch(const pUnit, pTag: string);
  begin
    var F:= FFx.P(pFolder + '\' + pUnit + '.pas');
    TFile.WriteAllText(F, TFile.ReadAllText(F, TEncoding.ASCII) + '{ ' + pTag + ' }'#13#10, TEncoding.ASCII);
  end;

  procedure MoveUnit(const pFrom, pTo: string);
  begin
    TFile.Move(FFx.P(pFolder + '\' + pFrom + '.pas'), FFx.P(pFolder + '\' + pTo + '.pas'));
    if pTool = 'hg' then
      RunTool(FFx.P(pFolder), 'hg', ['mv', '--after', pFrom + '.pas', pTo + '.pas']);
  end;

begin
  Put('UBase', '');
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
  { two spellings of a person: another address, and another name with an address that a team shares }
  TFile.WriteAllBytes(FFx.P(pFolder + '\.mailmap'), TEncoding.UTF8.GetBytes('# people'#10 + BEN + ' <ben@example.invalid> <bsouth@example.invalid>'#10
    + CLEO + ' <cleo@example.invalid> cwest <team@example.invalid>'#10));
  Put('UOldName', 'UBase, UMid');
  Put('UShared', 'UBase');
  Put('UGen_TLB', '');
  Commit(Dir, pTool, '2024-01-10', ADA, 'ada@example.invalid');
  Put('UMid', 'UBase');
  Put('old\UIdle', 'UMid');
  Commit(Dir, pTool, '2024-02-01', BEN, 'ben@example.invalid');
  Touch('UMid', 'm2');
  Commit(Dir, pTool, '2024-03-01', 'bsouth', 'bsouth@example.invalid');
  Touch('UOldName', 'o2');
  Commit(Dir, pTool, '2024-04-01', BEN, 'ben@example.invalid');
  Touch('UBase', 'b0');
  Commit(Dir, pTool, '2024-05-01', BEN, 'ben@example.invalid');
  for var I:= 1 to BASE_TOUCHES do
  begin
    Touch('UBase', 'b' + IntToStr(I));
    Commit(Dir, pTool, Format('2024-06-%.2d', [I]), ADA, 'ada@example.invalid');
  end;
  MoveUnit('UOldName', 'UNew');
  var F:= FFx.P(pFolder + '\UNew.pas');
  TFile.WriteAllText(F, TFile.ReadAllText(F, TEncoding.ASCII).Replace('unit UOldName', 'unit UNew'), TEncoding.ASCII);
  Commit(Dir, pTool, '2025-09-01', ADA, 'ada@example.invalid');
  Put('UBusy', 'UShared');
  Touch('UShared', 's2');
  Commit(Dir, pTool, '2025-10-01', CLEO, 'cleo@example.invalid');
  Touch('UShared', 's3');
  Commit(Dir, pTool, '2025-11-01', BEN, 'ben@example.invalid');
  { a folder move with more files than a change of one thing touches }
  for var I:= 1 to BULK_FILES do
    FFx.Put(Format('%s\bulk\f%.2d.txt', [pFolder, I]), 'x'#13#10);
  MoveUnit('old\UIdle', 'UIdle');
  Touch('UMid', 'bulk');
  Commit(Dir, pTool, '2025-12-01', CLEO, 'cleo@example.invalid');
  for var I:= 1 to BASE_TOUCHES do
  begin
    Touch('UBusy', 'y' + IntToStr(I));
    if I = 1 then
      Commit(Dir, pTool, '2026-01-01', 'cwest', 'team@example.invalid')
    else
      Commit(Dir, pTool, Format('2026-01-%.2d', [I]), CLEO, 'cleo@example.invalid');
  end;
  Touch('UBusy', 'y9');
  Commit(Dir, pTool, '2026-06-30', ADA, 'ada@example.invalid');
end;

procedure TDLV290KnowledgeMapTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290knowmap29');
  for var I:= 0 to High(FOLDERS) do
  begin
    MakeProject(FOLDERS[I], TOOLS[I]);
    FDbs[I]:= FFx.P(FOLDERS[I] + '.sqlite');
    FFx.Index(FFx.P(FOLDERS[I]), FDbs[I]);
  end;
  FDbs[ALL_DB]:= FFx.P('all.sqlite');
  FFx.Index(ExtractFileDir(FFx.P('g')), FDbs[ALL_DB]);
end;

procedure TDLV290KnowledgeMapTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV290KnowledgeMapTest.Ask(pDb, pExit: Integer; const pMore: array of string): string;
begin
  var Args: TArray<string>:= ['ask', QUESTION, '--db', FDbs[pDb]];
  for var A in pMore do
    Args:= Args + [A];
  FFx.OutOnly:= pExit = 0;
  var R:= FFx.Run(Args);
  Assert.AreEqual(pExit, R.Code, R.Out);
  Result:= R.Out;
end;

function TDLV290KnowledgeMapTest.Json(pDb: Integer; const pMore: array of string): TJSONObject;
begin
  var Args: TArray<string>:= ['--json'];
  for var A in pMore do
    Args:= Args + [A];
  var Answer:= Ask(pDb, 0, Args);
  var Doc:= TJSONObject.ParseJSONValue(Answer);
  try
    Assert.IsTrue((Doc is TJSONObject) and (Doc.FindValue('report') is TJSONObject), 'an object with report: ' + Copy(Answer, 1, 400));
    Result:= TJSONObject(Doc.FindValue('report').Clone);
  finally
    Doc.Free;
  end;
end;

{ one line per unit, in the order of the answer }
class function TDLV290KnowledgeMapTest.Table(pDoc: TJSONObject): string;
begin
  Result:= '';
  for var U in pDoc.GetValue<TJSONArray>('units') do
  begin
    Result:= Result + Format('%s used %d commits %d/%d last %s:', [U.GetValue<string>('unit'), U.GetValue<Integer>('used_by'), U.GetValue<Integer>('commits'),
      U.GetValue<Integer>('commits_last_12_months'), U.GetValue<string>('last_change', '-')]);
    for var P in U.GetValue<TJSONArray>('people') do
      Result:= Result + Format(' %s %d=%d%%/%d %s;', [P.GetValue<string>('name'), P.GetValue<Integer>('commits'), P.GetValue<Integer>('share_percent'),
        P.GetValue<Integer>('commits_last_12_months'), P.GetValue<string>('last_change')]);
    Result:= Result + #10;
  end;
end;

class function TDLV290KnowledgeMapTest.Joined(pDoc: TJSONObject; const pPath: string): string;
begin
  Result:= '';
  for var V in pDoc.GetValue<TJSONArray>(pPath) do
    Result:= Result + V.Value + ' ';
  Result:= Result.Trim;
end;

procedure TDLV290KnowledgeMapTest.NoNameIn(const pText, pWhere: string);
begin
  for var S in SECRETS do
    Assert.IsFalse(pText.Contains(S), pWhere + ' holds ' + S + ': ' + Copy(pText, 1 + pText.IndexOf(S) - 60, 160));
end;

{ No drive letter, no user folder, no folder of this test run. The last look-behind and the second slash leave out addresses such as vscode://. }
procedure TDLV290KnowledgeMapTest.NoPathIn(const pText, pWhere: string);
begin
  var Drive:= TRegEx.Match(pText, '(?<![A-Za-z0-9])[A-Za-z]:(\\|/(?!/)|%5C|%2F)', [roIgnoreCase]);
  Assert.IsFalse(Drive.Success, pWhere + ' holds a drive: ' + Copy(pText, Drive.Index - 80, 200));
  for var S in ['\Users\', '/Users/', 'v290knowmap29', ExtractFileName(ExcludeTrailingPathDelimiter(GetEnvironmentVariable('USERPROFILE')))] do
    Assert.IsFalse(ContainsText(pText, S), pWhere + ' holds ' + S + ': ' + Copy(pText, 1 + pText.ToLower.IndexOf(S.ToLower) - 80, 200));
end;

procedure TDLV290KnowledgeMapTest.NoNames_PathsStartInTheRepository;
begin
  var Doc:= Json(ALL_DB, []);
  try
    var Seen:= Joined(Doc, 'single_owner');
    Assert.IsTrue(Seen.Contains('g/UBase.pas') and Seen.Contains('h/UBase.pas'), 'control: ' + Seen);
  finally
    Doc.Free;
  end;
  Doc:= Json(ALL_DB, ['--no-names']);
  try
    for var U in Doc.GetValue<TJSONArray>('units') do
      Assert.IsFalse(U.GetValue<string>('file').Contains('/'), U.GetValue<string>('file'));
  finally
    Doc.Free;
  end;
end;

procedure TDLV290KnowledgeMapTest.Table_PeoplePerUnit(pDb: Integer);
begin
  var Doc:= Json(pDb, []);
  try
    Assert.AreEqual(
      'UBase used 3 commits 10/0 last 2024-06-08: ' + ADA + ' 9=90%/0 2024-06-08; ' + BEN + ' 1=10%/0 2024-05-01;'#10
      + 'UMid used 2 commits 2/0 last 2024-03-01: ' + BEN + ' 2=100%/0 2024-03-01;'#10
      + 'UShared used 1 commits 3/2 last 2025-11-01: ' + BEN + ' 1=33%/1 2025-11-01; ' + CLEO + ' 1=33%/1 2025-10-01; ' + ADA + ' 1=33%/0 2024-01-10;'#10
      + 'UBusy used 0 commits 10/10 last 2026-06-30: ' + CLEO + ' 9=90%/9 2026-01-08; ' + ADA + ' 1=10%/1 2026-06-30;'#10
      + 'UIdle used 0 commits 1/0 last 2024-02-01: ' + BEN + ' 1=100%/0 2024-02-01;'#10
      + 'UNew used 0 commits 3/1 last 2025-09-01: ' + ADA + ' 2=66%/1 2025-09-01; ' + BEN + ' 1=33%/0 2024-04-01;'#10, Table(Doc));
  finally
    Doc.Free;
  end;
end;

procedure TDLV290KnowledgeMapTest.SingleOwner_MostUsedFirst(pDb: Integer);
begin
  var Doc:= Json(pDb, []);
  try
    Assert.AreEqual('UBase.pas UMid.pas UIdle.pas', Joined(Doc, 'single_owner'));
    Assert.IsNull(Doc.FindValue('if_leaves'), 'nobody was asked about');
  finally
    Doc.Free;
  end;
end;

procedure TDLV290KnowledgeMapTest.IfLeaves_UnitsWithoutOtherAuthor(pDb: Integer);
begin
  var Doc:= Json(pDb, ['--if-leaves', 'ben south']);
  try
    Assert.AreEqual(BEN, Doc.GetValue<string>('if_leaves.name'), 'case does not matter');
    Assert.AreEqual('UMid.pas UIdle.pas', Joined(Doc, 'if_leaves.units_without_other_author'));
  finally
    Doc.Free;
  end;
  Doc:= Json(pDb, ['--if-leaves', ADA]);
  try
    Assert.AreEqual('', Joined(Doc, 'if_leaves.units_without_other_author'), 'a second person knows UBase');
  finally
    Doc.Free;
  end;
  Assert.IsTrue(Ask(pDb, 0, ['--html', '--if-leaves', BEN]).Contains('If ' + BEN + ' leaves: 2 unit(s)'));
end;

procedure TDLV290KnowledgeMapTest.IfLeaves_UnknownPerson;
begin
  var Answer:= Ask(GIT_DB, 1, ['--if-leaves', 'Dora East']);
  Assert.IsTrue(Answer.Contains('Dora East') and Answer.Contains(ADA + ', ' + BEN), Answer);
  Answer:= Ask(GIT_DB, 1, ['--if-leaves', 'Dora East', '--no-names']);
  Assert.IsFalse(Answer.Contains('Dora East'), Answer);
  Assert.IsTrue(Answer.Contains('A1 to A3'), Answer);
  NoNameIn(Answer, 'the refusal');
end;

procedure TDLV290KnowledgeMapTest.NoNames_NothingLeaks(pDb: Integer);
begin
  for var Form in ['--json', '--html', '--plain'] do
  begin
    { positive control: the same search finds the names without the switch }
    Assert.IsTrue(Ask(pDb, 0, [Form]).Contains('North'), Form);
    var Answer:= Ask(pDb, 0, [Form, '--no-names', '--if-leaves', BEN]);
    NoNameIn(Answer, Form);
    NoPathIn(Answer, Form);
  end;
  Assert.IsTrue(ContainsText(Ask(pDb, 0, ['--plain']), 'INDEX ' + FDbs[pDb]), 'control: the full path is there without the switch');
  var Bundle:= FFx.P('bundle' + IntToStr(pDb));
  Assert.IsTrue(Ask(pDb, 0, ['--no-names', '--if-leaves', BEN, '--out-root', Bundle]).Contains('IF A2 LEAVES: 2 unit(s)'));
  var Files:= TDirectory.GetFiles(Bundle, '*', TSearchOption.soAllDirectories);
  Assert.IsTrue(Length(Files) > 3, 'the bundle has files');
  for var F in Files do
  begin
    var Bytes:= TEncoding.ANSI.GetString(TFile.ReadAllBytes(F));
    NoNameIn(Bytes, F);
    if not MatchText(ExtractFileExt(F), ['.png', '.pdf']) then { packed bytes can look like a drive }
      NoPathIn(Bytes, ExtractFileName(F));
  end;
end;

procedure TDLV290KnowledgeMapTest.NoNames_LetterLeaves;
begin
  var Doc:= Json(GIT_DB, ['--no-names', '--if-leaves', 'A2']);
  try
    Assert.AreEqual('UMid.pas UIdle.pas', Joined(Doc, 'if_leaves.units_without_other_author'));
    Assert.IsTrue(Doc.GetValue<Boolean>('names_replaced'));
  finally
    Doc.Free;
  end;
end;

procedure TDLV290KnowledgeMapTest.LeftOut_IsCounted(pDb: Integer);
begin
  var Doc:= Json(pDb, []);
  try
    Assert.AreEqual(1, Doc.GetValue<Integer>('units_generated'));
    Assert.AreEqual(1, Doc.GetValue<Integer>('commits_left_out'));
    Assert.AreEqual(2, Doc.GetValue<Integer>('renames_followed'));
    Assert.AreEqual(TOOLS[pDb], Doc.GetValue<string>('history'));
    Assert.AreEqual('2024-01-10', Doc.GetValue<string>('first_day'));
    Assert.AreEqual('2026-06-30', Doc.GetValue<string>('last_day'));
  finally
    Doc.Free;
  end;
end;

procedure TDLV290KnowledgeMapTest.Since_UnitsWithoutHistory;
begin
  var Doc:= Json(GIT_DB, ['--since', '2025-07-01']);
  try
    Assert.AreEqual('UBase.pas UMid.pas UIdle.pas', Joined(Doc, 'units_without_history'));
    Assert.AreEqual('UNew.pas', Joined(Doc, 'single_owner'), 'a unit without a commit has no owner');
  finally
    Doc.Free;
  end;
  Assert.IsTrue(Ask(GIT_DB, 1, ['--since', 'no-such-revision']).Contains('no-such-revision'));
end;

procedure TDLV290KnowledgeMapTest.Refusal_NoHistory;
begin
  { the temp folder of the test must not lie in a repository itself }
  for var Form in ['--plain', '--json', '--html'] do
  begin
    Assert.IsTrue(Ask(NO_VCS_DB, 1, [Form]).Contains('is under no version control'), Form);
    var Hidden:= Ask(NO_VCS_DB, 1, [Form, '--no-names']);
    Assert.IsTrue(Hidden.Contains('no git or hg repository'), Form);
    NoPathIn(Hidden, Form);
  end;
end;

procedure TDLV290KnowledgeMapTest.Answer_IsStable;
begin
  for var Form in ['--json', '--html'] do
    Assert.AreEqual(Ask(GIT_DB, 0, [Form]), Ask(GIT_DB, 0, [Form]), Form);
end;

procedure TDLV290KnowledgeMapTest.Text_LimitsAndFormulas;
begin
  var Answer:= Ask(GIT_DB, 0, ['--plain', '--cap', '2']);
  for var Part in ['A map of units at risk', 'no measure of people', 'A commit says who saved a change', 'FORMULA share =', 'at least 90 %', '2025-06-30 to 2026-06-30',
    'UNITS WITH A SINGLE OWNER: 3 of 6', '1. UBase @UBase.pas:1 -- used by 3; 2 people: ' + ADA + ' 90 % (9 of 10,', '... 1 more (raise --cap', 'ALL UNITS: 6'] do
    Assert.IsTrue(Answer.Contains(Part), Part + ' is not in: ' + Answer);
  Assert.IsFalse(Answer.Contains('LEAVES'), 'nobody was asked about');
  { 11 commits of Ada and 6 of Ben over all units: such a number is not in the answer }
  Assert.IsFalse(ContainsText(Answer, 'commits per person') or ContainsText(Answer, 'top author'), Answer);
end;

procedure TDLV290KnowledgeMapTest.Page_StandsAlone;
begin
  var Page:= Ask(GIT_DB, 0, ['--html']);
  Assert.IsTrue(Page.StartsWith('<!DOCTYPE html>'), Copy(Page, 1, 200));
  Assert.IsTrue(Page.Contains('prefers-color-scheme:dark') and Page.Contains('default-src ''none'''));
  Assert.IsTrue(Page.Contains('Cl&#233;o West'), 'letters outside ASCII are entities');
  Assert.IsFalse(Page.Contains('http://') or Page.Contains('https://') or Page.Contains('draglint://'), 'nothing is fetched or linked');
  Assert.IsFalse(ContainsText(Page, FFx.P('g')), 'no full path');
  for var C in Page do
    if Ord(C) > 126 then
      Assert.Fail('not 7-bit: ' + IntToStr(Ord(C)));
end;

procedure TDLV290KnowledgeMapTest.Usage_Refusals;
begin
  FFx.OutOnly:= False;
  for var Flag in ['--no-names', '--html'] do
  begin
    var R:= FFx.Run(['ask', 'change-coupling', '--db', FDbs[GIT_DB], '--target', 'UBase', Flag]);
    Assert.AreEqual(2, R.Code, Flag + ': ' + R.Out);
    Assert.IsTrue(R.Out.Contains(QUESTION), R.Out);
  end;
  Ask(GIT_DB, 2, ['--json', '--html']);
end;

procedure TDLV290KnowledgeMapTest.Explorer_NumberOfAuthors(pDb: Integer);
begin
  FFx.OutOnly:= True;
  var R:= FFx.Run(['explorer', '--db', FDbs[pDb], '--owners', '--json']);
  Assert.AreEqual(0, R.Code, R.Out);
  NoNameIn(R.Out, 'the explorer');
  var Doc:= TJSONObject.ParseJSONValue(R.Out);
  try
    var Counts:= '';
    for var U in Doc.GetValue<TJSONArray>('units') do
      if U.GetValue<string>('name') <> 'UGen_TLB' then
        Counts:= Counts + U.GetValue<string>('name') + '=' + U.GetValue<string>('measures.authors', '?') + ' ';
    for var Pair in ['UBase=2', 'UMid=1', 'UShared=3', 'UBusy=2', 'UIdle=1', 'UNew=2'] do
      Assert.IsTrue(Counts.Contains(Pair + ' '), Pair + ' is not in ' + Counts);
  finally
    Doc.Free;
  end;
  R:= FFx.Run(['explorer', '--db', FDbs[pDb], '--owners']);
  Assert.IsTrue(R.Out.Contains('<option value="owners">'), 'the page offers the colour');
  NoNameIn(R.Out, 'the explorer page');
  R:= FFx.Run(['explorer', '--db', FDbs[pDb]]);
  Assert.IsFalse(R.Out.Contains('<option value="owners">'), 'not asked');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290KnowledgeMapTest);

end.
