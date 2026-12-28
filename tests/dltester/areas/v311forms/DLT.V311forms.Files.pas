unit DLT.V311forms.Files;

/// <summary>Every form command reads a form in each way it can be stored, and names each file it did not read, or not to its end.</summary>
/// <remarks>The forms are copies of uGrow of tests\lint-project\visualrealign: one label (HitGrow) whose text is cut. Category v311forms.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  /// <summary>form-check, form-realign, font-report, font-replace and lint-all from the outside.</summary>
  [TestFixture]
  [Category('v311forms')]
  TDLTV311FilesTest = class
  strict private
    FWork: string;
    procedure MakeForm(const pFolder, pName: string; const pBytes: TBytes; const pParent: string = 'TForm');
    procedure Index(const pFolder: string);
    function Arguments(const pVerb, pFolder: string): TArray<string>;
    function Run(const pArguments: TArray<string>; pExit: Integer): string;
    function CountOf(const pVerb, pForm: string): Integer;
  public
    /// <summary>Writes and indexes the two projects.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The same form gives the same finding with the same text, however it is stored.</summary>
    [Test]
    [TestCase('Ansi', 'Ansi')]
    [TestCase('Utf8', 'Utf8')]
    [TestCase('Utf8Mark', 'Utf8Mark')]
    [TestCase('Utf16', 'Utf16')]
    [TestCase('Utf16Big', 'Utf16Big')]
    [TestCase('Utf16NoMark', 'Utf16NoMark')]
    [TestCase('Resource', 'Resource')]
    [TestCase('Stream', 'Stream')]
    [TestCase('Delphi5', 'Delphi5')]
    procedure EveryWayToStoreIsRead(const pName: string);
    /// <summary>Exit code 2; the text and the JSON name the empty file, the file without a form, the cut binary form, the form with a
    /// damaged line and the heir of a form that was not read. The sound form is not named and is still checked.</summary>
    [Test]
    [TestCase('Check', 'form-check')]
    [TestCase('Realign', 'form-realign')]
    [TestCase('Report', 'font-report')]
    [TestCase('Replace', 'font-replace')]
    [TestCase('LintAll', 'lint-all')]
    [TestCase('Colours', 'form-colours')]
    procedure GapsAreNamed(const pVerb: string);
    /// <summary>The control of the test above: with sound forms only nothing is named and the exit code is 0.</summary>
    [Test]
    [TestCase('Check', 'form-check')]
    [TestCase('Realign', 'form-realign')]
    [TestCase('Report', 'font-report')]
    [TestCase('Replace', 'font-replace')]
    [TestCase('LintAll', 'lint-all')]
    [TestCase('Colours', 'form-colours')]
    procedure SoundFormsNameNothing(const pVerb: string);
    /// <summary>Who asks for one form hears about that form only.</summary>
    [Test]
    [TestCase('Check', 'form-check')]
    [TestCase('Realign', 'form-realign')]
    [TestCase('Colours', 'form-colours')]
    procedure OnlyTheFormAskedFor(const pVerb: string);
    /// <summary>Nothing is written into a form that was read in part or that Delphi cannot load; the others are written.</summary>
    [Test] procedure RealignWritesOnlyWholeForms;
    /// <summary>The same for form-colours: one form that stays does not stop the others.</summary>
    [Test] procedure ColoursWriteOnlyWholeForms;
    /// <summary>A UTF-16 form that names the font is refused with that reason, once.</summary>
    [Test] procedure FontReplaceRefusesUtf16;
    /// <summary>A page control that gives its pages another place than the VCL does, as TJvPageControl without tabs: nothing is said about what lies
    /// below its page. A descendant that does not is judged as the page control of the VCL.</summary>
    [Test] procedure OwnPlaceOfPages;
    /// <summary>Text, JSON and page of form-realign say which rules are counted: Form Check has more.</summary>
    [Test] procedure RealignSaysWhatItCounts;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir;

