unit StrExpect;

{ Fixture for string-equality-comparison: a test unit states the exact text it expects. Nothing here may report. }

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TExpect = class
  public
    [Test] procedure Shown;
  end;

implementation

function Rendered: string;
begin
  Result:= 'Two Files';
end;

procedure TExpect.Shown;
begin
  var LText: string:= Rendered;
  if LText = 'Two Files' then Exit;
  Assert.Fail('shown');
end;

end.
