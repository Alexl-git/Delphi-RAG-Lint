unit DLT.V280FontLic28.Rules;

/// <summary>font-needs-windows-11, font-needs-office, font-is-optional-in-windows, font-not-from-windows and font-file-shipped on the project
/// tests\lint-project\fonts28, their settings, and the origin column of font-report.</summary>
/// <remarks>A line of a unit marked // NEW, // OFFICE, // OPTIONAL, // UNLISTED or // FILE must carry the finding of that rule, in the lint of
/// the unit and in lint-all; every other line must not. The font files are made by the test: a name table and nothing else, so no font is
/// in the repository. Category v280fontlic28.</remarks>

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  /// <summary>Finding lines, settings and origins.</summary>
  [TestFixture]
  [Category('v280fontlic28')]
  TDLTV280FontLicTest = class
  strict private
    var
      FWork: string;
      FAll : string;
    procedure CheckUnit(const pUnit, pRule, pMark: string);
    function LintAll(const pConfig: string; const pMore: TArray<string>): string;
    function Lint(const pFile, pRule, pConfig: string): string;
    function LinesUnder(const pSettings, pRule, pFile: string): string;
  public
    /// <summary>Copies the project into a small repository, writes the font files, indexes it and runs lint-all with the five rules on.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the work folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>A font of Windows 11 in code: as a literal and as a constant of another unit.</summary>
    [Test]
    procedure NewInWindows11;
    /// <summary>Fonts of Office in code, a cloud font and one with Bold in its name.</summary>
    [Test]
    procedure FromOffice;
    /// <summary>Fonts of an optional feature in code, one with the @ of vertical text.</summary>
    [Test]
    procedure OptionalFeature;
    /// <summary>A font of another maker and a name with a typing error.</summary>
    [Test]
    procedure InNoList;
    /// <summary>A form gets one finding per font, on its first place, with the number of the others; base fonts stay silent.</summary>
    [Test]
    procedure FormHasOneFindingPerFont;
    /// <summary>The same form in binary: the same fonts are found.</summary>
    [Test]
    procedure BinaryForm;
    /// <summary>A font the program looks for first is silent, in every unit; so is the font of a form that checks its own Font.Name.</summary>
    [Test]
    procedure CheckedFontIsSilent;
    /// <summary>lowest_windows 11 with office_installed true leaves only optional fonts Office does not have and unlisted ones.</summary>
    [Test]
    procedure OnlyWindows11WithOffice;
    /// <summary>allowed_fonts silences a font by name, by a name with *, and a font file.</summary>
    [Test]
    procedure AllowedFonts;
    /// <summary>A value lowest_windows cannot have is an error.</summary>
    [Test]
    procedure WrongSetting;
    /// <summary>A linked .res, AddFontResource with and without a known file, AddFontMemResourceEx; a font of the Windows folder and a .res
    /// without fonts are silent.</summary>
    [Test]
    procedure FontFileInCode;
    /// <summary>A resource script is reported on its own line; a comment in it is not.</summary>
    [Test]
    procedure FontFileInResourceScript;
    /// <summary>Setup scripts: Inno Setup with a wildcard, NSIS, WiX; comments, Delete and [UninstallDelete] are silent.</summary>
    [Test]
    procedure FontFileInSetupScripts;
    /// <summary>A script elsewhere in the repository counts when it names the program; the setup of a neighbour does not.</summary>
    [Test]
    procedure SetupElsewhereInTheRepository;
    /// <summary>An RcItem of the .dproj is a font file too.</summary>
    [Test]
    procedure FontFileInProjectFile;
    /// <summary>Warning for a Windows and an Office font, each with its own reason; info for a font with an open licence and for one nobody
    /// knows. The name inside the file wins over the name of the file.</summary>
    [Test]
    procedure VerdictAndSeverity;
    /// <summary>All five rules are OFF.</summary>
    [Test]
    procedure RulesAreOff;
    /// <summary>font-report names the origin of every font, in text, JSON and on the page.</summary>
    [Test]
    procedure OriginInFontReport;
    /// <summary>The table in docs\research and the generated unit are the same.</summary>
    [Test]
    procedure TableAndUnitAgree;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA          = 'v280fontlic28';
  FIXTURE       = 'tests\lint-project\fonts28';
  TABLE_FILE    = 'docs\research\windows-fonts-2026-12\fonts.tsv';
  UNIT_FILE     = 'src\report\DRagLint.Report.FontList.pas';
  RULE_NEW      = 'font-needs-windows-11';
  RULE_OFFICE   = 'font-needs-office';
  RULE_OPTIONAL = 'font-is-optional-in-windows';
  RULE_UNLISTED = 'font-not-from-windows';
  RULE_FILE     = 'font-file-shipped';
  FONT_RULES: array[0..4] of string = (RULE_NEW, RULE_OFFICE, RULE_OPTIONAL, RULE_UNLISTED, RULE_FILE);
  FORM_FILE     = 'uFontForm.dfm';
  { lines of uFontForm.dfm }
  FORM_NEW      = '10';
  FORM_OFFICE   = '18';
  FORM_OPTIONAL = '22';
  FORM_UNLISTED = '26';
  SHOWN_CHARS   = 200;
  OPEN_LICENCE  = 'This Font Software is licensed under the SIL Open Font License, Version 1.1.';

