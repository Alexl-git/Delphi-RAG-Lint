unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure One(B: Byte; I, J: Integer; const S: string);
begin
  Writeln(I >= B + 1, I >= J + 1, I < Length(S) + 1);
end;

procedure Run;
begin
  One(255, 256, 0, '');
  One(255, 255, MaxInt, 'a');
  One(0, 0, Low(Integer), '');
end;

end.
