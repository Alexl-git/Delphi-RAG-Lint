unit uSized;

{ constant-index-out-of-range after SetLength with a constant: a line with the mark HIT is reported, every other line is not. }

interface

procedure Sized(pMore: Boolean);

implementation

const
  COUNT = 3;

type
  TNumbers = TArray<Integer>;

procedure Grow(var pNumbers: TNumbers);
begin
  SetLength(pNumbers, 10);
end;

procedure Sized(pMore: Boolean);
var
  Plain, Grown, Passed, Copied, Looped, Branched, Captured: TNumbers;
  I: Integer;

  procedure Enlarge;
  begin
    SetLength(Captured, 9);
  end;

begin
  SetLength(Plain, COUNT);
  Plain[0] := 1;
  Plain[2] := 1;
  Plain[3] := 1; // HIT
  if pMore then
    Plain[COUNT] := 2; // HIT
  Plain[COUNT - 1] := Length(Plain);

  SetLength(Grown, 2);
  SetLength(Grown, 4);
  Grown[3] := 1;

  SetLength(Passed, 2);
  Grow(Passed);
  Passed[5] := 1;

  SetLength(Copied, 2);
  Copied := Plain;
  Copied[2] := 1;

  SetLength(Looped, 1);
  for I := 0 to 3 do
  begin
    if I > 0 then
      Looped[1] := I;
    SetLength(Looped, 2);
  end;

  if pMore then
    SetLength(Branched, 1)
  else
    SetLength(Branched, 5);
  Branched[4] := 1;

  SetLength(Captured, 1);
  Enlarge;
  Captured[8] := 1;
end;

end.
