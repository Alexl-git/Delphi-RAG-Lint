unit InlineCapture;

interface

procedure Bad;
procedure Good;
procedure Near;

implementation

uses
  System.Threading;

procedure Use(AValue: Integer);
begin
end;

function MakeProc(AValue: Integer): TProc;
begin
  Result := procedure begin Use(AValue); end;
end;

procedure Bad;
begin
  for var I := 0 to 9 do
  begin
    var V := I;  // FIRE inline-declaration-captured-by-anonymous
    TTask.Run(procedure begin Use(V); end);
  end;
end;

procedure Good;
begin
  for var I := 0 to 9 do
  begin
    TTask.Run(MakeProc(I));
  end;
end;

procedure Near;
var
  J: Integer;
begin
  for J := 0 to 9 do
  begin
    var V := J;
    TTask.Run(procedure begin var V := 1; Use(V); end);
  end;
  for J := 0 to 9 do
  begin
    var W := J;
    TTask.Run(procedure begin Use(5); end);
    Use(W);
  end;
end;

{ FP-F4: a callback the callee runs at once, inside the same iteration, sees the current value -- near-misses, silent. }

procedure Attempt(const AWhat: string; const AProc: TProc);
begin
  AProc();
end;

function Visit(const AFn: TFunc<Integer>): Boolean;
begin
  Result := AFn() > 0;
end;

procedure SyncCallbacks;
begin
  for var I := 0 to 9 do
  begin
    var D := I;
    Attempt('remove', procedure begin Use(D); end);
  end;
  for var I := 0 to 9 do
  begin
    var Plan := I;
    if not Visit(function: Integer begin Result := Plan; end) then Break;
  end;
  for var I := 0 to 9 do
  begin
    var S := I;
    TThread.Synchronize(nil, procedure begin Use(S); end);
  end;
  for var I := 0 to 9 do
  begin
    var P := I;
    TParallel.For(0, 3, procedure(K: Integer) begin Use(P + K); end);
  end;
end;

{ FP-F4 positive controls: the closure outlives the iteration -- stored, queued, run on another thread. }

procedure Escapes(AList: TList<TProc>);
var
  Procs: array[0..9] of TProc;
begin
  for var I := 0 to 9 do
  begin
    var A := I;  // FIRE inline-declaration-captured-by-anonymous
    Procs[I] := procedure begin Use(A); end;
  end;
  for var I := 0 to 9 do
  begin
    var B := I;  // FIRE inline-declaration-captured-by-anonymous
    AList.Add(procedure begin Use(B); end);
  end;
  for var I := 0 to 9 do
  begin
    var C := I;  // FIRE inline-declaration-captured-by-anonymous
    TThread.Queue(nil, procedure begin Use(C); end);
  end;
  for var I := 0 to 9 do
  begin
    var E := I;  // FIRE inline-declaration-captured-by-anonymous
    TThread.CreateAnonymousThread(procedure begin Use(E); end).Start;
  end;
  for var I := 0 to 9 do
  begin
    var F := I;  // FIRE inline-declaration-captured-by-anonymous
    Attempt('nested', procedure begin TTask.Run(procedure begin Use(F); end); end);
  end;
end;

end.
