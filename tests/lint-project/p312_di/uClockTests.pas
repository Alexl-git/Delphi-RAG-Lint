unit uClockTests;

interface

uses
  DUnitX.TestFramework, Spring.Container;

type
  [TestFixture]
  TClockTest = class
  private
    FContainer: TContainer;
  public
    [Setup] procedure SetUp;
    [Test] procedure Quick;
    [Test] procedure Slow;
  end;

implementation

uses
  uTypes;

procedure TClockTest.SetUp;
begin
  FContainer := TContainer.Create;
end;

procedure TClockTest.Quick;
begin
  FContainer.RegisterType<TClock>.Implements<IClock>;
  FContainer.Build;
end;

procedure TClockTest.Slow;
begin
  FContainer.RegisterType<TSlowClock>.Implements<IClock>; // OK di-duplicate-registration
  FContainer.Build;
end;

end.
