unit DLT.T4fs17.V152IntMenutreeCmd152;

/// <summary>Twin of run_v152_INT_menutree_cmd152.ps1 (lane v152 INT-MENUTREE), BOTH parts: (1) the plugin project of THIS checkout (src\delphi-plugin\dclDragLintWizard.dproj) is indexed into a private DB and `menu-tree` must show the 1.52 command table (TCmd152Command records registered by each DragLint.Plugin.Cmd.X unit) with its REAL paths and handlers: static controls, the eleven table rows (eight with their handler names), no unbound "&lt;dynamic: Cmd.* / LevelName&gt;" row, the hidden row absent and two visible rows present, exactly one submenu per caption in the JSON tree; (2) `featuregen check --level full` names the Editor right-click level and every registered row variable: no C line for the four Find Usages scope rows, a TaskDialog caption is not an Editor context item.</summary>
/// <remarks>Twin of run_v152_INT_menutree_cmd152.ps1, check for check: all 39 labels in the runner's order (33 of part 1, 6 of part 2; the runner's -SkipFeatureGen switch is not given, so part 2 runs). Every engine call is a SPAWNED engine; the "paths" run merges stderr into the text (2&gt;&amp;1) and the JSON run discards it (2&gt;$null), as the runner does. featuregen.exe is found as tools\featuregen-ensure.ps1 does (FEATUREGEN_EXE, else src\tools\featuregen\featuregen.exe when it is not older than its newest .pas / .dpr, else it is rebuilt with build\_build_featuregen_local.bat, BUILD_EXITCODE=0 and no dcc error required) and run as a spawned exe against this checkout with the private engine as --engine. Category T4fs17.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-09 DTEST4F: DUnitX is a library unit outside the scratch lint index, as in every other area unit
  DLT.T2c4.Common;

type
  /// <summary>run_v152_INT_menutree_cmd152.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs17')]
  TDLT4fs17V152IntMenutreeCmd152Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S17MenutreeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  System.Math,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

type
  /// <summary>One expected table row: its path and the handler name its location must end in ('' = not checked).</summary>
  TWantRow = record
    Path: string;
    Handler: string;
  end;

const
  LabIndex = 'index the plugin project';
  LabPaths = 'menu-tree --format paths ran';
  LabCtl1 = 'control: static path present: drag-lint > Code Quality > Run Lint All (Full Report)...';
  LabCtl2 = 'control: static path present: drag-lint > Find Usages...';
  LabDyn = 'no <dynamic: Cmd.* / LevelName> row is left';
  LabHidden = 'hidden row absent: Verify All Callers Pass an In-Range Index...';
  LabVis1 = 'visible row present: Param Array Assistant...';
  LabVis2 = 'visible row present: Generate / Update ORM Source...';
  LabRoot = 'json: drag-lint root parsed';
  LabKeeps = 'json: ''Code Quality'' keeps its static items AND gains the table rows';
  LabFgControl = 'control: featuregen check full ran and read the menu tree';
  LabFgTask = 'featuregen: a TaskDialog caption is not an Editor context item';
  Wants: array[0..10] of TWantRow = (
    (Path: 'drag-lint > Analyze > Check Initialization of Identifier at Cursor...'; Handler: 'InvokeCheckInit'),
    (Path: 'drag-lint > Field Repository > Open Field Repository Editor...'; Handler: 'InvokeOpenEditor'),
    (Path: 'drag-lint > Field Repository > Refresh Schema from Database...'; Handler: 'InvokeRefreshSchema'),
    (Path: 'drag-lint > Field Repository > FDMemTable from CSV...'; Handler: 'InvokeMemTableFromCsv'),
    (Path: 'drag-lint > Find Usages > This symbol'; Handler: 'InvokeScopeSymbol'),
    (Path: 'drag-lint > Find Usages > Project'; Handler: 'InvokeScopeProject'),
    (Path: 'drag-lint > Find Usages > Group'; Handler: 'InvokeScopeGroup'),
    (Path: 'drag-lint > Find Usages > Everywhere'; Handler: 'InvokeScopeEverywhere'),
    (Path: 'drag-lint > Code Quality > Disable Rule...'; Handler: ''),
    (Path: 'drag-lint > Code Quality > Fix with drag-lint (finding at cursor)'; Handler: ''),
    (Path: 'drag-lint > Refactor > Extract Constant (literal at cursor)...'; Handler: ''));
  Subs: array[0..3] of string = ('Code Quality', 'Find Usages', 'Field Repository', 'Analyze');
  Scopes: array[0..3] of string = ('This symbol', 'Project', 'Group', 'Everywhere');

