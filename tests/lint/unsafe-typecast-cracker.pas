unit unsafecrack;
interface
uses Vcl.StdCtrls;
type
  TMyAccess = class(TEdit);
  TEditCracker = class(TEdit);
  TPlain = class(TEdit);
implementation

procedure Handle(Sender: TObject);
begin
  TMyAccess(Sender).SelLength := 1;
  TEditCracker(Sender).SelLength := 2;
  TPlain(Sender).Text := 'a';
end;
end.
