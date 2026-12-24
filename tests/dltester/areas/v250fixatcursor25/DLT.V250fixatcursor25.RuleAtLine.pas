unit DLT.V250fixatcursor25.RuleAtLine;

/// <summary>FIXATCURSOR25: the rule "Fix with drag-lint (finding at cursor)" and "Disable rule" read from the
/// diagnostics cache. Once the live runner has published for a file its set owns the cache and its Source is
/// 'lint'; the old 'drag-lint' prefix test answered "no drag-lint finding on line 54" on DemoShop Shop.Orders.pas
/// while the CLI reported unused-local at 54:3.</summary>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.DiagnosticCache;

type
  /// <summary>DragLintRuleOf over a TDragLintDiagnosticCache fed the way each producer feeds it.</summary>
  [TestFixture]
  [Category('v250fixatcursor25')]
  TDLV250Fixatcursor25Test = class
  strict private
    FCache: TDragLintDiagnosticCache;
    procedure Publish(pProducer: TDragLintDiagProducer; const pSource, pCode: string; pLine0: Integer);
  public
    /// <summary>A private cache (never the plugin's global one).</summary>
    [Setup] procedure Setup;
    /// <summary>The cache is freed.</summary>
    [TearDown] procedure TearDown;
    /// <summary>The live runner's unused-local on 0-based line 53 (editor line 54) is the rule at that line.</summary>
    [Test] procedure LiveRunnerFindingIsTheRuleAtItsLine;
    /// <summary>Control: a line without a finding still gives '' (the command says "no finding").</summary>
    [Test] procedure LineWithoutFindingGivesNoRule;
    /// <summary>Control: the LSP's 'drag-lint' source still counts.</summary>
    [Test] procedure LspFindingStillCounts;
    /// <summary>Control: compiler codes (semantic / compiler / dcc) and code-less rows are never a rule.</summary>
    [Test] procedure CompilerAndCodelessRowsAreNotRules;
    /// <summary>The fix result dialog (800 characters) shows the fixer's "delete lines 54..54", not the notes.</summary>
    [Test] procedure FixDialogShowsThePreviewNotTheNotes;
    /// <summary>Control: an output of notes only, and a refusal line, are still shown.</summary>
    [Test] procedure FixDialogKeepsRefusalsAndNoteOnlyOutput;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DragLint.Plugin.FixCommand;

