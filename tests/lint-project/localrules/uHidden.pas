unit uHidden;

interface

uses
  uKeep;

const
  Limit = 10; // HERE

var
  Total: Integer;

function CurrentUser: string;
function WithParameters(A: Integer): Integer;
procedure Count;

implementation

function CurrentUser: string;
begin
  Result:= 'me';
end;

function WithParameters(A: Integer): Integer;
begin
  Result:= A;
end;

procedure Count;
var
  Total: Integer; // HIT
  WithParameters: Integer; { a call with parameters cannot mean this one }
  BelowIt: Integer; { the constant is declared below: not visible here }
  LocalOnly: Integer; { a constant of uKeepOther, which this unit does not use }
begin
  Total:= Limit;
  WithParameters:= Total;
  BelowIt:= WithParameters;
  LocalOnly:= BelowIt;
  Writeln(LocalOnly);
end;

const
  BelowIt = 1;

procedure Show(Limit: Integer); // HIT
var
  CurrentUser: string; // HIT
  UsedOutside: Integer; // HIT
begin
  CurrentUser:= 'x';
  UsedOutside:= Limit + BelowIt;
  Writeln(CurrentUser, UsedOutside);
end;

initialization
  Show(1);

end.
