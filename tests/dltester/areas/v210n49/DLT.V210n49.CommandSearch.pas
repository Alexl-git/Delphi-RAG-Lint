unit DLT.V210n49.CommandSearch;

/// <summary>Command search (2.1, N49): the shared matcher, the catalogue loader and the group tree.</summary>
/// <remarks>White-box on DragLint.Plugin.CommandSearch. The last test is the positive control on the REAL generated
/// catalogue (features\generated\console-commands.json). Category v210n49.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Matching rules, ranking, groups, loader.</summary>
  [TestFixture]
  [Category('v210n49')]
  TDLTV210n49CommandSearchTest = class
  public
    /// <summary>Exact, prefix, word start, substring: each rule gives its own score; case does not count.</summary>
    [Test] procedure Match_Rules;
    /// <summary>Initials: 'rs' finds 'Rename Symbol', 'qfc' and 'fc' find 'query find-callers', camel steps split.</summary>
    [Test] procedure Match_Initials;
    /// <summary>'*A*B*C*' and 'A*B*C' are the same glob; '?' is one character; order counts.</summary>
    [Test] procedure Match_Wildcard;
    /// <summary>No match gives 0; empty pattern gives 0.</summary>
    [Test] procedure Match_None;
    /// <summary>A menu leaf loses '&amp;' and a trailing '...'.</summary>
    [Test] procedure Caption_Clean;
    /// <summary>verbs[] and menus[] load; a row without verb / path is skipped; an old file without menus[] loads.</summary>
    [Test] procedure Json_LoadsVerbsAndMenus;
    /// <summary>Bad text never raises and gives an empty catalogue.</summary>
    [Test] procedure Json_InvalidGivesEmpty;
    /// <summary>Hits are ranked by score, then caption; a Path match scores below a Caption match.</summary>
    [Test] procedure Search_Ranks;
    /// <summary>A matched registry group returns ALL its rows; a matched menu level too.</summary>
    [Test] procedure Search_GroupTree;
    /// <summary>Empty pattern: empty result.</summary>
    [Test] procedure Search_EmptyPattern;
    /// <summary>Positive control on the real catalogue: 'refactoring' is a group with more than one row; 'qfc' finds
    /// 'query find-callers'.</summary>
    [Test] procedure RealCatalogue_RefactoringGroup;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DragLint.Plugin.CommandSearch,
  DLT.Paths,
  DLT.Temp;

const
  { The generated catalogue holds about 275 verbs today; fewer than this means the file was not read. }
  MIN_REAL_ROWS = 100;
  JSON_CAT = '{"groups":[{"id":"refactoring","title":"Refactoring and code generation"},'
    + '{"id":"search-navigation","title":"Search and navigation"}],'
    + '"verbs":['
    + '{"verb":"query find-callers","group":"Search and navigation","groupId":"search-navigation","entry":"fc","about":"Who calls"},'
    + '{"verb":"rename","group":"Refactoring and code generation","groupId":"refactoring","entry":"ren"},'
    + '{"usage":"no verb here"}],'
    + '"menus":['
    + '{"path":"drag-lint > Refactor > &Rename Symbol...","group":"Refactoring and code generation","groupId":"refactoring","entry":"ren"},'
    + '{"path":"drag-lint > Refactor > Extract Constant...","group":"Refactoring and code generation","groupId":"refactoring","entry":"xc"},'
    + '{"path":"drag-lint > Search > Find Callers","group":"Search and navigation","groupId":"search-navigation","entry":"fc"},'
    + '{"group":"no path"}]}';

function IndexOfCaption(const pCat: TArray<TDLCatalogCommand>; const pCaption: string): Integer;
begin
  for var lI := 0 to High(pCat) do
    if pCat[lI].Caption = pCaption then
      Exit(lI);
  Result := -1;
end;

function FindGroup(const pRes: TDLSearchResult; const pName: string; out pHit: TDLGroupHit): Boolean;
begin
  for var lG in pRes.Groups do
    if lG.Name = pName then
    begin
      pHit := lG;
      Exit(True);
    end;
  pHit := Default(TDLGroupHit);
  Result := False;
end;

procedure TDLTV210n49CommandSearchTest.Match_Rules;
begin
  Assert.AreEqual<Integer>(SCORE_EXACT, MatchScore('rename symbol', 'Rename Symbol'));
  Assert.AreEqual<Integer>(SCORE_PREFIX, MatchScore('REN', 'Rename Symbol'));
  Assert.AreEqual<Integer>(SCORE_WORD, MatchScore('sym', 'Rename Symbol'));
  Assert.AreEqual<Integer>(SCORE_SUBSTRING, MatchScore('name', 'Rename Symbol'));
  Assert.AreEqual<Integer>(SCORE_WORD, MatchScore('callers', 'query find-callers'), 'a hyphen starts a word');
  Assert.AreEqual<Integer>(SCORE_PREFIX, MatchScore('  ren  ', 'Rename Symbol'), 'pattern is trimmed');
