program BProg;
{$APPTYPE CONSOLE}
uses BLib in 'BLib.pas', BMain in 'BMain.pas';
begin
  TKid.Create.Run;
  TGrandKid.Create.Run;
  TNear.Create.Run;
  TKid.Create.RunHelper;
  TNear.Create.RunHelper;
end.