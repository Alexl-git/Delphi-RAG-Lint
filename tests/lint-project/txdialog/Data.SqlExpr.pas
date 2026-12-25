unit Data.SqlExpr;

{ Stand-in for the database unit. }

interface

type
  TSQLConnection = class
  public
    procedure BeginTransaction;
    procedure CommitFreeAndNil;
    procedure RollbackFreeAndNil;
  end;

implementation

procedure TSQLConnection.BeginTransaction;
begin
end;

procedure TSQLConnection.CommitFreeAndNil;
begin
end;

procedure TSQLConnection.RollbackFreeAndNil;
begin
end;

end.