end;

procedure TDLTV210n49CommandSearchTest.Match_Initials;
begin
  Assert.AreEqual('rs', Initials('Rename Symbol'));
  Assert.AreEqual('qfc', Initials('query find-callers'));
  Assert.AreEqual('fc', Initials('FindCallers'));
  Assert.AreEqual('', Initials(''));
  Assert.AreEqual<Integer>(SCORE_INITIALS, MatchScore('rs', 'Rename Symbol'));
  Assert.AreEqual<Integer>(SCORE_INITIALS, MatchScore('QFC', 'query find-callers'));
  Assert.AreEqual<Integer>(SCORE_INITIALS, MatchScore('fc', 'query find-callers'), 'a contiguous run of the initials');
  Assert.AreEqual<Integer>(0, MatchScore('qc', 'query find-callers'), 'not contiguous');
end;

procedure TDLTV210n49CommandSearchTest.Match_Wildcard;
begin
  Assert.AreEqual<Integer>(SCORE_WILDCARD, MatchScore('*r*s*', 'Rename Symbol'));
  Assert.AreEqual<Integer>(SCORE_WILDCARD, MatchScore('r*s', 'Rename Symbol'), 'implicit * at both ends');
  Assert.AreEqual<Integer>(SCORE_WILDCARD, MatchScore('*Q*F*C*', 'query find-callers'));
  Assert.AreEqual<Integer>(SCORE_WILDCARD, MatchScore('f?nd', 'query find-callers'));
  Assert.AreEqual<Integer>(0, MatchScore('*c*f*q*', 'query find-callers'), 'order counts');
  Assert.AreEqual<Integer>(0, MatchScore('f??nd', 'query find-callers'), '? is exactly one character');
end;

procedure TDLTV210n49CommandSearchTest.Match_None;
begin
  Assert.AreEqual<Integer>(0, MatchScore('zzz', 'Rename Symbol'));
  Assert.AreEqual<Integer>(0, MatchScore('', 'Rename Symbol'));
  Assert.AreEqual<Integer>(0, MatchScore('   ', 'Rename Symbol'));
end;

procedure TDLTV210n49CommandSearchTest.Caption_Clean;
begin
  Assert.AreEqual('Rename Symbol', CleanCaption('&Rename Symbol...'));
  Assert.AreEqual('About', CleanCaption(' About '));
  Assert.AreEqual('Shrink Index (purge locals)', CleanCaption('Shrink Index (purge locals)...'));
end;

procedure TDLTV210n49CommandSearchTest.Json_LoadsVerbsAndMenus;
var
  lCat: TArray<TDLCatalogCommand>;
  lOld: TArray<TDLCatalogCommand>;
begin
  lCat := ParseCatalogJson(JSON_CAT);
  Assert.AreEqual<Integer>(5, Length(lCat), '2 verbs + 3 menus');
  Assert.IsTrue(lCat[0].Kind = ckVerb);
  Assert.AreEqual('query find-callers', lCat[0].Caption);
  Assert.AreEqual('query find-callers', lCat[0].Path);
  Assert.AreEqual('', lCat[0].Menu);
  Assert.AreEqual('search-navigation', lCat[0].GroupId);
  Assert.AreEqual('Who calls', lCat[0].About);
  Assert.IsTrue(lCat[2].Kind = ckMenu);
  Assert.AreEqual('Rename Symbol', lCat[2].Caption);
  Assert.AreEqual('drag-lint > Refactor > &Rename Symbol...', lCat[2].Path);
  Assert.AreEqual('drag-lint > Refactor', lCat[2].Menu);
  Assert.AreEqual('Refactoring and code generation', lCat[2].Group);
  lOld := ParseCatalogJson('{"verbs":[{"verb":"rename","groupId":"refactoring"}]}');
  Assert.AreEqual<Integer>(1, Length(lOld), 'no menus[]: verbs only');
end;

procedure TDLTV210n49CommandSearchTest.Json_InvalidGivesEmpty;
begin
  Assert.AreEqual<Integer>(0, Length(ParseCatalogJson('')));
  Assert.AreEqual<Integer>(0, Length(ParseCatalogJson('{ not json')));
  Assert.AreEqual<Integer>(0, Length(ParseCatalogJson('[1,2]')));
  Assert.AreEqual<Integer>(0, Length(ParseCatalogJson('{"verbs":7,"menus":"x"}')));
  Assert.AreEqual<Integer>(0, Length(LoadCatalog(TPath.Combine(TDLTemp.NewTestDir('V210n49CommandSearch', 'Json_InvalidGivesEmpty'), 'no-such-dl-n49.json'))));
