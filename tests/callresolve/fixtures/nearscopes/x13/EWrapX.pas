unit EWrapX;
{ The unit is in the project and in the library index; EDup exists twice there, and only this unit says which one is meant. }
interface
uses EDupA;
type
  EWrap = EDup;
implementation
end.
