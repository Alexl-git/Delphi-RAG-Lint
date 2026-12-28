unit DLT.V270Fonts27.Report;

/// <summary>2.7 FONTS27: `font-report` lists the fonts a project sets, the units and places that set them, and the places whose
/// font is not known; `sbom --fonts` states them as external components. The sample project is written by the test: a Delphi 5
/// style program without a .dproj, one text form, one inherited form, one binary form and two code units.</summary>
/// <remarks>Category v270fonts27. font-report needs no index; the sbom test builds one in its work folder.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework;

type
  /// <summary>Verb-level tests of font-report and sbom --fonts.</summary>
  [TestFixture]
  [Category('v270fonts27')]
  TDLV270FontReportTest = class
  strict private
    FWork: string;
    FProject: string;
    FReport: TJSONObject;
    function Place(const pList, pComponent, pProperty: string): TJSONObject;
    function Font(const pName: string): TJSONObject;
    function CodePlaces(const pList, pComponent: string): Integer;
  public
    /// <summary>Writes the sample project and reads its report once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the report and drops the sample.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A .dpr alone names the units: all three forms are read, the binary one counted as binary.</summary>
    [Test] procedure ProgramWithoutDproj;
    /// <summary>Font, TitleFont, a dotted Style.Font, a custom CaptionFont, HeaderFontName and a collection item are places, each
    /// with its line, size and style.</summary>
    [Test] procedure FormProperties;
    /// <summary>A control without a font of its own (ParentFont) and the words Font.Name inside a string or a string list are no
    /// places.</summary>
    [Test] procedure ParentFontAndTextAreNoPlaces;
    /// <summary>The binary form gives its font and the component that sets it.</summary>
    [Test] procedure BinaryForm;
    /// <summary>An inherited control that changes only the style is listed without a name, not under a font.</summary>
    [Test] procedure InheritedStyleWithoutName;
    /// <summary>A literal, a constant of a used unit, a joined literal and a name set inside `with` are named places.</summary>
    [Test] procedure CodeNames;
    /// <summary>A computed name is `computed`, a font taken from another font is `copied`; a comment, a string and a comparison
    /// are neither.</summary>
    [Test] procedure CodeNotKnown;
    /// <summary>A constant hidden by a parameter of the same name, and one of a unit that is not used, are not taken.</summary>
    [Test] procedure ConstantOutOfReach;
    /// <summary>Not installed, spelled differently and used once are marked; a normal font is not marked.</summary>
    [Test] procedure Marks;
    /// <summary>The size and style table of a font adds up to its places.</summary>
    [Test] procedure SizeTable;
    /// <summary>The reverse list names the fonts of each unit.</summary>
    [Test] procedure ByUnit;
    /// <summary>Text output names the fonts, says that only places that set a font count, and --places adds path:line.</summary>
    [Test] procedure TextOutput;
    /// <summary>The page is 7-bit, fetches nothing, knows light and dark, and shows path:line on a draglint:// link.</summary>
    [Test] procedure HtmlPage;
    /// <summary>--root reads a folder, also a form without a unit.</summary>
    [Test] procedure FolderMode;
    /// <summary>A damaged binary form is named as a problem, the rest is still reported, and the exit code is 2 (2.11).</summary>
    [Test] procedure DamagedFormIsNamed;
    /// <summary>Usage errors exit 2, an unknown flag 3.</summary>
    [Test] procedure UsageErrors;
    /// <summary>sbom --fonts writes CycloneDX 1.7 with one external file component per font; without the flag nothing changes.</summary>
    [Test] procedure SbomExternalComponents;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  PROGRAM_TEXT =
    'program SampleD5;'#13#10 +
    'uses'#13#10 +
    '  Forms,'#13#10 +
    '  SampleMain in ''SampleMain.pas'' {FormMain},'#13#10 +
    '  SampleChild in ''SampleChild.pas'' {FormChild},'#13#10 +
    '  SampleBin in ''SampleBin.pas'' {FormBin},'#13#10 +
    '  SampleNames in ''SampleNames.pas'';'#13#10 +
    'begin'#13#10'end.'#13#10;
  { line numbers matter: the tests name them }
  MAIN_DFM =
    'object FormMain: TFormMain'#13#10 +                         // 1
    '  Caption = ''Font.Name = ''''Trap One'''''''#13#10 +       // 2
    '  Font.Charset = DEFAULT_CHARSET'#13#10 +
    '  Font.Color = clWindowText'#13#10 +
    '  Font.Height = -11'#13#10 +
    '  Font.Name = ''MS Sans Serif'''#13#10 +                    // 6
    '  Font.Style = []'#13#10 +
    '  PixelsPerInch = 96'#13#10 +
    '  object PanelTop: TPanel'#13#10 +
    '    object LabelTitle: TLabel'#13#10 +
    '      Font.Charset = ANSI_CHARSET'#13#10 +
    '      Font.Height = -19'#13#10 +
    '      Font.Name = ''Arial'''#13#10 +                        // 13
    '      Font.Style = [fsBold, fsItalic]'#13#10 +
    '      ParentFont = False'#13#10 +
    '    end'#13#10 +
    '    object LabelPlain: TLabel'#13#10 +
    '      ParentFont = True'#13#10 +
    '    end'#13#10 +
    '  end'#13#10 +
    '  object MemoText: TMemo'#13#10 +
    '    Lines.Strings = ('#13#10 +
    '      ''Font.Name = ''''Trap Two'''''')'#13#10 +
    '  end'#13#10 +
    '  object Grid: TSampleGrid'#13#10 +
    '    CaptionFont.Name = ''Arial'''#13#10 +                   // 26
    '    HeaderFontName = ''Arial'''#13#10 +                     // 27
    '    Style.Font.Height = -13'#13#10 +
    '    Style.Font.Name = ''Zz Sample Nowhere'''#13#10 +        // 29
    '    TitleFont.Name = ''ARIAL'''#13#10 +                     // 30
    '    Columns = <'#13#10 +
    '      item'#13#10 +
    '        Width = 20'#13#10 +
    '      end'#13#10 +
    '      item'#13#10 +
    '        Title.Font.Height = -11'#13#10 +
    '        Title.Font.Name = ''Arial'''#13#10 +                // 37
    '      end>'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
  CHILD_DFM =
    'inherited FormChild: TFormChild'#13#10 +
    '  inherited PanelTop: TPanel'#13#10 +
    '    inherited LabelTitle: TLabel'#13#10 +
    '      Font.Style = [fsUnderline]'#13#10 +                   // 4
    '    end'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
  BIN_DFM =
    'object FormBin: TFormBin'#13#10 +
    '  object EditCode: TEdit'#13#10 +
    '    Font.Height = -13'#13#10 +
    '    Font.Name = ''Courier New'''#13#10 +
    '    Font.Style = []'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
  FORM_UNIT =
    'unit %s;'#13#10'interface'#13#10'uses Forms, StdCtrls;'#13#10'type'#13#10'  T%s = class(%s)'#13#10'  end;'#13#10 +
    'implementation'#13#10'{$R *.dfm}'#13#10'end.'#13#10;
  NAMES_UNIT =
    'unit SampleNames;'#13#10'interface'#13#10'const'#13#10'  cReportFont = ''Arial'';'#13#10'  cShadow = ''Arial'';'#13#10 +
    '  cTyped: string = ''Arial'';'#13#10'implementation'#13#10'end.'#13#10;
  HIDDEN_UNIT = 'unit SampleHidden;'#13#10'interface'#13#10'const'#13#10'  cHidden = ''Arial'';'#13#10'implementation'#13#10'end.'#13#10;
  MAIN_UNIT =
    'unit SampleMain;'#13#10 +
    'interface'#13#10 +
    'uses Forms, StdCtrls, SampleNames;'#13#10 +
    'type'#13#10 +
    '  TFormMain = class(TForm)'#13#10 +
    '  end;'#13#10 +
    'implementation'#13#10 +
    'uses SampleHiddenNot;'#13#10 +
    '{$R *.dfm}'#13#10 +
    'procedure TFormMain.Paint(const cShadow: string);'#13#10 +
    'begin'#13#10 +
    '  LabelLit.Font.Name := ''Arial'';'#13#10 +                      // 12
    '  LabelConst.Font.Name := cReportFont;'#13#10 +
    '  LabelQual.Font.Name := SampleNames.cReportFont;'#13#10 +
    '  LabelJoin.Font.Name := ''Cour'' + ''ier New'';'#13#10 +
    '  with LabelWith.Font do begin Size := 8; Name := ''Arial''; end;'#13#10 +
    '  with LabelOuter do Font.Name := ''Arial'';'#13#10 +
    '  LabelComp.Font.Name := GetFontName(1);'#13#10 +
    '  LabelShadow.Font.Name := cShadow;'#13#10 +
    '  LabelHidden.Font.Name := cHidden;'#13#10 +
    '  LabelCopy.Font.Name := LabelLit.Font.Name;'#13#10 +
    '  LabelAssign.Font.Assign(LabelLit.Font);'#13#10 +
    '  LabelSame.Font := LabelLit.Font;'#13#10 +
    '  // LabelC1.Font.Name := ''Trap Three'';'#13#10 +
    '  { LabelC2.Font.Name := ''Trap Four''; }'#13#10 +
    '  Caption := ''LabelC3.Font.Name := ''''Trap Five'''';'';'#13#10 +
    '  if LabelLit.Font.Name = ''Trap Six'' then Exit;'#13#10 +
    '  with LabelOther do Name := ''TrapSeven'';'#13#10 +
    '  TLabel(Sender).Font.Name := ''Arial'';'#13#10 +
    '  LabelTyped.Font.Name := cTyped;'#13#10 +
    'end;'#13#10 +
    'end.'#13#10;

