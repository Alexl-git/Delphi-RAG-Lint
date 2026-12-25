program UProg;
{$APPTYPE CONSOLE}
uses ULib in 'ULib.pas', UOne in 'UOne.pas', UTwo in 'UTwo.pas', UMain in 'UMain.pas', UPlain in 'UPlain.pas';
var B: TBig; K: TYKid;
begin
  if ParamCount = 1 then
  begin
    THostP.Create.Run;
    Halt(0);
  end;
  THost.Create.Run;
  THost.Create.RunX;
  B := TBig.Create;
  B.Other(B);
  TBig.TIn.Create.Go(B);
  K := TYKid.Create;
  TYKid.TYIn.Create.GoY(K);
  K.GoH(K);
end.