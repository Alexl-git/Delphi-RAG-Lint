unit uKid;

interface

uses
  Forms, DB, DBTables, uBase;

type
  TfrmKid = class(TfrmBase)
    procedure FormShow(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TfrmKid.FormShow(Sender: TObject);
begin
  tblParts.FieldByName('WEIGHT').DisplayLabel := 'Net weight';
  // tblParts.FieldByName('FINISH').DisplayLabel := 'Comment only';
  tblParts.FieldByName('LEVEL_NO').DisplayLabel := 'Level';
  tblParts.FieldByName('LEVEL_NO').DisplayLabel := 'Floor';
end;

end.
