unit DLT.T5cs2.BuildLocal;

/// <summary>Twin of tests\refactor\run_buildlocal_tests.ps1 : the runner compiles the console test program and runs it; this twin links the same engine units into DLTester1 and ports every Check of the program as one DUnitX test (14 tests, 1:1 with the runner's PASS/FAIL lines).</summary>
/// <remarks> The whole script runs ONCE in [SetupFixture]; each Check is recorded (TC4Rec) and one test case per check id asserts it. A duplicate check name gets the suffix ' #n' (n = occurrence). An exception that escapes a script step is counted and fails the extra test 'no exception escaped the script' (the runner prints EXCEPTION and exits 1). Scratch folders come from DLT.Temp. Category t5cs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>tests\refactor\run_buildlocal_tests.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs2')]
  TDLT5cs2BuildLocalTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once and records every Check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner's program.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure BuildLocalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Temp,
  System.IOUtils,
  System.Generics.Collections,
  DRagLint.Core.Model,
  DRagLint.Core.Interfaces,
  DRagLint.Diagnostics.ParseCache,
  DRagLint.Refactor.Rename;

var
  GRec: TC4Rec;
  GSeen: TArray<string>;
  GExc: Integer;
  GTmp: string;

/// <summary>The runner's Check: records the outcome under its name (duplicates get ' #n').</summary>
procedure Check(const AName: string; ACond: Boolean);
var
  Id: string;
  N, K: Integer;
begin
  N:= 1;
  for K:= 0 to High(GSeen) do
    if GSeen[K] = AName then Inc(N);
  SetLength(GSeen, Length(GSeen) + 1);
  GSeen[High(GSeen)]:= AName;
  Id:= AName;
  if N > 1 then Id:= AName + ' #' + IntToStr(N);
  GRec.Add(Id, ACond, 'FAIL  ' + AName);
end;


function HasEdit(const E: TArray<TRenameEdit>; ALine, ACol: Integer): Boolean;
var X: TRenameEdit;
begin
  Result:= False;
  for X in E do if (X.Line = ALine) and (X.Col = ACol) then Exit(True);
end;
function CountFor(const E: TArray<TRenameEdit>; const AOld: string): Integer;
var X: TRenameEdit;
begin
  Result:= 0;
  for X in E do if SameText(X.OldName, AOld) then Inc(Result);
end;
{ Write a fixture, parse-rename a position, return the edits. }
function RunOn(const ASrc: string; ALine, ACol: Integer; const ANew: string): TArray<TRenameEdit>;
var P: string;
begin
  P:= TPath.Combine(GTmp, 'bl_fixture.pas');
  TFile.WriteAllText(P, ASrc, TEncoding.ANSI);
  TAstParseCache.Clear;
  Result:= TRenameRefactoring.BuildLocal(P, ALine, ACol, ANew, rcEither);
  TAstParseCache.Clear;
  System.SysUtils.DeleteFile(P);
end;
const
  { Param 'Value' at line 5 col 14 (1-based). Body uses it twice (lines 11,12).
    The interface forward decl (line 3) also has 'Value'. The type 'Integer'
    must NOT be renamed. A nested routine re-declares 'Value' (line 6) -- its
    occurrence and uses (line 8) must NOT be renamed (shadowing). }
  SRC_PARAM =
    'unit u;'#13#10 +                                  { 1 }
    'interface'#13#10 +                                { 2 }
    'procedure Go(Value: Integer);'#13#10 +            { 3 }
    'implementation'#13#10 +                           { 4 }
    'procedure Go(Value: Integer);'#13#10 +            { 5 }
    '  procedure Inner(Value: string);'#13#10 +        { 6  nested, shadows }
    '  begin'#13#10 +                                  { 7 }
    '    Writeln(Value);'#13#10 +                      { 8  inner use -> NOT renamed }
    '  end;'#13#10 +                                   { 9 }
    'begin'#13#10 +                                    { 10 }
    '  Writeln(Value);'#13#10 +                        { 11 outer use -> renamed }
    '  Value := 1;'#13#10 +                            { 12 outer use -> renamed }
    'end;'#13#10 +                                     { 13 }
    'end.'#13#10;                                      { 14 }

  { Regression: genericDot member rhs must NOT be renamed.
    Local 'Value' (line 5 col 5) is renamed; 'TColor.Value' on line 7 has
    'Value' as the rhs of a genericDot -- that member must stay untouched.
    Expected edits = 2: decl (line 5) + lhs use (line 7). }
  SRC_GENDOT =
    'unit u;'#13#10 +                              { 1 }
    'interface'#13#10 +                            { 2 }
    'implementation'#13#10 +                       { 3 }
    'procedure P;'#13#10 +                         { 4 }
    'var Value: Integer;'#13#10 +                  { 5  local decl 'Value' at col 5 }
    'begin'#13#10 +                                { 6 }
    '  Value := TColor.Value;'#13#10 +             { 7  LHS col 3 renamed; .Value rhs NOT }
    'end;'#13#10 +                                 { 8 }
    'end.'#13#10;                                  { 9 }
