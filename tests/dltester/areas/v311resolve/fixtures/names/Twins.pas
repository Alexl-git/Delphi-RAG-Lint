unit Twins;

interface

uses
  Bags;

type
  TPair = record
    A: Integer;
  end;

  TPair<T> = record
    A: T;
  end;

  TPair<K, V> = record
    A: K;
    B: V;
  end;

var
  One: TPair;
  Two: TPair<Integer>;
  Three: TPair<Integer, string>;

procedure Fill(const AItems: TLibBag<Integer>);

implementation

type
  TLibBag = record
    VTable: Pointer;
  end;

procedure Fill(const AItems: TLibBag<Integer>);
begin
end;

end.