{ ---------- font files with a name table only ---------- }

function Big16(pValue: Integer): TBytes;
begin
  Result:= [Byte(pValue shr 8), Byte(pValue)];
end;

function Big32(pValue: Cardinal): TBytes;
begin
  Result:= Big16(pValue shr 16) + Big16(pValue and $FFFF);
end;

/// <summary>A TrueType file that holds the family name and the licence, and no glyph.</summary>
function FontBytes(const pFamily, pLicence: string): TBytes;
const
  NAME_AT = 28;  // the header and one table entry
begin
  var Family: TBytes:= TEncoding.BigEndianUnicode.GetBytes(pFamily);
  var Licence: TBytes:= TEncoding.BigEndianUnicode.GetBytes(pLicence);
  var Names: TBytes:= Big16(0) + Big16(2) + Big16(30) +
    Big16(3) + Big16(1) + Big16($409) + Big16(1) + Big16(Length(Family)) + Big16(0) +
    Big16(3) + Big16(1) + Big16($409) + Big16(13) + Big16(Length(Licence)) + Big16(Length(Family)) + Family + Licence;
  Result:= Big32($00010000) + Big16(1) + Big16(0) + Big16(0) + Big16(0) + TEncoding.ASCII.GetBytes('name') + Big32(0) + Big32(NAME_AT) +
    Big32(Length(Names)) + Names;
end;

/// <summary>A compiled resource file with one RCDATA entry named A.</summary>
function ResourceBytes(const pData: TBytes): TBytes;

  function Little(pValue: Cardinal): TBytes;
  begin
    SetLength(Result, SizeOf(pValue));
    Move(pValue, Result[0], SizeOf(pValue));
  end;

begin
  Result:= Little(0) + Little(32) + Little($0000FFFF) + Little($0000FFFF) + Little(0) + Little(0) + Little(0) + Little(0) +
    Little(Length(pData)) + Little(32) + Little($000AFFFF) + Little($00000041) + Little(0) + Little(0) + Little(0) + Little(0) + pData;
  while Length(Result) mod 4 <> 0 do Result:= Result + [0];
end;

{ ---------- findings ---------- }

type
  TFindingProc = reference to procedure(const pFinding: TJSONValue);

