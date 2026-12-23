unit DLT.V240previewjson24.Preview;

/// <summary>2.4 PREVIEWJSON24: `lint-all --fix --preview-json` prints ONE refactor-preview/1 document of the certain edits
/// (what --apply would write) and a `notes` array with a row per possible / suggestion fix (file, line, rule, fix_tier,
/// possible_reason, suggestion); it writes nothing. The with-statement fixer's after-proof re-index runs the ENGINE exe
/// (DRAGLINT_EXE, else the running exe), also when the engine runs inside the tester.</summary>
/// <remarks>Fixture uW: `with P do` on a local record (certain) and `with Q do` on a type of an unindexed unit (possible,
/// resolver-uncertain). Runs through TDLEngine.Run, so it follows DLTESTER_ENGINE_MODE: inproc (default) and exe.
/// RED on the base: --preview-json is an unknown argument of lint-all (exit 3); in-process the with fix is declined
/// because the proof re-ran the tester. Category v240previewjson24.</remarks>

interface

uses
  System.SysUtils,
  System.JSON,
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>lint-all --fix --preview-json and the in-process with fixer (PREVIEWJSON24).</summary>
  [TestFixture]
  [Category('v240previewjson24')]
  TDLV240previewjson24Test = class
  strict private
    FW: TD4Fx;
    FPreviewOut: string;
    FPreviewExit: Integer;
    FPreview: TJSONObject;
    FPlanOut: string;
    FPlan: TJSONArray;
    FMd5Before: string;
    FMd5After: string;
    FNoFixExit: Integer;
    FApplyExit: Integer;
    class function Lines: TArray<string>; static;
    class function LineOf(const pNeedle: string): Integer; static;
    class function Between(const pText: string; const pOpen, pClose: Char): string; static;
    function NoteOf(const pLine: Integer): TJSONObject;
    function PlanRow(const pLine: Integer): TJSONObject;
  public
    /// <summary>Stages uW and runs the preview, the plan, and the two refused shapes.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Frees the parsed documents and the scratch folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>The preview exits 0 and prints refactor-preview/1 for verb lint-all.</summary>
    [Test]
    procedure PreviewIsRefactorPreviewDocument;
    /// <summary>The proven with P is a hunk; the unresolved with Q is not.</summary>
    [Test]
    procedure PreviewHunkIsTheCertainEditOnly;
    /// <summary>The possible with Q is a note with fix_tier and possible_reason.</summary>
    [Test]
    procedure PossibleFixIsANoteWithItsTier;
    /// <summary>apply_cmd is the typed command with --apply in place of --preview-json.</summary>
    [Test]
    procedure ApplyCmdSwapsTheFlag;
    /// <summary>The preview writes nothing (CONTROL: the file hash is unchanged).</summary>
    [Test]
    procedure PreviewWritesNothing;
    /// <summary>--preview-json without --fix is refused (exit 2).</summary>
    [Test]
    procedure PreviewNeedsFix;
    /// <summary>--preview-json with --apply is refused (exit 2).</summary>
    [Test]
    procedure PreviewRefusesApply;
    /// <summary>In-process or exe: the proven with P is planned as certain AND previewed (the proof ran the engine exe).</summary>
    [Test]
    procedure WithFixerProofRunsTheEngine;
  end;

implementation

uses
  System.IOUtils,
  System.StrUtils,
  DLT.Doc1.Util,
  DLT.Engine,
  DLT.WorkDir;

const
  RULE_WITH = 'with-statement';
  EXIT_REFUSED = 2;

class function TDLV240previewjson24Test.Lines: TArray<string>;
begin
  Result:= [
    'unit uW;',
    'interface',
    'type',
    '  TPair2 = record',
    '    A: Integer;',
    '    B: Integer;',
    '  end;',
    'procedure Fill;',
    'procedure FillPoint;',
    'implementation',
    'uses',
    '  uNotIndexed;',
    'procedure Fill;',
    'var',
    '  P: TPair2;',
    'begin',
    '  with P do',
    '    A:= 1;',
    '  if P.A < 0 then Exit;',
    'end;',
    'procedure FillPoint;',
    'var',
    '  Q: TGhost;',
    'begin',
    '  with Q do',
    '    X:= 1;',
    '  if Q.X < 0 then Exit;',
    'end;',
    'end.'];
