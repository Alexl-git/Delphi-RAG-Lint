unit EmptyUnitInit;

{ empty-declaration-section NEAR-MISS (b): nothing declared, but an initialization section runs -> silent }

interface

implementation

initialization
  Writeln('loaded');
end.
