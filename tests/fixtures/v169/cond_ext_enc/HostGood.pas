unit HostGood;

{ EXT169 COND-EXT-ENC fixture (1.69 block, PARSE): a host unit whose feature switch comes from an include.
  HostGood includes goodopts.inc (7-bit ASCII). HostBad (same text) includes badopts.inc, which the runner
  writes from goodopts.inc with two bytes undefined in code page 1252 and invalid as UTF-8 (0x81, 0x8D) --
  the shape of FastMM4\Translations\Chinese (Simplified)\FastMM4Options.inc that every
  Translations\*\FastMM4Messages.pas resolves its FastMM4Options.inc include to in a folder index.
  Read by tests\autotest\run_v169_EXT_COND_EXT_ENC.ps1. }

interface

{$I goodopts.inc}

{ the raw-text fallback parses the FIRST branch (CB); the preprocessed host parses the active one (CA) }
{$IFNDEF OPT_A}
const
  CB = 2;
{$ELSE}
const
  CA = 1;
{$ENDIF}

implementation

end.