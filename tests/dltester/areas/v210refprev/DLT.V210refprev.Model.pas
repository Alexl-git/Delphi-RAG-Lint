unit DLT.V210refprev.Model;

/// <summary>refactor-preview/1, white box (2.1 F01): the hunks of DRagLint.Refactor.Preview round-trip, follow the GNU
/// start rule and merge within 2 * context; a preview of a TTextEdit plan is the bytes TTextEditApplier.Apply writes, byte
/// for byte, on an ANSI/CRLF and a UTF-8-BOM/LF file; a stale, overlapping or missing-file plan is refused with files = [];
/// the JSON carries `refused` only when refused; the apply command swaps --preview-json for --apply.</summary>
/// <remarks>No engine process: the engine units are linked into DLTester. Category v210refprev.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Preview unit and in-memory applier, linked.</summary>
  [TestFixture]
  [Category('v210refprev')]
  TDLV210RefPrevModelTest = class
  strict private
    FWork: string;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Hunks applied to the old text give the new text, for edits at the top, middle, end and of the final break.</summary>
    [Test] procedure HunksRoundTrip;
    /// <summary>Changes 2 * context lines apart share a hunk; further apart they do not.</summary>
    [Test] procedure NearChangesMerge;
    /// <summary>A 0-line side names the line after which the hunk sits (0 = top).</summary>
    [Test] procedure ZeroLineSideFollowsGnuRule;
    /// <summary>Preview hunks applied to the original, encoded as the file is, are the bytes Apply writes (ANSI CRLF, UTF-8 BOM LF).</summary>
    [Test] procedure PreviewIsApplyByteForByte;
    /// <summary>An edit whose anchor no longer matches refuses stale-file with no file; the matching anchor previews (positive control).</summary>
    [Test] procedure StaleRefusesFreshPreviews;
    /// <summary>Overlapping deletes refuse overlapping-edits; a missing target refuses missing-file.</summary>
    [Test] procedure OverlapAndMissingRefuse;
    /// <summary>JSON: schema, verb, target, files, apply_cmd always; refused only when refused; exit code 2 / 0.</summary>
    [Test] procedure JsonShape;
    /// <summary>The apply command: --preview-json becomes --apply, --plan / --dry-run dropped, a path with a space quoted.</summary>
    [Test] procedure ApplyCommandLine;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Temp,
  DRagLint.Refactor.TextEdit,
  DRagLint.Refactor.Preview;

const
  CRLF = #13#10;

function Edit(const pPath: string; pKind: TTextEditKind; pLine, pEndLine: Integer; const pText: string): TTextEdit;
begin
  Result:= Default(TTextEdit);
  Result.FilePath:= pPath;
  Result.Kind:= pKind;
  Result.Line:= pLine;
  Result.EndLine:= pEndLine;
  Result.Text:= pText;
end;

function Join(const pLines: array of string; const pBreak: string): string;
begin
  Result:= '';
  for var I: Integer:= 0 to High(pLines) do
    Result:= Result + pLines[I] + (if I < High(pLines) then pBreak else '');
end;

procedure TDLV210RefPrevModelTest.SetupFixture;
begin
  FWork:= TDLTemp.NewTestDir('V210RefPrev', 'model');
end;

procedure TDLV210RefPrevModelTest.TearDownFixture;
begin
  if TDirectory.Exists(FWork) then TDirectory.Delete(FWork, True);
end;

