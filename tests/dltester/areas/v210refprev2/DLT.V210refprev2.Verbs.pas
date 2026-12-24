unit DLT.V210refprev2.Verbs;

/// <summary>refactor-preview/1 through the engine, second slice (2.1 F01B): `lint --fix extract-constant --preview-json` and
/// `change-signature --preview-json` print a document that is the bytes --apply writes; a rename refusal that happens before
/// the common tail (reserved word, include-file use, binary .dfm) is a refused document under --preview-json and the old text
/// without it; safe-delete of a routine with no interface declaration plans ONE delete and never prints success when no file
/// was written; extract-method keeps the case of a variable in the new parameter; a verb whose --apply needs --project refuses
/// the preview that names none, so apply_cmd never points at an --apply that refuses.</summary>
/// <remarks>Fixture: tests\fixtures\refactor\refprev2, copied and indexed in a scratch folder per test. Category
/// v210refprev2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process;

type
  /// <summary>--preview-json, second slice.</summary>
  [TestFixture]
  [Category('v210refprev2')]
  TDLV210RefPrev2VerbsTest = class
  strict private
    FWork: string;
    class function Run(const pDir: string; const pArgs: array of string): TDLProcResult;
    function Copy(const pName: string): string;
    class function LineOf(const pDir, pNeedle: string): Integer;
    class function PreviewBytes(const pStdOut, pWhat: string): TArray<TArray<Byte>>;
    procedure CheckPreviewEqualsApply(const pName: string; const pPreviewArgs, pApplyArgs: array of string);
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>lint --fix extract-constant --preview-json: one document, nothing written, exit 0; applying its hunks is the
    /// file --apply writes.</summary>
    [Test] procedure ExtractConstantPreviewIsApplyBytes;
    /// <summary>A line with no literal: a refused document (files = [], exit 2) that says why.</summary>
    [Test] procedure ExtractConstantRefusal;
    /// <summary>lint --preview-json for another fix, or without --fix, or with --apply: exit 2, a usage message, no document.</summary>
    [Test] procedure LintPreviewOnlyForExtractConstant;
    /// <summary>change-signature --preview-json: declaration, implementation and call site in one document, nothing written, and
    /// the bytes --apply writes; the same without --preview-json still prints the text plan.</summary>
    [Test] procedure ChangeSignaturePreviewIsApplyBytes;
    /// <summary>A refused change-signature plan is a refused document carrying the very code the text refusal names.</summary>
    [Test] procedure ChangeSignatureRefusal;
    /// <summary>rename: a reserved word is a refused document (both --kind paths); without --preview-json the text is as before.</summary>
    [Test] procedure RenameReservedWordRefusal;
    /// <summary>rename of a symbol used in an include file: a refused document; the text without the flag is as before.</summary>
    [Test] procedure RenameIncludeUseRefusal;
    /// <summary>rename of an event handler bound in a binary .dfm: a refused document (both --kind symbol and legacy --qname).</summary>
    [Test] procedure RenameBinaryDfmRefusal;
    /// <summary>safe-delete of a routine with no interface declaration: ONE delete, no refusal, and --apply removes it.</summary>
    [Test] procedure SafeDeleteWithoutInterfaceDeclaration;
    /// <summary>A write that no file receives is not reported as a success: exit not 0, no "Deleted" line, REFUSED (nothing-written).</summary>
    [Test] procedure NothingWrittenIsNotSuccess;
    /// <summary>extract-method keeps the case of the variable in the new parameter, the result and the call.</summary>
    [Test] procedure ExtractMethodKeepsVariableCase;
    /// <summary>An extract-method refusal that names a variable spells it as declared (Counter, not counter).</summary>
    [Test] procedure ExtractMethodRefusalKeepsVariableCase;
    /// <summary>lazy-init, extract-interface, narrow-param and unwith refuse a preview that names no --project (code no-project);
    /// the same command with --project is not refused and its apply_cmd carries --project.</summary>
    [Test] procedure PreviewWithoutProjectRefuses;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Classes,
  DLT.Paths,
  DLT.Temp,
  DLT.T3s1.Common,
  DRagLint.Refactor.TextEdit,
  DRagLint.Refactor.Preview;

