unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Variants;

procedure Kind(B: Byte); overload;
begin
  Writeln('byte');
end;

procedure Kind(I: Integer); overload;
begin
  Writeln('integer');
end;

procedure One(B: Byte; I: Integer; V: Variant; C: Cardinal);
begin
  Kind(B + 0);
  Writeln(TVarData(Variant(V + 0)).VType);
  I:= I * 1;
  Writeln(I + 0);
  Writeln(I shl 0);
  Writeln(C * 1);
end;

procedure Run;
begin
  One(255, MaxInt, '7', 4294967295);
  One(0, Low(Integer), 7, 0);
end;

end.
