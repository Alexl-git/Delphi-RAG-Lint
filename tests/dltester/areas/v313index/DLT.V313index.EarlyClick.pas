unit DLT.V313index.EarlyClick;

/// <summary>A click in a chart page that comes before the viewer has said "loaded" reaches the plugin with the right page.</summary>
/// <remarks>The panel gets the events of the viewer without a viewer: no process, no window. Category v313index.</remarks>

interface

uses
  DUnitX.TestFramework,
  DragLint.Plugin.ChartHost,
  DragLint.Plugin.ChartView;

type
  /// <summary>One panel that waits for a page, and the clicks it hands on.</summary>
  [TestFixture]
  [Category('v313index')]
  TEarlyClickTest = class
  strict private
    FView: TChartView;
    FSaid: string;
    procedure Event(pKind: TChartEventKind; const pText: string);
    procedure ExpectPage;
  public
    /// <summary>Makes the panel; the page old.html is shown.</summary>
    [Setup] procedure Setup;
    /// <summary>Frees it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>ready, click, loaded: the click is handed on once, after loaded, with the new page.</summary>
    [Test] procedure BeforeLoaded_WaitsForThePage;
    /// <summary>Several clicks keep their order.</summary>
    [Test] procedure Several_KeepTheirOrder;
    /// <summary>A click before ready is one in the page still shown and is handed on at once.</summary>
    [Test] procedure BeforeReady_IsOfTheOldPage;
    /// <summary>The page does not load: its clicks are dropped.</summary>
    [Test] procedure FailedPage_DropsThem;
    /// <summary>Control: a click in a loaded page is handed on at once.</summary>
    [Test] procedure Loaded_AtOnce;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  Vcl.ExtCtrls;

const
  OLD_PAGE = 'file:///C:/charts/old.html';
  NEW_PAGE = 'file:///C:/charts/new.html';

procedure TEarlyClickTest.Setup;
begin
  FView:= TChartView.Create(nil);
  FView.OnOpenSource:=
    procedure(const pFile: string; pLine: Integer)
    begin
      FSaid:= FSaid + Format('%s in %s;', [pFile, ExtractFileName(FView.ShownPage)]);
    end;
  Event(cekLoaded, OLD_PAGE);
  FSaid:= '';
end;

procedure TEarlyClickTest.TearDown;
begin
  FreeAndNil(FView);
end;

procedure TEarlyClickTest.Event(pKind: TChartEventKind; const pText: string);
begin
  var Said: TChartEvent:= Default(TChartEvent);
  Said.Kind:= pKind;
  Said.Text:= pText;
  Said.FileName:= pText;
  Said.Line:= 1;
  for var I: Integer:= 0 to FView.ControlCount - 1 do
    if FView.Controls[I] is TChartHostPanel then TChartHostPanel(FView.Controls[I]).OnChartEvent(FView.Controls[I], Said);
end;

{ The panel waits for a page while its long timer runs. }
procedure TEarlyClickTest.ExpectPage;
begin
  for var I: Integer:= 0 to FView.ComponentCount - 1 do
    if (FView.Components[I] is TTimer) and (TTimer(FView.Components[I]).Interval > MSecsPerSec) then TTimer(FView.Components[I]).Enabled:= True;
end;

procedure TEarlyClickTest.BeforeLoaded_WaitsForThePage;
begin
  ExpectPage;
  Event(cekReady, 'New');
  Event(cekOpen, 'uMain.dfm');
  Assert.AreEqual('', FSaid, 'before loaded');
  Event(cekLoaded, NEW_PAGE);
  Assert.AreEqual('uMain.dfm in new.html;', FSaid);
  Event(cekLoaded, NEW_PAGE);
  Assert.AreEqual('uMain.dfm in new.html;', FSaid, 'once');
end;

procedure TEarlyClickTest.Several_KeepTheirOrder;
begin
  ExpectPage;
  Event(cekReady, 'New');
  Event(cekOpen, 'a.pas');
  Event(cekOpen, 'b.pas');
  Event(cekLoaded, NEW_PAGE);
  Assert.AreEqual('a.pas in new.html;b.pas in new.html;', FSaid);
end;

procedure TEarlyClickTest.BeforeReady_IsOfTheOldPage;
begin
  ExpectPage;
  Event(cekOpen, 'a.pas');
  Assert.AreEqual('a.pas in old.html;', FSaid);
end;

procedure TEarlyClickTest.FailedPage_DropsThem;
begin
  ExpectPage;
  Event(cekReady, 'New');
  Event(cekOpen, 'a.pas');
  Event(cekNavFail, NEW_PAGE);
  Event(cekLoaded, OLD_PAGE);
  Assert.AreEqual('', FSaid);
end;

procedure TEarlyClickTest.Loaded_AtOnce;
begin
  Event(cekOpen, 'a.pas');
  Assert.AreEqual('a.pas in old.html;', FSaid);
end;

initialization
  TDUnitX.RegisterTestFixture(TEarlyClickTest);

end.
