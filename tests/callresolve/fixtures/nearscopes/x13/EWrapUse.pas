unit EWrapUse;
interface
uses EWrapX;
type
  EBelowWrap = class(EWrap);
procedure RunWrap;
implementation
procedure RunWrap;
begin
  EBelowWrap.CreateDup('through the alias').Free;
end;
end.
