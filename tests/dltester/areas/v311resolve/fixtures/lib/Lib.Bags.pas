unit Lib.Bags;

interface

uses
  Lib.Base;

type
  TLibBag<T> = record
    Items: array of T;
  end;

  TLibStack<T> = class(TObject)
  public
    procedure Push(const AValue: T);
  end;

  TLibClass = class of TLibList;

implementation

procedure TLibStack<T>.Push(const AValue: T);
begin
end;

end.
