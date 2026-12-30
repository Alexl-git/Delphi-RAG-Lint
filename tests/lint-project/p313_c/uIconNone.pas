unit uIconNone;

interface

uses
  Classes;

type
  TNoIcon = class(TComponent)
  end;

procedure Register;

implementation

procedure Register;
begin
  RegisterComponents('Fixture', [TNoIcon]); // HIT component-palette-icon
end;

end.
