unit uIconNamed;

{ The resource file is named, but the sources came without their binary files: the icon is not known. }

interface

uses
  Classes;

type
  TNamedIcon = class(TComponent)
  end;

procedure Register;

implementation

{$R *.dfm}
{$R NamedIcon.dcr}

procedure Register;
begin
  RegisterComponents('Fixture', [TNamedIcon]); // OK component-palette-icon
end;

end.
