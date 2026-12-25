unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TBox = class
    Item: Integer;
    function Half: Integer;
  end;

function TBox.Half: Integer;
begin
  Result:= Item div 2;
end;

function Share(A, B: Integer): Integer;
begin
  Result:= A div B;
end;

function Twice(A: Integer): Integer;
begin
  Result:= A * 2;
end;

procedure One(A, B: Integer; X: TBox);
begin
  Share(A, B);
  Twice(A);
  Twice(A div B);
  X.Half;
end;

procedure Safe(A, B: Integer; X: TBox);
begin
  try
    One(A, B, X);
    Writeln('passed');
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
