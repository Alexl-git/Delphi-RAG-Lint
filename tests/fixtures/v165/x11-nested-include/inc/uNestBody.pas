unit uNestBody;

interface

procedure P;
procedure AfterBody;

implementation

procedure P;
{$I Outer.inc}

procedure AfterBody;
begin
end;

end.
