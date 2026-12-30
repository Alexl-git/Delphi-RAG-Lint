unit DLT.V169renamefix.RefactorMenu;

/// <summary>1.69 CLIIDE-3 (owner 2026-12-15): the eight commands of the drag-lint &gt; Refactor submenu (Extract Constant since 2026-12-16), read from the
/// plugin's own menu-building code by `menu-tree`.</summary>
/// <remarks>Indexes the plugin project of this checkout into a scratch DB. What only a live IDE can show: that the
/// submenu opens and is drawn. Category v169renamefix.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework;

type
  /// <summary>Where the moved commands are, and where they no longer are.</summary>
  [TestFixture]
  [Category('v169renamefix')]
  TDLV169RefactorMenuTest = class
  strict private
    FRows: TDictionary<string, string>;   // menu path -> handler
  public
    /// <summary>Indexes the plugin and reads its menu paths, once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the rows.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The seven moved first under Refactor, each with the handler it had before the move, plus Extract Constant, and nothing else there.</summary>
    [Test] procedure M1_SevenCommandsWithTheirHandlers;
    /// <summary>None is left at its old place; a neighbour of each old place is still there.</summary>
    [Test] procedure M2_NoneLeftAtTheOldPlace;
    /// <summary>Extract Constant is under Refactor, not on the root; it and Disable Rule are placed after a sibling that stands beside them.</summary>
    [Test] procedure M3_TableRowsKeepTheirAnchor;
    /// <summary>Ctrl+Alt+R and Ctrl+Alt+M are still bound in the keyboard unit.</summary>
    [Test] procedure M4_ShortcutsStillBound;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  PLUGIN = 'src\delphi-plugin\';
  ROOT = 'drag-lint > ';
  REFACTOR = ROOT + 'Refactor > ';
  { The handler's unit is part of Handler: 2.1 F03 moved Safe Delete into DragLint.Plugin.Cmd.SafeDelete, the 2.1 Enum Helper command is DragLint.Plugin.Cmd.EnumHelper. }
  { 2.1 F0x: eight more Refactor items (Change Signature, Create Overload, Extract Interface, Extract Superclass, Lazy
    Initialization, Move Member, Narrow Parameter Type, Remove with Statement); their order is pinned by area v210f07. }
  ADDED_21 = 8;
  ADDED_22 = 1; // 2.2 D09: Split Data Module...
  ADDED_213 = 1; // Rename Unit...
  HANDLER_UNIT = 'DragLint.Plugin.';
  MOVED: array[0..6] of record Caption, Handler, OldPath: string end = (
    (Caption: 'Rename Symbol...'; Handler: 'Editor.InvokeRename'; OldPath: ROOT),
    (Caption: 'Convert Public Field to Property at Cursor'; Handler: 'Editor.InvokeConvertFieldToProperty'; OldPath: ROOT),
    (Caption: 'Extract Method (selection)... (Ctrl+Alt+M)'; Handler: 'Editor.InvokeExtractMethodMenu'; OldPath: ROOT),
    (Caption: 'Safe Delete Symbol...'; Handler: 'Cmd.SafeDelete.InvokeSafeDelete'; OldPath: ROOT),
    (Caption: 'Enum Record Helper (symbol)...'; Handler: 'Cmd.EnumHelper.InvokeEnumHelper'; OldPath: ROOT + 'Generate & Export > '),
    (Caption: 'Helpers of Type...'; Handler: 'Editor.InvokeHelpersOf'; OldPath: ROOT + 'Inspect Symbol > '),
    (Caption: 'Allow a Finding on This Line...'; Handler: 'Editor.InvokeAllowFinding'; OldPath: ROOT + 'Code Quality > '));

{ TDLV169RefactorMenuTest }

procedure TDLV169RefactorMenuTest.SetupFixture;
begin
  FRows:= TDictionary<string, string>.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169refactormenu');
  try
    var Project: string:= TDLPaths.Repo(PLUGIN + 'dclDragLintWizard.dproj');
    Assert.AreEqual(0, TT3.Go(Fx, ['index', '--project', Project, '--db', Fx.Db, '--library-db', 'none']).ExitCode, 'index the plugin');
    var Tree: TDLProcResult:= TT3.Go(Fx, ['menu-tree', '--project', Project, '--db', Fx.Db, '--format', 'paths']);
    Assert.AreEqual(0, Tree.ExitCode, 'menu-tree');
    for var Line: string in Tree.StdOut.Replace(#13, '').Split([#10]) do
    begin
      var Cells: TArray<string>:= Line.Split([#9]);
      if Length(Cells) > 1 then FRows.AddOrSetValue(Cells[0], Cells[1]);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLV169RefactorMenuTest.TearDownFixture;
begin
  FreeAndNil(FRows);
end;

/// <summary>The sibling a command-table row is inserted after, as its unit writes it.</summary>
function AfterCaptionOf(const pUnit: string): string;
begin
  var Text: string:= TFile.ReadAllText(TDLPaths.Repo(PLUGIN + pUnit + '.pas'));
  Result:= TRegEx.Match(Text, 'Command\.AfterCaption:= ''([^'']+)''').Groups[1].Value;
end;

procedure TDLV169RefactorMenuTest.M1_SevenCommandsWithTheirHandlers;
begin
  for var M in MOVED do
  begin
    Assert.IsTrue(FRows.ContainsKey(REFACTOR + M.Caption), REFACTOR + M.Caption);
    Assert.AreEqual(HANDLER_UNIT + M.Handler, FRows[REFACTOR + M.Caption], M.Caption);
  end;
  var Under: Integer:= 0;
  for var Path in FRows.Keys do
    if Path.StartsWith(REFACTOR) then Inc(Under);
  Assert.AreEqual<Integer>(Length(MOVED) + 1 + ADDED_21 + ADDED_22 + ADDED_213, Under, 'items under Refactor (the moved seven, Extract Constant, the eight 2.1 items, Split Data Module (2.2) and Rename Unit (2.13))');
end;

procedure TDLV169RefactorMenuTest.M2_NoneLeftAtTheOldPlace;
begin
  for var M in MOVED do
    Assert.IsFalse(FRows.ContainsKey(M.OldPath + M.Caption), M.OldPath + M.Caption);
  for var Kept in [ROOT + 'Show Structure', ROOT + 'Generate & Export > Unit Test Stub (symbol)...',
    ROOT + 'Inspect Symbol > Type at Cursor', ROOT + 'Code Quality > Run Lint All (Full Report)...'] do
    Assert.IsTrue(FRows.ContainsKey(Kept), 'control: ' + Kept);
end;

procedure TDLV169RefactorMenuTest.M3_TableRowsKeepTheirAnchor;
begin
  const EXTRACT_CONST = 'Extract Constant (literal at cursor)...';
  Assert.IsTrue(FRows.ContainsKey(REFACTOR + EXTRACT_CONST), 'Extract Constant is under Refactor');
  Assert.IsFalse(FRows.ContainsKey(ROOT + EXTRACT_CONST), 'Extract Constant is no longer on the root menu');
  var Anchor: string:= REFACTOR + AfterCaptionOf('DragLint.Plugin.Cmd.ExtractConst');
  Assert.IsTrue(FRows.ContainsKey(Anchor), 'Extract Constant is placed after ' + Anchor);
  Anchor:= ROOT + 'Code Quality > ' + AfterCaptionOf('DragLint.Plugin.Cmd.DisableRule');
  Assert.IsTrue(FRows.ContainsKey(Anchor), 'Disable Rule is placed after ' + Anchor);
end;

procedure TDLV169RefactorMenuTest.M4_ShortcutsStillBound;
begin
  var Keys: string:= TFile.ReadAllText(TDLPaths.Repo(PLUGIN + 'DragLint.Plugin.Keyboard.pas'));
  Assert.IsTrue(TRegEx.IsMatch(Keys, 'ShortCut\(Ord\(''R''\), \[ssCtrl, ssAlt\]\)\], RenameKey\b'), 'Ctrl+Alt+R');
  Assert.IsTrue(TRegEx.IsMatch(Keys, 'ShortCut\(Ord\(''M''\), \[ssCtrl, ssAlt\]\)\], ExtractMethodKey\b'), 'Ctrl+Alt+M');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169RefactorMenuTest);

end.
