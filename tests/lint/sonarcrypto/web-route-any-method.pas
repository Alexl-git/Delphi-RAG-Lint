unit webrouteanymethod;

// Fixture of rule web-route-any-method: a line ending in the FIRE marker comment must report, every other line must stay silent.

interface

implementation

procedure Routes(lAction: TWebActionItem; lApp: THorseCore; lList: TStringList);
begin
  lAction.MethodType := mtAny;  {FIRE}
  THorse.All('/orders', OrdersHandler);  {FIRE}
  lApp.All('/ping', PingHandler);  {FIRE}
  lAction.MethodType := mtGet;
  THorse.Get('/orders', OrdersHandler);
  THorse.Post('/orders', OrdersPost);
  lList.All(lAction);
end;

end.
