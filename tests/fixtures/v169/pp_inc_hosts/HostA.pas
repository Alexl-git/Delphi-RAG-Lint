unit HostA;

{ 1.69 PP-INC fixture host: defines PPI_ON before ppi.inc; its own NEVER_DEF branch is the unit-path control. }

{$DEFINE PPI_ON}

interface

{$I ppi.inc}
{$I plain.inc}

{$IFDEF NEVER_DEF}
const HostADead = 1;
{$ENDIF}

implementation

end.