procedure WriteBinaryDfm(const pPath, pText: string);
begin
  var Source:= TStringStream.Create(pText, TEncoding.ASCII);
  var Target:= TFileStream.Create(pPath, fmCreate);
  try
    ObjectTextToResource(Source, Target);
  finally
    Target.Free;
    Source.Free;
  end;
end;

function ParsedObject(const pText: string): TJSONObject;
begin
  var Value:= TJSONObject.ParseJSONValue(pText);
  if Value is not TJSONObject then
  begin
    Value.Free;
    Assert.Fail('no JSON object: ' + pText);
  end;
  Result:= TJSONObject(Value);
end;

procedure TDLV270FontReportTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v270-fonts27');
  FProject:= TPath.Combine(FWork, 'SampleD5.dpr');
  TDLWorkDir.WriteAsciiCrlf(FProject, PROGRAM_TEXT);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'SampleMain.pas'), MAIN_UNIT);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'SampleMain.dfm'), MAIN_DFM);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'SampleChild.pas'), Format(FORM_UNIT, ['SampleChild', 'FormChild', 'TFormMain']));
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'SampleChild.dfm'), CHILD_DFM);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'SampleBin.pas'), Format(FORM_UNIT, ['SampleBin', 'FormBin', 'TForm']));
  WriteBinaryDfm(TPath.Combine(FWork, 'SampleBin.dfm'), BIN_DFM);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'SampleNames.pas'), NAMES_UNIT);
  { a unit beside the project that no unit uses, and a form without a unit: only --root reads them }
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'SampleHidden.pas'), HIDDEN_UNIT);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'SampleLoose.dfm'), 'object Loose: TLoose'#13#10'  Font.Name = ''Verdana'''#13#10'end'#13#10);
  var R:= TDLEngine.Run(['font-report', '--project', FProject, '--json'], FWork);
  if R.ExitCode = 0 then
    FReport:= ParsedObject(R.StdOut);
