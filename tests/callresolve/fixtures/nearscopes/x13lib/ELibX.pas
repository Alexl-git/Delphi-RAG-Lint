unit ELibX;
interface
type
  ELibBase = class
    constructor CreateFmt(const pText: string);
  end;
  ELibHeap = class(ELibBase);
implementation
constructor ELibBase.CreateFmt(const pText: string); begin Writeln('library: ', pText); end;
end.
