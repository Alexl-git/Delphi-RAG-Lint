unit logtest;

{ Tests known by the names of file and class. What they call belongs to a value of a type that is not in the index. }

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
  var Page:= CurrentPage;
  Page.Stamp(1);
end;

procedure TLogTests.ClearsElsewhere;
begin
  var Page:= CurrentPage;
  Page.Clear;
end;

end.
