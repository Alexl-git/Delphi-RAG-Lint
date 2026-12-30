unit uEmpty;

interface

uses
  System.SysUtils;

implementation

function LeftTrimmed(S: string): string;
begin
  if S[1] = ' ' then // HIT
    Result := Copy(S, 2, Length(S))
  else
    Result := S;
end;

function WithSlash(const Path: string): string;
begin
  Result := Path;
  if Path[Length(Path)] <> '\' then // HIT
    Result := Path + '\';
end;

function IsNumber(const S: string): Boolean;
begin
  Result := CharInSet(S[1], ['0'..'9']); // HIT
end;

function KindOf(const S: string): Integer;
begin
  case S[1] of // HIT
    '+': Result := 1;
    '-': Result := 2;
  else
    Result := 0;
  end;
end;

function FirstChar: Char;
var
  S: string;
begin
  Readln(S);
  Result := S[1]; // HIT
end;

{ tested in the same condition }
function Tested(const S: string): Boolean;
begin
  Result := (S <> '') and (S[1] = '-');
end;

{ left before }
function LeftBefore(const S: string): Boolean;
begin
  if Length(S) = 0 then
    Exit(False);
  Result := S[1] = '-';
end;

{ never empty }
function Filled(I: Integer): Boolean;
var
  S: string;
begin
  S := IntToStr(I);
  Result := S[1] = '-';
end;

{ the place in memory, not the character }
procedure AsBuffer(const S: string; var Target);
begin
  Move(S[1], Target, Length(S) * SizeOf(Char));
end;

{ an array starts where its declaration says }
function OfArray(const A: array of Char): Char;
begin
  Result := A[1];
end;

end.