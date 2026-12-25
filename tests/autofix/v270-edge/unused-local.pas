unit Fixture;

interface

procedure Run;

implementation

uses
  System.SysUtils;

type
  TGuard = record
    N: Integer;
    class operator Initialize(out D: TGuard);
    class operator Finalize(var D: TGuard);
  end;

class operator TGuard.Initialize(out D: TGuard);
begin
  D.N:= 1;
  Writeln('enter');
end;

class operator TGuard.Finalize(var D: TGuard);
begin
  Writeln('leave');
end;

procedure One;
var
  Guard: TGuard;
  Spare: Integer;
begin
  Writeln('body');
end;

procedure Run;
begin
  One;
end;

end.
