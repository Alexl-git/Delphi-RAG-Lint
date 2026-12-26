unit GTwinSub;
{ An heir of each twin in another unit. }
interface
uses GTwin;
type
  TSub = class(TBox)
    procedure Put2;
  end;
  TSub<T> = class(TBox<T>)
    procedure Put2;
  end;
implementation
procedure TSub<T>.Put2;
begin
  Put;
end;
procedure TSub.Put2;
begin
  Put;
end;
end.
