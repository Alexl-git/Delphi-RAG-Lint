unit DLT.Area.V230xres23a;  // dl:ok unit-used-by-no-unit -- REVIEWED 2026-12-21 XRES23A: area manifest by design: DLTester1.dpr links it so its uses' initialization sections register the DUnitX fixtures

/// <summary>Area manifest "v230xres23a": with targets that are subscripts (`with Ps[I] do`) and intrinsic call
/// heads as receivers (`SizeOf(X).Twice`, `Default(T).Val`).</summary>
/// <remarks>Slicing rule (tests\dltester\README.md): a lane that owns an area edits only
/// the files under its area folder, this manifest included.</remarks>

interface

implementation

uses
  DLT.V230xres23a.WithIntrinsic;  // dl:ok unused-unit-in-uses -- REVIEWED 2026-12-21 XRES23A: area manifest: linked for the unit's initialization (DUnitX fixture registration)

end.