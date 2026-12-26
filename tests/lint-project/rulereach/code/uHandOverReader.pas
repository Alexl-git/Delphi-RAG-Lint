unit uHandOverReader;

interface

procedure ReadShared;

implementation

uses
  System.SyncObjs,
  uHandOver;

procedure ReadShared;
begin
  Writeln(GSharedLate);
  GSharedEvent.WaitFor(INFINITE);
  Writeln(GShared);
end;

end.
