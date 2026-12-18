unit DLT.V170tabletools.ViewEventSurvey;

/// <summary>1.70 lane TTSLICE2 (INBOX tabletools-dfm R5 survey): every grid VIEW event that a form of the Micronite (M2022) or the
/// ORM3 CLIENT project assigns is one DL reads, stores and writes (FR_VIEW_EVENTS); `repo read-grid` and `repo read-dfm` store
/// the new ones and `repo gen-events` writes them back with the handler signature of their event type; an event neither project
/// assigns (OnMouseLeave) is still named in a warning and not stored (negative control).</summary>
/// <remarks>Spec: TABLETOOLS PLAN.md "Slice 2 survey" and docs\wiki\repo-read-grid.md "The events of a grid view". Fixture
/// tests\fixtures\fieldrepo\viewevents170. Category v170tabletools.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.V169ttdfmevents.Common;

type
  /// <summary>The surveyed view events are read, stored and regenerated.</summary>
  [TestFixture]
  [Category('v170tabletools')]
  TDLV170ViewEventSurveyTest = class
  strict private
    FKit: TDLGridEventsKit;
    function Rows: string;
  public
    /// <summary>A copy of the viewevents170 form and an empty repository.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>S1: every view event of the survey has a handler signature (FindViewEventType); an unused one has none.</summary>
    [Test] procedure S1_EverySurveyedEventIsKnown;
    /// <summary>S2: read-grid stores the six new events of the fixture (two nested: DataController.OnCompare,
    /// Styles.OnGetContentStyle), every one with its code; OnMouseLeave is a warning.</summary>
    [Test] procedure S2_ReadGridStoresThem;
    /// <summary>S3: read-dfm stores the same rows, every cell.</summary>
    [Test] procedure S3_ReadDfmStoresTheSame;
    /// <summary>S4: into the form without the handlers gen-events writes all six back: DFM line, handler named after the
    /// view and the event path without dots and On (tvOrdersDataControllerCompare), declaration with the
    /// event type's parameters, and a region with the stored code.</summary>
    [Test] procedure S4_GenEventsWritesThemBack;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DRagLint.FieldRepo.GridViewEvents,
  DLT.Engine;

const
  NL = #13#10;
  TARGET = 'DL_GRID_VIEW_EVENTS frmViewEvents170|tvOrders|';
  NEW_EVENT_COUNT = 6;

  /// <summary>The view events (On* properties of a TcxGrid*View object, nested ones included) assigned on at least one form
  /// of the Micronite M2022 or the ORM3 CLIENT project, 2026-12-18 (PLAN.md slice 2 table).</summary>
  SURVEYED: array[0..44] of string = (
    'OnCustomDrawCell', 'OnFocusedRecordChanged', 'OnMouseDown', 'OnCellDblClick', 'OnDragDrop', 'OnDragOver',
    'OnStartDrag', 'OnGetDragDropText', 'OnKeyDown', 'OnKeyUp', 'OnKeyPress', 'OnMouseUp', 'OnMouseMove', 'OnMouseEnter',
    'OnDblClick', 'OnEndDrag', 'OnCellClick', 'OnSelectionChanged', 'OnFocusedItemChanged', 'OnColumnSizeChanged',
    'OnColumnPosChanged', 'OnColumnHeaderClick', 'OnInitEdit', 'OnCanFocusRecord', 'OnCanSelectRecord',
    'OnCustomDrawGroupCell', 'OnCustomDrawColumnHeader', 'OnEditValueChanged', 'OnEditChanged', 'OnEditing',
    'OnFilterCustomization', 'OnGetStoredProperties', 'OnGetStoredPropertyValue', 'OnSetStoredPropertyValue',
    'DataController.OnCompare', 'DataController.Filter.OnChanged', 'DataController.OnGroupingChanged',
    'DataController.Summary.DefaultGroupSummaryItems.OnSummary', 'Styles.OnGetContentStyle', 'Styles.OnGetSelectionStyle',
    'Styles.OnGetInactiveStyle', 'Styles.OnGetGroupStyle', 'Styles.OnGetItemStyle', 'Styles.OnGetRecordBorderStyle',
    'Styles.OnGetRecordCaptionStyle');

  /// <summary>Event, handler gen-events names, the declaration it writes, a piece of the stored code.</summary>
  WRITTEN: array[0..5, 0..3] of string = (
    ('OnKeyDown', 'tvOrdersKeyDown', 'procedure tvOrdersKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);',
      'Key := 0'),
    ('OnCellClick', 'tvOrdersCellClick', 'procedure tvOrdersCellClick(Sender: TcxCustomGridTableView; '
      + 'ACellViewInfo: TcxGridTableDataCellViewInfo; AButton: TMouseButton; AShift: TShiftState; var AHandled: Boolean);',
      'AHandled := ACellViewInfo.Item = tvOrdersNOTE'),
    ('OnSelectionChanged', 'tvOrdersSelectionChanged',
      'procedure tvOrdersSelectionChanged(Sender: TcxCustomGridTableView);', 'SelectedRecordCount'),
    ('OnColumnSizeChanged', 'tvOrdersColumnSizeChanged',
      'procedure tvOrdersColumnSizeChanged(Sender: TcxGridTableView; AColumn: TcxGridColumn);', 'AColumn.Width'),
    ('DataController.OnCompare', 'tvOrdersDataControllerCompare', 'procedure tvOrdersDataControllerCompare('
      + 'ADataController: TcxCustomDataController; ARecordIndex1, ARecordIndex2, AItemIndex: Integer; const V1, V2: Variant; '
      + 'var Compare: Integer);', 'Compare := if V1 = V2 then 0 else 1'),
    ('Styles.OnGetContentStyle', 'tvOrdersStylesGetContentStyle', 'procedure tvOrdersStylesGetContentStyle('
      + 'Sender: TcxCustomGridTableView; ARecord: TcxCustomGridRecord; AItem: TcxCustomGridTableItem; out AStyle: TcxStyle);',
      'AStyle := nil'));

