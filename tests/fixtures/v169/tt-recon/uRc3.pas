unit uRc3;

interface

uses
  Classes, Forms, DB, DBTables;

type
  TfrmRc3 = class(TForm)
    tbl3: TTable;
    tbl3J: TStringField;
    procedure tbl3JGetText(Sender: TField; var Text: string; DisplayText: Boolean);
  end;

implementation

{$R *.dfm}

procedure TfrmRc3.tbl3JGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
  Text := 'J' + tbl3J.AsString;
end;

end.
