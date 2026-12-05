unit SuperfluousSemicolonFixture;
{ superfluous-semicolon (v167 RC-F2): a ';' that forms an empty statement. Fire / silent lines: the .expected file. }

interface

procedure RunAll;

implementation

procedure Foo;
begin
end;

procedure Run(A: Boolean; K: Integer);
label
  L1;
var
  X: Integer;
  S: string;
begin
  ;
  Foo;;
  X := 1;;
  Foo;
  ;
  begin ; X := 1; end;
  Foo; X := 2;
  if A then ;
  case K of 1: Foo; else Foo; end;
  X := 3; // ;;
  S := ';;';
  try
    ;
    Foo;
  finally
    ;
  end;
  repeat ; Foo; until A;
  case K of
    1: Foo;
  else
    ;
    Foo;;
  end;
  begin end;;
  Foo;
  {$IFDEF RCF2_NEVER_DEFINED}
  X := 5
  {$ENDIF}
  ;
  Foo; // c;
  ;
  while A do ;
  if X > 0 then Foo;;
  goto L1;
  L1: ;
  try Foo; except ; end;
  X := 6
  ;
end;

procedure RunAll;
begin
  Run(False, 1);
end;

initialization
  ;
  Foo;;
end.