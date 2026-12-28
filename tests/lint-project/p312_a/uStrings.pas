unit uStrings;

interface

uses
  System.Classes;

procedure Fill(AParams, ASql: TStrings);
function CountBits(AValue: Integer): Integer;

implementation

procedure Fill(AParams, ASql: TStrings);
begin
  AParams.Add('Password=masterkey'); // HIT hardcoded-connection-string
  AParams.Add('Server=:memory'); // OK hardcoded-connection-string
  ASql.Add('SELECT buddies FROM users WHERE pwd=:pwd'); // OK hardcoded-connection-string
  WriteLn('/PASSWORD=password  the password to use'); // OK hardcoded-connection-string
end;

function CountBits(AValue: Integer): Integer;
label
  LAgain,
  LNever; // HIT unused-label
begin
{$IFDEF CPUARM}
asm
LAgain:
  subs r0, r0, #1
  bne LAgain
end;
{$ELSE}
  Result := AValue;
{$ENDIF}
end;

end.
