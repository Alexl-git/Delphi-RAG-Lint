unit uClaimBlocks;

/// <summary>Claim fixtures: textbook, everyday and counter cases of rules we say we have. Marks: see README.md.</summary>

interface

type
  TBlocks = class
  private
    FCount: Integer;
    FName: string;
  public
    procedure EmptyExcepts;
    procedure EmptyFinallys;
    procedure SelfAssigns(var pOther: TBlocks);
    procedure EmptyBranches(pA, pB: Boolean);
    procedure SameBranches(pA: Boolean; pNumber: Integer);
    procedure ElseIfChain(pKind: Integer; const pText: string);
    procedure EmptyLoops(pCount: Integer);
    procedure Handlers;
    procedure FewCases(pKind: Integer);
    procedure OnceLoops(pCount: Integer);
    procedure Jumps(pCount: Integer);
    procedure LastExit(pCount: Integer);
    procedure LastExitNested(pCount: Integer);
    procedure MiddleExit(pCount: Integer);
    procedure Semicolons(pCount: Integer);
    procedure Work;
    procedure Report(const pText: string);
  end;

implementation

uses
  System.SysUtils;

procedure TBlocks.Work;
begin
  Inc(FCount);
end;

procedure TBlocks.Report(const pText: string);
begin
  FName:= pText;
end;

procedure TBlocks.EmptyExcepts;
begin
  try
    Work;
  except //~T:empty-except
  end;
  while FCount < 10 do
    try
      Work;
    except //~V:empty-except
      ;
    end;
  try Work except end; //~V:empty-except
  try
    Work;
  except //~N:empty-except
    on E: EConvertError do
      Report(E.Message);
  end;
end;

procedure TBlocks.EmptyFinallys;
begin
  try
    Work;
  finally //~T:empty-finally
  end;
  if FCount > 1 then
  begin
    try Work; finally end; //~V:empty-finally
  end;
  try
    Work;
  finally //~V:empty-finally
    ;
  end;
  try
    Work;
  finally //~N:empty-finally
    Report('done');
  end;
end;

procedure TBlocks.SelfAssigns(var pOther: TBlocks);
var
  Total: Integer;
begin
  Total:= FCount;
  Total:= Total; //~T:self-assignment
  FCount:= Self.FCount; //~V:self-assignment
  pOther.FCount:= pOther.FCount; //~V:self-assignment
  FName:= fname; //~V:self-assignment
  FCount:= pOther.FCount; //~N:self-assignment
  FCount:= FCount + Total;
end;

procedure TBlocks.EmptyBranches(pA, pB: Boolean);
begin
  if pA then; //~T:empty-then
  if pA then //~V:empty-then
  begin
  end;
  if pA and pB then //~V:empty-then
  else
    Work;
  if pA then //~N:empty-then
    Work;

  if pA then Work else; //~T:empty-else
  if pB then
    Work
  else //~V:empty-else
  begin
  end;
  if pA then
    Work
  else if pB then
    Report('b')
  else //~V:empty-else
    ;
  if pB then Work else Report('x'); //~N:empty-else
end;

procedure TBlocks.SameBranches(pA: Boolean; pNumber: Integer);
begin
  if pA then //~T:identical-then-else
    Work
  else
    Work;
  if pNumber > 2 then //~V:identical-then-else
  begin
    Work;
    Report('same');
  end
  else
  begin
    Work;
    Report( 'same' );
  end;
  if pA then //~V:identical-then-else
    Work
  else
  begin
    Work;
  end;
  if pA then //~N:identical-then-else
    Report('a')
  else
    Report('b');
end;

procedure TBlocks.ElseIfChain(pKind: Integer; const pText: string);
begin
  if pKind = 1 then
    Work
  else if pKind = 1 then //~T:repeated-else-if
    Report('one');

  if pKind = 1 then
    Work
  else if pKind = 2 then
    Report('two')
  else if pKind = 3 then
    Report('three')
  else if pKind = 2 then //~V:repeated-else-if
    Report('again');

  if (pText = 'a') and (pKind > 3) then
    Work
  else if (pText = 'a') AND (pKind > 3) then //~V:repeated-else-if
    Report('case');

  if pText = 'a' then
    Work
  else if pText = 'A' then //~N:repeated-else-if
    Report('upper');
