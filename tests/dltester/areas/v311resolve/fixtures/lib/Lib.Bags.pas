unit Lib.Bags;

interface

uses
  Lib.Base;

type
  TLibBag<T> = record
    Items: array of T;
  end;

  TLibClass = class of TLibList;

implementation

end.
