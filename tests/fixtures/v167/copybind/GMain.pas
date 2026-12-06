unit GMain;

{ COPYBIND-167 fixture (1.67): `List[i].Member` through a library generic container. The markers
  G1..G4 name the lines run_v167_COPYBIND.ps1 reads; C1 calls a member only the project build of the
  container unit declares (PROJ_G), so it binds only through the copy. }

interface

uses
  System.Classes, System.Generics.Collections;

type
  TTok = record
    Kind: Integer;
    Text: string;
  end;

  { the YADF shape: an alias of a library generic list }
  TTokList = TList<TTok>;

  TItem = class
  public
    Size: Integer;
  end;

procedure Run(const AToks: TTokList; const ADirect: TList<TTok>; const AObjs: TObjectList<TItem>;
  const AMap: TDictionary<string, TTok>);

implementation

procedure Run(const AToks: TTokList; const ADirect: TList<TTok>; const AObjs: TObjectList<TItem>;
  const AMap: TDictionary<string, TTok>);
var
  K: Integer;
begin
  K:= 0;
  K:= K + AToks[0].Kind; // G1
  K:= K + ADirect[1].Kind; // G2
  K:= K + AObjs[2].Size; // G3
  K:= K + AMap['a'].Kind; // G4
  AToks.Add(ADirect[K]);
  ADirect.GOnly; // C1
end;

end.
