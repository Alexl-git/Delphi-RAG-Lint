unit v166_fp166_dataset_reuse;
{ FP166 family A (dataset-open-without-close). Shapes from ORM3:
  uPLANT_SERVER.PAS:321 (133 generated u*_SERVER.PAS Load routines) and the
  CLIENT memtables uMain.Model.pas:62, ControlPlan2.pas:2145, GAGEFRM2.PAS:240. }

interface

type
  TDataService = class
  private
    QRYLoad: TFDQuery;
    QRYOther: TFDQuery;
    TBL: TFDMemTable;
    function Load(ID: Integer): Boolean;
    function LoadNoGuard(ID: Integer): Boolean;
    procedure ShowTable;
  end;

implementation

{ A1 FP: the member query is closed at entry and re-opened -- the reused-cursor
  idiom of every generated Load. The next call (or the owner's destructor)
  closes it; nothing leaks. }
function TDataService.Load(ID: Integer): Boolean;
begin
  Result:= False;
  if QRYLoad.Active then QRYLoad.Close;
  try
    QRYLoad.ParamByName('ID').AsLargeInt:= ID;
    QRYLoad.Open;
    Result:= QRYLoad.RecordCount > 0;
  except
    on E: Exception do Result:= False;
  end;
end;

{ A1 TP control: a member query opened with no close anywhere -- still fires. }
function TDataService.LoadNoGuard(ID: Integer): Boolean;
begin
  QRYOther.ParamByName('ID').AsLargeInt:= ID;
  QRYOther.Open;
  Result:= QRYOther.RecordCount > 0;
end;

{ A1 TP control: a LOCAL query closed before the open dies with the routine,
  so the pre-close protects nothing -- still fires. }
procedure LocalReuse;
var
  Q: TFDQuery;
begin
  Q:= TFDQuery.Create(nil);
  Q.Close;
  Q.Open;
  Q.First;
end;

{ A2 FP: an in-memory table holds no server cursor (member field). }
procedure TDataService.ShowTable;
begin
  if TBL.Active then TBL.EmptyDataSet else TBL.Open;
end;

{ A2 FP: an in-memory local and a function result of an in-memory type. }
procedure LocalMem;
var
  M: TFDMemTable;
begin
  M:= TFDMemTable.Create(nil);
  M.Open;
end;

function NewMem: TFDMemTable;
begin
  Result:= TFDMemTable.Create(nil);
  Result.Open;
end;

end.