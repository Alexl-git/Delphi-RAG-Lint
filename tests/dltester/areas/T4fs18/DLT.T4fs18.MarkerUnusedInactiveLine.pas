unit DLT.T4fs18.MarkerUnusedInactiveLine;

/// <summary>Twin of run_marker_unused_inactive_line.ps1: a `dl:ok` marker on a line the preprocessor blanked (an inactive $IFDEF, an inactive $IF NOT DECLARED branch, an inactive branch of a bare include) must not be reported review-marker-unused, by `lint` and by `lint-all` alike; the active $ELSE line and the plain active line still report it (rule-on controls), and `lint --no-preprocess` judges the $IFDEF line again.</summary>
/// <remarks>Twin of run_marker_unused_inactive_line.ps1. 11 checks, 1:1 with the runner (fixture index, 1 x2, 4 x2, 2 x2, 5 x2, 3, 6). The fixture units uInact.pas / uInact.inc are written line for line as the runner writes them; the engine is the hermetic copy (no drag-lint.json, the runner's Get-HermeticEngine) run from a neutral cwd. The verdict is the start_line of the review-marker-unused rows of `--json` (a bare array). Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_marker_unused_inactive_line.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18MarkerUnusedInactiveLineTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18MarkerInactiveCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.T3s1.Common;

/// <summary>The 1-based line of the first fixture line that ends with pTail (the runner's LineOf).</summary>
function LineOf(const pLines: TArray<string>; const pTail: string): Integer;
begin
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].EndsWith(pTail, False) then
      Exit(I + 1);
  raise EArgumentException.Create('fixture line not found: ' + pTail);
end;

/// <summary>The start_line of every review-marker-unused row of a `--json` lint answer (cut at the first '[').</summary>
function UnusedLines(pFx: TC4Fx; const pArgs: array of string): TArray<Integer>;
begin
  Result:= nil;
  var R: TDLProcResult:= TT3.Go(pFx, pArgs, True);
  var P: Integer:= R.StdOut.IndexOf('[');
  if P < 0 then Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Substring(P));
  try
    if V is TJSONArray then
      for var E: TJSONValue in TJSONArray(V) do
        if (E is TJSONObject) and SameText(TJSONObject(E).GetValue<string>('rule', ''), 'review-marker-unused') then
          Result:= Result + [TJSONObject(E).GetValue<Integer>('start_line', 0)];
  finally
    V.Free;
  end;
end;

/// <summary>Whether a line is in the list.</summary>
function Has(const pLines: TArray<Integer>; pLine: Integer): Boolean;
begin
  Result:= False;
  for var L: Integer in pLines do
    if L = pLine then
      Exit(True);
end;

/// <summary>The lines ','-joined (the runner's detail text).</summary>
function Show(const pLines: TArray<Integer>): string;
begin
  Result:= '';
  for var L: Integer in pLines do
    Result:= Result + (if Result = '' then '' else ',') + IntToStr(L);
end;

