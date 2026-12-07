unit DLT.T5cs2.SearchParse;

/// <summary>Twin of tests\searchparse\run_searchparse_tests.ps1 : the runner compiles the console test program and runs it; this twin links the same engine units into DLTester1 and ports every Check of the program as one DUnitX test (35 tests, 1:1 with the runner's PASS/FAIL lines).</summary>
/// <remarks> The whole script runs ONCE in [SetupFixture]; each Check is recorded (TC4Rec) and one test case per check id asserts it. A duplicate check name gets the suffix ' #n' (n = occurrence). An exception that escapes a script step is counted and fails the extra test 'no exception escaped the script' (the runner prints EXCEPTION and exits 1). Scratch folders come from DLT.Temp. Category t5cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>tests\searchparse\run_searchparse_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs2')]
  TDLT5cs2SearchParseTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner's program.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure SearchParseCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Temp,
  DragLint.Plugin.SearchParse;

var
  GRec: TC4Rec;
  GSeen: TArray<string>;
  GExc: Integer;
  GTmp: string;

/// <summary>The runner's Check: records the outcome under its name (duplicates get ' #n').</summary>
procedure Check(const AName: string; ACond: Boolean);
var
  Id: string;
  N, K: Integer;
begin
  N:= 1;
  for K:= 0 to High(GSeen) do
    if GSeen[K] = AName then Inc(N);
  SetLength(GSeen, Length(GSeen) + 1);
  GSeen[High(GSeen)]:= AName;
  Id:= AName;
  if N > 1 then Id:= AName + ' #' + IntToStr(N);
  GRec.Add(Id, ACond, 'FAIL  ' + AName);
end;


const
  NAME_JSON =
    '[{"id":577,"kind":"method","name":"SearchText","qualified_name":"DRagLint.Core.Interfaces.ISymbolStore.SearchText",' +
    '"file":"C:\\p\\Interfaces.pas","start_line":144},' +
    '{"id":2416,"kind":"method","name":"SearchText","qualified_name":"X.SearchText","file":"C:\\p\\SQLite.pas","start_line":78}]';
  TEXT_JSON =
    '[{"file_path":"C:\\p\\DockForm.pas","start_line":209,"source":"pas","kind":"literal","text":"Find Usages","enclosing":"X"}]';
  USAGES_JSON =
    '{"name":"SearchText","width":"narrow",' +
    '"declarations":[{"kind":"method","qname":"X.SearchText","file":"C:\\p\\I.pas","line":144}],' +
    '"reads":[],"writes":[],"calls":[{"file":"C:\\p\\CLI.pas","line":2023,"col":21}],' +
    '"types":[],"attributes":[],"events":[],"impact":[]}';
var
  R: TSearchRows;

