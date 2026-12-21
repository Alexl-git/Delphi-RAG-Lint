unit DLT.V210refxc.Spec;

/// <summary>Extract Constant on the shared refactor dialog (2.1 row F06): DragLint.Plugin.ExtractConstSpec
/// (white-box) and the headless dialog driven through a stub runner. Category v210refxc.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Plan name, preview line, hunks per occurrence, Apply line.</summary>
  [TestFixture]
  [Category('v210refxc')]
  TDLV210RefXcTest = class
  strict private
    FCalls: TArray<string>;
  public
    /// <summary>Clears the recorded calls.</summary>
    [Setup] procedure Setup;
    /// <summary>The plan line gives the proposed name; a refusal text gives none.</summary>
    [Test] procedure PlanNameFromPlanLine;
    /// <summary>The preview line: lint, the fix arguments of the on-demand rule, the name, --preview-json.</summary>
    [Test] procedure PreviewLineHasFixArgsAndName;
    /// <summary>Preview with 3 occurrences in the fixture shows 3 hunks; Apply runs the engine's apply_cmd verbatim.</summary>
    [Test] procedure ThreeOccurrencesThreeHunksApplyVerbatim;
    /// <summary>An emptied name runs nothing (the one field is required).</summary>
    [Test] procedure EmptyNameRunsNothing;
  end;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorDialog,
  DragLint.Plugin.ExtractConstSpec;

const
  EXE = 'C:\e\drag-lint.exe';
  UNIT_FILE = 'C:\w\U.pas';
  DB = 'C:\d\p.sqlite';
  APPLY_CMD = '"C:\e\drag-lint.exe" lint --in C:\w\U.pas --db C:\d\p.sqlite --enable extract-constant --fix' +
    ' --fix-rule extract-constant --fix-line 7 --col 12 --name MAX_COUNT --apply';
  PLAN = 'extract-constant: name MAX_COUNT = 100 (3 occurrences)'#10;
  THREE_HUNKS =
    '{"schema": "refactor-preview/1", "verb": "lint", "target": "U.pas", "files": [' +
    '{"path": "C:\\w\\U.pas", "encoding": "ansi", "line_break": "crlf", "hunks": [' +
    '{"old_start": 5, "old_lines": 1, "new_start": 5, "new_lines": 4, "text": "-x:= 100;\n+const MAX_COUNT = 100;"},' +
    '{"old_start": 9, "old_lines": 1, "new_start": 12, "new_lines": 1, "text": "-y:= 100;\n+y:= MAX_COUNT;"},' +
    '{"old_start": 20, "old_lines": 1, "new_start": 23, "new_lines": 1, "text": "-z:= 100;\n+z:= MAX_COUNT;"}]}],' +
    ' "apply_cmd": "\"C:\\e\\drag-lint.exe\" lint --in C:\\w\\U.pas --db C:\\d\\p.sqlite --enable extract-constant' +
    ' --fix --fix-rule extract-constant --fix-line 7 --col 12 --name MAX_COUNT --apply"}'#10;

procedure TDLV210RefXcTest.Setup;
begin
  FCalls:= nil;
end;

procedure TDLV210RefXcTest.PlanNameFromPlanLine;
begin
  Assert.AreEqual('MAX_COUNT', ExtractConstPlanName(PLAN));
  Assert.AreEqual('', ExtractConstPlanName('extract-constant: refused -- not a literal'));
  Assert.AreEqual('', ExtractConstPlanName(''));
end;

procedure TDLV210RefXcTest.PreviewLineHasFixArgsAndName;
begin
  var Spec: TRefactorDialogSpec:= ExtractConstDialogSpec(EXE, UNIT_FILE, DB, 7, 12, 'MAX_COUNT');
  Assert.AreEqual('drag-lint: Extract Constant', Spec.Title);
  Assert.AreEqual(
    EXE + ' lint --in C:\w\U.pas --db C:\d\p.sqlite --enable extract-constant --fix --fix-rule extract-constant' +
    ' --fix-line 7 --col 12 --name MAX_COUNT --preview-json',
    StringReplace(BuildPreviewCmdLine(Spec, ['MAX_COUNT']), '"' + EXE + '"', EXE, []));
  Assert.IsTrue(Length(Spec.Fields) = 1, 'one field: the name');
  Assert.AreEqual('MAX_COUNT', Spec.Fields[0].Value, 'pre-filled from the plan');
end;

procedure TDLV210RefXcTest.ThreeOccurrencesThreeHunksApplyVerbatim;
begin
  var Spec: TRefactorDialogSpec:= ExtractConstDialogSpec(EXE, UNIT_FILE, DB, 7, 12, 'MAX_COUNT');
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec,
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      FCalls:= FCalls + [pCmdLine];
      if Length(FCalls) = 1 then pDone(0, THREE_HUNKS) else pDone(0, 'extract-constant: applied');
    end, nil);
  try
    F.BtnPreview.Click;
    Assert.AreEqual(1, Integer(Length(F.Preview.Files)));
    Assert.AreEqual(3, Integer(Length(F.Preview.Files[0].Hunks)), 'N occurrences -> N hunks');
    Assert.IsTrue(F.BtnApply.Enabled, 'positive control: a valid preview enables Apply');
    F.BtnApply.Click;
    Assert.AreEqual(2, Integer(Length(FCalls)));
    Assert.AreEqual(APPLY_CMD, FCalls[1], 'Apply runs the engine apply_cmd verbatim');
  finally
    F.Free;
  end;
end;

procedure TDLV210RefXcTest.EmptyNameRunsNothing;
begin
  var Spec: TRefactorDialogSpec:= ExtractConstDialogSpec(EXE, UNIT_FILE, DB, 7, 12, '');
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec,
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      FCalls:= FCalls + [pCmdLine];
      pDone(0, THREE_HUNKS);
    end, nil);
  try
    F.BtnPreview.Click;
    Assert.AreEqual(0, Integer(Length(FCalls)));
    Assert.IsFalse(F.BtnApply.Enabled);
  finally
    F.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RefXcTest);

end.
