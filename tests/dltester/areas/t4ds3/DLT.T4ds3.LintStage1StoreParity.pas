unit DLT.T4ds3.LintStage1StoreParity;

/// <summary>Twin of run_lint_stage1_store_parity.ps1: the per-file `lint &lt;file&gt; --db` resolves the flow store like lint-all, so a correctly E-prefixed exception class (EFoo = class(Exception)) is NOT reported as needing a T prefix, a genuinely mis-prefixed class (Foo) still is on every path, and the store-free fallback treats an Exception-named ancestor as exception-like but still reports EBar = class(TObject).</summary>
/// <remarks>All 7 checks (1:1). Fixture stage1_store_parity\fixture.pas.txt, indexed by absolute folder; the runner's 2&gt;&amp;1 is TDLProcResult.Both; DRAGLINT_DEBUG is set around the one SANITY run only. Spawned engine. Category t4ds3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_lint_stage1_store_parity.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds3')]
  TDLT4ds3LintStage1StoreParityTest = class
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
    procedure T1LintStage1StoreParityCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4ds3.Common;

/// <summary>Number of type-name-prefix lines naming one type (whole word).</summary>
function PrefixHits(const pText, pName: string): Integer;
begin
  Result:= 0;
  for var S: string in pText.Replace(#13, '').Split([#10]) do
    if TT43.Rx(S, 'type-name-prefix') and TT43.Rx(S, '\b' + TRegEx.Escape(pName) + '\b') then
      Inc(Result);
end;

procedure TDLT4ds3LintStage1StoreParityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds3stage1');
  try
    var Rules: string:= TDLPaths.Repo('rules');
    Fx.Put('uStage1Parity.pas', TT43.Fix('stage1_store_parity\fixture.pas.txt'));
    var File1: string:= Fx.P('uStage1Parity.pas');
    var Db: string:= Fx.P('stage1.sqlite');
    var R:= TT3.Go(Fx, ['index', Fx.Work, '--db', Db]);
    FRec.Add('SANITY: fixture indexed with no errors', (R.ExitCode = 0) and not TT43.Rx(R.Both, '\b[1-9]\d* errors\b'), R.Both);
    var Dbg: string:= TT43.GoEnv(Fx, 'DRAGLINT_DEBUG', '1', ['lint', File1, '--db', Db, '--rules-dir', Rules]).Both;
    FRec.Add('SANITY: the per-file verb actually resolved the store for this file', TT43.Rx(Dbg, 'store=True') and not TT43.Rx(Dbg, 'fid=0\b'), Dbg);
    var PerFile: string:= TT3.Go(Fx, ['lint', File1, '--db', Db, '--rules-dir', Rules]).Both;
    FRec.Add('A1  store-backed `lint <file> --db` does NOT report the E-prefixed exception class', PrefixHits(PerFile, 'EFoo') = 0, PerFile);
    FRec.Add('A2  CONTROL: the same run still reports the genuinely mis-prefixed class', PrefixHits(PerFile, 'Foo') >= 1, PerFile);
    var AllRes: string:= TT3.Go(Fx, ['lint-all', '--db', Db, '--rules-dir', Rules, '--output', Fx.P('all.txt')]).Both;
    var AllTxt: string:= (if TFile.Exists(Fx.P('all.txt')) then TFile.ReadAllText(Fx.P('all.txt')) else AllRes);
    FRec.Add('A3  PARITY: lint-all agrees -- silent on EFoo, reports Foo', (PrefixHits(AllTxt, 'EFoo') = 0) and (PrefixHits(AllTxt, 'Foo') >= 1),
      Format('lint-all EFoo=%d Foo=%d', [PrefixHits(AllTxt, 'EFoo'), PrefixHits(AllTxt, 'Foo')]));
    var NoStore: string:= TT3.Go(Fx, ['lint', File1, '--rules-dir', Rules]).Both;
    FRec.Add('A4  store-free `lint <file>` does NOT report EFoo (fallback recognizes Exception name)', PrefixHits(NoStore, 'EFoo') = 0, NoStore);
    FRec.Add('A5  CONTROL: store-free still reports EBar (E-prefix without exception ancestor)', PrefixHits(NoStore, 'EBar') >= 1, NoStore);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds3LintStage1StoreParityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds3LintStage1StoreParityTest.T1LintStage1StoreParityCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LintStage1StoreParityCheck', ['SANITY: fixture indexed with no errors', 'SANITY: the per-file verb actually resolved the store for this file',
    'A1  store-backed `lint <file> --db` does NOT report the E-prefixed exception class', 'A2  CONTROL: the same run still reports the genuinely mis-prefixed class',
    'A3  PARITY: lint-all agrees -- silent on EFoo, reports Foo', 'A4  store-free `lint <file>` does NOT report EFoo (fallback recognizes Exception name)',
    'A5  CONTROL: store-free still reports EBar (E-prefix without exception ancestor)']);
  TDUnitX.RegisterTestFixture(TDLT4ds3LintStage1StoreParityTest);

end.
