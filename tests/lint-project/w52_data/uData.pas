unit uData;

interface

type
  TDataSet = class
    Active: Boolean;
    procedure Open;
    procedure Close;
    procedure First;
  end;
  TQuery = class(TDataSet)
  end;
  TDataSource = class
    DataSet: TDataSet;
  end;
  TForm1 = class
    dsrOrders: TDataSource;
    FTables: array[0..3] of TDataSet;
    FQuery: TDataSet;
    function NewQuery: TDataSet;
    procedure ShowFirst;
    procedure ShowTable(AIndex: Integer);
    procedure InlineName(AIndex: Integer);
    procedure FromMaker;
    procedure FromIndexedMaker;
    procedure OwnThenOther(AOther: Boolean);
    procedure FreedHere;
    procedure Own;
    procedure BothWays;
    procedure BothWaysExit(ASkip: Boolean);
    procedure OneWay;
    procedure SomeOnly;
    procedure FreedByHelper;
    procedure ShownByHelper;
    procedure LentAndClosed;
    procedure LentReopened;
    procedure ParamAlias(AData: TDataSet);
    procedure FieldAlias;
    procedure SelfAlias;
  end;

implementation

uses
  System.SysUtils;

procedure FDFree(const AObj: TObject);
begin
  AObj.Free;
end;

procedure TDataSet.Open;
begin
  Active:= True;
end;

procedure TDataSet.Close;
begin
  Active:= False;
end;

procedure TDataSet.First;
begin
  if Active then Exit;
end;

function TForm1.NewQuery: TDataSet;
begin
  Result:= TQuery.Create;
end;

procedure TForm1.ShowFirst;
var
  DS: TDataSet;
begin
  DS:= dsrOrders.DataSet;
  if not DS.Active then
    DS.Open; // OK dataset-open-without-close
  DS.First;
end;

procedure TForm1.ShowTable(AIndex: Integer);
var
  T: TDataSet;
begin
  T:= FTables[AIndex];
  T.Open; // OK dataset-open-without-close
end;

procedure TForm1.InlineName(AIndex: Integer);
begin
  var T:= FTables[AIndex] as TQuery;
  T.Open; // OK dataset-open-without-close
end;

procedure TForm1.FromMaker;
var
  Q: TDataSet;
begin
  Q:= NewQuery;
  Q.Open; // HIT dataset-open-without-close
  Q.First;
end;

procedure TForm1.FromIndexedMaker;
var
  Q: TDataSet;
begin
  Q:= TQuery.Create;
  Q.Open; // HIT dataset-open-without-close
end;

procedure TForm1.OwnThenOther(AOther: Boolean);
var
  Q: TDataSet;
begin
  Q:= TQuery.Create;
  if AOther then Q:= dsrOrders.DataSet;
  Q.Open; // HIT dataset-open-without-close
end;

procedure TForm1.FreedHere;
var
  Q: TDataSet;
begin
  Q:= FTables[0];
  Q.Open; // HIT dataset-open-without-close
  Q.First;
  Q.Free;
end;

procedure TForm1.Own;
var
  Q: TQuery;
begin
  Q:= TQuery.Create;
  Q.Open; // HIT dataset-open-without-close
  Q.First;
  Q.Close;
end;

procedure TForm1.BothWays;
var
  Q: TQuery;
begin
  Q:= TQuery.Create;
  try
    Q.Open; // OK dataset-open-without-close
    Q.First;
  except
    Q.Free;
    raise;
  end;
  Q.Free;
end;

procedure TForm1.BothWaysExit(ASkip: Boolean);
var
  Q: TQuery;
begin
  Q:= TQuery.Create;
  try
    Q.Open; // HIT dataset-open-without-close
    if ASkip then Exit;
    Q.First;
  except
    Q.Free;
    raise;
  end;
  Q.Free;
end;

procedure TForm1.OneWay;
var
  Q: TQuery;
begin
  Q:= TQuery.Create;
  try
    Q.Open; // HIT dataset-open-without-close
    Q.First;
  except
    Q.Free;
    raise;
  end;
end;

procedure TForm1.SomeOnly;
var
  Q: TQuery;
begin
  Q:= TQuery.Create;
  try
    Q.Open; // HIT dataset-open-without-close
    Q.First;
  except
    on E: EConvertError do
    begin
      Q.Free;
      raise;
    end;
  end;
  Q.Free;
end;

procedure TForm1.FreedByHelper;
var
  Q: TQuery;
begin
  Q:= TQuery.Create;
  try
    Q.Open; // OK dataset-open-without-close
    Q.First;
  finally
    FDFree(Q);
  end;
end;

procedure TForm1.ShownByHelper;
var
  Q: TQuery;
begin
  Q:= TQuery.Create;
  try
    Q.Open; // HIT dataset-open-without-close
    Q.First;
  finally
    Writeln(Q.ClassName);
  end;
end;

procedure TForm1.LentAndClosed;
var
  Q: TDataSet;
begin
  Q:= FTables[0];
  Q.Open; // HIT dataset-open-without-close
  Q.First;
  Q.Close;
end;

procedure TForm1.LentReopened;
var
  Q: TDataSet;
begin
  Q:= FTables[0];
  Q.Close;
  Q.Open; // OK dataset-open-without-close
  Q.First;
end;

procedure TForm1.ParamAlias(AData: TDataSet);
var
  Q: TDataSet;
begin
  Q:= AData;
  Q.Open; // HIT dataset-open-without-close
  Q.First;
end;

procedure TForm1.FieldAlias;
var
  Q: TDataSet;
begin
  Q:= FQuery;
  Q.Open; // HIT dataset-open-without-close
  Q.First;
end;

procedure TForm1.SelfAlias;
var
  Q: TDataSet;
begin
  Q:= Self.FQuery;
  Q.Open; // HIT dataset-open-without-close
  Q.First;
end;

end.