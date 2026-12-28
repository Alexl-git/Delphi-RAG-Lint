unit Lib.Loops;

interface

type
  TLibLoops = class
  public
    class function &For(AFirst, ALast: Integer): TLibLoops;
    procedure Wait;
  end;

implementation

class function TLibLoops.&For(AFirst, ALast: Integer): TLibLoops;
begin
  Result:= nil;
end;

procedure TLibLoops.Wait;
begin
end;

end.