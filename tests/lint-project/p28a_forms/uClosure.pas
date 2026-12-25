unit uClosure;

interface

procedure StartAll(pCount: Integer);

implementation

uses
  System.Threading;

procedure Work(pNumber: Integer);
begin
  Writeln(pNumber);
end;

procedure StartAll(pCount: Integer);
var
  I, Number, Other: Integer;
  Alone: Integer;
begin
  Other := 1;
  for I := 1 to pCount do
  begin
    Number := I * 2;
    Alone := I;
    TTask.Run(procedure begin Work(Number); end); // HIT
    TTask.Run(procedure begin Work(Alone); end); // HIT
    TTask.Run(procedure begin Work(Other); end);
  end;
end;

end.
