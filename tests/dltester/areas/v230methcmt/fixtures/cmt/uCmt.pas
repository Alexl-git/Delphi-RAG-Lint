unit uCmt;
interface
type
  TFoo = class
    procedure Bar;
    procedure Baz;
  end;
implementation
procedure X;  // dl:ok empty-procedure-body@194b -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
begin
end;
procedure TFoo.{ IFooV1 }Bar;
begin
  X;
end;
procedure TFoo.Baz;  // dl:ok method-could-be-static@e06d -- REVIEWED 2026-12-21 LZ23-1: parser-input fixture of DLTester area; the empty/unused shape is what the test asserts (never compiled), changing it would change the test
begin
  X;
end;
end.
