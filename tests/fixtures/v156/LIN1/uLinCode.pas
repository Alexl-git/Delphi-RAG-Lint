unit uLinCode;

{ Fixture of tests\autotest\run_v156_LIN1.ps1 (1.63 REVFIX S1): a field component declared in CODE only
  (FAmt, not in the DFM) read as a source. Its unpositioned 'field' twin must be judged AFTER its 'ref' row,
  or it adds a spurious "unknown field" reason. Never compiled: it is indexed. }

interface

uses
  System.Classes, System.SysUtils, Data.DB, FireDAC.Comp.Client, Vcl.Forms;

type
  TfLinCode = class(TForm)
    tblOrders: TFDQuery;
    tblOrdersZ: TFloatField;
  private
    FAmt: TFloatField;
    procedure FillZ;
  end;

var
  fLinCode: TfLinCode;

implementation

{$R *.dfm}

procedure TfLinCode.FillZ;
begin
  tblOrdersZ.AsFloat := FAmt.AsFloat; { M-AMT }
end;

end.