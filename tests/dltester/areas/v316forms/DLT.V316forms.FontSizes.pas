unit DLT.V316forms.FontSizes;

/// <summary>2.16 FORMS316. A font size that code works out from the size in the form file, or with MulDiv: font-too-small-to-read and
/// dfm-text-cut judge the size the user sees.</summary>
/// <remarks>RED on the base: the names in SMALL and CUT. Silent: a font that more than one statement changes, a size taken from a font that
/// code changes, a control that is handed to a routine, a member in the sum. Category v316forms.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Font sizes that code works out.</summary>
  [TestFixture]
  [Category('v316forms')]
  TDLTV316FontSizesTest = class
  strict private
    FWork: string;
    FSmall: string; { what font-too-small-to-read says }
    FCut: string; { what dfm-text-cut says }
  public
    /// <summary>Indexes one form and runs both rules.</summary>
    [SetupFixture]
    procedure SetupFixture;
    /// <summary>Removes the folder.</summary>
    [TearDownFixture]
    procedure TearDownFixture;
    /// <summary>The code makes a font too small.</summary>
    /// <param name="pName">The label.</param>
    /// <param name="pOrigin">How the message explains the number.</param>
    [Test]
    [TestCase('OwnFont', 'SmallOwn|The size is SmallOwn.Font.Size - 2, with SmallOwn.Font.Size = 9 (uFonts.dfm, line 15).', '|')]
    [TestCase('FontOfTheForm', 'SmallForm|The size is Font.Size - 4, with Self.Font.Size = 11 (uFonts.dfm, line 7).', '|')]
    [TestCase('With', 'SmallWith|The size is Size - 2, with SmallWith.Font.Size = 9 (uFonts.dfm, line 31).', '|')]
    [TestCase('MulDiv', 'SmallMulDiv|its small letters', '|')]
    procedure TooSmall(const pName, pOrigin: string);
    /// <summary>The size is not known, so nothing is said.</summary>
    /// <param name="pName">The label.</param>
    [Test]
    [TestCase('SetTwice', 'OkTwice')]
    [TestCase('FromAChangedFont', 'OkOther')]
    [TestCase('HandedOn', 'OkHanded')]
    [TestCase('Member', 'OkMember')]
    procedure NotKnown(const pName: string);
    /// <summary>A text that fits in the form file is cut in the size of the code.</summary>
    /// <param name="pName">The label.</param>
    /// <param name="pOrigin">The end of the message.</param>
    [Test]
    [TestCase('Number', 'CutNumber|Cause: font size. The font size is set in line 53 of uFonts.pas.', '|')]
    [TestCase('Sum', 'CutSum|The font size is set in line 54 of uFonts.pas: CutSum.Font.Size + 11, with CutSum.Font.Size = 9 (uFonts.dfm, line 98).', '|')]
    procedure Cut(const pName, pOrigin: string);
    /// <summary>It has room in both sizes, or the size is not known, or only the font of the form file cuts it.</summary>
    /// <param name="pName">The label.</param>
    [Test]
    [TestCase('Fits', 'FitBig')]
    [TestCase('SetTwice', 'CutTwice')]
    [TestCase('SmallerInCode', 'CutInFile')]
    procedure NotCut(const pName: string);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Engine,
  DLT.WorkDir;

const
  AREA = 'v316fonts';
  CRLF = #13#10;
  OWN_FONT = 'Font.Height = -12;Font.Name = ''Calibri'';ParentFont = False';
  ROOMY = 'AutoSize = False;Caption = ''Total amount of the order''';
  NAMES: array[0..12] of string = ('SmallOwn', 'SmallForm', 'SmallWith', 'SmallMulDiv', 'OkTwice', 'OkOther', 'OkHanded', 'OkMember', 'CutNumber', 'CutSum', 'FitBig', 'CutTwice',
    'CutInFile');

