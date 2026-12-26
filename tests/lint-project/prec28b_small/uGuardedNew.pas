unit uGuardedNew;

{ object-leak: the try right behind the constructor frees the object when something goes wrong (PREC28-B). }

interface

uses
  System.Classes, System.SysUtils;

type
  TMarks = class
  private
    FItems: TList;
  public
    procedure CopyFrom(ASource: TMarks);
    procedure Forget(ASource: TMarks);
  end;

implementation

procedure TMarks.CopyFrom(ASource: TMarks);
var
  Item: TStringList;
  Index: Integer;
begin
  try
    for Index := 0 to ASource.FItems.Count - 1 do
    begin
      Item := TStringList.Create;
      try
        Item.Assign(TStringList(ASource.FItems[Index]));
        FItems.Add(Item);
      except
        Item.Free;
        raise;
      end;
    end;
  except
    FItems.Clear;
    raise;
  end;
end;

procedure TMarks.Forget(ASource: TMarks);
var
  Item: TStringList;
begin
  Item := TStringList.Create; // HIT
  try
    Item.Assign(TStringList(ASource.FItems[0]));
  except
    Item.Free;
    raise;
  end;
end;

end.