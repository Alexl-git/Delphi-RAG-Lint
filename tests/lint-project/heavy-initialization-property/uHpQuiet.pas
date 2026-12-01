unit uHpQuiet;

{ heavy-initialization, silent: the section assigns a property with a quiet setter and one with field
  accessors (the shape of Micronite2027.dxSettings.LoadAppearance). }

interface

implementation

uses
  HpLibProps;

var
  GQuiet: THpSettings;

initialization
  GQuiet.Quiet := 'x';
  GQuiet.Direct:= 'y';
end.
