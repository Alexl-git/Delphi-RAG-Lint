unit DLT.T3s2.Site2Depth;

/// <summary>Twin of run_v161_SITE2_depth.ps1 (v161 SITE2, G-77 S4): `drag-lint site` depth -- per-symbol callers and impact equal `query find-callers --resolved` / `impact` (B1), DFM wiring equals `wiring`, tables touched, the collaboration (has-a) chart, outside-project nodes drawn grey, and incremental regeneration (B2): after one edited unit only that unit's pages and their direct neighbours are rewritten (count asserted), the tree is byte-identical to a fresh full run, and an unchanged re-run rewrites 0 pages (positive control).</summary>
/// <remarks>Same 40 checks as the runner (40 tests, one per Check line). Fixture tests\fixtures\site2 is copied into a scratch folder; every engine call (index, site, find-callers, impact, wiring) is SPAWNED with DRAGLINT_DOT pointing at graphviz dot.exe (C:\Projects\GraphWiz, a tool, never a project DB) as the runner's Run does. The runner's Start-Sleep of 1.1 s before a re-run (so a rewrite shows in the write time) is kept. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_SITE2_depth.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2Site2DepthTest = class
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
    procedure T1Site2Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.DotExe,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.JSON,
  System.NetEncoding,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s2.Common;

const
  SummaryRx = 'site: (\d+) page\(s\) written, (\d+) unchanged, (\d+) removed; (\d+) chart\(s\) laid out, (\d+) reused';

type
  /// <summary>One node of a graphviz svg: label, fill, decoded tooltip.</summary>
  TSvgNode = record
    Fill: string;
    Tip: string;
  end;

  /// <summary>The scratch run of the twin: engine helpers and page readers.</summary>
  TSite2 = class
  strict private
    FFx: TC4Fx;
  public
    /// <summary>Creates the helper on a scratch folder.</summary>
    /// <param name="pFx">The scratch folder.</param>
    constructor Create(pFx: TC4Fx);
    /// <summary>The runner's Run: a spawned engine with DRAGLINT_DOT set.</summary>
    /// <param name="pArgs">The arguments.</param>
    /// <returns>Exit code, stdout, stderr.</returns>
    function Run(const pArgs: array of string): TDLProcResult;
    /// <summary>Caller keys "caller@line" of a find-callers --resolved run for one target, sorted, callbacks excluded.</summary>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pName">The bare member name.</param>
    /// <param name="pTarget">The target qualified name.</param>
    /// <returns>The keys.</returns>
    function VerbCallers(const pDb, pName, pTarget: string): TArray<string>;
    /// <summary>Impact levels "depth:callers:units" of `impact --format json`.</summary>
    /// <param name="pDb">The index DB.</param>
    /// <param name="pQName">The qualified name.</param>
    /// <returns>The levels.</returns>
    function VerbImpact(const pDb, pQName: string): TArray<string>;
  end;

constructor TSite2.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
end;

