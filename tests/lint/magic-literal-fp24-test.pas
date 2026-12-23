unit MagicLiteralFp24Test;

interface

type
  [TestFixture]
  TSample = class
  public
    [Test]
    procedure PinsNumbers;
  end;

implementation

procedure TSample.PinsNumbers;
var
  N: Integer;
begin
  N := 37;
  if N > 41 then N := 53;
end;

end.
