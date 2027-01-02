unit DLT.V300formv15.Page;

/// <summary>What the form check page asks and reads, and that its texts fit.</summary>
/// <remarks>Runs inside the tester, windows on a desktop of their own. Category v300formv15.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Questions, answers and layout.</summary>
  [TestFixture]
  [Category('v300formv15')]
  TDLTV300FormPageTest = class
  public
    /// <summary>Fields that do not fit together are refused with a sentence.</summary>
    [Test]
    [TestCase('Nothing', '||||', '|')]
    [TestCase('StandsIn', '|||Fira Code=Consolas; Lato=Arial|', '|')]
    [TestCase('StandsInForNothing', '|||Lato|Missing=Installed', '|')]
    [TestCase('StandsInHalf', '|||Fira Code=Consolas;Lato=|Missing=Installed', '|')]
    [TestCase('StandsInQuote', '|||La"to=Arial|Missing=Installed', '|')]
    [TestCase('Font', 'Tahoma|Segoe UI|8=9||', '|')]
    [TestCase('OneFont', 'Tahoma||||name both fonts', '|')]
    [TestCase('SizeAlone', '||8=9||name both fonts too', '|')]
    [TestCase('BadSize', 'Tahoma|Arial|8||old=new', '|')]
    [TestCase('ZeroSize', 'Tahoma|Arial|0=9||old=new', '|')]
    [TestCase('Quote', 'Tah"oma|Arial|||quote', '|')]
    [TestCase('Colon', 'Tahoma:8|Arial|||colon', '|')]
    procedure WhatIfFields(const pFrom, pTo, pSizes, pFontAs, pSays: string);
    /// <summary>The command lines; only the last one writes, and it names each file.</summary>
    [Test] procedure Commands;
    /// <summary>More files than a command line takes give no command.</summary>
    [Test] procedure TooManyFiles;
    /// <summary>The forms come with the most new findings first; what is gone and what is noted stands with its form.</summary>
    [Test] procedure ReadsTheCheck;
    /// <summary>An error, an exit code and an output that is no JSON give the reason.</summary>
    [Test]
    [TestCase('Error', '2|ERROR: form-check: no index|ERROR: form-check: no index', '|')]
    [TestCase('NoJson', '0|hello|gave no answer (exit 0): hello', '|')]
    [TestCase('Empty', '1||gave no answer (exit 1)', '|')]
    procedure SaysWhyThereIsNoAnswer(pExit: Integer; const pOutput, pSays: string);
    /// <summary>Only forms with a number to change are files to write.</summary>
    [Test] procedure ReadsTheRepair;
    /// <summary>Every label and button shows its whole text, nothing lies outside or on another control, in the smallest window of the
    /// console, at each screen scaling.</summary>
    [Test]
    [TestCase('100', '96')]
    [TestCase('125', '120')]
    [TestCase('150', '144')]
    [TestCase('200', '192')]
    procedure TextsFit(pPPI: Integer);
    /// <summary>The page takes the colours of the theme: bright in the light one, dark in the dark one.</summary>
    /// <remarks>DL_SHOT_DIR = a folder that gets the pictures.</remarks>
    [Test] procedure BothThemes;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  System.Types,
  Winapi.Windows,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.Graphics,
  Vcl.Imaging.pngimage,
  Vcl.StdCtrls,
  DLT.GuiDriver,
  DragLint.Plugin.WindowFit,
  DRagLint.Console.FormCheck,
  DRagLint.Console.FormCheckData,
  DRagLint.UI.Theme;

const
  NARROW = 736; { the page in a window of the least width the console allows, at 96 dpi }

procedure TDLTV300FormPageTest.WhatIfFields(const pFrom, pTo, pSizes, pFontAs, pSays: string);
begin
  var Change:= Default(TDLFormWhatIf);
  Change.FontFrom:= pFrom;
  Change.FontTo:= pTo;
  Change.Sizes:= pSizes;
  Change.FontAs:= pFontAs;
  if pSays = '' then
    Assert.AreEqual('', Change.Problem)
  else
    Assert.Contains(Change.Problem, pSays);
end;

