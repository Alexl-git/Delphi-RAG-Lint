unit Fixture;

interface

procedure Run;

implementation

uses
  HelpBase;

type
  TGrid = class(TBase)
  private
    FWidth: Integer;
    FOwn: Integer;
    procedure SetOwn(pValue: Integer);
  public
    procedure Work(pCode: Integer);
    property Own: Integer read FOwn write SetOwn;
    property Width: Integer read FWidth write FWidth;
  end;

  TPoint2 = record
    X: Integer;
  end;

var
  Local: Integer;
  Own: Integer;

procedure TGrid.SetOwn(pValue: Integer);
begin
  Writeln('SetOwn ', pValue);
  FOwn:= pValue;
end;

procedure TGrid.Work(pCode: Integer);
var
  Kind: Integer;
  List: array[0..1] of Integer;
  P: TPoint2;
begin
  Kind:= 1;
  List[0]:= 1;
  P.X:= 1;
  RowCount:= RowCount;
  Own:= Own;
  Self.RowCount:= Self.RowCount;
  FWidth:= FWidth;
  FShared:= FShared;
  FRows:= FRows;
  Kind:= Kind;
  pCode:= pCode;
  List[0]:= List[0];
  List[NextId - NextId + 1]:= List[NextId - NextId + 1];
  Self[0]:= Self[0];
  Cells[1]:= Cells[1];
  Total:= Total;
  Local:= Local;
  Writeln(Kind, pCode, List[0], P.X);
end;

procedure Scoped(Grid: TGrid; RowCount: Integer);
begin
  with Grid do
  begin
    RowCount:= RowCount;
    Own:= Own;
  end;
  RowCount:= RowCount;
  Own:= Own;
  Local:= Local;
end;

procedure Run;
var
  G: TGrid;
begin
  G:= TGrid.Create;
  try
    G.Work(1);
    Scoped(G, 3);
  finally
    G.Free;
  end;
end;

end.