end;

class function TDLV240previewjson24Test.LineOf(const pNeedle: string): Integer;
begin
  var L:= Lines;
  for var I:= 0 to High(L) do
    if ContainsStr(L[I], pNeedle) then Exit(I + 1);
  Result:= 0;
end;

class function TDLV240previewjson24Test.Between(const pText: string; const pOpen, pClose: Char): string;
begin
  // the document is the text from the first line that is exactly the opening bracket to the last one that is the closing
  var Ls:= pText.Replace(#13, '').Split([#10]);
  var First: Integer:= -1;
  var Last: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
  begin
    if (First < 0) and SameStr(Trim(Ls[I]), pOpen) then First:= I;
    if (First >= 0) and SameStr(Trim(Ls[I]), pClose) then Last:= I;
  end;
  Result:= '';
  if (First < 0) or (Last < First) then Exit;
  Result:= string.Join(#10, Copy(Ls, First, Last - First + 1)) + #10;
end;

function TDLV240previewjson24Test.NoteOf(const pLine: Integer): TJSONObject;
begin
  Result:= nil;
  if not Assigned(FPreview) then Exit;
  var Notes:= FPreview.GetValue('notes') as TJSONArray;
  if not Assigned(Notes) then Exit;
  for var V in Notes do
    if (V is TJSONObject) and (TJSONObject(V).GetValue<Integer>('line', 0) = pLine) then Exit(TJSONObject(V));
end;

function TDLV240previewjson24Test.PlanRow(const pLine: Integer): TJSONObject;
begin
  Result:= nil;
  if not Assigned(FPlan) then Exit;
  for var V in FPlan do
    if (V is TJSONObject) and (TJSONObject(V).GetValue<Integer>('line', 0) = pLine)
      and SameText(TJSONObject(V).GetValue<string>('rule', ''), RULE_WITH) then Exit(TJSONObject(V));
end;

procedure TDLV240previewjson24Test.SetupFixture;
begin
  FW:= TD4.Stage('pjw', 'uW', Lines);
  FMd5Before:= TD1.Md5(FW.Pas);
  var R:= TDLEngine.Run(['lint-all', '--no-budget', '--db', FW.Db, '--library-db', 'none', '--rule', RULE_WITH, '--fix', '--preview-json'], FW.Dir);
  FPreviewExit:= R.ExitCode;
  FPreviewOut:= R.StdOut;
  var Doc:= TJSONObject.ParseJSONValue(Between(FPreviewOut, '{', '}'));
  if Doc is TJSONObject then FPreview:= TJSONObject(Doc) else Doc.Free;
  R:= TDLEngine.Run(['lint-all', '--no-budget', '--db', FW.Db, '--library-db', 'none', '--rule', RULE_WITH, '--fix', '--json'], FW.Dir);
  FPlanOut:= R.Both;
  var Arr:= TJSONObject.ParseJSONValue(Between(FPlanOut, '[', ']'));
  if Arr is TJSONArray then FPlan:= TJSONArray(Arr) else Arr.Free;
  FMd5After:= TD1.Md5(FW.Pas);
  FNoFixExit:= TDLEngine.Run(['lint-all', '--no-budget', '--db', FW.Db, '--library-db', 'none', '--rule', RULE_WITH, '--preview-json'], FW.Dir).ExitCode;
  FApplyExit:= TDLEngine.Run(['lint-all', '--no-budget', '--db', FW.Db, '--library-db', 'none', '--rule', RULE_WITH, '--fix', '--apply',
    '--preview-json'], FW.Dir).ExitCode;
end;

procedure TDLV240previewjson24Test.TearDownFixture;
begin
  FPreview.Free;
  FPlan.Free;
  TDLWorkDir.Drop(FW.Work);
end;

procedure TDLV240previewjson24Test.PreviewIsRefactorPreviewDocument;
begin
  Assert.AreEqual(0, FPreviewExit, FPreviewOut);
  Assert.IsNotNull(FPreview, 'the output is one JSON object' + #10 + FPreviewOut);
  Assert.AreEqual('refactor-preview/1', FPreview.GetValue<string>('schema', '<absent>'), FPreviewOut);
  Assert.AreEqual('lint-all', FPreview.GetValue<string>('verb', '<absent>'), FPreviewOut);
end;

procedure TDLV240previewjson24Test.PreviewHunkIsTheCertainEditOnly;
begin
  Assert.IsNotNull(FPreview, FPreviewOut);
  var Files:= FPreview.GetValue('files') as TJSONArray;
  Assert.IsTrue(Assigned(Files) and (Files.Count = 1), 'one file changes' + #10 + FPreviewOut);
  Assert.IsTrue(TD1.M(TJSONObject(Files.Items[0]).GetValue<string>('path', ''), 'uW\.pas$'), FPreviewOut);
  Assert.IsTrue(TD1.M(FPreviewOut, '-  with P do'), 'the proven with is removed' + #10 + FPreviewOut);
  Assert.IsTrue(TD1.M(FPreviewOut, '\+  P\.A:= 1;'), 'its body is qualified' + #10 + FPreviewOut);
  Assert.IsFalse(TD1.M(FPreviewOut, '-  with Q do'), 'CONTROL: the unresolved with stays' + #10 + FPreviewOut);
end;

procedure TDLV240previewjson24Test.PossibleFixIsANoteWithItsTier;
begin
  var N:= NoteOf(LineOf('with Q do'));
  Assert.IsNotNull(N, 'a note for with Q' + #10 + FPreviewOut);
  Assert.AreEqual(RULE_WITH, N.GetValue<string>('rule', '<absent>'), FPreviewOut);
  Assert.AreEqual('possible', N.GetValue<string>('fix_tier', '<absent>'), FPreviewOut);
  Assert.AreEqual('resolver-uncertain', N.GetValue<string>('possible_reason', '<absent>'), FPreviewOut);
  Assert.IsNull(NoteOf(LineOf('with P do')), 'CONTROL: a certain fix is a hunk, not a note' + #10 + FPreviewOut);
end;

procedure TDLV240previewjson24Test.ApplyCmdSwapsTheFlag;
begin
  Assert.IsNotNull(FPreview, FPreviewOut);
  var Cmd:= FPreview.GetValue<string>('apply_cmd', '');
  Assert.IsTrue(ContainsStr(Cmd, ' --apply'), Cmd);
  Assert.IsFalse(ContainsStr(Cmd, '--preview-json'), Cmd);
  Assert.IsTrue(ContainsStr(Cmd, 'lint-all'), Cmd);
end;

procedure TDLV240previewjson24Test.PreviewWritesNothing;
begin
  Assert.AreEqual(FMd5Before, FMd5After);
  Assert.AreEqual(0, FPreviewExit, 'POSITIVE CONTROL: the preview ran');
end;

procedure TDLV240previewjson24Test.PreviewNeedsFix;
begin
  Assert.AreEqual(EXIT_REFUSED, FNoFixExit);
end;

procedure TDLV240previewjson24Test.PreviewRefusesApply;
begin
  Assert.AreEqual(EXIT_REFUSED, FApplyExit);
end;

procedure TDLV240previewjson24Test.WithFixerProofRunsTheEngine;
begin
  var Row:= PlanRow(LineOf('with P do'));
  Assert.IsNotNull(Row, 'POSITIVE CONTROL: with-statement fired on "with P do"' + #10 + FPlanOut);
  Assert.AreEqual('certain', Row.GetValue<string>('fix_tier', '<absent>'), FPlanOut);
  Assert.IsTrue(Row.GetValue<Boolean>('preview', False), 'the fix is previewed (the proof ran drag-lint, not the tester)' + #10 + FPlanOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240previewjson24Test);

end.
