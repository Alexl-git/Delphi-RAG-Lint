unit uArgCount;

interface

type
  TQ65 = class(TObject)
  public
    procedure Open(const ASql: string = '');
    function Pick(const A: string): string;
  end;

procedure UseOpen(Q: TQ65; const AParam: string);

implementation

procedure TQ65.Open(const ASql: string);
begin
end;

function TQ65.Pick(const A: string): string;
begin
  Result := A;
end;

procedure UseOpen(Q: TQ65; const AParam: string);
var
  sql: string;
begin
  sql := 'SELECT 1 FROM RDB$DATABASE';
  Q.Open(sql);
  Q.Open(Q.Pick(sql));
  Q.Open;
  Q.Open(AParam);
  Q.Open('x');
  Q.Open();
end;

type
  TQ65b = class(TQ65)
  public
    procedure Open2;
  end;

{ REVFIX: every call shape keeps its call_arg_counts row (the call ref is the last ref when AddArgCount runs) }
procedure TQ65b.Open2;
begin
  inherited Open;
  inherited Open('y');
  Open(Pick(Format('%d', [1])));
  Self.Open2;
end;

end.
