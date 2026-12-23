unit uLibReader;

interface

procedure ReadLib;

implementation

uses
  System.LibGlobals;

procedure ReadLib;
begin
  LibGlobalMode:= Length(pidLibWin32) + Length(pidLibWin64);
  LibGlobalFlag:= LibGlobalMode;
end;

end.
