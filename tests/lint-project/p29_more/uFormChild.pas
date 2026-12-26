unit uFormChild;

interface

uses System.Classes, uFormBase;

type
  TFormChild = class(TFormBase)
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
  end;

implementation

procedure TFormChild.FormCreate(Sender: TObject);
begin
  inherited;
  Tag:= 2;
end;

procedure TFormChild.FormShow(Sender: TObject);
begin
  inherited; // HIT
  Tag:= 3;
end;

end.
