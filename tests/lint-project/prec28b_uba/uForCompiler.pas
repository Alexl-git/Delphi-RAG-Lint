unit uForCompiler;

{ overwrite-before-read: a comment that gives a store to the compiler silences nothing, only a dl:ok review does (PREC28-B). }

interface

type
  TCounter = class
    Count: Integer;
    Step: Integer;
  end;

function SizeOfKind(AKind: Integer): Integer;
procedure Fill(ATarget: TCounter; ACount, AStep: Integer);
procedure CloseBuffer(ABuffer: Pointer);
procedure DropAll(ACount: Integer);

implementation

uses
  System.SysUtils;

procedure Refuse;
begin
  raise Exception.Create('kind');
end;

function SizeOfKind(AKind: Integer): Integer;
var
  Size: Integer;
begin
  Result := 0;
  if AKind = 1 then
  begin
    Size := 4;
    Result := Size;
  end
  else
  begin
    { avoid warning }
    Size := 0; // HIT
    Refuse;
  end;
  Size := AKind; // HIT
  if Result = 0 then
    Result := 1;
end;

procedure Fill(ATarget: TCounter; ACount, AStep: Integer);
begin
  if ACount < 0 then
    ACount := 0;
  with ATarget do
  begin
    Count := ACount;
    Step := AStep;
  end;
end;

procedure CloseBuffer(ABuffer: Pointer);
begin
  Writeln(ABuffer = nil);
end;

procedure DropAll(ACount: Integer);
var
  Buffer, Other: Pointer;
begin
  Buffer := @ACount;
  Other := @ACount;
  Writeln(Buffer = Other);
  CloseBuffer(Buffer);
  Buffer := nil;
  CloseBuffer(Other);
  Writeln(ACount);
  Other := nil; // HIT
end;

end.