procedure EachFinding(const pJson, pRule, pFile: string; const pDo: TFindingProc);
begin
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsTrue(Doc is TJSONArray, 'findings parsed: ' + pJson.Substring(0, SHOWN_CHARS));
    for var F: TJSONValue in TJSONArray(Doc) do
      if (F.GetValue<string>('rule', '') = pRule) and F.GetValue<string>('file_path', '').EndsWith('\' + pFile, True) then pDo(F);
  finally
    Doc.Free;
  end;
end;

/// <summary>The finding lines of pRule in pFile, sorted, every finding counted, as a comma list.</summary>
function FindingLines(const pJson, pRule, pFile: string): string;
begin
  var Numbers: TArray<string>:= nil;
  var Lines: TList<Integer>:= TList<Integer>.Create;
  try
    EachFinding(pJson, pRule, pFile, procedure(const pFinding: TJSONValue) begin Lines.Add(pFinding.GetValue<Integer>('start_line', 0)) end);
    Lines.Sort;
    for var Line: Integer in Lines do Numbers:= Numbers + [IntToStr(Line)];
    Result:= string.Join(',', Numbers);
  finally
    Lines.Free;
  end;
end;

/// <summary>`severity: message` of the finding of pRule on one line of pFile; '' when there is none.</summary>
function FindingText(const pJson, pRule, pFile: string; pLine: Integer): string;
begin
  var Found: string:= '';
  EachFinding(pJson, pRule, pFile,
    procedure(const pFinding: TJSONValue)
    begin
      if pFinding.GetValue<Integer>('start_line', 0) = pLine then
        Found:= pFinding.GetValue<string>('severity', '') + ': ' + pFinding.GetValue<string>('message', '');
    end);
  Result:= Found;
end;

/// <summary>The numbers of the lines of a fixture file that carry pMark, as a comma list.</summary>
function MarkedLines(const pUnit, pMark: string): string;
begin
  Result:= '';
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\' + pUnit + '.pas'));
  for var I: Integer:= 0 to High(Text) do
    if Text[I].Contains(pMark) then Result:= Result + (if Result = '' then '' else ',') + IntToStr(I + 1);
  Assert.IsTrue(Result <> '', pUnit + ' has marks ' + pMark);
end;

{ ---------- the project ---------- }

function TDLTV280FontLicTest.LintAll(const pConfig: string; const pMore: TArray<string>): string;
begin
  var Args: TArray<string>:= ['lint-all', '--db', TPath.Combine(FWork, 'm.sqlite'), '--project', TPath.Combine(FWork, 'src\FontsDemo.dproj'), '--json', '--quiet',
    '--library-db', 'none', '--config', TPath.Combine(FWork, pConfig), '--rules-dir', TDLPaths.Repo('rules')];
  Result:= TDLEngine.Run(Args + pMore, FWork).StdOut;
end;

function TDLTV280FontLicTest.Lint(const pFile, pRule, pConfig: string): string;
begin
  Result:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'src\' + pFile), '--db', TPath.Combine(FWork, 'm.sqlite'), '--json', '--rule', pRule, '--library-db', 'none',
    '--config', TPath.Combine(FWork, pConfig), '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
end;

procedure TDLTV280FontLicTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New(AREA);
  var Source: string:= TPath.Combine(FWork, 'src');
  TDirectory.Copy(TDLPaths.Repo(FIXTURE), Source);
  { a repository: the setup of the program may lie outside the project folder }
  TDirectory.CreateDirectory(TPath.Combine(FWork, '.hg'));
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'pack'));
  TFile.WriteAllText(TPath.Combine(FWork, 'pack\Ours.nsi'), 'Section'#13#10'File "..\src\FontsDemo.exe"'#13#10'File "..\src\fonts\segoeui.ttf"'#13#10'SectionEnd'#13#10);
  TFile.WriteAllText(TPath.Combine(FWork, 'pack\Neighbour.nsi'), 'Section'#13#10'File "OtherFontsDemo.exe"'#13#10'File "..\src\fonts\segoeui.ttf"'#13#10'SectionEnd'#13#10);
  TDirectory.CreateDirectory(TPath.Combine(Source, 'fonts'));
  { the name inside is the name of a Windows font, the name of the file says nothing }
  TFile.WriteAllBytes(TPath.Combine(Source, 'fonts\Acme.ttf'), FontBytes('Verdana', ''));
  TFile.WriteAllBytes(TPath.Combine(Source, 'fonts\Free.ttf'), FontBytes('Free Sample', OPEN_LICENCE));
  TFile.WriteAllBytes(TPath.Combine(Source, 'Packed.res'), ResourceBytes(FontBytes('Tahoma', '')));
  TFile.WriteAllBytes(TPath.Combine(Source, 'Plain.res'), ResourceBytes(TEncoding.ASCII.GetBytes('no font at all, just text')));
  { the form once more, as Delphi 5 and later can save it }
  var Text: TBytesStream:= TBytesStream.Create(TFile.ReadAllBytes(TPath.Combine(Source, FORM_FILE)));
  var Binary: TBytesStream:= TBytesStream.Create;
  try
    ObjectTextToResource(Text, Binary);
    TFile.WriteAllBytes(TPath.Combine(FWork, 'uFontForm.dfm'), Copy(Binary.Bytes, 0, Binary.Size));
  finally
    Binary.Free;
    Text.Free;
  end;
  TFile.Copy(TPath.Combine(Source, 'uFontForm.pas'), TPath.Combine(FWork, 'uFontForm.pas'));
  TFile.WriteAllText(TPath.Combine(FWork, 'empty.json'), '{}', TEncoding.ASCII);
  TDLEngine.Run(['index', Source, '--db', TPath.Combine(FWork, 'm.sqlite')], FWork);
  FAll:= LintAll('empty.json', ['--enable', string.Join(',', FONT_RULES)]);
end;

procedure TDLTV280FontLicTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV280FontLicTest.CheckUnit(const pUnit, pRule, pMark: string);
begin
  var Expected: string:= MarkedLines(pUnit, pMark);
  Assert.AreEqual(Expected, FindingLines(Lint(pUnit + '.pas', pRule, 'empty.json'), pRule, pUnit + '.pas'), pRule + ': lint of the unit alone');
  Assert.AreEqual(Expected, FindingLines(FAll, pRule, pUnit + '.pas'), pRule + ': lint-all');
end;

procedure TDLTV280FontLicTest.NewInWindows11;
begin
  // positive-control: font-needs-windows-11
  CheckUnit('uFontCode', RULE_NEW, '// NEW');
end;

procedure TDLTV280FontLicTest.FromOffice;
begin
  // positive-control: font-needs-office
  CheckUnit('uFontCode', RULE_OFFICE, '// OFFICE');
end;

procedure TDLTV280FontLicTest.OptionalFeature;
begin
  // positive-control: font-is-optional-in-windows
  CheckUnit('uFontCode', RULE_OPTIONAL, '// OPTIONAL');
end;

procedure TDLTV280FontLicTest.InNoList;
begin
  // positive-control: font-not-from-windows
  CheckUnit('uFontCode', RULE_UNLISTED, '// UNLISTED');
end;

procedure TDLTV280FontLicTest.FormHasOneFindingPerFont;
begin
  Assert.AreEqual(FORM_NEW, FindingLines(FAll, RULE_NEW, FORM_FILE), RULE_NEW);
  Assert.AreEqual(FORM_OFFICE, FindingLines(FAll, RULE_OFFICE, FORM_FILE), RULE_OFFICE);
  Assert.AreEqual(FORM_OPTIONAL, FindingLines(FAll, RULE_OPTIONAL, FORM_FILE), RULE_OPTIONAL);
  Assert.AreEqual(FORM_UNLISTED, FindingLines(FAll, RULE_UNLISTED, FORM_FILE), RULE_UNLISTED);
  Assert.Contains(FindingText(FAll, RULE_NEW, FORM_FILE, StrToInt(FORM_NEW)), '(1 more place(s) in this form)', 'the second label is counted');
  Assert.Contains(FindingText(FAll, RULE_NEW, FORM_FILE, StrToInt(FORM_NEW)), 'font-replace', 'the way to repair is named');
end;

procedure TDLTV280FontLicTest.BinaryForm;
begin
  var Found: string:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'uFontForm.pas'), '--json', '--rule', RULE_OFFICE, '--config', TPath.Combine(FWork, 'empty.json'),
    '--rules-dir', TDLPaths.Repo('rules')], FWork).StdOut;
  Assert.AreEqual(FORM_OFFICE, FindingLines(Found, RULE_OFFICE, FORM_FILE), 'the line of the text form');
