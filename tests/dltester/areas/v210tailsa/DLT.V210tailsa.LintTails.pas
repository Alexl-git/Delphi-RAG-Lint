unit DLT.V210tailsa.LintTails;

/// <summary>2.1 lint false-positive tails (lane TAILS21A): each rule keeps firing on its true case (positive control)
/// and is silent on the shape that was reported wrongly.</summary>
/// <remarks>Category v210tailsa. Every case writes its fixture into its own folder, indexes it and removes it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Lint tails of the 2.1 wave: create-inside-try, empty-loop-body, missing/redundant-begin-end,
  /// concat-in-loop, object-leak and doc-drift.</summary>
  [TestFixture]
  [Category('v210tailsa')]
  TDLV210TailsATest = class
  public
    /// <summary>create-inside-try is silent when the variable is set to nil before the try and the finally uses
    /// Free; it still fires without the nil and when the finally calls Destroy.</summary>
    [Test] procedure CreateInsideTryNilBeforeTry;
    /// <summary>empty-loop-body is silent on `repeat until not Drain(False)` (the work is in the condition); it
    /// still fires on `repeat until GDone` and `while not GDone do ;`.</summary>
    [Test] procedure EmptyLoopBodyDrainingRepeat;
    /// <summary>With missing-begin-end switched on, redundant-begin-end is silent (the two ask for opposite
    /// styles); without it redundant-begin-end still fires, and missing-begin-end fires on a bare body.</summary>
    [Test] procedure BeginEndPairDoesNotFlip;
    /// <summary>concat-in-loop is silent on a string declared inline in the loop body (fresh each pass); it still
    /// fires on a real accumulation.</summary>
    [Test] procedure ConcatInLoopFreshInlineVar;
    /// <summary>object-leak is silent on TButton.Create(Self) when no index declares TButton; it still fires on an
    /// unowned TStringList and on a project class (not a component) created with Self.</summary>
    [Test] procedure ObjectLeakOwnerSelfUnknownType;
    /// <summary>doc-drift accepts an exception raised through a factory function's result; a cref naming another
    /// class still fires.</summary>
    [Test] procedure DocDriftRaiseThroughFactory;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Engine;
const
  { fixture line numbers the assertions name }
  CIT_NIL_FIRST    = 18; { X:= nil; try X:= TStringList.Create ... X.Free }
  CIT_NO_NIL       = 29; { no nil before the try }
  CIT_DESTROY      = 41; { nil before the try, but X.Destroy in the finally }
  ELB_DRAIN        = 21; { repeat until not Drain(False) }
  ELB_SPIN         = 26; { repeat until GDone }
  ELB_STRAY        = 31; { while not GDone do ; }
  BE_BODY          = 12; { the one-statement body of the if }
  CIL_INLINE       = 16; { var Line:= '<'; Line:= Line + S }
  CIL_INLINE_TYPED = 26; { var Line: string:= '<'; Line:= Line + S }
  CIL_ACCUMULATE   = 36; { All:= All + S across passes }
  OLK_OWNED        = 30; { TButton.Create(Self) }
  OLK_UNOWNED      = 37; { TStringList.Create }
  OLK_HELPER       = 44; { TTailHelper.Create(Self), TTailHelper is a TObject }
  DRIFT_FACTORY    = 13; { cref ETailRefusal, raise RefusalOf(..) }
  DRIFT_OTHER      = 18; { cref ETailOther, raise RefusalOf(..) }
function FixtureCit: TArray<string>;
begin
  Result:= [
    'unit TailCit;',
    '',
    'interface',
    '',
    'procedure NilBeforeTry;',
    'procedure NoNilBeforeTry;',
    'procedure NilBeforeTryDestroy;',
    '',
    'implementation',
    '',
    'uses System.Classes;',
    '',
    'procedure NilBeforeTry;',
    'var L: TStringList;',
    'begin',
    '  L := nil;',
    '  try',
    '    L := TStringList.Create;',
    '    L.Add(''x'');',
    '  finally',
    '    L.Free;',
    '  end;',
    'end;',
    '',
    'procedure NoNilBeforeTry;',
    'var L: TStringList;',
    'begin',
    '  try',
    '    L := TStringList.Create;',
    '    L.Add(''x'');',
    '  finally',
    '    L.Free;',
    '  end;',
    'end;',
    '',
    'procedure NilBeforeTryDestroy;',
    'var L: TStringList;',
    'begin',
    '  L := nil;',
    '  try',
    '    L := TStringList.Create;',
    '    L.Add(''x'');',
    '  finally',
    '    L.Destroy;',
    '  end;',
    'end;',
    '',
    'end.'];
