// param-name-prefix: 1
unit Main;

{ INote of Types has no method Print; INote of the stranger has, and would choose the name of the parameter }

interface

uses
  Types;

type
  TView = class(TInterfacedObject, INote)
  public
    procedure Show;
    procedure Print(Count: Integer);
  end;

implementation

procedure TView.Show;
begin
  Print(1);
end;

procedure TView.Print(Count: Integer);
begin
  Writeln(Count);
end;

end.
