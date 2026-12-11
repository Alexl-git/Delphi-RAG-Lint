unit uInc;

interface

procedure Outer;
{$I incDecl.inc}

implementation

{$I incImpl.inc}

procedure Outer;
begin
  IncProc;
  Writeln(IncConst);
end;

end.