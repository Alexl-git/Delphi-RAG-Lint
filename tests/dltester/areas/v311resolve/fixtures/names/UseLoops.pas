unit UseLoops;

interface

uses
  Lib.Loops;

type
  TOwnLoops = class
  public
    class function &For(AFirst, ALast: Integer): TOwnLoops;
    procedure Wait;
  end;

procedure Run;

implementation

class function TOwnLoops.&For(AFirst, ALast: Integer): TOwnLoops;
begin
  Result:= nil;
end;

procedure TOwnLoops.Wait;
begin
end;

procedure Run;
begin
  TOwnLoops.For(1, 2);
  TOwnLoops.&For(1, 2);
  TOwnLoops.For(1, 2).Wait;
  TLibLoops.For(1, 2);
  TLibLoops.&For(1, 2);
  TLibLoops.For(1, 2).Wait;
end;

end.