var
  E: TArray<TRenameEdit>;
  EG: TArray<TRenameEdit>;

procedure RunScript;
begin
  try
    { Rename the outer param 'Value' (decl at line 5, col 14 = 'V' after 'procedure Go('). }
    E:= RunOn(SRC_PARAM, 5, 14, 'pValue');
    Check('renames the impl decl (line 5)', HasEdit(E, 5, 14));  // dl:ok magic-literal@d857 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    Check('renames outer body use (line 11)', CountFor(E, 'Value') >= 3);  // dl:ok magic-literal@4803 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    Check('does NOT rename the type Integer', CountFor(E, 'Integer') = 0);
    { interface forward header param (line 3) also synced }
    Check('syncs interface forward decl (line 3)', HasEdit(E, 3, 14));  // dl:ok magic-literal@ee41 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    { nested Inner''s own param (line 6) + its use (line 8) are shadowed -> not touched.
      Total edits should be: decl(5) + 2 body uses(11,12) + iface(3) = 4, NOT 6/7. }
    Check('shadowed nested occurrences excluded (<= 4 edits)', Length(E) <= 4);  // dl:ok magic-literal@327a -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    Check('every edit OldName = Value', CountFor(E, 'Value') = Length(E));
    Check('every edit NewName = pValue',
      (Length(E) > 0) and (E[0].NewName = 'pValue'));
  except
    on Ex: Exception do
    begin
      Writeln('EXCEPTION ', Ex.ClassName, ': ', Ex.Message);
      Inc(GExc);
    end;
  end;

  { genericDot member guard regression: 'var Value' at line 5 col 5. }
  try
    EG:= RunOn(SRC_GENDOT, 5, 5, 'pValue');
    Check('genericDot: decl (line 5) renamed', HasEdit(EG, 5, 5));  // dl:ok magic-literal@d728 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    Check('genericDot: LHS use (line 7 col 3) renamed', HasEdit(EG, 7, 3));  // dl:ok magic-literal@ccd4 -- REVIEWED 2026-12-07 DTEST5C-LINT: expected value ported verbatim from the legacy run_*.ps1 assertion; the literal is the spec under test
    Check('genericDot member not renamed (exactly 2 edits)', Length(EG) = 2);
  except
    on Ex: Exception do
    begin
      Writeln('EXCEPTION ', Ex.ClassName, ': ', Ex.Message);
      Inc(GExc);
    end;
  end;

  { Reserved-word guard. }
  Check('IsReservedWord(begin) = True', TRenameRefactoring.IsReservedWord('Begin'));
  Check('IsReservedWord(end) = True', TRenameRefactoring.IsReservedWord('END'));
  Check('IsReservedWord(Foo) = False', not TRenameRefactoring.IsReservedWord('Foo'));
  Check('IsReservedWord(pValue) = False', not TRenameRefactoring.IsReservedWord('pValue'));
end;

procedure TDLT5cs2BuildLocalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GRec:= FRec;
  GSeen:= nil;
  GExc:= 0;
  GTmp:= TDLTemp.NewTestDir('TDLT5cs2BuildLocalTest', 'script');
  RunScript;
  FRec.Add('no exception escaped the script', GExc = 0, 'exceptions: ' + IntToStr(GExc));
end;

procedure TDLT5cs2BuildLocalTest.TearDownFixture;
begin
  GRec:= nil;
  FRec.Free;
end;

procedure TDLT5cs2BuildLocalTest.BuildLocalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('BuildLocalCheck', [
    'renames the impl decl (line 5)',
    'renames outer body use (line 11)',
    'does NOT rename the type Integer',
    'syncs interface forward decl (line 3)',
    'shadowed nested occurrences excluded (<= 4 edits)',
    'every edit OldName = Value',
    'every edit NewName = pValue',
    'genericDot: decl (line 5) renamed',
    'genericDot: LHS use (line 7 col 3) renamed',
    'genericDot member not renamed (exactly 2 edits)',
    'IsReservedWord(begin) = True',
    'IsReservedWord(end) = True',
    'IsReservedWord(Foo) = False',
    'IsReservedWord(pValue) = False',
    'no exception escaped the script'
  ]);
  TDUnitX.RegisterTestFixture(TDLT5cs2BuildLocalTest);

end.
