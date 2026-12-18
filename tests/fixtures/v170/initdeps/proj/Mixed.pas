unit Mixed;

{ INITDEPS fixture, control: a library call AND a name nobody declares -- the library unit is named and the
  '?' row stays. }

interface

uses
  Lib.Sys.Api;

implementation

initialization
  LibInit;
  NobodyDeclaresThis;

end.