unit XrbLibCases;

{ 2.3 XRES23B fixture: library generic instances whose argument is the site's own type parameter. }

interface

uses
  System.SysUtils, System.Generics.Defaults, System.Generics.Collections;

type
  TXrbSet<T: class> = class
  private
    FEq: IInterface;
  public
    function Same(const A, B: T): Boolean;
  end;

implementation

function TXrbSet<T>.Same(const A, B: T): Boolean;
var
  L: TList<T>;
begin
  Result:= TComparer<T>.Default.Compare(A, B) = 0;
  Result:= TEqualityComparer<T>.Default.GetHashCode(A) = 0;
  Result:= TComparer<Integer>.Default.Compare(1, 2) = 0;
  Result:= IEqualityComparer<T>(FEq).Equals(A, B);
  Result:= TComparer<T>.Default.NoSuchMember(A, B);
  L:= TList<T>.Create;
  Result:= L.First.ToString = '';
end;

end.