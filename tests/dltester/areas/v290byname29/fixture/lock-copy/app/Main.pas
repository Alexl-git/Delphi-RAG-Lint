// lock-record-copied: 1
unit Main;

{ FLock is copied; the FLock of the stranger is a function of a class that nobody knows here. }

interface

uses
  System.SyncObjs;

type
  THits = class
  strict private
    FLock: TLightweightMREW;
  public
    procedure Work;
  end;

implementation

procedure THits.Work;
var
  Copied: TLightweightMREW;
begin
  Copied:= FLock;
  Copied.BeginWrite;
end;

end.
