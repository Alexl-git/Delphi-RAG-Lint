unit uDeref;

interface

type
  PFlag = ^Boolean;
  PNumber = ^Integer;
  PNode = ^TNode;
  TNode = record
    Used: Boolean;
    Next: PNode;
  end;

procedure SetToNil;
procedure FieldBehindNot(N: PNode);
procedure Minus;
procedure Loop;
procedure Unclear(P: PFlag);
procedure Guarded(P: PFlag; N: PNode);
procedure Ask(var AFlag: Boolean);

implementation

procedure SetToNil;
var
  P: PFlag;
begin
  P := nil;
  if not P^ then // HIT
    Writeln('off');
end;

procedure FieldBehindNot(N: PNode);
begin
  if (N = nil) and not N^.Used then // HIT
    Writeln('free');
end;

procedure Minus;
var
  M: PNumber;
begin
  M := nil;
  Writeln(-M^); // HIT
end;

procedure Loop;
var
  P: PFlag;
begin
  P := nil;
  while not P^ do // HIT
    Writeln('w');
end;

procedure Unclear(P: PFlag);
begin
  if not P^ then
    Writeln('not known to be nil');
end;

procedure Guarded(P: PFlag; N: PNode);
begin
  if (P = nil) or not P^ then
    Exit;
  if Assigned(N) and not N^.Used then
    Writeln('free');
end;

procedure Ask(var AFlag: Boolean);
var
  P: PFlag;
begin
  P := nil;
  Ask(P^); { hands the address over, reads nothing }
end;

end.