end;

procedure TDLV270FontReportTest.TearDownFixture;
begin
  FReport.Free;
  TDLWorkDir.Drop(FWork);
end;

function TDLV270FontReportTest.Place(const pList, pComponent, pProperty: string): TJSONObject;
begin
  Assert.IsNotNull(FReport, 'font-report --json did not run');
  Result:= nil;
  for var Item: TJSONValue in FReport.GetValue<TJSONArray>(pList) do
    if (Item.GetValue<string>('component') = pComponent) and (Item.GetValue<string>('property') = pProperty) and
      (Item.GetValue<string>('source') <> 'code') then
      Exit(TJSONObject(Item));
end;

function TDLV270FontReportTest.Font(const pName: string): TJSONObject;
begin
  Assert.IsNotNull(FReport, 'font-report --json did not run');
  Result:= nil;
  for var Item: TJSONValue in FReport.GetValue<TJSONArray>('fonts') do
    if Item.GetValue<string>('name') = pName then
      Exit(TJSONObject(Item));
  Assert.Fail('font not listed: ' + pName);
end;

{ The number of code rows of a list whose component is pComponent. }
function TDLV270FontReportTest.CodePlaces(const pList, pComponent: string): Integer;
begin
  Assert.IsNotNull(FReport, 'font-report --json did not run');
  Result:= 0;
  for var Item: TJSONValue in FReport.GetValue<TJSONArray>(pList) do
    if (Item.GetValue<string>('source') = 'code') and (Item.GetValue<string>('component') = pComponent) then
      Inc(Result);
