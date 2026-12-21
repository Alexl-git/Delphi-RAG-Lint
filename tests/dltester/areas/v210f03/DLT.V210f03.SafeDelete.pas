unit DLT.V210f03.SafeDelete;

/// <summary>Safe Delete over the shared refactor dialog model (2.1 row F03): the field list, the preview command line,
/// the refusal banner that names the reference count, and Apply enablement for an unreferenced symbol.</summary>
/// <remarks>Category v210f03. The previews are canned refactor-preview/1 documents.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Safe Delete fields, banners and Apply enablement.</summary>
  [TestFixture]
  [Category('v210f03')]
  TDLV210F03SafeDeleteTest = class
  public
    /// <summary>One required Symbol edit -> --name; the preview line is the verb, --db, --name, --preview-json.</summary>
    [Test] procedure FieldBecomesNameFlag;
    /// <summary>An empty symbol is named as missing, so no run starts.</summary>
    [Test] procedure EmptySymbolIsMissing;
    /// <summary>A refusal names the reference count in the banner and keeps Apply disabled.</summary>
    [Test] procedure RefusalNamesReferenceCount;
    /// <summary>An unreferenced symbol: one hunk, Apply enabled for the current value only (positive control).</summary>
    [Test] procedure UnreferencedSymbolOneHunk;
  end;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.SafeDeleteSpec;

const
  REFUSED =
    '{"schema": "refactor-preview/1", "verb": "safe-delete", "target": "U.Foo",' +
    ' "refused": {"code": "references-remain", "reason": "3 references remain (first 20 listed): U.pas(12), V.pas(7), V.pas(9)."},' +
    ' "files": [], "apply_cmd": "x --apply"}';
  UNREFERENCED =
    '{"schema": "refactor-preview/1", "verb": "safe-delete", "target": "U.Foo", "files": [' +
    '{"path": "C:\\w\\U.pas", "encoding": "ansi", "line_break": "crlf", "hunks": [' +
    '{"old_start": 5, "old_lines": 3, "new_start": 5, "new_lines": 0, "text": "-procedure Foo;\n-begin\n-end;"}]}],' +
    ' "apply_cmd": "\"C:\\e\\drag-lint.exe\" safe-delete --name U.Foo --apply"}';

function SpecFor(const pQName: string): TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.What:= SAFE_DELETE_WHAT;
  Result.Verb:= SAFE_DELETE_VERB;
  Result.ExePath:= 'C:\e\drag-lint.exe';
  Result.FixedArgs:= ['--db', 'C:\d\p.sqlite'];
  Result.Fields:= SafeDeleteFields(pQName);
end;

procedure TDLV210F03SafeDeleteTest.FieldBecomesNameFlag;
begin
  Assert.AreEqual('"C:\e\drag-lint.exe" safe-delete --db C:\d\p.sqlite --name U.Foo --preview-json',
    BuildPreviewCmdLine(SpecFor('U.Foo'), ['U.Foo']));
end;

procedure TDLV210F03SafeDeleteTest.EmptySymbolIsMissing;
begin
  var S: TRefactorDialogSpec:= SpecFor('');
  Assert.AreEqual(1, Integer(Length(S.Fields)));
  Assert.AreEqual('Symbol', MissingRequiredField(S.Fields, ['']));
  Assert.AreEqual('', MissingRequiredField(S.Fields, ['U.Foo']));
end;

procedure TDLV210F03SafeDeleteTest.RefusalNamesReferenceCount;
begin
  var D: TRefactorPreviewDoc:= ParseRefactorPreview(REFUSED);
  Assert.IsTrue(D.Refused);
  Assert.Contains(PreviewBanner(D, 2), '3 references remain');
  Assert.IsFalse(CanApplyPreview(D, ['U.Foo'], ['U.Foo']));
end;

procedure TDLV210F03SafeDeleteTest.UnreferencedSymbolOneHunk;
begin
  var D: TRefactorPreviewDoc:= ParseRefactorPreview(UNREFERENCED);
  Assert.IsTrue(D.Valid, D.ParseError);
  Assert.AreEqual(1, Integer(Length(D.Files)));
  Assert.AreEqual(1, Integer(Length(D.Files[0].Hunks)));
  Assert.IsTrue(CanApplyPreview(D, ['U.Foo'], ['U.Foo']));
  Assert.IsFalse(CanApplyPreview(D, ['U.Foo'], ['U.Bar']), 'another value needs a new preview');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210F03SafeDeleteTest);

end.
