{ COND-EXT fixture: included only under PROJ_W (inactive for every fixture project), so its
  symbols reach the conditional set only through the scan of an INACTIVE include. }
{$IFDEF EXTRA_SYM}
  {$DEFINE LIB_EXTRA}
{$ENDIF}
