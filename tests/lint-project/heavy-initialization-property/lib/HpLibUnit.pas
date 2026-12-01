unit HpLibUnit;

interface

procedure HpLibSaveSettings;

implementation

uses
  System.Win.Registry;

procedure HpLibSaveSettings;
var
  Reg: TRegistry;
begin
  Reg:= TRegistry.Create;
  try
    Reg.WriteString('x', 'y');
  finally
    Reg.Free;
  end;
end;

end.
