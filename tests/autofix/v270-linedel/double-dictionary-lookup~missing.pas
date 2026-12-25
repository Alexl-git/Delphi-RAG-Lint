unit Fixture;

interface

procedure Run;

implementation

uses
  System.Generics.Collections, HelpBase;

type
  TNumbers = TDictionary<string, Integer>;
  TGates = TDictionary<string, IGate>;

  TBox = class
    Last: Integer;
    procedure Take(D: TDictionary<string, Integer>; const K: string);
  end;

function OldInResult(D: TDictionary<string, Integer>; const K: string): Integer;
begin
  Result:= -1;
  if D.ContainsKey(K) then Result:= D[K];
end;

function DefaultInResult(D: TDictionary<string, Integer>; const K: string): Integer;
begin
  Result:= 0;
  if D.ContainsKey(K) then Result:= D[K];
end;

function DefaultText(D: TDictionary<Integer, string>; K: Integer): string;
begin
  Result:= '';
  if D.ContainsKey(K) then
    Result:= D[K];
end;

function DefaultByName(D: TNumbers; const K: string): Integer;
begin
  Result:= 0;
  if D.ContainsKey(K) then Result:= D[K];
end;

procedure TBox.Take(D: TDictionary<string, Integer>; const K: string);
begin
  if D.ContainsKey(K) then Last:= D[K];
end;

procedure OldRead(D: TDictionary<string, Integer>; const K: string);
var
  V: Integer;
begin
  V:= 5;
  if D.ContainsKey(K) then V:= D[K];
  Writeln('old ', V);
end;

procedure OldUnread(D: TDictionary<string, Integer>; const K: string);
var
  V: Integer;
begin
  V:= 6;
  Writeln('before ', V);
  if D.ContainsKey(K) then
  begin
    V:= D[K];
    Writeln('found ', V);
  end;
  V:= 7;
  Writeln('after ', V);
end;

procedure InLoop(D: TDictionary<string, Integer>; const K: string);
var
  V: Integer;
  I: Integer;
begin
  V:= 8;
  for I:= 1 to 2 do
  begin
    Writeln('loop ', V);
    if D.ContainsKey(K) then
    begin
      V:= D[K];
      Inc(V, I);
    end;
  end;
end;

procedure InFinally(D: TDictionary<string, Integer>; const K: string);
var
  V: Integer;
begin
  V:= 9;
  try
    if D.ContainsKey(K) then V:= D[K];
  finally
    Writeln('finally ', V);
  end;
end;

procedure ByVar(D: TDictionary<string, Integer>; const K: string; var V: Integer);
begin
  if D.ContainsKey(K) then V:= D[K];
end;

procedure Nested(D: TDictionary<string, Integer>; const K: string);
var
  V: Integer;

  procedure Show;
  begin
    Writeln('nested ', V);
  end;

begin
  V:= 10;
  if D.ContainsKey(K) then V:= D[K];
  Show;
end;

procedure Key(D: TDictionary<Integer, Integer>);
var
  V: Integer;
begin
  V:= 0;
  if D.ContainsKey(NextId) then V:= D[NextId];
  Writeln('key ', V);
end;

procedure Gate(D: TDictionary<string, IGate>; const K: string);
var
  G: IGate;
begin
  G:= TGate.Create;
  if D.ContainsKey(K) then G:= D[K];
  Writeln('gate held');
end;

procedure Both(const K: string);
var
  D: TDictionary<string, Integer>;
  T: TDictionary<Integer, string>;
  N: TDictionary<Integer, Integer>;
  M: TNumbers;
  G: TDictionary<string, IGate>;
  Box: TBox;
  X: Integer;
begin
  D:= TDictionary<string, Integer>.Create;
  T:= TDictionary<Integer, string>.Create;
  N:= TDictionary<Integer, Integer>.Create;
  M:= TNumbers.Create;
  G:= TDictionary<string, IGate>.Create;
  Box:= TBox.Create;
  try
    D.Add('a', 1);
    M.Add('a', 2);
    T.Add(1, 'one');
    G.Add('a', TGate.Create);
    Writeln('key ', K);
    Writeln(OldInResult(D, K), ' ', DefaultInResult(D, K), ' ', DefaultText(T, Length(K)), ' ', DefaultByName(M, K));
    Box.Last:= 11;
    Box.Take(D, K);
    Writeln('box ', Box.Last);
    OldRead(D, K);
    OldUnread(D, K);
    InLoop(D, K);
    InFinally(D, K);
    X:= 12;
    ByVar(D, K, X);
    Writeln('var ', X);
    Nested(D, K);
    Key(N);
    Gate(G, K);
  finally
    Box.Free;
    G.Free;
    M.Free;
    N.Free;
    T.Free;
    D.Free;
  end;
end;

procedure Run;
begin
  Both('a');
  Both('none');
end;

end.
