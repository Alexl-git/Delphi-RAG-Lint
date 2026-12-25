unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(const S: string);
begin
  Writeln(UpperCase(S) = 'CAFE', LowerCase(S) <> 'cafe', AnsiUpperCase(S) = 'CAF'#$C9);
end;

procedure Run;
begin
  One('cafe');
  One('caf'#$E9);
  One('CAF'#$C9);
  One('');
end;

end.
