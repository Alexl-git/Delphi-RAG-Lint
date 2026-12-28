unit DLT.V280FontRepl28.Replace;

/// <summary>2.8 FONTREPL28: `font-replace` shows and writes the replacement of one font in a project: text and binary forms, code,
/// constants, inherited forms and frames; what it cannot decide; and that it writes every file or none.</summary>
/// <remarks>Category v280fontrepl28. Needs no index. Each test has its own copy of the sample project.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>Verb-level tests of font-replace.</summary>
  [TestFixture]
  [Category('v280fontrepl28')]
  TDLV280FontReplaceTest = class
  strict private
    FWork: string;
    FProject: string;
    FPlan: TJSONObject;
    function PathOf(const pFile: string): string;
    function Run(const pArgs: TArray<string>; pExit: Integer = 0): string;
    procedure ReadPlan(const pArgs: TArray<string>; pExit: Integer = 0);
    function Change(const pId: string): TJSONObject;
    function Listed(const pId, pList, pText: string): Boolean;
    function Undecided(const pFile: string; pLine: Integer): Integer;
    function Snapshot: string;
    procedure WriteSelection(const pPlan: string; const pIds: TArray<string>);
  public
    /// <summary>Writes the sample project.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Without --apply no byte changes; the text says so, that sizes stay, and shows path:line, old and new.</summary>
    [Test] procedure PreviewWritesNothing;
    /// <summary>A cp1252 form keeps its bytes outside the value, also when the value starts on the next line and is joined.</summary>
    [Test] procedure TextFormKeepsOtherBytes;
    /// <summary>A form with LF line ends keeps them.</summary>
    [Test] procedure LineEndsStay;
    /// <summary>A UTF-8 unit with a byte order mark keeps it, and the literal behind a character above 127 is the one that changes.</summary>
    [Test] procedure Utf8UnitStays;
    /// <summary>A binary form stays binary with a right resource size, and only the font line of its text form differs.</summary>
    [Test] procedure BinaryFormStaysBinary;
    /// <summary>A binary form the RTL would write with other bytes is changed all the same, its other bytes untouched.</summary>
    [Test] procedure OldBinaryFormIsChanged;
    /// <summary>Changed binary forms load into a real form, with the new font on the right label.</summary>
    [Test] procedure ChangedBinaryFormLoads;
    /// <summary>An inherited form that sets nothing is named and not edited; one with a font of its own keeps it; the form below
    /// that one is not said to take the new font.</summary>
    [Test] procedure InheritedForms;
    /// <summary>A frame on a form takes the font; the one that sets its own is named.</summary>
    [Test] procedure Frames;
    /// <summary>A constant is changed at its declaration and lists the assignments that use it.</summary>
    [Test] procedure ConstantWithUsers;
    /// <summary>A constant that is also used elsewhere is held back, and changed when its id is chosen.</summary>
    [Test] procedure ConstantUsedElsewhereIsHeldBack;
    /// <summary>Computed and copied fonts, an argument, a joined constant and a caption are listed as not decided and stay.</summary>
    [Test] procedure CannotDecide;
    /// <summary>A comment that holds the name is neither changed nor listed.</summary>
    [Test] procedure CommentStays;
    /// <summary>--size-map changes the height of the named size only; a descendant that sets only the name is told apart.</summary>
    [Test] procedure SizeMap;
    /// <summary>--select changes exactly the chosen place; ids of another plan and unknown ids write nothing and exit 2.</summary>
    [Test] procedure Selection;
    /// <summary>One file held by another program: it is named, exit 2, and no other file is written.</summary>
    [Test] procedure HeldFileStopsAll;
    /// <summary>A read-only file is named the same way.</summary>
    [Test] procedure ReadOnlyFileStopsAll;
    /// <summary>A damaged binary form is named and gives exit code 2, and the other forms are changed.</summary>
    [Test] procedure DamagedFormIsNamed;
    /// <summary>A charset the new font lacks is a warning; one it has is not.</summary>
    [Test] procedure CharsetWarning;
    /// <summary>A character without a glyph is a warning that names it; ordinary text is none; a font that is not installed gives a
    /// note and no proof.</summary>
    [Test] procedure GlyphWarning;
    /// <summary>A caption that no longer fits its button is a warning; with a narrower font it is none.</summary>
    [Test] procedure ClippedText;
    /// <summary>Another spelling stays and is noted; --include-alike changes it.</summary>
    [Test] procedure AlikeSpelling;
    /// <summary>--preview-json is a refactor-preview/1 document whose hunks change the font lines only.</summary>
    [Test] procedure PreviewJson;
    /// <summary>A font name with an apostrophe and one above 127 are written as 7-bit literals that read back.</summary>
    [Test] procedure SpecialNames;
    /// <summary>--html is a 7-bit page with a box per place, ticked unless held back; it never writes.</summary>
    [Test] procedure Page;
    /// <summary>Usage errors exit 2, an unknown flag 3.</summary>
    [Test] procedure UsageErrors;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.StrUtils,
  Vcl.Forms,
  Vcl.StdCtrls,
  DLT.Engine,
  DLT.WorkDir,
  DLT.V280FontRepl28.Sample;

