unit DLT.T4as1.LintallNolibWarnFix165;

/// <summary>Twin of run_lintall_nolibrary_warning.ps1 (FIX165 item 3): lint-all with no platform library says "no platform library for this run" on stderr in EVERY output mode (plain, --quiet, --json, --json --quiet); --library-db none stays silent; the line names the rule that still fires on an unknown ancestry (v169).</summary>
/// <remarks>Same 8 checks as the runner (index + 4 warnings + the control). The engine is the HERMETIC copy (no drag-lint.json) and SPAWNED; the fixture is the runner's one-unit uA.pas. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lintall_nolibrary_warning.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1LintallNolibWarnFix165Test = class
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
    procedure T1NolibFix165Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T4as1.Common;

/// <summary>How many stderr/stdout lines of `lint-all --db` plus extras carry the warning.</summary>
function Warnings(pFx: TC4Fx; const pDb: string; const pExtra: array of string): Integer;
begin
  var A: TArray<string>:= ['lint-all', '--db', pDb];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= TRegEx.Matches(TT4.Go(pFx, A, True).Both, 'no platform library for this run').Count;
end;

procedure TDLT4as1LintallNolibWarnFix165Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1nolibwarn');
  try
    Fx.Put('src\uA.pas', TT4.Ln(['unit uA;', '', 'interface', '', 'procedure P;', '', 'implementation', '', 'procedure P;', 'begin', 'end;', '', 'end.']));
    // v169 TAILS-CODE: a receiver whose type the index cannot follow (its unit is not indexed)
    Fx.Put('src\uB.pas', TT4.Ln(['unit uB;', '', 'interface', '', 'uses LibDest;', '', 'procedure Q;', '', 'implementation', '', 'procedure Q;', 'var',
      '  D: TLogDest;', 'begin', '  D:= TLogDest.Create;', '  D.Open;', '  D.Free;', 'end;', '', 'end.']));
    var Db: string:= Fx.P('x.sqlite');
    FRec.Add('index exits 0', TT4.Go(Fx, ['index', Fx.P('src'), '--db', Db], True).ExitCode = 0);
    FRec.Add('plain run warns (baseline)', Warnings(Fx, Db, []) = 1);
    FRec.Add('--quiet warns', Warnings(Fx, Db, ['--quiet']) = 1);
    FRec.Add('--json warns', Warnings(Fx, Db, ['--json']) = 1);
    FRec.Add('--json --quiet warns', Warnings(Fx, Db, ['--json', '--quiet']) = 1);
    FRec.Add('control: --library-db none stays silent (--json --quiet)', Warnings(Fx, Db, ['--json', '--quiet', '--library-db', 'none']) = 0);
    // v169 TAILS-CODE: the line tells the truth -- an unknown ancestry does not silence every type-aware rule
    var All: string:= TT4.Go(Fx, ['lint-all', '--db', Db], True).Both;
    var Wl: string:= TRegEx.Match(All, '[^\r\n]*no platform library for this run[^\r\n]*').Value;
    FRec.Add('the warning names what still fires (dataset-open-without-close), not that every finding is dropped',
      Wl.Contains('dataset-open-without-close') and not Wl.Contains('are dropped'), Wl);
    FRec.Add('unknown receiver type: dataset-open-without-close still fires without a library',
      TRegEx.Matches(All, 'uB\.pas:16:\d+[^\r\n]*dataset-open-without-close').Count = 1);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1LintallNolibWarnFix165Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1LintallNolibWarnFix165Test.T1NolibFix165Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NolibFix165Check', ['index exits 0', 'plain run warns (baseline)', '--quiet warns', '--json warns', '--json --quiet warns',
    'control: --library-db none stays silent (--json --quiet)',
    'the warning names what still fires (dataset-open-without-close), not that every finding is dropped',
    'unknown receiver type: dataset-open-without-close still fires without a library']);
  TDUnitX.RegisterTestFixture(TDLT4as1LintallNolibWarnFix165Test);

end.
