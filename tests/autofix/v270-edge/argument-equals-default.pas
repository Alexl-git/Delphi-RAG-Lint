unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure Say(I: Integer; const S: string = 'x'); overload;
begin
  Writeln('integer ', I, S);
end;

procedure Say(D: Double); overload;
begin
  Writeln('double');
end;

procedure Say(I: Int64; K: Integer = 0); overload;
begin
  Writeln('int64 ', I, K);
end;

procedure Plain(I: Integer; K: Integer = 7);
begin
  Writeln(I, K);
end;

procedure Run;
var
  C: Cardinal;
begin
  C:= 1;
  Say(C, 'x');
  Say(C, 0);
  Plain(1, 7);
end;

end.
