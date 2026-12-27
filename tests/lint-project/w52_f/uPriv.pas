unit uPriv;

interface

uses
  System.Generics.Collections;

type
  TBox = class
  private
    FCount: Integer;
    function Make<T>(const A: T): T;
    function Take: Integer; // HIT unused-private-member
  public
    procedure Run;
  end;

  TCrate = class
  public
    function Take<T>(const A: T): T;
    procedure Go;
  end;

implementation

function TBox.Make<T>(const A: T): T; // OK unused-private-member
begin
  Result:= A;
end;

function TBox.Take: Integer;
begin
  Result:= FCount;
end;

procedure TBox.Run;
var
  C: TCrate;
begin
  Writeln(Make<Integer>(FCount));
  C:= TCrate.Create;
  try
    C.Go;
  finally
    C.Free;
  end;
end;

procedure TCrate.Go;
begin
  Writeln(Take<Integer>(1));
end;

function TCrate.Take<T>(const A: T): T;
begin
  Result:= A;
end;

end.