end;

procedure TDLTV210n49CommandSearchTest.Search_Ranks;
var
  lCat: TArray<TDLCatalogCommand>;
  lRes: TDLSearchResult;
begin
  lCat := ParseCatalogJson(JSON_CAT);
  lRes := SearchCommands(lCat, 'rename');
  Assert.AreEqual<Integer>(2, Length(lRes.Hits), 'rename + Rename Symbol');
  Assert.AreEqual<Integer>(IndexOfCaption(lCat, 'rename'), lRes.Hits[0].Index, 'exact beats prefix');
  Assert.AreEqual<Integer>(SCORE_EXACT, lRes.Hits[0].Score);
  Assert.AreEqual<Integer>(IndexOfCaption(lCat, 'Rename Symbol'), lRes.Hits[1].Index);
  Assert.AreEqual<Integer>(SCORE_PREFIX, lRes.Hits[1].Score);
  { 'refactor' is no caption: the two Refactor menu items match on their Path, penalised }
  lRes := SearchCommands(lCat, 'drag-lint > refactor');
  Assert.AreEqual<Integer>(2, Length(lRes.Hits));
  Assert.AreEqual<Integer>(SCORE_PREFIX - PATH_PENALTY, lRes.Hits[0].Score);
  Assert.AreEqual<Integer>(IndexOfCaption(lCat, 'Extract Constant'), lRes.Hits[0].Index, 'same score: caption order');
end;

procedure TDLTV210n49CommandSearchTest.Search_GroupTree;
var
  lCat: TArray<TDLCatalogCommand>;
  lRes: TDLSearchResult;
  lG: TDLGroupHit;
begin
  lCat := ParseCatalogJson(JSON_CAT);
  lRes := SearchCommands(lCat, 'refactoring');
  Assert.IsTrue(FindGroup(lRes, 'Refactoring and code generation', lG), 'registry group hit');
  Assert.IsFalse(lG.IsMenu);
  Assert.AreEqual<Integer>(SCORE_PREFIX, lG.Score);
  Assert.AreEqual<Integer>(3, Length(lG.Items), 'rename + Rename Symbol + Extract Constant');
  Assert.AreEqual<Integer>(IndexOfCaption(lCat, 'rename'), lG.Items[0], 'catalogue order');
  Assert.AreEqual<Integer>(0, Length(lRes.Hits), 'no caption holds refactoring');
  lRes := SearchCommands(lCat, 'refactor');
  Assert.IsTrue(FindGroup(lRes, 'drag-lint > Refactor', lG), 'menu level hit, matched on its last level');
  Assert.IsTrue(lG.IsMenu);
  Assert.AreEqual<Integer>(SCORE_EXACT, lG.Score);
  Assert.AreEqual<Integer>(2, Length(lG.Items));
  Assert.AreEqual('drag-lint > Refactor', lRes.Groups[0].Name, 'exact menu level ranks above the prefix group');
  lRes := SearchCommands(lCat, 'r*c*g');
  Assert.IsTrue(FindGroup(lRes, 'Refactoring and code generation', lG), 'a glob matches a group too');
end;

procedure TDLTV210n49CommandSearchTest.Search_EmptyPattern;
var
  lRes: TDLSearchResult;
begin
  lRes := SearchCommands(ParseCatalogJson(JSON_CAT), '  ');
  Assert.AreEqual<Integer>(0, Length(lRes.Hits));
  Assert.AreEqual<Integer>(0, Length(lRes.Groups));
end;

procedure TDLTV210n49CommandSearchTest.RealCatalogue_RefactoringGroup;
var
  lCat: TArray<TDLCatalogCommand>;
  lRes: TDLSearchResult;
  lG: TDLGroupHit;
  lFound: Boolean;
begin
  lCat := LoadCatalog(TDLPaths.Repo('features\generated\console-commands.json'));
  Assert.IsTrue(Length(lCat) > MIN_REAL_ROWS, Format('catalogue rows: %d', [Length(lCat)]));
  lRes := SearchCommands(lCat, 'refactoring');
  Assert.IsTrue(FindGroup(lRes, 'Refactoring and code generation', lG), 'group node');
  Assert.IsTrue(Length(lG.Items) > 1, Format('rows under the group: %d', [Length(lG.Items)]));
  lRes := SearchCommands(lCat, 'qfc');
  lFound := False;
  for var lH in lRes.Hits do
    lFound := lFound or (lCat[lH.Index].Caption = 'query find-callers');
  Assert.IsTrue(lFound, 'qfc finds query find-callers');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV210n49CommandSearchTest);

end.
