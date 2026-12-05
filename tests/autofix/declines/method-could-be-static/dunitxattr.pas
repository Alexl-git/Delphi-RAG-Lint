unit dunitxattr;

{ method-could-be-static DECLINE (v167 AUTOFIX-FIX): DUnitX test methods carry
  [Test] / [Setup] attributes (here on their own line, the common style) and are
  found through RTTI on the fixture instance. A `class ... static` method is not
  a test any more. Every attributed method, and every method of an attributed
  class, stays an instance method. }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMathTests = class
  public
    [Test]
    procedure AddsTwo;
    [Test]
    procedure MultipliesTwo;
    procedure Helper;
  end;

implementation

procedure TMathTests.AddsTwo;
begin
  Assert.AreEqual(4, 2 + 2);
end;

procedure TMathTests.MultipliesTwo;
begin
  Assert.AreEqual(4, 2 * 2);
end;

procedure TMathTests.Helper;
begin
  Assert.Pass;
end;

initialization
  TDUnitX.RegisterTestFixture(TMathTests);

end.
