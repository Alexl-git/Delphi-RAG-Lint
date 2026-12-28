unit DLT.V210f12.Model;

/// <summary>The Change Signature dialog (2.1 row F12): DragLint.Plugin.ChangeSignatureModel (white-box) and the shared
/// dialog (DragLint.Plugin.RefactorDialog) with its parameter grid, created headless with a stub runner.</summary>
/// <remarks>The stub runner records every command line and answers at once with a canned refactor-preview/1 document.
/// The form is never shown (no ShowModal), so no window can stay on a desktop. Category v210f12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.ChangeSignatureModel;

type
  /// <summary>Model and headless dialog of Change Signature.</summary>
  [TestFixture]
  [Category('v210f12')]
  TDLV210f12ModelTest = class
  strict private
    FCalls: TArray<string>;
    FAnswer: string;
    FExit: Integer;
    function Routine: TCsRoutine;
    function Spec: TRefactorDialogSpec;
    function Runner: TRefactorRunner;
    function Args(const pRows: string; const pKeep: string = 'No'): TArray<string>;
    function Why(const pRows: string; const pKeep: string = 'No'): string;
  public
    /// <summary>Clears the recorded calls.</summary>
    [Setup] procedure Setup;
    /// <summary>Groups, modifiers, defaults, nested parentheses and strings with separators; return types and empty signatures give none.</summary>
    [Test] procedure ParsesSignatures;
    /// <summary>The routine at the caret: one match, overloads by caret (target gets /N), a non-routine and no JSON are named.</summary>
    [Test] procedure PicksTheRoutine;
    /// <summary>Moving parameters becomes --order with every name in the new order.</summary>
    [Test] procedure ReorderBecomesOrder;
    /// <summary>A new row becomes --add "decl=value"; a middle row adds --position, Keep adds --keep-default.</summary>
    [Test] procedure AddBecomesAdd;
    /// <summary>A missing row becomes --remove name.</summary>
    [Test] procedure RemoveBecomesRemove;
    /// <summary>More than one operation, no change, an add without value or with a declaration default: a sentence, no arguments.</summary>
    [Test] procedure OnlyOneOperationAndValidAdd;
    /// <summary>The row buttons follow the operation: only Reset after a remove, Up/Down only after a move, Remove only on the new row after an add.</summary>
    [Test] procedure RowButtonsFollowTheOperation;
    /// <summary>Headless dialog: Down then Preview runs `change-signature --db .. --name .. --order ..`; the other row buttons are off.</summary>
    [Test] procedure FormReorderRunsOrder;
    /// <summary>Headless dialog: Add, type a declaration and value, Preview quotes `--add "pTag: string='x'"`.</summary>
    [Test] procedure FormAddQuotesTheArgument;
    /// <summary>Headless dialog: Remove then a typed new row blocks Preview with the one-change sentence and runs nothing.</summary>
    [Test] procedure FormTwoChangesRunNothing;
    /// <summary>Headless dialog: a family-outside-index refusal shows in the banner and Apply stays off; a clean preview enables Apply (control).</summary>
    [Test] procedure FormRefusalInBanner;
    /// <summary>Headless dialog: the starting rows cannot be typed into, a new row can; Reset restores the start.</summary>
    [Test] procedure FormLocksStartingRowsAndResets;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Grids,
  DragLint.Plugin.RefactorDialog;

const
  EXE = 'C:\e x\drag-lint.exe';
  SIG = '(const pText: string; pCount: Integer; pFlag: Boolean)';
  ROWS3 = 'const pText: string'#9#10'pCount: Integer'#9#10'pFlag: Boolean'#9;
  CLEAN =
    '{"schema": "refactor-preview/1", "verb": "change-signature", "target": "U.R",' +
    ' "files": [{"path": "C:\\w\\A.pas", "encoding": "ansi", "line_break": "crlf", "hunks": [' +
    '{"old_start": 1, "old_lines": 1, "new_start": 1, "new_lines": 1, "text": "-a\n+b"}]}],' +
    ' "apply_cmd": "x change-signature --apply"}';
  FAMILY =
    'drag-lint: note: loaded defaults'#10 +
    '{"schema": "refactor-preview/1", "verb": "change-signature", "target": "U.R",' +
    ' "refused": {"code": "family-outside-index", "reason": "U.R: TBase.R is declared outside the index."},' +
    ' "files": [], "apply_cmd": "x change-signature --apply"}'#10;

procedure TDLV210f12ModelTest.Setup;
begin
  FCalls:= nil;
  FAnswer:= CLEAN;
  FExit:= 0;
end;

function TDLV210f12ModelTest.Routine: TCsRoutine;
begin
  Result.Target:= 'U.TFoo.Run';
  Result.Params:= ParseSignatureParams(SIG);
end;

