unit DLT.T3s11.WikiBlocks;

/// <summary>Twin of run_wiki_blocks.ps1: `dl:wiki` concept blocks -- the parse (a block above `unit X;` attaches to the unit symbol, one on a type to the class), the lookup by alias (both directions; `query --name` unchanged), the `wiki --check` drift gate (a clean fixture passes and says what it examined, a fixture built to be wrong exits 1 naming both planted defects), the promise that `document --unit --apply` never touches a dl:wiki line (run TWICE, with the controls that the rewriter really wrote beside a topic), the `## Wiki` section of `context --task`, the hover indicator (a pointer, never the body) and the mode-selection usage errors.</summary>
/// <remarks>60 runner checks -> 60 tests, 1:1 (ids = the runner's Check names; "and the generated facts did NOT leak into its body" runs only when the topic survived, as in the runner). The two fixture folders (tests\autotest\fixtures\wikiblocks, wikiblocks-bad) are copied into a scratch folder, because the autodoc pass rewrites its input; every engine call is a SPAWNED engine (stdout and stderr kept apart as the runner's Run does). The runner's FATAL stops (a fixture that does not parse) leave the later checks unrun: here a check that never ran fails. Category t3s11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_wiki_blocks.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s11')]
  TDLT3s11WikiBlocksTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1WikiCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  // check 1: both placements parse
  ID_LIST_EXIT = 'wiki --list exits 0';
  ID_LIST_JSON = 'and emits valid JSON on stdout';
  ID_UNIT_FOUND = 'the UNIT-LEVEL block was found';
  ID_TYPE_FOUND = 'the TYPE-ATTACHED block was found';
  ID_UNIT_OWNER = 'the unit block is owned by the UNIT symbol, not a type';
  ID_TYPE_OWNER = 'the type block is owned by the CLASS';
  ID_HDR_LINE = 'the reported line is the dl:wiki HEADER line';
  ID_ALIASES = 'aliases survived the parse';
  ID_BODY2 = 'the body kept BOTH of its lines';
  ID_NO_LEAK = 'the closing </remarks> did NOT leak into the body';
  // check 2/3: lookup
  ID_BY_ALIAS = 'an ALIAS finds the topic';
  ID_LOOSE = 'a phrase CONTAINING an alias also finds it (matching runs both ways)';
  ID_VIA_NAME = 'the SAME alias through `query --name` still finds NOTHING';
  ID_NO_MATCH = 'an unmatched term exits 1, so a caller can branch on it';
  ID_SEARCHED = 'and it SAYS how many topics it searched';
  // check 4: the gate on good input
  ID_CLEAN_EXIT = 'a clean fixture exits 0';
  ID_NONZERO = 'and it reports a NON-ZERO topic count';
  ID_SEECODE = 'a class-qualified SeeCode entry resolves to a file:line';
  ID_NOT_MISSING = 'and nothing in the clean fixture is MISSING';
  // check 5: the negative control
  ID_BAD_EXIT = 'a broken fixture exits 1';
  ID_BAD_NAMES = 'it NAMES the unresolvable SeeCode entry';
  ID_BAD_COLLIDE = 'it also catches the alias colliding with another topic name';
  ID_BAD_RESOLVED = 'and the entry that DOES resolve is not reported';
  ID_BAD_JSON_OK = 'the JSON form reports ok=false';
  ID_BAD_JSON_TWO = 'and carries both problems';
  // check 6: the autodoc rewriter, twice
  ID_HAS_LINES = 'the fixture has dl:wiki lines to preserve';
  ID_DOC1_EXIT = 'first document --apply exits 0';
  ID_PASS1 = 'pass 1: every dl:wiki line is byte-identical';
  ID_CTL_MODIFIED = 'CONTROL: the rewriter really did modify the file';
  ID_CTL_FENCE = 'CONTROL: an auto fence landed inside a wiki-carrying <remarks>';
  ID_DOC2_EXIT = 'second document --apply exits 0';
  ID_PASS2 = 'pass 2: still byte-identical (the pass a one-shot check would miss)';
  ID_CRLF = 'the rewritten file is still CRLF throughout';
  ID_ASCII = 'and still 7-bit ASCII';
  ID_POST_CHECK = 'after two rewrites --check still passes';
  ID_POST_COUNT = 'and still sees the same number of topics';
  ID_SURVIVED = 'the topic survived two rewrites';
  ID_FACTS_LEAK = 'and the generated facts did NOT leak into its body';
  // check 7: context --task
  ID_CTX_SECTION = 'a bundle for a non-identifier phrase carries a ## Wiki section';
  ID_CTX_NAMES = 'and names the topic';
  ID_CTX_SEECODE = 'and hands over the SeeCode symbols, which is the actual pointer';
  ID_CTX_NOTFOUND = 'the unresolved qname is REPORTED, not silently empty';
  ID_CTX_EXIT1 = 'and it exits 1 -- the symbol genuinely was not found';
  ID_CTX_CTL_NOWIKI = 'CONTROL: a resolved symbol whose phrase matches no alias gets NO ## Wiki';
  ID_CTX_CTL_EXIT0 = 'and that bundle resolved normally (exit 0)';
  ID_CTX_CTL_NODOCS = 'CONTROL: --no-docs suppresses the wiki section';
  ID_CTX_CTL_NONE = 'CONTROL: an unmatched, unresolvable phrase exits 1';
  ID_CTX_NOSYM = 'and says no symbol matched';
  ID_CTX_JSON_TRUE = 'the JSON bundle reports resolved=true for a real symbol';
  ID_CTX_JSON_FALSE = 'and resolved=false with the topic named for a phrase';
  // check 8: hover
  ID_HOV_EXIT = 'hover exits 0';
  ID_HOV_NAMES = 'it names the topic';
  ID_HOV_NOBODY = 'the topic BODY is NOT rendered';
  ID_HOV_NOALIASES = 'nor is the Aliases: line';
  ID_HOV_PROSE = 'CONTROL: hand-written remarks prose SURVIVES the strip';
  ID_HOV_SHAPE = 'the indicator is in the popup''s clickable "- X -> Q - line N" shape';
  ID_HOV_CTL_NONE = 'CONTROL: a symbol with no topic gets no indicator';
  ID_HOV_CTL_SUMMARY = 'and its own summary still renders';
  // check 9: mode selection
  ID_MODE_NONE = 'no mode is a usage error (exit 2)';
  ID_MODE_TWO = 'two modes at once is a usage error (exit 2)';

  WIKI_LINES = 'dl:wiki|Aliases:|SeeCode:|A unit-level block|A type-attached block';

  ALL_IDS: array[0..59] of string = (
    ID_LIST_EXIT, ID_LIST_JSON, ID_UNIT_FOUND, ID_TYPE_FOUND, ID_UNIT_OWNER, ID_TYPE_OWNER, ID_HDR_LINE, ID_ALIASES, ID_BODY2, ID_NO_LEAK,
    ID_BY_ALIAS, ID_LOOSE, ID_VIA_NAME, ID_NO_MATCH, ID_SEARCHED,
    ID_CLEAN_EXIT, ID_NONZERO, ID_SEECODE, ID_NOT_MISSING,
    ID_BAD_EXIT, ID_BAD_NAMES, ID_BAD_COLLIDE, ID_BAD_RESOLVED, ID_BAD_JSON_OK, ID_BAD_JSON_TWO,
    ID_HAS_LINES, ID_DOC1_EXIT, ID_PASS1, ID_CTL_MODIFIED, ID_CTL_FENCE, ID_DOC2_EXIT, ID_PASS2, ID_CRLF, ID_ASCII, ID_POST_CHECK, ID_POST_COUNT,
    ID_SURVIVED, ID_FACTS_LEAK,
    ID_CTX_SECTION, ID_CTX_NAMES, ID_CTX_SEECODE, ID_CTX_NOTFOUND, ID_CTX_EXIT1, ID_CTX_CTL_NOWIKI, ID_CTX_CTL_EXIT0, ID_CTX_CTL_NODOCS,
    ID_CTX_CTL_NONE, ID_CTX_NOSYM, ID_CTX_JSON_TRUE, ID_CTX_JSON_FALSE,
    ID_HOV_EXIT, ID_HOV_NAMES, ID_HOV_NOBODY, ID_HOV_NOALIASES, ID_HOV_PROSE, ID_HOV_SHAPE, ID_HOV_CTL_NONE, ID_HOV_CTL_SUMMARY,
    ID_MODE_NONE, ID_MODE_TWO);

