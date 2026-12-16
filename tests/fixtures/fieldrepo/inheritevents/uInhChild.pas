unit uInhChild;

{ Fixture of tests\dltester\areas\v169ttdfmevents (drag-lint 1.69.1 lane TTDFM-INHERIT): the descendant form. Its DFM has the
  shape TWriter.WriteDescendent gives: an inherited column states only what it changes, so neither its FieldName nor the
  DataSource of the view is here. tvOrdersNOTE has a handler DL made, with code of the form around the region; tvOrdersTOTAL
  is a column of this form. }

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Variants, Vcl.Graphics, Vcl.Controls, Vcl.Forms,
  Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param, FireDAC.Stan.Error, FireDAC.DatS,
  FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Comp.DataSet, FireDAC.Comp.Client,
  cxGraphics, cxControls, cxLookAndFeels, cxLookAndFeelPainters, cxStyles, cxCustomData, cxFilter, cxData,
  cxDataStorage, cxEdit, cxNavigator, cxDBData, cxGridLevel, cxClasses, cxGridCustomView, cxGridCustomTableView,
  cxGridTableView, cxGridDBTableView, cxGrid, uInhBase;

type
  TfrmInhChild = class(TfrmInhBase)
    tvOrdersTOTAL: TcxGridDBColumn;
    procedure tvOrdersNOTEGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord; var AText: string);
    procedure tvOrdersMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure tvOrdersKeyPress(Sender: TObject; var Key: Char);
  public
    /// <summary>What the handlers did, blank-separated.</summary>
    Calls: string;
  end;

implementation

{$R *.dfm}

procedure TfrmInhChild.tvOrdersNOTEGetDisplayText(Sender: TcxCustomGridTableItem; ARecord: TcxCustomGridRecord;
  var AText: string);
begin
  Calls := Calls + 'before ';  // mine
  {$REGION 'DLFR tvOrdersNOTE.OnGetDisplayText volatile'}
  AText := 'old ' + AText;
  {$ENDREGION 'DLFR tvOrdersNOTE.OnGetDisplayText'}
  Calls := Calls + 'after ';
end;

procedure TfrmInhChild.tvOrdersMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  Calls := Calls + 'mouse' + X.ToString + ' ';
end;

procedure TfrmInhChild.tvOrdersKeyPress(Sender: TObject; var Key: Char);
begin
  Key := #0;
end;

end.
