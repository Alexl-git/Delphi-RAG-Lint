unit uTrans;

interface

type
  TConn = class(TObject)
  public
    InTransaction: Boolean;
    procedure StartTransaction;
    procedure Commit;
    procedure Rollback;
  end;

  TLoader = class(TObject)
  private
    FConn: TConn;
    FFailed: Boolean;
    procedure Work;
    procedure RollbackAll;
    procedure LoadOne;
    procedure LoadTwo;
    procedure LoadThree;
    procedure LoadFour;
  public
    procedure Folder;
    procedure All;
    procedure Plain;
  end;

implementation

procedure TConn.StartTransaction;
begin
  InTransaction:= True;
end;

procedure TConn.Commit;
begin
  InTransaction:= False;
end;

procedure TConn.Rollback;
begin
  InTransaction:= False;
end;

procedure TLoader.Work;
begin
  FFailed:= False;
end;

procedure TLoader.RollbackAll;
begin
  FConn.Rollback;
end;

procedure TLoader.LoadOne;
begin
  if not FConn.InTransaction then FConn.StartTransaction;
  try
    Work;
  except
    FFailed:= True;
  end;
  FConn.Commit;
end;

procedure TLoader.LoadTwo;
begin
  if not FConn.InTransaction then FConn.StartTransaction; // HIT transaction-without-rollback
  try
    Work;
  except
    FFailed:= True;
  end;
  FConn.Commit;
end;

procedure TLoader.LoadThree;
begin
  FConn.StartTransaction; // HIT transaction-without-rollback
  try
    Work;
  except
    FFailed:= True;
  end;
  FConn.Commit;
end;

procedure TLoader.LoadFour;
begin
  if not FConn.InTransaction then FConn.StartTransaction; // HIT transaction-without-rollback
  try
    Work;
  except
    FFailed:= True;
  end;
  FConn.Commit;
end;

{ One is called by this routine only, and the caller of this routine rolls back. }
procedure TLoader.Folder;
begin
  LoadOne;
  LoadTwo;
  LoadThree;
end;

procedure TLoader.All;
begin
  try
    Folder;
  except
    RollbackAll;
    raise;
  end;
end;

procedure TLoader.Plain;
begin
  LoadTwo;
end;

end.
