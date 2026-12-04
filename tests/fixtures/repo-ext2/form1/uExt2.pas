unit uExt2;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client;

type
  TOrderState = (osNew, osOpen, osDone);
  TPrio = (pLow, pHigh);

  TfrmExt2 = class(TForm)
    qryOrd: TFDQuery;
    procedure Touch;
  end;

var
  frmExt2: TfrmExt2;

implementation

procedure TfrmExt2.Touch;
begin
  qryOrd.FieldByName('USEDCODE').AsString := 'x';
end;

end.