function TDLV210f12ModelTest.Spec: TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.Title:= 'drag-lint: Change Signature';
  Result.What:= 'Change Signature';
  Result.ExePath:= EXE;
  Result.Verb:= CS_VERB;
  Result.FixedArgs:= ['--db', 'C:\d b\p.sqlite'];
  FillChangeSignatureSpec(Result, Routine);
end;

function TDLV210f12ModelTest.Runner: TRefactorRunner;
begin
  Result:=
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      FCalls:= FCalls + [pCmdLine];
      pDone(FExit, FAnswer);
    end;
end;

function TDLV210f12ModelTest.Args(const pRows, pKeep: string): TArray<string>;
begin
  var S:= Spec;
  var Out_: TArray<string>;
  var Error:= S.Compose(['U.TFoo.Run', pRows, pKeep], Out_);
  Assert.AreEqual('', Error, 'compose error');
  Result:= Out_;
end;

function TDLV210f12ModelTest.Why(const pRows, pKeep: string): string;
begin
  var S:= Spec;
  var Out_: TArray<string>;
  Result:= S.Compose(['U.TFoo.Run', pRows, pKeep], Out_);
  Assert.AreEqual(0, Integer(Length(Out_)), 'an error carries no arguments');
end;

procedure TDLV210f12ModelTest.ParsesSignatures;
begin
  var P:= ParseSignatureParams('(const a, b: Integer; var c: string = ''x;y,z''; cb: procedure(x: Integer; y: Integer)): Boolean');
  Assert.AreEqual(4, Integer(Length(P)));
  Assert.AreEqual('const a: Integer', P[0].Decl);
  Assert.AreEqual('b', P[1].Name);
  Assert.AreEqual('var c: string = ''x;y,z''', P[2].Decl);
  Assert.AreEqual('cb: procedure(x: Integer; y: Integer)', P[3].Decl);
  Assert.AreEqual('cb', P[3].Name);
  Assert.AreEqual(0, Integer(Length(ParseSignatureParams(': Boolean'))));
  Assert.AreEqual(0, Integer(Length(ParseSignatureParams(''))));
  Assert.AreEqual(0, Integer(Length(ParseSignatureParams('()'))));
  P:= ParseSignatureParams('(const a)');
  Assert.AreEqual('const a', P[0].Decl, 'untyped const parameter');
  Assert.AreEqual('a', P[0].Name);
end;

procedure TDLV210f12ModelTest.PicksTheRoutine;
const
  ONE = 'note'#10'[{"kind":"method","qualified_name":"U.TFoo.Run","signature":"(A: Integer)","file":"C:\\u.pas","start_line":5,"end_line":5}]';
  TWO = '[{"kind":"method","qualified_name":"U.TFoo.Run","signature":"(A: Integer)","file":"C:\\u.pas","start_line":5,"end_line":5},' +
        '{"kind":"method","qualified_name":"U.TFoo.Run","signature":"(A, B: Integer)","file":"C:\\u.pas","start_line":9,"end_line":9}]';
  SAME = '[{"kind":"method","qualified_name":"U.TFoo.Run","signature":"(A: Integer; B: TArray<string>)","file":"C:\\u.pas","start_line":5,"end_line":5,"impl_start_line":20,"impl_end_line":25},' +
         '{"kind":"method","qualified_name":"U.TFoo.Run","signature":"(const A: string; B: Integer = 1)","file":"C:\\u.pas","start_line":6,"end_line":6,"impl_start_line":30,"impl_end_line":35}]';
  UNIT_ONLY = '[{"kind":"unit","qualified_name":"U","signature":"","file":"C:\\u.pas","start_line":1,"end_line":40}]';
begin
  var R: TCsRoutine;
  Assert.AreEqual('', PickRoutine(ONE, '', 0, R));
  Assert.AreEqual('U.TFoo.Run', R.Target, 'one routine: no /N');
  Assert.AreEqual(1, Integer(Length(R.Params)));
  Assert.AreEqual('', PickRoutine(TWO, 'C:\u.pas', 9, R));
  Assert.AreEqual('U.TFoo.Run/2', R.Target, 'the overload under the caret, with its parameter count');
  Assert.AreEqual('', PickRoutine(TWO, '', 0, R));
  Assert.AreEqual('U.TFoo.Run/1', R.Target, 'no caret: the first');
  Assert.IsTrue(R.Notice.Contains('the first one is shown'), 'no caret: said');
  Assert.AreEqual('', PickRoutine(SAME, 'C:\u.pas', 32, R));
  Assert.AreEqual('U.TFoo.Run(string, Integer)', R.Target, 'same count: the types; the caret is in the body');
  Assert.AreEqual('', R.Notice, 'the caret decided');
  Assert.AreEqual('', PickRoutine(SAME, 'C:\u.pas', 5, R));
  Assert.AreEqual('U.TFoo.Run(Integer, TArray<string>)', R.Target);
  Assert.AreNotEqual('', PickRoutine(UNIT_ONLY, '', 0, R), 'a unit is not a routine');
  Assert.AreNotEqual('', PickRoutine('nothing', '', 0, R), 'no JSON');