const
  FX = 'tests\fixtures\refactor\';
  EXIT_REFUSED = 2;
  UNIT_FILE = 'Rp2Unit.pas';
  DB = 'p.sqlite';
  { a binary .dfm of TForm2 (TPF0 stream) whose OnClick is bound to Button2Click }
  BINARY_DFM: array[0..56] of Byte = ($FF, $0A, $00, $54, $46, $4F, $52, $4D, $32, 0, $30, $10, 0, 0, 0, 0, $54, $50, $46, $30, 6, $54, $46, $6F, $72, $6D, $32, 5, $46, $6F, $72, $6D, $32, 7, $4F, $6E, $43, $6C, $69, $63, $6B, 7, 12, $42, $75, $74, $74, $6F, $6E, $32, $43, $6C, $69, $63, $6B, 0, 0);

function TreeHash(const pDir: string): string;
begin
  Result:= '';
  for var F: string in TDirectory.GetFiles(pDir, '*.*', TSearchOption.soAllDirectories) do
    if not F.Contains('.sqlite') then
      Result:= Result + ExtractRelativePath(IncludeTrailingPathDelimiter(pDir), F) + '=' + THashSHA1.GetHashStringFromFile(F) + #10;
end;

function ParseDoc(const pOut: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pOut);
  if Result = nil then raise EAssertionFailed.Create('not JSON: ' + pOut);
end;

class function TDLV210RefPrev2VerbsTest.Run(const pDir: string; const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TT3.Exe, pArgs, pDir);
end;

function TDLV210RefPrev2VerbsTest.Copy(const pName: string): string;
begin
  Result:= TPath.Combine(FWork, pName);
  TDirectory.Copy(TDLPaths.Repo(FX + 'refprev2'), Result);
  var R: TDLProcResult:= Run(Result, ['index', '--project', TPath.Combine(Result, 'Rp2Proj.dproj'), '--db', TPath.Combine(Result, DB),
    '--library-db', 'none']);
  if R.ExitCode <> 0 then raise EAssertionFailed.Create('fixture ' + pName + ': index exit ' + IntToStr(R.ExitCode));
end;

