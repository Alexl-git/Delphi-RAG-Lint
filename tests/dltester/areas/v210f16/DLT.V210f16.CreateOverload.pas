unit DLT.V210f16.CreateOverload;

/// <summary>Create Overload over the shared refactor dialog (2.1 row F16): the three fields, the fixed arguments
/// (--db plus the active --project), and the headless dialog with a stub runner.</summary>
/// <remarks>Category v210f16. The preview is a canned refactor-preview/1 document of the shape the verb prints.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.RefactorDialogModel;

type
  /// <summary>Create Overload fields, command line, banners and Apply enablement.</summary>
  [TestFixture]
  [Category('v210f16')]
  TDLV210F16CreateOverloadTest = class
  strict private
    FCalls: TArray<string>;
    FAnswers: TArray<string>;
    FExitCodes: TArray<Integer>;
    function Spec(const pQName: string): TRefactorDialogSpec;
    function Runner: TRefactorRunner;
  public
    /// <summary>Clears the recorded calls.</summary>
    [Setup] procedure Setup;
    /// <summary>Routine, new parameter list and body arguments become --name, --signature, --body-args in that order;
    /// an empty optional field adds nothing.</summary>
    [Test] procedure FieldsBecomeVerbFlags;
    /// <summary>The routine and the parameter list are required; the optional body arguments are not.</summary>
    [Test] procedure RoutineAndSignatureAreRequired;
    /// <summary>--project follows --db when a project is open and is left out when none is.</summary>
    [Test] procedure ProjectIsAFixedArgOnlyWhenOpen;
    /// <summary>Headless dialog: Preview runs the exact line, a plan enables Apply, editing the signature disables
    /// it again and the next Preview enables it (positive control).</summary>
    [Test] procedure FormPreviewThenEditThenPreview;
    /// <summary>Headless dialog: an ambiguous-target refusal shows its reason and keeps Apply disabled.</summary>
    [Test] procedure FormRefusalKeepsApplyDisabled;
    /// <summary>Headless dialog: an empty parameter list runs nothing and names the field.</summary>
    [Test] procedure FormEmptySignatureRunsNothing;
    /// <summary>Headless dialog: Apply runs the preview's apply_cmd verbatim, the compile-gated one with --project.</summary>
    [Test] procedure FormApplyRunsApplyCmd;
  end;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.RefactorDialog,
  DragLint.Plugin.CreateOverloadSpec;

const
  EXE = 'C:\e x\drag-lint.exe';
  DB = 'C:\d b\p.sqlite';
  PROJ = 'C:\w\Calc.dproj';
  APPLY_CMD = '"C:\e x\drag-lint.exe" create-overload --db "C:\d b\p.sqlite" --project C:\w\Calc.dproj ' +
    '--name Calc.TCalc.Grow --signature "A: Integer" --body-args "A,1" --apply';
  PLAN =
    'drag-lint: note: loaded defaults'#10 +
    '{"schema": "refactor-preview/1", "verb": "create-overload", "target": "Calc.TCalc.Grow", "files": [' +
    '{"path": "C:\\w\\Calc.pas", "encoding": "ansi", "line_break": "crlf", "hunks": [' +
    '{"old_start": 12, "old_lines": 1, "new_start": 12, "new_lines": 3, "text": " procedure Grow;\n+procedure Grow(A: Integer); overload;"},' +
    '{"old_start": 40, "old_lines": 0, "new_start": 42, "new_lines": 4, "text": "+procedure TCalc.Grow(A: Integer);\n+begin\n+  Grow;\n+end;"}]}],' +
    ' "apply_cmd": "\"C:\\e x\\drag-lint.exe\" create-overload --db \"C:\\d b\\p.sqlite\" --project C:\\w\\Calc.dproj ' +
    '--name Calc.TCalc.Grow --signature \"A: Integer\" --body-args \"A,1\" --apply"}';
  AMBIGUOUS =
    '{"schema": "refactor-preview/1", "verb": "create-overload", "target": "Calc.TCalc.Grow",' +
    ' "refused": {"code": "ambiguous-target", "reason": "Calc.TCalc.Grow has 2 overloads; name one with /N."},' +
    ' "files": [], "apply_cmd": "x --apply"}';
  APPLIED = 'create-overload: applied A: Integer beside Grow. Reindex the project.';

procedure TDLV210F16CreateOverloadTest.Setup;
begin
  FCalls:= nil;
  FAnswers:= nil;
  FExitCodes:= nil;
end;

function TDLV210F16CreateOverloadTest.Spec(const pQName: string): TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.Title:= 'drag-lint: ' + CREATE_OVERLOAD_WHAT;
  Result.What:= CREATE_OVERLOAD_WHAT;
  Result.Verb:= CREATE_OVERLOAD_VERB;
  Result.ExePath:= EXE;
  Result.FixedArgs:= CreateOverloadFixedArgs(DB, PROJ);
  Result.Fields:= CreateOverloadFields(pQName);
end;

function TDLV210F16CreateOverloadTest.Runner: TRefactorRunner;
begin
  Result:=
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      FCalls:= FCalls + [pCmdLine];
      var I: Integer:= Length(FCalls) - 1;
      if I > High(FAnswers) then I:= High(FAnswers);
      pDone(FExitCodes[I], FAnswers[I]);
    end;
