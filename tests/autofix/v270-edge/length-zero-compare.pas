unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(const S: string; const A: AnsiString);
begin
  Writeln(Length(S) = 0, Length(S) > 0, Length(A) <> 0, 0 = Length(A));
end;

procedure Run;
begin
  One('', '');
  One(#0, #0);
  One(' ', ' ');
end;

end.
