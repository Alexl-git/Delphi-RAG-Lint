unit Fixture;

{ The ancestor is a class of the RTL: the rule is silent, and so is its fix. }

{ Procedures named Fix.. must be rewritten by a plain --fix, FixLib.. only with the platform library, Keep.. never. }

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Classes;

type
  TCalc = class;
  TIntFunc = function(A: Integer): Integer of object;

  TCalc = class(TComponent)
  private
    function KeepTwice(A: Integer): Integer;
    function KeepCalledThroughSelf(A: Integer): Integer;
    function KeepUsedAsAMethodPointer(A: Integer): Integer;
    function KeepCalledOnAnExpression(A: Integer): Integer;
    function KeepCalledFromOutside(A: Integer): Integer;
    procedure KeepUsesClassName;
    procedure KeepUsesAncestorMember;
  protected
    function KeepProtected(A: Integer): Integer;
  public
    function KeepPublic(A: Integer): Integer;
    procedure Work;
  end;

function TCalc.KeepTwice(A: Integer): Integer;
begin
  Result:= A * 2;
end;

function TCalc.KeepCalledThroughSelf(A: Integer): Integer;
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

procedure TCalc.KeepUsesAncestorMember;
begin
  Writeln(ComponentCount);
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
  Result:= TCalc.Create(nil);
end;

procedure TCalc.Work;
var
  F: TIntFunc;
  C: TCalc;
begin
  Writeln(KeepTwice(1));
  Writeln(Self.KeepCalledThroughSelf(1));
  F:= KeepUsedAsAMethodPointer;
  Writeln(F(1));
  KeepUsesClassName;
  KeepUsesAncestorMember;
  C:= Make;
  Writeln(C.KeepCalledOnAnExpression(1));
  C.Free;
  Writeln(KeepProtected(1));
end;

procedure Run;
var
  C: TCalc;
begin
  C:= TCalc.Create(nil);
  try
    C.Work;
    Writeln(C.KeepCalledFromOutside(1));
    Writeln(C.KeepPublic(1));
  finally
    C.Free;
  end;
end;

end.