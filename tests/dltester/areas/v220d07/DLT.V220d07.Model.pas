unit DLT.V220d07.Model;

/// <summary>refactor-preview/1 for CREATED files, white box (2.2 D07): a created file is one all-'+' hunk from line 0
/// that applies to NO old lines and gives the written bytes; an existing (or twice-named) path refuses file-exists; the
/// JSON carries "created": true only for a created file; a binary .dfm previews as binary-dfm over its text form, the
/// applied text converting back to the very bytes; the IDE dialog parser shows a created file as one "(new)" row and
/// ignores keys it does not know; the project-file helpers register a .pas/.dfm pair (.dpr uses `{Form}`, .dproj
/// Form / FormType / DesignClass, Application.CreateForm after the original's line).</summary>
/// <remarks>No engine process, no build: the engine and plugin units are linked into DLTester. Category v220d07.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Preview unit, dialog model and project-file helpers, linked.</summary>
  [TestFixture]
  [Category('v220d07')]
  TDLV220d07ModelTest = class
  strict private
    FWork: string;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes it.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A created file: Created, one hunk 0,0 / 1,n, every line '+'; applied as created it gives the bytes. Control:
    /// applied as an ordinary file (old text = one empty line) it does not.</summary>
    [Test] procedure CreatedFileIsOneAllPlusHunk;
    /// <summary>An existing path, or the same path twice, refuses file-exists with files = [] and exit 2. Control: a fresh
    /// path previews.</summary>
    [Test] procedure CreatedExistingPathRefuses;
    /// <summary>JSON: "created": true on the created file only; a rewritten file has no "created" key.</summary>
    [Test] procedure JsonCreatedKeyOnlyWhenCreated;
    /// <summary>A binary .dfm (TPF0 and resource form) previews as binary-dfm over its text; the applied text converts back to
    /// the bytes; a rewrite shows the changed property line. Control: the same bytes in a .txt are not binary-dfm.</summary>
    [Test] procedure BinaryDfmPreviewsItsText;
    /// <summary>The dialog parser: "created": true -> Created and the caption '(new, +n)'; an unknown key is ignored; a file
    /// without the key keeps the old caption (control).</summary>
    [Test] procedure DialogParserShowsCreatedRow;
    /// <summary>The .dpr uses entry with `{Form}`, the .dproj reference with Form / FormType / DesignClass, and
    /// Application.CreateForm after the named original (or the last one); a .dpr without CreateForm returns False.</summary>
    [Test] procedure ProjectFilesRegisterAPair;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  DLT.Temp,
  DRagLint.Refactor.Preview,
  DRagLint.Refactor.ExtractInterface.Units,
  DragLint.Plugin.RefactorDialogModel;

const
  CRLF = #13#10;
  UNIT_TEXT = 'unit A;' + CRLF + 'end.' + CRLF;
  DFM_TEXT = 'object GnDm: TGnDm' + CRLF + '  Left = 1' + CRLF + 'end' + CRLF;

function DfmBytes(const pText: string; pResource: Boolean): TBytes;
begin
  var InS:= TStringStream.Create(pText, TEncoding.UTF8);
  var OutS:= TBytesStream.Create;
  try
    if pResource then ObjectTextToResource(InS, OutS) else ObjectTextToBinary(InS, OutS);
    Result:= Copy(OutS.Bytes, 0, OutS.Size);
  finally
    OutS.Free;
    InS.Free;
  end;
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

procedure TDLV220d07ModelTest.SetupFixture;
begin
  FWork:= TDLTemp.NewTestDir('V220d07', 'model');
end;

procedure TDLV220d07ModelTest.TearDownFixture;
begin
  if TDirectory.Exists(FWork) then TDirectory.Delete(FWork, True);
end;

procedure TDLV220d07ModelTest.CreatedFileIsOneAllPlusHunk;
var
  Applied: string;
