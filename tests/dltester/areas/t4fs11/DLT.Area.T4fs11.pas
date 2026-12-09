unit DLT.Area.T4fs11;

/// <summary>Area manifest "t4fs11": DLTester twins of runners of DTEST4F slice 11 (1.68/1.69, under the parity gate): the library-DB / cyclefix / convert / DOCAPPLY runners redesigned onto scratch copies. Twinned lists: TWINNED-h1.txt, TWINNED-h2.txt, TWINNED-h3.txt in this folder.</summary>
/// <remarks>The old runners stay until each twin has been GREEN in a full battery (PLAN-DTEST 4.2 rule 5). The platform library DBs are only ever copied (one scratch copy per platform per process); the engine never sees a real DB. Helper h3's units: the library-defaults / ctor-kind / cyclefix runners.</remarks>

interface

implementation

uses
  DLT.T4fs11.CqLibraryDefaults,
  DLT.T4fs11.CtorDtorKindGuard,
  DLT.T4fs11.CyclefixB1Memberwrite,
  DLT.T4fs11.CyclefixC1Guarded,
  DLT.T4fs11.CyclefixC7Typecast,
  DLT.T4fs11.CyclefixInstmethod,
  DLT.T4fs11.CyclefixMetaclassInitorder,
  DLT.T4fs11.CyclefixR2;

end.