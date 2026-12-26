unit EUse;
interface
uses EAlias;
type
  ESame = class(EHeap);
procedure Run;
implementation
procedure Run;
begin
  ELeak.CreateFmt('by define').Free;
  EPlainLeak.CreateFmt('by unit').Free;
  ESame.CreateFmt('same name').Free;
  ELibMem.CreateFmt('the alias').Free;
  ELibLeak.CreateFmt('below it').Free;
  ELibLeak2.CreateFmt('two aliases').Free;
end;
end.
