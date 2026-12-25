unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(const S: string);
begin
  Writeln(Pos('ab', S) > 0, Pos('AB', S) = 0, Pos('b', Trim(S)) > 0);
end;

procedure Run;
begin
  One('');
  One('xab');
  One('AB ');
end;

end.
