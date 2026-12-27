unit logtest;

{ Tests known by the names of file and class. What they call stands behind receivers of a unit that is not in the index. }

interface

uses
  shop, elsewhere;

type
  TLogTests = class
  public
    procedure StampsElsewhere;
    procedure ClearsElsewhere;
  end;

implementation

procedure TLogTests.StampsElsewhere;
begin
  Printer.Pages.Stamp(1);
end;

procedure TLogTests.ClearsElsewhere;
begin
  Printer.Pages.Clear;
end;

end.
