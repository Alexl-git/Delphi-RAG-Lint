unit HLib;

{ Fields and properties of an ancestor in another unit: private is passed over. }

interface

type
  TBase = class
  private
    FCount: string;
    FBoth: string;
    property Prop: string read FCount;
    const CName = 'HLib.TBase.CName';
  protected
    FOpen: string;
  public
    constructor Create;
    function Use: string;
  end;

implementation

constructor TBase.Create;
begin
  FCount:= 'HLib.TBase.FCount';
  FBoth := 'HLib.TBase.FBoth';
  FOpen := 'HLib.TBase.FOpen';
end;

function TBase.Use: string;
begin
  Result:= FCount + FBoth + Prop + CName;
end;

end.