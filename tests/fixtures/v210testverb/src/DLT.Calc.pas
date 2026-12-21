unit DLT.Calc;

interface

type
  TCalcTests = class
  public
    [Test]
    procedure AddWorks;
    [Test]
    procedure DivideByZero;
    [Test]
    procedure LaterWork;
    [TestCase('first', '1,2')]
    procedure Sum(pA, pB: Integer);
    [Test]
    procedure Forgotten;
  end;

implementation

procedure TCalcTests.AddWorks;
begin
end;

procedure TCalcTests.DivideByZero;
begin
end;

procedure TCalcTests.LaterWork;
begin
end;

procedure TCalcTests.Sum(pA, pB: Integer);
begin
end;

procedure TCalcTests.Forgotten;
begin
end;

end.