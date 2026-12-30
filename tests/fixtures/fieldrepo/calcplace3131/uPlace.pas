unit uPlace;

{ Fixture of DLT.V3131fields.Place (drag-lint 2.13.1): the test puts hand-written code where BODY stands. NET, TAX and MARGIN are
  stored in the repository, AMOUNT and DISC are calculated by hand. }

interface

uses
  System.SysUtils, System.Classes, System.TypInfo, Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param,
  FireDAC.Stan.Error, FireDAC.DatS, FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Comp.DataSet, FireDAC.Comp.Client;

type
  TdmPlace = class(TDataModule)
    mem: TFDMemTable;
    memQTY: TIntegerField;
    memPRICE: TFloatField;
    memMARGIN: TFloatField;
    memAMOUNT: TFloatField;
    memTAX: TFloatField;
    memNET: TFloatField;
    memDISC: TFloatField;
    memB: TFDMemTable;
    memBQTY: TIntegerField;
    memBPRICE: TFloatField;
    memBMARGIN: TFloatField;
    memBAMOUNT: TFloatField;
    memBTAX: TFloatField;
    memBNET: TFloatField;
    memBDISC: TFloatField;
    procedure memCalcFields(DataSet: TDataSet);
    procedure memBCalcFields(DataSet: TDataSet);
  private
    function GetTotal: Double;
  public
    Calls: Integer;
    procedure SumUp;
    procedure SetDiscount;
    procedure Fill(pData: TDataSet);
    property Total: Double read GetTotal;
  end;

implementation

{$R *.dfm}

function TdmPlace.GetTotal: Double;
begin
  Result := memNET.AsFloat + memTAX.AsFloat;
end;

procedure TdmPlace.SumUp;
begin
  memAMOUNT.AsFloat := GetTotal;
end;

procedure TdmPlace.SetDiscount;
begin
  memDISC.AsFloat := 5;
end;

procedure TdmPlace.Fill(pData: TDataSet);
begin
  pData.FieldByName('AMOUNT').AsFloat := pData.FieldByName('NET').AsFloat;
end;

procedure TdmPlace.memCalcFields(DataSet: TDataSet);
begin
  { BODY }
end;

procedure TdmPlace.memBCalcFields(DataSet: TDataSet);
begin
  memBAMOUNT.AsFloat := memBNET.AsFloat + 1;
end;

end.
