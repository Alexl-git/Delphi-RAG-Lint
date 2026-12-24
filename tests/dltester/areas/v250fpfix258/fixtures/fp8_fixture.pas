unit fp8_fixture;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFp8Fixture = class
  public
    [Setup]
    procedure Prep;
    [TearDown]
    procedure Done;
    [Test]
    procedure CheckAdd;
    [Test, TestCase('one', '1')] procedure CheckOne(P: Integer);
    procedure FixtureHelper;
  end;

  TFp8Plain = class
  public
    procedure RunPlain;
  end;

implementation

procedure TFp8Fixture.Prep;
begin
end;

procedure TFp8Fixture.Done;
begin
end;

procedure TFp8Fixture.CheckAdd;
begin
end;

procedure TFp8Fixture.CheckOne(P: Integer);
begin
end;

procedure TFp8Fixture.FixtureHelper;
begin
end;

procedure TFp8Plain.RunPlain;
begin
end;

end.
