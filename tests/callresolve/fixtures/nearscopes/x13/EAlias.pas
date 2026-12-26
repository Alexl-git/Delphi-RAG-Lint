unit EAlias;
{ Aliases of a class with the unit name written, and with one of two unit names chosen by a define. }
interface
uses {$IFDEF WITH_SCOPES}Some.EHeapX, Some.ELibX{$ELSE}EHeapX, ELibX{$ENDIF};
type
  EMem = {$IFDEF WITH_SCOPES}Some.EHeapX{$ELSE}EHeapX{$ENDIF}.EHeap;
  ELeak = class(EMem);
  EPlain = EHeapX.EHeap;
  EPlainLeak = class(EPlain);
  EHeap = EHeapX.EHeap;
  { the target is in the library index only }
  ELibMem = {$IFDEF WITH_SCOPES}Some.ELibX{$ELSE}ELibX{$ENDIF}.ELibHeap;
  ELibLeak = class(ELibMem);
  ELibAgain = ELibMem;
  ELibLeak2 = class(ELibAgain);
implementation
end.
