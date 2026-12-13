unit PMain;

{ EXT169 COPY-PTR fixture: subscripts of a NON-generic TList (Items: Pointer), and P / Result declared with the BUILT-IN
  type Pointer beside the project's generic Pointer<T> (Spring.pas). Markers P1..P5 name the lines the runner reads. }

interface

uses
  System.Classes, Spring;

function Run(const L: TList): Pointer;

implementation

function Run(const L: TList): Pointer;
var
  P: Pointer;
  N: Integer;
  G: Pointer<Integer>;
begin
  N:= 0; // P4 a built-in type name with no project twin (control)
  G.Value:= N; // P5 the generic Pointer<T> named WITH its type argument (control)
  P:= L[0]; // P1 subscript of the non-generic TList: element type is the built-in Pointer
  Result:= L.Items[1]; // P2 the named default property
  L.POnly; // P3 a member only the project build declares (the copy is live)
end;

end.