unit uTt1;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client, FireDAC.Comp.DataSet;

type
  TfrmTt1 = class(TForm)
    qryItems: TFDQuery;
    qryItemsID: TIntegerField;
    qryItemsUNITID: TIntegerField;
    qryItemsQTY: TIntegerField;
    qryItemsPRICE: TFloatField;
    qryUnits: TFDQuery;
    qryUnitsID: TIntegerField;
    qryUnitsNAME: TStringField;
    memX: TFDMemTable;
    memXNAME: TStringField;
    memXQTY: TIntegerField;
    memXUNITID: TIntegerField;
    memXPRICE: TBCDField;
    memXTOTAL: TFloatField;
    memXDOUBLED: TIntegerField;
    memXUNITNAME: TStringField;
    memXSUMQ: TAggregateField;
    memCopy: TFDMemTable;
    memCopyID: TIntegerField;
    memCopyQTY: TIntegerField;
    memY: TFDMemTable;
    memYUNITID: TIntegerField;
    memYUNITNAME: TStringField;
    memZ: TFDMemTable;
    memZQTY: TIntegerField;
    procedure FormCreate(Sender: TObject);
    procedure memXCalcFields(DataSet: TDataSet);
  end;

implementation

{$R *.dfm}

procedure TfrmTt1.FormCreate(Sender: TObject);
begin
  memCopy.CopyDataSet(qryItems);
  memYUNITNAME.LookupDataSet := qryUnits;
  memZ.CopyDataSet(memX);
end;

procedure TfrmTt1.memXCalcFields(DataSet: TDataSet);
begin
  memXTOTAL.AsFloat := memXDOUBLED.AsInteger / 4;
  memXDOUBLED.AsInteger := memXQTY.AsInteger * 2;
end;

end.
