unit BrUse;

interface

uses
  System.Generics.Collections, FxLib;

type
  TBox = class
  private
    FVals: TDictionary<Integer, Integer>;
    FThings: TDictionary<Integer, TThing>;
    FReader: TReader;
    FThing: TThing;
    FPlace: Integer;
    function Thing: TThing;
    function PlaceBare: Integer;
    function PlaceBrackets: Integer;
    function GetBare: Integer;
    function GetBrackets: Integer;
    function GetThing: TThing;
  public
    function FillBare(AKey: Integer): Integer;
    function FillBrackets(AKey: Integer): Integer;
    function FillPlain(AKey: Integer): Integer;
    function FillObject(AKey: Integer): TThing;
    function HasThing: Boolean;
    function HasPlaceBare: Boolean;
    function HasPlaceBrackets: Boolean;
    procedure Run(Ok: Boolean; K: Integer; R: TReader);
    property Bare: Integer read GetBare;
    property Brackets: Integer read GetBrackets;
    property Lazy: TThing read GetThing;
  end;

function FetchBare(R: TReader; out V: Integer): Boolean;
function FetchBrackets(R: TReader; out V: Integer): Boolean;
function SkipBare(R: TReader; out V: Integer): Boolean;
function SkipBrackets(R: TReader; out V: Integer): Boolean;
function GapBare(R: TReader; out V: Integer): Boolean;
function GapBrackets(R: TReader; out V: Integer): Boolean;
function HelperBare(K: Integer; out V: Integer): Boolean;
function HelperBrackets(K: Integer; out V: Integer): Boolean;
function FetchPlain(R: TReader; out V: Integer): Boolean;
function GlobalBare(AKey: Integer): Boolean;
function GlobalBrackets(AKey: Integer): Boolean;
function PureBare(AKey: Integer): Boolean;
function PureBrackets(AKey: Integer): Boolean;
function GlobalObject(AKey: Integer): Boolean;

var
  GThing: TThing;
  GPlace: Integer;

implementation

function FetchBare(R: TReader; out V: Integer): Boolean;
begin
  V := 1;
  Result := R.Step;
end;

function FetchBrackets(R: TReader; out V: Integer): Boolean;
begin
  V := 1;
  Result := R.Step();
end;

function SkipBare(R: TReader; out V: Integer): Boolean;
begin
  V := 1;
  Result := R.Skip;
end;

function SkipBrackets(R: TReader; out V: Integer): Boolean;
begin
  V := 1;
  Result := R.Skip();
end;

function GapBare(R: TReader; out V: Integer): Boolean;
begin
  V := Blank;
  Result := V <> 3;
end;

function GapBrackets(R: TReader; out V: Integer): Boolean;
begin
  V := Blank();
  Result := V <> 3;
end;

function HelperBare(K: Integer; out V: Integer): Boolean;
begin
  V := K.Shown;
  Result := V <> 3;
end;

function HelperBrackets(K: Integer; out V: Integer): Boolean;
begin
  V := K.Plain();
  Result := V <> 3;
end;

function FetchPlain(R: TReader; out V: Integer): Boolean;
begin
  V := 1;
  Result := R <> nil;
end;

function GlobalBare(AKey: Integer): Boolean;
begin
  if GPlace = 0 then GPlace := Ticket;
  Result := GPlace > AKey;
end;

function GlobalBrackets(AKey: Integer): Boolean;
begin
  if GPlace = 0 then GPlace := Ticket();
  Result := GPlace > AKey;
end;

function PureBare(AKey: Integer): Boolean;
begin
  if GPlace = 0 then GPlace := Fixed;
  Result := GPlace > AKey;
end;

function PureBrackets(AKey: Integer): Boolean;
begin
  if GPlace = 0 then GPlace := Fixed();
  Result := GPlace > AKey;
end;

function GlobalObject(AKey: Integer): Boolean;
begin
  if GThing = nil then GThing := TThing.Create;
  Result := GThing <> nil;
end;

function TBox.FillBare(AKey: Integer): Integer;
begin
  if FVals.TryGetValue(AKey, Result) then Exit;
  var N: Integer := AKey;
  N := N + FReader.Pull;
  Result := N;
  FVals.Add(AKey, Result);
end;

function TBox.FillBrackets(AKey: Integer): Integer;
begin
  if FVals.TryGetValue(AKey, Result) then Exit;
  var N: Integer := AKey;
  N := N + FReader.Pull();
  Result := N;
  FVals.Add(AKey, Result);
end;

function TBox.FillPlain(AKey: Integer): Integer;
begin
  if FVals.TryGetValue(AKey, Result) then Exit;
  var N: Integer := AKey;
  N := N * 2;
  Result := N;
  FVals.Add(AKey, Result);
end;

function TBox.FillObject(AKey: Integer): TThing;
begin
  if FThings.TryGetValue(AKey, Result) then Exit;
  Result := TThing.Create;
  FThings.Add(AKey, Result);
end;

function TBox.Thing: TThing;
begin
  if FThing = nil then FThing := TThing.Create;
  Result := FThing;
end;

function TBox.PlaceBare: Integer;
begin
  if FPlace = 0 then FPlace := FReader.Pull;
  Result := FPlace;
end;

function TBox.PlaceBrackets: Integer;
begin
  if FPlace = 0 then FPlace := FReader.Pull();
  Result := FPlace;
end;

function TBox.HasThing: Boolean;
begin
  Result := Thing <> nil;
end;

function TBox.HasPlaceBare: Boolean;
begin
  Result := PlaceBare > 0;
end;

function TBox.HasPlaceBrackets: Boolean;
begin
  Result := PlaceBrackets > 0;
end;

function TBox.GetBare: Integer;
begin
  Result := FReader.Pull + PlaceBare;
end;

function TBox.GetBrackets: Integer;
begin
  Result := FReader.Pull() + PlaceBrackets;
end;

function TBox.GetThing: TThing;
begin
  Result := Thing;
end;

procedure TBox.Run(Ok: Boolean; K: Integer; R: TReader);
var
  V: Integer;
begin
  if Ok and FetchBare(R, V) then K := V; // fetch_bare
  if Ok and FetchBrackets(R, V) then K := V; // fetch_brackets
  if Ok and SkipBare(R, V) then K := V; // skip_bare
  if Ok and SkipBrackets(R, V) then K := V; // skip_brackets
  if Ok and GapBare(R, V) then K := V; // gap_bare
  if Ok and GapBrackets(R, V) then K := V; // gap_brackets
  if Ok and HelperBare(K, V) then K := V; // helper_bare
  if Ok and HelperBrackets(K, V) then K := V; // helper_brackets
  if Ok and FetchPlain(R, V) then K := V; // fetch_plain
  if Ok and (FillBare(K) > 0) then K := 1; // fill_bare
  if Ok and (FillBrackets(K) > 0) then K := 2; // fill_brackets
  if Ok and (FillPlain(K) > 0) then K := 3; // fill_plain
  if Ok and (FillObject(K) <> nil) then K := 4; // fill_object
  if Ok and HasThing then K := 5; // memo_object
  if Ok and HasPlaceBare then K := 6; // memo_bare
  if Ok and HasPlaceBrackets then K := 7; // memo_brackets
  if Ok and GlobalBare(K) then K := 8; // global_bare
  if Ok and GlobalBrackets(K) then K := 8; // global_brackets
  if Ok and PureBare(K) then K := 8; // pure_bare
  if Ok and PureBrackets(K) then K := 8; // pure_brackets
  if Ok and GlobalObject(K) then K := 8; // global_object
end;

end.