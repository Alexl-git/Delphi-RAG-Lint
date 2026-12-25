program Store;

{$APPTYPE CONSOLE}

uses
  Store.Orders in 'Store.Orders.pas';

begin
  TOrderList.Create.Free;
end.
