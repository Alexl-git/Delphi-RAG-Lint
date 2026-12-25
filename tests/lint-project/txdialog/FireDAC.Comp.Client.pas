unit FireDAC.Comp.Client;

{ Stand-in for the FireDAC unit. }

interface

type
  TFDCustomConnection = class
  public
    procedure StartTransaction;
    procedure Commit;
    procedure Rollback;
    function InTransaction: Boolean;
    procedure ExecSQL(const ASql: string);
  end;

  TFDConnection = class(TFDCustomConnection)
  end;

implementation

procedure TFDCustomConnection.StartTransaction;
begin
end;

procedure TFDCustomConnection.Commit;
begin
end;

procedure TFDCustomConnection.Rollback;
begin
end;

function TFDCustomConnection.InTransaction: Boolean;
begin
  Result:= False;
end;

procedure TFDCustomConnection.ExecSQL(const ASql: string);
begin
end;

end.