procedure TDLTV300FormPageTest.Commands;
begin
  var Change:= Default(TDLFormWhatIf);
  Assert.AreEqual('form-check --db C:\p\a.sqlite --pages "C:\t t" --json', FormCheckArgs('C:\p\a.sqlite', Change, 'C:\t t'));
  Change.FontFrom:= 'Tahoma';
  Change.FontTo:= 'Segoe UI';
  Change.Sizes:= '8=9';
  Change.Scale:= 150;
  Change.Growth:= 30;
  Assert.AreEqual('form-check --db a.sqlite --font-change "Tahoma:8=Segoe UI:9" --scale 150 --text-growth 30 --pages t --json', FormCheckArgs('a.sqlite', Change, 't'));
  Change:= Default(TDLFormWhatIf);
  Change.Compiler:= '5';
  Change.FontAs:= 'Fira Code=Consolas;Lato=Arial';
  Assert.AreEqual('form-check --db a.sqlite --target-compiler 5 --font-as "Fira Code=Consolas;Lato=Arial" --pages t --json', FormCheckArgs('a.sqlite', Change, 't'));
  Assert.AreEqual('form-realign --db a.sqlite --form uA.dfm --target-compiler 5 --html --output p.html --json', RepairPreviewArgs('a.sqlite', 'uA.dfm', 'p.html', '5'));
  Assert.AreEqual('form-realign --db a.sqlite --form uA.dfm --target-compiler 5 --apply --json', RepairApplyArgs('a.sqlite', ['uA.dfm'], '5'));
  Assert.AreEqual('form-realign --db a.sqlite --html --output p.html --json', RepairPreviewArgs('a.sqlite', '', 'p.html'));
  Assert.AreEqual('form-realign --db a.sqlite --form uA.dfm --html --output p.html --json', RepairPreviewArgs('a.sqlite', 'uA.dfm', 'p.html'));
  Assert.AreEqual('form-realign --db a.sqlite --form "C:\a b\uA.dfm;C:\a b\uB.dfm" --apply --json', RepairApplyArgs('a.sqlite', ['C:\a b\uA.dfm', 'C:\a b\uB.dfm']));
  Assert.AreEqual('', RepairApplyArgs('a.sqlite', nil), 'without files it would mean every form');
end;

procedure TDLTV300FormPageTest.TooManyFiles;
begin
  var Files: TArray<string>;
  SetLength(Files, 1000);
  for var I:= 0 to High(Files) do
    Files[I]:= Format('C:\project\with\a\long\path\uForm%d.dfm', [I]);
  Assert.AreEqual('', RepairApplyArgs('a.sqlite', Files));
  Assert.AreNotEqual('', RepairApplyArgs('a.sqlite', Copy(Files, 0, 100)), 'control');
end;

procedure TDLTV300FormPageTest.ReadsTheCheck;
begin
  var Answer:= FormAnswerOf(0, 'a note'#13#10'{"what_if":["texts 10 % longer"],"not_read":["C:\\p\\uBad.dfm"],"notes":["n"],"forms":['
    + '{"name":"Clean","file":"c.dfm","page":"c.html","findings":[],"notes":["touches nothing"],"gone":[]},'
    + '{"name":"Old","file":"o.dfm","findings":[{"no":1,"rule":"r","change":"kept","control":"A","line":4,"message":"m"},{"no":2,"rule":"r","change":"unsure","control":"B","line":5,"message":"m"}]},'
    + '{"name":"Made","file":"m.dfm","findings":[{"no":1,"rule":"r","change":"new","control":"L","line":7,"message":"text"}],"gone":["line 3 r: x"]}]}'#13#10);
  Assert.IsTrue(Answer.IsRead, Answer.Problem);
  Assert.AreEqual('Made Old Clean', Format('%s %s %s', [Answer.Forms[0].Name, Answer.Forms[1].Name, Answer.Forms[2].Name]));
  Assert.AreEqual('L 7 text', Format('%s %d %s', [Answer.Forms[0].Findings[0].Control, Answer.Forms[0].Findings[0].Line, Answer.Forms[0].Findings[0].MessageText]));
  Assert.AreEqual('no longer a finding: line 3 r: x', string.Join('|', Answer.Forms[0].Notes));
  Assert.AreEqual('c.html touches nothing', Answer.Forms[2].Page + ' ' + Answer.Forms[2].Notes[0]);
  Assert.AreEqual('could not be read: C:\p\uBad.dfm|n', string.Join('|', Answer.Notes));
  Assert.AreEqual('3 finding(s) in 3 form(s), 1 new; what if: texts 10 % longer; 2 note(s) in the row of all forms', Answer.Summary);
end;

procedure TDLTV300FormPageTest.SaysWhyThereIsNoAnswer(pExit: Integer; const pOutput, pSays: string);
begin
  var Answer:= FormAnswerOf(pExit, pOutput);
  Assert.IsFalse(Answer.IsRead);
  Assert.Contains(Answer.Summary, pSays);
  Assert.Contains(RepairAnswerOf(pExit, pOutput).Problem, pSays);
end;

procedure TDLTV300FormPageTest.ReadsTheRepair;
begin
  var Answer:= RepairAnswerOf(0, '{"findings":3,"repaired":1,"backups":["b1"],"forms":[{"file":"C:\\a.dfm","changes":[{"control":"L"}]},{"file":"C:\\refused.dfm","changes":[]}]}');
  Assert.IsTrue(Answer.IsRead, Answer.Problem);
  Assert.AreEqual('3 1 b1 C:\a.dfm', Format('%d %d %s %s', [Answer.Findings, Answer.Repaired, string.Join(',', Answer.Backups), string.Join(',', Answer.Files)]));
end;

type
  TOpenControl = class(TControl);

procedure CheckPanel(const pPanel: TWinControl);
begin
  var Texts:= 0;
  for var I:= 0 to pPanel.ControlCount - 1 do
  begin
    var Control:= pPanel.Controls[I];
    Assert.IsTrue(pPanel.ClientRect.Contains(Control.BoundsRect.TopLeft) and (Control.BoundsRect.Right <= pPanel.ClientWidth) and (Control.BoundsRect.Bottom <= pPanel.ClientHeight),
      Format('%s ends at %d of %d', [Control.Name, Control.BoundsRect.Right, pPanel.ClientWidth]));
    if (Control is TLabel) or (Control is TButton) then
    begin
      Inc(Texts);
      var Needs:= WidestText(TOpenControl(Control).Font, [string(TOpenControl(Control).Caption).Replace('&', '')]) + (if Control is TButton then TOpenControl(Control).ScaleValue(BUTTON_EXTRA) else 0);
      Assert.IsTrue(Control.Width >= Needs, Format('%s is %d wide and needs %d', [Control.Name, Control.Width, Needs]));
    end;
    for var J:= I + 1 to pPanel.ControlCount - 1 do
      Assert.IsFalse(Control.BoundsRect.IntersectsWith(pPanel.Controls[J].BoundsRect), Control.Name + ' lies on ' + pPanel.Controls[J].Name);
  end;
  Assert.AreEqual(12, Texts, 'control: labels and buttons looked at');
end;

{ A window of the least width with the page on it, for as long as pDo runs. }
procedure WithPage(pPPI: Integer; const pDo: TProc<TForm, TDLFormCheckPage>);
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var Form:= TForm.CreateNew(nil);
      var Old:= Application.Handle;
      try
        Application.Handle:= Form.Handle; { a frame without a parent takes this window; the tester has none }
        Form.Font.Name:= 'Segoe UI';
        Form.Font.Size:= 9;
        var Page:= TDLFormCheckPage.Create(Form);
        Page.Parent:= Form;
        Page.Align:= alClient;
        Form.ScaleForPPI(pPPI);
        Form.ClientWidth:= MulDiv(NARROW, pPPI, USER_DEFAULT_SCREEN_DPI);
        Form.ClientHeight:= MulDiv(400, pPPI, USER_DEFAULT_SCREEN_DPI);
        Form.Show;
        Application.ProcessMessages;
        pDo(Form, Page);
      finally
        Application.Handle:= Old;
        Form.Free;
      end;
    end);