procedure TDLV210RefPrevModelTest.HunksRoundTrip;
const
  PAIRS: array[0..5, 0..1] of string = (
    ('a'#13#10'b'#13#10'c'#13#10, 'x'#13#10'a'#13#10'b'#13#10'c'#13#10),
    ('a'#13#10'b'#13#10'c'#13#10, 'a'#13#10'c'#13#10),
    ('1'#13#10'2'#13#10'3'#13#10'4'#13#10'5'#13#10'6'#13#10'7'#13#10'8'#13#10'9'#13#10,
     '1'#13#10'2'#13#10'three'#13#10'4'#13#10'5'#13#10'6'#13#10'7'#13#10'8'#13#10'nine'#13#10'ten'#13#10),
    ('a'#13#10'b', 'a'#13#10'b'#13#10),
    ('', 'only'#13#10),
    ('same'#13#10, 'same'#13#10));
begin
  for var I: Integer:= 0 to High(PAIRS) do
  begin
    var Got: string;
    var Hunks: TArray<TPreviewHunk>:= DiffToHunks(PAIRS[I, 0], PAIRS[I, 1]);
    Assert.IsTrue(TryApplyPreviewHunks(PAIRS[I, 0], Hunks, 'crlf', Got), 'pair ' + I.ToString + ' does not apply');
    Assert.AreEqual(PAIRS[I, 1], Got, 'pair ' + I.ToString);
  end;
  Assert.AreEqual<NativeInt>(0, Length(DiffToHunks('same'#13#10, 'same'#13#10)), 'equal texts: no hunk');
  var Wrong: string;
  Assert.IsFalse(TryApplyPreviewHunks('q'#13#10'b'#13#10'c'#13#10, DiffToHunks(PAIRS[0, 0], PAIRS[0, 1]), 'crlf', Wrong),
    'positive control: hunks of another text do not apply');
end;

procedure TDLV210RefPrevModelTest.NearChangesMerge;
var
  Old, Near, Far: TArray<string>;
begin
  for var I: Integer:= 1 to 30 do Old:= Old + ['L' + I.ToString];
  Near:= Copy(Old);
  Near[4]:= 'x';
  Near[10]:= 'y';  // 5 equal lines between: <= 2 * 3
  Far:= Copy(Old);
  Far[4]:= 'x';
  Far[20]:= 'y';
  Assert.AreEqual<NativeInt>(1, Length(DiffToHunks(Join(Old, CRLF), Join(Near, CRLF))), 'near: one hunk');
  Assert.AreEqual<NativeInt>(2, Length(DiffToHunks(Join(Old, CRLF), Join(Far, CRLF))), 'far: two hunks');
end;

procedure TDLV210RefPrevModelTest.ZeroLineSideFollowsGnuRule;
begin
  var H: TArray<TPreviewHunk>:= DiffToHunks('a'#13#10'b', 'n'#13#10'a'#13#10'b', 0);
  Assert.AreEqual<NativeInt>(1, Length(H));
  Assert.AreEqual(0, H[0].OldStart, 'insert at top: old_start 0');
  Assert.AreEqual(0, H[0].OldLines);
  Assert.AreEqual(1, H[0].NewStart);
  Assert.AreEqual(1, H[0].NewLines);
  Assert.AreEqual('+n', H[0].Text);
  H:= DiffToHunks('a'#13#10'b'#13#10'c', 'a'#13#10'c', 0);
  Assert.AreEqual(2, H[0].OldStart, 'delete line 2');
  Assert.AreEqual(1, H[0].NewStart, 'new side: after new line 1');
  Assert.AreEqual(0, H[0].NewLines);
end;

procedure TDLV210RefPrevModelTest.PreviewIsApplyByteForByte;
const
  ANSI_TEXT = 'unit A;'#13#10'interface'#13#10'const'#13#10'  X = 1;'#13#10'  Y = 2;'#13#10'implementation'#13#10'end.'#13#10;
  UTF_TEXT = 'unit B;'#10'interface'#10'procedure P;'#10'implementation'#10'procedure P;'#10'begin'#10'end;'#10'end.'#10;
begin
  var A: string:= TPath.Combine(FWork, 'A.pas');
  var B: string:= TPath.Combine(FWork, 'B.pas');
  TFile.WriteAllBytes(A, TEncoding.ANSI.GetBytes(ANSI_TEXT));
  TFile.WriteAllBytes(B, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(UTF_TEXT));
  var Edits: TArray<TTextEdit>:= [
    Edit(A, tekDeleteLines, 5, 5, ''),
    Edit(A, tekInsertLines, 2, 0, 'uses SysUtils;'),
    Edit(B, tekInsertLines, 3, 0, 'procedure Q;'),
    Edit(B, tekReplaceLines, 6, 7, 'begin'#10'  Q;'#10'end;')];
  var OrigA: TBytes:= TFile.ReadAllBytes(A);
  var OrigB: TBytes:= TFile.ReadAllBytes(B);
  var P: TRefactorPreview:= TRefactorPreview.Make('test', 'A+B', 'apply');
  PreviewAddEdits(P, Edits);
  Assert.IsFalse(P.IsRefused, P.Refusal.Reason);
  Assert.AreEqual<NativeInt>(2, Length(P.Files), 'two files');
  Assert.AreEqual<TBytes>(OrigA, TFile.ReadAllBytes(A), 'the preview wrote nothing (A)');
  Assert.AreEqual<TBytes>(OrigB, TFile.ReadAllBytes(B), 'the preview wrote nothing (B)');
  var Previewed: array of TBytes;
  SetLength(Previewed, Length(P.Files));
  for var I: Integer:= 0 to High(P.Files) do
  begin
    var Old, New: string;
    var Fmt: TTextFileFormat:= TTextFileFormat.ReadFile(P.Files[I].Path, Old);
    Assert.IsTrue(TryApplyPreviewHunks(Old, P.Files[I].Hunks, P.Files[I].LineBreak, New), 'hunks apply');
    Previewed[I]:= Fmt.Encode(New);
  end;
  TTextEditApplier.Apply(Edits, False);
  for var I: Integer:= 0 to High(P.Files) do
    Assert.AreEqual<TBytes>(TFile.ReadAllBytes(P.Files[I].Path), Previewed[I], 'byte-equal: ' + P.Files[I].Path);
  Assert.AreEqual('utf8-bom', (if SameText(P.Files[0].Path, B) then P.Files[0] else P.Files[1]).Encoding);
  Assert.AreEqual('lf', (if SameText(P.Files[0].Path, B) then P.Files[0] else P.Files[1]).LineBreak);
end;

procedure TDLV210RefPrevModelTest.StaleRefusesFreshPreviews;
begin
  var C: string:= TPath.Combine(FWork, 'C.pas');
  TFile.WriteAllText(C, 'unit C;'#13#10'var V: Integer;'#13#10'end.'#13#10, TEncoding.ANSI);
  var E: TTextEdit:= Edit(C, tekReplaceInLine, 2, 0, 'W');
  E.Col:= 5;
  E.EndCol:= 6;
  E.ExpectText:= 'Q';  // the file holds V there: stale
  var P: TRefactorPreview:= TRefactorPreview.Make('test', 'C', 'apply');
  PreviewAddEdits(P, [E]);
  Assert.IsTrue(P.IsRefused, 'stale: refused');
  Assert.AreEqual(PREVIEW_REFUSE_STALE_FILE, P.Refusal.Code);
  Assert.AreEqual<NativeInt>(0, Length(P.Files), 'refused: no file');
  Assert.AreEqual(PREVIEW_EXIT_REFUSED, P.ExitCode);
  E.ExpectText:= 'V';
  P:= TRefactorPreview.Make('test', 'C', 'apply');
  PreviewAddEdits(P, [E]);
  Assert.IsFalse(P.IsRefused, 'positive control: the anchor matches -> ' + P.Refusal.Reason);
  Assert.AreEqual<NativeInt>(1, Length(P.Files));
  Assert.AreEqual(' unit C;'#10'-var V: Integer;'#10'+var W: Integer;'#10' end.'#10' ', P.Files[0].Hunks[0].Text);
end;

procedure TDLV210RefPrevModelTest.OverlapAndMissingRefuse;
begin
  var D: string:= TPath.Combine(FWork, 'D.pas');
  TFile.WriteAllText(D, 'a'#13#10'b'#13#10'c'#13#10'd'#13#10, TEncoding.ANSI);
  var P: TRefactorPreview:= TRefactorPreview.Make('test', 'D', 'apply');
  PreviewAddEdits(P, [Edit(D, tekDeleteLines, 1, 3, ''), Edit(D, tekDeleteLines, 2, 4, '')]);
  Assert.AreEqual(PREVIEW_REFUSE_OVERLAP, P.Refusal.Code);
  Assert.AreEqual<NativeInt>(0, Length(P.Files));
  P:= TRefactorPreview.Make('test', 'D', 'apply');
  PreviewAddEdits(P, [Edit(TPath.Combine(FWork, 'Nope.pas'), tekDeleteLines, 1, 1, '')]);
  Assert.AreEqual(PREVIEW_REFUSE_MISSING_FILE, P.Refusal.Code);
  P:= TRefactorPreview.Make('test', 'D', 'apply');
  PreviewAddEdits(P, [Edit(D, tekDeleteLines, 1, 1, '')]);
  Assert.IsFalse(P.IsRefused, 'positive control: one delete previews');
end;

procedure TDLV210RefPrevModelTest.JsonShape;
begin
  var P: TRefactorPreview:= TRefactorPreview.Make('rename', 'U.X', 'dl rename --apply');
  var F: TPreviewFile:= Default(TPreviewFile);
  F.Path:= 'C:\x.pas';
  F.Encoding:= 'ansi';
  F.LineBreak:= 'crlf';
  F.Hunks:= DiffToHunks('a'#13#10, 'b'#13#10);
  P.Files:= [F];
  var J: TJSONValue:= TJSONObject.ParseJSONValue(P.ToJson);
  try
    Assert.AreEqual(REFACTOR_PREVIEW_SCHEMA, J.GetValue<string>('schema'));
    Assert.AreEqual('rename', J.GetValue<string>('verb'));
    Assert.AreEqual('U.X', J.GetValue<string>('target'));
    Assert.AreEqual('dl rename --apply', J.GetValue<string>('apply_cmd'));
    Assert.IsNull(J.FindValue('refused'), 'not refused: no refused key');
    Assert.AreEqual('crlf', J.GetValue<string>('files[0].line_break'));
    Assert.AreEqual(1, J.GetValue<Integer>('files[0].hunks[0].old_start'));
    Assert.AreEqual('-a'#10'+b'#10' ', J.GetValue<string>('files[0].hunks[0].text'));
  finally
    J.Free;
  end;
  Assert.AreEqual(PREVIEW_EXIT_OK, P.ExitCode);
  P.Refuse('verb-code', 'why');
  P.Refuse('second', 'ignored');
  J:= TJSONObject.ParseJSONValue(P.ToJson);
  try
    Assert.AreEqual('verb-code', J.GetValue<string>('refused.code'), 'first refusal kept');
    Assert.AreEqual(0, (J.FindValue('files') as TJSONArray).Count, 'refused: files = []');
  finally
    J.Free;
  end;
end;

procedure TDLV210RefPrevModelTest.ApplyCommandLine;
begin
  Assert.AreEqual('"C:\a b\dl.exe" rename --qname U.X --to Y --apply',
    PreviewApplyCmd('C:\a b\dl.exe', ['rename', '--qname', 'U.X', '--plan', '--to', 'Y', '--preview-json']));
  Assert.AreEqual('dl.exe safe-delete --apply --name "A B"',
    PreviewApplyCmd('dl.exe', ['safe-delete', '--apply', '--preview-json', '--name', 'A B']), '--apply not doubled');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RefPrevModelTest);

end.
