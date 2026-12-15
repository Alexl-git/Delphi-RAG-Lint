unit uServer169;

interface

uses
  uProto169;

procedure Handle(pCmd: TCmd169);

implementation

procedure Handle(pCmd: TCmd169);
begin
  case pCmd of
    cmdPing169: ;
    cmdSave169: ;
  end;
end;

end.
