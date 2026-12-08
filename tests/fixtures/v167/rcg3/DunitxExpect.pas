unit DunitxExpect;

interface

uses
  DUnitX.TestFramework;

type
  EFoo = class(Exception);

  [TestFixture]
  TT = class
  public
    [Test] procedure A;
    [Test] procedure B;
    [Test] procedure C;
    [Test] procedure D;
    [Test] procedure E;
    [Test] procedure F;
    procedure NotATest;
  end;

  TPlain = class
  public
    procedure Run;
  end;

implementation

procedure DoBad;
begin
end;

procedure TT.A;
begin
  try  // FIRE dunitx-expected-exception-without-fail
    DoBad;
  except
    on E: EFoo do
      Assert.AreEqual('boom', E.Message);
  end;
end;

procedure TT.B;
begin
  try
    DoBad;
  except
    on E: EFoo do
      raise;
  end;
end;

procedure TT.C;
begin
  try
    DoBad;
    Assert.Fail('no raise');
  except
    on E: EFoo do
      Assert.AreEqual('boom', E.Message);
  end;
end;

procedure TT.D;
var
  Raised: Boolean;
begin
  Raised := False;
  try
    DoBad;
  except
    on EFoo do
      Raised := True;
  end;
  Assert.IsTrue(Raised);
end;

procedure TT.E;
begin
  try
    DoBad;
  except
  end;
end;

procedure TT.F;
var
  Raised: Integer;
begin
  Raised := 0;
  try
    DoBad;
  except
    on EFoo do
      Inc(Raised);
  end;
  Assert.AreEqual(1, Raised);
end;

procedure TT.NotATest;
begin
  try
    DoBad;
  except
    on E: EFoo do
      Assert.AreEqual('boom', E.Message);
  end;
end;

procedure TPlain.Run;
begin
  try
    DoBad;
  except
    on E: EFoo do
      Writeln(E.Message);
  end;
end;

end.
