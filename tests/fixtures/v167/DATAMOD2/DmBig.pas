unit DmBig;

{ DATAMOD-2 fixture: 26 datasets, one more than the datamodule-too-large default (25). Every dataset is opened
  in code, so none of them is an unused component. }

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TdmBig = class(TDataModule) // FIRE datamodule-too-large
    q01: TFDQuery;
    q02: TFDQuery;
    q03: TFDQuery;
    q04: TFDQuery;
    q05: TFDQuery;
    q06: TFDQuery;
    q07: TFDQuery;
    q08: TFDQuery;
    q09: TFDQuery;
    q10: TFDQuery;
    q11: TFDQuery;
    q12: TFDQuery;
    q13: TFDQuery;
    q14: TFDQuery;
    q15: TFDQuery;
    q16: TFDQuery;
    q17: TFDQuery;
    q18: TFDQuery;
    q19: TFDQuery;
    q20: TFDQuery;
    q21: TFDQuery;
    q22: TFDQuery;
    q23: TFDQuery;
    q24: TFDQuery;
    q25: TFDQuery;
    q26: TFDQuery;
  public
    procedure OpenAll;
  end;

var
  dmBig: TdmBig;

implementation

{$R *.dfm}

procedure TdmBig.OpenAll;
begin
  q01.Open;
  q02.Open;
  q03.Open;
  q04.Open;
  q05.Open;
  q06.Open;
  q07.Open;
  q08.Open;
  q09.Open;
  q10.Open;
  q11.Open;
  q12.Open;
  q13.Open;
  q14.Open;
  q15.Open;
  q16.Open;
  q17.Open;
  q18.Open;
  q19.Open;
  q20.Open;
  q21.Open;
  q22.Open;
  q23.Open;
  q24.Open;
  q25.Open;
  q26.Open;
end;

end.