function TSite2.Run(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT3s2.GoEnv(FFx, pArgs, ['DRAGLINT_DOT', DotExe]);
end;

/// <summary>Sorts case-insensitively (the runners' Sort-Object on strings).</summary>
function Sorted(const pList: TArray<string>): TArray<string>;
begin
  Result:= Copy(pList);
  TArray.Sort<string>(Result, TIStringComparer.Ordinal);
end;

/// <summary>The comma join of a list.</summary>
function J(const pList: TArray<string>): string;
begin
  Result:= string.Join(',', pList);
end;

function TSite2.VerbCallers(const pDb, pName, pTarget: string): TArray<string>;
begin
  Result:= nil;
  var R: TDLProcResult:= Run(['query', 'find-callers', '--resolved', '--name', pName, '--db', pDb, '--json']);
  var Js: TJSONValue:= TT3s2.Json(R.StdOut);
  try
    if Js is TJSONArray then
      for var V: TJSONValue in TJSONArray(Js) do
        if (C4Str(V, 'target_qname') = pTarget) and (C4Str(V, 'confidence') <> 'callback') then
          Result:= Result + [C4Str(V, 'caller_qname') + '@' + C4Str(V, 'line')];
  finally
    Js.Free;
  end;
  Result:= Sorted(Result);
end;

function TSite2.VerbImpact(const pDb, pQName: string): TArray<string>;
begin
  Result:= nil;
  var R: TDLProcResult:= Run(['impact', '--qname', pQName, '--db', pDb, '--format', 'json']);
  var Js: TJSONValue:= TT3s2.Json(R.StdOut);
  try
    for var L: TJSONObject in C4Objs(Js, 'levels') do
      Result:= Result + [C4Str(L, 'depth') + ':' + C4Str(L, 'callers') + ':' + C4Str(L, 'units')];
  finally
    Js.Free;
  end;
end;

/// <summary>"relative path|sha256" of every file under a root, sorted (the runner's TreeHashes).</summary>
function TreeHashes(const pRoot: string): TArray<string>;
begin
  Result:= nil;
  var Root: string:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(pRoot));
  for var F: string in TDirectory.GetFiles(Root, '*', TSearchOption.soAllDirectories) do
    Result:= Result + [F.Substring(Root.Length) + '|' + THashSHA2.GetHashStringFromFile(F)];
  Result:= Sorted(Result);
end;

/// <summary>Whether two trees hold the same files with the same bytes.</summary>
function SameTree(const pA, pB: string): Boolean;
begin
  Result:= J(TreeHashes(pA)) = J(TreeHashes(pB));
end;

/// <summary>Page url (units/X.html) to "sha256|write time" of the unit and type pages.</summary>
function PageStamps(const pRoot: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  for var D: string in ['units', 'types'] do
  begin
    var Dir: string:= TPath.Combine(pRoot, D);
    if TDirectory.Exists(Dir) then
      for var F: string in TDirectory.GetFiles(Dir, '*.html') do
        Result.AddOrSetValue(D + '/' + ExtractFileName(F), THashSHA2.GetHashStringFromFile(F) + '|' + FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(F)));
  end;
end;

/// <summary>The first member block with the given anchor ('' when none).</summary>
function MemberBlock(const pHtml, pAnchor: string): string;
begin
  Result:= TRegEx.Match(pHtml, '(?s)<section class="member" id="' + TRegEx.Escape(pAnchor) + '">.*?</section>').Value;
end;

/// <summary>"caller@line" of every caller item of a member block, sorted.</summary>
function PageCallers(const pBlock: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pBlock, '<li class="caller" data-caller="([^"]*)" data-line="(\d+)"') do
    Result:= Result + [M.Groups[1].Value + '@' + M.Groups[2].Value];
  Result:= Sorted(Result);
end;

/// <summary>"depth:callers:units" of every impact row of a member block, in page order.</summary>
function PageImpact(const pBlock: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pBlock, 'data-depth="(\d+)" data-callers="(\d+)" data-units="(\d+)"') do
    Result:= Result + [M.Groups[1].Value + ':' + M.Groups[2].Value + ':' + M.Groups[3].Value];
end;

/// <summary>Every svg element of a page.</summary>
function Svgs(const pHtml: string): TArray<string>;
begin
  Result:= nil;
  for var M: TMatch in TRegEx.Matches(pHtml, '(?s)<svg\b.*?</svg>') do
    Result:= Result + [M.Value];
end;

/// <summary>Node label to fill and decoded tooltip of one svg (graphviz writes the fill lower-case).</summary>
function SvgNodes(const pSvg: string): TDictionary<string, TSvgNode>;
begin
  Result:= TDictionary<string, TSvgNode>.Create;
  for var M: TMatch in TRegEx.Matches(pSvg, '(?s)<g id="node\d+" class="node">(.*?)</text>') do
  begin
    var Chunk: string:= M.Groups[1].Value;
    var Label_: string:= TRegEx.Match(Chunk, '<text[^>]*>([^<]*)$').Groups[1].Value;
    var N: TSvgNode;
    N.Fill:= TRegEx.Match(Chunk, '<path fill="([^"]*)"').Groups[1].Value;
    N.Tip:= TNetEncoding.HTML.Decode(TRegEx.Match(Chunk, 'xlink:title="([^"]*)"').Groups[1].Value);
    Result.AddOrSetValue(Label_, N);
  end;
