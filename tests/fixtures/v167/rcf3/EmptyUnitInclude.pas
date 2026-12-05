unit EmptyUnitInclude;

{ empty-declaration-section NEAR-MISS (b): the declarations sit in a conditional branch that is dead in this
  configuration; the unit is not empty in every build -> silent }

interface

{$IFDEF NEVER_DEFINED_RCF3}
procedure Hidden;
{$ENDIF}

implementation

{$IFDEF NEVER_DEFINED_RCF3}
procedure Hidden;
begin
end;
{$ENDIF}

end.
