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

procedure One(X: TBox; var A: TArray<Integer>; N: Integer);
var
  I: Integer;
begin
  I:= N;
  I:= I;
  X.Item:= X.Item;
  A[N]:= A[N];
  Writeln('passed ', I);
end;

procedure Safe(X: TBox; N: Integer);
var
  A: TArray<Integer>;
begin
  A:= [1, 2];
  try
    One(X, A, N);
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
    Safe(X, 1);
    Safe(nil, 1);
  finally
    X.Free;
  end;
end;

end.
