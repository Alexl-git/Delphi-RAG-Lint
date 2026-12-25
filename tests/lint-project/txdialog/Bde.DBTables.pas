unit Bde.DBTables;

{ Stand-in for the database unit. }

interface

type
  TDatabase = class
  public
    procedure StartTransaction;
    procedure Commit;
    procedure Rollback;
  end;

implementation

procedure TDatabase.StartTransaction;
begin
end;

procedure TDatabase.Commit;
begin
end;

procedure TDatabase.Rollback;
begin
end;

end.
