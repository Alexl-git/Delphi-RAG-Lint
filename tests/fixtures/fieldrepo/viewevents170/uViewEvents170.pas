unit uViewEvents170;

{ Fixture of tests\dltester\areas\v170tabletools (drag-lint 1.70 lane TTSLICE2): grid VIEW events the 1.70 survey of the
  Micronite and ORM3 CLIENT DFMs added to the events DL reads and writes (OnKeyDown, OnCellClick, OnSelectionChanged,
  OnColumnSizeChanged; nested: DataController.OnCompare, Styles.OnGetContentStyle); OnMouseLeave is an event neither
  project assigns and DL does not read. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Variants, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS,
  FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  cxGraphics, cxControls, cxLookAndFeels, cxLookAndFeelPainters, cxStyles, cxCustomData, cxFilter, cxData,
  cxDataStorage, cxEdit, cxNavigator, cxDBData, cxGridLevel, cxClasses, cxGridCustomView, cxGridCustomTableView,
  cxGridTableView, cxGridDBTableView, cxGrid;

type
  TfrmViewEvents170 = class(TForm)
    cxGrid1: TcxGrid;
    tvOrders: TcxGridDBTableView;
    tvOrdersQTY: TcxGridDBColumn;
    tvOrdersNOTE: TcxGridDBColumn;
    cxGrid1Level1: TcxGridLevel;
    memOrders: TFDMemTable;
    memOrdersQTY: TIntegerField;
    memOrdersNOTE: TStringField;
    dsOrders: TDataSource;
    procedure tvOrdersKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure tvOrdersMouseLeave(Sender: TObject);
    procedure tvOrdersCellClick(Sender: TcxCustomGridTableView; ACellViewInfo: TcxGridTableDataCellViewInfo;
      AButton: TMouseButton; AShift: TShiftState; var AHandled: Boolean);
    procedure tvOrdersSelectionChanged(Sender: TcxCustomGridTableView);
    procedure tvOrdersColumnSizeChanged(Sender: TcxGridTableView; AColumn: TcxGridColumn);
    procedure tvOrdersDataControllerCompare(ADataController: TcxCustomDataController; ARecordIndex1, ARecordIndex2,
      AItemIndex: Integer; const V1, V2: Variant; var Compare: Integer);
    procedure tvOrdersStylesGetContentStyle(Sender: TcxCustomGridTableView; ARecord: TcxCustomGridRecord;
      AItem: TcxCustomGridTableItem; out AStyle: TcxStyle);
  public
    /// <summary>What the handlers did, blank-separated.</summary>
    Calls: string;
  end;

var
  frmViewEvents170: TfrmViewEvents170;

implementation

{$R *.dfm}

procedure TfrmViewEvents170.tvOrdersKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_F2 then
    Key := 0;
end;

procedure TfrmViewEvents170.tvOrdersMouseLeave(Sender: TObject);
begin
  Calls := Calls + 'leave ';
end;

procedure TfrmViewEvents170.tvOrdersCellClick(Sender: TcxCustomGridTableView; ACellViewInfo: TcxGridTableDataCellViewInfo;
  AButton: TMouseButton; AShift: TShiftState; var AHandled: Boolean);
begin
  AHandled := ACellViewInfo.Item = tvOrdersNOTE;
end;

procedure TfrmViewEvents170.tvOrdersSelectionChanged(Sender: TcxCustomGridTableView);
begin
  Calls := Calls + 'selected' + Sender.Controller.SelectedRecordCount.ToString + ' ';
end;

procedure TfrmViewEvents170.tvOrdersColumnSizeChanged(Sender: TcxGridTableView; AColumn: TcxGridColumn);
begin
  Calls := Calls + 'size' + AColumn.Width.ToString + ' ';
end;

procedure TfrmViewEvents170.tvOrdersDataControllerCompare(ADataController: TcxCustomDataController; ARecordIndex1,
  ARecordIndex2, AItemIndex: Integer; const V1, V2: Variant; var Compare: Integer);
begin
  Compare := if V1 = V2 then 0 else 1;
end;

procedure TfrmViewEvents170.tvOrdersStylesGetContentStyle(Sender: TcxCustomGridTableView; ARecord: TcxCustomGridRecord;
  AItem: TcxCustomGridTableItem; out AStyle: TcxStyle);
begin
  AStyle := nil;
end;

end.
