unit uMemA;

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, cxGrid, cxGridLevel,
  cxGridCustomTableView, cxGridTableView, cxGridDBTableView, cxGraphics;

type
  TfrmMemA = class(TForm)
    memA: TFDMemTable;
    memARID: TIntegerField;
    memASTATUS: TIntegerField;
    memANAME: TStringField;
    memAQTY: TIntegerField;
    memARATE: TIntegerField;
    dsq: TDataSource;
    grd: TcxGrid;
    tvMemA: TcxGridDBTableView;
    tvMemAQTY: TcxGridDBColumn;
    tvMemASTATUS: TcxGridDBColumn;
    lvl: TcxGridLevel;
    procedure memASTATUSGetText(Sender: TField; var Text: string; DisplayText: Boolean);
    procedure memARATEGetText(Sender: TField; var Text: string; DisplayText: Boolean);
    procedure tvMemASTATUSCustomDrawCell(Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean);
  end;

var
  frmMemA: TfrmMemA;

implementation

{$R *.dfm}

procedure TfrmMemA.memASTATUSGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
  if memASTATUS.AsInteger + memAQTY.AsInteger = 0 then
    Text := 'Open';
end;

procedure TfrmMemA.memARATEGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
  Text := IntToStr(memARATE.AsInteger) + '%';
end;

procedure TfrmMemA.tvMemASTATUSCustomDrawCell(Sender: TcxCustomGridTableView; ACanvas: TcxCanvas; AViewInfo: TcxGridTableDataCellViewInfo; var ADone: Boolean);
begin
  if AViewInfo.GridRecord.DisplayTexts[tvMemAQTY.Index] = '0' then
    ACanvas.Font.Style := [];
end;

end.