end;

procedure TBlocks.EmptyLoops(pCount: Integer);
begin
  for var I: Integer:= 1 to pCount do; //~T:empty-loop
  while FCount > 0 do //~V:empty-loop
  begin
  end;
  repeat //~V:empty-loop
  until FCount = 0;
  while FCount < 3 do //~N:empty-loop
    Work;
end;

procedure TBlocks.Handlers;
begin
  try
    Work;
  except
    on E: EConvertError do; //~T:swallowed-exception
  end;
  try
    Work;
  except //~V:swallowed-exception
    on E: Exception do
    begin
    end;
  end;
  try
    Work;
  except
    on EConvertError do ; //~V:swallowed-exception
    on EInOutError do ; //~V:swallowed-exception
  end;
  try
    Work;
  except
    on E: EConvertError do //~N:swallowed-exception
    begin
      Report(E.Message);
      raise;
    end;
  end;

  try
    Work;
  except
    on E: Exception do //~T:catch-all
      FCount:= 0;
  end;
  try
    Work;
  except
    on Exception do //~V:catch-all
      FCount:= 0;
  end;
  try
    Work;
  except
    on E: System.SysUtils.Exception do //~V:catch-all
    begin
      FCount:= 0;
      FName:= '';
    end;
  end;
  try
    Work;
  except
    on E: EConvertError do //~N:catch-all
      FCount:= 0;
  end;
end;

procedure TBlocks.FewCases(pKind: Integer);
begin
  case pKind of //~T:few-cases
    1: Work;
  end;
  case pKind of //~V:few-cases
    1: Work;
  else
    Report('other');
  end;
  case pKind of //~V:few-cases
    1, 2, 5: begin
      Work;
      Report('multi');
    end;
  end;
  case pKind of //~N:few-cases
    1: Work;
    2: Report('two');
  end;
end;

procedure TBlocks.OnceLoops(pCount: Integer);
begin
  for var I: Integer:= 1 to pCount do
  begin
    Work;
    Break; //~T:loop-once
  end;
  while FCount > 0 do
  begin
    Work;
    raise EConvertError.Create('stop'); //~V:loop-once
  end;
  while FCount > pCount do
  begin
    if FCount = 7 then
      Report('seven');
    Exit; //~V:loop-once
  end;
  for var I: Integer:= 1 to pCount do
  begin
    if I = 3 then
      Break; //~N:loop-once
    Work;
  end;
  while FCount < pCount do
  begin
    Work;
    if FCount < 5 then
      Continue;
    Break; //~N:loop-once
  end;
end;

procedure TBlocks.Jumps(pCount: Integer);
begin
  for var I: Integer:= 1 to pCount do
  begin
    Work;
    Continue; //~T:redundant-jump
  end;
  while FCount < pCount do
  begin
    Work;
    if FCount = 4 then
    begin
      Report('four');
      Continue; //~G:redundant-jump
    end;
  end;
  for var I: Integer:= 1 to pCount do
  begin
    if I = 2 then
      Continue; //~N:redundant-jump
    Work;
  end;
end;

procedure TBlocks.LastExit(pCount: Integer);
begin
  FCount:= pCount;
  Exit; //~T:redundant-exit
end;

procedure TBlocks.LastExitNested(pCount: Integer);
begin
  if pCount > 1 then
  begin
    Work;
    Exit; //~G:redundant-exit
  end
  else
  begin
    Report('x');
    exit; //~G:redundant-exit
  end;
end;

procedure TBlocks.MiddleExit(pCount: Integer);
begin
  if pCount > 1 then
    Exit; //~N:redundant-exit
  Work;
end;

procedure TBlocks.Semicolons(pCount: Integer);
begin
  Work;; //~T:stray-semicolon
  if pCount > 1 then
  begin
    Work;
  end;; //~V:stray-semicolon
  begin
    ; //~V:stray-semicolon
    Report('x');
  end;
  Work; //~N:stray-semicolon
end;

end.