end;

procedure TDLV210f12ModelTest.ReorderBecomesOrder;
begin
  var A:= Args('const pText: string'#9#10'pFlag: Boolean'#9#10'pCount: Integer'#9);
  Assert.AreEqual('--name|U.TFoo.Run|--order|pText,pFlag,pCount', string.Join('|', A));
  Assert.AreEqual(Ord(csReorder), Ord(ClassifyRows(Routine.Params, 'const pText: string'#9#10'pFlag: Boolean'#9#10'pCount: Integer'#9)));
end;

procedure TDLV210f12ModelTest.AddBecomesAdd;
begin
  var Last:= ROWS3 + #10'pTag: string'#9'''x''';
  Assert.AreEqual('--name|U.TFoo.Run|--add|pTag: string=''x''', string.Join('|', Args(Last)));
  Assert.AreEqual('--name|U.TFoo.Run|--add|pTag: string=''x''|--keep-default', string.Join('|', Args(Last, CS_KEEP_YES)));
  var Mid:= 'const pText: string'#9#10'pTag: string'#9'''x'''#10'pCount: Integer'#9#10'pFlag: Boolean'#9;
  Assert.AreEqual('--name|U.TFoo.Run|--add|pTag: string=''x''|--position|2', string.Join('|', Args(Mid)));
end;

procedure TDLV210f12ModelTest.RemoveBecomesRemove;
begin
  Assert.AreEqual('--name|U.TFoo.Run|--remove|pCount', string.Join('|', Args('const pText: string'#9#10'pFlag: Boolean'#9)));
end;

procedure TDLV210f12ModelTest.OnlyOneOperationAndValidAdd;
begin
  Assert.Contains(Why(ROWS3), 'Change one parameter first', 'no change');
  Assert.Contains(Why('pFlag: Boolean'#9#10'const pText: string'#9#10'pNew: string'#9'1'), 'One change per Apply', 'move + add');
  Assert.Contains(Why('const pText: string'#9#10'pNew: string'#9'1'), 'One change per Apply', 'remove x2 + add');
  Assert.Contains(Why(ROWS3 + #10'pA: string'#9'1'#10'pB: string'#9'2'), 'One change per Apply', 'two adds');
  Assert.Contains(Why(ROWS3 + #10'pTag: string'#9), 'call-site column', 'add without value');
  Assert.Contains(Why(ROWS3 + #10'pTag: string = ''x'''#9'1'), 'without "= default"', 'declaration default');
  Assert.Contains(Why(ROWS3 + #10#9'1'), 'declaration', 'value without declaration');
  { positive control: the same add with a value composes }
  Assert.AreEqual(4, Integer(Length(Args(ROWS3 + #10'pTag: string'#9'1'))));
end;

procedure TDLV210f12ModelTest.RowButtonsFollowTheOperation;
begin
  var S:= Spec;
  var Plain:= S.RowActions(['', ROWS3, 'No'], 1);
  Assert.IsTrue(raAdd in Plain, 'unchanged: Add');
  Assert.IsTrue([raRemove, raUp, raDown] <= Plain, 'unchanged: row buttons');
  Assert.IsFalse(raReset in Plain, 'unchanged: nothing to reset');
  Assert.IsFalse(raRemove in S.RowActions(['', ROWS3, 'No'], -1), 'no selected row: no Remove');
  var Moved:= S.RowActions(['', 'pCount: Integer'#9#10'const pText: string'#9#10'pFlag: Boolean'#9, 'No'], 0);
  Assert.IsTrue(Moved = [raUp, raDown, raReset], 'after a move: Up, Down, Reset');
  var Removed:= S.RowActions(['', 'const pText: string'#9#10'pFlag: Boolean'#9, 'No'], 0);
  Assert.IsTrue(Removed = [raReset], 'after a remove: Reset only');
  var Added:= ROWS3 + #10'pTag: string'#9'1';
  Assert.IsTrue(S.RowActions(['', Added, 'No'], 3) = [raRemove, raUp, raDown, raReset], 'after an add, on the new row');
  Assert.IsTrue(S.RowActions(['', Added, 'No'], 1) = [raReset], 'after an add, on an old row');
  Assert.IsTrue(S.RowActions(['', Added + #10'pOther: string'#9'2', 'No'], 3) = [raReset], 'two adds: Reset only');
end;

procedure TDLV210f12ModelTest.FormReorderRunsOrder;
begin
  var F:= TRefactorDialog.CreateDialog(nil, Spec, Runner(), nil);
  try
    Assert.IsNotNull(F.RowGrid, 'the parameter grid');
    F.RowGrid.Row:= 3;
    F.RowButtons[raUp].Click;
    Assert.AreEqual('pFlag: Boolean', F.RowGrid.Cells[0, 2], 'Up moved the selected row');
    Assert.AreEqual(2, F.RowGrid.Row, 'the selection follows the row');
    Assert.IsFalse(F.RowButtons[raAdd].Enabled, 'Add is off after the first change');
    Assert.IsFalse(F.RowButtons[raRemove].Enabled, 'Remove is off after the first change');
    Assert.IsTrue(F.RowButtons[raUp].Enabled and F.RowButtons[raReset].Enabled, 'Up and Reset stay');
    F.BtnPreview.Click;
    Assert.AreEqual(1, Integer(Length(FCalls)));
    Assert.AreEqual('"' + EXE + '" change-signature --db "C:\d b\p.sqlite" --name U.TFoo.Run --order pText,pFlag,pCount --preview-json',
      FCalls[0]);
    Assert.IsTrue(F.BtnApply.Enabled, 'a clean preview enables Apply');
  finally
    F.Free;
  end;
end;

procedure TDLV210f12ModelTest.FormAddQuotesTheArgument;
begin
  var F:= TRefactorDialog.CreateDialog(nil, Spec, Runner(), nil);
  try
    F.RowButtons[raAdd].Click;
    var Last:= F.RowGrid.RowCount - 1;
    Assert.AreEqual(Last, F.RowGrid.Row, 'Add selects the new row');
    F.RowGrid.Cells[0, Last]:= 'pTag: string';
    F.RowGrid.Cells[1, Last]:= '''x''';
    F.BtnPreview.Click;
    Assert.AreEqual(1, Integer(Length(FCalls)), 'the preview ran');
    Assert.Contains(FCalls[0], '--add "pTag: string=''x''"', FCalls[0]);
    Assert.IsFalse(FCalls[0].Contains('--position'), 'the new row is last');
  finally
    F.Free;
  end;
end;

procedure TDLV210f12ModelTest.FormTwoChangesRunNothing;
begin
  var F:= TRefactorDialog.CreateDialog(nil, Spec, Runner(), nil);
  try
    F.RowGrid.Row:= 1;
    F.RowButtons[raRemove].Click;
    Assert.IsFalse(F.RowButtons[raAdd].Enabled, 'Add is off after a remove');
    { the user types into a spare row anyway: the dialog still refuses two operations }
    F.RowGrid.RowCount:= F.RowGrid.RowCount + 1;
    F.RowGrid.Cells[0, F.RowGrid.RowCount - 1]:= 'pTag: string';
    F.RowGrid.Cells[1, F.RowGrid.RowCount - 1]:= '1';
    F.BtnPreview.Click;
    Assert.AreEqual(0, Integer(Length(FCalls)), 'nothing runs');
    Assert.Contains(F.BannerText, 'One change per Apply', F.BannerText);
    Assert.IsFalse(F.BtnApply.Enabled);
    F.RowButtons[raReset].Click;
    Assert.AreEqual('const pText: string', F.RowGrid.Cells[0, 1], 'Reset restores the start');
    Assert.AreEqual(1 + 3, F.RowGrid.RowCount);
  finally
    F.Free;
  end;
end;

procedure TDLV210f12ModelTest.FormRefusalInBanner;
begin
  var F:= TRefactorDialog.CreateDialog(nil, Spec, Runner(), nil);
  try
    F.RowGrid.Row:= 1;
    F.RowButtons[raDown].Click;
    FAnswer:= FAMILY;
    FExit:= 2;
    F.BtnPreview.Click;
    Assert.Contains(F.BannerText, 'family-outside-index', F.BannerText);
    Assert.IsFalse(F.BtnApply.Enabled, 'a refused preview never enables Apply');
    FAnswer:= CLEAN;
    FExit:= 0;
    F.BtnPreview.Click;
    Assert.IsTrue(F.BtnApply.Enabled, 'control: the same dialog with a clean preview');
  finally
    F.Free;
  end;
end;

procedure TDLV210f12ModelTest.FormLocksStartingRowsAndResets;
begin
  var F:= TRefactorDialog.CreateDialog(nil, Spec, Runner(), nil);
  try
    F.RowGrid.Row:= 2;
    F.RowGrid.Row:= 1;
    Assert.IsFalse(goEditing in F.RowGrid.Options, 'a starting row is read-only');
    F.RowButtons[raAdd].Click;
    Assert.IsTrue(goEditing in F.RowGrid.Options, 'the new row can be typed into');
    F.RowGrid.Row:= 2;
    Assert.IsFalse(goEditing in F.RowGrid.Options, 'back on a starting row: read-only again');
  finally
    F.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210f12ModelTest);

end.