procedure TDLV170ViewEventSurveyTest.Setup;
begin
  FKit := TDLGridEventsKit.New('viewevents170', 'uViewEvents170');
end;

procedure TDLV170ViewEventSurveyTest.TearDown;
begin
  FKit.Drop;
end;

{ Every cell of every stored view event, one text. }
function TDLV170ViewEventSurveyTest.Rows: string;
var
  VConn: TFDConnection;
  VEvent: TFrViewEvent;
begin
  Result := '';
  VConn := OpenRepository(FKit.Repo, True);
  try
    for VEvent in LoadViewEvents(VConn, '', '') do
      Result := Result + '#' + string.Join('|', [VEvent.FormName, VEvent.ViewName, VEvent.Event, VEvent.TableName, VEvent.Names,
        VEvent.Code]) + NL;
  finally
    VConn.Free;
  end;
end;

procedure TDLV170ViewEventSurveyTest.S1_EverySurveyedEventIsKnown;
var
  VEvent: string;
  VType: TFrViewEventType;
begin
  for VEvent in SURVEYED do
  begin
    Assert.IsTrue(FindViewEventType(VEvent, VType), VEvent + ' is not read');
    Assert.AreEqual(VEvent, VType.Event);
    Assert.AreNotEqual('', VType.Params, VEvent + ': no parameters');
  end;
  Assert.IsFalse(FindViewEventType('OnMouseLeave', VType), 'control: an unused event');
end;

procedure TDLV170ViewEventSurveyTest.S2_ReadGridStoresThem;
var
  VR: TDLRunResult;
  VRows: string;
  VI: Integer;
begin
  VR := FKit.Repo_('read-grid', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'tvOrders.OnMouseLeave = tvOrdersMouseLeave not stored: DL does not read this view event');
  VRows := Rows;
  Assert.AreEqual<Integer>(NEW_EVENT_COUNT, TRegEx.Matches(VRows, '^#', [roMultiLine]).Count, VRows + VR.Both);
  for VI := Low(WRITTEN) to High(WRITTEN) do
  begin
    Assert.Contains(VRows, '#frmViewEvents170|tvOrders|' + WRITTEN[VI, 0] + '|');
    Assert.Contains(VRows, WRITTEN[VI, 3]);
  end;
  Assert.DoesNotContain(VRows, 'OnMouseLeave');
end;

procedure TDLV170ViewEventSurveyTest.S3_ReadDfmStoresTheSame;
var
  VGrid: string;
  VR: TDLRunResult;
begin
  VR := FKit.Repo_('read-grid', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VGrid := Rows;
  FKit.Sql(['DELETE FROM "DL_GRID_VIEW_EVENTS"']);
  VR := FKit.Repo_('read-dfm', ['--direction', 'dfm-to-repo']);
  Assert.Contains(VR.Both, 'insert ' + TARGET + 'OnCellClick');
  VR := FKit.Repo_('read-dfm', ['--direction', 'dfm-to-repo', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  Assert.AreEqual(VGrid, Rows);
end;

procedure TDLV170ViewEventSurveyTest.S4_GenEventsWritesThemBack;
var
  VR: TDLRunResult;
  VDfm, VPas, VName: string;
  VI: Integer;
begin
  VR := FKit.Repo_('read-grid', ['--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VDfm := FKit.DfmText;
  VPas := FKit.PasText;
  for VI := Low(WRITTEN) to High(WRITTEN) do
  begin
    VName := WRITTEN[VI, 1];
    VDfm := VDfm.Replace('      ' + WRITTEN[VI, 0] + ' = ' + VName + NL, '');
    VPas := TRegEx.Replace(VPas, '    procedure ' + VName + '\([^)]*\);\r\n', '');
    VPas := TRegEx.Replace(VPas, 'procedure TfrmViewEvents170\.' + VName + '\(.*?\r\nend;\r\n\r\n', '', [roSingleLine]);
  end;
  Assert.DoesNotContain(VPas, 'tvOrdersCellClick', 'control: the handlers are gone');
  TFile.WriteAllText(FKit.Dfm, VDfm, TEncoding.ASCII);
  FKit.PutPas(VPas);
  VR := FKit.Repo_('gen-events', ['--to', 'tvOrders', '--apply']);
  Assert.AreEqual<Integer>(0, VR.ExitCode, VR.Both);
  VDfm := FKit.DfmText;
  VPas := FKit.PasText;
  for VI := Low(WRITTEN) to High(WRITTEN) do
  begin
    VName := WRITTEN[VI, 1];
    Assert.Contains(VR.Both, 'insert uViewEvents170.dfm tvOrders ' + WRITTEN[VI, 0]);
    Assert.Contains(VDfm, WRITTEN[VI, 0] + ' = ' + VName);
    Assert.Contains(VPas, WRITTEN[VI, 2]);
    Assert.Contains(RegionOf(VPas, 'tvOrders.' + WRITTEN[VI, 0]), WRITTEN[VI, 3]);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV170ViewEventSurveyTest);

end.