const
  UNIT_PATH = 'C:\fx\DemoShop\Shop.Orders.pas'; // dl:ok hardcoded-absolute-path@c55f -- REVIEWED 2026-12-23 FIXATCURSOR25: inert cache key, never opened
  LINE54_0 = 53;
  { LSP severity 4 = hint, as the live runner publishes unused-local. }
  SEV_HINT = 4;
  { Length of the long rule list in the second engine note. }
  NOTE_FILL = 1200;
  { The fix dialog's size (Cmd.FixMarker OUTPUT_SHOW_MAX). }
  SHOW_MAX = 800;
  { A cut shorter than the text. }
  CUT_LEN = 3;

procedure TDLV250Fixatcursor25Test.Setup;
begin
  FCache:= TDragLintDiagnosticCache.Create;
end;

procedure TDLV250Fixatcursor25Test.TearDown;
begin
  FreeAndNil(FCache);
end;

{ One publishDiagnostics-shaped set with one row, as PublishToCache / the LSP handler build it. }
procedure TDLV250Fixatcursor25Test.Publish(pProducer: TDragLintDiagProducer; const pSource, pCode: string;
  pLine0: Integer);
begin
  var Params: TJSONObject:= TJSONObject.Create;
  try
    var Start: TJSONObject:= TJSONObject.Create;
    Start.AddPair('line', TJSONNumber.Create(pLine0));
    Start.AddPair('character', TJSONNumber.Create(2));
    var Range: TJSONObject:= TJSONObject.Create;
    Range.AddPair('start', Start);
    var Row: TJSONObject:= TJSONObject.Create;
    Row.AddPair('range', Range);
    Row.AddPair('severity', TJSONNumber.Create(SEV_HINT));
    Row.AddPair('source', pSource);
    Row.AddPair('code', pCode);
    Row.AddPair('message', 'H2164 Variable ''Unused'' is declared but never used');
    var Arr: TJSONArray:= TJSONArray.Create;
    Arr.AddElement(Row);
    Params.AddPair('diagnostics', Arr);
    FCache.Update(UNIT_PATH, Params, pProducer);
  finally
    Params.Free;
  end;
end;

procedure TDLV250Fixatcursor25Test.LiveRunnerFindingIsTheRuleAtItsLine;
begin
  Publish(dlpLive, DIAG_SOURCE_LIVE_LINT, 'unused-local', LINE54_0);
  Assert.AreEqual('unused-local', DragLintRuleOf(FCache.GetForLine(UNIT_PATH, LINE54_0)));
end;

procedure TDLV250Fixatcursor25Test.LineWithoutFindingGivesNoRule;
begin
  Publish(dlpLive, DIAG_SOURCE_LIVE_LINT, 'unused-local', LINE54_0);
  Assert.AreEqual('', DragLintRuleOf(FCache.GetForLine(UNIT_PATH, LINE54_0 - 1)));
  Assert.AreEqual('', DragLintRuleOf(FCache.GetForLine(UNIT_PATH, LINE54_0 + 1)));
end;

procedure TDLV250Fixatcursor25Test.LspFindingStillCounts;
begin
  Publish(dlpLsp, 'drag-lint', 'empty-except', LINE54_0);
  Assert.AreEqual('empty-except', DragLintRuleOf(FCache.GetForLine(UNIT_PATH, LINE54_0)));
end;

procedure TDLV250Fixatcursor25Test.CompilerAndCodelessRowsAreNotRules;
begin
  Assert.IsFalse(IsDragLintLintSource('semantic'));
  Assert.IsFalse(IsDragLintLintSource('compiler'));
  Assert.IsFalse(IsDragLintLintSource('dcc'));
  Assert.IsFalse(IsDragLintLintSource(''));
  Assert.IsFalse(IsDragLintLintSource('lint-x'));
  Publish(dlpLive, 'semantic', 'E2003', LINE54_0);
  Assert.AreEqual('', DragLintRuleOf(FCache.GetForLine(UNIT_PATH, LINE54_0)));
  Publish(dlpLive, DIAG_SOURCE_LIVE_LINT, '', LINE54_0);
  Assert.AreEqual('', DragLintRuleOf(FCache.GetForLine(UNIT_PATH, LINE54_0)));
end;

{ The engine's output of `lint --in Shop.Orders.pas --db .. --fix --fix-line 54 --fix-rule unused-local` (2.3.0, DemoShop),
  with the long rule list of the second note kept at its real length. }
function DemoShopFixOutput: string;
begin
  Result:=
    '(loaded defaults from C:\Projects\.drag-lint.json)' + sLineBreak +
    'drag-lint: note: project rules ran for this file. STILL NOT reported here: doc-drift/missing-doc (pass ' +
    '--project-rules), cross-file duplicate-code, interface-reference-cycle, exception-class enrichment, and ' +
    'unit-not-in-dpr without --project.' + sLineBreak +
    'drag-lint: note: --fix on one file does not fix the 55 rule(s) only lint-all judges (' +
    StringOfChar('x', NOTE_FILL) + '), nor review-marker-unused on a dl:ok naming one of them -- run lint-all --fix for those.' +
    sLineBreak +
    'edges: dl 5, lsp 0, facts coverage 0 %' + sLineBreak +
    'drag-lint: NOTE: no --library-db given and the manifest names no platform library: casts and ancestors that need ' +
    'a library stay refused (pass --library-db <file>).' + sLineBreak +
    'File: C:\fx\DemoShop\Shop.Orders.pas' + sLineBreak +
    '  delete lines 54..54' + sLineBreak +
    'autofix: 1 fixable finding(s) -- pass --apply to write' + sLineBreak;
end;

procedure TDLV250Fixatcursor25Test.FixDialogShowsThePreviewNotTheNotes;
begin
  var Shown: string:= FixOutputForDialog(DemoShopFixOutput, SHOW_MAX);
  Assert.IsTrue(Shown.Contains('delete lines 54..54'), 'preview line shown: ' + Shown);
  Assert.IsTrue(Shown.Contains('autofix: 1 fixable finding(s)'), 'summary shown');
  Assert.IsFalse(Shown.Contains('drag-lint: note:'), 'notes left out');
  Assert.IsTrue(Length(Shown) <= SHOW_MAX, 'cut to the dialog size');
end;

procedure TDLV250Fixatcursor25Test.FixDialogKeepsRefusalsAndNoteOnlyOutput;
const
  NOTE_ONLY = 'drag-lint: note: something advisory';
  REFUSED = 'drag-lint: note: a note' + sLineBreak + 'autofix: no fixable finding for unused-local on line 53';
begin
  Assert.AreEqual(NOTE_ONLY, FixOutputForDialog(NOTE_ONLY, SHOW_MAX));
  Assert.AreEqual('autofix: no fixable finding for unused-local on line 53', FixOutputForDialog(REFUSED, SHOW_MAX));
  Assert.AreEqual('abc', FixOutputForDialog('abcdef', CUT_LEN));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250Fixatcursor25Test);

end.
