unit DLT.T3s6.V152IntMenutreeCmd152;

/// <summary>Twin (PARTIAL) of run_v152_INT_menutree_cmd152.ps1 (lane v152 INT-MENUTREE): the plugin project of THIS checkout (src\delphi-plugin\dclDragLintWizard.dproj) is indexed into a private DB and `menu-tree` must show the 1.52 command table (TCmd152Command records registered by each DragLint.Plugin.Cmd.X unit) with its REAL paths and handlers: static controls, the eleven table rows (eight with their handler names), no unbound "&lt;dynamic: Cmd.* / LevelName&gt;" row, the hidden row absent and two visible rows present, and exactly one submenu per caption in the JSON tree.</summary>
/// <remarks>33 of the runner's 39 checks (part 1, run with -SkipFeatureGen): 33 tests, 1:1. NOT twinned: part 2 (featuregen check --level full), 6 checks: it needs tools\featuregen-ensure.ps1 to build featuregen.exe with dcc, which is a compiled helper exe. Every engine call is a SPAWNED engine; the runner's "paths" run merges stderr into the text (2&gt;&amp;1) and the JSON run discards it (2&gt;$null), as here. Category t3s6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_INT_menutree_cmd152.ps1 twin (part 1).</summary>
  [TestFixture]
  [Category('t3s6')]
  TDLT3s6V152IntMenutreeCmd152Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per twinned Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1MenutreeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.JSON,
  System.Math,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common;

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

/// <summary>Whether any row key ends in " > caption" and how many.</summary>
function RowsEndingIn(pRows: TDictionary<string, string>; const pCaption: string): TArray<string>;
begin
  Result:= nil;
  for var K: string in pRows.Keys do
    if K.EndsWith(' > ' + pCaption, False) then
      Result:= Result + [K];
end;

