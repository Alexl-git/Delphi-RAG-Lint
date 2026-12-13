unit uRc2;

interface

uses
  Classes, Forms, DB, DBTables;

type
  TfrmRc2 = class(TForm)
    tbl2: TTable;
    tbl2H: TStringField;
    procedure tbl2HGetText(Sender: TField; var Text: string; DisplayText: Boolean);
  end;

implementation

{$R *.dfm}

procedure TfrmRc2.tbl2HGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
  Text := tbl2H.AsString + '!';
end;

end.
