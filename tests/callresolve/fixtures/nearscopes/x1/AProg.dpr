program AProg;
{$APPTYPE CONSOLE}
uses AMain in 'AMain.pas';
begin
  RunPlain;
  var Box: TBox:= TBox.Create;
  Box.Run;
  Box.Free;
end.