procedure TDLT3s6V152IntMenutreeCmd152Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s6menutree');
  var Rows: TDictionary<string, string>:= TDictionary<string, string>.Create;
  try
    var Dproj: string:= TDLPaths.Repo('src\delphi-plugin\dclDragLintWizard.dproj');
    var Db: string:= Fx.P('plugin.sqlite');
    var Ri: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dproj, '--db', Db]);
    FRec.Add('index the plugin project', Ri.ExitCode = 0, '(exit ' + IntToStr(Ri.ExitCode) + ')');
    var Rp: TDLProcResult:= TT3.Go(Fx, ['menu-tree', '--project', Dproj, '--db', Db, '--format', 'paths']);
    FRec.Add('menu-tree --format paths ran', Rp.ExitCode = 0, '(exit ' + IntToStr(Rp.ExitCode) + ')');
    for var Line: string in Rp.Both.Replace(#13#10, #10).Split([#10]) do
    begin
      if (Line.Trim = '') or Line.StartsWith('## ') then
        Continue;
      var C: TArray<string>:= Line.Split([#9]);
      Rows.AddOrSetValue(C[0], (if Length(C) > 1 then C[1] else ''));
    end;

    // positive control: static paths outside the table
    FRec.Add('control: static path present: drag-lint > Code Quality > Run Lint All (Full Report)...', Rows.ContainsKey('drag-lint > Code Quality > Run Lint All (Full Report)...'));
    FRec.Add('control: static path present: drag-lint > Find Usages...', Rows.ContainsKey('drag-lint > Find Usages...'));

    // the table rows, at their real paths, with their handlers
    var Want: TArray<TArray<string>>:= [
      ['drag-lint > Analyze > Check Initialization of Identifier at Cursor...', 'InvokeCheckInit'],
      ['drag-lint > Field Repository > Open Field Repository Editor...', 'InvokeOpenEditor'],
      ['drag-lint > Field Repository > Refresh Schema from Database...', 'InvokeRefreshSchema'],
      ['drag-lint > Field Repository > FDMemTable from CSV...', 'InvokeMemTableFromCsv'],
      ['drag-lint > Find Usages > This symbol', 'InvokeScopeSymbol'],
      ['drag-lint > Find Usages > Project', 'InvokeScopeProject'],
      ['drag-lint > Find Usages > Group', 'InvokeScopeGroup'],
      ['drag-lint > Find Usages > Everywhere', 'InvokeScopeEverywhere'],
      ['drag-lint > Code Quality > Disable Rule...', ''],
      ['drag-lint > Code Quality > Fix with drag-lint (finding at cursor)', ''],
      ['drag-lint > Refactor > Extract Constant (literal at cursor)...', '']];
    FRec.Add('row: drag-lint > Analyze > Check Initialization of Identifier at Cursor...', Rows.ContainsKey(Want[0][0]));
    FRec.Add('  handler of it ends in .InvokeCheckInit', Rows.ContainsKey(Want[0][0]) and C4Rx(Rows[Want[0][0]], '\.InvokeCheckInit$'));
    FRec.Add('row: drag-lint > Field Repository > Open Field Repository Editor...', Rows.ContainsKey(Want[1][0]));
    FRec.Add('  handler of it ends in .InvokeOpenEditor', Rows.ContainsKey(Want[1][0]) and C4Rx(Rows[Want[1][0]], '\.InvokeOpenEditor$'));
    FRec.Add('row: drag-lint > Field Repository > Refresh Schema from Database...', Rows.ContainsKey(Want[2][0]));
    FRec.Add('  handler of it ends in .InvokeRefreshSchema', Rows.ContainsKey(Want[2][0]) and C4Rx(Rows[Want[2][0]], '\.InvokeRefreshSchema$'));
    FRec.Add('row: drag-lint > Field Repository > FDMemTable from CSV...', Rows.ContainsKey(Want[3][0]));
    FRec.Add('  handler of it ends in .InvokeMemTableFromCsv', Rows.ContainsKey(Want[3][0]) and C4Rx(Rows[Want[3][0]], '\.InvokeMemTableFromCsv$'));
    FRec.Add('row: drag-lint > Find Usages > This symbol', Rows.ContainsKey(Want[4][0]));
    FRec.Add('  handler of it ends in .InvokeScopeSymbol', Rows.ContainsKey(Want[4][0]) and C4Rx(Rows[Want[4][0]], '\.InvokeScopeSymbol$'));
    FRec.Add('row: drag-lint > Find Usages > Project', Rows.ContainsKey(Want[5][0]));
    FRec.Add('  handler of it ends in .InvokeScopeProject', Rows.ContainsKey(Want[5][0]) and C4Rx(Rows[Want[5][0]], '\.InvokeScopeProject$'));
    FRec.Add('row: drag-lint > Find Usages > Group', Rows.ContainsKey(Want[6][0]));
    FRec.Add('  handler of it ends in .InvokeScopeGroup', Rows.ContainsKey(Want[6][0]) and C4Rx(Rows[Want[6][0]], '\.InvokeScopeGroup$'));
    FRec.Add('row: drag-lint > Find Usages > Everywhere', Rows.ContainsKey(Want[7][0]));
    FRec.Add('  handler of it ends in .InvokeScopeEverywhere', Rows.ContainsKey(Want[7][0]) and C4Rx(Rows[Want[7][0]], '\.InvokeScopeEverywhere$'));
    FRec.Add('row: drag-lint > Code Quality > Disable Rule...', Rows.ContainsKey(Want[8][0]));
    FRec.Add('row: drag-lint > Code Quality > Fix with drag-lint (finding at cursor)', Rows.ContainsKey(Want[9][0]));
    FRec.Add('row: drag-lint > Refactor > Extract Constant (literal at cursor)...', Rows.ContainsKey(Want[10][0]));

    // the unbound loop row is gone
    var Dyn: TArray<string>:= nil;
    for var K: string in Rows.Keys do
      if C4Rx(K, '<dynamic: (Cmd\.|LevelName)') then
        Dyn:= Dyn + [K];
    FRec.Add('no <dynamic: Cmd.* / LevelName> row is left', Length(Dyn) = 0, '(' + string.Join(' | ', Dyn) + ')');

    // hidden rows (Visible = False) are not on the live menu
    var Hit: TArray<string>:= RowsEndingIn(Rows, 'Verify All Callers Pass an In-Range Index...');
    FRec.Add('hidden row absent: Verify All Callers Pass an In-Range Index...', Length(Hit) = 0, '(' + string.Join(' | ', Hit) + ')');
    // positive control for the absence above: rows registered VISIBLE ARE on the live menu
    Hit:= RowsEndingIn(Rows, 'Param Array Assistant...');
    FRec.Add('visible row present: Param Array Assistant...', Length(Hit) = 1, '(' + string.Join(' | ', Hit) + ')');
    Hit:= RowsEndingIn(Rows, 'Generate / Update ORM Source...');
    FRec.Add('visible row present: Generate / Update ORM Source...', Length(Hit) = 1, '(' + string.Join(' | ', Hit) + ')');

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
      FRec.Add('json: drag-lint root parsed', Root <> nil);
      FRec.Add('json: exactly one ''Code Quality'' submenu under drag-lint', CountKid(Root, 'Code Quality', 'submenu') = 1, '(got ' + IntToStr(CountKid(Root, 'Code Quality', 'submenu')) + ')');
      FRec.Add('json: exactly one ''Find Usages'' submenu under drag-lint', CountKid(Root, 'Find Usages', 'submenu') = 1, '(got ' + IntToStr(CountKid(Root, 'Find Usages', 'submenu')) + ')');
      FRec.Add('json: exactly one ''Field Repository'' submenu under drag-lint', CountKid(Root, 'Field Repository', 'submenu') = 1, '(got ' + IntToStr(CountKid(Root, 'Field Repository', 'submenu')) + ')');
      FRec.Add('json: exactly one ''Analyze'' submenu under drag-lint', CountKid(Root, 'Analyze', 'submenu') = 1, '(got ' + IntToStr(CountKid(Root, 'Analyze', 'submenu')) + ')');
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
      FRec.Add('json: ''Code Quality'' keeps its static items AND gains the table rows', HasRun and HasDis, '(' + IntToStr(Length(Caps)) + ' children)');
    finally
      J.Free;
    end;
  finally
    Rows.Free;
    Fx.Free;
  end;
end;

procedure TDLT3s6V152IntMenutreeCmd152Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s6V152IntMenutreeCmd152Test.T1MenutreeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1MenutreeCheck', [
    'index the plugin project', 'menu-tree --format paths ran', 'control: static path present: drag-lint > Code Quality > Run Lint All (Full Report)...',
    'control: static path present: drag-lint > Find Usages...', 'row: drag-lint > Analyze > Check Initialization of Identifier at Cursor...',
    '  handler of it ends in .InvokeCheckInit', 'row: drag-lint > Field Repository > Open Field Repository Editor...',
    '  handler of it ends in .InvokeOpenEditor', 'row: drag-lint > Field Repository > Refresh Schema from Database...',
    '  handler of it ends in .InvokeRefreshSchema', 'row: drag-lint > Field Repository > FDMemTable from CSV...',
    '  handler of it ends in .InvokeMemTableFromCsv', 'row: drag-lint > Find Usages > This symbol', '  handler of it ends in .InvokeScopeSymbol',
    'row: drag-lint > Find Usages > Project', '  handler of it ends in .InvokeScopeProject', 'row: drag-lint > Find Usages > Group',
    '  handler of it ends in .InvokeScopeGroup', 'row: drag-lint > Find Usages > Everywhere', '  handler of it ends in .InvokeScopeEverywhere',
    'row: drag-lint > Code Quality > Disable Rule...', 'row: drag-lint > Code Quality > Fix with drag-lint (finding at cursor)',
    'row: drag-lint > Refactor > Extract Constant (literal at cursor)...', 'no <dynamic: Cmd.* / LevelName> row is left',
    'hidden row absent: Verify All Callers Pass an In-Range Index...', 'visible row present: Param Array Assistant...',
    'visible row present: Generate / Update ORM Source...', 'json: drag-lint root parsed', 'json: exactly one ''Code Quality'' submenu under drag-lint',
    'json: exactly one ''Find Usages'' submenu under drag-lint', 'json: exactly one ''Field Repository'' submenu under drag-lint',
    'json: exactly one ''Analyze'' submenu under drag-lint', 'json: ''Code Quality'' keeps its static items AND gains the table rows']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT3s6V152IntMenutreeCmd152Test);

end.