class function TDLV210RefPrev2VerbsTest.LineOf(const pDir, pNeedle: string): Integer;
begin
  var Lines: TArray<string>:= TFile.ReadAllText(TPath.Combine(pDir, UNIT_FILE)).Replace(#13#10, #10).Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if Lines[I].Contains(pNeedle) then Exit(I + 1);
  raise EAssertionFailed.Create('no line with ' + pNeedle);
end;

procedure TDLV210RefPrev2VerbsTest.SetupFixture;
begin
  FWork:= TDLTemp.NewTestDir('V210RefPrev2', 'verbs');
end;

procedure TDLV210RefPrev2VerbsTest.TearDownFixture;
begin
  if TDirectory.Exists(FWork) then TDirectory.Delete(FWork, True);
end;

{ the bytes of every file the document previews, hunks applied to the file on disk; [path, bytes] pairs flattened as
  path-as-bytes then content is overkill: return the contents in document order and let the caller read paths itself }
class function TDLV210RefPrev2VerbsTest.PreviewBytes(const pStdOut, pWhat: string): TArray<TArray<Byte>>;
begin
  Result:= nil;
  var Doc: TJSONValue:= ParseDoc(pStdOut);
  try
    for var F: TJSONValue in Doc.GetValue<TJSONArray>('files') do
    begin
      var Old, New: string;
      var Fmt: TTextFileFormat:= TTextFileFormat.ReadFile(F.GetValue<string>('path'), Old);
      var Hunks: TArray<TPreviewHunk>:= nil;
      for var H: TJSONValue in F.GetValue<TJSONArray>('hunks') do
      begin
        var PH: TPreviewHunk;
        PH.OldStart:= H.GetValue<Integer>('old_start');
        PH.OldLines:= H.GetValue<Integer>('old_lines');
        PH.NewStart:= H.GetValue<Integer>('new_start');
        PH.NewLines:= H.GetValue<Integer>('new_lines');
        PH.Text:= H.GetValue<string>('text');
        Hunks:= Hunks + [PH];
      end;
      Assert.IsTrue(TryApplyPreviewHunks(Old, Hunks, F.GetValue<string>('line_break'), New), pWhat + ': hunks apply');
      Result:= Result + [TArray<Byte>(Fmt.Encode(New))];
    end;
    Assert.IsTrue(Length(Result) > 0, pWhat + ': a file in the preview');
  finally
    Doc.Free;
  end;
end;

{ the arguments with every %DIR% replaced by the fixture copy the run uses }
function WithDir(const pArgs: array of string; const pDir: string): TArray<string>;
begin
  Result:= nil;
  for var A: string in pArgs do Result:= Result + [A.Replace('%DIR%', pDir)];
end;

procedure TDLV210RefPrev2VerbsTest.CheckPreviewEqualsApply(const pName: string; const pPreviewArgs, pApplyArgs: array of string);
begin
  var Dir: string:= Copy(pName);
  var Before: string:= TreeHash(Dir);
  var R: TDLProcResult:= Run(Dir, WithDir(pPreviewArgs, Dir));
  Assert.AreEqual(0, R.ExitCode, pName + ' preview: ' + R.Both);
  Assert.AreEqual(Before, TreeHash(Dir), pName + ': the preview wrote nothing');
  var Doc: TJSONValue:= ParseDoc(R.StdOut);
  var Paths: TArray<string>:= nil;
  try
    Assert.AreEqual(REFACTOR_PREVIEW_SCHEMA, Doc.GetValue<string>('schema'));
    Assert.IsNull(Doc.FindValue('refused'), pName + ': not refused');
    Assert.IsTrue(Doc.GetValue<string>('apply_cmd').Contains(' --apply'), 'apply_cmd: ' + Doc.GetValue<string>('apply_cmd'));
    for var F: TJSONValue in Doc.GetValue<TJSONArray>('files') do Paths:= Paths + [F.GetValue<string>('path')];
  finally
    Doc.Free;
  end;
  var Expect: TArray<TArray<Byte>>:= PreviewBytes(R.StdOut, pName);
  R:= Run(Dir, WithDir(pApplyArgs, Dir));
  Assert.AreEqual(0, R.ExitCode, pName + ' apply: ' + R.Both);
  for var I: Integer:= 0 to High(Paths) do
    Assert.AreEqual<TBytes>(TBytes(Expect[I]), TFile.ReadAllBytes(Paths[I]), pName + ': preview = apply bytes for ' + Paths[I]);
end;

procedure TDLV210RefPrev2VerbsTest.ExtractConstantPreviewIsApplyBytes;
begin
  var L: string:= IntToStr(LineOf(TDLPaths.Repo(FX + 'refprev2'), '4096'));
  var Common: TArray<string>:= ['lint', '--in', '%DIR%\' + UNIT_FILE, '--db', DB, '--enable', 'extract-constant', '--fix',
    '--fix-rule', 'extract-constant', '--fix-line', L, '--name', 'RpBigNumber'];
  CheckPreviewEqualsApply('xc-be', Common + ['--preview-json'], Common + ['--apply', '--no-compile-gate', '--no-backup']);
end;

procedure TDLV210RefPrev2VerbsTest.ExtractConstantRefusal;
begin
  var Dir: string:= Copy('xc-refuse');
  var R: TDLProcResult:= Run(Dir, ['lint', '--in', TPath.Combine(Dir, UNIT_FILE), '--db', DB, '--enable', 'extract-constant', '--fix',
    '--fix-rule', 'extract-constant', '--fix-line', IntToStr(LineOf(Dir, 'Total: Integer;')), '--preview-json']);
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, R.Both);
  var Doc: TJSONValue:= ParseDoc(R.StdOut);
  try
    Assert.AreEqual('extract-constant-refused', Doc.GetValue<string>('refused.code'));
    Assert.IsTrue(Doc.GetValue<string>('refused.reason') <> '', 'a reason');
    Assert.AreEqual(0, Doc.GetValue<TJSONArray>('files').Count, 'refused: files = []');
  finally
    Doc.Free;
  end;
end;

