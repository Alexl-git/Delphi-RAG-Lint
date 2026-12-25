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
var
  Q: Integer;
  R: Integer;
  T: Integer;
begin
  Q:= A div B;
  Q:= 1;
  R:= A;
  R:= 2;
  T:= X.Item;
  T:= 3;
  Writeln(Q, R, T);
end;

procedure Try3(A, B: Integer; X: TBox);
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
    Try3(4, 2, X);
    Try3(4, 0, X);
    Try3(4, 2, nil);
  finally
    X.Free;
  end;
end;

end.
