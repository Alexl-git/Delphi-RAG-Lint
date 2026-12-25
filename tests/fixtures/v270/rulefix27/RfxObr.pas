unit RfxObr;

{ overwrite-before-read fixture (2.7 RULEFIX27). a HIT comment = reported, every other line is not. }

interface

uses
  System.SysUtils, System.Classes;

type
  TBox = class
    procedure Run;
  end;

procedure Main;

implementation

procedure TBox.Run;
begin
  Writeln('run');
end;

function Next: Integer;
begin
  Result := Random(5);
end;

procedure TwiceThenTry;
var
  L: TBox;
begin
  L := TBox.Create; // HIT
  L := TBox.Create;
  try
    L.Run;
  finally
    L.Free;
  end;
end;

procedure TwiceWithOtherBetween;
var
  L: TBox;
  N: Integer;
begin
  L := TBox.Create; // HIT
  N := Next;
  L := TBox.Create;
  try
    Writeln(N);
  finally
    L.Free;
  end;
end;

procedure ThreeTimes;
var
  L: TBox;
begin
  L := TBox.Create; // HIT
  L := TBox.Create; // HIT
  L := TBox.Create;
  try
    L.Run;
  finally
    FreeAndNil(L);
  end;
end;

procedure TwiceThenExcept;
var
  L: TBox;
begin
  L := TBox.Create; // HIT
  L := TBox.Create;
  try
    L.Run;
  except
    L.Free;
    raise;
  end;
  L.Free;
end;

procedure TwoObjects;
var
  L, M: TBox;
begin
  L := TBox.Create; // HIT
  M := TBox.Create;
  L := TBox.Create;
  try
    M.Run;
  finally
    L.Free;
    M.Free;
  end;
end;

procedure DefaultTwiceThenLoad;
var
  N: Integer;
begin
  N := Next; // HIT
  N := 7;
  try
    N := StrToInt('1');
  except
    on E: EConvertError do Writeln(E.Message);
  end;
  Writeln(N);
end;

{ ---- nothing below may be reported ---- }

procedure NilThenCreateInTry;
var
  L: TBox;
begin
  L := nil;
  try
    L := TBox.Create;
    L.Run;
  finally
    L.Free;
  end;
end;

procedure SeveralNilsThenTry;
var
  L, M: TBox;
begin
  L := nil;
  M := nil;
  try
    L := TBox.Create;
    M := TBox.Create;
    M.Run;
  finally
    M.Free;
    L.Free;
  end;
end;

procedure SecondUsesFirst;
var
  N: Integer;
begin
  N := Next;
  N := N + 1;
  try
    Writeln(N);
  finally
    Writeln(N);
  end;
end;

procedure DefaultThenLoad;
var
  N: Integer;
begin
  N := 7;
  try
    N := StrToInt('1');
  except
    on E: EConvertError do Writeln(E.Message);
  end;
  Writeln(N);
end;

procedure OuterHandlerFrees;
var
  L: TBox;
begin
  L := TBox.Create;
  try
    L.Run;
    L.Free;
    L := nil;
    L := TBox.Create;
    try
      L.Run;
    finally
      Writeln(L.ClassName);
    end;
  finally
    L.Free;
  end;
end;

procedure SetOnlyInBranch(pB: Boolean);
var
  L: TBox;
begin
  L := nil;
  if pB then L := TBox.Create;
  try
    if pB then L.Run;
  finally
    L.Free;
  end;
end;

procedure Main;
begin
  TwiceThenTry; TwiceWithOtherBetween; ThreeTimes; TwiceThenExcept; TwoObjects; DefaultTwiceThenLoad;
  NilThenCreateInTry; SeveralNilsThenTry; SecondUsesFirst; DefaultThenLoad; OuterHandlerFrees; SetOnlyInBranch(True);
end;

end.
