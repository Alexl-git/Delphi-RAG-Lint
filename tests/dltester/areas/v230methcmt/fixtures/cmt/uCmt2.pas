unit uCmt2;
interface
type
  TFoo = class
  public type
    TBar = class
      procedure Baz;
      procedure Ctl;
    end;
  public
    procedure Qux;
    procedure Quux;
    procedure Line;
  end;
implementation
procedure Y;
begin
end;
procedure TFoo.TBar.Ctl;
begin
  Y; // ENC:uCmt2.TFoo.TBar.Ctl
end;
procedure TFoo{ before the dot }.Qux;
begin
  Y; // ENC:uCmt2.TFoo.Qux
end;
procedure TFoo.{ IBarV1 }TBar.Baz;
begin
  Y; // ENC:uCmt2.TFoo.TBar.Baz
end;
procedure TFoo.(* IFooV2 *)Quux;
begin
  Y; // ENC:uCmt2.TFoo.Quux
end;
procedure TFoo. // a line comment
  Line;
begin
  Y; // ENC:uCmt2.TFoo.Line
end;
end.
