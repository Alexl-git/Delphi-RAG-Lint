unit uOrders;

{ The form of the repository value rules. A line of code that must report ends with "// FIRE"; the test names the components of the form. }

interface

uses
  System.Classes, Vcl.Forms, Vcl.StdCtrls, Vcl.DBCtrls, Data.DB, FireDAC.Comp.Client;

type
  TfrmOrders = class(TForm)
    qryOrders: TFDQuery;
    qryOrdersSTATE: TStringField;
    qryOrdersKIND: TStringField;
    dsOrders: TDataSource;
    cbStateBad: TDBComboBox;
    cbStateGood: TDBComboBox;
    cbStateRead: TDBComboBox;
    cbKindTranslated: TDBComboBox;
    cbShiftBad: TDBComboBox;
    cbNote: TDBComboBox;
    updBad: TFDUpdateSQL;
    updGood: TFDUpdateSQL;
    cmdBad: TFDCommand;
    procedure FormCreate(Sender: TObject);
    procedure qryOrdersKINDSetText(Sender: TField; const Text: string);
  end;

implementation

{$R *.dfm}

procedure TfrmOrders.FormCreate(Sender: TObject);
begin
  qryOrdersSTATE.AsString := 'X'; // FIRE
  qryOrdersSTATE.Value := 'B';
  qryOrdersKIND.Clear; // NULL
  qryOrders.Post;
  if qryOrdersSTATE.AsString = 'X' then
    Close;
end;

procedure TfrmOrders.qryOrdersKINDSetText(Sender: TField; const Text: string);
begin
  Sender.AsString := LowerCase(Text);
end;

end.