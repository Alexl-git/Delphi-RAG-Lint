unit DLT.V240castfn24.HomonymCast;

/// <summary>2.4 lane CASTFN24: unsafe-typecast-without-is is silent on `TButton(Sender)` with a project index AND the
/// platform library, while it fires on `TCheckListBox(Sender)` in the same routine.</summary>
/// <remarks>Root cause (DESIGN.md beside this unit): the store path (DRagLint.Lint.RefTypeRules) types the cast
/// target by bare name; a project miss falls to LibraryFacts, which merges EVERY library class of that name. The
/// platform library holds four TButton classes (Vcl.StdCtrls, FMX.StdCtrls and two WinRT XAML units), so the merged
/// facts are a homonym and TRefTypeScan.CheckCast declines before CheckUnsafeCast runs. The unit's uses clause (and
/// the written qualifier of `Vcl.StdCtrls.TButton`) already names the one class Delphi binds.
/// Two fixture units are written and indexed with the platform library (read only), then one lint-all and one
/// `lint &lt;file&gt;` run with `--rule unsafe-typecast-without-is`. Each marker `{Cn}` names a line:
/// C1 bare homonym and C2 unit-qualified homonym must fire (RED on base v2.3.0 1cf002f6a: silent);
/// C3 the same cast under `if Sender is TButton` (its own unit: guards are file-scoped) stays silent;
/// C4 a library class with ONE declaration (TCheckListBox) fires -- GREEN on base, the positive control that proves the
/// path runs with this library; C5 a same-unit *Access cracker stays silent and C6 a plain local class fires (the
/// CASTCRACK23 cases INT23F dropped: they need a store AND a library, which this area supplies).
/// Library DB: DLTESTER_LIBRARY_DB, else the machine library path. Category v240castfn24.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework, DLT.Engine;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be built.</summary>
  ECastFn24Setup = class(Exception);

  /// <summary>unsafe-typecast-without-is on library homonym cast targets, with a store and the platform library.</summary>
  [TestFixture]
  [Category('v240castfn24')]
  TDLV240Castfn24HomonymCast = class
  strict private
    FWork      : string;
    FSrc       : string;
    FDb        : string;
    FSetupError: string;
    FAllOut    : string;
    FFileOut   : string;
    FAlwaysOut : string;
    function Engine(const pArgs: array of string): TDLRunResult;
  public
    /// <summary>Writes and indexes the two fixture units, then runs lint-all and lint &lt;file&gt; once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Whether the rule reports the line carrying one marker, in one scope.</summary>
    /// <param name="pScope">all = lint-all; file = lint &lt;file&gt; on the marker's unit.</param>
    /// <param name="pMarker">C1..C6.</param>
    /// <param name="pFires">'fire' = exactly that line is reported; 'silent' = it is not.</param>
    [Test]
    [TestCase('C1 TButton(Sender), homonym, lint-all', 'all,C1,fire')]
    [TestCase('C1 TButton(Sender), homonym, file', 'file,C1,fire')]
    [TestCase('C2 Vcl.StdCtrls.TButton(Sender), lint-all', 'all,C2,fire')]
    [TestCase('C2 Vcl.StdCtrls.TButton(Sender), file', 'file,C2,fire')]
    [TestCase('C3 guarded by Sender is TButton, lint-all', 'all,C3,silent')]
    [TestCase('C3 guarded by Sender is TButton, file', 'file,C3,silent')]
    [TestCase('C4 TCheckListBox(Sender), one library class, lint-all', 'all,C4,fire')]
    [TestCase('C4 TCheckListBox(Sender), one library class, file', 'file,C4,fire')]
    [TestCase('C5 own-unit *Access cracker, lint-all', 'all,C5,silent')]
    [TestCase('C6 plain local class, lint-all', 'all,C6,fire')]
    [TestCase('C7 B: TButton; B is TButton, is-always-true (option A: sibling rule), lint-all', 'all,C7,fire')]
    procedure MarkerVerdict(const pScope, pMarker, pFires: string);
    /// <summary>The run is not vacuous: lint-all reports at least the two base-GREEN lines (C4, C6).</summary>
    [Test] procedure LintAllIsNotEmpty;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  DLT.WorkDir;

