unit DLT.T4fs8.OwnrootsDefaultNote;

/// <summary>Twin of run_ownroots_default_note.ps1: when &lt;project&gt;\_D-RAG\drag-lint-project.json is ABSENT, `lint-all` says loudly which ownRoots it defaulted to (the missing file, the untracked / worktree explanation, the defaulted root, the count of unmarked files outside it that ARE linted) and lints the outside member; a declaration widening the roots removes the note and still lints it; with nothing outside the quiet one-line "ownRoots = ... (DEFAULT" form is used, never the loud one.</summary>
/// <remarks>All 10 checks of the runner (A0-A5, B1-B2, C1-C2). The worktree-shaped fixture (app\App.dpr plus shared\U2.pas outside the project folder) is built in a scratch folder and indexed with `index --project` (and --rebuild for arm C) into a scratch DB; every call is a spawned engine. No real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_ownroots_default_note.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8OwnrootsDefaultNoteTest = class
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
    procedure T1DefaultNoteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  AppDprFull = 'program App;'#10#10'uses'#10'  U1 in ''U1.pas'','#10'  U2 in ''..\shared\U2.pas'';'#10#10'begin'#10'  Go;'#10'  Help;'#10'end.'#10;
  AppDprOnly = 'program App;'#10#10'uses'#10'  U1 in ''U1.pas'';'#10#10'begin'#10'  Go;'#10'end.'#10;
  U1Pas = 'unit U1;'#10#10'interface'#10#10'procedure Go;'#10#10'implementation'#10#10'procedure Go;'#10'begin'#10'end;'#10#10'end.'#10;
  U2Pas = 'unit U2;'#10#10'interface'#10#10'procedure Help;'#10#10'implementation'#10#10'procedure Help;'#10'var'#10'  Idle: Integer;'#10'begin'#10'end;'#10#10'end.'#10;

procedure TDLT4fs8OwnrootsDefaultNoteTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1DefaultNoteCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-ownnote');
  try
    var App: string:= Fx.P('repo\app');
    var Shared: string:= Fx.P('repo\shared');
    TDirectory.CreateDirectory(TPath.Combine(App, '_D-RAG'));
    S8WriteAscii(TPath.Combine(App, 'App.dpr'), AppDprFull);
    S8WriteAscii(TPath.Combine(App, 'App.dproj'), '<Project/>');  { a project with only a .dpr skips what lies outside its folder (2.10, area v300legacy) }
    S8WriteAscii(TPath.Combine(App, 'U1.pas'), U1Pas);
    S8WriteAscii(TPath.Combine(Shared, 'U2.pas'), U2Pas);
    var Db: string:= TT4fDb.Guard(TPath.Combine(App, '_D-RAG\App.sqlite'));
    var Decl: string:= TPath.Combine(App, '_D-RAG\drag-lint-project.json');
    var Dpr: string:= TPath.Combine(App, 'App.dpr');
    TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db]);
    if not TFile.Exists(Db) then raise EArgumentException.Create('FATAL: no index');
    var LintAll: TFunc<string>:= function: string
      begin
        Result:= TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Fx.P('rep.txt')]).Both;
      end;

    // A. no declaration, a member outside the project folder
    var A: string:= LintAll();
    FRec.Add('A0 the outside member is NOT skipped', not A.Contains('outside the project''s own roots skipped'));
    FRec.Add('A1 the NOTE names the missing declaration', S8Match(A, 'NOTE: .*drag-lint-project\.json does not exist'), 'RED = the default was applied in silence');
    FRec.Add('A2 and says it is untracked / absent in a worktree', S8Match(A, 'usually untracked, so a fresh clone or a git worktree lacks it'));
    FRec.Add('A3 and names the DEFAULTED root', S8Match(A, 'ownRoots DEFAULTED to the project folder ' + TRegEx.Escape(App)));
    FRec.Add('A4 and the count outside it', S8Match(A, 'the 1 file\(s\) outside it that nothing marks as third-party ARE linted'));
    FRec.Add('A5 U2 is linted', S8Match(A, 'U2\.pas:\d+:\d+\s+\[\w+\]\s+unused-local'));

    // B. declaration present -> no note, and the outside member IS linted
    S8WriteAscii(Decl, '{ "ownRoots": ["..\\.."] }');
    var B: string:= LintAll();
    FRec.Add('B1 no ownRoots note', (A <> B) and not S8Match(B, 'ownRoots DEFAULTED|ownRoots = '));
    FRec.Add('B2 U2 is scanned now (unused-local on Idle)', S8Match(B, 'U2\.pas:\d+:\d+\s+\[\w+\]\s+unused-local'), 'the declaration is what widens the run');

    // C. no declaration, nothing outside -> the quiet one-line form
    TFile.Delete(Decl);
    S8WriteAscii(Dpr, AppDprOnly);
    TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db, '--rebuild']);
    var C: string:= LintAll();
    FRec.Add('C1 names the defaulted root in one line', S8Match(C, 'ownRoots = ' + TRegEx.Escape(App) + ' \(DEFAULT'));
    FRec.Add('C2 and not the loud form (nothing was skipped)', not S8Match(C, 'ownRoots DEFAULTED'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8OwnrootsDefaultNoteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8OwnrootsDefaultNoteTest.T1DefaultNoteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DefaultNoteCheck', ['A0 the outside member is NOT skipped', 'A1 the NOTE names the missing declaration', 'A2 and says it is untracked / absent in a worktree',
    'A3 and names the DEFAULTED root', 'A4 and the count outside it', 'A5 U2 is linted', 'B1 no ownRoots note', 'B2 U2 is scanned now (unused-local on Idle)',
    'C1 names the defaulted root in one line', 'C2 and not the loud form (nothing was skipped)']);
  TDUnitX.RegisterTestFixture(TDLT4fs8OwnrootsDefaultNoteTest);

end.
