unit Fixture;

{ Procedures named Fix.. must be rewritten by a plain --fix, FixLib.. only with the platform library, Keep.. never. }

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TCalc = class;
  TIntFunc = function(A: Integer): Integer of object;

  TCalc = class
  private
    function FixTwice(A: Integer): Integer;
    function FixCalledThroughSelf(A: Integer): Integer;
    function KeepUsedAsAMethodPointer(A: Integer): Integer;
    function KeepCalledOnAnExpression(A: Integer): Integer;
    function KeepCalledFromOutside(A: Integer): Integer;
    procedure KeepUsesClassName;
  protected
    function KeepProtected(A: Integer): Integer;
  public
    function KeepPublic(A: Integer): Integer;
    procedure Work;
  end;

function TCalc.FixTwice(A: Integer): Integer;
begin
  Result:= A * 2;
end;

function TCalc.FixCalledThroughSelf(A: Integer): Integer;
begin
  Result:= A * 3;
end;

function TCalc.KeepUsedAsAMethodPointer(A: Integer): Integer;
begin
  Result:= A * 4;
end;

function TCalc.KeepCalledOnAnExpression(A: Integer): Integer;
begin
  Result:= A * 5;
end;

function TCalc.KeepCalledFromOutside(A: Integer): Integer;
begin
  Result:= A * 6;
end;

procedure TCalc.KeepUsesClassName;
begin
  Writeln(ClassName);
end;

function TCalc.KeepProtected(A: Integer): Integer;
begin
  Result:= A * 7;
end;

function TCalc.KeepPublic(A: Integer): Integer;
begin
  Result:= A * 8;
end;

function Make: TCalc;
begin
  Writeln('make');
  Result:= TCalc.Create;
end;

procedure TCalc.Work;
var
  F: TIntFunc;
  C: TCalc;
begin
  Writeln(FixTwice(1));
  Writeln(Self.FixCalledThroughSelf(1));
  F:= KeepUsedAsAMethodPointer;
  Writeln(F(1));
  KeepUsesClassName;
  C:= Make;
  Writeln(C.KeepCalledOnAnExpression(1));
  C.Free;
  Writeln(KeepProtected(1));
end;

procedure Run;
var
  C: TCalc;
begin
  C:= TCalc.Create;
  try
    C.Work;
    Writeln(C.KeepCalledFromOutside(1));
    Writeln(C.KeepPublic(1));
  finally
    C.Free;
  end;
end;

end.