procedure RunScript;
begin
  R := ParseNameJson(NAME_JSON);
  Check('name: 2 rows', Length(R) = 2);
  Check('name: row0 category', (Length(R) > 0) and (R[0].Category = 'Symbol'));
  Check('name: row0 ColA', (Length(R) > 0) and (R[0].ColA = 'SearchText'));
  Check('name: row0 ColB kind', (Length(R) > 0) and (R[0].ColB = 'method'));
  Check('name: row0 line', (Length(R) > 0) and (R[0].Line = 144));  // dl:ok large-magic-number@acd4, magic-literal@acd4 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  Check('name: row0 file', (Length(R) > 0) and R[0].FilePath.EndsWith('Interfaces.pas'));

  R := ParseTextJson(TEXT_JSON);
  Check('text: 1 row', Length(R) = 1);
  Check('text: category', (Length(R) > 0) and (R[0].Category = 'Text'));
  Check('text: ColA text', (Length(R) > 0) and (R[0].ColA = 'Find Usages'));
  Check('text: ColB source', (Length(R) > 0) and (R[0].ColB = 'pas'));
  Check('text: line', (Length(R) > 0) and (R[0].Line = 209));  // dl:ok large-magic-number@aa58, magic-literal@aa58 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test

  R := ParseUsagesJson(USAGES_JSON);
  Check('usages: 2 rows (1 decl + 1 call)', Length(R) = 2);
  Check('usages: has Decl', (Length(R) > 0) and (R[0].Category = 'Decl'));
  Check('usages: has Call line 2023', (Length(R) > 1) and (R[1].Category = 'Call') and (R[1].Line = 2023));  // dl:ok large-magic-number@53b4, magic-literal@53b4 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test

  Check('kind: function is Method', KindMatchesFilter('function', 'Method'));
  Check('kind: class is NOT Method', not KindMatchesFilter('class', 'Method'));
  Check('kind: field is Field/Var', KindMatchesFilter('field', 'Field/Var'));
  Check('kind: Any matches anything', KindMatchesFilter('method', 'Any'));
  Check('kind: empty matches anything', KindMatchesFilter('const', ''));

  { BK-SCOPEUI B31: the Search page's 4-way scope and full-path Location column }
  Check('scope: index 0 = symbol', SearchScopeWord(0) = 'symbol');
  Check('scope: index 1 = project', SearchScopeWord(1) = 'project');
  Check('scope: index 2 = group', SearchScopeWord(2) = 'group');
  Check('scope: index 3 = everywhere', SearchScopeWord(3) = 'everywhere');  // dl:ok magic-literal@8d01 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  Check('scope: -1 falls back to project', SearchScopeWord(-1) = 'project');
  Check('scope: 9 falls back to project', SearchScopeWord(9) = 'project');  // dl:ok magic-literal@94c3 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  Check('scope args: project', SearchUsagesScopeArgs(1, 'C:\g.groupproj') = ' --scope project');  // dl:ok hardcoded-absolute-path@d885 -- REVIEWED 2026-12-07 DTEST5C-LINT: path is a string literal fed to a pure function under test; the file system is never touched
  Check('scope args: symbol', SearchUsagesScopeArgs(0, '') = ' --scope symbol');
  Check('scope args: everywhere', SearchUsagesScopeArgs(3, '') = ' --scope everywhere');
  Check('scope args: group names the group file', SearchUsagesScopeArgs(2, 'C:\g.groupproj') = ' --scope group --group "C:\g.groupproj"');  // dl:ok hardcoded-absolute-path@2ce7 -- REVIEWED 2026-12-07 DTEST5C-LINT: path is a string literal fed to a pure function under test; the file system is never touched
  Check('scope args: group without a file has no --group', SearchUsagesScopeArgs(2, '') = ' --scope group');
  Check('location: full path and line', SearchLocationText('C:\p\CLI.pas', 2023) = 'C:\p\CLI.pas:2023');  // dl:ok hardcoded-absolute-path@f5f6, large-magic-number@f5f6 -- REVIEWED 2026-12-07 DTEST5C-LINT: path is a string literal fed to a pure function under test; the file system is never touched; REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
  Check('location: not navigable is empty', SearchLocationText('C:\p\CLI.pas', 0) = '');  // dl:ok hardcoded-absolute-path@62f4 -- REVIEWED 2026-12-07 DTEST5C-LINT: path is a string literal fed to a pure function under test; the file system is never touched
  Check('scope note: read from the answer', ParseUsagesScopeNote('{"scope":"project","scope_note":"no position binds a symbol"}') = 'no position binds a symbol');
  Check('scope note: absent is empty', ParseUsagesScopeNote(USAGES_JSON) = '');
  Check('scope note: not JSON is empty', ParseUsagesScopeNote('ERROR x') = '');
end;

procedure TDLT5cs2SearchParseTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GRec:= FRec;
  GSeen:= nil;
  GExc:= 0;
  GTmp:= TDLTemp.NewTestDir('TDLT5cs2SearchParseTest', 'script');
  RunScript;
  FRec.Add('no exception escaped the script', GExc = 0, 'exceptions: ' + IntToStr(GExc));
end;

procedure TDLT5cs2SearchParseTest.TearDownFixture;
begin
  GRec:= nil;
  FRec.Free;
end;

procedure TDLT5cs2SearchParseTest.SearchParseCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('SearchParseCheck', [
    'name: 2 rows',
    'name: row0 category',
    'name: row0 ColA',
    'name: row0 ColB kind',
    'name: row0 line',
    'name: row0 file',
    'text: 1 row',
    'text: category',
    'text: ColA text',
    'text: ColB source',
    'text: line',
    'usages: 2 rows (1 decl + 1 call)',
    'usages: has Decl',
    'usages: has Call line 2023',
    'kind: function is Method',
    'kind: class is NOT Method',
    'kind: field is Field/Var',
    'kind: Any matches anything',
    'kind: empty matches anything',
    'scope: index 0 = symbol',
    'scope: index 1 = project',
    'scope: index 2 = group',
    'scope: index 3 = everywhere',
    'scope: -1 falls back to project',
    'scope: 9 falls back to project',
    'scope args: project',
    'scope args: symbol',
    'scope args: everywhere',
    'scope args: group names the group file',
    'scope args: group without a file has no --group',
    'location: full path and line',
    'location: not navigable is empty',
    'scope note: read from the answer',
    'scope note: absent is empty',
    'scope note: not JSON is empty',
    'no exception escaped the script'
  ]);
  TDUnitX.RegisterTestFixture(TDLT5cs2SearchParseTest);

end.
