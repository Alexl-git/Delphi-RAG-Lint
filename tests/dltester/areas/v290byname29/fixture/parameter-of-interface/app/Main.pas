// missing-const-param: 1
unit Main;

{ Greet is in no interface that TGreeter lists; an interface of the stranger has a Greet. }

interface

uses
  Types;

type
  TGreeter = class(TInterfacedObject, IGreeter)
  public
    procedure Greet(pName: string);
    procedure Leave;
  end;

implementation

procedure TGreeter.Greet(pName: string);
begin
  Writeln('Hello ', pName);
end;

procedure TGreeter.Leave;
begin
  Writeln('Bye');
end;

end.
