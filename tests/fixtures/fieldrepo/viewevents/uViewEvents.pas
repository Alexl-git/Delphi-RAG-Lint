unit uViewEvents;

{ Fixture of tests\dltester\areas\v169ttdfmevents (drag-lint 1.69 lane TT-DFM-EVENTS): grid VIEW events. One
  OnCustomDrawCell draws the cells of several columns (the ORM3 style), with local declarations, a constant and a routine of
  the unit and a method of the form; OnMouseDown names a parameter in its own way; OnMouseLeave is an event DL does not read (1.70:
  OnKeyPress is read since the survey of 2026-12-18). }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Variants, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS,
  FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  cxGraphics, cxControls, cxLookAndFeels, cxLookAndFeelPainters, cxStyles, cxCustomData, cxFilter, cxData,
  cxDataStorage, cxEdit, cxNavigator, cxDBData, cxGridLevel, cxClasses, cxGridCustomView, cxGridCustomTableView,
  cxGridTableView, cxGridDBTableView, cxGrid;

type
  TfrmViewEvents = class(TForm)
    cxGrid1: TcxGrid;
    tvOrders: TcxGridDBTableView;
    tvOrdersQTY: TcxGridDBColumn;
    tvOrdersNOTE: TcxGridDBColumn;
    cxGrid1Level1: TcxGridLevel;
    memOrders: TFDMemTable;
    memOrdersQTY: TIntegerField;
    memOrdersNOTE: TStringField;
    dsOrders: TDataSource;
    procedure tvOrdersCustomDrawCell(Sender: TcxCustomGridTableView; ACanvas: TcxCanvas;
      AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean);
    procedure tvOrdersMouseDown(ASender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure tvOrdersMouseLeave(Sender: TObject);
  public
    /// <summary>What the handlers did, blank-separated.</summary>
    Calls: string;
    /// <summary>Color of a cell.</summary>
    /// <param name="pValue">The cell value.</param>
    /// <returns>Red above LIMIT.</returns>
    function CellColor(const pValue: Variant): TColor;
  end;

var
  frmViewEvents: TfrmViewEvents;

implementation

{$R *.dfm}

const
  LIMIT = 10;

procedure Note(pForm: TfrmViewEvents; const pText: string);
begin
  pForm.Calls := pForm.Calls + pText + ' ';
end;

function TfrmViewEvents.CellColor(const pValue: Variant): TColor;
begin
  Result := if VarToStrDef(pValue, '') > LIMIT.ToString then clRed else clBlack;
end;

procedure TfrmViewEvents.tvOrdersCustomDrawCell(Sender: TcxCustomGridTableView; ACanvas: TcxCanvas;
  AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean);
var
  VValue: Variant;
  VUnused: Integer;
begin
  // every column in one method
  if AViewInfo = nil then
  begin
    Note(Self, 'draw');
    Exit;
  end;
  VValue := AViewInfo.GridRecord.Values[tvOrdersQTY.Index];
  if AViewInfo.Item = tvOrdersQTY then
    ACanvas.Font.Color := CellColor(VValue)
  else if AViewInfo.Item = tvOrdersNOTE then
  begin
    { the note is bold for an order without a quantity }
    if memOrdersQTY.IsNull then
      ACanvas.Font.Style := [fsBold];
  end;
end;

procedure TfrmViewEvents.tvOrdersMouseDown(ASender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Self.Calls := Self.Calls + 'mouse' + (X + Y).ToString + ASender.ClassName + ' ';
end;

procedure TfrmViewEvents.tvOrdersMouseLeave(Sender: TObject);
begin
  Calls := Calls + 'leave ';
end;

end.
