unit Fixture;

interface

procedure Run;

implementation

uses
  Winapi.Windows;

procedure Work(X: Integer);
begin
  OutputDebugString('alone');
  OutputDebugString('x'); Writeln('two on a line');
  OutputDebugString('x'); // a note
  if X > 1 then OutputDebugString('x');
  Writeln('after a single-line if');
  if X > 1 then
    OutputDebugString('x');
  Writeln('after a two-line if');
  case X of
    1: Writeln('one');
    2: OutputDebugString('x');
  end;
end;

procedure Run;
begin
  Work(1);
end;

end.