procedure TDLV210RefPrev2VerbsTest.LintPreviewOnlyForExtractConstant;
begin
  var Dir: string:= Copy('xc-usage');
  var U: string:= TPath.Combine(Dir, UNIT_FILE);
  var R: TDLProcResult:= Run(Dir, ['lint', '--in', U, '--db', DB, '--fix', '--fix-rule', 'redundant-cast', '--preview-json']);
  Assert.AreEqual(2, R.ExitCode, R.Both);
  Assert.IsTrue(R.StdErr.Contains('extract-constant'), R.Both);
  R:= Run(Dir, ['lint', '--in', U, '--db', DB, '--preview-json']);
  Assert.AreEqual(2, R.ExitCode, R.Both);
  R:= Run(Dir, ['lint', '--in', U, '--db', DB, '--fix', '--fix-rule', 'extract-constant', '--apply', '--preview-json']);
  Assert.AreEqual(2, R.ExitCode, R.Both);
  Assert.IsFalse(R.StdOut.Contains('refactor-preview'), 'no document: ' + R.StdOut);
  { positive control: the same fix rule WITHOUT --apply does emit the document, so the absence above is the refusal, not a dead engine }
  R:= Run(Dir, ['lint', '--in', U, '--db', DB, '--enable', 'extract-constant', '--fix', '--fix-rule', 'extract-constant', '--fix-line',
    IntToStr(LineOf(Dir, '4096')), '--name', 'RpBigNumber', '--preview-json']);
  Assert.AreEqual(0, R.ExitCode, 'control: ' + R.Both);
  Assert.IsTrue(R.StdOut.Contains('refactor-preview'), 'control: the preview document is emitted: ' + R.StdOut);
end;

procedure TDLV210RefPrev2VerbsTest.ChangeSignaturePreviewIsApplyBytes;
begin
  var Dir: string:= Copy('cs-probe');
  var Dproj: string:= '%DIR%\Rp2Proj.dproj';
  var Plain: TDLProcResult:= Run(Dir, ['change-signature', '--name', 'Rp2Unit.Rp2Add', '--add', 'pB: Integer=0', '--db', DB]);
  Assert.AreEqual(0, Plain.ExitCode, 'text plan still works: ' + Plain.Both);
  Assert.IsFalse(Plain.StdOut.Contains('refactor-preview'), 'text plan is not a document');
  { positive control: the same plan WITH --preview-json is a document, so the absence above is the text mode, not an empty output }
  var Ctl: TDLProcResult:= Run(Dir, ['change-signature', '--name', 'Rp2Unit.Rp2Add', '--add', 'pB: Integer=0', '--db', DB, '--project',
    TPath.Combine(Dir, 'Rp2Proj.dproj'), '--preview-json']);
  Assert.IsTrue(Ctl.StdOut.Contains('refactor-preview'), 'control: --preview-json is a document: ' + Ctl.Both);
  CheckPreviewEqualsApply('cs-be', ['change-signature', '--name', 'Rp2Unit.Rp2Add', '--add', 'pB: Integer=0', '--db', DB, '--project',
    Dproj, '--preview-json'], ['change-signature', '--name', 'Rp2Unit.Rp2Add', '--add', 'pB: Integer=0', '--db', DB, '--project', Dproj,
    '--apply', '--no-compile-gate', '--no-backup']);
end;

procedure TDLV210RefPrev2VerbsTest.ChangeSignatureRefusal;
begin
  var Dir: string:= Copy('cs-refuse');
  var Args: TArray<string>:= ['change-signature', '--name', 'Rp2Unit.Rp2Add', '--remove', 'pA', '--db', DB];
  var Text: TDLProcResult:= Run(Dir, Args);
  Assert.AreEqual(EXIT_REFUSED, Text.ExitCode, Text.Both);
  var P: Integer:= Text.StdErr.IndexOf('REFUSED (');
  Assert.IsTrue(P >= 0, 'the text refusal names a code: ' + Text.StdErr);
  var Code: string:= Text.StdErr.Substring(P + Length('REFUSED ('), Text.StdErr.IndexOf(')', P) - P - Length('REFUSED ('));
  var R: TDLProcResult:= Run(Dir, Args + ['--preview-json']);
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, R.Both);
  var Doc: TJSONValue:= ParseDoc(R.StdOut);
  try
    Assert.AreEqual(Code, Doc.GetValue<string>('refused.code'));
    Assert.AreEqual(0, Doc.GetValue<TJSONArray>('files').Count, 'refused: files = []');
  finally
    Doc.Free;
  end;
end;