/// <summary>The label of the row check of a want row.</summary>
function RowLab(const pPath: string): string;
begin
  Result:= 'row: ' + pPath;
end;

/// <summary>The label of the handler check of a want row.</summary>
function HandlerLab(const pHandler: string): string;
begin
  Result:= 'handler of it ends in .' + pHandler;
end;

/// <summary>The label of the one-submenu check of a caption.</summary>
function SubLab(const pCaption: string): string;
begin
  Result:= 'json: exactly one ''' + pCaption + ''' submenu under drag-lint';
end;

/// <summary>The label of the featuregen C-line check of a scope.</summary>
function ScopeLab(const pScope: string): string;
begin
  Result:= 'featuregen: no C line for ''drag-lint > Find Usages > ' + pScope + ''' (menu or Editor context)';
end;

/// <summary>The child nodes of a menu-tree JSON node (empty for nil).</summary>
function Kids(pNode: TJSONValue): TArray<TJSONValue>;
begin
  Result:= nil;
  if pNode = nil then
    Exit;
  var Ch: TJSONValue:= pNode.FindValue('children');
  if Ch is TJSONArray then
    for var V: TJSONValue in TJSONArray(Ch) do
      Result:= Result + [V];
end;

/// <summary>Number of children with a caption and kind.</summary>
function CountKid(pNode: TJSONValue; const pCaption, pKind: string): Integer;
begin
  Result:= 0;
  for var K: TJSONValue in Kids(pNode) do
    if SameText(C4Str(K, 'caption'), pCaption) and SameText(C4Str(K, 'kind'), pKind) then
      Inc(Result);
end;

/// <summary>The row keys ending in " > caption".</summary>
function RowsEndingIn(pRows: TDictionary<string, string>; const pCaption: string): TArray<string>;
begin
  Result:= nil;
  for var K: string in pRows.Keys do
    if K.EndsWith(' > ' + pCaption, False) then
      Result:= Result + [K];
end;

/// <summary>The runner's Get-FeatureGenExe: FEATUREGEN_EXE, else the checkout's featuregen.exe when it is not older than its newest .pas / .dpr, else a rebuild with build\_build_featuregen_local.bat.</summary>
/// <exception cref="EFileNotFoundException">No exe and the rebuild failed (the runner throws).</exception>
function FeatureGenExe: string;
begin
  var Env: string:= GetEnvironmentVariable('FEATUREGEN_EXE');
  if Env <> '' then
  begin
    if not TFile.Exists(Env) then
      raise EFileNotFoundException.Create('featuregen.exe not found: ' + Env);
    Exit(Env);
  end;
  var Dir: string:= TDLPaths.Repo('src\tools\featuregen');
  var Exe: string:= TPath.Combine(Dir, 'featuregen.exe');
  var Reason: string:= '';
  var Newest: TDateTime:= 0;
  if TDirectory.Exists(Dir) then
    for var F: string in TDirectory.GetFiles(Dir) do
      if SameText(ExtractFileExt(F), '.pas') or SameText(ExtractFileExt(F), '.dpr') then
        Newest:= Max(Newest, TFile.GetLastWriteTimeUtc(F));
  if not TFile.Exists(Exe) then
    Reason:= 'featuregen.exe is missing: ' + Exe
  else if TFile.GetLastWriteTimeUtc(Exe) < Newest then
    Reason:= 'featuregen.exe is older than its sources: ' + Exe;
  if Reason = '' then
    Exit(Exe);
  var Bat: string:= TDLPaths.Repo('build\_build_featuregen_local.bat');
  if not TFile.Exists(Bat) then
    raise EFileNotFoundException.Create(Reason + '; build script missing: ' + Bat);
  var B: TDLProcResult:= TDLProcess.Run('cmd.exe', ['/c', Bat], TDLPaths.RepoRoot, 600000);  // dl:ok large-magic-number@ff65 -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
  var BL: string:= B.Both;
  if (not BL.Contains('BUILD_EXITCODE=0')) or TRegEx.IsMatch(BL, '\[dcc\w*\] Error|: error ') then
    raise EFileNotFoundException.Create(Reason + '; the rebuild FAILED');
  if not TFile.Exists(Exe) then
    raise EFileNotFoundException.Create(Reason + '; the rebuild produced no exe');
  Result:= Exe;
