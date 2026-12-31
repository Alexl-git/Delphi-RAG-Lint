unit DLT.T5bs1.IncludeFalsePositives;

/// <summary>Twin of tests\lint-project\cycle-edge-in-include\run_include_false_positives.ps1: an include used as a uses fragment reports no parser-error / syntax-error (index DIAG, per-file error count, lint-all and lint <file> agree) while an include used as code, or as both, keeps its errors; the verdict does not depend on the walk order; an include's types count as used by the unit that includes it (unused-unit-in-uses).</summary>
/// <remarks>20 Checks -> 20 tests. Scenario folders (with their subfolders, so the walk order is the runner's) are copied to scratch; the index output (stdout + stderr, the runner's 2&gt;&amp;1) is kept per scenario. Hermetic engine copy, library slot empty, as the runner. Spawned engine. Category t5bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_include_false_positives.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs1')]
  TDLT5bs1IncludeFalsePositivesTest = class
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
    procedure T1IncludeFalsePositivesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  IDS: array[0..19] of string = ('M4: a uses-fragment include reports no parser-error / syntax-error',
    'M4 control: a real syntax error in an include used as code still reports both rules', 'M4 control: a fragment included in a uses clause AND as code still reports both rules',
    'M4 index: the fragment progress line was printed (shape)', 'M4 index: no DIAG parse error for a uses-fragment include', 'M4 index: the fragment counts 0 errors on its progress line',
    'M4 index control: an include used as code keeps its DIAG parse error', 'M4 index control: a fragment also included as code keeps its DIAG parse error',
    'M4 lint <file>: a uses-fragment include reports no parser-error / syntax-error', 'M4 lint <file> control: an include used as code still reports both rules',
    'M4 lint <file> control: a fragment also included as code still reports both rules', 'order (shape): fragorder walks the fragment before its host',
    'order (shape): fragordboth walks the uses host before the code host', 'order: a fragment walked before its host has no DIAG parse error',
    'order: ... and counts 0 errors on its progress line', 'order control: an include walked before its CODE host keeps its DIAG parse error',
    'order: a fragment a LATER host includes as code keeps its DIAG parse error', 'order (agreement): lint-all reports that fragment too',
    'M3: UnB (references TUnRec from the include of UnA) is not flagged', 'M3 control: UnC (uses UnA, references nothing) is still flagged');

type
  /// <summary>Per-scenario state: the index output lines, the DB and the lint-all findings.</summary>
  TScen = record
    Lines: TArray<string>;
    Db: string;
    Finds: TArray<TTwinFind>;
  end;

