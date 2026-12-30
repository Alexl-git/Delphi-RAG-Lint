unit DLT.T2o1.SiteSite;

/// <summary>Twin of run_v160_SITE_site.ps1 (v160 SITE, G-77 S3): `drag-lint site`, the API reference site MVP. A1 page count = indexed units + classes / interfaces (from `sql`), 0 dead internal links, every page offline; A2 a symbol with exception cref and remarks renders both (positive control: a member without them has neither); A3 two runs on an unchanged index give byte-identical trees (positive control: the comparer sees a one-byte change); plus DocInsight markup, one chart per unit page and two per type page, the shared viewer, refusals and exit codes, --max-pages, the chart reuse rule (REVFIX-161) and --project without its index.</summary>
/// <remarks>Same checks and expectations as the runner (43 checks plus the 5-id -BigDb arm); the runner's optional -BigDb part runs when DLT_SITE_BIGDB names the index (on a scratch copy), else its 5 ids pass with a SKIP detail. Fixture: tests\fixtures\site copied into a scratch folder. The engine runs in-process (TDLEngine) with DRAGLINT_DOT pointing at the Graphviz dot.exe the runner names (a missing dot.exe fails the first check, as the runner's FATAL). The "node --check" check records a SKIP detail and passes only when node.exe is not on PATH (see TWINNED.txt). Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v160_SITE_site.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1SiteSiteTest = class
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
    procedure O1SiteSiteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.DotExe,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.Engine,
  DLT.Process,
  DLT.T4f.Common,
  DLT.TwinKit;

const
  PageSymbols = 8;
  MaxPages = 3;
  MaxAscii = $7F;
  BigIds: array[0..4] of string = ('BIG site exits 0', 'BIG A1 page count = indexed units + classes / interfaces (sql)', 'BIG A1 0 dead internal links', 'BIG A1 offline', 'BIG A3 byte-identical second run');
  ShownDead = 5;
  ExitUsage = 2;
  ExitBadFlag = 3;
  PageCountSql = 'SELECT COUNT(DISTINCT lower(qualified_name)) FROM symbols WHERE kind IN (''unit'',''program'',''library'',''package'',''class'',''interface'')';

type
  /// <summary>Exit code and both outputs of one verb run.</summary>
  TRun = record
    Code: Integer;
    Out, Err: string;
  end;

  /// <summary>Static helpers of the site checks: link checker, tree hashes, offline check.</summary>
  TSiteKit = class
  public
    /// <summary>Runs `site` or another verb in-process from the scratch folder.</summary>
    /// <param name="pFx">The scratch fixture.</param>
    /// <param name="pArgs">Verb and arguments.</param>
    /// <returns>The exit code and the outputs.</returns>
    class function Run(pFx: TC4Fx; const pArgs: array of string): TRun;
    /// <summary>The page files of a site: units\*.html and types\*.html, units first, each sorted.</summary>
    /// <param name="pRoot">Site root.</param>
    /// <returns>The paths.</returns>
    class function PageFiles(const pRoot: string): TArray<string>;
    /// <summary>The dead relative links of a site: href, src and xlink:href of every page and every url of the search index.</summary>
    /// <param name="pRoot">Site root.</param>
    /// <returns>One text per dead link.</returns>
    class function DeadLinks(const pRoot: string): TArray<string>;
    /// <summary>SHA-256 line per file of a tree: relative path and hash, in path order.</summary>
    /// <param name="pRoot">Tree root.</param>
    /// <returns>The lines joined by LF.</returns>
    class function TreeHashes(const pRoot: string): string;
    /// <summary>Files that are not offline-safe: a remote src / href in a page, a remote url, an import or a fetch in css / js.</summary>
    /// <param name="pRoot">Site root.</param>
    /// <returns>The file names.</returns>
    class function OfflineProblems(const pRoot: string): TArray<string>;
    /// <summary>Whether a text holds a chart count per page kind.</summary>
    /// <param name="pText">Page text.</param>
    /// <returns>The number of svg elements.</returns>
    class function SvgCount(const pText: string): Integer;
  end;

