unit Bases;
interface
type
  IObserver = interface
    procedure Changed;
  end;
  TBase = class
  protected
    FCount: Integer;
  end;
procedure RegisterObserver(const AObserver: IObserver);
implementation
var
  GLast: IObserver;
procedure RegisterObserver(const AObserver: IObserver);
begin
  GLast:= AObserver;
end;
end.
