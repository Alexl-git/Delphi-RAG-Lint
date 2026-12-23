unit DLT.V240lspchains24.Sites;

/// <summary>2.4 LSPCHAINS24: `typefacts --sites chains` (opt-in) asks the member chains the index typed but could not
/// bind; no site class asks the refs a for-in loop synthesizes; a --sites-file run reports sitesClass "file".</summary>
/// <remarks>The project (dry runs only, DelphiLSP is never started): TMy descends from TLibBase, which no indexed unit
/// declares, so `M.Hx` (line 22) has a receiver type and no binding -- a chain. `Unknown.Bar` (line 23) has an untyped
/// receiver -- doubtful. TMid.Go's `inherited;` (line 16) is typed and unbound but has no identifier to hover. The
/// for-in at line 24 makes GetEnumerator / MoveNext / Current refs at column 16 (the collection). Category v240lspchains24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The site classes of typefacts, through --dry-run.</summary>
  [TestFixture]
  [Category('v240lspchains24')]
  TDLV240LspChainsSitesTest = class
  strict private
    FFx: TC4Fx;
    function DryRun(const pExtra: array of string): string;
  public
    /// <summary>The project and its index.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Default (doubtful): the untyped site is asked, the typed chain is not, the for-in refs are not.</summary>
    [Test] procedure T1_DoubtfulSkipsForInRefs;
    /// <summary>--sites chains: the doubtful site AND the typed-unbound chain; not `inherited`, not the for-in refs.</summary>
    [Test] procedure T2_ChainsAddsTypedUnboundChains;
    /// <summary>A --sites-file run reports sitesClass "file", not the default class it did not use.</summary>
    [Test] procedure T3_SitesFileReportsItsClass;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  LF = #13#10;
  DB = '_D-RAG\Fx.sqlite';
  SITE_CHAIN = '(22,5) Hx';
  SITE_DOUBTFUL = '(23,11) Bar';
  SITE_INHERITED = '(16,3)';
  SITE_FORIN = '(24,16)';
  SRC_UNIT = 'unit FxUnit;' + LF + 'interface' + LF + 'uses' + LF + '  LibBase;' + LF + 'type' + LF + '  TMid = class(TLibBase)' + LF +
    '  public' + LF + '    procedure Go;' + LF + '  end;' + LF + '  TMy = class(TMid)' + LF + '  end;' + LF + 'procedure Run;' + LF +
    'implementation' + LF + 'procedure TMid.Go;' + LF + 'begin' + LF + '  inherited;' + LF + 'end;' + LF + 'procedure Run;' + LF +
    'var' + LF + '  M: TMy;' + LF + 'begin' + LF + '  M.Hx;' + LF + '  Unknown.Bar;' + LF + '  for var X in Unknown2 do M.Go;' + LF +
    'end;' + LF + 'end.' + LF;
  SRC_DPR = 'program Fx;' + LF + 'uses' + LF + '  FxUnit in ''FxUnit.pas'';' + LF + 'begin' + LF + '  Run;' + LF + 'end.' + LF;

procedure TDLV240LspChainsSitesTest.Setup;
begin
  FFx:= TC4Fx.Create('v240-lspchains24-sites');
  FFx.Put('FxUnit.pas', SRC_UNIT);
  FFx.Put('Fx.dpr', SRC_DPR);
  TDirectory.CreateDirectory(FFx.P('_D-RAG'));
  var R: TC4Res:= FFx.Run(['index', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, 'fixture index; ' + R.Out);
end;

procedure TDLV240LspChainsSitesTest.TearDown;
begin
  FreeAndNil(FFx);
end;

function TDLV240LspChainsSitesTest.DryRun(const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['typefacts', '--project', FFx.P('Fx.dpr'), '--db', FFx.P(DB), '--dry-run', '--json'];
  for var A: string in pExtra do
  begin
    Args:= Args + [A];
  end;
  var R: TC4Res:= FFx.Run(Args);
  Assert.AreEqual(0, R.Code, 'dry run; ' + R.Out);
  Result:= R.Out;
end;

procedure TDLV240LspChainsSitesTest.T1_DoubtfulSkipsForInRefs;
begin
  var Out: string:= DryRun([]);
  Assert.Contains(Out, SITE_DOUBTFUL, 'positive control: the untyped receiver is asked; ' + Out);
  Assert.IsFalse(Out.Contains(SITE_CHAIN), 'the typed chain is not a doubtful site; ' + Out);
  Assert.IsFalse(Out.Contains(SITE_FORIN), 'no for-in synthesized ref (GetEnumerator / MoveNext / Current); ' + Out);
  Assert.Contains(Out, '"sitesClass":"doubtful"', Out);
end;

procedure TDLV240LspChainsSitesTest.T2_ChainsAddsTypedUnboundChains;
begin
  var Out: string:= DryRun(['--sites', 'chains']);
  Assert.Contains(Out, SITE_CHAIN, 'the typed-unbound chain is asked; ' + Out);
  Assert.Contains(Out, SITE_DOUBTFUL, 'chains keeps the doubtful sites; ' + Out);
  Assert.IsFalse(Out.Contains(SITE_INHERITED), '`inherited;` is not asked; ' + Out);
  Assert.IsFalse(Out.Contains(SITE_FORIN), 'no for-in synthesized ref; ' + Out);
  Assert.Contains(Out, '"sitesClass":"chains"', Out);
end;

procedure TDLV240LspChainsSitesTest.T3_SitesFileReportsItsClass;
begin
  FFx.Put('sites.txt', 'FxUnit.pas:22:5' + LF);
  var Out: string:= DryRun(['--sites-file', FFx.P('sites.txt')]);
  Assert.Contains(Out, SITE_CHAIN, 'the listed site; ' + Out);
  Assert.Contains(Out, '"sitesClass":"file"', 'a --sites-file run names its own class; ' + Out);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240LspChainsSitesTest);

end.
