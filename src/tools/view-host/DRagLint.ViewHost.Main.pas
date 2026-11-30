unit DRagLint.ViewHost.Main;

{ drag-lint 1.60 -- the viewer host program body (PLAN-160 item 1). Owned by lane VIEWHOST; lane FRAME wrote this
  skeleton. Contract of the command line, the exit codes and the parent watch: C:\TEMP\claude\lanes\v160\CONTRACTS.md
  section 2. }

interface

/// <summary>Runs the viewer host from the process command line.</summary>
/// <returns>1 in this build: the skeleton parses nothing, creates no window and writes nothing (a GUI program has
/// no console).</returns>
/// <remarks>Lane VIEWHOST replaces the body and this comment with the CONTRACTS.md section 2 behaviour.</remarks>
function RunViewHost: Integer;

implementation

const
  EXIT_NOT_IMPLEMENTED = 1;

function RunViewHost: Integer;
begin
  Result := EXIT_NOT_IMPLEMENTED;
end;

end.
