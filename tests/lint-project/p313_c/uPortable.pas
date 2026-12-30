unit uPortable;

{ Declares what an old compiler lacks, as AbUtils of Abbrevia does with PtrInt. }

interface

{$IF NOT DECLARED(TWideOffset)}
type
  TWideOffset = Integer;
{$IFEND}

{$IFDEF NEVER_DEFINED_HERE}
type
  THolder = record
    TLooksAlike: Integer;
  end;
{$ENDIF}

{$IFDEF NEVER_DEFINED_HERE}
type { no build of this program has them: a unit that asks for one needs uElsewhere }
  TFirstOld  = Integer;
  TSecondOld = Integer;
{$ENDIF}

implementation

end.
