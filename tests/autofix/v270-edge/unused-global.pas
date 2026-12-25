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

var
  Guard: TGuard;
  Spare: Integer;

class operator TGuard.Initialize(out D: TGuard);
begin
  D.N:= 1;
  Writeln('enter');
end;

class operator TGuard.Finalize(var D: TGuard);
begin
  Writeln('leave');
end;

procedure Run;
begin
  Writeln('body');
end;

end.
