unit HostP;

{ EXT169 PP-INC fixture (1.69 block): a host unit whose switches come from popts.inc. ProjP defines PROJ_Y, so
  inside popts.inc the PROJ_Y branch is ACTIVE and its ELSE branch inactive -- but pp_regions record the
  conditional branches of the top-level file only (Preprocess TrackRegions: ADepth = 0), so the include's own
  branches are written nowhere in a project index. Read by tests\autotest\run_v169_EXT_PP_INC.ps1. }

interface

{$I popts.inc}

{$IFDEF HAS_Y}
const
  CY = 1;
{$ENDIF}

implementation

end.