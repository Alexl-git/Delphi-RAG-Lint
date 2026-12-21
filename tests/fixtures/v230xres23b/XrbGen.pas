unit XrbGen;

{ 2.3 XRES23B fixture: members of a generic instance whose argument is the site's own type parameter. }

interface

type
  IXrbCmp<T> = interface
    function Compare(const L, R: T): Integer;
  end;

  IXrbTwo<T> = interface
    function Pick(const L: T): Integer; overload;
    function Pick(const L: string): Integer; overload;
  end;

  TXrbBox<T> = class
  public
    class function Default: IXrbCmp<T>;
  end;

  TXrbUser<T> = class
  public
    function Run(const A, B: T; X: IInterface): Integer;
  end;

implementation

class function TXrbBox<T>.Default: IXrbCmp<T>;
begin
  Result:= nil;
end;

function TXrbUser<T>.Run(const A, B: T; X: IInterface): Integer;
begin
  Result:= IXrbCmp<T>(X).Compare(A, B);
  Result:= TXrbBox<T>.Default.Compare(A, B);
  Result:= IXrbTwo<T>(X).Pick(A);
  Result:= IXrbCmp<Integer>(X).Compare(1, 2);
  Result:= IXrbNone<T>(X).Compare(A, B);
end;

end.