unit uHpSection;

{ heavy-initialization: the section itself assigns the library property; the finding sits on that line. }

interface

implementation

uses
  HpLibProps;

var
  GSection: THpSettings;

initialization
  GSection.Name:= 'x'; // TRIGGER-SECTION
end.