end;

procedure TDLT4fs17V152IntMenutreeCmd152Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs17-menutree');
  var Rows: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    var Dproj: string:= TDLPaths.Repo('src\delphi-plugin\dclDragLintWizard.dproj');
    var Db: string:= Fx.P('plugin.sqlite');
    var Ri: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dproj, '--db', Db]);
    FRec.Add(LabIndex, Ri.ExitCode = 0, '(exit ' + IntToStr(Ri.ExitCode) + ')');
    var Rp: TDLProcResult:= TT3.Go(Fx, ['menu-tree', '--project', Dproj, '--db', Db, '--format', 'paths']);
    FRec.Add(LabPaths, Rp.ExitCode = 0, '(exit ' + IntToStr(Rp.ExitCode) + ')');
    for var Line: string in Rp.Both.Replace(#13#10, #10).Split([#10]) do
    begin
      if (Line.Trim = '') or Line.StartsWith('## ') then
        Continue;
      var C: TArray<string>:= Line.Split([#9]);
      Rows.AddOrSetValue(C[0], (if Length(C) > 1 then C[1] else ''));
    end;

    // positive control: static paths outside the table
    FRec.Add(LabCtl1, Rows.ContainsKey('drag-lint > Code Quality > Run Lint All (Full Report)...'));
    FRec.Add(LabCtl2, Rows.ContainsKey('drag-lint > Find Usages...'));

    // the table rows, at their real paths, with their handlers
    for var W: TWantRow in Wants do
    begin
      var Has: Boolean:= Rows.ContainsKey(W.Path);
      FRec.Add(RowLab(W.Path), Has);
      if Has and (W.Handler <> '') then
        FRec.Add(HandlerLab(W.Handler), TRegEx.IsMatch(Rows[W.Path], '\.' + TRegEx.Escape(W.Handler) + '$', [roIgnoreCase]), '(got ''' + Rows[W.Path] + ''')');
    end;

    // the unbound loop row is gone
    var Dyn: TArray<string>:= nil;
    for var K: string in Rows.Keys do
      if TRegEx.IsMatch(K, '<dynamic: (Cmd\.|LevelName)', [roIgnoreCase]) then
        Dyn:= Dyn + [K];
    FRec.Add(LabDyn, Length(Dyn) = 0, '(' + string.Join(' | ', Dyn) + ')');

    // hidden rows (Visible = False) are not on the live menu
    var Hit: TArray<string>:= RowsEndingIn(Rows, 'Verify All Callers Pass an In-Range Index...');
    FRec.Add(LabHidden, Length(Hit) = 0, '(' + string.Join(' | ', Hit) + ')');
    // positive control for the absence above: rows registered VISIBLE ARE on the live menu
    Hit:= RowsEndingIn(Rows, 'Param Array Assistant...');
    FRec.Add(LabVis1, Length(Hit) = 1, '(' + string.Join(' | ', Hit) + ')');
    Hit:= RowsEndingIn(Rows, 'Generate / Update ORM Source...');
    FRec.Add(LabVis2, Length(Hit) = 1, '(' + string.Join(' | ', Hit) + ')');

    // one submenu per caption: rows find the existing submenu, they never duplicate it
    var Json: string:= TT3.Go(Fx, ['menu-tree', '--project', Dproj, '--db', Db, '--format', 'json']).StdOut;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Json.Substring(System.Math.Max(0, Json.IndexOf('{'))));
    try
      var Root: TJSONValue:= nil;
      var Roots: TJSONValue:= (if J = nil then nil else J.FindValue('roots'));
      if Roots is TJSONArray then
        for var V: TJSONValue in TJSONArray(Roots) do
          if (Root = nil) and SameText(C4Str(V, 'caption'), 'drag-lint') then
            Root:= V;
      FRec.Add(LabRoot, Root <> nil);
      for var S: string in Subs do
        FRec.Add(SubLab(S), CountKid(Root, S, 'submenu') = 1, '(got ' + IntToStr(CountKid(Root, S, 'submenu')) + ')');
      var Cq: TJSONValue:= nil;
      for var K: TJSONValue in Kids(Root) do
        if (Cq = nil) and SameText(C4Str(K, 'caption'), 'Code Quality') and SameText(C4Str(K, 'kind'), 'submenu') then
          Cq:= K;
      var Caps: TArray<string>:= nil;
      for var K: TJSONValue in Kids(Cq) do
        Caps:= Caps + [C4Str(K, 'caption')];
      var HasRun, HasDis: Boolean;
      HasRun:= False;
      HasDis:= False;
      for var S: string in Caps do
      begin
        if SameText(S, 'Run Lint All (Full Report)...') then
          HasRun:= True;
        if SameText(S, 'Disable Rule...') then
          HasDis:= True;
      end;
      FRec.Add(LabKeeps, HasRun and HasDis, '(' + IntToStr(Length(Caps)) + ' children)');
    finally
      J.Free;
    end;

    // part 2: the featuregen check
    // featuregen's menu-tree walk needs the plugin index at its default place in the checkout (the main tree has it; a fresh worktree does not): build it with the private engine
    var PluginDb: string:= TDLPaths.Repo('src\delphi-plugin\_D-RAG\dclDragLintWizard.sqlite');
    if not TFile.Exists(PluginDb) then
    begin
      TDirectory.CreateDirectory(ExtractFilePath(PluginDb));
      TT3.Go(Fx, ['index', '--project', Dproj, '--db', PluginDb]);
    end;
    var Fg: string:= FeatureGenExe;
    var Chk: string:= TDLProcess.Run(Fg, ['check', '--level', 'full', '--repo', TDLPaths.RepoRoot, '--engine', TT3.Exe], TDLPaths.RepoRoot, 600000).Both;  // dl:ok large-magic-number@8cec, magic-literal@8cec -- REVIEWED 2026-12-09 DTEST4F: twin of a PowerShell runner kept 1:1 with it (test scaffolding, not product code; shape mirrors the runner arms)
    var CLines: TArray<string>:= nil;
    for var L: string in Chk.Replace(#13#10, #10).Split([#10]) do
      if TRegEx.IsMatch(L, '^\s*C: ', [roIgnoreCase]) then
        CLines:= CLines + [L];
    FRec.Add(LabFgControl, (TRegEx.IsMatch(Chk, 'check \(full\): PASS', [roIgnoreCase]) or TRegEx.IsMatch(Chk, 'check: \d+ failure\(s\)', [roIgnoreCase]))
      and TRegEx.IsMatch(Chk, '\[NOTE\] menu-tree: ', [roIgnoreCase]), '(' + Length(CLines).ToString + ' C lines)');
    for var Sc: string in Scopes do
    begin
      var Bad: Integer:= 0;
      for var L: string in CLines do
        if TRegEx.IsMatch(L, TRegEx.Escape('''drag-lint > Find Usages > ' + Sc + ''''), [roIgnoreCase]) then
          Inc(Bad);
      FRec.Add(ScopeLab(Sc), Bad = 0, '(' + Bad.ToString + ')');
    end;
    var Nearest: Integer:= 0;
    for var L: string in CLines do
      if TRegEx.IsMatch(L, 'Editor context menu \(nearest: [^)]*drag-lint > drag-lint: Disable Rule', [roIgnoreCase]) then
        Inc(Nearest);
    FRec.Add(LabFgTask, Nearest = 0);
  finally
    Rows.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs17V152IntMenutreeCmd152Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs17V152IntMenutreeCmd152Test.T1S17MenutreeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check labels in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= [LabIndex, LabPaths, LabCtl1, LabCtl2];
  for var W: TWantRow in Wants do
  begin
    Result:= Result + [RowLab(W.Path)];
    if W.Handler <> '' then
      Result:= Result + [HandlerLab(W.Handler)];
  end;
  Result:= Result + [LabDyn, LabHidden, LabVis1, LabVis2, LabRoot];
  for var S: string in Subs do
    Result:= Result + [SubLab(S)];
  Result:= Result + [LabKeeps, LabFgControl];
  for var Sc: string in Scopes do
    Result:= Result + [ScopeLab(Sc)];
  Result:= Result + [LabFgTask];
end;

initialization
  TC4Registry.Add('T1S17MenutreeCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs17V152IntMenutreeCmd152Test);

end.
