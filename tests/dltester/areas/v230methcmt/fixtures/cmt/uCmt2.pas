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
procedure Y;  // dl:ok empty-procedure-body@ae0a -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
begin
end;
procedure TFoo.TBar.Ctl;  // dl:ok method-could-be-static@616f -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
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
