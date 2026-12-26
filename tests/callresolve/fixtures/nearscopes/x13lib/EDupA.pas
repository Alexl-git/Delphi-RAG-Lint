unit EDupA;
interface
type
  EDup = class
    constructor CreateDup(const pText: string);
  end;
implementation
constructor EDup.CreateDup(const pText: string); begin Writeln('EDupA: ', pText); end;
end.
