unit DLT.T4ds3.LintStaleNote;

/// <summary>Twin of run_lint_stale_note.ps1 (E-BIND-STALE-NOTE): lint-all says "N file(s) have no call edges (stale index): reindex before trusting effect / caller rules" exactly when a touched file lost its call edges to a --resolve-only pass (A fresh: no note; B touched with edges intact: no false note; C after --resolve-only: note with N=1, the touched file that makes no call is not counted; D full reindex: edges back, note gone; E --json: the note is on stderr, stdout stays clean).</summary>
/// <remarks>All 12 checks (1:1). The edge count is a raw `sql` on call_edges. File times are moved +5 minutes with TFile.SetLastWriteTime. Spawned engine in a scratch folder. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_stale_note.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3LintStaleNoteTest = class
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
    procedure T1LintStaleNoteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.T4ds3.Common;

const
  PHRASE = 'have no call edges (stale index)';

/// <summary>Number of call_edges rows of a DB (0 when the query answers nothing).</summary>
function Edges(pFx: TC4Fx; const pDb: string): Integer;
begin
  var R:= TT3.Sql(pFx, pDb, 'select count(*) as n from call_edges');
  Result:= (if R.Count > 0 then StrToIntDef(R.Rows[0][0], 0) else 0);
end;

procedure TDLT4ds3LintStaleNoteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3stale');
  try
    Fx.Put('src\UB.pas', 'unit UB;'#10#10'interface'#10#10'procedure Work;'#10#10'implementation'#10#10'procedure Work;'#10'begin'#10'end;'#10#10'end.'#10);
    Fx.Put('src\UA.pas', 'unit UA;'#10#10'interface'#10#10'procedure Run;'#10#10'implementation'#10#10'uses'#10'  UB;'#10#10'procedure Run;'#10'begin'#10'  Work;'#10'end;'#10#10'end.'#10);
    Fx.Put('src\UC.pas', 'unit UC;'#10#10'interface'#10#10'const'#10'  K = 1;'#10#10'implementation'#10#10'end.'#10);
    var Db: string:= Fx.P('t.sqlite');
    var Src: string:= Fx.P('src');
    var Note: TFunc<string>:= function: string
      begin
        Result:= TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Fx.P('rep.txt')]).Both;
      end;
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    var E0: Integer:= Edges(Fx, Db);
    FRec.Add('A0 fixture: the fresh index has a call edge', E0 >= 1, 'edges=' + IntToStr(E0));
    var O: string:= Note();
    FRec.Add('A1 fresh DB: lint-all ran', O.ToLower.Contains('scanning'), O);
    FRec.Add('A2 fresh DB: no note', not O.Contains(PHRASE), O);
    var Later: TDateTime:= Now + 5 / 1440;  // dl:ok large-magic-number@d7f2, magic-literal@d7f2 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    TFile.SetLastWriteTime(TPath.Combine(Src, 'UA.pas'), Later);
    TFile.SetLastWriteTime(TPath.Combine(Src, 'UC.pas'), Later);
    O:= Note();
    FRec.Add('B1 touched, edges intact', Edges(Fx, Db) >= 1);
    FRec.Add('B2 touched, edges intact: no false note', not O.Contains(PHRASE), O);
    TT3.Go(Fx, ['index', Src, '--resolve-only', '--db', Db]);
    var Ec: Integer:= Edges(Fx, Db);
    FRec.Add('C0 the resolve pass withheld the stale file: 0 edges', Ec = 0, 'edges=' + IntToStr(Ec));
    O:= Note();
    FRec.Add('C1 the note names exactly one file (UC.pas makes no call)', O.Contains('lint-all: 1 file(s) ' + PHRASE), O);
    FRec.Add('C2 the note says what to do', TT43.Rx(O, 'reindex before trusting effect / caller rules'), O);
    var Rj:= TT3.Go(Fx, ['lint-all', '--db', Db, '--json', '--output', Fx.P('rep.json')]);
    FRec.Add('E1 --json: the note is on stderr', Rj.StdErr.Contains(PHRASE), Rj.StdErr);
    FRec.Add('E2 --json: stdout carries no note', not Rj.StdOut.Contains(PHRASE), Rj.StdOut);
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    O:= Note();
    var Ed: Integer:= Edges(Fx, Db);
    FRec.Add('D1 reindex: edges are back', Ed >= 1, 'edges=' + IntToStr(Ed));
    FRec.Add('D2 reindex: the note is gone', not O.Contains(PHRASE), O);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3LintStaleNoteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3LintStaleNoteTest.T1LintStaleNoteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintStaleNoteCheck', ['A0 fixture: the fresh index has a call edge', 'A1 fresh DB: lint-all ran', 'A2 fresh DB: no note',
    'B1 touched, edges intact', 'B2 touched, edges intact: no false note', 'C0 the resolve pass withheld the stale file: 0 edges',
    'C1 the note names exactly one file (UC.pas makes no call)', 'C2 the note says what to do', 'E1 --json: the note is on stderr',
    'E2 --json: stdout carries no note', 'D1 reindex: edges are back', 'D2 reindex: the note is gone']);
  TDUnitX.RegisterTestFixture(TDLT4ds3LintStaleNoteTest);

end.
