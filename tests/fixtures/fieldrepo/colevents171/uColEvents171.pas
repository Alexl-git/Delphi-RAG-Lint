unit uColEvents171;

{ Fixture of tests\dltester\areas\v171ttcolevents (drag-lint 1.71 lane TTCOLEVENTS): grid COLUMN events the 1.70 survey of
  the Micronite and ORM3 CLIENT DFMs found and DL stores in DL_LAYOUT_EVENTS: OnGetDataText, OnGetProperties, OnGetCellHint,
  OnCustomDrawHeader, OnCustomDrawGroupSummaryCell and the editor's Properties.OnButtonClick / OnValidate / OnChange /
  OnEditValueChanged / OnCloseUp / OnPopup / OnInitPopup on a table view; OnGetDisplayText / OnGetCellHint on a banded column.
  tvOrdersQTY.OnGetDisplayText stays a field-row event (GRID_DISPLAYTEXT_BODY); OnGetFilterDisplayText is an event neither
  project assigns and DL does not read. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Types, System.Variants, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS,
  FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  cxGraphics, cxControls, cxLookAndFeels, cxLookAndFeelPainters, cxStyles, cxCustomData, cxFilter, cxData,
  cxDataStorage, cxEdit, cxNavigator, cxDBData, cxTextEdit, cxButtonEdit, cxDropDownEdit, cxGridLevel, cxClasses,
  cxGridCustomView, cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGridBandedTableView,
  cxGridDBBandedTableView, cxGrid;

type
  TfrmColEvents171 = class(TForm)
    cxGrid1: TcxGrid;
    tvOrders: TcxGridDBTableView;
    tvOrdersQTY: TcxGridDBColumn;
    tvOrdersNOTE: TcxGridDBColumn;
    tvOrdersCODE: TcxGridDBColumn;
    cxGrid1Level1: TcxGridLevel;
    cxGrid2: TcxGrid;
    bvOrders: TcxGridDBBandedTableView;
    bvOrdersQTY: TcxGridDBBandedColumn;
    cxGrid2Level1: TcxGridLevel;
    memOrders: TFDMemTable;
    memOrdersQTY: TIntegerField;
    memOrdersNOTE: TStringField;
    memOrdersCODE: TStringField;
    dsOrders: TDataSource;
    procedure tvOrdersQTYCustomDrawGroupSummaryCell(Sender: TObject; ACanvas: TcxCanvas; ARow: TcxGridGroupRow;
      AColumn: TcxGridColumn; ASummaryItem: TcxDataSummaryItem; AViewInfo: TcxCustomGridViewCellViewInfo; var ADone: Boolean);
    procedure tvOrdersQTYCustomDrawHeader(Sender: TcxGridTableView; ACanvas: TcxCanvas;
      AViewInfo: TcxGridColumnHeaderViewInfo; var ADone: Boolean);
    procedure tvOrdersQTYGetCellHint(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
      ACellViewInfo: TcxGridTableDataCellViewInfo; const AMousePos: TPoint; var AHintText: TCaption;
      var AIsHintMultiLine: Boolean; var AHintTextRect: TRect);
    procedure tvOrdersQTYGetDataText(Sender: TcxCustomGridTableItem; ARecordIndex: Integer; var AText: string);
    procedure tvOrdersQTYGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string);
    procedure tvOrdersQTYGetFilterDisplayText(Sender: TcxCustomGridTableItem; const AValue: Variant;
      var ADisplayText: string);
    procedure tvOrdersQTYGetProperties(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
      var AProperties: TcxCustomEditProperties);
    procedure tvOrdersNOTEPropertiesButtonClick(Sender: TObject; AButtonIndex: Integer);
    procedure tvOrdersNOTEPropertiesChange(Sender: TObject);
    procedure tvOrdersNOTEPropertiesEditValueChanged(Sender: TObject);
    procedure tvOrdersNOTEPropertiesValidate(Sender: TObject; var DisplayValue: TcxEditValue; var ErrorText: TCaption;
      var Error: Boolean);
    procedure tvOrdersCODEPropertiesCloseUp(Sender: TObject);
    procedure tvOrdersCODEPropertiesInitPopup(Sender: TObject);
    procedure tvOrdersCODEPropertiesPopup(Sender: TObject);
    procedure bvOrdersQTYGetCellHint(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
      ACellViewInfo: TcxGridTableDataCellViewInfo; const AMousePos: TPoint; var AHintText: TCaption;
      var AIsHintMultiLine: Boolean; var AHintTextRect: TRect);
    procedure bvOrdersQTYGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string);
  public
    /// <summary>What the handlers did, blank-separated.</summary>
    Calls: string;
  end;

