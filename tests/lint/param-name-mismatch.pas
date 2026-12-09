unit ParamNameMismatch;

{ param-name-mismatch fixture (1.68 SCAGAPS, StaticCodeAnalyser SCA199). }

interface

type
  TChild = class
  public
    procedure Calc(pLeft, pRight: Integer);
    procedure Same(pValue: Integer);
    procedure CaseOnly(pValue: Integer);
    procedure Omitted(pValue: Integer);
    procedure Over(pText: string); overload;
    procedure Over(pNumber: Integer); overload;
    function Typed(const pName: string; var pCount: Integer): Boolean;
  end;

  TBox<T> = class
  public
    procedure Put(const pItem: T);
  end;

procedure Standalone(pFirst: Integer; pSecond: string);

implementation

procedure TChild.Calc(pA, pB: Integer);
begin
  Writeln(pA + pB);
end;

procedure TChild.Same(pValue: Integer);
begin
  Writeln(pValue);
end;

procedure TChild.CaseOnly(PVALUE: Integer);
begin
  Writeln(PVALUE);
end;

procedure TChild.Omitted;
begin
  Writeln(pValue);
end;

procedure TChild.Over(pText: string);
begin
  Writeln(pText);
end;

procedure TChild.Over(pNum: Integer);
begin
  Writeln(pNum);
end;

function TChild.Typed(const pName: string; var pTotal: Integer): Boolean;
begin
  Inc(pTotal);
  Result:= pName <> '';
end;

procedure TBox<T>.Put(const pValue: T);
begin
end;

procedure Standalone(pFirst: Integer; pOther: string);
begin
  Writeln(pFirst, pOther);
end;

procedure LocalOnly(pX: Integer);
begin
  Writeln(pX);
end;

end.
