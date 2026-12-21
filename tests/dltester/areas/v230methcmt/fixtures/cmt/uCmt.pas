unit uCmt;
interface
type
  TFoo = class
    procedure Bar;
    procedure Baz;
  end;
implementation
procedure X;
begin
end;
procedure TFoo.{ IFooV1 }Bar;
begin
  X;
end;
procedure TFoo.Baz;
begin
  X;
end;
end.
