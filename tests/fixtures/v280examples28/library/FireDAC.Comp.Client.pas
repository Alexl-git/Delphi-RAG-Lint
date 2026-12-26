unit FireDAC.Comp.Client;

{ Stand-in for the FireDAC unit: just the declarations the rule examples need. }

interface

uses
  System.Classes;

type
  TFDConnection = class(TComponent)
  public
    procedure StartTransaction;
    procedure Commit;
    procedure Rollback;
    function ExecSQL(const ASQL: string): Integer;
  end;

  TFDQuery = class(TComponent)
  public
    procedure Open;
  end;

implementation

procedure TFDConnection.StartTransaction;
begin
end;

procedure TFDConnection.Commit;
begin
end;

procedure TFDConnection.Rollback;
begin
end;

function TFDConnection.ExecSQL(const ASQL: string): Integer;
begin
  Result := 0;
end;

procedure TFDQuery.Open;
begin
end;

end.
