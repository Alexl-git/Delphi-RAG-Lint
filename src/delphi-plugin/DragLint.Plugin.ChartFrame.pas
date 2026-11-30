unit DragLint.Plugin.ChartFrame;

{ drag-lint 1.60 -- the dockable "drag-lint Chart" frame of the IDE plugin (PLAN-160 item 2): hosts
  drag-lint-view.exe (lane VIEWHOST) by window handle, opens `ask` results in it, open -> editor line, recentre,
  back / forward, tabs in one viewer process (Q-G77-5), never an orphan host. Owned by lane CHARTFRAME; lane FRAME
  wrote this empty scaffold so that the unit is already in dclDragLintWizard.dpk / .dproj. A frame class needs its
  .dfm even when built in code (C:\Projects\Delphi_IDE_OptionsPage_HOWTO.md, EResNotFound): lane CHARTFRAME adds
  DragLint.Plugin.ChartFrame.dfm together with the class. Contract of the host command line:
  C:\TEMP\claude\lanes\v160\CONTRACTS.md section 2. }

interface

implementation

end.
