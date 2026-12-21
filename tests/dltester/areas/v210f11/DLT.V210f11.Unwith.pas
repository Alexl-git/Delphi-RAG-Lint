unit DLT.V210f11.Unwith;

/// <summary>The pure half of Remove with Statement (2.1 row F11): DragLint.Plugin.UnwithSpec.</summary>
/// <remarks>Category v210f11. The command line is built by the F02 model (BuildPreviewCmdLine) from the F11 fields.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Which line holds a with, the three scopes, the preview command line.</summary>
  [TestFixture]
  [Category('v210f11')]
  TDLV210F11UnwithTest = class
  public
    /// <summary>A with statement line is found; names, strings and comments that only look like one are not.</summary>
    [Test] procedure LineHoldsWithTellsKeywordFromLookalikes;
    /// <summary>Caret on a with: File and Line filled, command line carries --in and --line.</summary>
    [Test] procedure CaretOnWithIsTheOneWithScope;
    /// <summary>Caret elsewhere: File only, no --line (every with in the unit).</summary>
    [Test] procedure CaretElsewhereIsTheUnitScope;
    /// <summary>No editor: nothing but --db, --project (whole project), even if a line was passed.</summary>
    [Test] procedure NoFileIsTheProjectScope;
    /// <summary>The library index is passed when known and left out when empty.</summary>
    [Test] procedure LibraryDbOnlyWhenKnown;
    /// <summary>The preview line ends in --preview-json and keeps --project, so apply_cmd can run the compile gate.</summary>
    [Test] procedure PreviewLineKeepsProjectForApply;
  end;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.UnwithSpec;

function SpecFor(const pFile: string; pLine: Integer; const pText, pLib: string; out pValues: TArray<string>): TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.ExePath:= 'C:\e\drag-lint.exe';
  Result.Verb:= 'unwith';
  Result.FixedArgs:= UnwithFixedArgs('C:\d\p.sqlite', 'C:\w\P.dproj');
  Result.Fields:= UnwithFields(pFile, pLine, pText, pLib);
  pValues:= nil;
  for var F: TRefactorField in Result.Fields do pValues:= pValues + [F.Value];
end;

procedure TDLV210F11UnwithTest.LineHoldsWithTellsKeywordFromLookalikes;
begin
  Assert.IsTrue(LineHoldsWith('  with Self do'), 'plain');
  Assert.IsTrue(LineHoldsWith('with A, B do begin'), 'two targets');
  Assert.IsTrue(LineHoldsWith('    WITH Query do // go'), 'upper case + tail comment');
  Assert.IsFalse(LineHoldsWith('  Width:= 3;'), 'Width');
  Assert.IsFalse(LineHoldsWith('  Without:= True;'), 'Without');
  Assert.IsFalse(LineHoldsWith('  S:= ''with'';'), 'in a string');
  Assert.IsFalse(LineHoldsWith('  // with the caret here'), 'slash comment');
  Assert.IsFalse(LineHoldsWith('  { with } X:= 1;'), 'brace comment');
  Assert.IsFalse(LineHoldsWith('  (* with *) X:= 1;'), 'paren-star comment');
  Assert.IsFalse(LineHoldsWith(''), 'empty');
end;

procedure TDLV210F11UnwithTest.CaretOnWithIsTheOneWithScope;
var
  V: TArray<string>;
begin
  var S: TRefactorDialogSpec:= SpecFor('C:\w\U.pas', 12, '  with Self do', '', V);
  Assert.AreEqual('C:\w\U.pas', V[0]);
  Assert.AreEqual('12', V[1]);
  Assert.AreEqual('"C:\e\drag-lint.exe" unwith --db C:\d\p.sqlite --project C:\w\P.dproj --in C:\w\U.pas --line 12 --preview-json',
    BuildPreviewCmdLine(S, V));
end;

procedure TDLV210F11UnwithTest.CaretElsewhereIsTheUnitScope;
var
  V: TArray<string>;
begin
  var S: TRefactorDialogSpec:= SpecFor('C:\w\U.pas', 12, '  X:= 1;', '', V);
  Assert.AreEqual('', V[1]);
  Assert.AreEqual('"C:\e\drag-lint.exe" unwith --db C:\d\p.sqlite --project C:\w\P.dproj --in C:\w\U.pas --preview-json',
    BuildPreviewCmdLine(S, V));
end;

procedure TDLV210F11UnwithTest.NoFileIsTheProjectScope;
var
  V: TArray<string>;
begin
  var S: TRefactorDialogSpec:= SpecFor('', 12, '  with Self do', '', V);
  Assert.AreEqual('', V[0]);
  Assert.AreEqual('', V[1]);
  Assert.AreEqual('"C:\e\drag-lint.exe" unwith --db C:\d\p.sqlite --project C:\w\P.dproj --preview-json',
    BuildPreviewCmdLine(S, V));
end;

procedure TDLV210F11UnwithTest.LibraryDbOnlyWhenKnown;
var
  V: TArray<string>;
begin
  var S: TRefactorDialogSpec:= SpecFor('C:\w\U.pas', 0, '', 'C:\l\lib.sqlite', V);
  Assert.AreEqual('C:\l\lib.sqlite', V[2]);
  Assert.IsTrue(BuildPreviewCmdLine(S, V).Contains('--library-db C:\l\lib.sqlite'), 'given');
  S:= SpecFor('C:\w\U.pas', 0, '', '', V);
  Assert.IsFalse(BuildPreviewCmdLine(S, V).Contains('--library-db'), 'empty');
end;

procedure TDLV210F11UnwithTest.PreviewLineKeepsProjectForApply;
var
  V: TArray<string>;
begin
  var Line: string:= BuildPreviewCmdLine(SpecFor('C:\w\U.pas', 3, 'with A do', '', V), V);
  Assert.IsTrue(Line.EndsWith(' --preview-json'), 'ends in --preview-json');
  Assert.IsTrue(Line.Contains('--project C:\w\P.dproj'), 'keeps --project');
  Assert.IsFalse(Line.Contains('--apply'), 'a preview never applies');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210F11UnwithTest);

end.
