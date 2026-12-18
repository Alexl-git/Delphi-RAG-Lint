unit NoCls;

interface

procedure HiNoUse(P: Pointer);

implementation

procedure HiNoUse(P: Pointer);
begin
  TComp(P).Hello;
end;

end.
