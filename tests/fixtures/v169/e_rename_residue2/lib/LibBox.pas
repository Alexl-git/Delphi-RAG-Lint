unit LibBox;

interface

type
  TLibBox<T> = class
  public
    function Get: T; overload;
    function Get(I: Integer): T; overload;
    function Pick: T; overload;
    function Pick(const S: string): string; overload;
    function Peek(I: Integer): T; overload;
    function Peek(const S: string): string; overload;
    function Find<X>: X;
    function Echo<X>(A: X): X;
  end;

implementation

function TLibBox<T>.Get: T;
begin
  Result := Default(T);
end;

function TLibBox<T>.Get(I: Integer): T;
begin
  Result := Default(T);
end;

function TLibBox<T>.Pick: T;
begin
  Result := Default(T);
end;

function TLibBox<T>.Pick(const S: string): string;
begin
  Result := S;
end;

function TLibBox<T>.Peek(I: Integer): T;
begin
  Result := Default(T);
end;

function TLibBox<T>.Peek(const S: string): string;
begin
  Result := S;
end;

function TLibBox<T>.Find<X>: X;
begin
  Result := Default(X);
end;

function TLibBox<T>.Echo<X>(A: X): X;
begin
  Result := A;
end;

end.