procedure TDLT4fs18MarkerUnusedInactiveLineTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-markerinact');
  try
    var Pas: TArray<string>:= ['unit uInact;', '', 'interface', '', 'procedure P;', '', 'implementation', '',
      'procedure P;', 'var', '  X: Integer;', 'begin', '  X := 1;',
      '{$IFDEF DRAGLINT_NEVER_DEFINED_6}',
      '  X := 2; // dl:ok self-assignment -- inactive ifdef',
      '{$ENDIF}',
      '{$IF NOT DECLARED(DragLintNoSuchSymbol6)}',
      '  X := 3; // dl:ok self-assignment -- inactive declared',
      '{$ELSE}',
      '  X := 4; // dl:ok self-assignment -- active else',
      '{$IFEND}',
      '  X := 5; // dl:ok self-assignment -- active plain',
      '  if X > 0 then Exit;',
      'end;', '', 'end.'];
    var Inc: TArray<string>:= ['{$IFDEF DRAGLINT_NEVER_DEFINED_6}',
      'X := 6; // dl:ok self-assignment -- inactive in an include',
      '{$ENDIF}'];
    var PasPath: string:= Fx.P('src\uInact.pas');
    var IncPath: string:= Fx.P('src\uInact.inc');
    Fx.Put('src\uInact.pas', string.Join(#13#10, Pas) + #13#10);
    Fx.Put('src\uInact.inc', string.Join(#13#10, Inc) + #13#10);
    var LIfdef: Integer:= LineOf(Pas, 'inactive ifdef');
    var LDeclared: Integer:= LineOf(Pas, 'inactive declared');
    var LElse: Integer:= LineOf(Pas, 'active else');
    var LPlain: Integer:= LineOf(Pas, 'active plain');
    var LInc: Integer:= LineOf(Inc, 'inactive in an include');

    var Db: string:= Fx.P('u.sqlite');
    TDirectory.CreateDirectory(Fx.P('cwd'));
    Fx.Cwd:= Fx.P('cwd');
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db], True);
    FRec.Add('fixture index built', (Idx.ExitCode = 0) and TFile.Exists(Db), 'exit=' + IntToStr(Idx.ExitCode));

    var U1: TArray<Integer>:= UnusedLines(Fx, ['lint', PasPath, '--db', Db, '--json']);
    FRec.Add('1 lint: no unused hint on the {$IFDEF} inactive line', not Has(U1, LIfdef), 'lines=' + Show(U1));
    FRec.Add('1 lint: no unused hint on the DECLARED inactive line', not Has(U1, LDeclared), 'lines=' + Show(U1));
    FRec.Add('4 CONTROL lint: the active {$ELSE} line still reports unused', Has(U1, LElse), 'lines=' + Show(U1));
    FRec.Add('4 CONTROL lint: the plain active line still reports unused', Has(U1, LPlain), 'lines=' + Show(U1));

    var U2: TArray<Integer>:= UnusedLines(Fx, ['lint-all', '--db', Db, '--json']);
    FRec.Add('2 lint-all: no unused hint on the {$IFDEF} inactive line', not Has(U2, LIfdef), 'lines=' + Show(U2));
    FRec.Add('2 lint-all: no unused hint on the DECLARED inactive line', not Has(U2, LDeclared), 'lines=' + Show(U2));
    FRec.Add('5 CONTROL lint-all: the active {$ELSE} line still reports unused', Has(U2, LElse), 'lines=' + Show(U2));
    FRec.Add('5 CONTROL lint-all: the plain active line still reports unused', Has(U2, LPlain), 'lines=' + Show(U2));

    var U3: TArray<Integer>:= UnusedLines(Fx, ['lint', IncPath, '--db', Db, '--json']);
    FRec.Add('3 lint include: no unused hint on the inactive include line', not Has(U3, LInc), 'lines=' + Show(U3));

    var U6: TArray<Integer>:= UnusedLines(Fx, ['lint', PasPath, '--db', Db, '--json', '--no-preprocess']);
    FRec.Add('6 CONTROL --no-preprocess judges the line again', Has(U6, LIfdef), 'lines=' + Show(U6));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs18MarkerUnusedInactiveLineTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18MarkerUnusedInactiveLineTest.T1S18MarkerInactiveCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18MarkerInactiveCheck', ['fixture index built', '1 lint: no unused hint on the {$IFDEF} inactive line',
    '1 lint: no unused hint on the DECLARED inactive line', '4 CONTROL lint: the active {$ELSE} line still reports unused',
    '4 CONTROL lint: the plain active line still reports unused', '2 lint-all: no unused hint on the {$IFDEF} inactive line',
    '2 lint-all: no unused hint on the DECLARED inactive line', '5 CONTROL lint-all: the active {$ELSE} line still reports unused',
    '5 CONTROL lint-all: the plain active line still reports unused', '3 lint include: no unused hint on the inactive include line',
    '6 CONTROL --no-preprocess judges the line again']);
  TDUnitX.RegisterTestFixture(TDLT4fs18MarkerUnusedInactiveLineTest);
end.