const
  LIBRARY_DB_DEFAULT = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@d526 -- REVIEWED 2026-12-22 v240 CASTFN24: the platform library DB lives at this fixed machine path (DLTESTER_LIBRARY_DB overrides); read only
  MSG_LEN = 900;
  RULE = 'unsafe-typecast-without-is';
  UNIT_U = 'CastFnU.pas';
  UNIT_G = 'CastFnG.pas';
  UNIT_A = 'CastFnA.pas';
  RULE_ALWAYS = 'is-always-true';
  TEXT_U =
    'unit CastFnU;'#10#10'interface'#10#10'uses'#10'  Vcl.StdCtrls, Vcl.CheckLst;'#10#10 +
    'type'#10'  TFnAccess = class(TEdit);'#10'  TFnPlain = class(TEdit);'#10#10 +
    'procedure Casts(Sender: TObject);'#10#10'implementation'#10#10 +
    'procedure Casts(Sender: TObject);'#10'begin'#10 +
    '  TButton(Sender).Caption:= ''a''; {C1}'#10 +
    '  Vcl.StdCtrls.TButton(Sender).Caption:= ''b''; {C2}'#10 +
    '  TCheckListBox(Sender).Sorted:= True; {C4}'#10 +
    '  TFnAccess(Sender).SelLength:= 1; {C5}'#10 +
    '  TFnPlain(Sender).Text:= ''d''; {C6}'#10 +
    'end;'#10#10'end.'#10;
  TEXT_G =
    'unit CastFnG;'#10#10'interface'#10#10'uses'#10'  Vcl.StdCtrls;'#10#10 +
    'procedure Guarded(Sender: TObject);'#10#10'implementation'#10#10 +
    'procedure Guarded(Sender: TObject);'#10'begin'#10 +
    '  if Sender is TButton then'#10 +
    '    TButton(Sender).Caption:= ''c''; {C3}'#10 +
    'end;'#10#10'end.'#10;
  { C7: owner ruling A (PLAN-240-FP section 7) -- every rule sharing the type-name facts resolves the homonym per site. }
  TEXT_A =
    'unit CastFnA;'#10#10'interface'#10#10'uses'#10'  Vcl.StdCtrls;'#10#10 +
    'procedure Always(B: TButton);'#10#10'implementation'#10#10 +
    'procedure Always(B: TButton);'#10'begin'#10 +
    '  if B is TButton then B.Caption:= ''e''; {C7}'#10 +
    'end;'#10#10'end.'#10;

function LibraryDb: string;
begin
  Result:= GetEnvironmentVariable('DLTESTER_LIBRARY_DB');
  if Result = '' then
  begin
    Result:= LIBRARY_DB_DEFAULT;
  end;
end;

{ The unit a marker lives in: C3 is the guarded unit, every other marker the cast unit. }
function UnitOf(const pMarker: string): string;
begin
  if SameText(pMarker, 'C7') then
  begin
    Exit(UNIT_A);
  end;
  Result:= if SameText(pMarker, 'C3') then UNIT_G else UNIT_U;
end;

