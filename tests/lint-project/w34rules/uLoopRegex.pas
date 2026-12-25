unit uLoopRegex;

interface

procedure Run(const AItems, APatterns: TArray<string>; const APrefix: string);

implementation

uses
  System.SysUtils, System.RegularExpressions;

procedure Use(const S: string);
begin
  Writeln(S);
end;

function LeavesByExit(const AItems: TArray<string>): string;
begin
  for var S: string in AItems do
    if S <> '' then Exit(TRegEx.Replace(S, 'a+', 'b')); // LEAVES exit value
  Result := '';
end;

function LeavesByNextExit(const AItems: TArray<string>): string;
begin
  Result := '';
  for var S: string in AItems do
    if S <> '' then
    begin
      Result := TRegEx.Replace(S, 'a+', 'b'); // LEAVES next statement
      Exit;
    end;
end;

procedure LeavesByBreak(const AItems: TArray<string>);
begin
  for var S: string in AItems do
    if S <> '' then
    begin
      Use(TRegEx.Replace(S, 'a+', 'b')); // LEAVES break
      Break;
    end;
end;

procedure BreakInOuterLoop(const AItems: TArray<string>);
begin
  for var I: Integer := 1 to 10 do
    for var S: string in AItems do
      if S <> '' then
      begin
        Use(TRegEx.Replace(S, 'a+', 'b')); // HIT outer loop
        Break;
      end;
end;

procedure MayGoOn(const AItems: TArray<string>);
begin
  for var S: string in AItems do
  begin
    Use(TRegEx.Replace(S, 'a+', 'b')); // HIT may continue
    if S = 'x' then Continue;
    Break;
  end;
end;

procedure InCondition(const AItems: TArray<string>);
begin
  for var S: string in AItems do
    if TRegEx.IsMatch(S, 'a+') then Exit; // HIT condition
end;

procedure RaiseCaught(const AItems: TArray<string>);
begin
  for var S: string in AItems do
    try
      raise Exception.Create(TRegEx.Replace(S, 'a+', 'b')); // HIT caught raise
    except
      Use('x');
    end;
end;

procedure RaiseOut(const AItems: TArray<string>);
begin
  for var S: string in AItems do
    if S = '' then raise Exception.Create(TRegEx.Replace(S, 'a+', 'b')); // LEAVES raise
end;

procedure LoopValue(const AItems, APatterns: TArray<string>; const APrefix: string);
begin
  for var P: string in APatterns do
    if TRegEx.IsMatch(AItems[0], '^' + P) then Use(P); // VALUE inline for-in
  for var I: Integer := 0 to High(APatterns) do
  begin
    if TRegEx.IsMatch(AItems[0], APatterns[I]) then Use('i'); // VALUE index
    var Q: string := APatterns[I];
    if TRegEx.IsMatch(AItems[0], '\b' + Q + '\b') then Use(Q); // VALUE inline var
    var R := APatterns[I];
    if TRegEx.IsMatch(AItems[0], '\b' + R) then Use('r'); // VALUE inferred inline var
    if TRegEx.IsMatch(AItems[I], APrefix + '\b') then Use('p'); // HIT prefix
  end;
end;

procedure ClassicValue(const AItems, APatterns: TArray<string>);
var
  P: string;
  I: Integer;
begin
  for P in APatterns do
    if TRegEx.IsMatch(AItems[0], '^' + P) then Use('p'); // VALUE classic for-in
  for I := 0 to 9 do
    if TRegEx.IsMatch(AItems[0], IntToStr(I)) then Use('n'); // VALUE call
  I := 0;
  repeat
    P := APatterns[I];
    if TRegEx.IsMatch(AItems[0], P) then Use('q'); // VALUE assigned
    Inc(I);
  until I > 3;
end;

procedure ExitName(const AItems: TArray<string>; ALog: TProc<string>);
begin
  for var S: string in AItems do
  begin
    ALog(TRegEx.Replace(S, 'a+', 'b')); // HIT try break inside inner loop
    repeat
      Break;
    until False;
  end;
end;

procedure Run(const AItems, APatterns: TArray<string>; const APrefix: string);
begin
  LoopValue(AItems, APatterns, APrefix);
end;

end.