unit uTwoMaps;

{ unrelated-class-cast: two nested classes share the name TMap (PREC28-B). }

interface

type
  TBaseMap = class
    Count: Integer;
  end;
  TOtherMap = class
    Width: Integer;
  end;
  TNames = class
  protected type
    TMap = class(TBaseMap)
      Owns: Boolean;
    end;
  public
    FMap: TBaseMap;
    function Owned: Boolean;
    function Wide(AMap: TBaseMap): Integer;
  end;
  TNumbers = class
  protected type
    TMap = class(TOtherMap)
      Low: Integer;
    end;
  end;

implementation

function TNames.Owned: Boolean;
var
  Map: TBaseMap;
begin
  Map:= FMap;
  Result:= TMap(Map).Owns;
end;

function TNames.Wide(AMap: TBaseMap): Integer;
begin
  Result:= TOtherMap(AMap).Width; // HIT
end;

end.