end;

procedure TDLV270FontReportTest.ProgramWithoutDproj;
begin
  Assert.IsNotNull(FReport, 'font-report --json did not run');
  Assert.AreEqual('font-report/1', FReport.GetValue<string>('schema'));
  Assert.AreEqual(3, FReport.GetValue<Integer>('summary.forms_read'), 'forms');
  Assert.AreEqual(1, FReport.GetValue<Integer>('summary.binary_forms'), 'binary forms');
  Assert.AreEqual(5, FReport.GetValue<Integer>('summary.units_read'), 'the program and its four units');
end;

procedure TDLV270FontReportTest.FormProperties;

  procedure Check(const pComponent, pProperty, pFont: string; pLine: Integer);
  begin
    var P:= Place('places', pComponent, pProperty);
    Assert.IsNotNull(P, 'missing place ' + pComponent + ' ' + pProperty);
    Assert.AreEqual(pFont, P.GetValue<string>('font'), pComponent);
    Assert.AreEqual(pLine, P.GetValue<Integer>('line'), pComponent + ' ' + pProperty);
    Assert.AreEqual('SampleMain', P.GetValue<string>('unit'));
    Assert.AreEqual('FormMain', P.GetValue<string>('form'));
  end;

begin
  Check('FormMain', 'Font', 'MS Sans Serif', 6);
  Check('PanelTop.LabelTitle', 'Font', 'Arial', 13);
  Check('Grid', 'CaptionFont', 'Arial', 26);  // dl:ok large-magic-number@28a5 -- 2026-12-24 FONTS27: the expected line number
  Check('Grid', 'HeaderFontName', 'Arial', 27);  // dl:ok large-magic-number@02da -- 2026-12-24 FONTS27: the expected line number
  Check('Grid', 'Style.Font', 'Zz Sample Nowhere', 29);  // dl:ok large-magic-number@6f5f -- 2026-12-24 FONTS27: the expected line number
  Check('Grid', 'TitleFont', 'ARIAL', 30);
  Check('Grid.Columns[1]', 'Title.Font', 'Arial', 37);  // dl:ok large-magic-number@89e8 -- 2026-12-24 FONTS27: the expected line number
  var Title:= Place('places', 'PanelTop.LabelTitle', 'Font');
  Assert.AreEqual('14', Title.GetValue<string>('size'));
  Assert.AreEqual('fsBold, fsItalic', Title.GetValue<string>('style'));
  Assert.AreEqual('ANSI_CHARSET', Title.GetValue<string>('charset'));
