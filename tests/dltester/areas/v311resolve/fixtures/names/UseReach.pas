unit UseReach;

interface

uses
  Base, Bags, Plain, App.Trees;

type
  TRows = TLibStack<Integer>;

procedure Go(ARows: TRows; ACls: TLibClass; var AValue: Integer);

implementation

procedure Go(ARows: TRows; ACls: TLibClass; var AValue: Integer);
begin
  LibApp.Paint;
  Quiet;
  App.Trees.TNode.Make;
  AValue:= maxint;
  ARows.Push(1);
  ARows.Free;
  ACls.Create;
end;

end.
