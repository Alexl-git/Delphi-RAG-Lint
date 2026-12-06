unit PMain;

{ 1.67 PTR167 fixture: subscripts of a NON-generic TList (Items: Pointer), and P / Result declared with the BUILT-IN
  type Pointer beside the project's generic Pointer<T> (Spring.pas). Markers P1..P8 (statements) and D1..D6 (type
  uses) name the lines tests\autotest\run_v167_PTR167.ps1 reads. }

interface

uses
  System.Classes, Spring, Twins;

function Run(const L: TList): Pointer; // D1 a bare Pointer result type

implementation

function Run(const L: TList): Pointer;
var
  P: Pointer; // D2 a bare Pointer variable type
  N: Integer;
  G: Pointer<Integer>; // D3 the generic Pointer<T> WITH its argument (control)
  C: Cardinal; // D4 another built-in a project generic (Cardinal<T>) is named like
  B: TBox; // D5 the project's own NON-generic TBox beside the generic TBox<T> (control)
  GB: TBox<Integer>; // D6 the generic TBox<T> WITH its argument (control)
begin
  N:= 0; // P4 a built-in type name with no project twin (control)
  G.Value:= N; // P5 the generic Pointer<T> named WITH its type argument (control)
  P:= L[0]; // P1 subscript of the non-generic TList: element type is the built-in Pointer
  Result:= L.Items[1]; // P2 the named default property
  L.POnly; // P3 a member only the project build declares (the copy is live)
  C:= 0; // P6 C is the built-in Cardinal, not Cardinal<T>
  B:= nil; // P7 B is the own non-generic Twins.TBox (control)
  GB.Value:= N; // P8 GB is the generic Spring.TBox<T> (control)
end;

end.
