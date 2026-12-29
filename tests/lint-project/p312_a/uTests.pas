unit uTests;

interface

uses
  uTestBase, uPlainBase;

type
  TOrderTest = class(TTestBase) // OK rtti-unavailable
  published
    procedure Adds;
  end;

  TLostTest = class(TNoInfoBase) // HIT rtti-unavailable
  published
    procedure Adds;
  end;

implementation

procedure TOrderTest.Adds;
begin
end;

procedure TLostTest.Adds;
begin
end;

end.