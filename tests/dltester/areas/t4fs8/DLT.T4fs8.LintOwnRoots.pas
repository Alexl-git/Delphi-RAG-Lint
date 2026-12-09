unit DLT.T4fs8.LintOwnRoots;

/// <summary>Twin of run_lint_own_roots.ps1: `lint-all` reports only the files under the project's own roots (drag-lint-project.json ownRoots): the vendored sibling is skipped AND named (console and report file), no finding is anchored in it, no clone pairs across the boundary, a store-based rule stays silent on the vendor export, --lint-third-party restores it all, an empty ownRoots is a usage error (exit 2), and an explicit DB outside any _D-RAG anchors through the manifest section that pins it.</summary>
/// <remarks>All 21 checks of the runner. The runner indexes tests\fixtures\own-roots in place (and rewrites its declaration file); the twin copies the fixture (and its sibling own-roots-exclude, which the selftest reads) into a scratch folder first, so the repo tree is never written. The manifest-fallback step uses a local .drag-lint.json found from the working directory. Every engine call is a spawned process; no real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lint_own_roots.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8LintOwnRootsTest = class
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
    procedure T1OwnRootsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  SkipLine = 'outside the project''s own roots skipped';

function Rd(const pPath: string): string;
begin
  Result:= if TFile.Exists(pPath) then TFile.ReadAllText(pPath) else '';
end;

function Has(const pText, pPattern: string): Boolean;
begin
  Result:= S8Match(pText, pPattern);
end;

