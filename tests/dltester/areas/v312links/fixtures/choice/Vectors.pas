unit Vectors;

{ v312links choice: an array field of a generic record beside the two array overloads. }

interface

type
  Vector<T> = record
  private
    fData: TArray<T>;
  public
    class operator Equal(const left, right: Vector<T>): Boolean;
    function Equals(const items: array of T): Boolean; overload;
    function Equals(const items: TArray<T>): Boolean; overload; inline;
  end;

implementation

class operator Vector<T>.Equal(const left, right: Vector<T>): Boolean;
begin
  Result := left.Equals(right.fData);
end;

function Vector<T>.Equals(const items: array of T): Boolean;
begin
  Result := Length(fData) = Length(items);
end;

function Vector<T>.Equals(const items: TArray<T>): Boolean;
begin
  Result := Length(fData) = Length(items);
end;

end.
