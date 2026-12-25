unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  Box = class
    N: Integer;
  end;

  Kind = (kdOne, kdTwo);

procedure Run;
var
  B: Box;
  K: Kind;
begin
  B:= Box.Create;
  try
    K:= kdTwo;
    Writeln(B.N, ' ', Ord(K));
  finally
    B.Free;
  end;
end;

end.
