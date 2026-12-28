program Prog;
{$APPTYPE CONSOLE}
uses
  Kit in 'Kit.pas';
type
  TBox = class
  public
    procedure Go;
  end;
  TWork = reference to procedure(pBox: TBox);
var
  L: TBox;
procedure TBox.Go;
begin
end;
procedure Run(const pWork: TWork);
begin
  B.Go;
end;
begin
  L.Go;
  var B: TBox:= TBox.Create;
  B.Go;
  for var D in [B] do D.Go;
  Run(procedure(pBox: TBox)
    var T: TBox;
    begin
      T:= pBox;
      T.Go;
      pBox.Go;
    end);
  try
    L:= B;
  except
    on E: TKit do E.Go;
  end;
end.
