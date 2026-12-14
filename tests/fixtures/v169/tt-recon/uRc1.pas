unit uRc1;

interface

uses
  Classes, Forms, DB, DBTables;

type
  TfrmRc1 = class(TForm)
    tblT: TTable;
    tblTH: TStringField;
    tblTJ: TStringField;
    procedure tblTHGetText(Sender: TField; var Text: string; DisplayText: Boolean);
    procedure tblTJGetText(Sender: TField; var Text: string; DisplayText: Boolean);
  end;

implementation

{$R *.dfm}

procedure TfrmRc1.tblTHGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
  Text := tblTH.AsString + '!';
end;

procedure TfrmRc1.tblTJGetText(Sender: TField; var Text: string; DisplayText: Boolean);
begin
  Text := tblTJ.AsString;
end;

end.
