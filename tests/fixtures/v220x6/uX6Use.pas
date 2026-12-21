unit uX6Use;

interface

uses
  X6Leaks, X6Rtl;

procedure X6Run1(O: TObject);

implementation

uses
  X6Low;

type
  TX6Box = class
    procedure Insert(I: Integer);
    procedure Go;
  end;

  TX6Kid = class(TX6NotIndexedBase)
    procedure Go2;
  end;

function Sqr(X: Integer): Integer;
begin
  Result:= X * X;
end;

procedure TX6Box.Insert(I: Integer);
begin
end;

procedure TX6Box.Go;
begin
  Insert(1);
end;

procedure TX6Kid.Go2;
begin
  Insert(2);
end;

procedure X6Run1(O: TObject);
var
  S: string;
  N: Integer;
begin
  X6Free(O);
  N:= Length(S);
  SetLength(S, N);
  N:= Sqr(N);
  if Odd(N) then Exit;
end;

end.
