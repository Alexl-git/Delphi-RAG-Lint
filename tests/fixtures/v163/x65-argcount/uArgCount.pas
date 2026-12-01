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

end.