/// <summary>The runner's Run: one spawned engine, stdout and stderr kept apart.</summary>
function Run(pFx: TC4Fx; const pArgs: array of string): TDLProcResult;
begin
  Result:= TT3.Go(pFx, pArgs);
end;

/// <summary>Parses a JSON text the way `ConvertFrom-Json | ForEach-Object { $_ }` does: an array becomes its elements, an object itself.</summary>
/// <param name="pText">The engine's stdout.</param>
/// <param name="pItems">The elements (owned by the returned root).</param>
/// <returns>The root value (the caller frees it), nil when pText is not JSON.</returns>
function ParseItems(const pText: string; out pItems: TArray<TJSONValue>): TJSONValue;
begin
  pItems:= nil;
  Result:= TJSONObject.ParseJSONValue(pText);
  if Result is TJSONArray then
    for var V: TJSONValue in TJSONArray(Result) do
      pItems:= pItems + [V]
  else if Result <> nil then
    pItems:= [Result];
end;

/// <summary>A bool member of a JSON object.</summary>
/// <param name="pJ">The object (may be nil).</param>
/// <param name="pKey">The member name.</param>
/// <param name="pWant">The value the member must have.</param>
/// <returns>True only when the member exists, is a bool and equals pWant (PowerShell: `$o.x -eq $true`).</returns>
function BoolIs(pJ: TJSONValue; const pKey: string; pWant: Boolean): Boolean;
begin
  Result:= False;
  if pJ = nil then
    Exit;
  var V: TJSONValue:= pJ.FindValue(pKey);
  Result:= (V is TJSONBool) and (TJSONBool(V).AsBoolean = pWant);
