unit uItems;

interface

uses
  System.Classes, Vcl.Forms, Data.DB, FireDAC.Comp.Client;

type
  TfrmItems = class(TForm)
    qryItems: TFDQuery;
    qryItemsID: TIntegerField;
    qryItemsUNITID: TIntegerField;
    qryItemsQTY: TIntegerField;
    qryItemsUNITNAME: TStringField;
    qryItemsTOTAL: TFloatField;
    qryItemsSUMQ: TAggregateField;
    qryUnits: TFDQuery;
    qryUnitsID: TIntegerField;
    qryUnitsNAME: TStringField;
    qryUnits2: TFDQuery;
    qryUnits2ID: TIntegerField;
    qryUnits2NAME: TStringField;
    procedure qryItemsTOTALGetText(Sender: TField; var Text: string; DisplayText: Boolean);
  end;

implementation

{$R *.dfm}

procedure TfrmItems.qryItemsTOTALGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
  Text := Sender.AsString;
end;

end.