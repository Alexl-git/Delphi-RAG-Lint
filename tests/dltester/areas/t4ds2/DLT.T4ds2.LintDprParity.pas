unit DLT.T4ds2.LintDprParity;

/// <summary>Twin of run_lint_dpr_parity.ps1 (engine 1.20.6 Task 3): `lint &lt;file&gt;` gated its no-DB AST checks (try-except-swallowed, write-only-local, ...) to .pas/.inc while lint-all was fixed for .dpr, so the editor's per-file view of a .dpr hid the AST findings. A1 the per-file `lint X.dpr --json` finding set (rule@line) equals lint-all's for that file; A2 control: the AST rules are in the set; A3 a live dl:ok on the write-only local suppresses the rule and leaves 0 review-marker-unused (A3b parity with the marker present); A4 a .dpk per-file stays as it was (no AST checks; lint-all does not scan .dpk).</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner's Check names). Fixtures are written into scratch folders and indexed into SCRATCH DBs; every engine call is a SPAWNED engine with --rules-dir = the tree's rules folder. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_dpr_parity.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2LintDprParityTest = class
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
    procedure T1ParityCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  ID_A1 = 'A1  per-file .dpr finding set equals lint-all';
  ID_A2 = 'A2  CONTROL: AST rules present (try-except-swallowed, write-only-local)';
  ID_A3 = 'A3  live dl:ok -> write-only-local suppressed, 0 review-marker-unused (per-file)';
  ID_A3B = 'A3b PARITY with the marker present';
  ID_A4 = 'A4  .dpk per-file: no AST findings (unchanged; lint-all does not scan .dpk)';
  TEMPLATE = 'program PDprParity;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils;'#10'procedure BareOne;'#10'begin'#10'  try'#10'    Writeln(''a'');'#10 +
    '  except'#10'    Writeln(''b'');'#10'  end;'#10'end;'#10'procedure Swallow;'#10'begin'#10'  try'#10'    Writeln(''a'');'#10'  except'#10'    on E: Exception do'#10 +
    '  end;'#10'end;'#10'procedure WriteOnly;'#10'var'#10'  X: Integer;@@MARK@@'#10'begin'#10'  X := 1;'#10'end;'#10'begin'#10'  BareOne;'#10'  Swallow;'#10 +
    '  WriteOnly;'#10'end.'#10;
  ENABLE = 'review-marker-unused,review-marker-stale';

type
  /// <summary>The two finding sets of one fixture: per-file lint and lint-all, each as a sorted 'rule@line' list.</summary>
  TSets = record
    PerFile: TArray<string>;
    All: TArray<string>;
  end;

/// <summary>The runner's Sets: findings as sorted 'rule@line' items.</summary>
function SetOf(const pFinds: TArray<TTwinFind>): TArray<string>;
begin
  var L: TStringList:= TStringList.Create;
  try
    for var F: TTwinFind in pFinds do
      L.Add(F.Rule + '@' + IntToStr(F.Line));
    L.CaseSensitive:= True;
    L.Sort;
    Result:= L.ToStringArray;
  finally
    L.Free;
  end;
end;

/// <summary>Whether any item of a set starts with a prefix.</summary>
function AnyStarts(const pSet: TArray<string>; const pPrefix: string): Boolean;
begin
  Result:= False;
  for var S: string in pSet do
    if S.StartsWith(pPrefix) then
      Exit(True);
end;

/// <summary>The runner's Run: one .dpr fixture indexed into a scratch DB, per-file lint and lint-all.</summary>
function RunFixture(pFx: TC4Fx; const pName, pMark, pRules: string): TSets;
begin
  var Dir: string:= pFx.P(pName);
  pFx.Put(pName + '\PDprParity.dpr', TEMPLATE.Replace('@@MARK@@', pMark));
  var Db: string:= pFx.P(pName + '\x.sqlite');
  TT3.Go(pFx, ['index', Dir, '--db', Db]);
  Result.PerFile:= SetOf(TT3.Finds(pFx, ['lint', Dir + '\PDprParity.dpr', '--db', Db, '--rules-dir', pRules, '--enable', ENABLE]));
  Result.All:= SetOf(TT3.Finds(pFx, ['lint-all', '--db', Db, '--rules-dir', pRules, '--enable', ENABLE]));
end;

function Joined(const pSet: TArray<string>): string;
begin
  Result:= string.Join(', ', pSet);
end;

procedure TDLT4ds2LintDprParityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2dprparity');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    var Plain: TSets:= RunFixture(Fx, 'plain', '', Rules);
    FRec.Add(ID_A1, Joined(Plain.PerFile) = Joined(Plain.All), 'per-file: ' + Joined(Plain.PerFile) + ' | lint-all: ' + Joined(Plain.All));
    FRec.Add(ID_A2, AnyStarts(Plain.All, 'try-except-swallowed@') and AnyStarts(Plain.All, 'write-only-local@') and
      AnyStarts(Plain.PerFile, 'try-except-swallowed@'), 'lint-all: ' + Joined(Plain.All));
    var Marked: TSets:= RunFixture(Fx, 'marked', ' // dl:ok write-only-local -- fixture: deliberate', Rules);
    FRec.Add(ID_A3, not AnyStarts(Marked.PerFile, 'write-only-local@') and not AnyStarts(Marked.PerFile, 'review-marker-unused@'), 'per-file: ' + Joined(Marked.PerFile));
    FRec.Add(ID_A3B, Joined(Marked.PerFile) = Joined(Marked.All), 'per-file: ' + Joined(Marked.PerFile) + ' | lint-all: ' + Joined(Marked.All));
    // A4: .dpk per-file stays as it was (no AST checks); lint-all never scans .dpk
    Fx.Put('dpk\PDpk.dpk', TEMPLATE.Replace('@@MARK@@', '').Replace('program PDprParity;', 'package PDpk;'));
    var Ids: TArray<string>:= SetOf(TT3.Finds(Fx, ['lint', Fx.P('dpk\PDpk.dpk'), '--rules-dir', Rules]));
    FRec.Add(ID_A4, not AnyStarts(Ids, 'try-except-swallowed@') and not AnyStarts(Ids, 'write-only-local@'), Joined(Ids));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds2LintDprParityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2LintDprParityTest.T1ParityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ParityCheck', [ID_A1, ID_A2, ID_A3, ID_A3B, ID_A4]);
  TDUnitX.RegisterTestFixture(TDLT4ds2LintDprParityTest);

end.
