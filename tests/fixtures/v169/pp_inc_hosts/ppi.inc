{ 1.69 PP-INC fixture: one IF with an ELSE; HostA / HostC define PPI_ON, HostB does not. }
{$IFDEF PPI_ON}
const PpiOn = 1;
{$ELSE}
const PpiOff = 1;
{$ENDIF}
