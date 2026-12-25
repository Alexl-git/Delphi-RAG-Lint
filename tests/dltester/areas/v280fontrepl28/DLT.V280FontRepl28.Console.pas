unit DLT.V280FontRepl28.Console;

/// <summary>font-replace in the DL Console: the page with a box per place, the question before anything is written, the
/// replacement; and the message the page sends.</summary>
/// <remarks>Category v280fontrepl28. The page runs in the real viewer (WebView2) on a desktop of its own.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Console tests of font-replace.</summary>
  [TestFixture]
  [Category('v280fontrepl28')]
  TDLV280FontReplaceConsoleTest = class
  strict private
    FBase, FWork, FProject, FView: string;
    procedure ReplaceOne;
  public
    [Setup] procedure Setup;
    /// <summary>Cancel in the question writes nothing; Run changes exactly the ticked place; the page that is now old is refused.</summary>
    [Test] procedure Gui_ReplaceSelected;
    /// <summary>Without the two font names nothing runs.</summary>
    [Test] procedure Gui_AsksForBothFonts;
    /// <summary>The message carries the plan and the ids; one without a plan, without ids or with an id that is no text is not
    /// valid.</summary>
    [Test] procedure Bridge_Message;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  Winapi.Windows,
  DLT.GuiDriver,
  DLT.Paths,
  DLT.T4e.BuiltExes,
  DLT.Temp,
  DLT.V270Fonts27.PageClick,
  DLT.V280FontRepl28.Sample,
  DragLint.Plugin.ChartHost;

const
  BROWSER_FOLDER = 'browser';
  QUESTION = 'Project: Replace a font';
  WAIT_MS = 60000;
  STEP_MS = 200;

function WaitFor(const pCondition: TFunc<Boolean>): Boolean;
begin
  var Deadline:= GetTickCount64 + WAIT_MS;
  repeat
    if pCondition() then
      Exit(True);
    TThread.Sleep(STEP_MS);
  until GetTickCount64 > Deadline;
  Result:= False;
end;

procedure TDLV280FontReplaceConsoleTest.Setup;
begin
  FBase:= TDLTemp.NewTestDir('V280FontRepl28', 'console');
  FWork:= TPath.Combine(FBase, 'a b');
  TDirectory.CreateDirectory(FWork);
  FView:= TPath.Combine(FBase, 'view\drag-lint-view.exe');
  TDirectory.CreateDirectory(TPath.GetDirectoryName(FView));
  TFile.Copy(ViewHostExe, FView);
  var Loader:= TDLPaths.Repo('third_party\webview2\x64\WebView2Loader.dll');
  TFile.Copy(Loader, TPath.Combine(TPath.GetDirectoryName(FView), TPath.GetFileName(Loader)));
  FProject:= TFontReplSample.WriteTo(FWork);
end;

