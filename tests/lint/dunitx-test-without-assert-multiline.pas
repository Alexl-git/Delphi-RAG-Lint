unit DunitxTestWithoutAssertMultiline;

{ 1.70 SMALLROWS: a Delphi 12+ ''' multi-line string in a test body is one literal. Its content
  (here a whole unit whose end. would close the routine) must not end the routine, so the asserts after it count.
  Positive control: dunitx-test-without-assert-multiline-ctl.pas. }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMultiTests = class
  public
    [Test]
    procedure ChecksAfterMultiline;
  end;

implementation

procedure Write(const AText: string);
begin
end;

procedure TMultiTests.ChecksAfterMultiline;
begin
  Write('''
      unit alpha;
      interface
      uses
        beta in 'beta.pas';
      implementation
      procedure A;
      begin
      end;
      end.
      ''');
  var S:= 'x';
  Assert.AreEqual(1, 1, S);
end;

end.
