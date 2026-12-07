unit DLT.T4bs1.FormsmapCommentScrub;

/// <summary>Twin of run_formsmap_comment_scrub.ps1: `forms-csv` ignores a caller written inside a brace comment or a line / star-paren comment, keeps the real caption of the real edge, never falls back to "(via OpenReal)", names the main form and reports no form unresolved -- with and without a trailing newline in uScrubMain.pas.</summary>
/// <remarks>Same 19 checks as the runner (3 arms x 2 index runs + 6 arms x 2 passes + the no-trailing-EOL sanity). Fixture tests\fixtures\formsmap-scrub is indexed in place for pass 1 (read only) and copied into the scratch folder for pass 2. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_formsmap_comment_scrub.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs1')]
  TDLT4bs1FormsmapCommentScrubTest = class
  strict private
    FRec: TC4Rec;
    function FormsCsv(pFx: TC4Fx; const pProjDir, pTag: string): string;
    procedure Arms(const pCsv, pTag: string);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FormsmapCommentScrubCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4bs1.Common;

function TDLT4bs1FormsmapCommentScrubTest.FormsCsv(pFx: TC4Fx; const pProjDir, pTag: string): string;
begin
  var Db: string:= pFx.P(pTag + '.sqlite');
  var Csv: string:= pFx.P(pTag + '.csv');
  FRec.Add(pTag + ': index exits 0', TT3.Go(pFx, ['index', pProjDir, '--db', Db]).ExitCode = 0);
  FRec.Add(pTag + ': forms-csv exits 0', TT3.Go(pFx, ['forms-csv', '--project', TPath.Combine(pProjDir, 'Scrub.dproj'), '--db', Db, '--out', Csv]).ExitCode = 0);
  FRec.Add(pTag + ': csv exists', TFile.Exists(Csv));
  Result:= (if TFile.Exists(Csv) then TFile.ReadAllText(Csv) else '');
end;

procedure TDLT4bs1FormsmapCommentScrubTest.Arms(const pCsv, pTag: string);
begin
  FRec.Add(pTag + ': REAL-CAPTION control -- edge captioned ''Real''',
    TT4.Rx(pCsv, '(?m)^\d+,"frmRealS","uScrubReal","Real","Real","TButton","TfrmRootS\.btnRealClick",'));
  FRec.Add(pTag + ': brace-comment caller ignored', not TT4.Rx(pCsv, '''Brace'''));
  FRec.Add(pTag + ': line/star-paren comment caller ignored', not TT4.Rx(pCsv, '''Ghost'''));
  FRec.Add(pTag + ': caption did not fall back to ''(via OpenReal)''', not TT4.Rx(pCsv, '\(via OpenReal\)'));
  FRec.Add(pTag + ': root form present as the main form', TT4.Rx(pCsv, '(?m)^\d+,"frmRootS","uScrubMain","Main form \(opens at startup\)",'));
  FRec.Add(pTag + ': no form reported unresolved', not TT4.Rx(pCsv, '"unresolved"'));
end;

procedure TDLT4bs1FormsmapCommentScrubTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs1formsmap');
  try
    var Csv1: string:= FormsCsv(Fx, TDLPaths.Repo('tests\fixtures\formsmap-scrub'), 'trail');
    Arms(Csv1, 'trail');
    Fx.CopyFixture('tests\fixtures\formsmap-scrub', 'notrail');
    var MainPath: string:= Fx.P('notrail\uScrubMain.pas');
    var Text: string:= TFile.ReadAllText(MainPath, TEncoding.ASCII).TrimRight([#13, #10]);
    TFile.WriteAllText(MainPath, Text, TEncoding.ASCII);
    FRec.Add('notrail: fixture copy really has no trailing EOL', not TFile.ReadAllText(MainPath, TEncoding.ASCII).EndsWith(#10));
    var Csv2: string:= FormsCsv(Fx, Fx.P('notrail'), 'notrail');
    Arms(Csv2, 'notrail');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs1FormsmapCommentScrubTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs1FormsmapCommentScrubTest.T1FormsmapCommentScrubCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The check ids of one pass (tag = trail or notrail).</summary>
/// <param name="pTag">The pass tag.</param>
/// <returns>The nine ids of the pass, in run order.</returns>
function PassIds(const pTag: string): TArray<string>;
begin
  Result:= [pTag + ': index exits 0', pTag + ': forms-csv exits 0', pTag + ': csv exists',
    pTag + ': REAL-CAPTION control -- edge captioned ''Real''', pTag + ': brace-comment caller ignored', pTag + ': line/star-paren comment caller ignored',
    pTag + ': caption did not fall back to ''(via OpenReal)''', pTag + ': root form present as the main form', pTag + ': no form reported unresolved'];
end;

initialization
  TC4Registry.Add('T1FormsmapCommentScrubCheck', PassIds('trail') + ['notrail: fixture copy really has no trailing EOL'] + PassIds('notrail'));
  TDUnitX.RegisterTestFixture(TDLT4bs1FormsmapCommentScrubTest);

end.
