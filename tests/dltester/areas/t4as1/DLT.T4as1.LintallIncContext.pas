unit DLT.T4as1.LintallIncContext;

/// <summary>Twin of run_lintall_inc_context.ps1: lint-all scans an include file (Body.inc) in the context of its includers, so the finding sits on the branch the includers compile (line 7), exactly once even with two includers, never on the branch none compiles (line 15); standalone `lint Body.inc` (no includer context) takes the other branch.</summary>
/// <remarks>Same 6 checks as the runner. Fixture tests\fixtures\inc_lint copied to scratch; the engine is SPAWNED (--project, --library-db none for the index); the banner count is read from a TEXT run (the note is dropped under --json). Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lintall_inc_context.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1LintallIncContextTest = class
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
    procedure T1IncContextCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T4as1.Common;

/// <summary>Start lines of the empty-except findings that sit in Body.inc.</summary>
function BodyLines(const pAll: TArray<TTwinFind>): TArray<Integer>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if (F.Rule = 'empty-except') and SameText(F.FileName, 'Body.inc') then
      Result:= Result + [F.Line];
end;

procedure TDLT4as1LintallIncContextTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1inc');
  try
    Fx.CopyFixture('tests\fixtures\inc_lint', 'inc_lint');
    var Proj: string:= Fx.P('inc_lint\app\LintInc.dproj');
    var Body: string:= Fx.P('inc_lint\app\Body.inc');
    var Db: string:= Fx.P('l.sqlite');
    TT4.Go(Fx, ['index', '--project', Proj, '--db', Db, '--library-db', 'none']);
    var Lines: TArray<Integer>:= BodyLines(TT4.Finds(Fx, ['lint-all', '--db', Db, '--project', Proj]));
    var Shown: string:= TT4.Show(Lines);
    FRec.Add('lint-all: Body.inc is scanned (empty-except found in it)', Length(Lines) >= 1);
    FRec.Add('lint-all: exactly ONE empty-except in Body.inc (two includers, no duplicate)', Length(Lines) = 1, 'n=' + IntToStr(Length(Lines)));
    FRec.Add('lint-all: it is on Body.inc line 7 (the HOSTON branch the includers compile)', (Length(Lines) >= 1) and (Lines[0] = 7), 'got=' + Shown);  // dl:ok magic-literal@179d -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    FRec.Add('lint-all: line 15 (the branch no includer compiles) is NOT reported', not TT4.Has(Lines, 15));  // dl:ok magic-literal@3313 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    var Txt: string:= TT4.Go(Fx, ['lint-all', '--db', Db, '--project', Proj]).Both;
    FRec.Add('lint-all: the banner counts the include file', TRegEx.IsMatch(Txt, 'scanning 4 '));
    var One: TArray<Integer>:= BodyLines(TT4.Finds(Fx, ['lint', Body, '--db', Db]));
    FRec.Add('control: standalone lint Body.inc reports line 15 (no host define)', TT4.Has(One, 15), 'got=' + TT4.Show(One));  // dl:ok magic-literal@799d -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1LintallIncContextTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1LintallIncContextTest.T1IncContextCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IncContextCheck', ['lint-all: Body.inc is scanned (empty-except found in it)', 'lint-all: exactly ONE empty-except in Body.inc (two includers, no duplicate)',
    'lint-all: it is on Body.inc line 7 (the HOSTON branch the includers compile)', 'lint-all: line 15 (the branch no includer compiles) is NOT reported',
    'lint-all: the banner counts the include file', 'control: standalone lint Body.inc reports line 15 (no host define)']);
  TDUnitX.RegisterTestFixture(TDLT4as1LintallIncContextTest);

end.
