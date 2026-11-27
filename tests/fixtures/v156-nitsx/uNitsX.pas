unit uNitsX;

{ Fixture of tests\autotest\run_v156_NITSX.ps1 (1.56 lane NITS-X, REV-1 nits 8 and 9): the kind of
  an identifier argument (const = declared a constant HERE, ident = not declared in this file) and
  the decoded value of a string argument. Index-only: it need not compile. }

interface

type
  TColour = (cRed, cGreen);
  {$SCOPEDENUMS ON}
  TMode = (mA, mB);
  {$SCOPEDENUMS OFF}

const
  LOCAL_CONST = 'X';
  TYPED_CONST: Integer = 5;

implementation

procedure UseIdents(DS: TDataSet);
begin
  Take(LOCAL_CONST);
  Take(TYPED_CONST);
  Take(cGreen);
  Take(TMode.mB);
  Take(Application);
  Take(Screen.ActiveForm);
  Take(OTHER_UNIT_CONST);
  Take(TOther.oX);
  Take(DS);
end;

procedure UseStrings;
begin
  Say('A'#13'B');
  Say('it''s');
  Say(#13#10);
  Say('x'#$41);
  Say('plain');
  Say('''
    first
      second 'q'
    ''');
end;

end.
