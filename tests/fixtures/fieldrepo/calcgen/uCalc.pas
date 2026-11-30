unit uCalc;

{ Fixture of run_fieldrepo_calcgen.ps1 (lane FR2-CALC, drag-lint 1.61): `repo gen-calc` writes the calc bodies of LINES
  into memLinesCalcFields. The DFM lists GROSS before VAT before TOTAL, the reverse of the dependency order. }

interface

uses
  System.SysUtils, System.Classes, Data.DB, FireDAC.Stan.Intf, FireDAC.Stan.Option, FireDAC.Stan.Param,
  FireDAC.Stan.Error, FireDAC.DatS, FireDAC.Phys.Intf, FireDAC.DApt.Intf, FireDAC.Comp.DataSet, FireDAC.Comp.Client;

type
  TdmCalc = class(TDataModule)
    memLines: TFDMemTable;
    memLinesID: TIntegerField;
    memLinesQTY: TIntegerField;
    memLinesPRICE: TFloatField;
    memLinesGROSS: TFloatField;
    memLinesVAT: TFloatField;
    memLinesTOTAL: TFloatField;
    procedure memLinesCalcFields(DataSet: TDataSet);
  public
    Calls: Integer;
  end;

implementation

{$R *.dfm}

procedure TdmCalc.memLinesCalcFields(DataSet: TDataSet);
begin
  Inc(Calls);
end;

end.
