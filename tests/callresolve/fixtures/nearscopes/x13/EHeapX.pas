unit EHeapX;
interface
type
  EBaseX = class
    constructor CreateFmt(const pText: string);
  end;
  EHeap = class(EBaseX);
implementation
constructor EBaseX.CreateFmt(const pText: string); begin Writeln(pText); end;
end.
