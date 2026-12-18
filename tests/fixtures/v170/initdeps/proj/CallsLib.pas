unit CallsLib;

{ INITDEPS fixture: the initialization calls a library routine the project index does not hold. }

interface

uses
  Lib.Sys.Api;

implementation

initialization
  LibInit;

end.