program VProg;
{$APPTYPE CONSOLE}
uses VLib in 'VLib.pas', VMain in 'VMain.pas';
var H: THost; K: TFarKid;
begin
  H := THost.Create;
  H.RunA;
  H.RunB;
  K := TFarKid.Create;
  K.RunKid(TFar.Create, K);
end.