end;

procedure TDLV270FontReportTest.ParentFontAndTextAreNoPlaces;
begin
  Assert.IsNotNull(FReport, 'font-report --json did not run');
  Assert.IsNull(Place('places', 'PanelTop.LabelPlain', 'Font'));
  Assert.IsNull(Place('without_name', 'PanelTop.LabelPlain', 'Font'));
  Assert.IsFalse(FReport.ToString.Contains('Trap'), 'text that only looks like a font');
end;

procedure TDLV270FontReportTest.BinaryForm;
begin
  var P:= Place('places', 'EditCode', 'Font');
  Assert.IsNotNull(P, 'the binary form');
  Assert.AreEqual('Courier New', P.GetValue<string>('font'));
  Assert.AreEqual('dfm-binary', P.GetValue<string>('source'));
  Assert.AreEqual('10', P.GetValue<string>('size'));
end;

procedure TDLV270FontReportTest.InheritedStyleWithoutName;
begin
  var P:= Place('without_name', 'PanelTop.LabelTitle', 'Font');
  Assert.IsNotNull(P, 'the inherited label');
  Assert.AreEqual('SampleChild', P.GetValue<string>('unit'));
  Assert.AreEqual('fsUnderline', P.GetValue<string>('style'));
  Assert.AreEqual(4, P.GetValue<Integer>('line'));
end;

procedure TDLV270FontReportTest.CodeNames;
begin
  for var Name in ['LabelLit', 'LabelConst', 'LabelQual', 'LabelJoin', 'LabelWith', 'LabelOuter', 'TLabel(Sender)', 'LabelTyped'] do
    Assert.AreEqual(1, CodePlaces('places', Name), Name);
  for var Item: TJSONValue in FReport.GetValue<TJSONArray>('places') do
    if Item.GetValue<string>('component') = 'LabelJoin' then
      Assert.AreEqual('Courier New', Item.GetValue<string>('font'))
    else if Item.GetValue<string>('component') = 'LabelLit' then
      Assert.AreEqual(12, Item.GetValue<Integer>('line'));
end;

procedure TDLV270FontReportTest.CodeNotKnown;
begin
  Assert.AreEqual(1, CodePlaces('not_known', 'LabelComp'), 'computed');
  Assert.AreEqual(1, CodePlaces('not_known', 'LabelCopy'), 'the name of another font');
  Assert.AreEqual(1, CodePlaces('not_known', 'LabelAssign'), 'Font.Assign');
  Assert.AreEqual(1, CodePlaces('not_known', 'LabelSame'), 'Font := other font');
  for var Item: TJSONValue in FReport.GetValue<TJSONArray>('not_known') do
    if Item.GetValue<string>('component') = 'LabelComp' then
    begin
      Assert.AreEqual('computed', Item.GetValue<string>('reason'));
      Assert.AreEqual('GetFontName(1)', Item.GetValue<string>('text'));
    end
    else if Item.GetValue<string>('component') = 'LabelAssign' then
      Assert.AreEqual('copied', Item.GetValue<string>('reason'));
  Assert.AreEqual(0, CodePlaces('not_known', 'LabelOther'), 'with LabelOther do Name := is the name of the label');
end;

procedure TDLV270FontReportTest.ConstantOutOfReach;
begin
  Assert.AreEqual(1, CodePlaces('not_known', 'LabelShadow'), 'the parameter hides the constant');
  Assert.AreEqual(1, CodePlaces('not_known', 'LabelHidden'), 'the unit of the constant is not used');
end;

