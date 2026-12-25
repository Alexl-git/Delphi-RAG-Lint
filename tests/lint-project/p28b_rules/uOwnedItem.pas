unit uOwnedItem;

interface

uses
  System.Classes, System.Contnrs;

procedure AddSafe(pOn: Boolean);
procedure AddTwice;

implementation

procedure AddSafe(pOn: Boolean);
var
  Items: TObjectList;
  Item: TObject;
begin
  Items := TObjectList.Create(True);
  try
    Item := TObject.Create;
    try
      Items.Add(Item);
    except
      Item.Free;
      raise;
    end;
    Item := TObject.Create;
    if pOn then
      Items.Add(Item)
    else
      Item.Free;
  finally
    Items.Free;
  end;
end;

procedure AddTwice;
var
  Items: TObjectList;
  Item: TObject;
begin
  Items := TObjectList.Create(True);
  try
    Item := TObject.Create;
    Items.Add(Item);
    Item.Free; // HIT
  finally
    Items.Free;
  end;
end;

end.
