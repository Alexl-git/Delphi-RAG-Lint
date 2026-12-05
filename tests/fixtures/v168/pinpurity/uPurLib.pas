unit uPurLib;

{ 1.67 EXT168-PIN (READ168 REQ-1..3): GlobalBump and TBox.Bump write a global. The runner edits ONLY this
  unit (GlobalBump stops writing), so the scoped purity run reaches uPurAddr's routines through the
  caller closure (CallerRoutinesOf / DumpCallerTargets) alone. }

interface

type
  TProc0 = procedure;
  TNotify = procedure of object;
  TBox = class
  public
    procedure Bump;
  end;

var
  GCount: Integer;

procedure GlobalBump;

implementation

procedure TBox.Bump;
begin
  Inc(GCount);
end;

procedure GlobalBump;
begin
  Inc(GCount);
end;

end.