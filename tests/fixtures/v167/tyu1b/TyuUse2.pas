unit TyuUse2;

{ TYU1B fixture: a unit that uses LibCore and LibHidden only -- neither the project's TShadowed nor
  the copy's TCopyThing is visible here, nor LibHidden's implementation-section TStore.
  Markers // V1..V3. }

interface

uses
  LibCore, LibHidden;

type
  THolder2 = class
    G: TShadowed;   // V1
    H: TCopyThing;  // V2
    S: TStore;      // V3
  end;

implementation

end.
