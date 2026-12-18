unit uCalcOrder170;

{ Fixture of tests\dltester\areas\v170tabletools (drag-lint 1.70 lane TTSLICE2, repo check calc-order): a HAND-WRITTEN
  OnCalcFields handler whose order does not follow the repository's calc dependencies. The repository the test makes says
  TOTAL reads NET and TAX, NET reads QTY and PRICE, TAX reads NET, FLAG reads TOTAL. The handler assigns TOTAL first (two
  findings: before NET, before TAX); TAX after NET and FLAG after TOTAL are in order; QTY and PRICE are never assigned;
  the commented-out line does not count. }

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param,
  FireDAC.Stan.Error, FireDAC.DatS, FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Comp.DataSet, FireDAC.Comp.Client;

type
  TfrmCalcOrder170 = class(TForm)
    memOrders: TFDMemTable;
    memOrdersQTY: TIntegerField;
    memOrdersPRICE: TFloatField;
    memOrdersNET: TFloatField;
    memOrdersTAX: TFloatField;
    memOrdersTOTAL: TFloatField;
    memOrdersFLAG: TBooleanField;
    procedure memOrdersCalcFields(DataSet: TDataSet);
  end;

var
  frmCalcOrder170: TfrmCalcOrder170;

implementation

{$R *.dfm}

const
  TAX_RATE = 0.2;
  BIG = 100;

procedure TfrmCalcOrder170.memOrdersCalcFields(DataSet: TDataSet);
begin
  // memOrdersNET.AsFloat := 0;
  memOrdersTOTAL.AsFloat := memOrdersNET.AsFloat + memOrdersTAX.AsFloat;
  memOrdersNET.AsFloat := memOrdersQTY.AsInteger * memOrdersPRICE.AsFloat;
  DataSet.FieldByName('TAX').AsFloat := memOrdersNET.AsFloat * TAX_RATE;
  memOrdersFLAG.AsBoolean := memOrdersTOTAL.AsFloat > BIG;
end;

end.