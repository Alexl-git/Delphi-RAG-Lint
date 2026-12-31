unit uCounter;

{ 2.16: names that stand only in a file taken in with an include directive, or in a branch this build leaves out.
  Another build, or the rest of the routine, uses them; the names marked HIT are used nowhere. }

interface

type
  TCounter = class
  strict private
    FSum: Integer;
    FOnlyInFile: Integer;
    FOnlyInBranch: Integer;
    FNever: Integer; // HIT unused-private-member
    {$IFDEF WIRED}
    FOther: Byte; { the same name for another build is no use }
    {$ELSE}
    FOther: Integer; // HIT unused-private-member
    {$ENDIF}
    procedure HelpFile;
    procedure HelpBranch;
    procedure HelpNever; // HIT unused-private-member
  public
    procedure Add(pValue: Integer; pTwice: Boolean);
    procedure AddInBranch(pValue: Integer; pTwice: Boolean);
    procedure Scale(pValue: Integer);
    procedure ScaleInBranch(pValue: Integer);
    procedure Show;
    procedure ShowInBranch;
    procedure Nothing;
  end;

procedure OnlyInFile;
procedure OnlyInBranch;
procedure OnlyNever; // HIT unused-public-symbol

implementation

var
  GTotal: Integer;
  GOnlyInFile: Integer;
  GNever: Integer; // HIT unused-global

procedure OnlyInFile;
begin
  Writeln(1);
end;

procedure OnlyInBranch;
begin
  Writeln(2);
end;

procedure OnlyNever;
begin
  Writeln(3);
end;

procedure TCounter.HelpFile;
begin
  Writeln(FSum);
end;

procedure TCounter.HelpBranch;
begin
  Writeln(FSum);
end;

procedure TCounter.HelpNever;
begin
  Writeln(FSum);
end;

procedure TCounter.Add(pValue: Integer; pTwice: Boolean);
var
  Sum: Integer;
  Spare: Integer; // HIT write-only-local
begin
  Sum := pValue;
  Spare := pValue;
  {$I add.inc}
end;

procedure TCounter.AddInBranch(pValue: Integer; pTwice: Boolean);
var
  Sum: Integer;
begin
  Sum := pValue;
  {$IFDEF WIRED}
  if pTwice then Inc(Sum);
  FOnlyInBranch := FSum + Sum;
  HelpBranch;
  OnlyInBranch;
  Writeln(uHead.UsedElsewhere, LIMIT_IN_BRANCH);
  {$ENDIF}
end;

procedure TCounter.Scale(pValue: Integer); // HIT method-could-be-static
begin
  Writeln(2 * pValue);
end;

procedure TCounter.ScaleInBranch(pValue: Integer); // HIT method-could-be-static
begin
  {$IFDEF WIRED}
  while pValue > 0 do Dec(pValue); { no name that the other branch does not have }
  {$ENDIF}
  Writeln(2 * pValue);
end;

procedure TCounter.Show;
begin
  {$I show.inc}
end;

procedure TCounter.ShowInBranch;
begin
  {$IFDEF WIRED}
  Writeln(FSum);
  {$ENDIF}
end;

procedure TCounter.Nothing; // HIT empty-procedure-body
begin
end;

procedure Fill(pUsed: Integer; pNot: Integer); // HIT unused-parameter
var
  First: Integer;
  Second: Integer;
begin
  First := 1;
  Second := 1; // HIT overwrite-before-read
  {$I fill.inc}
  First := pUsed;
  Second := pUsed;
  Writeln(First, Second);
end;

initialization
  GTotal := 1;
  Fill(1, 2);

end.
