unit MemberLib;

{ INITDEPS fixture: the initialization calls a library class method (a member access bound to the library). }

interface

uses
  Lib.Sys.Api;

implementation

initialization
  TApi.Hello;

end.