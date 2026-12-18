unit DunitxTestWithoutAssertMultilineCtl;

{ 1.70 SMALLROWS: a Delphi 12+ ''' multi-line string in a test body is one literal. Its content
  (here a whole unit whose end. would close the routine) must not end the routine, so the asserts after it count.
  Positive control (this file): the only test has the same literal and no check, and is still reported. }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMultiTests = class
  public
    [Test]
    procedure MultilineOnly;
  end;

implementation

procedure Write(const AText: string);
begin
end;

procedure TMultiTests.MultilineOnly;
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
end;

end.