const
  OLD_FONT = 'Arial';
  NEW_FONT = 'Segoe UI';
  EXIT_REFUSED = 2;
  EXIT_FLAG = 3;
  { lines of the sample }
  COMPUTED_LINE = 20;
  COPIED_LINE = 21;
  COMMENT_LINE = 23;
  CAPTION_LINE = 18;
  LOOSE_DFM = 'object Loose: TLoose'#13#10'  Width = 100'#13#10'  Height = 100'#13#10'  Caption = %s'#13#10'  Font.Name = ''ARIAL'''#13#10'end'#13#10;

function LabelIn(pForm: TForm; const pName: string): TLabel;
begin
  for var I:= 0 to pForm.ComponentCount - 1 do
    if SameText(pForm.Components[I].Name, pName) then
      Exit(pForm.Components[I] as TLabel);
  raise EComponentError.Create('not loaded: ' + pName);
end;

{ The header field before the form is the number of bytes that follow. The RTL does not look at it, the resource linker does. }
procedure CheckResourceSize(const pPath: string);
begin
  var Bytes:= TFile.ReadAllBytes(pPath);
  var Start:= TEncoding.ANSI.GetString(Bytes).IndexOf('TPF0');
  Assert.AreEqual<Integer>(Length(Bytes) - Start, PInteger(@Bytes[Start - SizeOf(Integer)])^, 'the size in the resource header of ' + pPath);
end;

function CountOf(const pText, pPart: string): Integer;
begin
  Result:= (Length(pText) - Length(pText.Replace(pPart, ''))) div Length(pPart);
end;

procedure TDLV280FontReplaceTest.Setup;
begin
  FWork:= TDLWorkDir.New('v280-fontrepl28');
  FProject:= TFontReplSample.WriteTo(FWork);
end;

procedure TDLV280FontReplaceTest.TearDown;
begin
  FreeAndNil(FPlan);
  TDLWorkDir.Drop(FWork);
end;

function TDLV280FontReplaceTest.PathOf(const pFile: string): string;
begin
  Result:= TPath.Combine(FWork, pFile);
end;

function TDLV280FontReplaceTest.Run(const pArgs: TArray<string>; pExit: Integer): string;
begin
  var Args: TArray<string>:= ['font-replace', '--project', FProject];
  Args:= Args + pArgs;
  var R:= TDLEngine.Run(Args, FWork);
  Assert.AreEqual(pExit, R.ExitCode, 'exit code: ' + R.Both);
  Result:= R.StdOut;
end;

