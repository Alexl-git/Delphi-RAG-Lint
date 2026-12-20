program ShapesRun;

{$APPTYPE CONSOLE}

uses
  Cov.Shapes in 'Cov.Shapes.pas';

var
  Outer: TOuter;
  Inner: TOuter.TInner;
  Two: Twice;
begin
  Outer := TOuter.Create;
  Inner := TOuter.TInner.Create;
  Two := Twice.Create;
  Writeln(Two.Twice(2));
  Writeln(Inner.Deep(1));
  Writeln(Outer.Over(1));
  Writeln(Outer.First(1));
  Writeln(Outer.Convert<Integer>(1));
  Writeln(Plain(1));
  Writeln(Both(1));
  Writeln(PlainAnon(1));
  Writeln(TPair<Integer>.Pick(1, False));
  Writeln(TPair<string>.Pick('a', True));
  Writeln(TPair<Integer, string>.Pick(1, 'b'));
  Writeln(TSole<Integer>.Pick(1, False));
  Writeln(TSole<string>.Pick('a', True));
  Writeln((TMoney.From(1) + TMoney.From(2)).Value);
  Two.Free;
  Inner.Free;
  Outer.Free;
end.