procedure TDLV270FontReportTest.Marks;
begin
  Assert.IsFalse(Font('Zz Sample Nowhere').GetValue<Boolean>('installed'), 'an invented font');
  Assert.IsTrue(Font('Arial').GetValue<Boolean>('installed'), 'Arial is on every Windows');
  Assert.AreEqual('ARIAL', Font('Arial').GetValue<string>('alike[0]'));
  Assert.IsTrue(Font('Zz Sample Nowhere').GetValue<Boolean>('one_place'));
  Assert.IsFalse(Font('Arial').GetValue<Boolean>('one_place'));
  Assert.AreEqual(0, Font('Courier New').GetValue<TJSONArray>('alike').Count);
end;

procedure TDLV270FontReportTest.SizeTable;
begin
  var Arial:= Font('Arial');
  var Sum:= 0;
  var Bold:= 0;
  for var Row: TJSONValue in Arial.GetValue<TJSONArray>('sizes') do
  begin
    Inc(Sum, Row.GetValue<Integer>('places'));
    if (Row.GetValue<string>('size') = '14') and (Row.GetValue<string>('style') = 'fsBold, fsItalic') then
      Bold:= Row.GetValue<Integer>('places');
  end;
  Assert.AreEqual(Arial.GetValue<Integer>('places'), Sum);
  Assert.AreEqual(1, Bold);
end;

procedure TDLV270FontReportTest.ByUnit;
begin
  Assert.IsNotNull(FReport, 'font-report --json did not run');
  var Found:= False;
  for var Item: TJSONValue in FReport.GetValue<TJSONArray>('by_unit') do
    if Item.GetValue<string>('unit') = 'SampleBin' then
    begin
      Found:= True;
      Assert.AreEqual('Courier New', Item.GetValue<string>('fonts[0].name'));
      Assert.AreEqual(1, Item.GetValue<TJSONArray>('fonts').Count);
    end;
  Assert.IsTrue(Found, 'SampleBin');
end;

