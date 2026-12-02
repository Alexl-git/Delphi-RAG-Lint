unit FsTypes;

interface

type
  TFoo = class
  public
    Tag: Integer;
  end;

  TBar = class(TFoo)
  end;

  TFooArr = array of TFoo;

  TFooBox = class
  private
    FItems: TFooArr;
    function GetItem(I: Integer): TFoo;
    function GetHead: TFoo;
  public
    property Items[I: Integer]: TFoo read GetItem; default;
    property List: TFooArr read FItems;
    property Head: TFoo read GetHead;
  end;

implementation

function TFooBox.GetItem(I: Integer): TFoo;
begin
  Result := FItems[I];
end;

function TFooBox.GetHead: TFoo;
begin
  Result := FItems[0];
end;

end.
