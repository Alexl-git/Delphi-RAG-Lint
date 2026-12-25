unit uLocks;

interface

uses
  Windows, SyncObjs;

var
  GPlain: TCriticalSection;
  GGuarded: TCriticalSection;
  GApi: TRTLCriticalSection;
  GDeep: TCriticalSection;
  GMonitor: TObject;
  GStatic: TCriticalSection;
  GQueued: TCriticalSection;
  GPosted: TCriticalSection;
  GReleased: TCriticalSection;
  GOther: TCriticalSection;
  GTried: TCriticalSection;
  GMonitorTimed: TObject;
  GNeverMade: TCriticalSection;
  GAware: TCriticalSection;
  GIdle: TCriticalSection;
  GOther2: TCriticalSection;
  GSame: TCriticalSection;

implementation

end.