const
  AREA = 'v311forms';
  FIXTURE = 'tests\lint-project\visualrealign\';
  SOUND = 'sound';
  TORN = 'torn';
  LIBRARY_NAME = 'lib';
  CAPTION = 'Customer number of the last order';
  SHARP_S = #$00DF;
  MARKED = 'Stra' + SHARP_S + 'e und Hausnummer der letzten Bestellung';
  { in the place of one character that has another byte in every way to store the form }
  HOLE = '~';
  { every file with a gap; the part of the reason that tells it from the others }
  GAPS: array[0..5, 0..1] of string = (('Empty', 'the file is empty'), ('NoForm', 'no form'), ('Cut', 'Stream read error'), ('TwoForms', 'a second form'),
    ('Damaged', 'line 17'), ('Heir', 'uCut.dfm'));
  { read, but not to the end }
  PARTLY: array[0..1] of string = ('Damaged', 'Heir');
  FIRST_BIG_MARK: array[0..1] of Byte = ($FE, $FF);
  RESOURCE_HEAD: array[0..2] of Byte = ($FF, $0A, $00);

{ ---------- the forms ---------- }

function FormText(const pName, pCaption: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo(FIXTURE + 'app\uGrow.dfm')).Replace('GrowForm: TGrowForm', Format('%s: T%s', [pName, pName])).Replace(CAPTION, pCaption);
end;

{ The bytes of the binary form. With pAsResource behind the header of a resource, as Delphi saves it. A string is stored with one byte for a
  character, the way Delphi 5 does; pHole takes the place of HOLE. }
function BinaryOf(const pText: string; pAsResource: Boolean; pHole: Byte): TBytes;
begin
  var Source:= TStringStream.Create(pText, TEncoding.ASCII);
  var Target:= TBytesStream.Create;
  try
    if pAsResource then
      ObjectTextToResource(Source, Target)
    else
      ObjectTextToBinary(Source, Target);
    Result:= Copy(Target.Bytes, 0, Target.Size);
  finally
    Target.Free;
    Source.Free;
  end;
  for var I:= 0 to High(Result) do
    if Result[I] = Ord(HOLE) then
      Result[I]:= pHole;
end;

procedure TDLTV311FilesTest.MakeForm(const pFolder, pName: string; const pBytes: TBytes; const pParent: string);
begin
  var Source:= TFile.ReadAllText(TDLPaths.Repo(FIXTURE + 'app\uGrow.pas')).Replace('uGrow', 'u' + pName).Replace('class(TForm)', Format('class(%s)', [pParent]))
    .Replace('GrowForm', pName).Replace('cxLabel;', 'cxLabel' + (if pParent = 'TForm' then '' else ', u' + pParent.Substring(1)) + ';');
  TFile.WriteAllText(TPath.Combine(FWork, pFolder + '\u' + pName + '.pas'), Source);
  TFile.WriteAllBytes(TPath.Combine(FWork, pFolder + '\u' + pName + '.dfm'), pBytes);
end;

procedure TDLTV311FilesTest.Index(const pFolder: string);
begin
  Run(['index', TPath.Combine(FWork, pFolder), '--db', TPath.Combine(FWork, pFolder + '.sqlite')], 0);
end;

