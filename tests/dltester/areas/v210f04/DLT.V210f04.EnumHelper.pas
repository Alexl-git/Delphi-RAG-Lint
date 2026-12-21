unit DLT.V210f04.EnumHelper;

/// <summary>Enum Record Helper dialog (2.1 row F04): DragLint.Plugin.EnumHelperSpec (white-box) through the shared
/// refactor dialog model and the headless form with a stub runner.</summary>
/// <remarks>The stub runner records the command line and answers at once with a golden refactor-preview/1 document
/// of a three-value enum. Category v210f04.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.RefactorDialogModel;

type
  /// <summary>Fields, command line and headless form of Enum Record Helper.</summary>
  [TestFixture]
  [Category('v210f04')]
  TDLV210F04EnumHelperTest = class
  strict private
    FCalls: TArray<string>;
    FModified: string;
    function Spec(const pQName: string): TRefactorDialogSpec;
    function Runner: TRefactorRunner;
  public
    /// <summary>Clears the recorded calls.</summary>
    [Setup] procedure Setup;
    /// <summary>Three fields in command-line order: qname (required), methods checklist, tostring combo.</summary>
    [Test] procedure FieldsInCommandLineOrder;
    /// <summary>Default preview line: all six methods and --tostring rtti land after --qname, in field order.</summary>
    [Test] procedure DefaultCommandLine;
    /// <summary>A changed method subset and the case style land on the command line (positive control for the default).</summary>
    [Test] procedure ChosenMethodsAndStyleLandOnCommandLine;
    /// <summary>An empty enum name is reported as the missing required field; the preview runs nothing.</summary>
    [Test] procedure EmptyQNameIsMissing;
    /// <summary>Headless form: Preview of a three-value enum shows one file, one hunk; Apply runs apply_cmd.</summary>
    [Test] procedure FormPreviewAndApplyOfThreeValueEnum;
    /// <summary>Headless form: an unsaved target unit refuses Apply and runs nothing.</summary>
    [Test] procedure FormUnsavedTargetRefusesApply;
  end;

implementation

uses
  System.SysUtils,
  DragLint.Plugin.RefactorDialog,
  DragLint.Plugin.EnumHelperSpec;

const
  EXE = 'C:\e\drag-lint.exe';
  APPLY_CMD = '"C:\e\drag-lint.exe" create-enum-helper --qname U.TColor --apply';
  GOLDEN =
    '{"schema": "refactor-preview/1", "verb": "create-enum-helper", "target": "U.TColor", "files": ['#10 +
    '{"path": "C:\\w\\U.pas", "encoding": "ansi", "line_break": "crlf", "hunks": [' +
    '{"old_start": 12, "old_lines": 0, "new_start": 12, "new_lines": 4, "text": "+TColorHelper = record helper for TColor\n+  function ToByte: Byte;\n+  function ToString: string;\n+end;"}]}],' +
    ' "apply_cmd": "\"C:\\e\\drag-lint.exe\" create-enum-helper --qname U.TColor --apply"}'#10;

procedure TDLV210F04EnumHelperTest.Setup;
begin
  FCalls:= nil;
  FModified:= '';
end;

function TDLV210F04EnumHelperTest.Spec(const pQName: string): TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.Title:= 'drag-lint: Enum Record Helper';
  Result.What:= 'Enum Record Helper';
  Result.ExePath:= EXE;
  Result.Verb:= ENUM_HELPER_VERB;
  Result.FixedArgs:= ['--db', 'C:\d\p.sqlite'];
  Result.Fields:= EnumHelperFields(pQName);
end;

function TDLV210F04EnumHelperTest.Runner: TRefactorRunner;
begin
  Result:=
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      FCalls:= FCalls + [pCmdLine];
      pDone(0, GOLDEN);
    end;
end;

procedure TDLV210F04EnumHelperTest.FieldsInCommandLineOrder;
begin
  var F: TArray<TRefactorField>:= EnumHelperFields('U.TColor');
  Assert.AreEqual(3, Integer(Length(F)));
  Assert.AreEqual('--qname', F[0].Flag);
  Assert.AreEqual('U.TColor', F[0].Value);
  Assert.IsTrue(F[0].Required);
  Assert.AreEqual('--methods', F[1].Flag);
  Assert.IsTrue(F[1].Kind = rfkChecklist);
  Assert.AreEqual(6, Integer(Length(F[1].Items)));
  Assert.AreEqual('--tostring', F[2].Flag);
  Assert.IsTrue(F[2].Kind = rfkCombo);
  Assert.AreEqual('rtti', F[2].Value);
end;

procedure TDLV210F04EnumHelperTest.DefaultCommandLine;
begin
  var S: TRefactorDialogSpec:= Spec('U.TColor');
  var V: TArray<string>:= [S.Fields[0].Value, S.Fields[1].Value, S.Fields[2].Value];
  Assert.AreEqual(
    '"C:\e\drag-lint.exe" create-enum-helper --db C:\d\p.sqlite --qname U.TColor' +
    ' --methods tobyte,frombyte,tointeger,frominteger,tostring,fromstring --tostring rtti --preview-json',
    BuildPreviewCmdLine(S, V));
end;

procedure TDLV210F04EnumHelperTest.ChosenMethodsAndStyleLandOnCommandLine;
begin
  var S: TRefactorDialogSpec:= Spec('U.TColor');
  var Line: string:= BuildPreviewCmdLine(S, ['U.TColor', 'tobyte,tostring', 'case']);
  Assert.Contains(Line, ' --methods tobyte,tostring --tostring case --preview-json');
  Assert.IsFalse(Line.Contains('fromstring'), Line);
end;

procedure TDLV210F04EnumHelperTest.EmptyQNameIsMissing;
begin
  var S: TRefactorDialogSpec:= Spec('');
  Assert.AreEqual('Enum type (qualified name)', MissingRequiredField(S.Fields, ['', 'tobyte', 'rtti']));
  Assert.AreEqual('', MissingRequiredField(S.Fields, ['U.TColor', 'tobyte', 'rtti']));
end;

procedure TDLV210F04EnumHelperTest.FormPreviewAndApplyOfThreeValueEnum;
begin
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec('U.TColor'), Runner(), nil);
  try
    Assert.IsFalse(F.BtnApply.Enabled, 'no preview yet');
    F.BtnPreview.Click;
    Assert.AreEqual(1, Integer(Length(FCalls)));
    Assert.AreEqual(1, F.FileList.Items.Count);
    Assert.Contains(F.HunkMemo.Lines.Text, '+TColorHelper = record helper for TColor');
    Assert.IsTrue(F.BtnApply.Enabled, 'positive control: a non-refused preview enables Apply');
    F.BtnApply.Click;
    Assert.AreEqual(2, Integer(Length(FCalls)));
    Assert.AreEqual(APPLY_CMD, FCalls[1]);
  finally
    F.Free;
  end;
end;

procedure TDLV210F04EnumHelperTest.FormUnsavedTargetRefusesApply;
begin
  FModified:= 'C:\w\U.pas';
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec('U.TColor'), Runner(),
    function(const pPath: string): Boolean
    begin
      Result:= SameText(pPath, FModified);
    end);
  try
    F.BtnPreview.Click;
    F.BtnApply.Click;
    Assert.AreEqual(1, Integer(Length(FCalls)), 'no apply run');
    Assert.Contains(F.BannerText, 'has unsaved changes');
  finally
    F.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210F04EnumHelperTest);

end.
