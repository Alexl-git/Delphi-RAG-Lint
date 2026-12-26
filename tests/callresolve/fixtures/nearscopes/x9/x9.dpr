program x9;
{$APPTYPE CONSOLE}
uses
  ISet in 'ISet.pas';
begin
  THost.Create.Go([flOne]);
  WriteLn(Ord(ISet.flThree));
end.