/// <summary>Copies a scenario, indexes it (stdout + stderr lines kept) and runs lint-all with the library slot empty.</summary>
function Scenario(pFx: TC4Fx; const pName: string; const pExtra: array of string): TScen;
begin
  pFx.CopyFixture('tests\lint-project\cycle-edge-in-include\' + pName, pName);
  Result.Db:= pFx.P(pName + '.sqlite');
  Result.Lines:= TT3.Go(pFx, ['index', pFx.P(pName), '--db', Result.Db], True).Both.Replace(#13#10, #10).Split([#10]);
  var A: TArray<string>:= ['lint-all', '--db', Result.Db, '--library-db', 'none'];
  for var S: string in pExtra do
    A:= A + [S];
  Result.Finds:= TT3.Finds(pFx, A, True);
end;

/// <summary>Number of parser-error / syntax-error findings in a leaf file (any file when pLeaf is empty).</summary>
function ParseErrs(const pSet: TArray<TTwinFind>; const pLeaf: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pSet do
    if ((F.Rule = 'parser-error') or (F.Rule = 'syntax-error')) and ((pLeaf = '') or (F.FileName = pLeaf)) then
      Inc(Result);
end;

/// <summary>Number of index lines with DIAG:, the include name and "parse error".</summary>
function IndexDiag(const pScen: TScen; const pInc: string): Integer;
begin
  Result:= 0;
  for var L: string in pScen.Lines do
    if L.Contains('DIAG:') and L.Contains(pInc) and L.Contains('parse error') then
      Inc(Result);
end;

/// <summary>Number of index lines that show the parse error of an include which units read as code.</summary>
/// <remarks>Since extractor 2.14.0 such an include is a part of its units: the index run names its error on an INCLUDE: line and counts it in
/// include-parts=, no longer as DIAG: in parse-errors=. The includes here are really broken, and the units that read them show no error, so the
/// line must say that it is not known, not that it is no error (2.15). The check ids keep their older wording (PARITY.tsv). An include of a uses clause gets
/// neither line; lint still reports the error (checks 02, 03, 10, 11, 18).</remarks>
function IncludeNote(const pScen: TScen; const pInc: string): Integer;
begin
  Result:= 0;
  for var L: string in pScen.Lines do
    if L.Contains('INCLUDE:') and L.Contains(pInc) and L.Contains('parse error') and L.Contains('is not known') and not L.Contains('no error') then
      Inc(Result);
end;

/// <summary>Index of the first line holding "leaf ->" (-1 when none).</summary>
function ProgressAt(const pScen: TScen; const pLeaf: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pScen.Lines) do
    if pScen.Lines[I].Contains(pLeaf + ' ->') then
      Exit(I);
end;

/// <summary>Parse-error findings of `lint <include>` on a scenario DB.</summary>
function FileLintErrors(pFx: TC4Fx; const pScen: TScen; const pName, pInc: string): Integer;
begin
  Result:= ParseErrs(TT3.Finds(pFx, ['lint', pFx.P(pName + '\' + pInc), '--db', pScen.Db], True), '');
end;

procedure TDLT5bs1IncludeFalsePositivesTest.SetupFixture;
const
  ONE_PLACE = 1; { 2.12: parser-error and syntax-error name one place once, syntax-error stands }
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs1incfp');
  try
    var F0: TScen:= Scenario(Fx, 'frag', ['--enable', 'parser-error,syntax-error']);
    FRec.Add(IDS[0], ParseErrs(F0.Finds, '') = 0, IntToStr(ParseErrs(F0.Finds, '')));
    var F1: TScen:= Scenario(Fx, 'fragcode', []);
    FRec.Add(IDS[1], ParseErrs(F1.Finds, 'FragBroken.inc') = ONE_PLACE, IntToStr(ParseErrs(F1.Finds, 'FragBroken.inc')));
    var F2: TScen:= Scenario(Fx, 'fragboth', []);
    FRec.Add(IDS[2], ParseErrs(F2.Finds, 'FragBothUses.inc') = ONE_PLACE, IntToStr(ParseErrs(F2.Finds, 'FragBothUses.inc')));
    var Prog: string:= '';
    var ProgN: Integer:= 0;
    for var L: string in F0.Lines do
      if L.Contains('FragUses.inc ->') then
      begin
        Inc(ProgN);
        Prog:= L;
      end;
    FRec.Add(IDS[3], ProgN = 1, IntToStr(ProgN));
    FRec.Add(IDS[4], IndexDiag(F0, 'FragUses.inc') + IncludeNote(F0, 'FragUses.inc') = 0, IntToStr(IndexDiag(F0, 'FragUses.inc') + IncludeNote(F0, 'FragUses.inc')));
    FRec.Add(IDS[5], (ProgN = 1) and Prog.Contains(', 0 errors'), Prog);
    FRec.Add(IDS[6], IncludeNote(F1, 'FragBroken.inc') = 1, IntToStr(IncludeNote(F1, 'FragBroken.inc')));
    FRec.Add(IDS[7], IncludeNote(F2, 'FragBothUses.inc') = 1, IntToStr(IncludeNote(F2, 'FragBothUses.inc')));
    FRec.Add(IDS[8], FileLintErrors(Fx, F0, 'frag', 'FragUses.inc') = 0);
    FRec.Add(IDS[9], FileLintErrors(Fx, F1, 'fragcode', 'FragBroken.inc') = ONE_PLACE);
    FRec.Add(IDS[10], FileLintErrors(Fx, F2, 'fragboth', 'FragBothUses.inc') = ONE_PLACE);
    var Ord1: TScen:= Scenario(Fx, 'fragorder', []);
    var OrdC: TScen:= Scenario(Fx, 'fragordcode', []);
    var Fob: TScen:= Scenario(Fx, 'fragordboth', ['--enable', 'parser-error,syntax-error']);
    FRec.Add(IDS[11], (ProgressAt(Ord1, 'OrdHost.pas') >= 0) and (ProgressAt(Ord1, 'OrdUses.inc') >= 0));
    FRec.Add(IDS[12], (ProgressAt(Fob, 'AOrdBothUses.pas') >= 0) and (ProgressAt(Fob, 'AOrdBothUses.pas') < ProgressAt(Fob, 'COrdBothCode.pas')));
    FRec.Add(IDS[13], IndexDiag(Ord1, 'OrdUses.inc') + IncludeNote(Ord1, 'OrdUses.inc') = 0, IntToStr(IndexDiag(Ord1, 'OrdUses.inc') + IncludeNote(Ord1, 'OrdUses.inc')));
    var Op: string:= '';
    var OpN: Integer:= 0;
    for var L: string in Ord1.Lines do
      if L.Contains('OrdUses.inc ->') then
      begin
        Inc(OpN);
        Op:= L;
      end;
    FRec.Add(IDS[14], (OpN = 1) and Op.Contains(', 0 errors'), Op);
    FRec.Add(IDS[15], IncludeNote(OrdC, 'OrdBroken.inc') = 1, IntToStr(IncludeNote(OrdC, 'OrdBroken.inc')));
    FRec.Add(IDS[16], IncludeNote(Fob, 'BOrdBoth.inc') = 1, IntToStr(IncludeNote(Fob, 'BOrdBoth.inc')));
    FRec.Add(IDS[17], ParseErrs(Fob.Finds, 'BOrdBoth.inc') = ONE_PLACE, IntToStr(ParseErrs(Fob.Finds, 'BOrdBoth.inc')));
    var Un: TScen:= Scenario(Fx, 'unusedinc', ['--rule', 'unused-unit-in-uses']);
    var UnB: Integer:= 0;
    var UnC: Integer:= 0;
    for var F: TTwinFind in TT5.OfRule(Un.Finds, 'unused-unit-in-uses') do
    begin
      if F.FileName = 'UnB.pas' then
        Inc(UnB);
      if F.FileName = 'UnC.pas' then
        Inc(UnC);
    end;
    FRec.Add(IDS[18], UnB = 0);
    FRec.Add(IDS[19], UnC = 1, IntToStr(Length(TT5.OfRule(Un.Finds, 'unused-unit-in-uses'))) + ' finding(s)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs1IncludeFalsePositivesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs1IncludeFalsePositivesTest.T1IncludeFalsePositivesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IncludeFalsePositivesCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT5bs1IncludeFalsePositivesTest);

end.