end;

function FixtureElb: TArray<string>;
begin
  Result:= [
    'unit TailElb;',
    '',
    'interface',
    '',
    'function Drain(AWait: Boolean): Boolean;',
    'procedure Draining;',
    'procedure SpinOnFlag;',
    'procedure StraySemicolon;',
    '',
    'var GDone: Boolean;',
    '',
    'implementation',
    '',
    'function Drain(AWait: Boolean): Boolean;',
    'begin',
    '  Result := AWait;',
    'end;',
    '',
    'procedure Draining;',
    'begin',
    '  repeat until not Drain(False);',
    'end;',
    '',
    'procedure SpinOnFlag;',
    'begin',
    '  repeat until GDone;',
    'end;',
    '',
    'procedure StraySemicolon;',
    'begin',
    '  while not GDone do ;',
    'end;',
    '',
    'end.'];
end;

function FixtureCil: TArray<string>;
begin
  Result:= [
    'unit TailCil;',
    '',
    'interface',
    '',
    'procedure FreshInlineVar(AList: TArray<string>);',
    'procedure FreshInlineTyped(AList: TArray<string>);',
    'procedure Accumulates(AList: TArray<string>);',
    '',
    'implementation',
    '',
    'procedure FreshInlineVar(AList: TArray<string>);',
    'begin',
    '  for var S in AList do',
    '  begin',
    '    var Line := ''<'';',
    '    Line := Line + S;',
    '    Writeln(Line);',
    '  end;',
    'end;',
    '',
    'procedure FreshInlineTyped(AList: TArray<string>);',
    'begin',
    '  for var S in AList do',
    '  begin',
    '    var Line: string := ''<'';',
    '    Line := Line + S;',
    '    Writeln(Line);',
    '  end;',
    'end;',
    '',
    'procedure Accumulates(AList: TArray<string>);',
    'var All: string;',
    'begin',
    '  All := '''';',
    '  for var S in AList do',
    '    All := All + S;',
    '  Writeln(All);',
    'end;',
    '',
    'end.'];
end;

function FixtureOlk: TArray<string>;
begin
  Result:= [
    'unit TailOlk;',
    '',
    'interface',
    '',
    'uses System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls;',
    '',
    'type',
    '  TTailHelper = class',
    '  public',
    '    constructor Create(AOwner: TObject);',
    '  end;',
    '',
    '  TTailForm = class(TForm)',
    '  public',
    '    procedure MakeOwned;',
    '    procedure MakeUnowned;',
    '    procedure MakeHelper;',
    '  end;',
    '',
    'implementation',
    '',
    'constructor TTailHelper.Create(AOwner: TObject);',
    'begin',
    '  inherited Create;',
    'end;',
    '',
    'procedure TTailForm.MakeOwned;',
    'var B: TButton;',
    'begin',
    '  B := TButton.Create(Self);',
    '  B.Parent := Self;',
    'end;',
    '',
    'procedure TTailForm.MakeUnowned;',
    'var L: TStringList;',
    'begin',
    '  L := TStringList.Create;',
    '  L.Add(''x'');',
    'end;',
    '',
    'procedure TTailForm.MakeHelper;',
    'var H: TTailHelper;',
    'begin',
    '  H := TTailHelper.Create(Self);',
    '  H.ClassName;',
    'end;',
    '',
    'end.'];
end;

function FixtureBe: TArray<string>;
begin
  Result:= [
    'unit TailBe;',
    '',
    'interface',
    '',
    'procedure Pick(A: Boolean; var B: Integer);',
    '',
    'implementation',
    '',
    'procedure Pick(A: Boolean; var B: Integer);',
    'begin',
    '  if A then',
    '    B := 1;',
    'end;',
    '',
    'end.'];
end;

function FixtureBe2: TArray<string>;
begin
  Result:= [
    'unit TailBe2;',
    '',
    'interface',
    '',
    'procedure Pick(A: Boolean; var B: Integer);',
    '',
    'implementation',
    '',
    'procedure Pick(A: Boolean; var B: Integer);',
    'begin',
    '  if A then',
    '  begin',
    '    B := 1;',
    '  end;',
    'end;',
    '',
    'end.'];
end;

function FixtureDrift: TArray<string>;
begin
  Result:= [
    'unit TailDrift;',
    '',
    'interface',
    '',
    'uses System.SysUtils;',
    '',
    'type',
    '  /// <summary>Raised for a refused write.</summary>',
    '  ETailRefusal = class(Exception);',
    '  /// <summary>Raised for anything else.</summary>',
    '  ETailOther = class(Exception);',
    '',
    '/// <summary>Writes the value.</summary>',
    '/// <param name="ACode">The code.</param>',
    '/// <exception cref="ETailRefusal">Raised when ACode is negative.</exception>',
    'procedure WriteThroughFactory(ACode: Integer);',
    '',
    '/// <summary>Writes the value too.</summary>',
    '/// <param name="ACode">The code.</param>',
    '/// <exception cref="ETailOther">Raised when ACode is negative.</exception>',
    'procedure WrongCref(ACode: Integer);',
    '',
    'implementation',
    '',
    'function RefusalOf(ACode: Integer): ETailRefusal;',
    'begin',
    '  Result := ETailRefusal.CreateFmt(''refused %d'', [ACode]);',
    'end;',
    '',
    'procedure WriteThroughFactory(ACode: Integer);',
    'begin',
    '  if ACode < 0 then',
    '    raise RefusalOf(ACode);',
    'end;',
    '',
    'procedure WrongCref(ACode: Integer);',
    'begin',
    '  if ACode < 0 then',
    '    raise RefusalOf(ACode);',
    'end;',
    '',
    'end.'];
end;

/// <summary>Writes pLines as pUnit.pas in a fresh folder, indexes it and runs `lint` (or `lint-all` when pAll) with
/// pExtra; returns the combined output.</summary>
function LintFixture(const pUnit: string; const pLines: TArray<string>; const pExtra: TArray<string>;
  pAll: Boolean = False): string;
begin
  var LDir: string:= TDLWorkDir.New('v210tailsa');
  try
    var LFile: string:= TPath.Combine(LDir, pUnit + '.pas');
    var LDb: string:= TPath.Combine(LDir, 'fx.sqlite');
    TFile.WriteAllText(LFile, string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
    TFile.WriteAllText(TPath.Combine(LDir, 'drag-lint-lint.json'), '{"params":{"missing-begin-end":{"bodies":"all"}}}', TEncoding.ASCII); { the bodies are simple }
    var LIndex: TDLRunResult:= TDLEngine.Run(['index', LDir, '--db', LDb], LDir);
    Assert.AreEqual(0, LIndex.ExitCode, 'index: ' + LIndex.Both);
    var LArgs: TArray<string>:= ['lint', LFile, '--db', LDb];
    if pAll then
      LArgs:= ['lint-all', '--db', LDb];
    Result:= TDLEngine.Run(LArgs + pExtra, LDir).Both;
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

/// <summary>True when pOut holds a finding of pRule at pUnit.pas line pLine.</summary>
function Has(const pOut, pUnit: string; pLine: Integer; const pRule: string): Boolean;
begin
  Result:= False;
  for var LLine: string in pOut.Split([#10]) do
    if LLine.Contains(pUnit + '.pas:' + IntToStr(pLine) + ':') and LLine.Contains(' ' + pRule + ':') then Exit(True);
end;

procedure TDLV210TailsATest.CreateInsideTryNilBeforeTry;
begin
  var LOut: string:= LintFixture('TailCit', FixtureCit, ['--rule', 'create-inside-try']);
  Assert.IsFalse(Has(LOut, 'TailCit', CIT_NIL_FIRST, 'create-inside-try'), 'nil before the try, Free in the finally: silent: ' + LOut);
  Assert.IsTrue(Has(LOut, 'TailCit', CIT_NO_NIL, 'create-inside-try'), 'positive control, no nil before the try: ' + LOut);
  Assert.IsTrue(Has(LOut, 'TailCit', CIT_DESTROY, 'create-inside-try'), 'positive control, Destroy on nil faults: ' + LOut);
end;

procedure TDLV210TailsATest.EmptyLoopBodyDrainingRepeat;
begin
  var LOut: string:= LintFixture('TailElb', FixtureElb, ['--rule', 'empty-loop-body']);
  Assert.IsFalse(Has(LOut, 'TailElb', ELB_DRAIN, 'empty-loop-body'), 'draining repeat: silent: ' + LOut);
  Assert.IsTrue(Has(LOut, 'TailElb', ELB_SPIN, 'empty-loop-body'), 'positive control, repeat spin on a flag: ' + LOut);
  Assert.IsTrue(Has(LOut, 'TailElb', ELB_STRAY, 'empty-loop-body'), 'positive control, while ... do ;: ' + LOut);
end;

procedure TDLV210TailsATest.BeginEndPairDoesNotFlip;
begin
  var LBoth: string:= LintFixture('TailBe2', FixtureBe2, ['--enable', 'missing-begin-end,redundant-begin-end']);
  Assert.IsFalse(Has(LBoth, 'TailBe2', BE_BODY, 'redundant-begin-end'), 'missing-begin-end on: redundant-begin-end silent: ' + LBoth);
  var LAlone: string:= LintFixture('TailBe2', FixtureBe2, ['--enable', 'redundant-begin-end']);
  Assert.IsTrue(Has(LAlone, 'TailBe2', BE_BODY, 'redundant-begin-end'), 'positive control, without missing-begin-end: ' + LAlone);
  var LBare: string:= LintFixture('TailBe', FixtureBe, ['--enable', 'missing-begin-end']);
  Assert.IsTrue(Has(LBare, 'TailBe', BE_BODY, 'missing-begin-end'), 'positive control, bare body: ' + LBare);
end;

procedure TDLV210TailsATest.ConcatInLoopFreshInlineVar;
begin
  var LOut: string:= LintFixture('TailCil', FixtureCil, ['--rule', 'concat-in-loop']);
  Assert.IsFalse(Has(LOut, 'TailCil', CIL_INLINE, 'concat-in-loop'), 'var X := e in the loop body: silent: ' + LOut);
  Assert.IsFalse(Has(LOut, 'TailCil', CIL_INLINE_TYPED, 'concat-in-loop'), 'var X: T := e in the loop body: silent: ' + LOut);
  Assert.IsTrue(Has(LOut, 'TailCil', CIL_ACCUMULATE, 'concat-in-loop'), 'positive control, real accumulation: ' + LOut);
end;

procedure TDLV210TailsATest.ObjectLeakOwnerSelfUnknownType;
begin
  var LOut: string:= LintFixture('TailOlk', FixtureOlk, ['--rule', 'object-leak']);
  Assert.IsFalse(Has(LOut, 'TailOlk', OLK_OWNED, 'object-leak'), 'TButton.Create(Self), type unknown: silent: ' + LOut);
  Assert.IsTrue(Has(LOut, 'TailOlk', OLK_UNOWNED, 'object-leak'), 'positive control, unowned TStringList: ' + LOut);
  Assert.IsTrue(Has(LOut, 'TailOlk', OLK_HELPER, 'object-leak'), 'positive control, project non-component with Self: ' + LOut);
end;

procedure TDLV210TailsATest.DocDriftRaiseThroughFactory;
begin
  var LOut: string:= LintFixture('TailDrift', FixtureDrift, ['--rule', 'doc-drift'], True);
  Assert.IsFalse(Has(LOut, 'TailDrift', DRIFT_FACTORY, 'doc-drift'), 'raise RefusalOf(..) raises its result class: silent: ' + LOut);
  Assert.IsTrue(Has(LOut, 'TailDrift', DRIFT_OTHER, 'doc-drift'), 'positive control, cref of another class: ' + LOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV210TailsATest);

end.