procedure TDLV280FontReplaceConsoleTest.ReplaceOne;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App:= TDLGuiApp.Create(DlConsoleExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', TPath.Combine(FBase, 'state.json'),
        '--project', FProject, '--view-host', FView]);
      try
        Assert.IsTrue(App.WaitText('lblStatus', 'project opened'), App.Text('lblStatus'));
        App.SelectCombo('cboChartQuestion', QUESTION);
        App.SetText('edtChartTarget', 'Arial');
        App.SetText('edtChartTo', 'Segoe UI');
        App.Click('btnChartShow');
        Assert.IsTrue(WaitFor(function: Boolean begin Result:= App.Enabled('btnChartBack'); end), App.Text('lblStatus') + ' / ' + App.Text('memChartAnswer'));
        var FormA:= TPath.Combine(FWork, 'FrBin.dfm');
        var FormB:= TPath.Combine(FWork, 'FrOld.dfm');
        var OldA:= TFontReplSample.FormText(FormA);
        var OldB:= TFontReplSample.FormText(FormB);
        var Page:= TDLPageClick.Create(TPath.Combine(FBase, BROWSER_FOLDER));
        try
          Assert.IsTrue(Page.Click('Tick none'), 'no box ticked');
          Assert.IsTrue(Page.Click('BinForm.LabelB.Font') or Page.Click('LabelB.Font'), 'the first LabelB is that of FrBin');
          Assert.IsTrue(Page.Click('Replace selected (1)'), 'one place');
          Assert.IsTrue(App.WaitControl('btnConfirmCancel'), 'the question: ' + App.Text('lblStatus'));
          Assert.Contains(App.Text('edtConfirmCommand'), '--from Arial --to "Segoe UI"');
          Assert.IsFalse(App.Shown('chkConfirmAlways'), 'this question is asked every time');
          App.Click('btnConfirmCancel');
          Assert.IsTrue(App.WaitText('lblStatus', 'not run'), App.Text('lblStatus'));
          Assert.AreEqual(OldA, TFontReplSample.FormText(FormA), 'cancel writes nothing');

          Assert.IsTrue(Page.Click('Replace selected (1)'), 'again');
          Assert.IsTrue(App.WaitControl('btnConfirmRun'), 'the question again');
          App.Click('btnConfirmRun');
          Assert.IsTrue(App.WaitText('lblStatus', 'replaced;'), App.Text('lblStatus') + ' / ' + App.Text('memChartAnswer'));
          Assert.AreEqual(OldA.Replace(' = ''Arial''', ' = ''Segoe UI'''), TFontReplSample.FormText(FormA));
          Assert.AreEqual(OldB, TFontReplSample.FormText(FormB), 'not ticked');

          Assert.IsTrue(Page.Click('Replace selected (1)'), 'the page is old now');
          Assert.IsTrue(App.WaitControl('btnConfirmRun'), 'the question a third time');
          App.Click('btnConfirmRun');
          Assert.IsTrue(App.WaitText('lblStatus', 'exit 2'), App.Text('lblStatus'));
        finally
          Page.Free;
        end;
      finally
        App.Free;
      end;
    end);
end;

procedure TDLV280FontReplaceConsoleTest.Gui_ReplaceSelected;
begin
  TDLPageClick.PrepareBrowser(TPath.Combine(FBase, BROWSER_FOLDER));
  try
    ReplaceOne;
  finally
    TDLPageClick.PrepareBrowser('');
  end;
end;

procedure TDLV280FontReplaceConsoleTest.Gui_AsksForBothFonts;
begin
  TDLGuiApp.OnOwnDesktop(
    procedure
    begin
      var App:= TDLGuiApp.Create(DlConsoleExe, ['--test-names', '--engine', TDLPaths.EngineExe, '--state', TPath.Combine(FBase, 'state.json'),
        '--project', FProject, '--view-host', FView]);
      try
        Assert.IsTrue(App.WaitText('lblStatus', 'project opened'), App.Text('lblStatus'));
        App.SelectCombo('cboChartQuestion', 'Project: Fonts');
        Assert.IsFalse(App.Enabled('edtChartTarget'), 'control: the font list asks for nothing');
        App.SelectCombo('cboChartQuestion', QUESTION);
        Assert.IsTrue(App.Enabled('edtChartTarget'), 'the font');
        App.SetText('edtChartTarget', 'Arial');
        App.Click('btnChartShow');
        Assert.IsTrue(App.WaitText('lblStatus', 'name the font to replace'), App.Text('lblStatus'));
        Assert.AreEqual('', App.Text('edtChartCommand'), 'nothing ran');
      finally
        App.Free;
      end;
    end);
end;

procedure TDLV280FontReplaceConsoleTest.Bridge_Message;
var
  Event: TChartEvent;
begin
  Assert.IsTrue(DecodeChartEvent('{"v":1,"kind":"replace-fonts","plan":"ab12","ids":["A.dfm|L.Font","B.pas|const c"]}', Event));
  Assert.AreEqual(Ord(cekReplaceFonts), Ord(Event.Kind));
  Assert.AreEqual('ab12', Event.Plan);
  Assert.AreEqual('A.dfm|L.Font;B.pas|const c', string.Join(';', Event.Ids));
  for var Text in ['{"v":1,"kind":"replace-fonts","ids":["A"]}', '{"v":1,"kind":"replace-fonts","plan":"ab12"}',
    '{"v":1,"kind":"replace-fonts","plan":"ab12","ids":[]}', '{"v":1,"kind":"replace-fonts","plan":"ab12","ids":["A",{"x":1}]}',
    '{"v":2,"kind":"replace-fonts","plan":"ab12","ids":["A"]}'] do
    Assert.IsFalse(DecodeChartEvent(Text, Event), Text);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV280FontReplaceConsoleTest);

end.