end;

// positive-control: CheckUnit finds the unchecked font Tenorite in the same unit
procedure TDLTV280FontLicTest.CheckedFontIsSilent;
begin
  CheckUnit('uFontChecked', RULE_OFFICE, '// OFFICE');
  Assert.AreEqual('', FindingLines(FAll, RULE_NEW, 'uFontChecked.pas'), 'checked by literal and by constant');
  Assert.AreEqual('', FindingLines(FAll, RULE_NEW, 'uFontOwn.dfm'), 'the form looks for its own font');
end;

function TDLTV280FontLicTest.LinesUnder(const pSettings, pRule, pFile: string): string;
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'set.json'), pSettings, TEncoding.ASCII);
  Result:= FindingLines(Lint(pFile, pRule, 'set.json'), pRule, pFile);
end;

// positive-control: NewInWindows11, FromOffice and OptionalFeature find these lines without the settings
procedure TDLTV280FontLicTest.OnlyWindows11WithOffice;
const
  ALL_NEW = '{ "lowest_windows": 11, "office_installed": true }';
begin
  Assert.AreEqual('', LinesUnder(ALL_NEW, RULE_NEW, 'uFontCode.pas'), RULE_NEW);
  Assert.AreEqual('', LinesUnder(ALL_NEW, RULE_OFFICE, 'uFontCode.pas'), RULE_OFFICE);
  Assert.AreEqual('', LinesUnder(ALL_NEW, RULE_OPTIONAL, 'uFontCode.pas'), 'both optional fonts are Office fonts too');
  Assert.AreEqual(MarkedLines('uFontCode', '// UNLISTED'), LinesUnder(ALL_NEW, RULE_UNLISTED, 'uFontCode.pas'), RULE_UNLISTED);
  Assert.AreEqual(MarkedLines('uFontCode', '// OFFICE'), LinesUnder('{ "lowest_windows": "11" }', RULE_OFFICE, 'uFontCode.pas'), 'Windows 11 alone does not bring Office');
