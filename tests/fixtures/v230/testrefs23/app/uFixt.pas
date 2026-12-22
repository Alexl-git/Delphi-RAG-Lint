unit uFixt;

interface

type
  TFixt = class
  public
    procedure Run;
  end;

implementation

uses
  DUnitX.TestFramework;

procedure TFixt.Run;
begin
end;

initialization
  TDUnitX.RegisterTestFixture(TFixt);

end.