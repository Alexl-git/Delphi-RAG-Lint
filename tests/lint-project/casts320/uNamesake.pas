unit uNamesake;

{ 2.20: a form with a handler of the name of one in uSender; it says nothing about that one. }

interface

uses
  uBase;

type
  TNamesakeForm = class(TForm)
    edOnly: TEdit;
    procedure ModeChange(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TNamesakeForm.ModeChange(Sender: TObject);
begin
  Tag:= TEdit(Sender).Tag;
end;

end.
