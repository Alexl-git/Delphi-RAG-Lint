unit DLT.V315formscale.Rule;

/// <summary>dfm-scaled-at-load and the three commands that know the step, on a small indexed project: lint-all, form-check, font-replace, form-realign.</summary>
/// <remarks>A line of Segoe UI of 12 pixels is 15 pixels high, of Tahoma of 11 pixels 13; the test measures nothing itself. Category v315formscale.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The command line.</summary>
  [TestFixture]
  [Category('v315formscale')]
  TDLTV315RuleTest = class
  strict private
    FWork: string;
    procedure Put(const pName, pText, pAncestor: string);
    function PathOf(const pFile: string): string;
    procedure Index(const pMore: TArray<string>);
    function Run(const pArgs: TArray<string>; pExit: Integer = 0): string;
    function Lint(const pMore: TArray<string>): string;
    function Realign(const pMore: TArray<string>; pExit: Integer = 0): string;
  public
    /// <summary>Writes the forms and indexes them and the small library.</summary>
    [Setup] procedure Setup;
    /// <summary>Removes the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>For Delphi 5: an error where a control leaves the window, a warning where none does and where the controls become smaller.</summary>
    [Test] procedure Levels;
    /// <summary>Silent for Delphi 13, for Delphi 7, and at the forms that are not multiplied or grow with their controls.</summary>
    [Test] procedure Silent;
    /// <summary>The index of a Delphi 5 project says it; no switch is needed.</summary>
    [Test] procedure CompilerOfTheIndex;
    /// <summary>A font that is not installed is not judged; with a font that stands in for it, from the configuration, it is.</summary>
    [Test] procedure FontOfTheConfiguration;
    /// <summary>form-check tells what loading does to a form, in text and JSON, and draws the control where it is then.</summary>
    [Test] procedure FormCheckShowsTheLoadedForm;
    /// <summary>--font-as and a wrong --target-compiler.</summary>
    [Test] procedure FormCheckFlags;
    /// <summary>font-replace warns when the TextHeight it leaves makes Delphi 5 multiply the form; for Delphi 13 it does not.</summary>
    [Test] procedure FontReplaceWarns;
    /// <summary>form-realign writes Scaled = False and repairs the cut text of the same form; the finding is gone, --undo gives back the bytes.</summary>
    [Test] procedure RealignSwitchesScaledOff;
    /// <summary>The same in a binary form.</summary>
    [Test] procedure RealignInABinaryForm;
    /// <summary>A text that has its room after loading is not repaired; for Delphi 13 it is.</summary>
    [Test] procedure RealignLeavesWhatLoadingCures;
    /// <summary>The line belongs into the ancestor, and code that scales controls stops the repair.</summary>
    [Test] procedure RealignRefuses;
  end;

implementation

// positive-control: dfm-scaled-at-load

uses
  System.Classes,
  System.IOUtils,
  System.StrUtils,
  System.SysUtils,
  Winapi.Windows,
  Vcl.Graphics,
  DLT.Engine,
  DLT.Paths,
  DLT.WorkDir;

const
  AREA = 'v315formscale';
  RULE = 'dfm-scaled-at-load';
  APP = 'app';
  PROJECT = 'app\App.dpr';
  DB = 'app.sqlite';
  LIBRARY_DB = 'lib.sqlite';
  LONG_TEXT = 'Number of the customer';
  OUTER = 'Width = 408;Height = 249;';
  INNER = 'ClientWidth = 400;ClientHeight = 222;';
  SEGOE = 'Font.Height = -12;Font.Name = ''Segoe UI'';';
  { ends at 388 of 392 pixels; multiplied by 15/13 at 448 }
  RIGHT_BUTTON = 'object BtnRight: TButton;Left = 300;Top = 20;Width = 88;Height = 25;Caption = ''Save'';end;';
  LEFT_BUTTON = 'object BtnLeft: TButton;Left = 10;Top = 20;Width = 88;Height = 25;Caption = ''Save'';end;';

function ForDelphi5: TArray<string>;
begin
  Result:= ['--target-compiler', '5'];
end;

