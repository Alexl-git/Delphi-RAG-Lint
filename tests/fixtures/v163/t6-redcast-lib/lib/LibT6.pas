unit LibT6;

interface

type
  TLibStrings = class(TObject)
  public
    procedure Clear;
  end;

  TLibStringList = class(TLibStrings)
  end;

  TLibComp = class(TObject)
  private
    FOwner: TLibComp;
    FTag: Integer;
  public
    property Owner: TLibComp read FOwner;
    property Tag: Integer read FTag write FTag;
  end;

  TLibMemo = class(TLibComp)
  private
    FLines: TLibStrings;
  public
    property Lines: TLibStrings read FLines;
  end;

implementation

procedure TLibStrings.Clear;
begin
end;

end.