end;

/// <summary>Fill of a node, '' when absent.</summary>
function FillOf(pNodes: TDictionary<string, TSvgNode>; const pLabel: string): string;
begin
  var N: TSvgNode;
  Result:= (if pNodes.TryGetValue(pLabel, N) then N.Fill else '');
end;

/// <summary>Tooltip of a node, '' when absent.</summary>
function TipOf(pNodes: TDictionary<string, TSvgNode>; const pLabel: string): string;
begin
  var N: TSvgNode;
  Result:= (if pNodes.TryGetValue(pLabel, N) then N.Tip else '');
end;

/// <summary>The text of a published page.</summary>
function PageText(const pRoot, pRel: string): string;
begin
  Result:= TFile.ReadAllText(TPath.Combine(pRoot, pRel.Replace('/', '\')), TEncoding.ASCII);
end;

/// <summary>The outside-project node checks of the runner (WEBSITE 1.60 report): grey, and no '?' kind in the tooltip.</summary>
procedure CheckOutside(pRec: TC4Rec; const pOut1, pForm: string);
begin
  var UnitForm: string:= PageText(pOut1, 'units/SiteForm.html');
  var Un: TDictionary<string, TSvgNode>:= SvgNodes(TRegEx.Match(UnitForm, '(?s)<svg\b.*?</svg>').Value);
  var Tn: TDictionary<string, TSvgNode>:= SvgNodes(TRegEx.Match(pForm, '(?s)<svg\b.*?</svg>').Value);
  try
    pRec.Add('outside: a unit outside the project (Vcl.Forms) is drawn grey', Un.ContainsKey('Vcl.Forms') and SameText(FillOf(Un, 'Vcl.Forms'), '#f3f4f6'), 'fill=' + FillOf(Un, 'Vcl.Forms'));
    pRec.Add('POSITIVE CONTROL: a project unit on the same side (SiteCore) stays amber', Un.ContainsKey('SiteCore') and SameText(FillOf(Un, 'SiteCore'), '#fef6ec'), 'fill=' + FillOf(Un, 'SiteCore'));
    pRec.Add('POSITIVE CONTROL: the outside unit keeps its known prefix in the tooltip', TRegEx.IsMatch(TipOf(Un, 'Vcl.Forms'), '^interface uses, line \d+ \(outside the project\)$', [roIgnoreCase]), 'tip=' + TipOf(Un, 'Vcl.Forms'));
    pRec.Add('outside: an ancestor outside the project (TForm) is drawn grey', Tn.ContainsKey('TForm') and SameText(FillOf(Tn, 'TForm'), '#f3f4f6'), 'fill=' + FillOf(Tn, 'TForm'));
    pRec.Add('outside: an ancestor of unknown kind has no "?" prefix in its tooltip', SameText(TipOf(Tn, 'TForm'), '(outside the project)'), 'tip=' + TipOf(Tn, 'TForm'));
    pRec.Add('POSITIVE CONTROL: the focus node of the type page is not grey', Tn.ContainsKey('SiteForm.TSiteForm') and SameText(FillOf(Tn, 'SiteForm.TSiteForm'), '#e2f1ef'), 'fill=' + FillOf(Tn, 'SiteForm.TSiteForm'));
  finally
    Un.Free;
    Tn.Free;
  end;
end;

/// <summary>The B2 checks of the runner (incremental regeneration) and the closing B1 check after the edit.</summary>
procedure CheckIncremental(pRec: TC4Rec; pFx: TC4Fx; pS: TSite2; const pDb, pProj, pOut1: string; const pPC: TArray<string>);
begin
  var R: TDLProcResult;
  var M: TMatch;
  var Before: TDictionary<string, string>:= PageStamps(pOut1);
  var After: TDictionary<string, string>:= nil;
  var Same: TDictionary<string, string>:= nil;
  try
    Sleep(1100);   // a rewrite must show in the write time  // dl:ok large-magic-number@5b20, magic-literal@5b20, sleep-in-vcl@5b20 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check; REVIEWED 2026-12-05 DTEST3: a console test process (no VCL, no UI thread); the runner sleeps 1.1 s so a rewritten page shows in its write time
    R:= pS.Run(['site', '--db', pDb, '--output', pOut1]);
    M:= TRegEx.Match(R.StdOut, SummaryRx);
    pRec.Add('B2 POSITIVE CONTROL: an unchanged re-run rewrites 0 pages and lays out 0 charts', M.Success and (M.Groups[1].Value = '0') and (M.Groups[2].Value = '9') and
      (M.Groups[4].Value = '0') and (M.Groups[5].Value = '13'), R.StdOut.Trim);
    Same:= PageStamps(pOut1);
    var Moved: Integer:= 0;
    for var K: string in Before.Keys do
      if not (Same.ContainsKey(K) and (Same[K] = Before[K])) then
        Inc(Moved);
    pRec.Add('B2 unchanged re-run: every page keeps its bytes and its write time', (Moved = 0) and (Same.Count = 9), 'moved=' + IntToStr(Moved));  // dl:ok magic-literal@6d6a -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check

    // edit ONE unit: a remark line under TRunner.Run's summary shifts Run's declaration and both call sites
    var Src: string:= pFx.Text('SiteUse.pas').Replace(#13#10, #10);
    pFx.Put('SiteUse.pas', Src.Replace('    /// <summary>Loads, then saves order 7.</summary>'#10, '    /// <summary>Loads, then saves order 7.</summary>'#10'    /// <remarks>Edited by the runner.</remarks>'#10));
    R:= pS.Run(['index', '--project', pProj, '--db', pDb]);
    pRec.Add('edited unit reindexed', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    Sleep(1100);  // dl:ok large-magic-number@5b20, magic-literal@5b20, sleep-in-vcl@5b20 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check; REVIEWED 2026-12-05 DTEST3: a console test process (no VCL, no UI thread); the runner sleeps 1.1 s so a rewritten page shows in its write time
    TFile.WriteAllText(TPath.Combine(pOut1, 'types\Gone.TStale.html'), 'stale page of a type that no longer exists', TEncoding.ASCII);
    R:= pS.Run(['site', '--db', pDb, '--output', pOut1]);
    M:= TRegEx.Match(R.StdOut, SummaryRx);
    After:= PageStamps(pOut1);
    var Changed: TArray<string>:= nil;
    for var K: string in After.Keys do
      if Before.ContainsKey(K) and (Before[K] <> After[K]) then
        Changed:= Changed + [K];
    Changed:= Sorted(Changed);
    // the edited unit's type page (Run's doc + line), and its direct neighbours: SiteCore.TStore (Load / Save call
    // lines) and the SiteCore unit page (MakeStore call line). The SiteUse unit page shows nothing that moved.
    var Expected: TArray<string>:= ['types/SiteCore.TStore.html', 'types/SiteUse.TRunner.html', 'units/SiteCore.html'];
    pRec.Add('B2 incremental after one edited unit: 3 pages rewritten (count from the summary)', M.Success and (M.Groups[1].Value = '3') and (M.Groups[2].Value = '6') and (M.Groups[3].Value = '1'), R.StdOut.Trim);
    pRec.Add('B2 exactly the edited unit''s pages and its direct neighbours changed', J(Changed) = J(Expected), string.Join(', ', Changed));
    pRec.Add('B2 SiteFar and SiteForm pages untouched (bytes and write time)', (Before['units/SiteFar.html'] = After['units/SiteFar.html']) and (Before['types/SiteForm.TSiteForm.html'] = After['types/SiteForm.TSiteForm.html']));
    pRec.Add('B2 a page of a symbol that no longer exists is removed', not TFile.Exists(TPath.Combine(pOut1, 'types\Gone.TStale.html')));
  finally
    Before.Free;
    After.Free;
    Same.Free;
  end;
  var Out2: string:= pFx.P('site2');
  var R2: TDLProcResult:= pS.Run(['site', '--db', pDb, '--output', Out2, '--full']);
  pRec.Add('B2 --full lays out every chart again', TRegEx.Match(R2.StdOut, SummaryRx).Groups[4].Value = '13', R2.StdOut.Trim);
  pRec.Add('B2 the incremental tree is byte-identical to a fresh full run', SameTree(pOut1, Out2));
  TDirectory.Copy(Out2, pFx.P('site2b'));
  var Far2: string:= TPath.Combine(pFx.P('site2b'), 'units\SiteFar.html');
  TFile.WriteAllText(Far2, TFile.ReadAllText(Far2, TEncoding.ASCII) + ' ', TEncoding.ASCII);
  pRec.Add('B2 POSITIVE CONTROL: the tree comparer sees a one-byte change', not SameTree(Out2, pFx.P('site2b')));
  var Load2: string:= MemberBlock(PageText(pOut1, 'types/SiteCore.TStore.html'), 'm-Load');
  pRec.Add('B1 after the edit: callers still equal find-callers (moved line)', (J(PageCallers(Load2)) = J(pS.VerbCallers(pDb, 'Load', 'SiteCore.TStore.Load'))) and (J(PageCallers(Load2)) <> J(pPC)), J(PageCallers(Load2)));
end;

procedure TDLT3s2Site2DepthTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2site2');
  var S: TSite2:= TSite2.Create(Fx);
  try
    if DotExe = '' then
      Exit;  // SKIP: every check reports it
    Fx.CopyFixture('tests\fixtures\site2');
    var Db: string:= Fx.P('site2.sqlite');
    var Proj: string:= Fx.P('SiteFix2.dproj');
    var R: TDLProcResult:= S.Run(['index', '--project', Proj, '--db', Db]);
    FRec.Add('fixture indexed', TFile.Exists(Db) and (R.ExitCode = 0), 'exit=' + IntToStr(R.ExitCode));

    var Out1: string:= Fx.P('site1');
    R:= S.Run(['site', '--db', Db, '--output', Out1]);
    FRec.Add('site exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' err=' + R.StdErr.Trim);
    var M: TMatch:= TRegEx.Match(R.StdOut, SummaryRx);
    FRec.Add('first run: 9 pages written, 0 unchanged, 13 charts laid out (unit 1 chart, type 2)', M.Success and (M.Groups[1].Value = '9') and (M.Groups[2].Value = '0') and
      (M.Groups[4].Value = '13') and (M.Groups[5].Value = '0'), R.StdOut.Trim);

    // ---- B1: callers + impact equal the verbs ----
    var Store: string:= PageText(Out1, 'types/SiteCore.TStore.html');
    var Load: string:= MemberBlock(Store, 'm-Load');
    var VC: TArray<string>:= S.VerbCallers(Db, 'Load', 'SiteCore.TStore.Load');
    var PC: TArray<string>:= PageCallers(Load);
    FRec.Add('B1 POSITIVE CONTROL: find-callers names 2 callers of TStore.Load', Length(VC) = 2, J(VC));
    FRec.Add('B1 TStore.Load callers on the page = find-callers --resolved (caller + site line)', (J(PC) = J(VC)) and (Length(PC) = 2), 'page=[' + J(PC) + '] verb=[' + J(VC) + ']');
    var VI: TArray<string>:= S.VerbImpact(Db, 'SiteCore.TStore.Load');
    var PI: TArray<string>:= PageImpact(Load);
    FRec.Add('B1 TStore.Load impact on the page = impact --format json levels', (Length(VI) > 0) and (J(PI) = J(VI)), 'page=[' + J(PI) + '] verb=[' + J(VI) + ']');
    var UnitCore: string:= PageText(Out1, 'units/SiteCore.html');
    var Mk: string:= MemberBlock(UnitCore, 'm-MakeStore');
    FRec.Add('B1 unit-level MakeStore callers on the unit page = find-callers', (J(PageCallers(Mk)) = J(S.VerbCallers(Db, 'MakeStore', 'SiteCore.MakeStore'))) and (Length(PageCallers(Mk)) = 1), J(PageCallers(Mk)));
    FRec.Add('B1 a caller links to its own member block', TRegEx.IsMatch(Load, '<a href="\.\./types/SiteUse\.TRunner\.html#m-Run">SiteUse\.TRunner\.Run</a>', [roIgnoreCase]));
    FRec.Add('private Normalize is not listed (its caller Load is not shown twice)', MemberBlock(Store, 'm-Normalize') = '');
    var Save: string:= MemberBlock(Store, 'm-Save');
    FRec.Add('a routine nobody calls but one: Save lists exactly TRunner.Run', J(PageCallers(Save)) = J(S.VerbCallers(Db, 'Save', 'SiteCore.TStore.Save')), J(PageCallers(Save)));
    var Far: string:= PageText(Out1, 'types/SiteFar.TFar.html');
    var Idle: string:= MemberBlock(Far, 'm-Idle');
    FRec.Add('POSITIVE CONTROL: an uncalled routine says so and lists no caller / impact', TRegEx.IsMatch(Idle, 'no caller', [roIgnoreCase]) and (Length(PageCallers(Idle)) = 0) and (Length(PageImpact(Idle)) = 0));

    // ---- DFM wiring ----
    var Form: string:= PageText(Out1, 'types/SiteForm.TSiteForm.html');
    var Click: string:= MemberBlock(Form, 'm-Button1Click');
    FRec.Add('DFM: the handler names its event (symbol fact)', TRegEx.IsMatch(Click, 'data-event="Button1\.OnClick"', [roIgnoreCase]));
    var W: TDLProcResult:= S.Run(['wiring', '--qname', 'SiteForm.TSiteForm', '--db', Db]);
    var WV: TArray<string>:= nil;
    for var X: TMatch in TRegEx.Matches(W.StdOut, '(\w+) <- [^\r\n]*?([^\\/\r\n]+\.dfm):(\d+)') do
      WV:= WV + [X.Groups[1].Value + '@' + X.Groups[2].Value + ':' + X.Groups[3].Value];
    var WP: TArray<string>:= nil;
    for var X: TMatch in TRegEx.Matches(Form, '<li class="wiring" data-handler="([^"]*)" data-file="([^"]*)" data-line="(\d+)"') do
      WP:= WP + [X.Groups[1].Value + '@' + X.Groups[2].Value + ':' + X.Groups[3].Value];
    FRec.Add('DFM: the form page wiring list = wiring --qname (handler, dfm, line)', (Length(WV) = 1) and (J(WP) = J(WV)), 'page=[' + J(WP) + '] verb=[' + J(WV) + ']');
    FRec.Add('POSITIVE CONTROL: a class with no DFM has no wiring list', not Store.Contains('class="wiring"'));

    // ---- tables touched ----
    FRec.Add('tables: Load reads CUSTOMERS', Load.Contains('data-reads="CUSTOMERS" data-writes=""'));
    FRec.Add('tables: Save writes ORDERS', Save.Contains('data-reads="" data-writes="ORDERS"'));
    FRec.Add('tables: the type page sums its members (reads CUSTOMERS, writes ORDERS)', TRegEx.IsMatch(Store, '(?s)<h2>Tables touched</h2>.*?data-reads="CUSTOMERS" data-writes="ORDERS"'));
    FRec.Add('POSITIVE CONTROL: a routine without SQL shows no tables row', not Idle.Contains('data-reads='));

    // ---- collaboration (has-a) chart ----
    var Runner: string:= PageText(Out1, 'types/SiteUse.TRunner.html');
    var SvgsStore: TArray<string>:= Svgs(Store);
    FRec.Add('type page: two charts (inheritance + collaboration)', Length(SvgsStore) = 2);
    FRec.Add('collaboration: TStore is held by TRunner and TSiteForm (chart links)', (Length(SvgsStore) = 2) and TRegEx.IsMatch(SvgsStore[1], 'xlink:href="\.\./types/SiteUse\.TRunner\.html"') and
      TRegEx.IsMatch(SvgsStore[1], 'xlink:href="\.\./types/SiteForm\.TSiteForm\.html"'));
    var SvgsRunner: TArray<string>:= Svgs(Runner);
    FRec.Add('collaboration: TRunner has a TStore (private field FStore counts)', (Length(SvgsRunner) = 2) and TRegEx.IsMatch(SvgsRunner[1], 'xlink:href="\.\./types/SiteCore\.TStore\.html"') and
      TRegEx.IsMatch(Runner, '(?s)class="rel has".*?FStore'));
    var UnitFar: string:= PageText(Out1, 'units/SiteFar.html');
    FRec.Add('unit page: still one chart', TRegEx.Matches(UnitFar, '<svg\b').Count = 1);

    CheckOutside(FRec, Out1, Form);
    CheckIncremental(FRec, Fx, S, Db, Proj, Out1, PC);
    var NonAscii: Boolean:= False;
    for var F: string in TDirectory.GetFiles(Out1, '*', TSearchOption.soAllDirectories) do
      for var B: Byte in TFile.ReadAllBytes(F) do
        if B > 127 then  // dl:ok large-magic-number@caf6, magic-literal@caf6 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
          NonAscii:= True;
    FRec.Add('7-bit ASCII output', not NonAscii);
  finally
    S.Free;
    Fx.Free;
  end;
end;

procedure TDLT3s2Site2DepthTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2Site2DepthTest.T1Site2Check(const pId: string);
begin
  if DotExe = '' then
  begin
    Assert.Pass('SKIP: ' + DotSkipReason);
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Site2Check', ['fixture indexed', 'site exits 0', 'first run: 9 pages written, 0 unchanged, 13 charts laid out (unit 1 chart, type 2)',
    'B1 POSITIVE CONTROL: find-callers names 2 callers of TStore.Load', 'B1 TStore.Load callers on the page = find-callers --resolved (caller + site line)',
    'B1 TStore.Load impact on the page = impact --format json levels', 'B1 unit-level MakeStore callers on the unit page = find-callers', 'B1 a caller links to its own member block',
    'private Normalize is not listed (its caller Load is not shown twice)', 'a routine nobody calls but one: Save lists exactly TRunner.Run',
    'POSITIVE CONTROL: an uncalled routine says so and lists no caller / impact', 'DFM: the handler names its event (symbol fact)',
    'DFM: the form page wiring list = wiring --qname (handler, dfm, line)', 'POSITIVE CONTROL: a class with no DFM has no wiring list',
    'tables: Load reads CUSTOMERS', 'tables: Save writes ORDERS', 'tables: the type page sums its members (reads CUSTOMERS, writes ORDERS)',
    'POSITIVE CONTROL: a routine without SQL shows no tables row', 'type page: two charts (inheritance + collaboration)',
    'collaboration: TStore is held by TRunner and TSiteForm (chart links)', 'collaboration: TRunner has a TStore (private field FStore counts)', 'unit page: still one chart',
    'outside: a unit outside the project (Vcl.Forms) is drawn grey', 'POSITIVE CONTROL: a project unit on the same side (SiteCore) stays amber',
    'POSITIVE CONTROL: the outside unit keeps its known prefix in the tooltip', 'outside: an ancestor outside the project (TForm) is drawn grey',
    'outside: an ancestor of unknown kind has no "?" prefix in its tooltip', 'POSITIVE CONTROL: the focus node of the type page is not grey',
    'B2 POSITIVE CONTROL: an unchanged re-run rewrites 0 pages and lays out 0 charts', 'B2 unchanged re-run: every page keeps its bytes and its write time',
    'edited unit reindexed', 'B2 incremental after one edited unit: 3 pages rewritten (count from the summary)',
    'B2 exactly the edited unit''s pages and its direct neighbours changed', 'B2 SiteFar and SiteForm pages untouched (bytes and write time)',
    'B2 a page of a symbol that no longer exists is removed', 'B2 --full lays out every chart again', 'B2 the incremental tree is byte-identical to a fresh full run',
    'B2 POSITIVE CONTROL: the tree comparer sees a one-byte change', 'B1 after the edit: callers still equal find-callers (moved line)', '7-bit ASCII output']);
  TDUnitX.RegisterTestFixture(TDLT3s2Site2DepthTest);

end.
