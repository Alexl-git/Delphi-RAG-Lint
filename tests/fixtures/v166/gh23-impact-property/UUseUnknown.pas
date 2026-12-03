unit UUseUnknown;
interface
procedure SetUnknown;
implementation
uses ExtLib;
procedure SetUnknown;
var E: TExternal;
begin
  E := TExternal.Create;
  E.UserPassword := 'y';
  E.Pwd := 'q';
end;
end.