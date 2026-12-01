unit uHpShadow;

{ heavy-initialization, silent: the setter calls a library method named Reset -- the index binds it to that
  method, so it is not the RTL file routine Reset. }

interface

implementation

uses
  HpLibProps;

var
  GShadow: THpSettings;

initialization
  GShadow.Mode:= 1;
end.
