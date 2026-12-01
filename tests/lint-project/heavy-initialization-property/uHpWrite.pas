unit uHpWrite;

{ heavy-initialization: the section calls a routine that ASSIGNS a library property whose setter reaches
  the registry. }

interface

implementation

uses
  HpLibProps;

var
  GSettings: THpSettings;

procedure Boot;
begin
  GSettings.Name:= 'x';
end;

initialization
  Boot; // TRIGGER-WRITE
end.
