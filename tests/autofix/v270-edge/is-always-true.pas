unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TBase = class
  end;

  TBox = class(TBase)
  end;

procedure One(X: TBox);
begin
  Writeln(X is TBase, not (X is TBox));
end;

procedure Run;
var
  X: TBox;
begin
  One(nil);
  X:= TBox.Create;
  try
    One(X);
  finally
    X.Free;
  end;
end;

end.