function FormOf(const pName, pHead, pObjects: string): string;
begin
  Result:= ('object ' + pName + ': T' + pName + ';' + pHead + pObjects + 'end;').Replace(';', #13#10);
end;

{ A label of a fixed width that is pLess pixels narrower than its text. }
function NarrowLabel(pLess: Integer): string;
begin
  var Bitmap:= TBitmap.Create;
  try
    Bitmap.Canvas.Font.Name:= 'Segoe UI';
    Bitmap.Canvas.Font.Height:= -12;
    Result:= Format('object LblNarrow: TLabel;Left = 10;Top = 60;Width = %d;Height = 17;AutoSize = False;Caption = ''%s'';end;',
      [Bitmap.Canvas.TextWidth(LONG_TEXT) - pLess, LONG_TEXT]);
  finally
    Bitmap.Free;
  end;
end;

procedure TDLTV315RuleTest.Put(const pName, pText, pAncestor: string);
const
  CODE = 'unit u%0:s;'#10'interface'#10'uses Vcl.Forms, Vcl.StdCtrls%2:s;'#10'type'#10'  T%0:s = class(%1:s)'#10'  end;'#10'var'#10'  %0:s: T%0:s;'#10 +
    'implementation'#10'{$R *.dfm}'#10'end.'#10;
begin
  TFile.WriteAllText(PathOf(APP + '\u' + pName + '.dfm'), pText, TEncoding.ASCII);
  TFile.WriteAllText(PathOf(APP + '\u' + pName + '.pas'), Format(CODE, [pName, if pAncestor = '' then 'TForm' else 'T' + pAncestor,
    if pAncestor = '' then '' else ', u' + pAncestor]).Replace(#10, #13#10), TEncoding.ASCII);
end;

function TDLTV315RuleTest.PathOf(const pFile: string): string;
begin
  Result:= TPath.Combine(FWork, pFile);
end;

procedure TDLTV315RuleTest.Index(const pMore: TArray<string>);
begin
  var Names: TArray<string>:= nil;
  for var Path in TDirectory.GetFiles(PathOf(APP), '*.pas') do
    Names:= Names + [Format('  %0:s in ''%0:s.pas''', [TPath.GetFileNameWithoutExtension(Path)])];
  { only the index of a project knows its Delphi }
  TFile.WriteAllText(PathOf(PROJECT), 'program App;'#13#10'uses'#13#10 + string.Join(','#13#10, Names) + ';'#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);
  var Arguments: TArray<string>:= ['index', '--project', PathOf(PROJECT), '--db', PathOf(DB)];
  var Ran:= TDLEngine.Run(Arguments + pMore, FWork);
  Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
end;

function TDLTV315RuleTest.Run(const pArgs: TArray<string>; pExit: Integer): string;
begin
  var Arguments: TArray<string>:= ['--db', PathOf(DB), '--library-db', PathOf(LIBRARY_DB)];
  var Ran:= TDLEngine.Run(pArgs + Arguments, FWork);
  Assert.AreEqual(pExit, Ran.ExitCode, Ran.Both);
  Result:= if pExit = 0 then Ran.StdOut else Ran.Both;
end;

{ The lines of the rule. lint-all has another exit code when it finds something. }
function TDLTV315RuleTest.Lint(const pMore: TArray<string>): string;
begin
  var Arguments: TArray<string>:= ['lint-all', '--db', PathOf(DB), '--library-db', PathOf(LIBRARY_DB), '--rule', RULE];
  var Ran:= TDLEngine.Run(Arguments + pMore, FWork);
  Result:= '';
  for var Line in Ran.StdOut.Split([#10]) do
    if Line.Contains(RULE) then
      Result:= Result + Line.Trim + #10;
end;

function TDLTV315RuleTest.Realign(const pMore: TArray<string>; pExit: Integer): string;
begin
  var Arguments: TArray<string>:= ['form-realign'];
  Result:= Run(Arguments + pMore, pExit);
end;

procedure TDLTV315RuleTest.Setup;
begin
  FWork:= TDLWorkDir.New(AREA + 'rule');
  TDirectory.CreateDirectory(PathOf(APP));
  TDirectory.Copy(TDLPaths.Repo('tests\lint-project\visualrealign\lib'), PathOf('lib'));
  Put('Leaves', FormOf('Leaves', OUTER + SEGOE + 'PixelsPerInch = 96;TextHeight = 13;', RIGHT_BUTTON + NarrowLabel(30)), '');
  Put('Stays', FormOf('Stays', OUTER + SEGOE + 'PixelsPerInch = 96;TextHeight = 13;', LEFT_BUTTON), '');
  Put('Shrinks', FormOf('Shrinks', OUTER + SEGOE + 'PixelsPerInch = 96;TextHeight = 20;', LEFT_BUTTON), '');
  Put('Grows', FormOf('Grows', INNER + SEGOE + 'PixelsPerInch = 96;TextHeight = 13;', RIGHT_BUTTON + NarrowLabel(8)), '');
  Put('Off', FormOf('Off', OUTER + SEGOE + 'Scaled = False;PixelsPerInch = 96;TextHeight = 13;', RIGHT_BUTTON), '');
  Put('Fits', FormOf('Fits', OUTER + SEGOE + 'PixelsPerInch = 96;TextHeight = 15;', RIGHT_BUTTON), '');
  Put('Missing', FormOf('Missing', OUTER + 'Font.Height = -12;Font.Name = ''No Such Font 77'';PixelsPerInch = 96;TextHeight = 13;', RIGHT_BUTTON), '');
  var LibArgs: TArray<string>:= ['index', PathOf('lib'), '--db', PathOf(LIBRARY_DB)];
  Assert.AreEqual(0, TDLEngine.Run(LibArgs, FWork).ExitCode);
  Index([]);
end;

procedure TDLTV315RuleTest.TearDown;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLTV315RuleTest.Levels;
begin
  var Text:= Lint(['--target-compiler', '5', '--json']) + Lint(ForDelphi5);
  Assert.Contains(Text, 'uLeaves.dfm');
  Assert.Contains(Text, 'TextHeight = 13, but a line of Segoe UI');
  Assert.Contains(Text, 'is 15 px high here, so Delphi 5 multiplies the controls of this form by 15/13');
  Assert.Contains(Text, 'BtnRight (TButton) ends at 448 of ');
  for var Line in Lint(ForDelphi5).Split([#10]) do
    if Line.Contains('uLeaves.dfm') then
      Assert.Contains(Line, 'error')
    else if Line.Contains('uStays.dfm') or Line.Contains('uShrinks.dfm') then
      Assert.Contains(Line, 'warning')
    else
      Assert.AreEqual('', Line);
  Assert.Contains(Text, 'uStays.dfm');
  Assert.Contains(Text, 'uShrinks.dfm');
  Assert.Contains(Text, 'texts can be cut');
end;

procedure TDLTV315RuleTest.Silent;
begin
  var Text:= Lint(ForDelphi5);
  Assert.AreNotEqual('', Text, 'control: the rule runs');
  for var Name in ['uGrows', 'uOff', 'uFits', 'uMissing'] do
    Assert.DoesNotContain(Text, Name);
  Assert.AreEqual('', Lint([]), 'Delphi 13');
  Assert.AreEqual('', Lint(['--target-compiler', '7']), 'Delphi 7');
end;

procedure TDLTV315RuleTest.CompilerOfTheIndex;
begin
  Assert.AreEqual('', Lint([]));
  Index(ForDelphi5);
  Assert.Contains(Lint([]), 'uLeaves.dfm');
end;

procedure TDLTV315RuleTest.FontOfTheConfiguration;
begin
  var Config:= PathOf('lint.json');
  TFile.WriteAllText(Config, '{"target_compiler": "5", "params": {"dfm-scaled-at-load": {"font_as": "no such font 77=Segoe UI"}}}');
  var Text:= Lint(['--config', Config]);
  Assert.Contains(Text, 'uMissing.dfm');
  Assert.Contains(Text, 'uLeaves.dfm');
end;

procedure TDLTV315RuleTest.FormCheckShowsTheLoadedForm;
begin
  var Args: TArray<string>:= ['form-check', '--form', 'uLeaves'];
  var Loaded:= Run(Args + ['--target-compiler', '5']);
  Assert.Contains(Loaded, 'when it is loaded: ');
  Assert.Contains(Loaded, '15/13');
  Assert.Contains(Loaded, '[' + RULE + ']');
  Assert.DoesNotContain(Run(Args), 'when it is loaded');
  var Json:= Run(Args + ['--target-compiler', '5', '--json']);
  Assert.Contains(Json, '"loaded"');
  Args:= ['form-check', '--form', 'uStays'];
  var Page:= PathOf('page.html');
  Run(Args + ['--target-compiler', '5', '--html', Page]);
  Assert.Contains(TFile.ReadAllText(Page), 'When the form is loaded');
end;

procedure TDLTV315RuleTest.FormCheckFlags;
begin
  var Args: TArray<string>:= ['form-check', '--form', 'uMissing', '--target-compiler', '5'];
  Assert.DoesNotContain(Run(Args), '15/13');
  Assert.Contains(Run(Args + ['--font-as', 'No Such Font 77=Segoe UI']), '15/13');
  Assert.Contains(Run(['form-check', '--form', 'uMissing', '--font-as', 'Segoe UI'], 2), '--font-as');
  Assert.Contains(Run(['form-check', '--form', 'uMissing', '--target-compiler', 'none such'], 2), 'none such');
end;

procedure TDLTV315RuleTest.FontReplaceWarns;
const
  WARNED = 'TextHeight = 13 stays, but a line of ';
begin
  Put('Tahoma', FormOf('Tahoma', OUTER + 'Font.Height = -11;Font.Name = ''Tahoma'';PixelsPerInch = 96;TextHeight = 13;', LEFT_BUTTON), '');
  var Args: TArray<string>:= ['font-replace', '--project', PathOf(PROJECT), '--from', 'Tahoma', '--to', 'Segoe UI', '--size-map', '8=9'];
  Index([]);
  Assert.DoesNotContain(Run(Args), WARNED);
  Index(ForDelphi5);
  var Text:= Run(Args);
  Assert.IsTrue(Text.Contains('[' + RULE + ']') or Text.Contains(WARNED), Text);
  Assert.Contains(Text, '15/13');
end;

procedure TDLTV315RuleTest.RealignSwitchesScaledOff;
begin
  var Form:= PathOf(APP + '\uLeaves.dfm');
  var Before:= TFile.ReadAllText(Form);
  var Args: TArray<string>:= ['--form', 'uLeaves.dfm', '--target-compiler', '5'];
  var Text:= Realign(Args);
  Assert.Contains(Text, 'form.Scaled: True -> False');
  Assert.Contains(Text, 'repaired: scaled');
  Assert.Contains(Text, 'LblNarrow.Width');
  Assert.AreEqual(Before, TFile.ReadAllText(Form), 'the preview writes nothing');
  Assert.Contains(Realign(Args + ['--json']), '"scaled_off": true');
  Assert.DoesNotContain(Realign(['--form', 'uLeaves.dfm']), 'form.Scaled', 'Delphi 13');
  Realign(Args + ['--apply']);
  var After:= TFile.ReadAllText(Form);
  Assert.Contains(After, #13#10'Scaled = False'#13#10'PixelsPerInch = 96'#13#10);
  Assert.AreEqual(Integer(Length(Before.Split([#13#10]))) + 1, Integer(Length(After.Split([#13#10]))));
  Index([]);
  Assert.DoesNotContain(Lint(ForDelphi5), 'uLeaves');
  Realign(['--undo']);
  Assert.AreEqual(Before, TFile.ReadAllText(Form));
end;

procedure TDLTV315RuleTest.RealignInABinaryForm;
begin
  var Form:= PathOf(APP + '\uLeaves.dfm');
  var Text:= TBytesStream.Create(TFile.ReadAllBytes(Form));
  var Binary:= TBytesStream.Create;
  try
    ObjectTextToResource(Text, Binary);
    TFile.WriteAllBytes(Form, Copy(Binary.Bytes, 0, Binary.Size));
  finally
    Binary.Free;
    Text.Free;
  end;
  Index([]);
  Realign(['--form', 'uLeaves.dfm', '--target-compiler', '5', '--apply']);
  var Bytes:= TFile.ReadAllBytes(Form);
  Assert.AreEqual($FF, Integer(Bytes[0]), 'still binary');
  Binary:= TBytesStream.Create(Bytes);
  Text:= TBytesStream.Create;
  try
    ObjectResourceToText(Binary, Text);
    Assert.Contains(TEncoding.ASCII.GetString(Text.Bytes, 0, Text.Size), 'Scaled = False');
  finally
    Binary.Free;
    Text.Free;
  end;
end;

procedure TDLTV315RuleTest.RealignLeavesWhatLoadingCures;
begin
  Assert.Contains(Realign(['--form', 'uGrows.dfm']), 'LblNarrow.Width', 'control: Delphi 13 shows the numbers of the file');
  Assert.Contains(Realign(['--form', 'uGrows.dfm', '--target-compiler', '5']), 'findings: 0 in 0 form(s)');
end;

procedure TDLTV315RuleTest.RealignRefuses;
begin
  Put('Heir', FormOf('Heir', 'PixelsPerInch = 96;TextHeight = 13;', 'object BtnHeir: TButton;Left = 20;Top = 100;Width = 75;Height = 25;Caption = ''New'';end;').Replace('object Heir',
    'inherited Heir'), 'Leaves');
  var Code:= TFile.ReadAllText(PathOf(APP + '\uStays.pas')).Replace('{$R *.dfm}', '{$R *.dfm}'#13#10'procedure Larger(pForm: TStays);'#13#10'begin'#13#10'  pForm.ScaleBy(11, 10);'#13#10'end;');
  TFile.WriteAllText(PathOf(APP + '\uStays.pas'), Code, TEncoding.ASCII);
  Index([]);
  var Args: TArray<string>:= ['--target-compiler', '5'];
  var Text:= Realign(Args);
  Assert.Contains(Text, 'NOT REPAIRED: it is multiplied as uLeaves.dfm already');
  Assert.Contains(Text, 'NOT REPAIRED: the code of ustays.pas scales controls itself: it calls scaleby');
  Assert.Contains(Text, 'form.Scaled: True -> False', 'control: the ancestor is repaired');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV315RuleTest);

end.
