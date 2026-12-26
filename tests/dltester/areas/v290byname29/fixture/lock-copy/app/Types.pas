unit Types;

interface

uses
  System.SyncObjs;

type
  TGuard = record
    Lock: TLightweightMREW;
  end;

implementation

end.
