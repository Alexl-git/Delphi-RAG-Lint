unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

procedure Kind(I: Integer); overload;
begin
  Writeln('integer ', I);
end;

procedure Kind(I: Int64); overload;
begin
  Writeln('int64 ', I);
end;

procedure Kind(D: Double); overload;
begin
  Writeln('double ', D:0:9);
end;

procedure One(I: Integer; S: Single);
begin
  Kind(12345);
  Kind(12345678901);
  Kind(0.123456789);
  Writeln(I * 98765, ' ', S * 0.123456789:0:12, ' ', I div 3600);
  if I > 86400 then Writeln('more') else Writeln('less');
  case I of
    4711: Writeln('4711');
    4712..4799: Writeln('range');
  end;
end;

procedure Run;
begin
  One(4711, 0.1);
  One(4750, -3);
  One(86401, 1);
end;

end.
