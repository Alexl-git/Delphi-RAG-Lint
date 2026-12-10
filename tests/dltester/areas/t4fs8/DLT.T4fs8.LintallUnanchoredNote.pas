unit DLT.T4fs8.LintallUnanchoredNote;

/// <summary>Twin of run_lintall_unanchored_note.ps1: `lint-all` on a project DB that cannot be anchored to a project prints a NOTE that there is no ownership scoping and names the --project remedy; once a project file / drag-lint-project.json is found beside the DB, or --project is given, the NOTE is gone and the file outside the roots is skipped (scoping is live); a folder-scan DB never gets the NOTE.</summary>
/// <remarks>All 7 checks of the runner. The runner's HermeticEngine copy (no machine drag-lint.json) is the twin's hermetic engine copy (TT3 pHermetic). Private fixture folders with scratch DBs; every call is a spawned process. No real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lintall_unanchored_note.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8LintallUnanchoredNoteTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UnanchoredNoteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  NotePat = 'NOTE: .*no ownership scoping';
  Body = 'interface'#10'procedure P;'#10'implementation'#10'procedure P;'#10'begin'#10'  try'#10'  except'#10'  end;'#10'end;'#10'end.'#10;
  SkipPat = 'outside the project''s own roots skipped';

procedure TDLT4fs8LintallUnanchoredNoteTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1UnanchoredNoteCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-unanch');
  try
    var Proj: string:= Fx.P('proj');
    var Lib: string:= Fx.P('lib');
    var Dbs: string:= Fx.P('dbs');
    TDirectory.CreateDirectory(Dbs);
    S8WriteAscii(TPath.Combine(Proj, 'App.dpr'), 'program App;'#10'uses'#10'  L in ''..\lib\L.pas'','#10'  M in ''M.pas'';'#10'begin'#10'end.'#10);
    S8WriteAscii(TPath.Combine(Proj, 'M.pas'), 'unit M;'#10 + Body);
    S8WriteAscii(TPath.Combine(Lib, 'L.pas'), 'unit L;'#10 + Body);
    var PDb: string:= TT4fDb.Guard(TPath.Combine(Dbs, 'p.sqlite'));
    var FDb: string:= TT4fDb.Guard(TPath.Combine(Dbs, 'f.sqlite'));
    var Dpr: string:= TPath.Combine(Proj, 'App.dpr');
    TT3.Go(Fx, ['index', '--project', Dpr, '--db', PDb], True);
    TT3.Go(Fx, ['index', Lib, '--db', FDb], True);

    TFile.Move(Dpr, Dpr + '.away');
    var A: string;
    try
      A:= TT3.Go(Fx, ['lint-all', '--db', PDb], True).Both;
    finally
      TFile.Move(Dpr + '.away', Dpr);
    end;
    FRec.Add('A: unanchored project DB -- NOTE says no ownership scoping', S8Match(A, NotePat));
    FRec.Add('A: unanchored project DB -- NOTE names the --project remedy', S8MatchMulti(A, 'NOTE: .*--project'));
    TDirectory.CreateDirectory(TPath.Combine(Proj, '_D-RAG'));
    S8WriteAscii(TPath.Combine(Proj, '_D-RAG\drag-lint-project.json'), '{ "ownRoots": ["."] }');
    var A2: string:= TT3.Go(Fx, ['lint-all', '--db', PDb], True).Both;
    FRec.Add('A2: ad-hoc DB, project file here -- anchored to it: no unscoped NOTE', not S8Match(A2, NotePat));
    FRec.Add('A2: ad-hoc DB, project file here -- the outside file is skipped', A2.Contains(SkipPat));
    var B: string:= TT3.Go(Fx, ['lint-all', '--db', PDb, '--project', Dpr], True).Both;
    FRec.Add('B: with --project -- no unscoped NOTE', not S8Match(B, NotePat));
    FRec.Add('B: with --project -- the outside file is skipped (scoping is live)', B.Contains(SkipPat));
    var C: string:= TT3.Go(Fx, ['lint-all', '--db', FDb], True).Both;
    FRec.Add('C: folder-scan DB -- no unscoped NOTE', not S8Match(C, NotePat));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8LintallUnanchoredNoteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8LintallUnanchoredNoteTest.T1UnanchoredNoteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnanchoredNoteCheck', ['A: unanchored project DB -- NOTE says no ownership scoping', 'A: unanchored project DB -- NOTE names the --project remedy',
    'A2: ad-hoc DB, project file here -- anchored to it: no unscoped NOTE', 'A2: ad-hoc DB, project file here -- the outside file is skipped',
    'B: with --project -- no unscoped NOTE', 'B: with --project -- the outside file is skipped (scoping is live)', 'C: folder-scan DB -- no unscoped NOTE']);
  TDUnitX.RegisterTestFixture(TDLT4fs8LintallUnanchoredNoteTest);

end.
