unit uFileTest;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPriceTest = class
  public
    [Test]
    procedure Reads;
  end;

implementation

uses
  System.Classes, System.SysUtils;

{ a test reads its own data }
procedure TPriceTest.Reads;
begin
  var S := TFileStream.Create('prices.txt', fmOpenRead);
  S.Free;
end;

end.
