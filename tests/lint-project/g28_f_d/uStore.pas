unit uStore;

interface

type
  TOptions = record
    Verbose: Boolean;
  end;

  TPoint3 = record
    X: Integer;
    Y: Integer;
  end;

procedure FlagTwice;
procedure CompilerWord;
procedure Fetch(AFlag: Boolean; out AValue: Integer);
function MakePoint(AFlag: Boolean): TPoint3;
procedure Partial(AKind: Integer; out ABuf);
procedure PlainTwice;

implementation

procedure FlagTwice;
var
  O: TOptions;
begin
  O.Verbose := False; // HIT overwrite-before-read
  O.Verbose := True;
  Writeln(O.Verbose);
end;

procedure CompilerWord;
var
  Count: Integer;
begin
  // number of compiler runs
  Count := 5; 
  Count := 7;
  Writeln(Count);
end;

procedure Fetch(AFlag: Boolean; out AValue: Integer); 
begin
  if AFlag then
    AValue := 1;
end;

function MakePoint(AFlag: Boolean): TPoint3; // HIT function-result-not-set
begin
  if AFlag then
    with Result do
    begin
      X := 1;
      Y := 2;
    end;
end;

procedure Partial(AKind: Integer; out ABuf); // HIT out-param-not-set
begin
  if AKind = 1 then
    Integer(ABuf) := 1;
end;

procedure PlainTwice;
var
  Count: Integer;
begin
  Count := 5; 
  Count := 7;
  Writeln(Count);
end;

end.