end;

procedure TDLTV280FontLicTest.AllowedFonts;
begin
  var Marked: TArray<string>:= MarkedLines('uFontCode', '// UNLISTED').Split([',']);
  Assert.AreEqual(Marked[1], LinesUnder('{ "allowed_fonts": ["comic neue"] }', RULE_UNLISTED, 'uFontCode.pas'), 'by name');
  Assert.AreEqual(Marked[1], LinesUnder('{ "allowed_fonts": "Comic*" }', RULE_UNLISTED, 'uFontCode.pas'), 'by the start of the name');
  var Loads: TArray<string>:= MarkedLines('uFontLoads', '// FILE').Split([',']);
  Assert.AreEqual(Loads[0] + ',' + Loads[1] + ',' + Loads[3], LinesUnder('{ "allowed_fonts": ["Acme.ttf"] }', RULE_FILE, 'uFontLoads.pas'), 'by file');
end;

procedure TDLTV280FontLicTest.WrongSetting;
begin
  TFile.WriteAllText(TPath.Combine(FWork, 'wrong.json'), '{ "lowest_windows": 7 }', TEncoding.ASCII);
  var Run:= TDLEngine.Run(['lint', TPath.Combine(FWork, 'src\uFontCode.pas'), '--rule', RULE_NEW, '--config', TPath.Combine(FWork, 'wrong.json')], FWork, True);
  Assert.IsTrue(Run.ExitCode <> 0, 'exit code');
  Assert.Contains(Run.StdOut + Run.StdErr, '"lowest_windows" must be 10 or 11');
end;

procedure TDLTV280FontLicTest.FontFileInCode;
begin
  // positive-control: font-file-shipped
  CheckUnit('uFontLoads', RULE_FILE, '// FILE');
end;

procedure TDLTV280FontLicTest.FontFileInResourceScript;
begin
  Assert.AreEqual('2', FindingLines(FAll, RULE_FILE, 'FontsDemo.rc'));
end;

procedure TDLTV280FontLicTest.FontFileInSetupScripts;
begin
  Assert.AreEqual('4,5,6', FindingLines(FAll, RULE_FILE, 'setup\FontsDemo.iss'), 'Inno Setup');
  Assert.AreEqual('2', FindingLines(FAll, RULE_FILE, 'setup\FontsDemo.nsi'), 'NSIS');
  Assert.AreEqual('3', FindingLines(FAll, RULE_FILE, 'setup\FontsDemo.wxs'), 'WiX');
end;

procedure TDLTV280FontLicTest.SetupElsewhereInTheRepository;
begin
  Assert.AreEqual('3', FindingLines(FAll, RULE_FILE, 'pack\Ours.nsi'), 'names the program');
  Assert.AreEqual('', FindingLines(FAll, RULE_FILE, 'pack\Neighbour.nsi'), 'names another program');
end;

procedure TDLTV280FontLicTest.FontFileInProjectFile;
begin
  var Text: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + '\FontsDemo.dproj'));
  var Line: Integer:= 0;
  for var I: Integer:= 0 to High(Text) do
    if Text[I].Contains('<RcItem') then Line:= I + 1;
  Assert.AreEqual(IntToStr(Line), FindingLines(FAll, RULE_FILE, 'FontsDemo.dproj'));
end;

