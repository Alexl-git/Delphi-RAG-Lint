program drag_lint_view;

{ drag-lint-view.exe -- the chart / site viewer host (PLAN-160 item 1): a Win64 VCL window with a TEdgeBrowser that
  the IDE plugin docks into its "drag-lint Chart" frame (lane CHARTFRAME). Owned by lane VIEWHOST; lane FRAME wrote
  this skeleton. Command line (frozen, C:\TEMP\claude\lanes\v160\CONTRACTS.md section 2):
    drag-lint-view.exe --parent-hwnd <HWND> --parent-pid <PID> --bundle <file.html | folder>
  The skeleton creates no window and exits 1. }

uses
  DRagLint.ViewHost.Main in 'DRagLint.ViewHost.Main.pas';

begin
  ExitCode := RunViewHost;
end.
