unit GMain;

{ COPYBIND-167 fixture (1.67): `List[i].Member` through a library generic container. The markers
  G1..G4 name the lines DLTester DLT.T4bs6.Copybind reads; R1 / R2 call routines both the project (GUtil)
  and the copied System.Classes declare; C1 calls a member only the project build of the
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
function Pick(const AArr: TArray<TTok>): Integer;

implementation

uses
  GUtil;

procedure Run(const AToks: TTokList; const ADirect: TList<TTok>; const AObjs: TObjectList<TItem>;
  const AMap: TDictionary<string, TTok>);
var
  K: Integer;
  S: string;
  Y: Word;
  B: TBuilder;
begin
  K:= 0;
  B:= nil;
  K:= K + AToks[0].Kind; // G1
  K:= K + ADirect[1].Kind; // G2
  K:= K + AObjs[2].Size; // G3
  K:= K + AMap['a'].Kind; // G4
  AToks.Add(ADirect[K]);
  ADirect.GOnly; // C1
  S:= GText(K > 0); // R1
  Y:= GYear; // R2
  K:= K + Length(S) + Y + AToks.Count; // A1
  B.Add(K).Add(K); // A2
end;

function Pick(const AArr: TArray<TTok>): Integer;
var
  L: TList<TTok>;
begin
  L:= TList<TTok>.Create; // T2
  Result:= AArr[0].Kind + L.Add(AArr[1]); // T1
end;

end.