// The 1-based line of pText that carries the brace marker pMarker (C1 -> the text "{C1}"); 0 when absent.
function MarkerLine(const pText, pMarker: string): Integer;
begin
  Result:= 0;
  var Lines: TArray<string>:= pText.Replace(#13, '').Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
  begin
    if Lines[I].Contains('{' + pMarker + '}') then
    begin
      Exit(I + 1);
    end;
  end;
end;

{ The start_line of every pRule finding of pJson (a lint --json array) in the file named pUnitFile. }
function LinesOf(const pJson, pUnitFile: string; const pRule: string = RULE): TArray<Integer>;
begin
  Result:= nil;
  var At: Integer:= pJson.IndexOf('[');
  if At < 0 then
  begin
    raise ECastFn24Setup.Create('no JSON array: ' + Copy(pJson, 1, MSG_LEN));
  end;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(pJson.Substring(At));
  var Arr: TJSONArray:= Root as TJSONArray;
  try
    for var V: TJSONValue in Arr do
    begin
      if SameText(V.GetValue<string>('rule'), pRule) and SameText(TPath.GetFileName(V.GetValue<string>('file_path')), pUnitFile) then
      begin
        Result:= Result + [V.GetValue<Integer>('start_line')];
      end;
    end;
  finally
    Root.Free;
  end;
end;

function TDLV240Castfn24HomonymCast.Engine(const pArgs: array of string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, FWork);
end;

procedure TDLV240Castfn24HomonymCast.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v240castfn24');
  try
    if not TFile.Exists(LibraryDb) then
    begin
      raise ECastFn24Setup.Create('no library DB ' + LibraryDb);
    end;
    FSrc:= TPath.Combine(FWork, 'src');
    TDirectory.CreateDirectory(FSrc);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FSrc, UNIT_U), TEXT_U);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FSrc, UNIT_G), TEXT_G);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FSrc, UNIT_A), TEXT_A);
    FDb:= TPath.Combine(FWork, 'castfn24.sqlite');
    var Run: TDLRunResult:= Engine(['index', FSrc, '--db', FDb, '--library-db', LibraryDb, '--quiet']);
    if not TFile.Exists(FDb) then
    begin
      raise ECastFn24Setup.Create('index made no db: ' + Copy(Run.StdOut + Run.StdErr, 1, MSG_LEN));
    end;
    FAllOut := Engine(['lint-all', '--db', FDb, '--library-db', LibraryDb, '--rule', RULE, '--json']).StdOut;
    FAlwaysOut:= Engine(['lint-all', '--db', FDb, '--library-db', LibraryDb, '--rule', RULE_ALWAYS, '--json']).StdOut;
    { lint <file> takes ONE path: the cast unit here; the guarded unit is asked in MarkerVerdict. }
    FFileOut:= Engine(['lint', TPath.Combine(FSrc, UNIT_U), '--db', FDb, '--library-db', LibraryDb, '--rule', RULE, '--json']).StdOut;
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-22 v240 CASTFN24: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV240Castfn24HomonymCast.TearDownFixture;
begin
  if not FWork.IsEmpty then
  begin
    TDLWorkDir.Drop(FWork);
  end;
end;

procedure TDLV240Castfn24HomonymCast.MarkerVerdict(const pScope, pMarker, pFires: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  var UnitFile: string:= UnitOf(pMarker);
  var Text: string:= TEXT_U;
  if SameText(UnitFile, UNIT_G) then
  begin
    Text:= TEXT_G;
  end
  else if SameText(UnitFile, UNIT_A) then
  begin
    Text:= TEXT_A;
  end;
  var Line: Integer:= MarkerLine(Text, pMarker);
  Assert.IsTrue(Line > 0, 'marker ' + pMarker + ' not in the fixture');
  var Json: string:= FAllOut;
  var FileScope: Boolean:= SameText(pScope, 'file');
  if FileScope and SameText(UnitFile, UNIT_U) then
  begin
    Json:= FFileOut;
  end
  else if FileScope then
  begin
    Json:= Engine(['lint', TPath.Combine(FSrc, UnitFile), '--db', FDb, '--library-db', LibraryDb, '--rule', RULE, '--json']).StdOut;
  end;
  var RuleId: string:= RULE;
  if SameText(UnitFile, UNIT_A) then
  begin
    Json:= FAlwaysOut;
    RuleId:= RULE_ALWAYS;
  end;
  var Got: TArray<Integer>:= LinesOf(Json, UnitFile, RuleId);
  var Hit: Boolean:= False;
  for var L: Integer in Got do
  begin
    if L = Line then
    begin
      Hit:= True;
    end;
  end;
  Assert.AreEqual(SameText(pFires, 'fire'), Hit, pScope + ' ' + pMarker + ' line ' + IntToStr(Line) + ' expected ' + pFires +
    '; reported lines in ' + UnitFile + ': ' + IntToStr(Length(Got)));
end;

procedure TDLV240Castfn24HomonymCast.LintAllIsNotEmpty;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsTrue(Length(LinesOf(FAllOut, UNIT_U)) >= 2, 'lint-all reported fewer than the two base-GREEN lines C4, C6');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240Castfn24HomonymCast);

end.