procedure TDLT4fs8LintOwnRootsTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1OwnRootsCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-ownroots');
  try
    Fx.CopyFixture('tests\fixtures\own-roots', 'own-roots');
    Fx.CopyFixture('tests\fixtures\own-roots-exclude', 'own-roots-exclude');  // the selftest reads this sibling fixture (excludeRoots)
    var Dir: string:= Fx.P('own-roots');
    var Ur: string:= TT3.Go(Fx, ['selftest', 'own-roots', '--dir', Dir]).Both;
    FRec.Add('own-roots selftest', Has(Ur, 'OWNROOTS-OK'), Ur);

    TDirectory.CreateDirectory(Fx.P('own-roots\proj\_D-RAG'));
    var Db: string:= TT4fDb.Guard(Fx.P('own-roots\proj\_D-RAG\App.sqlite'));
    TT3.Go(Fx, ['index', Dir, '--db', Db]);
    FRec.Add('fixture indexed', TFile.Exists(Db));
    var Rep: string:= Fx.P('report.txt');

    // 1. Bare run: vendor\ is outside the declared roots, so it is skipped and named
    var Bare: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Rep, '--quiet']).Both;
    var Anchored: string:= '';
    for var L: string in Bare.Split([#10]) do
      if TRegEx.IsMatch(L.TrimRight, '^[^\s]*\\vendor\\[^:]+:\d+:\d+', [roIgnoreCase]) then
      begin
        Anchored:= L.Trim;
        Break;
      end;
    FRec.Add('scan excludes vendor', Anchored = '', if Anchored <> '' then Anchored else 'no finding anchored under vendor\');
    FRec.Add('POSITIVE CONTROL: the bare run produced findings at all', Has(Bare, '^[^\s]+:\d+:\d+') or TFile.Exists(Rep),
      'a silent run would satisfy the exclusion check for the wrong reason');
    FRec.Add('skip line present', Bare.Contains(SkipLine));
    FRec.Add('skip NAMES the root', Has(Bare, 'vendor'));
    FRec.Add('declared root included', Has(Rd(Rep), 'Shared\.pas|App\.pas'));

    // 1b. the report FILE gets the same block
    var RepText: string:= Rd(Rep);
    FRec.Add('skip line present in REPORT FILE', RepText.Contains(SkipLine));
    FRec.Add('skip block in REPORT FILE names the root', Has(RepText, 'vendor'));

    // 2. a project-wide rule must not pair our code with vendored code
    FRec.Add('no clone across the boundary', not Has(Rd(Rep), 'duplicate-code'));
    // 2b. a STORE-BASED rule
    FRec.Add('store rule fires on our own dead export', Has(Rd(Rep), 'App\.pas.*unused-public-symbol'));
    FRec.Add('store rule silent on vendor dead export', not Has(Rd(Rep), 'Vendor\.pas.*unused-public-symbol'));

    // 3. --lint-third-party restores the old behaviour
    TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Rep, '--quiet', '--lint-third-party']);
    FRec.Add('third-party flag re-includes', Has(Rd(Rep), 'Vendor\.pas'));
    FRec.Add('clone found when included', Has(Rd(Rep), 'duplicate-code'));
    FRec.Add('store rule fires on vendor when included', Has(Rd(Rep), 'Vendor\.pas.*unused-public-symbol'));

    // 4. an empty ownRoots is a usage error, not "own nothing"
    var Decl: string:= Fx.P('own-roots\proj\_D-RAG\drag-lint-project.json');
    S8WriteAscii(Decl, '{ "ownRoots": [] }');
    var Bad: TDLProcResult:= TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Rep, '--quiet']);
    FRec.Add('empty ownRoots exits 2', Bad.ExitCode = 2, 'exit=' + IntToStr(Bad.ExitCode));
    FRec.Add('empty ownRoots explains', Has(Bad.Both, 'ownRoots'));

    // 5. LintAnchorDir's THIRD resolution path: explicit db outside any _D-RAG, anchored through the manifest section
    var Work5: string:= Fx.P('manifest-fallback');
    var ProjM: string:= TPath.Combine(Work5, 'projM');
    var VenM: string:= TPath.Combine(Work5, 'vendorM');
    var OutM: string:= TPath.Combine(Work5, 'out');
    TDirectory.CreateDirectory(ProjM);
    TDirectory.CreateDirectory(VenM);
    TDirectory.CreateDirectory(OutM);
    TDirectory.CreateDirectory(TPath.Combine(ProjM, '_D-RAG'));
    S8WriteAscii(TPath.Combine(ProjM, 'AppM.dproj'), '<Project/>');
    S8WriteAscii(TPath.Combine(ProjM, 'AppM.pas'), 'unit AppM;'#10'interface'#10'implementation'#10'end.');
    S8WriteAscii(TPath.Combine(ProjM, '_D-RAG\drag-lint-project.json'), '{ "ownRoots": ["."] }');
    S8WriteAscii(TPath.Combine(VenM, 'VendorM.pas'), 'unit VendorM;'#10'interface'#10'implementation'#10'end.');
    var DbM: string:= TT4fDb.Guard(TPath.Combine(OutM, 'ExplicitM.sqlite'));
    Fx.Cwd:= Work5;
    TT3.Go(Fx, ['index', ProjM, '--db', DbM]);
    TT3.Go(Fx, ['index', VenM, '--db', DbM]);
    FRec.Add('manifest-fallback fixture indexed', TFile.Exists(DbM));

    var Sec: TJSONObject:= TJSONObject.Create;
    var Manifest: TJSONObject:= TJSONObject.Create;
    try
      Sec.AddPair('name', 'OwnRootsManifestFallbackTest');
      var Inc: TJSONArray:= TJSONArray.Create;
      Inc.Add(TPath.Combine(ProjM, 'AppM.dproj'));
      Sec.AddPair('include', Inc);
      Sec.AddPair('db', DbM);
      Manifest.AddPair('indexes', TJSONObject.Create.AddPair('sections', TJSONArray.Create(Sec)));
      S8WriteAscii(TPath.Combine(Work5, '.drag-lint.json'), Manifest.ToJSON);
    finally
      Manifest.Free;
    end;

    var RepM: string:= TPath.Combine(Work5, 'reportM.txt');
    var BareM: string:= TT3.Go(Fx, ['lint-all', '--db', DbM, '--output', RepM, '--quiet']).Both;
    FRec.Add('manifest fallback: vendor sibling skipped', not Has(BareM, 'VendorM\.pas'));
    FRec.Add('manifest fallback: skip line present', BareM.Contains(SkipLine));
    TT3.Go(Fx, ['lint-all', '--db', DbM, '--output', RepM, '--quiet', '--lint-third-party']);
    FRec.Add('manifest fallback: --lint-third-party restores vendor sibling', Has(Rd(RepM), 'VendorM\.pas'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8LintOwnRootsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8LintOwnRootsTest.T1OwnRootsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OwnRootsCheck', ['own-roots selftest', 'fixture indexed', 'scan excludes vendor', 'POSITIVE CONTROL: the bare run produced findings at all',
    'skip line present', 'skip NAMES the root', 'declared root included', 'skip line present in REPORT FILE', 'skip block in REPORT FILE names the root',
    'no clone across the boundary', 'store rule fires on our own dead export', 'store rule silent on vendor dead export', 'third-party flag re-includes',
    'clone found when included', 'store rule fires on vendor when included', 'empty ownRoots exits 2', 'empty ownRoots explains',
    'manifest-fallback fixture indexed', 'manifest fallback: vendor sibling skipped', 'manifest fallback: skip line present',
    'manifest fallback: --lint-third-party restores vendor sibling']);
  TDUnitX.RegisterTestFixture(TDLT4fs8LintOwnRootsTest);

end.