var
  frmColEvents171: TfrmColEvents171;

implementation

{$R *.dfm}

procedure TfrmColEvents171.tvOrdersQTYCustomDrawGroupSummaryCell(Sender: TObject; ACanvas: TcxCanvas; ARow: TcxGridGroupRow;
  AColumn: TcxGridColumn; ASummaryItem: TcxDataSummaryItem; AViewInfo: TcxCustomGridViewCellViewInfo; var ADone: Boolean);
begin
  ACanvas.Font.Style := [fsBold];
end;

procedure TfrmColEvents171.tvOrdersQTYCustomDrawHeader(Sender: TcxGridTableView; ACanvas: TcxCanvas;
  AViewInfo: TcxGridColumnHeaderViewInfo; var ADone: Boolean);
begin
  ACanvas.Font.Color := clNavy;
end;

procedure TfrmColEvents171.tvOrdersQTYGetCellHint(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
  ACellViewInfo: TcxGridTableDataCellViewInfo; const AMousePos: TPoint; var AHintText: TCaption;
  var AIsHintMultiLine: Boolean; var AHintTextRect: TRect);
begin
  AHintText := 'pieces';
end;

procedure TfrmColEvents171.tvOrdersQTYGetDataText(Sender: TcxCustomGridTableItem; ARecordIndex: Integer; var AText: string);
begin
  AText := AText + ' pc';
end;

procedure TfrmColEvents171.tvOrdersQTYGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
  var AText: string);
begin
  AText := '#' + AText;
end;

procedure TfrmColEvents171.tvOrdersQTYGetFilterDisplayText(Sender: TcxCustomGridTableItem; const AValue: Variant;
  var ADisplayText: string);
begin
  ADisplayText := 'filter';
end;

procedure TfrmColEvents171.tvOrdersQTYGetProperties(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
  var AProperties: TcxCustomEditProperties);
begin
  AProperties := nil;
end;

procedure TfrmColEvents171.tvOrdersNOTEPropertiesButtonClick(Sender: TObject; AButtonIndex: Integer);
begin
  Calls := Calls + 'button' + memOrdersNOTE.AsString + ' ';
end;

procedure TfrmColEvents171.tvOrdersNOTEPropertiesChange(Sender: TObject);
begin
  Calls := Calls + 'change ';
end;

procedure TfrmColEvents171.tvOrdersNOTEPropertiesEditValueChanged(Sender: TObject);
begin
  Calls := Calls + 'edited ';
end;

procedure TfrmColEvents171.tvOrdersNOTEPropertiesValidate(Sender: TObject; var DisplayValue: TcxEditValue;
  var ErrorText: TCaption; var Error: Boolean);
begin
  Error := VarToStr(DisplayValue) = '';
end;

procedure TfrmColEvents171.tvOrdersCODEPropertiesCloseUp(Sender: TObject);
begin
  Calls := Calls + 'closeup ';
end;

procedure TfrmColEvents171.tvOrdersCODEPropertiesInitPopup(Sender: TObject);
begin
  Calls := Calls + 'initpopup ';
end;

procedure TfrmColEvents171.tvOrdersCODEPropertiesPopup(Sender: TObject);
begin
  Calls := Calls + 'popup ';
end;

procedure TfrmColEvents171.bvOrdersQTYGetCellHint(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
  ACellViewInfo: TcxGridTableDataCellViewInfo; const AMousePos: TPoint; var AHintText: TCaption;
  var AIsHintMultiLine: Boolean; var AHintTextRect: TRect);
begin
  AHintText := 'banded';
end;

procedure TfrmColEvents171.bvOrdersQTYGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
  var AText: string);
begin
  AText := AText + '!';
end;

end.
