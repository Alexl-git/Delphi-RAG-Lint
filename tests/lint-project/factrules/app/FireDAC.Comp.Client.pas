unit FireDAC.Comp.Client;

{ Stand-in for the FireDAC unit. }

interface

uses
  Data.DB;

type
  TFDRdbmsDataSet = class(TDataSet)
  end;

  TFDQuery = class(TFDRdbmsDataSet)
  end;

  TFDMemTable = class(TDataSet)
  end;

  TFDCustomConnection = class
  public
    function ExecSQL(const ASQL: string): Integer;
  end;

  TFDConnection = class(TFDCustomConnection)
  end;

implementation

function TFDCustomConnection.ExecSQL(const ASQL: string): Integer;
begin
  Result:= 0;
end;

end.
