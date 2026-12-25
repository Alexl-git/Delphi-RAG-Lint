unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TBox = class
    Item: Integer;
  end;

procedure One(A, B: Integer; X: TBox);
begin
  if A div B > 1 then Writeln('same') else Writeln('same');
  if X.Item > 1 then Writeln('item') else Writeln('item');
  if A > B then Writeln('plain') else Writeln('plain');
end;

procedure Safe(A, B: Integer; X: TBox);
begin
  try
    One(A, B, X);
  except
    on E: Exception do Writeln(E.ClassName);
  end;
end;

procedure Run;
var
  X: TBox;
begin
  X:= TBox.Create;
  try
    Safe(4, 2, X);
    Safe(4, 0, X);
    Safe(4, 2, nil);
  finally
    X.Free;
  end;
end;

end.
