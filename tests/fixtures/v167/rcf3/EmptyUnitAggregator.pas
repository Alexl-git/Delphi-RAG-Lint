unit EmptyUnitAggregator;

{ empty-declaration-section NEAR-MISS (b), found by the K4 measurement (DRagLint.LSP.Features): a unit that declares
  nothing but USES units in its implementation exists to link them (their initialization registers something) -> silent }

interface

implementation

uses
  System.SysUtils
  , System.Classes
  ;

end.