procedure TDLTV311FilesTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.Copy(TDLPaths.Repo(FIXTURE + LIBRARY_NAME), TPath.Combine(FWork, LIBRARY_NAME));
  TDirectory.CreateDirectory(TPath.Combine(FWork, SOUND));
  TDirectory.CreateDirectory(TPath.Combine(FWork, TORN));
  MakeForm(SOUND, 'Ansi', TEncoding.GetEncoding(1252).GetBytes(FormText('Ansi', MARKED)));
  MakeForm(SOUND, 'Utf8', TEncoding.UTF8.GetBytes(FormText('Utf8', MARKED)));
  MakeForm(SOUND, 'Utf8Mark', TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(FormText('Utf8Mark', MARKED)));
  MakeForm(SOUND, 'Utf16', TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(FormText('Utf16', MARKED)));
  MakeForm(SOUND, 'Utf16Big', TEncoding.BigEndianUnicode.GetPreamble + TEncoding.BigEndianUnicode.GetBytes(FormText('Utf16Big', MARKED)));
  MakeForm(SOUND, 'Utf16NoMark', TEncoding.Unicode.GetBytes(FormText('Utf16NoMark', MARKED)));
  var WithHole:= MARKED.Replace(SHARP_S, HOLE);
  MakeForm(SOUND, 'Resource', BinaryOf(FormText('Resource', CAPTION), True, Ord(HOLE)));
  MakeForm(SOUND, 'Stream', BinaryOf(FormText('Stream', CAPTION), False, Ord(HOLE)));
  MakeForm(SOUND, 'Delphi5', BinaryOf(FormText('Delphi5', WithHole), True, $DF));

  MakeForm(TORN, 'Whole', TEncoding.ASCII.GetBytes(FormText('Whole', CAPTION)));
  MakeForm(TORN, 'Empty', nil);
  MakeForm(TORN, 'NoForm', TEncoding.ASCII.GetBytes('<<<<<<< ours'#13#10'no form text at all'#13#10));
  var Whole:= BinaryOf(FormText('Cut', CAPTION), True, Ord(HOLE));
  MakeForm(TORN, 'Cut', Copy(Whole, 0, Length(Whole) div 2));
  MakeForm(TORN, 'TwoForms', TEncoding.ASCII.GetBytes(FormText('TwoForms', CAPTION) + FormText('Second', CAPTION)));
  MakeForm(TORN, 'Damaged', TEncoding.ASCII.GetBytes(FormText('Damaged', CAPTION).Replace('    Height = 13'#13#10, '    Height = = <<< 13'#13#10)));
  MakeForm(TORN, 'Heir', TEncoding.ASCII.GetBytes(FormText('Heir', CAPTION).Replace('object Heir', 'inherited Heir')), 'TCut');
  Index(LIBRARY_NAME);
  Index(SOUND);
  Index(TORN);
end;

procedure TDLTV311FilesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

{ ---------- running ---------- }

function TDLTV311FilesTest.Arguments(const pVerb, pFolder: string): TArray<string>;
begin
  if pVerb.StartsWith('font') then
  begin
    Result:= [pVerb, '--root', TPath.Combine(FWork, pFolder)];
    if pVerb = 'font-replace' then
      Result:= Result + ['--from', 'Courier New', '--to', 'Arial'];
    Exit;
  end;
  Result:= [pVerb, '--db', TPath.Combine(FWork, pFolder + '.sqlite'), '--library-db', TPath.Combine(FWork, LIBRARY_NAME + '.sqlite')];
  if pVerb = 'lint-all' then
    Result:= Result + ['--rule', 'dfm-mixed-fonts'];
end;

{ The program, not the engine in this process: the exit code is the subject, and form-check starts lint-all itself. }
function TDLTV311FilesTest.Run(const pArguments: TArray<string>; pExit: Integer): string;
begin
  var Ran:= TDLProcess.Run(TDLPaths.EngineExe, pArguments, FWork);
  Assert.AreEqual(pExit, Integer(Ran.ExitCode), string.Join(' ', pArguments) + #10 + Ran.StdOut + Ran.StdErr);
  Result:= Ran.StdOut + Ran.StdErr;
end;

function DocOf(const pAnswer: string): TJSONValue;
begin
  Result:= TJSONObject.ParseJSONValue(pAnswer);
  Assert.IsNotNull(Result, pAnswer);
end;

{ How often the control HitGrow has a finding in a form. }
function TDLTV311FilesTest.CountOf(const pVerb, pForm: string): Integer;
begin
  Result:= 0;
  var Ran:= TDLProcess.Run(TDLPaths.EngineExe, Arguments(pVerb, SOUND) + ['--json'], FWork);
  var Doc:= DocOf(Ran.StdOut);
  try
    for var Form in Doc.GetValue<TJSONArray>('forms') do
      if SameText(TPath.GetFileNameWithoutExtension(Form.GetValue<string>('file')), 'u' + pForm) then
        for var Item in Form.GetValue<TJSONArray>('findings') do
          if Item.GetValue<string>('control', '') = 'HitGrow' then
          begin
            Inc(Result);
            if not MatchStr(pForm, ['Resource', 'Stream']) then
              Assert.Contains(Item.GetValue<string>('message', Item.GetValue<string>('text', '')), MARKED.Substring(0, 'Strasse'.Length - 1));
          end;
  finally
    Doc.Free;
  end;
end;

procedure TDLTV311FilesTest.EveryWayToStoreIsRead(const pName: string);
begin
  Assert.AreEqual(1, CountOf('form-check', pName), 'form-check');
  Assert.AreEqual(1, CountOf('form-realign', pName), 'form-realign');
  Assert.Contains(Run(Arguments('font-report', SOUND) + ['--places'], 0), 'u' + pName + '.dfm');
end;

procedure TDLTV311FilesTest.GapsAreNamed(const pVerb: string);
const
  LINT_FINDINGS = 1;
  NOT_READ = 2;
begin
  var Ran:= TDLProcess.Run(TDLPaths.EngineExe, Arguments(pVerb, TORN), FWork);
  Assert.AreEqual(NOT_READ, Integer(Ran.ExitCode), Ran.StdOut + Ran.StdErr);
  var IsFont: Boolean:= pVerb.StartsWith('font');
  for var I:= Low(GAPS) to High(GAPS) do
  begin
    if IsFont and (GAPS[I, 0] = 'Heir') then
      Continue; { a font report takes every file for itself }
    var Lines:= '';
    for var Line in Ran.StdErr.Split([#10]) do
      if Line.Contains('u' + GAPS[I, 0] + '.dfm: ') and Line.Contains('this run did not read it') then
        Lines:= Lines + Line;
    Assert.AreNotEqual('', Lines, GAPS[I, 0] + ' is not named: ' + Ran.StdErr);
    Assert.Contains(Lines, GAPS[I, 1]);
    Assert.AreEqual(MatchStr(GAPS[I, 0], PARTLY), Lines.Contains('only partly read'), Lines);
    if pVerb <> 'lint-all' then
      Assert.Contains(Ran.StdOut, 'u' + GAPS[I, 0] + '.dfm', 'the text for a person names it');
  end;
  Assert.DoesNotContain(Ran.StdErr, 'uWhole.dfm', 'the sound form is not named');

  Ran:= TDLProcess.Run(TDLPaths.EngineExe, Arguments(pVerb, TORN) + ['--json'], FWork);
  Assert.AreEqual(NOT_READ, Integer(Ran.ExitCode), 'with --json');
  var Doc:= DocOf(Ran.StdOut);
  try
    var Rows:= '';
    for var Row in (if Doc is TJSONArray then TJSONArray(Doc) else Doc.GetValue<TJSONArray>('unreadable_files')) do
      if Row.GetValue<string>('rule', '') = 'unreadable-files' then
        Rows:= Rows + TPath.GetFileName(Row.GetValue<string>('file_path', '')) + ' ';
    for var I:= Low(GAPS) to High(GAPS) do
      if not (IsFont and (GAPS[I, 0] = 'Heir')) then
        Assert.Contains(Rows, 'u' + GAPS[I, 0] + '.dfm ');
    Assert.DoesNotContain(Rows, 'uWhole.dfm');
    if pVerb.StartsWith('form') then
    begin
      Assert.AreEqual(4, Doc.GetValue<TJSONArray>('not_read').Count, 'not_read');
      Assert.AreEqual(2, Doc.GetValue<TJSONArray>('partly_read').Count, 'partly_read');
      if pVerb <> 'form-colours' then { the forms have no fixed colour }
        Assert.Contains(Ran.StdOut, 'HitGrow', 'the sound form is checked');
    end;
    if pVerb = 'form-check' then
      Assert.AreEqual(0, Doc.GetValue<TJSONArray>('notes').Count, 'no file is named a second time: ' + Doc.GetValue<TJSONArray>('notes').ToJSON);
  finally
    Doc.Free;
  end;
end;

procedure TDLTV311FilesTest.SoundFormsNameNothing(const pVerb: string);
begin
  var Said:= Run(Arguments(pVerb, SOUND) + ['--json'], 0);
  Assert.DoesNotContain(Said, 'unreadable-files');
  Assert.DoesNotContain(Said, 'unreadable_files');
  Assert.DoesNotContain(Said, 'did not read');
end;

procedure TDLTV311FilesTest.OnlyTheFormAskedFor(const pVerb: string);
begin
  Assert.DoesNotContain(Run(Arguments(pVerb, TORN) + ['--form', 'uWhole'], 0), 'did not read');
  var Said:= Run(Arguments(pVerb, TORN) + ['--form', 'uDamaged'], 2);
  Assert.Contains(Said, 'uDamaged.dfm: only partly read');
  Assert.DoesNotContain(Said, 'uCut.dfm');
end;

procedure TDLTV311FilesTest.RealignWritesOnlyWholeForms;
var
  Folder: string;

  function BytesOf(const pName: string): string;
  begin
    Result:= TEncoding.GetEncoding(28591).GetString(TFile.ReadAllBytes(TPath.Combine(Folder, 'u' + pName + '.dfm')));
  end;

begin
  Folder:= TPath.Combine(FWork, 'write');
  TDirectory.CreateDirectory(Folder);
  for var Name in ['Whole', 'Damaged'] do
  begin
    TFile.Copy(TPath.Combine(FWork, TORN + '\u' + Name + '.pas'), TPath.Combine(Folder, 'u' + Name + '.pas'));
    TFile.Copy(TPath.Combine(FWork, TORN + '\u' + Name + '.dfm'), TPath.Combine(Folder, 'u' + Name + '.dfm'));
  end;
  TFile.Copy(TPath.Combine(FWork, SOUND + '\uUtf16.pas'), TPath.Combine(Folder, 'uUtf16.pas'));
  TFile.Copy(TPath.Combine(FWork, SOUND + '\uUtf16.dfm'), TPath.Combine(Folder, 'uUtf16.dfm'));
  Index('write');
  var Before: TArray<string>:= [];
  for var Name in ['Damaged', 'Utf16', 'Whole'] do
    Before:= Before + [BytesOf(Name)];
  var Said:= Run(Arguments('form-realign', 'write') + ['--apply', '--max-client-width', '400'], 2);
  Assert.Contains(Said, 'applied: 1 form(s)');
  Assert.Contains(Said, 'save it as one of these first');
  Assert.AreEqual(Before[0], BytesOf('Damaged'), 'Damaged');
  Assert.AreEqual(Before[1], BytesOf('Utf16'), 'Utf16');
  Assert.AreNotEqual(Before[2], BytesOf('Whole'), 'Whole');
end;

procedure TDLTV311FilesTest.ColoursWriteOnlyWholeForms;
const
  FOLDER = 'colour';
  FIXED = '    Color = clWhite'#13#10;

  function WithColour(const pName: string): string;
  begin
    Result:= FormText(pName, CAPTION);
    var Last:= Result.LastIndexOf('end');
    Result:= Result.Insert(Last, '  object EdtWhite: TEdit'#13#10'    Left = 8'#13#10'    Top = 8'#13#10'    Width = 60'#13#10'    Height = 21'#13#10 + FIXED + '  end'#13#10);
  end;

  function BytesOf(const pName: string): TBytes;
  begin
    Result:= TFile.ReadAllBytes(TPath.Combine(FWork, FOLDER + '\u' + pName + '.dfm'));
  end;

begin
  TDirectory.CreateDirectory(TPath.Combine(FWork, FOLDER));
  MakeForm(FOLDER, 'Whole', TEncoding.ASCII.GetBytes(WithColour('Whole')));
  MakeForm(FOLDER, 'Utf16', TEncoding.Unicode.GetPreamble + TEncoding.Unicode.GetBytes(WithColour('Utf16')));
  MakeForm(FOLDER, 'Damaged', TEncoding.ASCII.GetBytes(WithColour('Damaged').Replace('    Height = 13'#13#10, '    Height = = <<< 13'#13#10)));
  Index(FOLDER);
  var Damaged:= BytesOf('Damaged');
  var Wide:= BytesOf('Utf16');
  var Said:= Run(Arguments('form-colours', FOLDER) + ['--all', '--apply'], 2);
  Assert.Contains(Said, 'applied: 1 file(s)');
  Assert.Contains(Said, 'save it as one of these first');
  Assert.Contains(Said, 'was not read to its end');
  Assert.AreEqual<TArray<Byte>>(Damaged, BytesOf('Damaged'), 'Damaged');
  Assert.AreEqual<TArray<Byte>>(Wide, BytesOf('Utf16'), 'Utf16');
  Assert.AreEqual(WithColour('Whole').Replace(FIXED, '    Color = clWindow'#13#10), TEncoding.ASCII.GetString(BytesOf('Whole')), 'Whole');
end;

procedure TDLTV311FilesTest.OwnPlaceOfPages;
const
  OWN_PAGES = 'pages';
  CODE = 'unit uPages;'#13#10'interface'#13#10'uses System.Classes, Vcl.Controls, Vcl.Forms, Vcl.ComCtrls, Vcl.StdCtrls;'#13#10'type'#13#10 +
    '  TTrimPages = class(TPageControl)'#13#10'  private'#13#10'    procedure TCMAdjustRect(var Msg: Integer); message 4904;'#13#10'  end;'#13#10 +
    '  TPlainPages = class(TPageControl)'#13#10'  end;'#13#10'  TPagesForm = class(TForm)'#13#10'  end;'#13#10'implementation'#13#10 +
    'procedure TTrimPages.TCMAdjustRect(var Msg: Integer);'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  PAGES = '  object %0:s: T%0:s'#13#10'    Left = 0'#13#10'    Top = %1:d'#13#10'    Width = 300'#13#10'    Height = 100'#13#10'    object Page%0:s: TTabSheet'#13#10 +
    '      object Low%0:s: TButton'#13#10'        Left = 8'#13#10'        Top = 60'#13#10'        Width = 75'#13#10'        Height = 25'#13#10'      end'#13#10'    end'#13#10'  end'#13#10;
begin
  var Folder:= TPath.Combine(FWork, OWN_PAGES);
  TDirectory.CreateDirectory(Folder);
  TFile.WriteAllText(TPath.Combine(Folder, 'uPages.pas'), CODE);
  TFile.WriteAllText(TPath.Combine(Folder, 'uPages.dfm'), 'object PagesForm: TPagesForm'#13#10'  ClientHeight = 300'#13#10'  ClientWidth = 400'#13#10'  Font.Height = -11'#13#10 +
    '  Font.Name = ''Tahoma'''#13#10'  PixelsPerInch = 96'#13#10 + Format(PAGES, ['TrimPages', 0]) + Format(PAGES, ['PlainPages', 120]) + 'end'#13#10);
  Index(OWN_PAGES);
  var Said:= Run(Arguments('form-check', OWN_PAGES) + ['--json'], 0);
  Assert.Contains(Said, 'LowPlainPages');
  Assert.DoesNotContain(Said, 'LowTrimPages');
end;

procedure TDLTV311FilesTest.RealignSaysWhatItCounts;
begin
  for var Form in TArray<string>.Create('', '--json', '--html') do
  begin
    var Said:= Run(Arguments('form-realign', SOUND) + Form.Split([' '], TStringSplitOptions.ExcludeEmpty), 0);
    for var Rule in TArray<string>.Create('dfm-text-cut', 'dfm-caption-cut', 'dfm-label-overlap', 'dfm-control-outside-parent') do
      Assert.Contains(Said, Rule, Form);
  end;
end;

procedure TDLTV311FilesTest.FontReplaceRefusesUtf16;
begin
  var Said:= Run(['font-replace', '--root', TPath.Combine(FWork, SOUND), '--from', 'Tahoma', '--to', 'Arial', '--json'], 2);
  { once in the answer, once on stderr }
  Assert.AreEqual(2 * 3, Integer(Length(Said.Split(['the form is UTF-16']))) - 1, Said);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV311FilesTest);

end.