begin
  var Bytes: TBytes:= TEncoding.ANSI.GetBytes(UNIT_TEXT);
  var P: TRefactorPreview:= TRefactorPreview.Make('v220d07', 'A', 'x --apply');
  PreviewAddCreate(P, TPath.Combine(FWork, 'A.pas'), Bytes);
  Assert.IsFalse(P.IsRefused, P.Refusal.Reason);
  Assert.AreEqual<Int64>(1, Length(P.Files), 'one file');
  var F: TPreviewFile:= P.Files[0];
  Assert.IsTrue(F.Created, 'created');
  Assert.AreEqual<string>('ansi', F.Encoding, 'encoding');
  Assert.AreEqual<string>('crlf', F.LineBreak, 'line_break');
  Assert.AreEqual<Int64>(1, Length(F.Hunks), 'one hunk');
  Assert.AreEqual(0, F.Hunks[0].OldStart, 'old_start');
  Assert.AreEqual(0, F.Hunks[0].OldLines, 'old_lines');
  Assert.AreEqual(1, F.Hunks[0].NewStart, 'new_start');
  Assert.AreEqual(3, F.Hunks[0].NewLines, 'new_lines');
  Assert.AreEqual<string>('+unit A;'#10'+end.'#10'+', F.Hunks[0].Text, 'every line +');
  Assert.IsTrue(TryApplyPreviewHunks('', F.Hunks, F.LineBreak, Applied, True), 'applies as created');
  Assert.AreEqual<string>(UNIT_TEXT, Applied, 'the applied text');
  Assert.IsTrue(SameBytes(TEncoding.ANSI.GetBytes(Applied), Bytes), 'preview = apply, byte for byte');
  Assert.IsFalse(TFile.Exists(TPath.Combine(FWork, 'A.pas')), 'the preview wrote nothing');
  { control: the flag matters -- an empty OLD text is one empty line, so the same hunk gives one break too many }
  Assert.IsTrue(TryApplyPreviewHunks('', F.Hunks, F.LineBreak, Applied), 'applies as an ordinary file');
  Assert.AreNotEqual<string>(UNIT_TEXT, Applied, 'without the created flag the text differs');
end;

procedure TDLV220d07ModelTest.CreatedExistingPathRefuses;
begin
  var Existing:= TPath.Combine(FWork, 'Exists.pas');
  TFile.WriteAllText(Existing, UNIT_TEXT, TEncoding.ANSI);
  var P: TRefactorPreview:= TRefactorPreview.Make('v220d07', 'A', 'x --apply');
  PreviewAddCreate(P, Existing, TEncoding.ANSI.GetBytes(UNIT_TEXT));
  Assert.IsTrue(P.IsRefused, 'an existing path is refused');
  Assert.AreEqual<string>(PREVIEW_REFUSE_FILE_EXISTS, P.Refusal.Code, 'code');
  Assert.AreEqual<Int64>(0, Length(P.Files), 'files = []');
  Assert.AreEqual(PREVIEW_EXIT_REFUSED, P.ExitCode, 'exit 2');
  { twice the same new path }
  var Twice: TRefactorPreview:= TRefactorPreview.Make('v220d07', 'A', 'x --apply');
  var Fresh:= TPath.Combine(FWork, 'Fresh.pas');
  PreviewAddCreate(Twice, Fresh, TEncoding.ANSI.GetBytes(UNIT_TEXT));
  Assert.IsFalse(Twice.IsRefused, 'control: a fresh path previews');
  Assert.AreEqual<Int64>(1, Length(Twice.Files), 'control: one file');
  PreviewAddCreate(Twice, Fresh, TEncoding.ANSI.GetBytes(UNIT_TEXT));
  Assert.IsTrue(Twice.IsRefused, 'the same new path twice is refused');
  Assert.AreEqual<string>(PREVIEW_REFUSE_FILE_EXISTS, Twice.Refusal.Code, 'code (twice)');
  Assert.AreEqual<Int64>(0, Length(Twice.Files), 'files = [] (twice)');
end;

procedure TDLV220d07ModelTest.JsonCreatedKeyOnlyWhenCreated;
begin
  var Old:= TPath.Combine(FWork, 'Old.pas');
  TFile.WriteAllText(Old, UNIT_TEXT, TEncoding.ANSI);
  var P: TRefactorPreview:= TRefactorPreview.Make('v220d07', 'A', 'x --apply');
  PreviewAddCreate(P, TPath.Combine(FWork, 'New.pas'), TEncoding.ANSI.GetBytes(UNIT_TEXT));
  PreviewAddRewrite(P, Old, TEncoding.ANSI.GetBytes('unit A;' + CRLF + 'uses New;' + CRLF + 'end.' + CRLF));
  var Raw: string:= P.ToJson;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Raw);
  try
    Assert.AreEqual<string>(REFACTOR_PREVIEW_SCHEMA, J.GetValue<string>('schema'), 'the schema id is unchanged');
    var Files: TJSONArray:= J.GetValue<TJSONArray>('files');
    Assert.AreEqual(2, Files.Count, Raw);
    Assert.IsTrue(Files.Items[0].GetValue<Boolean>('created'), 'the new file: created true');
    Assert.IsNull(TJSONObject(Files.Items[1]).GetValue('created'), 'the rewritten file: no created key');
    Assert.IsNull(J.FindValue('refused'), 'not refused');
  finally
    J.Free;
  end;
