unit LibStub;

{ DOC-REAP-FIX fixture: the private library root's only unit (no project uses it). Read by
  DLTester DLT.Doc2.ReapCrossProject only. }

interface

/// <summary>Library stub.</summary>
procedure LibNoop;

implementation

procedure LibNoop;
begin
end;

end.