procedure TDLV270FontReportTest.TextOutput;
begin
  var R:= TDLEngine.Run(['font-report', '--project', FProject], FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  Assert.IsTrue(R.StdOut.Contains('Zz Sample Nowhere'), R.StdOut);
  Assert.IsTrue(R.StdOut.Contains('only places that set a font are counted'), R.StdOut);
  Assert.IsTrue(R.StdOut.Contains('GetFontName(1)'), 'a font that is not known is never left out: ' + R.StdOut);
  Assert.IsFalse(R.StdOut.Contains('SampleMain.dfm:13'), 'places only with --places');
  R:= TDLEngine.Run(['font-report', '--project', FProject, '--places'], FWork);
  Assert.IsTrue(R.StdOut.Contains('SampleMain.dfm:13'), R.StdOut);
end;

procedure TDLV270FontReportTest.HtmlPage;
begin
  var Page:= TPath.Combine(FWork, 'fonts.html');
  var R:= TDLEngine.Run(['font-report', '--project', FProject, '--html', '--output', Page], FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  var Bytes:= TFile.ReadAllBytes(Page);
  for var B in Bytes do
    if B > 126 then  { the last printable 7-bit character }
      Assert.Fail('not 7-bit');
  var Text:= TEncoding.ASCII.GetString(Bytes);
  Assert.IsTrue(Text.Contains('prefers-color-scheme:dark'), 'dark');
  Assert.IsTrue(Text.Contains('default-src ''none'''), 'fetches nothing');
  Assert.IsTrue(Text.Contains('SampleMain.dfm:13</a>'), 'path:line as text');
  Assert.IsTrue(Text.Contains('draglint://open?file='), 'link to the source');
  Assert.IsTrue(Text.Contains('Zz Sample Nowhere') and Text.Contains('GetFontName(1)'), 'fonts and the not known ones');
end;

procedure TDLV270FontReportTest.FolderMode;
begin
  var R:= TDLEngine.Run(['font-report', '--root', FWork, '--json'], FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  Assert.IsTrue(R.StdOut.Contains('"Verdana"'), 'a form without a unit');
  Assert.IsNotNull(FReport, 'font-report --json did not run');
  Assert.IsFalse(FReport.ToString.Contains('Verdana'), 'not part of the project');
end;

procedure TDLV270FontReportTest.DamagedFormIsNamed;
begin
  var Dir:= TDLWorkDir.New('v270-fonts27-bad');
  try
    TFile.WriteAllBytes(TPath.Combine(Dir, 'Broken.dfm'), [$FF, $0A, 0, 1, 2, 3]);  { a resource header with nothing behind it }
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Dir, 'Good.dfm'), 'object Good: TGood'#13#10'  Font.Name = ''Verdana'''#13#10'end'#13#10);
    var R:= TDLEngine.Run(['font-report', '--root', Dir, '--json'], Dir);
    Assert.AreEqual(2, R.ExitCode, R.StdErr);
    var Root:= ParsedObject(R.StdOut);
    try
      Assert.AreEqual(1, Root.GetValue<TJSONArray>('problems').Count);
      Assert.IsTrue(Root.GetValue<string>('problems[0]').Contains('Broken.dfm'));
      Assert.AreEqual(1, Root.GetValue<Integer>('summary.places'));
    finally
      Root.Free;
    end;
  finally
    TDLWorkDir.Drop(Dir);
  end;
end;

procedure TDLV270FontReportTest.UsageErrors;
begin
  Assert.AreEqual(2, TDLEngine.Run(['font-report'], FWork).ExitCode, 'no project');
  Assert.AreEqual(2, TDLEngine.Run(['font-report', '--project', FProject, '--root', FWork], FWork).ExitCode, 'both');
  Assert.AreEqual(2, TDLEngine.Run(['font-report', '--project', FProject, '--json', '--html'], FWork).ExitCode, 'two formats');
  Assert.AreEqual(2, TDLEngine.Run(['font-report', '--project', FProject + 'x'], FWork).ExitCode, 'missing project');
  Assert.AreEqual(3, TDLEngine.Run(['font-report', '--fnord'], FWork).ExitCode, 'unknown flag');
end;

procedure TDLV270FontReportTest.SbomExternalComponents;
begin
  var Db:= TPath.Combine(FWork, 'sample.sqlite');
  Assert.AreEqual(0, TDLEngine.Run(['index', '--project', FProject, '--db', Db], FWork).ExitCode, 'index');
  var Plain:= ParsedObject(TDLEngine.Run(['sbom', '--project', FProject, '--db', Db, '--library-db', 'none'], FWork).StdOut);
  try
    Assert.AreEqual('1.6', Plain.GetValue<string>('specVersion'));
    Assert.IsFalse(Plain.ToString.Contains('isExternal'));
  finally
    Plain.Free;
  end;
  var R:= TDLEngine.Run(['sbom', '--project', FProject, '--db', Db, '--library-db', 'none', '--fonts'], FWork);
  Assert.AreEqual(0, R.ExitCode, R.StdErr);
  var Doc:= ParsedObject(R.StdOut);
  try
    Assert.AreEqual('1.7', Doc.GetValue<string>('specVersion'), 'isExternal exists from 1.7 on');
    var Fonts:= 0;
    for var Item: TJSONValue in Doc.GetValue<TJSONArray>('components') do
      if Item.GetValue<Boolean>('isExternal', False) then
      begin
        Inc(Fonts);
        Assert.AreEqual('file', Item.GetValue<string>('type'));
        Assert.IsNull(TJSONObject(Item).GetValue('licenses'), 'the licence is not known');
      end;
    Assert.AreEqual(4, Fonts, 'Arial (ARIAL is the same font), Courier New, MS Sans Serif, Zz Sample Nowhere');
  finally
    Doc.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV270FontReportTest);

end.