unit UClaimEmpty;

interface

procedure EmptyBlocks(pCount: Integer);
procedure EmptyLoops(pCount: Integer);
procedure EmptyHandlers(const pName: string);
procedure SameBranches(pCount: Integer; const pName: string);

implementation

uses
  System.SysUtils;

var
  GTotal: Integer = 0;

procedure AddOne;
begin
  Inc(GTotal);
end;

function Ready: Boolean;
begin
  Result := GTotal > 3;
end;

procedure EmptyBlocks(pCount: Integer);
begin
  if pCount > 1 then; // HIT empty-statement empty-conditional
    AddOne;
  if pCount > 2 then begin end; // HIT empty-statement empty-conditional
  while Ready do; // HIT empty-statement empty-loop-body
  if pCount > 3 then // OK empty-statement
    AddOne;

  if pCount = 4 then // HIT empty-if-or-case empty-conditional
  begin
  end;
  if pCount = 5 then
    AddOne
  else // HIT empty-if-or-case empty-conditional
  begin
  end;
  case pCount of
    1: AddOne;
    2: ; // HIT empty-if-or-case empty-case-branch
  else
    AddOne;
  end;
  if pCount = 6 then // OK empty-if-or-case
  begin
    AddOne;
  end;

  case pCount of
    7: ; // HIT empty-case-label empty-case-branch
    8: AddOne; // OK empty-case-label
    9: begin end; // HIT empty-case-label empty-case-branch
    10, 11: // HIT empty-case-label empty-case-branch
      begin
      end;
  end;
end;

procedure EmptyLoops(pCount: Integer);
var
  I: Integer;
begin
  for I := 0 to pCount do; // HIT empty-for empty-loop-body
  for I := 0 to pCount do // HIT empty-for empty-loop-body
  begin
  end;
  for I := pCount downto 0 do begin end; // HIT empty-for empty-loop-body
  for I := 0 to pCount do // OK empty-for
    AddOne;

  repeat until Ready; // HIT empty-repeat empty-loop-body
  repeat // HIT empty-repeat empty-loop-body
  until GTotal > pCount;
  repeat ; until Ready; // HIT empty-repeat superfluous-semicolon
  repeat // OK empty-repeat
    AddOne;
  until Ready;

  while GTotal < pCount do; // HIT empty-while empty-loop-body
  while not Ready do // HIT empty-while empty-loop-body
  begin
  end;
  while not Ready do begin end; // HIT empty-while empty-loop-body
  while not Ready do // OK empty-while
    AddOne;
end;

procedure EmptyHandlers(const pName: string);
begin
  try
    AddOne;
  except // HIT empty-except empty-except
  end;
  try
    AddOne;
  except // HIT empty-except try-except-swallowed
    ;
  end;
  try
    AddOne;
  except // HIT empty-except try-except-swallowed
    begin
    end;
  end;
  try
    AddOne;
  except // OK empty-except
    GTotal := 0;
    raise;
  end;

  try
    AddOne;
  finally // HIT empty-finally empty-finally
  end;
  try
    AddOne;
  finally
    ; // HIT empty-finally superfluous-semicolon
  end;
  try
    AddOne;
  finally // HIT empty-finally empty-finally
    begin
    end;
  end;
  try
    AddOne;
  finally // OK empty-finally
    GTotal := 0;
  end;

  try
    GTotal := StrToInt(pName);
  except
    on E: EConvertError do; // HIT empty-on-handler empty-on-handler
  end;
  try
    GTotal := StrToInt(pName);
  except
    on EConvertError do // HIT empty-on-handler empty-on-handler
    begin
    end;
  end;
  try
    GTotal := StrToInt(pName);
  except
    on E: EConvertError do begin end; // HIT empty-on-handler empty-on-handler
    on E: ERangeError do // OK empty-on-handler
      GTotal := -1;
  end;

  try
    GTotal := StrToInt(pName);
  except
    on E: EConvertError do GTotal := 1;
    on E: EConvertError do GTotal := 2; // HIT same-exception-twice duplicate-exception-handler
  end;
  try
    GTotal := StrToInt(pName);
  except
    on EConvertError do GTotal := 1;
    on ERangeError do GTotal := 2;
    on EConvertError do GTotal := 3; // HIT same-exception-twice duplicate-exception-handler
  end;
  try
    GTotal := StrToInt(pName);
  except
    on E: EConvertError do GTotal := 1;
    on EConvertError do GTotal := 2; // HIT same-exception-twice duplicate-exception-handler
    on E: ERangeError do GTotal := 3; // OK same-exception-twice
  end;
end;

procedure SameBranches(pCount: Integer; const pName: string);
begin
  if pCount > 1 then // HIT then-equals-else identical-then-else
    AddOne
  else
    AddOne;
  if pName = 'a' then // HIT then-equals-else identical-then-else
  begin
    GTotal := pCount;
    AddOne;
  end
  else
  begin
    GTotal := pCount;
    AddOne;
  end;
  if pName = 'b' then // HIT then-equals-else identical-then-else
    GTotal := pCount
  else
    gtotal := PCOUNT;
  if pCount > 2 then // OK then-equals-else
    GTotal := pCount
  else
    GTotal := -pCount;
end;

end.
