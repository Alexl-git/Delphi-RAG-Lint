unit Data.Win.ADODB;

{ Stand-in for the database unit. }

interface

type
  TADOConnection = class
  public
    procedure BeginTrans;
    procedure CommitTrans;
    procedure RollbackTrans;
  end;

implementation

procedure TADOConnection.BeginTrans;
begin
end;

procedure TADOConnection.CommitTrans;
begin
end;

procedure TADOConnection.RollbackTrans;
begin
end;

end.