end;

/// <summary>The runner's Get-WikiLines: the lines of a file that carry wiki text, joined with LF.</summary>
function WikiLines(const pPath: string; out pCount: Integer): string;
begin
  Result:= '';
  pCount:= 0;
  for var L: string in TFile.ReadAllLines(pPath) do
    if C4Rx(L, WIKI_LINES) then
    begin
      Result:= Result + (if pCount = 0 then '' else #10) + L;
      Inc(pCount);
    end;
end;

/// <summary>The "(N topic(s) checked" count of a `wiki --check` answer, -1 when absent.</summary>
function CheckedOf(const pOut: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pOut, '(\d+) topic\(s\) checked', [roIgnoreCase]);
  Result:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
end;

/// <summary>1-based line of the first line of a file matching a pattern (the runner's 1 + FindIndex), 0 when none.</summary>
function HeaderLine(const pPath, pPattern: string): Integer;
begin
  Result:= 0;
  var Ls: TArray<string>:= TFile.ReadAllLines(pPath);
  for var I: Integer:= 0 to High(Ls) do
    if C4Rx(Ls[I], pPattern) then
      Exit(I + 1);
end;

procedure TDLT3s11WikiBlocksTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s11wiki');
  try
    Fx.CopyFixture('tests\autotest\fixtures\wikiblocks', 'good');
    Fx.CopyFixture('tests\autotest\fixtures\wikiblocks-bad', 'bad');
    var GoodDir: string:= Fx.P('good');
    var GoodDb: string:= Fx.P('good.sqlite');
    var BadDb: string:= Fx.P('bad.sqlite');
    var GoodFile: string:= TPath.Combine(GoodDir, 'uWikiGood.pas');
    if (Run(Fx, ['index', GoodDir, '--db', GoodDb]).ExitCode <> 0) or (Run(Fx, ['index', Fx.P('bad'), '--db', BadDb]).ExitCode <> 0) then
      Exit;  // the runner's FATAL: every check would be vacuous

    // check 1 -- both placements parse
    var List: TDLProcResult:= Run(Fx, ['wiki', '--list', '--db', GoodDb, '--json']);
    var Items: TArray<TJSONValue>;
    var Root: TJSONValue:= ParseItems(List.StdOut, Items);
    try
      FRec.Add(ID_LIST_EXIT, List.ExitCode = 0, 'exit ' + IntToStr(List.ExitCode) + ' / ' + List.StdErr.Trim);
      FRec.Add(ID_LIST_JSON, Root <> nil, List.StdOut);
      var UnitT: TJSONValue:= nil;
      var TypeT: TJSONValue:= nil;
      var UnitN: Integer:= 0;
      var TypeN: Integer:= 0;
      for var T: TJSONValue in Items do
      begin
        if SameText(C4Str(T, 'name'), 'Zorbimatic Dispatch') then
        begin
          UnitT:= T;
          Inc(UnitN);
        end;
        if SameText(C4Str(T, 'name'), 'Zorb Payload') then
        begin
          TypeT:= T;
          Inc(TypeN);
        end;
      end;
      FRec.Add(ID_UNIT_FOUND, UnitN = 1, 'got ' + IntToStr(UnitN));
      FRec.Add(ID_TYPE_FOUND, TypeN = 1, 'got ' + IntToStr(TypeN));
      if (UnitN <> 1) or (TypeN <> 1) then
        Exit;  // the runner's FATAL: the fixture did not parse
      FRec.Add(ID_UNIT_OWNER, SameText(C4Str(UnitT, 'owner_kind'), 'unit'), 'owner_kind=' + C4Str(UnitT, 'owner_kind'));
      FRec.Add(ID_TYPE_OWNER, SameText(C4Str(TypeT, 'owner_kind'), 'class'), 'owner_kind=' + C4Str(TypeT, 'owner_kind'));
      var Hdr: Integer:= HeaderLine(GoodFile, 'dl:wiki Zorbimatic Dispatch');
      FRec.Add(ID_HDR_LINE, C4Int(UnitT, 'line') = Hdr, 'reported ' + IntToStr(C4Int(UnitT, 'line')) + ', header is at ' + IntToStr(Hdr));
      FRec.Add(ID_ALIASES, C4Len(UnitT, 'aliases') = 3, 'got ' + IntToStr(C4Len(UnitT, 'aliases')));  // dl:ok magic-literal@21d1 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
      FRec.Add(ID_BODY2, C4Rx(C4Str(UnitT, 'body'), 'A second body line'), C4Str(UnitT, 'body'));
      FRec.Add(ID_NO_LEAK, not C4Rx(C4Str(UnitT, 'body'), '</remarks>'), C4Str(UnitT, 'body'));
    finally
      Root.Free;
    end;

    // check 2/3 -- lookup by alias; the name search is left alone
    var ByAlias: TDLProcResult:= Run(Fx, ['wiki', '--term', 'that dispatch thing', '--db', GoodDb]);
    FRec.Add(ID_BY_ALIAS, (ByAlias.ExitCode = 0) and C4Rx(ByAlias.StdOut, 'Zorbimatic Dispatch'), 'exit ' + IntToStr(ByAlias.ExitCode));
    var Loose: TDLProcResult:= Run(Fx, ['wiki', '--term', 'the zorbimatic scheduler', '--db', GoodDb]);
    FRec.Add(ID_LOOSE, (Loose.ExitCode = 0) and C4Rx(Loose.StdOut, 'Zorbimatic Dispatch'), 'exit ' + IntToStr(Loose.ExitCode));
    var ViaName: TDLProcResult:= Run(Fx, ['query', '--name', 'the zorbimatic', '--db', GoodDb]);
    FRec.Add(ID_VIA_NAME, not C4Rx(ViaName.StdOut, 'Zorbimatic Dispatch'), 'if this fails, wiki was built by widening the symbol search and every existing caller changed');
    var NoMatch: TDLProcResult:= Run(Fx, ['wiki', '--term', 'a phrase nobody wrote down', '--db', GoodDb]);
    FRec.Add(ID_NO_MATCH, NoMatch.ExitCode = 1, 'exit ' + IntToStr(NoMatch.ExitCode));
    FRec.Add(ID_SEARCHED, C4Rx(NoMatch.StdOut, '\d+ topic\(s\) were searched'), NoMatch.StdOut);

    // check 4 -- the gate passes on good input and says what it examined
    var OkCheck: TDLProcResult:= Run(Fx, ['wiki', '--check', '--db', GoodDb]);
    FRec.Add(ID_CLEAN_EXIT, OkCheck.ExitCode = 0, 'exit ' + IntToStr(OkCheck.ExitCode) + ' / ' + OkCheck.StdOut);
    var Checked: Integer:= CheckedOf(OkCheck.StdOut);
    FRec.Add(ID_NONZERO, Checked >= 2, 'checked=' + IntToStr(Checked));
    var Term: TDLProcResult:= Run(Fx, ['wiki', '--term', 'zorb dispatch', '--db', GoodDb]);
    FRec.Add(ID_SEECODE, C4Rx(Term.StdOut, 'TZorbPayload\.Deliver\s+->\s+\S+:\d+'), Term.StdOut);
    FRec.Add(ID_NOT_MISSING, not C4Rx(Term.StdOut, 'MISSING'), Term.StdOut);

    // check 5 -- negative control: the gate can actually fail
    var BadCheck: TDLProcResult:= Run(Fx, ['wiki', '--check', '--db', BadDb]);
    FRec.Add(ID_BAD_EXIT, BadCheck.ExitCode = 1, 'exit ' + IntToStr(BadCheck.ExitCode));
    FRec.Add(ID_BAD_NAMES, C4Rx(BadCheck.StdOut, 'TNoSuchSymbolAnywhere'), BadCheck.StdOut);
    FRec.Add(ID_BAD_COLLIDE, C4Rx(BadCheck.StdOut, 'alias "Brollop Cycle" collides'), BadCheck.StdOut);
    FRec.Add(ID_BAD_RESOLVED, not C4Rx(BadCheck.StdOut, 'SeeCode "TBrollopStage"'), BadCheck.StdOut);
    var BadJson: TDLProcResult:= Run(Fx, ['wiki', '--check', '--db', BadDb, '--json']);
    var BjItems: TArray<TJSONValue>;
    var Bj: TJSONValue:= ParseItems(BadJson.StdOut, BjItems);
    try
      var BjObj: TJSONValue:= (if Length(BjItems) > 0 then BjItems[0] else nil);
      FRec.Add(ID_BAD_JSON_OK, BoolIs(BjObj, 'ok', False), BadJson.StdOut);
      FRec.Add(ID_BAD_JSON_TWO, (BjObj <> nil) and (C4Len(BjObj, 'problems') = 2), 'got ' + (if BjObj <> nil then IntToStr(C4Len(BjObj, 'problems')) else '<none>'));
    finally
      Bj.Free;
    end;

    // check 6 -- the autodoc rewriter must not touch a dl:wiki line; TWICE
    var NBefore: Integer;
    var Before: string:= WikiLines(GoodFile, NBefore);
    FRec.Add(ID_HAS_LINES, NBefore >= 6, 'got ' + IntToStr(NBefore));  // dl:ok magic-literal@e029 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    var WholeBefore: TBytes:= TFile.ReadAllBytes(GoodFile);
    var D1: TDLProcResult:= Run(Fx, ['document', '--unit', GoodFile, '--apply', '--no-backup', '--db', GoodDb]);
    FRec.Add(ID_DOC1_EXIT, D1.ExitCode = 0, 'exit ' + IntToStr(D1.ExitCode) + ' / ' + D1.StdErr.Trim);
    var N1: Integer;
    var After1: string:= WikiLines(GoodFile, N1);
    FRec.Add(ID_PASS1, After1 = Before, 'before=' + IntToStr(NBefore) + ' after=' + IntToStr(N1));
    var WholeAfter: TBytes:= TFile.ReadAllBytes(GoodFile);
    FRec.Add(ID_CTL_MODIFIED, not C4SameBytes(WholeAfter, WholeBefore), 'if this fails, the preservation checks are vacuous');
    FRec.Add(ID_CTL_FENCE, TRegEx.IsMatch(TFile.ReadAllText(GoodFile, TEncoding.ASCII), 'dl:wiki Zorb Payload[\s\S]{0,600}drag-lint:auto BEGIN', [roIgnoreCase]),
      'the preservation check only means something if engine content sits beside the topic');
    Run(Fx, ['index', GoodDir, '--db', GoodDb]);
    var D2: TDLProcResult:= Run(Fx, ['document', '--unit', GoodFile, '--apply', '--no-backup', '--db', GoodDb]);
    FRec.Add(ID_DOC2_EXIT, D2.ExitCode = 0, 'exit ' + IntToStr(D2.ExitCode) + ' / ' + D2.StdErr.Trim);
    var N2: Integer;
    var After2: string:= WikiLines(GoodFile, N2);
    FRec.Add(ID_PASS2, After2 = Before, 'before=' + IntToStr(NBefore) + ' after=' + IntToStr(N2));
    var Bytes: TBytes:= TFile.ReadAllBytes(GoodFile);
    var Lf: Integer:= 0;
    var Crlf: Integer:= 0;
    var High8: Boolean:= False;
    for var I: Integer:= 0 to High(Bytes) do
    begin
      if Bytes[I] > 127 then  // dl:ok large-magic-number@3ff0, magic-literal@3ff0 -- REVIEWED 2026-12-06 DTEST3: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
        High8:= True;
      if Bytes[I] = 10 then  // dl:ok magic-literal@9151 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
      begin
        Inc(Lf);
        if (I > 0) and (Bytes[I - 1] = 13) then  // dl:ok magic-literal@7f60 -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
          Inc(Crlf);
      end;
    end;
    FRec.Add(ID_CRLF, (Lf > 0) and (Lf = Crlf), 'lf=' + IntToStr(Lf) + ' crlf=' + IntToStr(Crlf));
    FRec.Add(ID_ASCII, not High8, '');
    Run(Fx, ['index', GoodDir, '--db', GoodDb]);
    var Post: TDLProcResult:= Run(Fx, ['wiki', '--check', '--db', GoodDb]);
    FRec.Add(ID_POST_CHECK, Post.ExitCode = 0, 'exit ' + IntToStr(Post.ExitCode) + ' / ' + Post.StdOut);
    var PostChecked: Integer:= CheckedOf(Post.StdOut);
    FRec.Add(ID_POST_COUNT, PostChecked = Checked, 'was ' + IntToStr(Checked) + ', now ' + IntToStr(PostChecked));
    var PostList: TDLProcResult:= Run(Fx, ['wiki', '--list', '--db', GoodDb, '--json']);
    var PtItems: TArray<TJSONValue>;
    var Pt: TJSONValue:= ParseItems(PostList.StdOut, PtItems);
    try
      var Payload: TJSONValue:= nil;
      var PayloadN: Integer:= 0;
      for var T: TJSONValue in PtItems do
        if SameText(C4Str(T, 'name'), 'Zorb Payload') then
        begin
          Payload:= T;
          Inc(PayloadN);
        end;
      FRec.Add(ID_SURVIVED, PayloadN = 1, 'got ' + IntToStr(PayloadN));
      if PayloadN = 1 then
        FRec.Add(ID_FACTS_LEAK, not C4Rx(C4Str(Payload, 'body'), 'Used by:') and not C4Rx(C4Str(Payload, 'body'), 'drag-lint:auto'), C4Str(Payload, 'body'));
    finally
      Pt.Free;
    end;

    // check 7 -- the context bundle carries matched topics, and only then
    var Ctx: TDLProcResult:= Run(Fx, ['context', '--task', 'modify zorb dispatch', '--db', GoodDb]);
    FRec.Add(ID_CTX_SECTION, C4Rx(Ctx.StdOut, '## Wiki'), Ctx.StdOut);
    FRec.Add(ID_CTX_NAMES, C4Rx(Ctx.StdOut, 'Zorbimatic Dispatch'), '');
    FRec.Add(ID_CTX_SEECODE, C4Rx(Ctx.StdOut, 'see code:.*TZorbDispatcher'), '');
    FRec.Add(ID_CTX_NOTFOUND, C4Rx(Ctx.StdOut, 'NOT FOUND'), Ctx.StdOut);
    FRec.Add(ID_CTX_EXIT1, Ctx.ExitCode = 1, 'exit ' + IntToStr(Ctx.ExitCode));
    var CtxNo: TDLProcResult:= Run(Fx, ['context', '--task', 'modify TZorbDispatcher', '--db', GoodDb]);
    FRec.Add(ID_CTX_CTL_NOWIKI, not C4Rx(CtxNo.StdOut, '## Wiki'), CtxNo.StdOut);
    FRec.Add(ID_CTX_CTL_EXIT0, CtxNo.ExitCode = 0, 'exit ' + IntToStr(CtxNo.ExitCode));
    var CtxNoDocs: TDLProcResult:= Run(Fx, ['context', '--task', 'modify zorb dispatch', '--no-docs', '--db', GoodDb]);
    FRec.Add(ID_CTX_CTL_NODOCS, not C4Rx(CtxNoDocs.StdOut, '## Wiki'), CtxNoDocs.StdOut);
    var CtxNone: TDLProcResult:= Run(Fx, ['context', '--task', 'modify NoSuchThingAtAllHere', '--db', GoodDb]);
    FRec.Add(ID_CTX_CTL_NONE, CtxNone.ExitCode = 1, 'exit ' + IntToStr(CtxNone.ExitCode));
    FRec.Add(ID_CTX_NOSYM, C4Rx(CtxNone.StdOut, 'No symbol matched'), CtxNone.StdOut);
    var CtxJson: TDLProcResult:= Run(Fx, ['context', '--task', 'modify TZorbDispatcher', '--format', 'json', '--db', GoodDb]);
    var CjItems: TArray<TJSONValue>;
    var Cj: TJSONValue:= ParseItems(CtxJson.StdOut, CjItems);
    try
      FRec.Add(ID_CTX_JSON_TRUE, (Length(CjItems) > 0) and BoolIs(CjItems[0], 'resolved', True), CtxJson.StdOut);
    finally
      Cj.Free;
    end;
    var CtxJson2: TDLProcResult:= Run(Fx, ['context', '--task', 'modify zorb dispatch', '--format', 'json', '--db', GoodDb]);
    var Cj2Items: TArray<TJSONValue>;
    var Cj2: TJSONValue:= ParseItems(CtxJson2.StdOut, Cj2Items);
    try
      FRec.Add(ID_CTX_JSON_FALSE, (Length(Cj2Items) > 0) and BoolIs(Cj2Items[0], 'resolved', False) and (C4Len(Cj2Items[0], 'wiki') = 1), CtxJson2.StdOut);
    finally
      Cj2.Free;
    end;

    // check 8 -- the hover shows a pointer, never the body (owner ruling R3)
    var Hov: TDLProcResult:= Run(Fx, ['hover', '--qname', 'uWikiGood.TZorbPayload', '--db', GoodDb]);
    FRec.Add(ID_HOV_EXIT, Hov.ExitCode = 0, 'exit ' + IntToStr(Hov.ExitCode) + ' / ' + Hov.StdErr.Trim);
    FRec.Add(ID_HOV_NAMES, C4Rx(Hov.StdOut, 'Wiki: Zorb Payload'), Hov.StdOut);
    FRec.Add(ID_HOV_NOBODY, not C4Rx(Hov.StdOut, 'A type-attached block'), Hov.StdOut);
    FRec.Add(ID_HOV_NOALIASES, not C4Rx(Hov.StdOut, 'Aliases:'), Hov.StdOut);
    FRec.Add(ID_HOV_PROSE, C4Rx(Hov.StdOut, 'Ordinary hand-written remarks prose'), Hov.StdOut);
    var PayloadHdr: Integer:= HeaderLine(GoodFile, 'dl:wiki Zorb Payload');
    FRec.Add(ID_HOV_SHAPE, C4Rx(Hov.StdOut, '- Wiki: Zorb Payload -> uWikiGood\.TZorbPayload - line ' + IntToStr(PayloadHdr)),
      'expected line ' + IntToStr(PayloadHdr) + '; got: ' + Hov.StdOut);
    var HovNo: TDLProcResult:= Run(Fx, ['hover', '--qname', 'uWikiGood.TZorbDispatcher', '--db', GoodDb]);
    FRec.Add(ID_HOV_CTL_NONE, not C4Rx(HovNo.StdOut, 'Wiki:'), HovNo.StdOut);
    FRec.Add(ID_HOV_CTL_SUMMARY, C4Rx(HovNo.StdOut, 'Routes payloads'), HovNo.StdOut);

    // check 9 -- usage errors
    var NoMode: TDLProcResult:= Run(Fx, ['wiki', '--db', GoodDb]);
    FRec.Add(ID_MODE_NONE, NoMode.ExitCode = 2, 'exit ' + IntToStr(NoMode.ExitCode));
    var TwoModes: TDLProcResult:= Run(Fx, ['wiki', '--list', '--check', '--db', GoodDb]);
    FRec.Add(ID_MODE_TWO, TwoModes.ExitCode = 2, 'exit ' + IntToStr(TwoModes.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s11WikiBlocksTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s11WikiBlocksTest.T1WikiCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1WikiCheck', ALL_IDS);
  TDUnitX.RegisterTestFixture(TDLT3s11WikiBlocksTest);

end.
