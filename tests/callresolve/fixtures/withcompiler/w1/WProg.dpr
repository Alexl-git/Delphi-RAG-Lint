program WProg;
{$APPTYPE CONSOLE}
uses WLib in 'WLib.pas', WHid in 'WHid.pas', WMain in 'WMain.pas', System.Types;
var H: THost; E: TEmpty; R: TRec; K: TOldKid;
begin
  H := THost.Create;
  H.Run(R, E, TBare.Create, Rect(0, 0, 5, 5));
  H.RunMore(TFoo.Create, K, TOwned.Create, nil);
  H.RunInline;
end.