end;

procedure TDLV210F16CreateOverloadTest.FieldsBecomeVerbFlags;
begin
  var S: TRefactorDialogSpec:= Spec('Calc.TCalc.Grow');
  Assert.AreEqual(3, Integer(Length(S.Fields)));
  Assert.AreEqual('"C:\e x\drag-lint.exe" create-overload --db "C:\d b\p.sqlite" --project C:\w\Calc.dproj' +
    ' --name Calc.TCalc.Grow --signature "A: Integer" --body-args A,1 --preview-json',
    BuildPreviewCmdLine(S, ['Calc.TCalc.Grow', 'A: Integer', 'A,1']));
  Assert.AreEqual('"C:\e x\drag-lint.exe" create-overload --db "C:\d b\p.sqlite" --project C:\w\Calc.dproj' +
    ' --name Calc.TCalc.Grow/2 --signature "A: Integer" --preview-json',
    BuildPreviewCmdLine(S, ['Calc.TCalc.Grow/2', 'A: Integer', '']));
end;

procedure TDLV210F16CreateOverloadTest.RoutineAndSignatureAreRequired;
begin
  var S: TRefactorDialogSpec:= Spec('');
  Assert.AreEqual('Routine', MissingRequiredField(S.Fields, ['', 'A: Integer', '']));
  Assert.AreEqual('New parameter list', MissingRequiredField(S.Fields, ['Calc.TCalc.Grow', '', 'A,1']));
  Assert.AreEqual('', MissingRequiredField(S.Fields, ['Calc.TCalc.Grow', 'A: Integer', '']));
end;

procedure TDLV210F16CreateOverloadTest.ProjectIsAFixedArgOnlyWhenOpen;
begin
  Assert.AreEqual('--db|C:\d b\p.sqlite|--project|C:\w\Calc.dproj', string.Join('|', CreateOverloadFixedArgs(DB, PROJ)));
  Assert.AreEqual('--db|C:\d b\p.sqlite', string.Join('|', CreateOverloadFixedArgs(DB, '')));
end;

procedure TDLV210F16CreateOverloadTest.FormPreviewThenEditThenPreview;
begin
  FAnswers:= [PLAN];
  FExitCodes:= [0];
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec('Calc.TCalc.Grow'), Runner(), nil);
  try
    F.SetFieldValue(1, 'A: Integer');
    F.SetFieldValue(2, 'A,1');
    Assert.IsFalse(F.BtnApply.Enabled, 'no preview yet');
    F.BtnPreview.Click;
    Assert.AreEqual(1, Integer(Length(FCalls)));
    Assert.Contains(FCalls[0], '--name Calc.TCalc.Grow --signature "A: Integer" --body-args A,1 --preview-json');
    Assert.AreEqual(1, F.FileList.Items.Count);
    Assert.Contains(F.HunkMemo.Lines.Text, '+procedure Grow(A: Integer); overload;');
    Assert.IsTrue(F.BtnApply.Enabled, 'positive control: a plan enables Apply');
    F.SetFieldValue(1, 'A: Integer; B: string');
    Assert.IsFalse(F.BtnApply.Enabled, 'another signature needs a new preview');
    F.BtnPreview.Click;
    Assert.IsTrue(F.BtnApply.Enabled);
  finally
    F.Free;
  end;
end;

procedure TDLV210F16CreateOverloadTest.FormRefusalKeepsApplyDisabled;
begin
  FAnswers:= [AMBIGUOUS];
  FExitCodes:= [2];
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec('Calc.TCalc.Grow'), Runner(), nil);
  try
    F.SetFieldValue(1, 'A: Integer');
    F.BtnPreview.Click;
    Assert.Contains(F.BannerText, 'name one with /N');
    Assert.AreEqual(0, F.FileList.Items.Count);
    Assert.IsFalse(F.BtnApply.Enabled);
  finally
    F.Free;
  end;
end;

procedure TDLV210F16CreateOverloadTest.FormEmptySignatureRunsNothing;
begin
  FAnswers:= [PLAN];
  FExitCodes:= [0];
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec('Calc.TCalc.Grow'), Runner(), nil);
  try
    F.BtnPreview.Click;
    Assert.AreEqual(0, Integer(Length(FCalls)));
    Assert.Contains(F.BannerText, 'New parameter list');
    Assert.IsFalse(F.BtnApply.Enabled);
  finally
    F.Free;
  end;
end;

procedure TDLV210F16CreateOverloadTest.FormApplyRunsApplyCmd;
begin
  FAnswers:= [PLAN, APPLIED];
  FExitCodes:= [0, 0];
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec('Calc.TCalc.Grow'), Runner(), nil);
  try
    F.SetFieldValue(1, 'A: Integer');
    F.SetFieldValue(2, 'A,1');
    F.BtnPreview.Click;
    F.BtnApply.Click;
    Assert.AreEqual(2, Integer(Length(FCalls)));
    Assert.AreEqual(APPLY_CMD, FCalls[1]);
    Assert.Contains(F.HunkMemo.Lines.Text, 'applied A: Integer beside Grow');
  finally
    F.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210F16CreateOverloadTest);

end.