procedure TDLV210RefPrev2VerbsTest.RenameReservedWordRefusal;
begin
  var Dir: string:= Copy('rn-reserved');
  var Sym: TArray<string>:= ['rename', '--kind', 'symbol', '--name', 'Rp2Unit.Rp2Add', '--to', 'begin', '--db', DB];
  var Text: TDLProcResult:= Run(Dir, Sym);
  Assert.AreEqual(EXIT_REFUSED, Text.ExitCode, Text.Both);
  Assert.IsTrue(Text.StdOut.Contains('ERROR: cannot rename -- '), 'the text is as before: ' + Text.Both);
  var Param: TArray<string>:= ['rename', '--kind', 'param', '--file', TPath.Combine(Dir, UNIT_FILE), '--line',
    IntToStr(LineOf(Dir, 'function Rp2Add(pA')), '--col', '18', '--to', 'begin', '--db', DB];
  var Both: TArray<TArray<string>>:= [Sym, Param];
  for var Args: TArray<string> in Both do
  begin
    var R: TDLProcResult:= Run(Dir, Args + ['--preview-json']);
    Assert.AreEqual(EXIT_REFUSED, R.ExitCode, R.Both);
    var Doc: TJSONValue:= ParseDoc(R.StdOut);
    try
      Assert.AreEqual('reserved-word', Doc.GetValue<string>('refused.code'));
      Assert.AreEqual(0, Doc.GetValue<TJSONArray>('files').Count, 'refused: files = []');
    finally
      Doc.Free;
    end;
  end;
end;

procedure TDLV210RefPrev2VerbsTest.RenameIncludeUseRefusal;
begin
  var Dir: string:= Copy('rn-inc');
  var Sym: TArray<string>:= ['rename', '--kind', 'symbol', '--name', 'Rp2Unit.Rp2Mark', '--to', 'Rp2Marked', '--db', DB];
  var Text: TDLProcResult:= Run(Dir, Sym);
  Assert.AreEqual(EXIT_REFUSED, Text.ExitCode, Text.Both);
  Assert.IsTrue(Text.StdOut.Contains('ERROR: cannot rename -- '), 'the text is as before: ' + Text.Both);
  var R: TDLProcResult:= Run(Dir, Sym + ['--preview-json']);
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, R.Both);
  var Doc: TJSONValue:= ParseDoc(R.StdOut);
  try
    Assert.AreEqual('include-file-use', Doc.GetValue<string>('refused.code'));
    Assert.AreEqual(0, Doc.GetValue<TJSONArray>('files').Count, 'refused: files = []');
  finally
    Doc.Free;
  end;
  R:= Run(Dir, ['rename', '--qname', 'Rp2Unit.Rp2Mark', '--to', 'Rp2Marked', '--db', DB, '--preview-json']);
  Assert.AreEqual(EXIT_REFUSED, R.ExitCode, 'legacy path: ' + R.Both);
  Doc:= ParseDoc(R.StdOut);
  try
    Assert.AreEqual('include-file-use', Doc.GetValue<string>('refused.code'));
  finally
    Doc.Free;
  end;
end;

