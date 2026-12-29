program Ad;
uses
  uBox,
  uCont;
begin
  Cont.Give;
  if Cont.Box.HasValue then Cont.Give;
end.
