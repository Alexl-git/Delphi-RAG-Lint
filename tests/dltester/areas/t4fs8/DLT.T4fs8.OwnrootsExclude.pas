unit DLT.T4fs8.OwnrootsExclude;

/// <summary>Twin of run_ownroots_exclude.ps1: `excludeRoots` in drag-lint-project.json carves a sub-folder (vendor) out of the own roots: no finding is anchored under it, the skip line and its per-root block name it, the own file is still reported and the vendor finding exists under --lint-third-party; without excludeRoots the vendor file is linted; a non-array excludeRoots and an excludeRoots that excludes every own root are usage errors (exit 2).</summary>
/// <remarks>All 10 checks of the runner. The fixture tests\fixtures\own-roots-exclude\proj is copied into a scratch folder and indexed into a scratch DB there (the runner does the same under TEMP); the declaration file is rewritten in the copy. Every call is a spawned engine process; no real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_ownroots_exclude.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8OwnrootsExcludeTest = class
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
    procedure T1OwnrootsExcludeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

procedure TDLT4fs8OwnrootsExcludeTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1OwnrootsExcludeCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-ownexcl');
  try
    var Work: string:= Fx.P('work');
    Fx.CopyFixture('tests\fixtures\own-roots-exclude\proj', 'work');
    var Db: string:= TT4fDb.Guard(TPath.Combine(Work, '_D-RAG\App.sqlite'));
    var Rep: string:= Fx.P('report.txt');
    TT3.Go(Fx, ['index', Work, '--db', Db]);
    FRec.Add('fixture indexed', TFile.Exists(Db));

    var Bare: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Rep, '--quiet']).Both;
    var RepText: string:= TFile.ReadAllText(Rep);
    var Anchored: string:= '';
    for var L: string in RepText.Split([#10]) do
      if S8Match(L.TrimRight, '\\vendor\\[^:]+:\d+:\d+') then  // dl:ok hardcoded-absolute-path@0723 -- REVIEWED 2026-12-09 DTEST4F: a regular expression for a vendor path segment, not a path that is opened
      begin
        Anchored:= L.Trim;
        Break;
      end;
    FRec.Add('no finding anchored under the excluded root', Anchored = '', Anchored);
    FRec.Add('skip line present', Bare.Contains('outside the project''s own roots skipped'));
    FRec.Add('skip block names vendor', S8MatchMulti(Bare, '^\s+1\s+\S+\\vendor\s*$'));
    FRec.Add('POSITIVE CONTROL: own file still reported', S8Match(RepText, 'Own\.pas.*unused-public-symbol'));

    TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Rep, '--quiet', '--lint-third-party']);
    FRec.Add('POSITIVE CONTROL: vendor finding exists when included', S8Match(TFile.ReadAllText(Rep), 'Vend\.pas.*unused-public-symbol'));

    var Decl: string:= TPath.Combine(Work, '_D-RAG\drag-lint-project.json');
    S8WriteAscii(Decl, '{ "ownRoots": ["."] }');
    TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Rep, '--quiet']);
    FRec.Add('no excludeRoots -> vendor linted', S8Match(TFile.ReadAllText(Rep), 'Vend\.pas.*unused-public-symbol'));

    S8WriteAscii(Decl, '{ "ownRoots": ["."], "excludeRoots": "vendor" }');
    var Bad: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Rep, '--quiet']);
    FRec.Add('non-array excludeRoots exits 2', Bad.ExitCode = 2, 'exit=' + IntToStr(Bad.ExitCode));
    FRec.Add('non-array excludeRoots explains', S8Match(Bad.Both, 'excludeRoots'));
    S8WriteAscii(Decl, '{ "excludeRoots": ["."] }');
    var Bad2: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Rep, '--quiet']);
    FRec.Add('excluding every own root exits 2', Bad2.ExitCode = 2, 'exit=' + IntToStr(Bad2.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8OwnrootsExcludeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8OwnrootsExcludeTest.T1OwnrootsExcludeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OwnrootsExcludeCheck', ['fixture indexed', 'no finding anchored under the excluded root', 'skip line present', 'skip block names vendor',
    'POSITIVE CONTROL: own file still reported', 'POSITIVE CONTROL: vendor finding exists when included', 'no excludeRoots -> vendor linted',
    'non-array excludeRoots exits 2', 'non-array excludeRoots explains', 'excluding every own root exits 2']);
  TDUnitX.RegisterTestFixture(TDLT4fs8OwnrootsExcludeTest);

end.
