unit uForwards;

{ unneeded-forward-declaration for routines: a line with the mark HIT is reported, every other line is not. }

interface

type
  TForwardOwner = class
  public
    procedure Run;
  end;

procedure InIntfProc; forward; // HIT
function InIntfFunc(pValue: Integer): Integer; forward; // HIT
procedure InIntfPlain;

implementation

procedure NothingBetween; forward; // HIT

procedure Other;
begin
  Writeln('other');
end;

procedure NothingBetween;
begin
  Other;
end;

procedure JumpedTo; forward;

procedure Jumper;
asm
  JMP JumpedTo
end;

procedure JumpedTo;
begin
  Writeln('jumped');
end;

procedure HiddenFromCpp; forward;
{$NODEFINE HiddenFromCpp}

procedure HiddenFromCpp;
begin
  Jumper;
end;

procedure InACommentOnly; forward; // HIT

procedure Commented;
begin
  HiddenFromCpp; { InACommentOnly comes later }
end;

procedure InACommentOnly;
begin
  Commented;
end;

procedure MutualB(pDepth: Integer); forward;

procedure MutualA(pDepth: Integer);
begin
  if pDepth > 0 then
    MutualB(pDepth - 1);
end;

procedure MutualB(pDepth: Integer);
begin
  if pDepth > 0 then
    MutualA(pDepth - 1);
end;

procedure Many(pValue: Integer); overload; forward;

procedure Many(const pText: string); overload;
begin
  Writeln(pText);
end;

procedure Many(pValue: Integer);
begin
  Writeln(pValue);
end;

procedure InIntfProc;
begin
  NothingBetween;
end;

function InIntfFunc(pValue: Integer): Integer;
begin
  Result := pValue;
end;

procedure InIntfPlain;
begin
  MutualA(1);
  Many(1);
  Many('x');
end;

procedure TForwardOwner.Run;

  procedure InnerLate; forward; // HIT

  procedure InnerFirst;
  begin
    InIntfPlain;
  end;

  procedure InnerLate;
  begin
    InnerFirst;
  end;

  procedure InnerUsed; forward;

  procedure InnerCaller;
  begin
    InnerUsed;
  end;

  procedure InnerUsed;
  begin
    InnerFirst;
  end;

begin
  InnerLate;
  InnerCaller;
  InnerUsed;
end;

end.
