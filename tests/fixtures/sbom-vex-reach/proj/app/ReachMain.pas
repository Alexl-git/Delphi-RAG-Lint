unit ReachMain;

{ Fixture: first-party. Calls DeepLib.LiveEntry only; never names DeadHelper, Dead2 or CycA. }

interface

uses
  DeepLib;

procedure RunApp;

implementation

procedure RunApp;
begin
  LiveEntry;
end;

end.