procedure TDLTV280FontLicTest.VerdictAndSeverity;
begin
  var Free: string:= FindingText(FAll, RULE_FILE, 'setup\FontsDemo.iss', 4);
  Assert.StartsWith('info: ', Free);
  Assert.Contains(Free, 'open licence');
  var Office: string:= FindingText(FAll, RULE_FILE, 'setup\FontsDemo.iss', 5);
  Assert.StartsWith('warning: ', Office);
  Assert.Contains(Office, 'licence of Office');
  Assert.DoesNotContain(Office, 'you may not redistribute', 'the FAQ does not speak about Office fonts');
  var Mask: string:= FindingText(FAll, RULE_FILE, 'setup\FontsDemo.iss', 6);
  Assert.StartsWith('warning: ', Mask, 'the worst font behind the wildcard decides');
  Assert.Contains(Mask, 'Verdana');
  Assert.Contains(Mask, 'you may not redistribute the Windows fonts');
  Assert.Contains(FindingText(FAll, RULE_FILE, 'setup\FontsDemo.nsi', 2), '''Verdana''', 'Acme.ttf is Verdana inside');
  var Memory: string:= FindingText(FAll, RULE_FILE, 'uFontLoads.pas', StrToInt(MarkedLines('uFontLoads', 'AddFontMemResourceEx(')));
  Assert.StartsWith('info: ', Memory);
end;

// positive-control: SetupFixture enables the same rules over the same project and the other tests see their findings
procedure TDLTV280FontLicTest.RulesAreOff;
begin
  var Plain: string:= LintAll('empty.json', []);
  for var Rule: string in FONT_RULES do
    Assert.IsFalse(Plain.Contains('"' + Rule + '"'), Rule);
  Assert.IsTrue(Plain.Contains('"rule"'), 'the default run reports something');
end;

procedure TDLTV280FontLicTest.OriginInFontReport;
const
  EXPECTED: array[0..6, 0..1] of string = (('Segoe UI', 'windows-10'), ('Segoe UI Variable Text', 'windows-11'), ('Aptos', 'office'), ('Meiryo', 'windows-optional'),
    ('Acme Sans', 'unlisted'), ('MS Sans Serif', 'windows-system'), ('Bahnschrift SemiBold SemiConden', 'windows-10'));
begin
  var Args: TArray<string>:= ['font-report', '--project', TPath.Combine(FWork, 'src\FontsDemo.dproj')];
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(TDLEngine.Run(Args + ['--json'], FWork).StdOut);
  try
    for var I: Integer:= 0 to High(EXPECTED) do
    begin
      var Origin: string:= '';
      for var Font: TJSONValue in Doc.GetValue<TJSONArray>('fonts') do
        if Font.GetValue<string>('name') = EXPECTED[I, 0] then Origin:= Font.GetValue<string>('origin', '');
      Assert.AreEqual(EXPECTED[I, 1], Origin, EXPECTED[I, 0]);
    end;
  finally
    Doc.Free;
  end;
  var Text: string:= TDLEngine.Run(Args, FWork).StdOut;
  Assert.Contains(Text, 'comes from');
  Assert.Contains(Text, 'Windows, optional: Japanese Supplemental Fonts');
  Assert.Contains(TDLEngine.Run(Args + ['--html'], FWork).StdOut, '<span class="tag">new in Windows 11</span>');
end;

procedure TDLTV280FontLicTest.TableAndUnitAgree;
const
  { the columns of the table and the parts of a row of the unit }
  COL_NAME = 0;
  COL_FILES = 7;
begin
  var Code: string:= TFile.ReadAllText(TDLPaths.Repo(UNIT_FILE)).Replace(''' +'#13#10'    ''', '').Replace('''''', '''');
  var Rows: Integer:= 0;
  for var Line: string in TFile.ReadAllLines(TDLPaths.Repo(TABLE_FILE)) do
  begin
    var Cells: TArray<string>:= Line.Split([#9]);
    if (Length(Cells) <= COL_FILES) or (Cells[COL_NAME] = 'name') then Continue;
    Inc(Rows);
    var Files: string:= if Cells[COL_FILES].Contains('.') then Cells[COL_FILES] else '';
    var At: Integer:= Code.IndexOf('''' + Cells[COL_NAME] + '|');
    Assert.IsTrue(At > 0, 'in the unit: ' + Cells[COL_NAME]);
    Assert.IsTrue(Code.Substring(At, Code.IndexOf(#13, At) - At).Contains('|' + Files + ''''), 'files of ' + Cells[COL_NAME]);
  end;
  Assert.Contains(Code, Format('FONT_LIST: array[0..%d] of string', [Rows - 1]), 'number of rows; run make-unit.ps1 beside the table');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280FontLicTest);

end.
