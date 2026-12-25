unit uRigTests;

interface

uses
  uRig;

type
  TestFixtureAttribute = class(TCustomAttribute)
  end;

  SetupFixtureAttribute = class(TCustomAttribute)
  end;

  { a fixture: its set-up and its helpers drive the class under test }
  [TestFixture]
  TRigTests = class
  public
    [SetupFixture]
    procedure SetupFixture;
    procedure Judge(const pRig: TRig);
  end;

  { a base of fixtures without the class attribute: the set-up method is marked }
  TRigTestBase = class
  public
    [SetupFixture]
    procedure Arrange(const pRig: TRig);
    procedure Helper(const pRig: TRig); // HIT
  end;

implementation

procedure TRigTests.SetupFixture;
var
  R: TRig;
begin
  R:= TRig.Create;
  R.Load('a');
  R.Turn;
  R.Turn;
  R.Stop;
end;

procedure TRigTests.Judge(const pRig: TRig);
begin
  pRig.Load('a');
  pRig.Turn;
  pRig.Turn;
  pRig.Stop;
end;

procedure TRigTestBase.Arrange(const pRig: TRig);
begin
  pRig.Load('a');
  pRig.Turn;
  pRig.Turn;
  pRig.Stop;
end;

procedure TRigTestBase.Helper(const pRig: TRig);
begin
  pRig.Load('a');
  pRig.Turn;
  pRig.Turn;
  pRig.Stop;
end;

end.
