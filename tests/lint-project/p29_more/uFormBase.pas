unit uFormBase;

interface

uses System.Classes;

type
  TFormBase = class(TComponent)
    procedure FormCreate(Sender: TObject);
  end;

implementation

procedure TFormBase.FormCreate(Sender: TObject);
begin
  Tag:= 1;
end;

end.
