unit RcfUnit;

{ uses-not-alphabetical autofix: the GATE refuses this sort. RcfAlpha and RcfZeta both declare TThing; the LAST unit of
  the clause wins, so the sorted clause binds TThing to RcfZeta's string and T := 1 no longer compiles (build 2 error,
  the fix is rolled back). A compatible same-named declaration would rebind SILENTLY -- why the fix is risky + manual-only. }

interface

procedure RunAll;

implementation

uses
  RcfZeta,
  RcfAlpha;

procedure RunAll;
var
  T: TThing;
begin
  T := 1;
  Writeln(T);
end;

end.