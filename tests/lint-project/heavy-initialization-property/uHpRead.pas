unit uHpRead;

{ heavy-initialization, silent: the section READS the property, so only the quiet getter runs, never the
  setter that reaches the registry. }

interface

implementation

uses
  HpLibProps;

var
  GReader: THpSettings;
  GValue : string;

initialization
  GValue:= GReader.Name;
end.
