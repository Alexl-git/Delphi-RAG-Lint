unit HelpBase;

interface

type
  IGate = interface
    ['{6E0F6E3B-0A4D-4D0E-9C41-6B7B1D6F2A51}']
  end;

  TGate = class(TInterfacedObject, IGate)
    destructor Destroy; override;
  end;

  TMoney = record
    Value: Integer;
    class operator Implicit(pValue: Integer): TMoney;
  end;

  TBase = class
  private
    FRowCount: Integer;
    FCells: array[0..1] of Integer;
    function GetCell(pIndex: Integer): Integer;
    procedure SetCell(pIndex, pValue: Integer);
    procedure SetRowCount(pValue: Integer);
  protected
    FShared: Integer;
  public
    property RowCount: Integer read FRowCount write SetRowCount;
    property FRows: Integer read FRowCount write SetRowCount;
    property Cells[pIndex: Integer]: Integer read GetCell write SetCell;
    property Items[pIndex: Integer]: Integer read GetCell write SetCell; default;
  end;

var
  Total: Integer;

function NextId: Integer;

implementation

var
  LastId: Integer;

function NextId: Integer;
begin
  Inc(LastId);
  Writeln('NextId ', LastId);
  Result:= LastId;
end;

destructor TGate.Destroy;
begin
  Writeln('gate closed');
  inherited;
end;

class operator TMoney.Implicit(pValue: Integer): TMoney;
begin
  Writeln('Implicit ', pValue);
  Result.Value:= pValue;
end;

function TBase.GetCell(pIndex: Integer): Integer;
begin
  Writeln('GetCell ', pIndex);
  Result:= FCells[pIndex];
end;

procedure TBase.SetCell(pIndex, pValue: Integer);
begin
  Writeln('SetCell ', pIndex);
  FCells[pIndex]:= pValue;
end;

procedure TBase.SetRowCount(pValue: Integer);
begin
  Writeln('SetRowCount ', pValue);
  FRowCount:= pValue;
end;

end.