end;

procedure TDLV220d07ModelTest.BinaryDfmPreviewsItsText;
var
  Applied: string;
begin
  for var Resource: Boolean in [False, True] do
  begin
    var Bytes: TBytes:= DfmBytes(DFM_TEXT, Resource);
    var Tag: string:= if Resource then 'resource' else 'TPF0';
    var P: TRefactorPreview:= TRefactorPreview.Make('v220d07', 'GnDm', 'x --apply');
    PreviewAddCreate(P, TPath.Combine(FWork, 'New' + Tag + '.dfm'), Bytes);
    Assert.IsFalse(P.IsRefused, P.Refusal.Reason);
    var F: TPreviewFile:= P.Files[0];
    Assert.AreEqual<string>(PREVIEW_ENCODING_BINARY_DFM, F.Encoding, 'encoding ' + Tag);
    Assert.AreEqual<string>('+object GnDm: TGnDm'#10'+  Left = 1'#10'+end'#10'+', F.Hunks[0].Text, 'the text form ' + Tag);
    Assert.IsTrue(TryApplyPreviewHunks('', F.Hunks, F.LineBreak, Applied, True), 'applies ' + Tag);
    Assert.IsTrue(SameBytes(DfmBytes(Applied, Resource), Bytes), 'the applied text converts back to the bytes ' + Tag);
    { a rewrite of an existing binary .dfm }
    var Old:= TPath.Combine(FWork, 'Old' + Tag + '.dfm');
    TFile.WriteAllBytes(Old, Bytes);
    var R: TRefactorPreview:= TRefactorPreview.Make('v220d07', 'GnDm', 'x --apply');
    PreviewAddRewrite(R, Old, DfmBytes(DFM_TEXT.Replace('Left = 1', 'Left = 2'), Resource));
    Assert.AreEqual<Int64>(1, Length(R.Files), 'rewrite ' + Tag);
    Assert.AreEqual<string>(PREVIEW_ENCODING_BINARY_DFM, R.Files[0].Encoding, 'rewrite encoding ' + Tag);
    Assert.IsTrue(R.Files[0].Hunks[0].Text.Contains('-  Left = 1'#10'+  Left = 2'), R.Files[0].Hunks[0].Text);
  end;
  { control: the TPF0 bytes in a .txt are not a .dfm }
  var T: TRefactorPreview:= TRefactorPreview.Make('v220d07', 'GnDm', 'x --apply');
  PreviewAddCreate(T, TPath.Combine(FWork, 'NotDfm.txt'), DfmBytes(DFM_TEXT, False));
  Assert.AreNotEqual<string>(PREVIEW_ENCODING_BINARY_DFM, T.Files[0].Encoding, 'a .txt is never binary-dfm');
end;

procedure TDLV220d07ModelTest.DialogParserShowsCreatedRow;
const
  DOC =
    '{"schema": "refactor-preview/1", "verb": "v", "target": "t", "future_key": {"x": 1},' +
    ' "files": [' +
    '  {"path": "C:\\p\\GnDm.pas", "created": true, "future_file_key": 7, "encoding": "ansi", "line_break": "crlf",' +
    '   "hunks": [{"old_start": 0, "old_lines": 0, "new_start": 1, "new_lines": 3, "text": "+unit GnDm;\n+end.\n+"}]},' +
    '  {"path": "C:\\p\\Gn.dpr", "encoding": "ansi", "line_break": "crlf",' +
    '   "hunks": [{"old_start": 2, "old_lines": 1, "new_start": 2, "new_lines": 2, "text": " uses\n+  GnDm in ''GnDm.pas'',"}]}],' +
    ' "apply_cmd": "x --apply"}';
begin
  var D: TRefactorPreviewDoc:= ParseRefactorPreview(DOC);
  Assert.IsTrue(D.Valid, D.ParseError);
  Assert.AreEqual<Int64>(2, Length(D.Files), 'two files');
  Assert.IsTrue(D.Files[0].Created, 'the created file');
  Assert.AreEqual<string>('GnDm.pas  (new, +3)', PreviewFileCaption(D.Files[0]), 'the (new) row');
  Assert.IsFalse(D.Files[1].Created, 'control: no key, not created');
  Assert.AreEqual<string>('Gn.dpr  (1 hunk(s), +1 -0)', PreviewFileCaption(D.Files[1]), 'control: the old caption');
  Assert.AreEqual<string>('2 file(s), 2 change(s). Check them, then Apply.', PreviewBanner(D, 0), 'banner');
end;

procedure TDLV220d07ModelTest.ProjectFilesRegisterAPair;
const
  DPR = 'program Gn;' + CRLF + 'uses' + CRLF + '  Vcl.Forms,' + CRLF + '  DmOrig in ''DmOrig.pas'' {DmOrig: TDataModule},' + CRLF +
    '  Main in ''Main.pas'' {Form1};' + CRLF + 'begin' + CRLF + '  Application.Initialize;' + CRLF +
    '  Application.CreateForm(TDmOrig, DmOrig);' + CRLF + '  Application.CreateForm(TForm1, Form1);' + CRLF +
    '  Application.Run;' + CRLF + 'end.' + CRLF;
  DPROJ = '<Project>' + CRLF + '    <ItemGroup>' + CRLF + '        <DCCReference Include="Main.pas"/>' + CRLF +
    '    </ItemGroup>' + CRLF + '</Project>' + CRLF;
var
  Text: string;
begin
  Assert.IsTrue(AddToDprUses(DPR, 'DmNew', 'DmNew.pas', CRLF, Text, 'DmNew'), 'uses');
  Assert.IsTrue(Text.Contains('{DmOrig: TDataModule},' + CRLF + '  DmNew in ''DmNew.pas'' {DmNew},' + CRLF + '  Main in'), Text);
  Assert.IsTrue(AddDprojReference(DPROJ, 'DmNew.pas', CRLF, Text, 'DmNew', 'TDataModule'), 'dproj');
  Assert.IsTrue(Text.Contains('<DCCReference Include="Main.pas"/>' + CRLF +
    '        <DCCReference Include="DmNew.pas">' + CRLF + '            <Form>DmNew</Form>' + CRLF +
    '            <FormType>dfm</FormType>' + CRLF + '            <DesignClass>TDataModule</DesignClass>' + CRLF +
    '        </DCCReference>' + CRLF + '    </ItemGroup>'), Text);
  Assert.IsTrue(AddDprojReference(DPROJ, 'Plain.pas', CRLF, Text), 'control: plain');
  Assert.IsTrue(Text.Contains('<DCCReference Include="Plain.pas"/>'), 'control: a plain unit stays self-closed');
  Assert.IsTrue(AddDprCreateForm(DPR, 'TDmNew', 'DmNew', 'DmOrig', CRLF, Text), 'create after the original');
  Assert.IsTrue(Text.Contains('CreateForm(TDmOrig, DmOrig);' + CRLF + '  Application.CreateForm(TDmNew, DmNew);' + CRLF +
    '  Application.CreateForm(TForm1, Form1);'), Text);
  Assert.IsTrue(AddDprCreateForm(DPR, 'TDmNew', 'DmNew', '', CRLF, Text), 'create after the last');
  Assert.IsTrue(Text.Contains('CreateForm(TForm1, Form1);' + CRLF + '  Application.CreateForm(TDmNew, DmNew);' + CRLF +
    '  Application.Run;'), Text);
  Assert.IsTrue(AddDprCreateForm(DPR, 'TDmOrig', 'DmOrig', '', CRLF, Text), 'listed already');
  Assert.AreEqual<string>(DPR, Text, 'listed already: unchanged');
  Assert.IsFalse(AddDprCreateForm('program C;' + CRLF + 'begin' + CRLF + 'end.' + CRLF, 'TDmNew', 'DmNew', '', CRLF, Text),
    'no CreateForm line: False');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220d07ModelTest);

end.