procedure TDLV210RefPrev2VerbsTest.RenameBinaryDfmRefusal;
begin
  var Dir: string:= TPath.Combine(FWork, 'rn-bin');
  TDirectory.CreateDirectory(Dir);
  TFile.WriteAllText(TPath.Combine(Dir, 'Unit2.pas'), 'unit Unit2;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  Classes;'#13#10#13#10 +
    'type'#13#10'  TForm2 = class(TComponent)'#13#10'  published'#13#10'    procedure Button2Click(Sender: TObject);'#13#10'  end;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure TForm2.Button2Click(Sender: TObject);'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10, TEncoding.ANSI);
  var Bin: TBytes:= nil;
  SetLength(Bin, Length(BINARY_DFM));
  Move(BINARY_DFM, Bin[0], Length(BINARY_DFM));
  TFile.WriteAllBytes(TPath.Combine(Dir, 'Unit2.dfm'), Bin);
  var R: TDLProcResult:= Run(Dir, ['index', Dir, '--db', TPath.Combine(Dir, DB)]);
  Assert.AreEqual(0, R.ExitCode, 'index: ' + R.Both);
  var Forms: TArray<TArray<string>>:= [['rename', '--kind', 'symbol', '--name', 'Unit2.TForm2.Button2Click', '--to', 'GoClick'],
    ['rename', '--qname', 'Unit2.TForm2.Button2Click', '--to', 'GoClick']];
  for var F: TArray<string> in Forms do
  begin
    var Text: TDLProcResult:= Run(Dir, F + ['--db', DB]);
    Assert.AreEqual(EXIT_REFUSED, Text.ExitCode, Text.Both);
    Assert.IsTrue(Text.StdOut.Contains('ERROR: cannot rename -- '), 'the text is as before: ' + Text.Both);
    R:= Run(Dir, F + ['--db', DB, '--preview-json']);
    Assert.AreEqual(EXIT_REFUSED, R.ExitCode, R.Both);
    var Doc: TJSONValue:= ParseDoc(R.StdOut);
    try
      Assert.AreEqual('binary-dfm', Doc.GetValue<string>('refused.code'));
      Assert.AreEqual(0, Doc.GetValue<TJSONArray>('files').Count, 'refused: files = []');
    finally
      Doc.Free;
    end;
  end;
end;

procedure TDLV210RefPrev2VerbsTest.SafeDeleteWithoutInterfaceDeclaration;
begin
  var Dir: string:= Copy('sd-hidden');
  var R: TDLProcResult:= Run(Dir, ['safe-delete', '--name', 'Rp2Unit.Rp2Hidden', '--db', DB, '--preview-json']);
  Assert.AreEqual(0, R.ExitCode, 'one delete, not overlapping-edits: ' + R.Both);
  var Doc: TJSONValue:= ParseDoc(R.StdOut);
  try
    Assert.IsNull(Doc.FindValue('refused'), 'not refused: ' + R.StdOut);
    Assert.AreEqual(1, Doc.GetValue<TJSONArray>('files').Count, 'one file');
  finally
    Doc.Free;
  end;
  var J: TDLProcResult:= Run(Dir, ['safe-delete', '--name', 'Rp2Unit.Rp2Hidden', '--db', DB, '--json']);
  Assert.AreEqual(0, J.ExitCode, J.Both);
  var Planned: TJSONValue:= TJSONObject.ParseJSONValue(J.StdOut);
  try
    Assert.AreEqual(1, (Planned as TJSONArray).Count, 'one planned delete: ' + J.StdOut);
  finally
    Planned.Free;
  end;
end;

procedure TDLV210RefPrev2VerbsTest.NothingWrittenIsNotSuccess;
begin
  var Dir: string:= Copy('cs-stale');
  var U: string:= TPath.Combine(Dir, UNIT_FILE);
  { the file changes after the index: every edit of the plan no longer matches, the applier refuses it whole }
  TFile.WriteAllText(U, '{ moved }'#13#10 + TFile.ReadAllText(U), TEncoding.ANSI);
  var Before: string:= TreeHash(Dir);
  var R: TDLProcResult:= Run(Dir, ['change-signature', '--name', 'Rp2Unit.Rp2Add', '--add', 'pB: Integer=0', '--db', DB, '--project',
    TPath.Combine(Dir, 'Rp2Proj.dproj'), '--apply', '--no-compile-gate', '--no-backup']);
  Assert.AreNotEqual(0, R.ExitCode, 'nothing was written, so not a success: ' + R.Both);
  Assert.IsFalse(R.StdOut.Contains('Applied'), 'no success line: ' + R.Both);
  Assert.AreEqual(Before, TreeHash(Dir), 'the file is as it was');
  { positive control: the same apply on an unchanged copy succeeds and prints the success line, so "no Applied line" above is the refusal }
  var Fresh: string:= Copy('cs-fresh');
  R:= Run(Fresh, ['change-signature', '--name', 'Rp2Unit.Rp2Add', '--add', 'pB: Integer=0', '--db', DB, '--project',
    TPath.Combine(Fresh, 'Rp2Proj.dproj'), '--apply', '--no-compile-gate', '--no-backup']);
  Assert.AreEqual(0, R.ExitCode, 'control: ' + R.Both);
  Assert.IsTrue(R.StdOut.Contains('Applied'), 'control: the success line is printed: ' + R.Both);
end;

procedure TDLV210RefPrev2VerbsTest.ExtractMethodKeepsVariableCase;
begin
  var Dir: string:= Copy('em-case');
  var U: string:= TPath.Combine(Dir, UNIT_FILE);
  var R: TDLProcResult:= Run(Dir, ['extract-method', '--file', U, '--from-line', IntToStr(LineOf(Dir, 'Total:= Total + 1;')), '--to-line',
    IntToStr(LineOf(Dir, 'Total:= Total + 2;')), '--name', 'Rp2Bump', '--db', DB, '--preview-json']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  var Doc: TJSONValue:= ParseDoc(R.StdOut);
  try
    var Text: string:= Doc.GetValue<TJSONArray>('files').Items[0].GetValue<TJSONArray>('hunks').Items[0].GetValue<string>('text');
    Assert.IsTrue(Text.Contains('+function Rp2Bump(Total: Integer): Integer;'), 'the parameter keeps its case: ' + Text);
    Assert.IsTrue(Text.Contains('+  Result := Total;'), 'the result keeps its case: ' + Text);
    Assert.IsTrue(Text.Contains('+  Total := Rp2Bump(Total);'), 'the call keeps its case: ' + Text);
    Assert.IsFalse(Text.Contains('total'), 'no lower-case variable name: ' + Text);
  finally
    Doc.Free;
  end;
end;

procedure TDLV210RefPrev2VerbsTest.ExtractMethodRefusalKeepsVariableCase;
begin
  var Dir: string:= Copy('em-refuse-case');
  var U: string:= TPath.Combine(Dir, UNIT_FILE);
  var Line: string:= IntToStr(LineOf(Dir, 'if pFlag then Counter:= 5;'));
  var R: TDLProcResult:= Run(Dir, ['extract-method', '--file', U, '--from-line', Line, '--to-line', Line, '--name', 'Rp2Pick', '--db', DB,
    '--preview-json']);
  Assert.IsTrue(R.Both.Contains('conditionally assigned variable \"Counter\" escapes'), 'the refusal names the variable as declared: ' + R.Both);
  Assert.IsFalse(R.Both.Contains('\"counter\"'), 'no lower-case variable name: ' + R.Both);
end;

procedure TDLV210RefPrev2VerbsTest.PreviewWithoutProjectRefuses;
begin
  var Dir: string:= Copy('np-project');
  var Dproj: string:= TPath.Combine(Dir, 'Rp2Proj.dproj');
  var Unit_: string:= TPath.Combine(Dir, UNIT_FILE);
  var Cases: TArray<TArray<string>>:= [
    ['lazy-init', '--unit', 'Rp2Unit', '--db', DB, '--library-db', 'none'],
    ['extract-interface', '--class', 'TRp2Nothing', '--db', DB, '--library-db', 'none'],
    ['narrow-param', '--routine', 'Rp2Unit.Rp2Add', '--db', DB, '--library-db', 'none'],
    ['unwith', '--in', Unit_, '--db', DB, '--library-db', 'none']];
  for var C: TArray<string> in Cases do
  begin
    var R: TDLProcResult:= Run(Dir, C + ['--preview-json']);
    Assert.AreEqual(EXIT_REFUSED, R.ExitCode, C[0] + ': ' + R.Both);
    var Doc: TJSONValue:= ParseDoc(R.StdOut);
    try
      Assert.AreEqual(PREVIEW_REFUSE_NO_PROJECT, Doc.GetValue<string>('refused.code'), C[0]);
      Assert.AreEqual(0, Doc.GetValue<TJSONArray>('files').Count, C[0] + ': files = []');
    finally
      Doc.Free;
    end;
    R:= Run(Dir, C + ['--project', Dproj, '--preview-json']);
    Assert.IsFalse(R.StdOut.Contains(PREVIEW_REFUSE_NO_PROJECT), C[0] + ' with --project is not the no-project refusal: ' + R.Both);
    { positive control: the refusal control above proves the engine answers; an empty answer here would pass the absence check }
    Assert.IsTrue(R.StdOut.Contains('refactor-preview') or R.Both.Contains('ERROR: ' + C[0] + ':'), C[0] + ' with --project: the engine answered with a document or its own error: ' + R.Both);
    if R.StdOut.Contains('"apply_cmd"') then
    begin
      Doc:= ParseDoc(R.StdOut);
      try
        Assert.IsTrue(Doc.GetValue<string>('apply_cmd').Contains('--project'), C[0] + ': apply_cmd carries --project');
      finally
        Doc.Free;
      end;
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210RefPrev2VerbsTest);

end.
