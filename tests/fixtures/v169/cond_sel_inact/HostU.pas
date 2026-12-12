unit HostU;

{ EXT169 COND-SEL-INACT fixture (1.69 block): a host unit with one ACTIVE include (act.inc) and one include
  inside an INACTIVE branch (inact.inc, only under PROJ_W). The preprocessor scans the inactive include for
  its define names (file_conditionals), but file_includes records only the active one, so the COND-SEL
  library staleness check (LibraryUnitIsCurrent) and the incremental host re-parse never look at inact.inc.
  Read by tests\autotest\run_v169_EXT_COND_SEL_INACT.ps1. }

interface

{$I act.inc}

{$IFDEF PROJ_W}
{$I inact.inc}
{$ENDIF}

const
  CU = 1;

implementation

end.