class function TSiteKit.Run(pFx: TC4Fx; const pArgs: array of string): TRun;
begin
  SetEnvironmentVariable('DRAGLINT_DOT', PChar(DotExe));
  try
    var R: TDLRunResult:= TDLEngine.Run(pArgs, pFx.Work);
    Result.Code:= R.ExitCode;
    Result.Out:= R.StdOut;
    Result.Err:= R.StdErr;
  finally
    SetEnvironmentVariable('DRAGLINT_DOT', nil);
  end;
end;

class function TSiteKit.PageFiles(const pRoot: string): TArray<string>;
begin
  Result:= nil;
  for var Sub: string in ['units', 'types'] do
    if TDirectory.Exists(TPath.Combine(pRoot, Sub)) then
    begin
      var Fs: TArray<string>:= TDirectory.GetFiles(TPath.Combine(pRoot, Sub), '*.html');
      TArray.Sort<string>(Fs);
      Result:= Result + Fs;
    end;
end;

class function TSiteKit.DeadLinks(const pRoot: string): TArray<string>;
begin
  Result:= nil;
  var Ids: TDictionary<string, TList<string>>:= TDictionary<string, TList<string>>.Create;
  try
    var IdsOf: TFunc<string, TList<string>>:=
      function(pPath: string): TList<string>
      begin
        if not Ids.TryGetValue(pPath, Result) then
        begin
          Result:= TList<string>.Create;
          for var M: TMatch in TRegEx.Matches(TFile.ReadAllText(pPath), '\bid="([^"]+)"') do
            Result.Add(M.Groups[1].Value);
          Ids.Add(pPath, Result);
        end;
      end;
    var Dead: TList<string>:= TList<string>.Create;
    try
      var CheckOne: TProc<string, string, string>:=
        procedure(pFrom, pBase, pLink: string)
        begin
          if TRegEx.IsMatch(pLink, '^(draglint:|https?:|mailto:|javascript:|data:image/)') then  // a drawing inside the page is no link
            Exit;
          var Link: string:= pLink.Replace('&amp;', '&');
          var Fil: string:= Link;
          var Frag: string:= '';
          var At: Integer:= Link.IndexOf('#');
          if At >= 0 then
          begin
            Fil:= Link.Substring(0, At);
            Frag:= Link.Substring(At + 1);
          end;
          var Target: string:= (if Fil = '' then pFrom else TPath.GetFullPath(TPath.Combine(pBase, Fil.Replace('/', '\'))));
          if not TFile.Exists(Target) then
          begin
            Dead.Add(pFrom + ' -> ' + pLink);
            Exit;
          end;
          if (Frag <> '') and Target.EndsWith('.html', True) and not IdsOf(Target).Contains(Frag) then
            Dead.Add(pFrom + ' -> ' + pLink + ' (no id)');
        end;
      for var F: string in TDirectory.GetFiles(pRoot, '*.html', TSearchOption.soAllDirectories) do
      begin
        // inline script text builds markup from data (the hub search); its links are the search index, checked below
        var H: string:= TRegEx.Replace(TFile.ReadAllText(F), '<script>.*?</script>', '', [roSingleLine]);
        for var M: TMatch in TRegEx.Matches(H, '(?:\bhref|\bsrc|xlink:href)="([^"]*)"') do
          CheckOne(F, TPath.GetDirectoryName(F), M.Groups[1].Value);
      end;
      var Js: string:= TPath.Combine(pRoot, 'search-index.json');
      if TFile.Exists(Js) then
      begin
        var J: TJSONValue:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Js));
        try
          if J is TJSONArray then
            for var E: TJSONValue in TJSONArray(J) do
              CheckOne(Js, pRoot, C4Str(E, 'u'));
        finally
          J.Free;
        end;
      end;
      Result:= Dead.ToArray;
    finally
      Dead.Free;
    end;
  finally
    for var L: TList<string> in Ids.Values do
      L.Free;
    Ids.Free;
  end;
end;

class function TSiteKit.TreeHashes(const pRoot: string): string;
begin
  var Files: TArray<string>:= TDirectory.GetFiles(pRoot, '*', TSearchOption.soAllDirectories);
  TArray.Sort<string>(Files);
  Result:= '';
  var Full: string:= ExcludeTrailingPathDelimiter(TPath.GetFullPath(pRoot));
  for var F: string in Files do
    Result:= Result + F.Substring(Length(Full)) + '|' + TTwinKit.HashOf(F) + #10;
end;

class function TSiteKit.OfflineProblems(const pRoot: string): TArray<string>;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(pRoot, '*.html', TSearchOption.soAllDirectories) do
    if TRegEx.IsMatch(TFile.ReadAllText(F), '(?:\bsrc|\bhref)\s*=\s*"(?:https?:)?//') then
      Result:= Result + [TPath.GetFileName(F)];
  for var Ext: string in ['*.css', '*.js'] do
    for var F: string in TDirectory.GetFiles(pRoot, Ext, TSearchOption.soAllDirectories) do
    begin
      var T: string:= TFile.ReadAllText(F);
      if TRegEx.IsMatch(T, 'url\(\s*[''"]?https?:') or T.Contains('@import') or TRegEx.IsMatch(T, '\bfetch\(') then
        Result:= Result + [TPath.GetFileName(F)];
    end;
end;

class function TSiteKit.SvgCount(const pText: string): Integer;
begin
  Result:= TRegEx.Matches(pText, '<svg\b').Count;
end;

/// <summary>A published file's text.</summary>
function Txt(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath);
end;

/// <summary>Whether every byte of every file of a tree is 7-bit ASCII.</summary>
function AllAscii(const pRoot: string): Boolean;
begin
  Result:= True;
  for var F: string in TDirectory.GetFiles(pRoot, '*', TSearchOption.soAllDirectories) do
    for var B: Byte in TFile.ReadAllBytes(F) do
      if B > MaxAscii then
        Exit(False);
end;

/// <summary>The (charts laid out, charts reused) of a site run's summary line; -1 each when absent.</summary>
procedure ChartCounts(const pOut: string; out pLaid, pReused: Integer);
begin
  pLaid:= -1;
  pReused:= -1;
  var M: TMatch:= TRegEx.Match(pOut, '(\d+) chart\(s\) laid out, (\d+) reused');
  if M.Success then
  begin
    pLaid:= StrToInt(M.Groups[1].Value);
    pReused:= StrToInt(M.Groups[2].Value);
  end;
end;

procedure TDLT2o1SiteSiteTest.SetupFixture;  // dl:ok cyclomatic-complexity@d000 -- REVIEWED 2026-12-09 DTEST2o: one script transcribed check for check from the runner; each check id maps to one FRec.Add in run order and shares the scratch state
begin
  FRec:= TC4Rec.Create;
  if DotExe = '' then Exit;  // SKIP: every check reports it
  var Fx: TC4Fx:= TC4Fx.Create('t2osite');
  try
    Fx.CopyFixture('tests\fixtures\site');
    var Db: string:= Fx.P('site.sqlite');
    var R: TRun:= TSiteKit.Run(Fx, ['index', '--project', Fx.P('SiteFix.dproj'), '--db', Db]);
    FRec.Add('fixture indexed', TFile.Exists(DotExe) and TFile.Exists(Db) and (R.Code = 0), 'exit=' + IntToStr(R.Code) + ' dot.exe present=' + BoolToStr(TFile.Exists(DotExe), True));

    // ---- usage and refusals
    R:= TSiteKit.Run(Fx, ['site']);
    FRec.Add('no --db / --project: exit 2', R.Code = ExitUsage, 'exit=' + IntToStr(R.Code) + ' err=' + R.Err.Trim);
    R:= TSiteKit.Run(Fx, ['site', '--db', Db]);
    FRec.Add('no --output: exit 2', R.Code = ExitUsage, 'exit=' + IntToStr(R.Code));
    R:= TSiteKit.Run(Fx, ['site', '--db', Db, '--output', Fx.P('x'), '--bogus']);
    FRec.Add('unknown flag: exit 3', R.Code = ExitBadFlag, 'exit=' + IntToStr(R.Code));
    R:= TSiteKit.Run(Fx, ['site', '--db', Db, '--output', Fx.P('x'), '--max-pages', '0']);
    FRec.Add('--max-pages 0: exit 2', R.Code = ExitUsage, 'exit=' + IntToStr(R.Code));
    R:= TSiteKit.Run(Fx, ['site', '--db', Fx.P('none.sqlite'), '--output', Fx.P('x')]);
    FRec.Add('missing index: exit 2', R.Code = ExitUsage, 'exit=' + IntToStr(R.Code));
    TDirectory.CreateDirectory(Fx.P('foreign'));
    TFile.WriteAllText(Fx.P('foreign\keep.txt'), 'mine');
    R:= TSiteKit.Run(Fx, ['site', '--db', Db, '--output', Fx.P('foreign')]);
    FRec.Add('non-empty folder without the site marker: exit 2, nothing written or removed', (R.Code = ExitUsage) and TFile.Exists(Fx.P('foreign\keep.txt')) and not TFile.Exists(Fx.P('foreign\index.html')),
      'exit=' + IntToStr(R.Code) + ' err=' + R.Err.Trim);

    // ---- run 1
    var Out1: string:= Fx.P('site1');
    R:= TSiteKit.Run(Fx, ['site', '--db', Db, '--output', Out1]);
    FRec.Add('site exits 0', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' out=' + R.Out.Trim + ' err=' + R.Err.Trim);

    // A1: page count from sql
    var Sq: TTwinRows:= TTwinKit.Sql(Fx, Db, PageCountSql);
    var Expected: Integer:= (if Sq.Count > 0 then StrToIntDef(Sq.Rows[0][0], -1) else -1);
    var Pages: TArray<string>:= TSiteKit.PageFiles(Out1);
    FRec.Add('A1 POSITIVE CONTROL: the fixture has 8 page symbols (3 units + 5 classes / interfaces)', Expected = PageSymbols, 'sql=' + IntToStr(Expected));
    FRec.Add('A1 page count = indexed units + classes / interfaces (sql)', Length(Pages) = Expected, 'pages=' + IntToStr(Length(Pages)) + ' sql=' + IntToStr(Expected));
    FRec.Add('A1 the summary line names the count', R.Out.Contains('site: ' + IntToStr(Expected) + ' page(s)'), R.Out.Trim);
    FRec.Add('hub written', TFile.Exists(TPath.Combine(Out1, 'index.html')), '');
    var Dead: TArray<string>:= TSiteKit.DeadLinks(Out1);
    FRec.Add('A1 0 dead internal links (pages, hub, search index)', (Length(Pages) > 0) and (Length(Dead) = 0), TTwinKit.Join(Copy(Dead, 0, ShownDead)));
    // positive control: one dead link planted into a copy is found
    TDirectory.Copy(Out1, Fx.P('deadcopy'));
    TFile.AppendAllText(TSiteKit.PageFiles(Fx.P('deadcopy'))[0], '<a href="../types/No.Such.Page.html">x</a><a href="#no-such-id">y</a>', TEncoding.ASCII);
    FRec.Add('A1 POSITIVE CONTROL: the link checker finds 2 planted dead links', Length(TSiteKit.DeadLinks(Fx.P('deadcopy'))) = 2, '');
    var Off: TArray<string>:= TSiteKit.OfflineProblems(Out1);
    FRec.Add('A1 every page opens offline: no remote script, style, image or fetch', Length(Off) = 0, TTwinKit.Join(Off));
    var Hub: string:= Txt(TPath.Combine(Out1, 'index.html'));
    TFile.AppendAllText(Fx.P('deadcopy\index.html'), '<script src="https://cdn.example.invalid/x.js"></script>', TEncoding.ASCII);
    FRec.Add('A1 POSITIVE CONTROL: the offline check sees a planted remote script', Length(TSiteKit.OfflineProblems(Fx.P('deadcopy'))) = 1, '');

    // one chart per unit page, two per type page (1.61 G-77 S4 adds the collaboration chart), viewer v1
    var NoChart: TArray<string>:= nil;
    for var P: string in Pages do
      if TSiteKit.SvgCount(Txt(P)) <> (if SameText(TPath.GetFileName(TPath.GetDirectoryName(P)), 'types') then 2 else 1) then
        NoChart:= NoChart + [TPath.GetFileName(P)];
    FRec.Add('one chart (svg) per unit page, two per type page', Length(NoChart) = 0, TTwinKit.Join(NoChart));
    var B: string:= Txt(TPath.Combine(Out1, 'units\SiteB.html'));
    FRec.Add('page loads the shared viewer v1 and the site css', TRegEx.IsMatch(B, '<script src="\.\./viewer\.js">') and TRegEx.IsMatch(B, 'href="\.\./site\.css"') and
      TRegEx.IsMatch(Txt(TPath.Combine(Out1, 'viewer.js')), 'var VIEWER = 1;'), '');
    var SvgB: string:= TRegEx.Match(B, '<svg\b.*?</svg>', [roSingleLine]).Value;
    FRec.Add('unit chart: uses -> sibling page link (recentre = link)', TRegEx.IsMatch(SvgB, 'xlink:href="\.\./units/SiteA\.html"'), '');
    FRec.Add('unit chart: the focus opens its declaration (draglint://)', TRegEx.IsMatch(SvgB, 'xlink:href="draglint://open\?file=[^"]*SiteB\.pas&amp;line=1"'), '');
    var Leaf: string:= Txt(TPath.Combine(Out1, 'types\SiteB.TFixLeaf.html'));
    var SvgL: string:= TRegEx.Match(Leaf, '<svg\b.*?</svg>', [roSingleLine]).Value;
    FRec.Add('type chart: ancestor and descendant link to their pages', TRegEx.IsMatch(SvgL, 'xlink:href="\.\./types/SiteA\.TFixBase\.html"') and TRegEx.IsMatch(SvgL, 'xlink:href="\.\./types/SiteB\.THidden\.html"'), '');

    // A2: exceptions + remarks, with a positive control
    var Base: string:= Txt(TPath.Combine(Out1, 'types\SiteA.TFixBase.html'));
    var Load: string:= TRegEx.Match(Base, '<section class="member" id="m-Load">.*?</section>', [roSingleLine]).Value;
    var Save: string:= TRegEx.Match(Base, '<section class="member" id="m-Save">.*?</section>', [roSingleLine]).Value;
    FRec.Add('A2 Load renders its <exception cref> (EFixError, linked)', TRegEx.IsMatch(Load, 'class="doc-exc".*?<a href="\.\./types/SiteA\.EFixError\.html">EFixError</a>.*?The store cannot be read', [roSingleLine]), 'len=' + IntToStr(Length(Load)));
    FRec.Add('A2 Load renders its <remarks> (para, see cref linked)', TRegEx.IsMatch(Load, 'class="doc-remarks".*?<p>Not thread-safe; see <a href="\.\./types/SiteB\.TFixLeaf\.html">SiteB\.TFixLeaf</a>', [roSingleLine]), '');
    FRec.Add('A2 POSITIVE CONTROL: Save (summary only) renders neither', (Save <> '') and Save.Contains('Saves the shape') and not Save.Contains('doc-exc') and not Save.Contains('doc-remarks'), '');
    FRec.Add('DocInsight: summary <c> -> code, params, returns', Load.Contains('Loads the shape named <code>pName</code>') and TRegEx.IsMatch(Load, 'class="doc-params".*?<code>pName</code> The shape name', [roSingleLine]) and
      TRegEx.IsMatch(Load, 'class="doc-returns".*?True when the shape was found', [roSingleLine]), '');
    FRec.Add('DocInsight: type remarks on the type page', TRegEx.IsMatch(Base, '<main class="site">\s*<div class="doc">.*?class="doc-remarks".*?Ownership: the caller frees it', [roSingleLine]), '');
    FRec.Add('private members not listed, but counted', not Base.Contains('id="m-FName"') and TRegEx.IsMatch(Base, '1 private member\(s\) not listed'), '');
    FRec.Add('a short cref resolves (TFixBase on SiteB.TFixLeaf)', TRegEx.IsMatch(Leaf, 'inherits <a href="\.\./types/SiteA\.TFixBase\.html">TFixBase</a>'), '');
    FRec.Add('paramref and an entity render (CountShapes)', B.Contains('Counts the shapes of <code>pList</code> &lt;= FIX_MAX'), '');
    FRec.Add('unit page lists interface declarations only (CountShapes, FIX_MAX; not THidden)', B.Contains('id="m-CountShapes"') and B.Contains('id="m-FIX_MAX"') and not B.Contains('id="m-THidden"'), '');
    FRec.Add('an implementation-section class still gets its page', TFile.Exists(TPath.Combine(Out1, 'types\SiteB.THidden.html')) and
      Txt(TPath.Combine(Out1, 'types\SiteB.THidden.html')).Contains('section <b>implementation</b>'), '');
    var Idx: TJSONValue:= TJSONObject.ParseJSONValue(Txt(TPath.Combine(Out1, 'search-index.json')));
    try
      var KindN: Integer:= 0;
      var LoadN: Integer:= 0;
      if Idx is TJSONArray then
        for var E: TJSONValue in TJSONArray(Idx) do
        begin
          var K: string:= C4Str(E, 'k');
          if (K = 'unit') or (K = 'program') or (K = 'class') or (K = 'interface') then
            Inc(KindN);
          if C4Str(E, 'q') = 'SiteA.TFixBase.Load' then
            Inc(LoadN);
        end;
      FRec.Add('search index: every page and listed member', (KindN = Expected) and (LoadN = 1), 'pages ' + IntToStr(KindN) + ' load ' + IntToStr(LoadN));
    finally
      Idx.Free;
    end;
    FRec.Add('hub tree nests the classes under their unit', TRegEx.IsMatch(Hub, '<li><a href="units/SiteA\.html">SiteA</a>.*?<ul>.*?<a href="types/SiteA\.TFixBase\.html">TFixBase</a>', [roSingleLine]), '');
    FRec.Add('7-bit ASCII output', AllAscii(Out1), '');
    var Node: string:= FileSearch('node.exe', GetEnvironmentVariable('PATH'));
    if Node <> '' then
    begin
      { since 2.8 the script of the hub is search.js, on every page, and search-index.js is the folder search-data }
      var Ok: Boolean:= True;
      for var F: string in [TPath.Combine(Out1, 'search.js'), TPath.Combine(Out1, 'viewer.js')] + TDirectory.GetFiles(TPath.Combine(Out1, 'search-data')) do
        if TDLProcess.Run(Node, ['--check', F], Fx.Work).ExitCode <> 0 then
          Ok:= False;
      FRec.Add('hub script, viewer.js and search-index.js parse (node --check)', Ok, '');
    end
    else
      FRec.Add('hub script, viewer.js and search-index.js parse (node --check)', True, 'SKIP: node.exe is not on PATH (the runner skips this check too)');

    // A3: determinism
    var Out2: string:= Fx.P('site2');
    var R2: TRun:= TSiteKit.Run(Fx, ['site', '--db', Db, '--output', Out2]);
    FRec.Add('A3 second run exits 0', R2.Code = 0, 'exit=' + IntToStr(R2.Code));
    FRec.Add('A3 two runs on an unchanged index: byte-identical trees', TSiteKit.TreeHashes(Out1) = TSiteKit.TreeHashes(Out2), '');
    var R3: TRun:= TSiteKit.Run(Fx, ['site', '--db', Db, '--out', Out1]);  // the --out alias
    FRec.Add('A3 a re-run over its own site (marker) replaces it, byte-identical', (R3.Code = 0) and (TSiteKit.TreeHashes(Out1) = TSiteKit.TreeHashes(Out2)), 'exit=' + IntToStr(R3.Code));
    TDirectory.Copy(Out2, Fx.P('site2b'));
    TFile.AppendAllText(TSiteKit.PageFiles(Fx.P('site2b'))[0], ' ', TEncoding.ASCII);
    FRec.Add('A3 POSITIVE CONTROL: the tree comparer sees a one-byte change', TSiteKit.TreeHashes(Out2) <> TSiteKit.TreeHashes(Fx.P('site2b')), '');

    // --max-pages
    var Out3: string:= Fx.P('site3');
    R:= TSiteKit.Run(Fx, ['site', '--db', Db, '--output', Out3, '--max-pages', IntToStr(MaxPages)]);
    FRec.Add('--max-pages 3: three pages, a note, 0 dead links', (R.Code = 0) and (Length(TSiteKit.PageFiles(Out3)) = MaxPages) and TRegEx.IsMatch(R.Out, '3 of 8 page') and (Length(TSiteKit.DeadLinks(Out3)) = 0),
      'exit=' + IntToStr(R.Code) + ' pages=' + IntToStr(Length(TSiteKit.PageFiles(Out3))));

    // REVFIX-161: a chart's SVG is reused only from a page THIS engine wrote. Control first: a second run reuses every chart.
    var Laid, Reused: Integer;
    var Rr: TRun:= TSiteKit.Run(Fx, ['site', '--db', Db, '--output', Out1]);
    ChartCounts(Rr.Out, Laid, Reused);
    FRec.Add('R1 control: a second run into the same folder lays out nothing and reuses every chart', (Rr.Code = 0) and (Laid = 0) and (Reused > 0), Rr.Out.Trim);
    // pages written by another engine: no data-engine attribute (as 1.60 / 1.61-pre wrote them), or another version
    for var Pf: string in TSiteKit.PageFiles(Out1) do
      TFile.WriteAllText(Pf, TRegEx.Replace(Txt(Pf), ' data-engine="[^"]*"', ''), TEncoding.ASCII);
    Rr:= TSiteKit.Run(Fx, ['site', '--db', Db, '--output', Out1]);
    ChartCounts(Rr.Out, Laid, Reused);
    FRec.Add('R2 pages another engine wrote: every chart is laid out again, none reused', (Rr.Code = 0) and (Reused = 0) and (Laid > 0), Rr.Out.Trim);
    // --project resolves the index (here: the _D-RAG default beside the project, which is absent -> exit 2 names it)
    R:= TSiteKit.Run(Fx, ['site', '--project', Fx.P('SiteFix.dproj'), '--output', Fx.P('x2')]);
    FRec.Add('--project without its index: exit 2 naming the index command', (R.Code = ExitUsage) and R.Err.Contains('drag-lint index --project'), 'exit=' + IntToStr(R.Code));

    // the runner's -BigDb arm: a real project index (slow, not in the battery). Here DLT_SITE_BIGDB names it; the twin works on a scratch COPY.
    var BigSrc: string:= GetEnvironmentVariable('DLT_SITE_BIGDB');
    var BigDb: string:= (if BigSrc <> '' then TT4fDb.ScratchCopy(BigSrc, Fx.P('bigdb')) else '');
    if BigDb <> '' then
    begin
      var Big1: string:= Fx.P('big1');
      var Big2: string:= Fx.P('big2');
      var Bt: TRun:= TSiteKit.Run(Fx, ['site', '--db', BigDb, '--output', Big1]);
      FRec.Add('BIG site exits 0', Bt.Code = 0, 'exit=' + IntToStr(Bt.Code) + ' err=' + Bt.Err.Trim);
      var BigRows: TTwinRows:= TTwinKit.Sql(Fx, BigDb, PageCountSql);
      var BigExp: Integer:= (if BigRows.Count > 0 then StrToIntDef(BigRows.Rows[0][0], -1) else -1);
      var BigN: Integer:= Length(TSiteKit.PageFiles(Big1));
      FRec.Add('BIG A1 page count = indexed units + classes / interfaces (sql)', BigN = BigExp, 'pages=' + IntToStr(BigN) + ' sql=' + IntToStr(BigExp));
      var BigDead: TArray<string>:= TSiteKit.DeadLinks(Big1);
      FRec.Add('BIG A1 0 dead internal links', Length(BigDead) = 0, TTwinKit.Join(Copy(BigDead, 0, ShownDead)));
      var BigOff: TArray<string>:= TSiteKit.OfflineProblems(Big1);
      FRec.Add('BIG A1 offline', Length(BigOff) = 0, TTwinKit.Join(BigOff));
      Bt:= TSiteKit.Run(Fx, ['site', '--db', BigDb, '--output', Big2]);
      FRec.Add('BIG A3 byte-identical second run', (Bt.Code = 0) and (TSiteKit.TreeHashes(Big1) = TSiteKit.TreeHashes(Big2)), '');
    end
    else
      for var BigId: string in BigIds do
        FRec.Add(BigId, True, 'SKIP: DLT_SITE_BIGDB not set (the runner skips this arm without -BigDb)');  finally
    Fx.Free;
  end;
end;

procedure TDLT2o1SiteSiteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1SiteSiteTest.O1SiteSiteCheck(const pId: string);
begin
  if DotExe = '' then
  begin
    Assert.Pass('SKIP: ' + DotSkipReason);
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1SiteSiteCheck', ['fixture indexed', 'no --db / --project: exit 2', 'no --output: exit 2', 'unknown flag: exit 3', '--max-pages 0: exit 2', 'missing index: exit 2',
    'non-empty folder without the site marker: exit 2, nothing written or removed', 'site exits 0', 'A1 POSITIVE CONTROL: the fixture has 8 page symbols (3 units + 5 classes / interfaces)',
    'A1 page count = indexed units + classes / interfaces (sql)', 'A1 the summary line names the count', 'hub written', 'A1 0 dead internal links (pages, hub, search index)',
    'A1 POSITIVE CONTROL: the link checker finds 2 planted dead links', 'A1 every page opens offline: no remote script, style, image or fetch', 'A1 POSITIVE CONTROL: the offline check sees a planted remote script',
    'one chart (svg) per unit page, two per type page', 'page loads the shared viewer v1 and the site css', 'unit chart: uses -> sibling page link (recentre = link)',
    'unit chart: the focus opens its declaration (draglint://)', 'type chart: ancestor and descendant link to their pages', 'A2 Load renders its <exception cref> (EFixError, linked)',
    'A2 Load renders its <remarks> (para, see cref linked)', 'A2 POSITIVE CONTROL: Save (summary only) renders neither', 'DocInsight: summary <c> -> code, params, returns',
    'DocInsight: type remarks on the type page', 'private members not listed, but counted', 'a short cref resolves (TFixBase on SiteB.TFixLeaf)', 'paramref and an entity render (CountShapes)',
    'unit page lists interface declarations only (CountShapes, FIX_MAX; not THidden)', 'an implementation-section class still gets its page', 'search index: every page and listed member',
    'hub tree nests the classes under their unit', '7-bit ASCII output', 'hub script, viewer.js and search-index.js parse (node --check)', 'A3 second run exits 0',
    'A3 two runs on an unchanged index: byte-identical trees', 'A3 a re-run over its own site (marker) replaces it, byte-identical', 'A3 POSITIVE CONTROL: the tree comparer sees a one-byte change',
    '--max-pages 3: three pages, a note, 0 dead links', 'R1 control: a second run into the same folder lays out nothing and reuses every chart',
    'R2 pages another engine wrote: every chart is laid out again, none reused', '--project without its index: exit 2 naming the index command',
    'BIG site exits 0', 'BIG A1 page count = indexed units + classes / interfaces (sql)', 'BIG A1 0 dead internal links', 'BIG A1 offline', 'BIG A3 byte-identical second run']);
  TDUnitX.RegisterTestFixture(TDLT2o1SiteSiteTest);

end.
