unit LibStub;

{ DOC-REAP-FIX fixture: the private library root's only unit (no project uses it). Read by
  run_doc_reap_cross_project.ps1 only. }

interface

/// <summary>Library stub.</summary>
procedure LibNoop;

implementation

procedure LibNoop;
begin
end;

end.
