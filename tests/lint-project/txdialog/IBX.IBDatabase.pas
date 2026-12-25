unit IBX.IBDatabase;

{ Stand-in for the database unit. }

interface

type
  TIBTransaction = class
  public
    procedure StartTransaction;
    procedure Commit;
    procedure Rollback;
  end;

implementation

procedure TIBTransaction.StartTransaction;
begin
end;

procedure TIBTransaction.Commit;
begin
end;

procedure TIBTransaction.Rollback;
begin
end;

end.
