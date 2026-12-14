unit RrTypes2;

interface

uses System.Generics.Collections, LibBox;

type
  TItem = class
  public
    X: Integer;
  end;

  TFooList = class(TList<TItem>)
  end;

  TBoxItem = class(TLibBox<TItem>)
  end;

  TMyBox<T> = class
  public
    function Cast<X>: X;
    function Make<X>(A: X): X;
  end;

implementation

function TMyBox<T>.Cast<X>: X;
begin
  Result := Default(X);
end;

function TMyBox<T>.Make<X>(A: X): X;
begin
  Result := A;
end;

end.