{ One label; pMore: lines of the form file with ';' between them. }
function LabelOf(const pName: string; pWidth: Integer; const pMore: string): string;
begin
  Result:= Format('  object %s: TLabel'#10'    Left = 8'#10'    Top = 8'#10'    Width = %d'#10'    Height = 40'#10'    %s'#10'  end'#10, [pName, pWidth, pMore.Replace(';', #10'    ')]);
end;

procedure TDLTV316FontSizesTest.SetupFixture;

  procedure Write(const pFile, pText: string);
  begin
    TFile.WriteAllText(TPath.Combine(FWork, pFile), pText.Replace(#10, CRLF), TEncoding.ASCII);
  end;

  function Lint(const pRule: string): string;
  begin
    Result:= TDLEngine.Run(['lint-all', '--quiet', '--db', TPath.Combine(FWork, 'app.sqlite'), '--rule', pRule, '--enable', pRule, '--library-db', 'none'], FWork).Both;
  end;

begin
  FWork:= TDLWorkDir.New(AREA);
  TDirectory.CreateDirectory(TPath.Combine(FWork, 'src'));
  var Fields:= '';
  for var Name in NAMES do
    Fields:= Fields + '    ' + Name + ': TLabel;'#10;
  Write('src\uFonts.dfm', 'object FontsForm: TFontsForm'#10'  Left = 0'#10'  Top = 0'#10'  ClientHeight = 400'#10'  ClientWidth = 700'#10'  Font.Charset = DEFAULT_CHARSET'#10 +
    '  Font.Height = -15'#10'  Font.Name = ''Calibri'''#10'  PixelsPerInch = 96'#10 +
    LabelOf('SmallOwn', 200, OWN_FONT) + LabelOf('SmallForm', 200, 'Caption = ''Name''') + LabelOf('SmallWith', 200, OWN_FONT) + LabelOf('SmallMulDiv', 200, OWN_FONT) +
    LabelOf('OkTwice', 200, OWN_FONT) + LabelOf('OkOther', 200, OWN_FONT) + LabelOf('OkHanded', 200, OWN_FONT) + LabelOf('OkMember', 200, OWN_FONT) +
    LabelOf('CutNumber', 160, ROOMY + ';' + OWN_FONT) + LabelOf('CutSum', 160, ROOMY + ';' + OWN_FONT) + LabelOf('FitBig', 600, ROOMY + ';' + OWN_FONT) +
    LabelOf('CutTwice', 160, ROOMY + ';' + OWN_FONT) + LabelOf('CutInFile', 60, ROOMY + ';' + OWN_FONT) + 'end'#10);
  Write('src\uFonts.pas', 'unit uFonts;'#10#10'interface'#10#10'uses'#10'  Winapi.Windows, System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;'#10#10'type'#10 +
    '  TFontsForm = class(TForm)'#10 + Fields + '    procedure FormCreate(Sender: TObject);'#10'  private'#10'    FStep: Integer;'#10'  end;'#10#10 +
    'var'#10'  FontsForm: TFontsForm;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'procedure Prepare(const pLabel: TLabel);'#10'begin'#10'  pLabel.Font.Height := -20;'#10'end;'#10#10 +
    'procedure TFontsForm.FormCreate(Sender: TObject);'#10'begin'#10 +
    '  SmallOwn.Font.Size := SmallOwn.Font.Size - 2;'#10'  SmallForm.Font.Size := Font.Size - 4;'#10'  with SmallWith.Font do'#10'    Size := Size - 2;'#10 +
    '  SmallMulDiv.Font.Height := MulDiv(-12, 3, 4);'#10'  OkTwice.Font.Size := OkTwice.Font.Size - 2;'#10'  OkTwice.Font.Size := OkTwice.Font.Size - 2;'#10 +
    '  OkOther.Font.Size := CutNumber.Font.Size - 2;'#10'  Prepare(OkHanded);'#10'  OkHanded.Font.Size := OkHanded.Font.Size - 2;'#10 +
    '  OkMember.Font.Size := OkMember.Font.Size - FStep;'#10 +
    '  CutNumber.Font.Size := 20;'#10'  CutSum.Font.Size := CutSum.Font.Size + 11;'#10'  FitBig.Font.Size := 20;'#10'  CutTwice.Font.Size := 20;'#10'  CutTwice.Font.Size := 22;'#10 +
    '  CutInFile.Font.Size := 4;'#10'end;'#10#10'end.'#10);
  TDLEngine.Run(['index', TPath.Combine(FWork, 'src'), '--db', TPath.Combine(FWork, 'app.sqlite'), '--library-db', 'none'], FWork);
  FSmall:= Lint('font-too-small-to-read');
  FCut:= Lint('dfm-text-cut');
end;

procedure TDLTV316FontSizesTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV316FontSizesTest.TooSmall(const pName, pOrigin: string);
begin
  Assert.Contains(FSmall, 'The code gives ' + pName + ' the font Calibri in 7 pt');
  Assert.Contains(FSmall, pOrigin);
end;

procedure TDLTV316FontSizesTest.NotKnown(const pName: string);
begin
  Assert.Contains(FSmall, 'The code gives SmallOwn ', 'the rule ran');
  Assert.DoesNotContain(FSmall, 'The code gives ' + pName + ' ');
end;

procedure TDLTV316FontSizesTest.Cut(const pName, pOrigin: string);
begin
  Assert.Contains(FCut, pName + ' (TLabel, fixed size)');
  Assert.Contains(FCut, pOrigin);
end;

procedure TDLTV316FontSizesTest.NotCut(const pName: string);
begin
  Assert.Contains(FCut, 'CutNumber (TLabel', 'the rule ran');
  Assert.DoesNotContain(FCut, pName + ' (TLabel');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV316FontSizesTest);

end.
