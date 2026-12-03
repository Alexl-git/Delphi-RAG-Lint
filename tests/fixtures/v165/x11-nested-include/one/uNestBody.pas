unit uNestBody;

interface

procedure P;
procedure AfterBody;

implementation

procedure P;
{$I Inner.inc}

procedure AfterBody;
begin
end;

end.