end;

procedure TDLTV300FormPageTest.TextsFit(pPPI: Integer);
begin
  WithPage(pPPI,
    procedure(pForm: TForm; pPage: TDLFormCheckPage)
    begin
      CheckPanel(pPage.pnlOptions);
    end);
end;

{ How bright the window is, 0 to 255, on average. }
function BrightnessOf(const pForm: TForm; const pShotName: string): Integer;
begin
  var Shot:= Vcl.Graphics.TBitmap.Create;
  try
    Shot.PixelFormat:= pf32bit;
    Shot.SetSize(pForm.Width, pForm.Height);
    pForm.PaintTo(Shot.Canvas, 0, 0);
    var Folder:= System.SysUtils.GetEnvironmentVariable('DL_SHOT_DIR');
    if Folder <> '' then
    begin
      var Png:= TPngImage.Create;
      try
        Png.Assign(Shot);
        Png.SaveToFile(TPath.Combine(Folder, pShotName + '.png'));
      finally
        Png.Free;
      end;
    end;
    var Sum: Int64:= 0;
    for var Y:= 0 to Shot.Height - 1 do
    begin
      var Pixel: PRGBQuad:= Shot.ScanLine[Y];
      for var X:= 0 to Shot.Width - 1 do
      begin
        Inc(Sum, (Pixel.rgbRed + Pixel.rgbGreen + Pixel.rgbBlue) div 3);
        Inc(Pixel);
      end;
    end;
    Result:= Sum div (Shot.Width * Shot.Height);
  finally
    Shot.Free;
  end;
end;

procedure TDLTV300FormPageTest.BothThemes;
begin
  var Old:= TDLTheme.Mode;
  var Light:= 0;
  var Dark:= 0;
  try
    TDLTheme.ForceMode(dtmLight);
    WithPage(USER_DEFAULT_SCREEN_DPI, procedure(pForm: TForm; pPage: TDLFormCheckPage) begin Light:= BrightnessOf(pForm, 'form-check-light'); end);
    TDLTheme.ForceMode(dtmDark);
    WithPage(USER_DEFAULT_SCREEN_DPI, procedure(pForm: TForm; pPage: TDLFormCheckPage) begin Dark:= BrightnessOf(pForm, 'form-check-dark'); end);
  finally
    TDLTheme.ForceMode(Old);
  end;
  Assert.IsTrue((Light > 180) and (Light < 255), Format('light: brightness %d', [Light]));
  Assert.IsTrue((Dark > 0) and (Dark < 90), Format('dark: brightness %d', [Dark]));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV300FormPageTest);

end.