unit uT2Use;

{ Fixture for 1.46 t2 (criticalsection-not-released on the F1 receiver type).  Both routines acquire
  without a finally release.  TRIGGER = fires WITH the type fact; CONTROL = silent WITH the fact
  (the receiver is a TSemaphore, not a lock), and since 2.1 without it too: the declared type name is no lock. }

interface

uses
  uLhBase;

procedure UseCs;
procedure UseSem;

implementation

procedure UseCs;
var
  CS: TCriticalSection;
begin
  CS.Enter; // TRIGGER-T2-LOCK
  CS.Leave;
end;

procedure UseSem;
var
  Sem: TSemaphore;
begin
  Sem.Acquire; // CONTROL-T2-LOCK
  Sem.Release;
end;

end.
