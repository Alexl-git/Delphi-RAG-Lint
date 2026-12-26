program CProg;
{$APPTYPE CONSOLE}
uses CMain in 'CMain.pas';
var
  R: TR;
begin
  var K: TKid:= TKid.Create;
  K.Run;
  K.RunLate;
  K.RunHelper;
  K.RunKid;
  R.Run;
  K.Free;
end.