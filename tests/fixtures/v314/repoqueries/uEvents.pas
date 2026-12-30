unit uEvents;

interface

uses
  System.Classes, Data.DB, FireDAC.Comp.Client;

type
  TdmEvents = class(TDataModule)
    qryOrders: TFDQuery;
    qryOrdersID: TLargeintField;
    qryOrdersNOTE: TStringField;
    qryOrdersREGION: TStringField;
    qryOrdersCUST_CODE: TStringField;
    procedure qryOrdersNOTEGetText(Sender: TField; var Text: string; DisplayText: Boolean);
    procedure qryOrdersREGIONValidate(Sender: TField);
    procedure qryOrdersCUST_CODEChange(Sender: TField);
  end;

implementation

{$R *.dfm}

procedure TdmEvents.qryOrdersNOTEGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
end;

procedure TdmEvents.qryOrdersREGIONValidate(Sender: TField);
begin
  if Sender.AsString = '' then
    raise EDatabaseError.Create('Region is missing');
end;

procedure TdmEvents.qryOrdersCUST_CODEChange(Sender: TField);
begin
  Tag := Tag + 1;
end;

end.