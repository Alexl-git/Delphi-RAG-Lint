unit RrTypes;

interface

uses System.Generics.Collections, LibGen;

type
  TItem = class
  public
    X: Integer;
  end;

  TColl = class
  private
    function GetItem(Index: Integer): TItem;
  public
    property Items[Index: Integer]: TItem read GetItem; default;
  end;

  TMyList<T> = class
  private
    function GetItem(Index: Integer): T;
  public
    property Items[Index: Integer]: T read GetItem; default;
  end;

  TMyItemList = class(TMyList<TItem>)
  end;

  TItemList = class(TLibList<TItem>)
  end;

  TItemObjList = class(TObjectList<TItem>)
  end;

implementation

function TColl.GetItem(Index: Integer): TItem;
begin
  Result := nil;
end;

function TMyList<T>.GetItem(Index: Integer): T;
begin
  Result := Default(T);
end;

end.