procedure TDLV280FontReplaceTest.ReadPlan(const pArgs: TArray<string>; pExit: Integer);
begin
  FreeAndNil(FPlan);
  var Text:= Run(['--from', OLD_FONT, '--json'] + pArgs, pExit);
  FPlan:= TJSONObject.ParseJSONValue(Text) as TJSONObject;
  Assert.IsNotNull(FPlan, 'no JSON: ' + Text);
end;

function TDLV280FontReplaceTest.Change(const pId: string): TJSONObject;
begin
  Result:= nil;
  for var Item in FPlan.GetValue<TJSONArray>('changes') do
    if SameText(Item.GetValue<string>('id'), pId) then
      Exit(TJSONObject(Item));
  Assert.Fail('no change ' + pId + ' in ' + FPlan.ToJSON);
end;

function TDLV280FontReplaceTest.Listed(const pId, pList, pText: string): Boolean;
begin
  Result:= Change(pId).GetValue<TJSONArray>(pList).ToJSON.Contains(pText);
end;

function TDLV280FontReplaceTest.Undecided(const pFile: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var Item in FPlan.GetValue<TJSONArray>('undecided') do
    if SameText(ExtractFileName(Item.GetValue<string>('file')), pFile) and (Item.GetValue<Integer>('line') = pLine) then
      Inc(Result);
end;

{ the name and content of every file of the folder }
function TDLV280FontReplaceTest.Snapshot: string;
begin
  Result:= '';
  for var Path in TDirectory.GetFiles(FWork) do
    Result:= Result + ExtractFileName(Path) + ' ' + THashMD5.GetHashStringFromFile(Path) + sLineBreak;
end;

procedure TDLV280FontReplaceTest.WriteSelection(const pPlan: string; const pIds: TArray<string>);
begin
  TDLWorkDir.WriteAsciiCrlf(PathOf('chosen.txt'), '# plan ' + pPlan + #13#10 + string.Join(#13#10, pIds) + #13#10);
end;

procedure TDLV280FontReplaceTest.PreviewWritesNothing;
begin
  var Before:= Snapshot;
  var Text:= Run(['--from', OLD_FONT, '--to', NEW_FONT]);
  Assert.AreEqual(Before, Snapshot, 'a preview changed a file');
  Assert.Contains(Text, 'preview: nothing written');
  Assert.Contains(Text, 'size: unchanged');
  Assert.Contains(Text, PathOf('FrBase.dfm') + ':7');
  Assert.Contains(Text, '''Arial'' -> ''Segoe UI''');
end;

procedure TDLV280FontReplaceTest.TextFormKeepsOtherBytes;
begin
  var Old:= TFontReplSample.FormText(PathOf('FrBase.dfm'));
  Run(['--from', OLD_FONT, '--to', NEW_FONT, '--apply']);
  var Expected:= Old.Replace('  Font.Name = ''Arial'''#13#10, '  Font.Name = ''Segoe UI'''#13#10)
    .Replace('''Ar'' +'#13#10'        ''ial''', '''Segoe UI''');
  Assert.AreNotEqual(Old, Expected);
  Assert.AreEqual(Expected, TFontReplSample.FormText(PathOf('FrBase.dfm')));
  Assert.AreEqual<Byte>($E9, TFile.ReadAllBytes(PathOf('FrBase.dfm'))[Expected.IndexOf('Caf') + 3], 'the cp1252 byte');
end;

procedure TDLV280FontReplaceTest.LineEndsStay;
begin
  var Old:= TFontReplSample.FormText(PathOf('FaPart.dfm'));
  Run(['--from', OLD_FONT, '--to', NEW_FONT, '--apply']);
  Assert.AreEqual(Old.Replace('Arial', NEW_FONT), TFontReplSample.FormText(PathOf('FaPart.dfm')));
end;

procedure TDLV280FontReplaceTest.Utf8UnitStays;
begin
  var Path:= PathOf('FontTools.pas');
  var Old:= TFile.ReadAllText(Path, TEncoding.UTF8);
  Run(['--from', OLD_FONT, '--to', NEW_FONT, '--apply']);
  var Bytes:= TFile.ReadAllBytes(Path);
  Assert.AreEqual<Byte>($EF, Bytes[0], 'the byte order mark');
  Assert.AreEqual<Byte>(Ord('u'), Bytes[3], 'one byte order mark, not two');
  Assert.AreEqual(Old.Replace('.Font.Name := ''Arial''', '.Font.Name := ''Segoe UI'''), TFile.ReadAllText(Path, TEncoding.UTF8));
end;

procedure TDLV280FontReplaceTest.BinaryFormStaysBinary;
begin
  var Path:= PathOf('FrBin.dfm');
  var Old:= TFontReplSample.FormText(Path);
  var OldSize:= TFile.GetSize(Path);
  Run(['--from', OLD_FONT, '--to', NEW_FONT, '--apply']);
  Assert.AreEqual<Byte>($FF, TFile.ReadAllBytes(Path)[0], 'the resource header');
  Assert.AreEqual<Int64>(OldSize + Length(NEW_FONT) - Length(OLD_FONT), TFile.GetSize(Path));
  CheckResourceSize(Path);
  Assert.AreEqual(Old.Replace(' = ''Arial''', ' = ''Segoe UI'''), TFontReplSample.FormText(Path));
end;

procedure TDLV280FontReplaceTest.OldBinaryFormIsChanged;
begin
  var Path:= PathOf('FrOld.dfm');
  var Old:= TFile.ReadAllBytes(Path);
  Run(['--from', OLD_FONT, '--to', NEW_FONT, '--apply']);
  var Now:= TFile.ReadAllBytes(Path);
  CheckResourceSize(Path);
  var Head:= TEncoding.ANSI.GetString(Old).LastIndexOf(#6#5'Arial');
  var Tail:= Head + Length(#6#5'Arial');
  var SizeAt:= TEncoding.ANSI.GetString(Old).IndexOf('TPF0') - 4;
  Assert.AreEqual(TEncoding.ANSI.GetString(Old, 0, SizeAt), TEncoding.ANSI.GetString(Now, 0, SizeAt));
  Assert.AreEqual(TEncoding.ANSI.GetString(Old, SizeAt + 4, Head - SizeAt - 4) + #6#8'Segoe UI' + TEncoding.ANSI.GetString(Old, Tail, Length(Old) - Tail),
    TEncoding.ANSI.GetString(Now, SizeAt + 4, Length(Now) - SizeAt - 4));
end;

procedure TDLV280FontReplaceTest.ChangedBinaryFormLoads;
begin
  Run(['--from', OLD_FONT, '--to', NEW_FONT, '--apply']);
  RegisterClasses([TLabel]);
  for var FileName in ['FrBin.dfm', 'FrOld.dfm'] do
  begin
    var Form:= TForm.CreateNew(nil);
    var Source:= TFileStream.Create(PathOf(FileName), fmOpenRead or fmShareDenyWrite);
    try
      Source.ReadComponentRes(Form);
      Assert.AreEqual('Courier New', LabelIn(Form, 'LabelA').Font.Name, FileName);
      Assert.AreEqual(NEW_FONT, LabelIn(Form, 'LabelB').Font.Name, FileName);
      Assert.AreEqual(-11, LabelIn(Form, 'LabelB').Font.Height, FileName);
    finally
      Source.Free;
      Form.Free;
    end;
  end;
end;

procedure TDLV280FontReplaceTest.InheritedForms;
begin
  var Child:= THashMD5.GetHashStringFromFile(PathOf('FrChild.dfm'));
  var Grand:= THashMD5.GetHashStringFromFile(PathOf('FrGrand.dfm'));
  ReadPlan(['--to', NEW_FONT, '--apply']);
  Assert.IsTrue(Listed('FrBase.dfm|BaseForm.Font', 'takes', 'FrChild.dfm ChildForm'));
  Assert.IsTrue(Listed('FrBase.dfm|BaseForm.Font', 'takes', 'FrGrand.dfm GrandForm'));
  Assert.IsTrue(Listed('FrBase.dfm|PanelTop.LabelTitle.Font', 'overrides', 'FrChild.dfm LabelTitle sets ''Verdana'' itself (line 5)'));
  Assert.IsFalse(Listed('FrBase.dfm|PanelTop.LabelTitle.Font', 'takes', 'FrGrand'), 'the form below takes Verdana');
  Assert.AreEqual(Child, THashMD5.GetHashStringFromFile(PathOf('FrChild.dfm')));
  Assert.AreEqual(Grand, THashMD5.GetHashStringFromFile(PathOf('FrGrand.dfm')));
end;

procedure TDLV280FontReplaceTest.Frames;
begin
  ReadPlan(['--to', NEW_FONT]);
  Assert.IsTrue(Listed('FaPart.dfm|LabelPart.Font', 'takes', 'FrHost.dfm PartOne.LabelPart'));
  Assert.IsTrue(Listed('FaPart.dfm|LabelPart.Font', 'overrides', 'FrHost.dfm PartTwo.LabelPart sets ''Tahoma'' itself (line 12)'));
end;

procedure TDLV280FontReplaceTest.ConstantWithUsers;
begin
  ReadPlan(['--to', NEW_FONT, '--apply']);
  Assert.AreEqual(4, Change('FontNames.pas|const cTitleFont').GetValue<Integer>('line'));
  Assert.IsTrue(Listed('FontNames.pas|const cTitleFont', 'takes', 'LabelTitle.Font'));
  Assert.Contains(TFile.ReadAllText(PathOf('FontNames.pas')), 'cTitleFont = ''Segoe UI'';');
  Assert.Contains(TFile.ReadAllText(PathOf('FrBase.pas')), 'LabelTitle.Font.Name := cTitleFont;');
end;

procedure TDLV280FontReplaceTest.ConstantUsedElsewhereIsHeldBack;
begin
  ReadPlan(['--to', NEW_FONT]);
  Assert.IsFalse(Change('FontNames.pas|const cSharedFont').GetValue<Boolean>('chosen'));
  Assert.Contains(Change('FontNames.pas|const cSharedFont').GetValue<string>('held_back'), 'FontTools.pas:9');
  WriteSelection(FPlan.GetValue<string>('plan'), ['FontNames.pas|const cSharedFont']);
  Run(['--from', OLD_FONT, '--to', NEW_FONT, '--select', PathOf('chosen.txt'), '--apply']);
  var Text:= TFile.ReadAllText(PathOf('FontNames.pas'));
  Assert.Contains(Text, 'cSharedFont = ''Segoe UI'';');
  Assert.Contains(Text, 'cTitleFont = ''Arial'';');
end;

procedure TDLV280FontReplaceTest.CannotDecide;
begin
  ReadPlan(['--to', NEW_FONT, '--apply']);
  Assert.AreEqual(2, Undecided('FrBase.pas', COMPUTED_LINE), 'a computed name, and the text in its argument');
  Assert.AreEqual(1, Undecided('FrBase.pas', COPIED_LINE), 'a copied font');
  Assert.AreEqual(1, Undecided('FontNames.pas', 6), 'a constant that is joined with something');
  Assert.AreEqual(1, Undecided('FrBase.dfm', CAPTION_LINE), 'a caption');
  Assert.AreEqual(5, FPlan.GetValue<TJSONArray>('undecided').Count);
  Assert.Contains(TFile.ReadAllText(PathOf('FrBase.pas')), 'BestFont(''Arial'')');
  Assert.Contains(TFontReplSample.FormText(PathOf('FrBase.dfm')), 'Caption = ''Arial''');
  Assert.Contains(TFile.ReadAllText(PathOf('FontNames.pas')), 'cPrefix = ''Arial'';');
end;

procedure TDLV280FontReplaceTest.CommentStays;
begin
  ReadPlan(['--to', NEW_FONT, '--apply']);
  Assert.Contains(TFile.ReadAllText(PathOf('FrBase.pas')), '{ LabelOwn.Font.Name := ''Arial''; }');
  Assert.AreEqual(0, Undecided('FrBase.pas', COMMENT_LINE));
end;

procedure TDLV280FontReplaceTest.SizeMap;
begin
  ReadPlan(['--to', NEW_FONT, '--size-map', '8=9', '--apply']);
  Assert.AreEqual('9', Change('FrBase.dfm|BaseForm.Font').GetValue<string>('new_size'));
  Assert.AreEqual('', Change('FrBase.dfm|PanelTop.LabelTitle.Font').GetValue<string>('new_size'));
  var Text:= TFontReplSample.FormText(PathOf('FrBase.dfm'));
  Assert.Contains(Text, '  Font.Height = -12'#13#10'  Font.Name = ''Segoe UI''');
  Assert.Contains(Text, 'Font.Height = -19');
  Assert.Contains(Text, 'Font.Height = -11'#13#10'      Font.Name = ''Courier New''', 'the size of another font');
  Assert.AreEqual(1, CountOf(TFontReplSample.FormText(PathOf('FrOld.dfm')), 'Font.Height = -12'));
  Assert.IsTrue(Listed('FaPart.dfm|LabelPart.Font', 'overrides', 'takes the new size'));
end;

procedure TDLV280FontReplaceTest.Selection;
begin
  ReadPlan(['--to', NEW_FONT]);
  var PlanId:= FPlan.GetValue<string>('plan');
  WriteSelection(PlanId, ['FrBin.dfm|NoSuch.Font']);
  var Before:= Snapshot;
  ReadPlan(['--to', NEW_FONT, '--select', PathOf('chosen.txt'), '--apply'], EXIT_REFUSED);
  Assert.AreEqual(Before, Snapshot, 'an unknown id');
  WriteSelection(PlanId, ['FrBin.dfm|LabelB.Font']);
  ReadPlan(['--to', NEW_FONT, '--select', PathOf('chosen.txt'), '--apply']);
  Assert.AreEqual(1, FPlan.GetValue<Integer>('files'));
  Assert.Contains(TFontReplSample.FormText(PathOf('FrBin.dfm')), NEW_FONT);
  Assert.DoesNotContain(TFontReplSample.FormText(PathOf('FrOld.dfm')), NEW_FONT);
  Before:= Snapshot;
  ReadPlan(['--to', NEW_FONT, '--select', PathOf('chosen.txt'), '--apply'], EXIT_REFUSED);
  Assert.AreEqual(Before, Snapshot, 'a plan from before the change');
end;

procedure TDLV280FontReplaceTest.HeldFileStopsAll;
begin
  for var Share in [fmShareExclusive, fmShareDenyNone] do
  begin
    var Before:= Snapshot;
    var Holder:= TFileStream.Create(PathOf('FrOld.dfm'), fmOpenRead or Share);
    try
      ReadPlan(['--to', NEW_FONT, '--apply'], EXIT_REFUSED);
    finally
      Holder.Free;
    end;
    Assert.Contains(FPlan.GetValue<TJSONArray>('held_files').ToJSON, 'FrOld.dfm');
    Assert.AreEqual(Before, Snapshot);
  end;
end;

procedure TDLV280FontReplaceTest.ReadOnlyFileStopsAll;
begin
  var Before:= Snapshot;
  TFile.SetAttributes(PathOf('FrBin.dfm'), [TFileAttribute.faReadOnly]);
  try
    ReadPlan(['--to', NEW_FONT, '--apply'], EXIT_REFUSED);
  finally
    TFile.SetAttributes(PathOf('FrBin.dfm'), [TFileAttribute.faNormal]);
  end;
  Assert.Contains(FPlan.GetValue<TJSONArray>('held_files').ToJSON, 'FrBin.dfm');
  Assert.AreEqual(Before, Snapshot);
end;

procedure TDLV280FontReplaceTest.DamagedFormIsNamed;
begin
  var Bytes:= TFile.ReadAllBytes(PathOf('FrOld.dfm'));
  TFile.WriteAllBytes(PathOf('FrOld.dfm'), Copy(Bytes, 0, Length(Bytes) div 2));
  ReadPlan(['--to', NEW_FONT, '--apply'], {pExit=} 2);
  Assert.Contains(FPlan.GetValue<TJSONArray>('unread').ToJSON, 'FrOld.dfm');
  Assert.AreEqual<Integer>(0, FPlan.GetValue<TJSONArray>('held_files').Count, 'no other program holds it');
  Assert.Contains(TFontReplSample.FormText(PathOf('FrBin.dfm')), NEW_FONT);
end;

procedure TDLV280FontReplaceTest.CharsetWarning;
begin
  ReadPlan(['--to', 'Courier New']);
  Assert.IsTrue(Listed('FrBase.dfm|PanelTop.LabelTitle.Font', 'warnings', 'does not have SYMBOL_CHARSET'));
  ReadPlan(['--to', 'Wingdings']);
  Assert.IsFalse(Listed('FrBase.dfm|PanelTop.LabelTitle.Font', 'warnings', 'does not have SYMBOL_CHARSET'));
end;

procedure TDLV280FontReplaceTest.GlyphWarning;
begin
  { FrBin: a caption with U+4E2D, which Courier New does not have }
  TDLWorkDir.WriteAsciiCrlf(PathOf('FrBin.dfm'), TFontReplSample.FormText(PathOf('FrBin.dfm'))
    .Replace('Font.Height = -11'#13#10'    Font.Name = ''Arial''', 'Caption = ''ab''#20013'#13#10'    Font.Height = -11'#13#10'    Font.Name = ''Arial'''));
  ReadPlan(['--to', 'Courier New']);
  var Warnings:= Change('FrBin.dfm|LabelB.Font').GetValue<TJSONArray>('warnings');
  Assert.AreEqual(1, Warnings.Count);
  Assert.Contains(Warnings[0].Value, #$4E2D);
  Assert.AreEqual(0, Change('FrOld.dfm|LabelB.Font').GetValue<TJSONArray>('warnings').Count);
  ReadPlan(['--to', 'Zz Sample Nowhere']);
  Assert.AreEqual(0, Change('FrBin.dfm|LabelB.Font').GetValue<TJSONArray>('warnings').Count);
  Assert.Contains(FPlan.GetValue<TJSONArray>('notes').ToJSON, 'not installed on this machine');
end;

procedure TDLV280FontReplaceTest.ClippedText;
begin
  Assert.Contains(Run(['--from', 'Arial Narrow', '--to', 'Verdana']), 'text may be cut');
  Assert.DoesNotContain(Run(['--from', 'Arial Narrow', '--to', 'Arial Narrow Zz']), 'text may be cut');
end;

procedure TDLV280FontReplaceTest.AlikeSpelling;
begin
  TDLWorkDir.WriteAsciiCrlf(PathOf('FrGrand.dfm'), Format(LOOSE_DFM, ['''x''']));
  ReadPlan(['--to', NEW_FONT]);
  Assert.Contains(FPlan.GetValue<TJSONArray>('notes').ToJSON, '--include-alike');
  Assert.IsFalse(FPlan.GetValue<TJSONArray>('changes').ToJSON.Contains('FrGrand.dfm|Loose.Font'));
  ReadPlan(['--to', NEW_FONT, '--include-alike', '--apply']);
  Assert.AreEqual('ARIAL', Change('FrGrand.dfm|Loose.Font').GetValue<string>('old'));
  Assert.Contains(TFontReplSample.FormText(PathOf('FrGrand.dfm')), 'Font.Name = ''Segoe UI''');
end;

procedure TDLV280FontReplaceTest.PreviewJson;
begin
  var Before:= Snapshot;
  var Doc:= TJSONObject.ParseJSONValue(Run(['--from', OLD_FONT, '--to', NEW_FONT, '--preview-json'])) as TJSONObject;
  try
    Assert.AreEqual('refactor-preview/1', Doc.GetValue<string>('schema'));
    Assert.AreEqual(7, Doc.GetValue<TJSONArray>('files').Count);
    for var Item in Doc.GetValue<TJSONArray>('files') do
      for var Hunk in Item.GetValue<TJSONArray>('hunks') do
        for var Line in Hunk.GetValue<string>('text').Split([#10]) do
          if Line.StartsWith('+') then
            Assert.Contains(Line, NEW_FONT);
  finally
    Doc.Free;
  end;
  Assert.AreEqual(Before, Snapshot);
end;

procedure TDLV280FontReplaceTest.SpecialNames;
begin
  for var Name in ['O''Font', 'F'#$FC'r Text'] do
  begin
    var Before:= if Name.StartsWith('O') then OLD_FONT else 'O''Font';
    Run(['--from', Before, '--to', Name, '--apply']);
    for var FileName in ['FrBase.dfm', 'FrBase.pas', 'FrBin.dfm', 'FrOld.dfm'] do
    begin
      var R:= TDLEngine.Run(['font-report', '--root', FWork, '--json'], FWork);
      var Doc:= TJSONObject.ParseJSONValue(R.StdOut) as TJSONObject;
      try
        var Found:= False;
        for var Place in Doc.GetValue<TJSONArray>('places') do
          Found:= Found or SameText(ExtractFileName(Place.GetValue<string>('file')), FileName) and (Place.GetValue<string>('font') = Name);
        Assert.IsTrue(Found, FileName + ' does not read back ' + Name);
      finally
        Doc.Free;
      end;
    end;
    for var B in TFile.ReadAllBytes(PathOf('FrBase.pas')) do
      Assert.IsTrue(B < $80, 'the unit was 7-bit and stays so');
  end;
end;

procedure TDLV280FontReplaceTest.Page;
begin
  ReadPlan(['--to', NEW_FONT]);
  var Before:= Snapshot;
  var Html:= Run(['--from', OLD_FONT, '--to', NEW_FONT, '--html']);
  Assert.AreEqual(Before, Snapshot);
  Assert.AreEqual(FPlan.GetValue<TJSONArray>('changes').Count, CountOf(Html, '<input type="checkbox"'));
  Assert.AreEqual(FPlan.GetValue<Integer>('chosen'), CountOf(Html, ' checked>'));
  Assert.Contains(Html, 'data-id="FontNames.pas|const cSharedFont">', 'held back, not ticked');
  Assert.Contains(Html, 'data-plan="' + FPlan.GetValue<string>('plan') + '"');
  for var C in Html do
    Assert.IsTrue(Ord(C) < $80);
  Run(['--from', OLD_FONT, '--to', NEW_FONT, '--html', '--apply'], EXIT_REFUSED);
end;

procedure TDLV280FontReplaceTest.UsageErrors;
begin
  Run(['--from', OLD_FONT], EXIT_REFUSED);
  Run(['--from', OLD_FONT, '--to', OLD_FONT], EXIT_REFUSED);
  Run(['--from', OLD_FONT, '--to', NEW_FONT, '--size-map', '8'], EXIT_REFUSED);
  Run(['--from', OLD_FONT, '--to', NEW_FONT, '--apply', '--preview-json'], EXIT_REFUSED);
  Run(['--from', OLD_FONT, '--to', StringOfChar('x', 32)], EXIT_REFUSED);
  TDLWorkDir.WriteAsciiCrlf(PathOf('chosen.txt'), 'FrBin.dfm|LabelB.Font'#13#10);
  Run(['--from', OLD_FONT, '--to', NEW_FONT, '--select', PathOf('chosen.txt')], EXIT_REFUSED);
  Run(['--nonsense'], EXIT_FLAG);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280FontReplaceTest);

end.
