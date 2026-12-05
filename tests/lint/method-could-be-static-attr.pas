unit MethodCouldBeStaticAttr;

interface

type
  TestFixtureAttribute = class(TCustomAttribute);
  TestAttribute = class(TCustomAttribute);
  SetupAttribute = class(TCustomAttribute);

  [TestFixture]
  TCalcTests = class
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure TestAdd;
    [Test]
    [TestCase('a', '1,2')]
    procedure TestPair(A, B: Integer);
    procedure Helper;
  end;

implementation

procedure TCalcTests.Setup;
begin
  WriteLn('setup');
end;

procedure TCalcTests.TestAdd;
begin
  WriteLn(1 + 1);
end;

procedure TCalcTests.TestPair(A, B: Integer);
begin
  WriteLn(A + B);
end;

procedure TCalcTests.Helper;
begin
  WriteLn('helper');
end;

end.