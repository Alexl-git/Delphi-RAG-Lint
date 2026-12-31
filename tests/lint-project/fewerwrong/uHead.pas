unit uHead;

{$I defines_not_here.inc}

{ 2.16: a file of defines in the head that is not found, and routines whose only other user is unread text. }

interface

{$I more_defines_not_here.inc}

const
  LIMIT_NEVER = 1; // HIT unused-global
  LIMIT_IN_BRANCH = 2;

function UsedHereOnly: Integer; // HIT unused-public-symbol
function UsedElsewhere: Integer;
procedure Refresh; // HIT unused-public-symbol
procedure Go; // HIT unused-public-symbol

implementation

const
  OWN_NEVER = 3; // HIT unused-global

function UsedHereOnly: Integer;
begin
  Result := 1;
end;

function UsedElsewhere: Integer;
begin
  Result := 2;
end;

procedure Refresh;
begin
  Writeln('a method of uKeep has the same name');
end;

procedure Go;
begin
  Writeln(UsedHereOnly + UsedElsewhere);
  {$IFDEF WIRED}
  Writeln(UsedHereOnly);
  {$ENDIF}
end;

end.
