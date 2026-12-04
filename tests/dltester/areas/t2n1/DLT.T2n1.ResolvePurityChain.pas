unit DLT.T2n1.ResolvePurityChain;

/// <summary>Twin of run_v159_RESOLVE_purity_chain.ps1: the purity stage takes no Self effect from a library member called through a receiver chain that starts on an earlier line (the continued-chain call is declined by the resolver: no external_target), while a real bare call still binds externally and carries the effect.</summary>
/// <remarks>Same checks and expectations as the runner (c1 x2, c2 x2). Fixture: tests\autotest\fixtures\v159-RESOLVE\purity-chain (lib\ indexed into lib.sqlite, proj\ indexed with --library-db lib.sqlite). The engine runs in-process (TDLEngine). Category t2n1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v159_RESOLVE_purity_chain.ps1 twin.</summary>
  [TestFixture]
  [Category('t2n1')]
  TDLT2n1ResolvePurityChainTest = class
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
    procedure N6PurityChainCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

/// <summary>1-based number of the first line of a file that matches a pattern; 0 when none.</summary>
function LineMatching(const pFile, pPattern: string): Integer;
begin
  Result:= 0;
  var Lines: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], pPattern, [roIgnoreCase]) then
      Exit(I + 1);
end;

/// <summary>The effect summary of one routine, or '&lt;n rows&gt;' when the lookup is not exactly one row.</summary>
function Summary(pFx: TC4Fx; const pDb, pQName: string): string;
begin
  var R: TTwinRows:= TTwinKit.Sql(pFx, pDb, 'SELECT ifnull(f.effect_summary, ''<null>'') AS es FROM symbols s JOIN symbol_facts f ON f.symbol_id = s.id WHERE s.qualified_name = ''' + pQName + '''', '1000');  // dl:ok sql-injection-concat@74ce -- REVIEWED 2026-12-04 DTEST2n: scratch index of the twin's own fixture; only a routine name and a line number are spliced in
  Result:= (if R.Count <> 1 then '<' + IntToStr(R.Count) + ' rows>' else R.Cell(0, 'es'));
end;

/// <summary>True when the comma list holds the flag exactly.</summary>
function HasFlag(const pSummary, pFlag: string): Boolean;
begin
  Result:= False;
  for var S: string in pSummary.Split([',']) do
    if S = pFlag then
      Exit(True);
end;

/// <summary>The external_target cells of the Bump call refs at one line.</summary>
function Targets(pFx: TC4Fx; const pDb: string; pLine: Integer): TTwinRows;
begin
  Result:= TTwinKit.Sql(pFx, pDb, 'SELECT ifnull(external_target, '''') AS t FROM refs WHERE kind = ''call'' AND name_text = ''Bump'' AND start_line = ' + IntToStr(pLine), '1000');
end;

procedure TDLT2n1ResolvePurityChainTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2nresolvepurity');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v159-RESOLVE\purity-chain');
    var Lib: string:= Fx.P('lib.sqlite');
    var Db: string:= Fx.P('proj.sqlite');
    TDLEngine.Run(['index', Fx.P('lib'), '--db', Lib], Fx.Work);
    TDLEngine.Run(['index', Fx.P('proj'), '--db', Db, '--library-db', Lib], Fx.Work);
    var Use: string:= Fx.P('proj\LibCcUse.pas');
    var ChainLine: Integer:= LineMatching(Use, '^\s*\.Bump;');
    var DirectLine: Integer:= LineMatching(Use, '^\s*Bump;');
    var Chain: string:= Summary(Fx, Db, 'LibCcUse.TCcUse.ChainBump');
    var Direct: string:= Summary(Fx, Db, 'LibCcUse.TCcUse.DirectBump');
    var Ext: TTwinRows:= Targets(Fx, Db, ChainLine);
    var Dx: TTwinRows:= Targets(Fx, Db, DirectLine);
    FRec.Add('c1 ChainBump carries no s', (Chain <> '<0 rows>') and not HasFlag(Chain, 's'), 'got ''' + Chain + '''');
    FRec.Add('c1 the continued-chain .Bump has no external_target', (Ext.Count = 1) and (Ext.Cell(0, 't') = ''), 'got ''' + Ext.Cell(0, 't') + ''' rows=' + IntToStr(Ext.Count));
    FRec.Add('c2 positive control: DirectBump carries s', HasFlag(Direct, 's'), 'got ''' + Direct + '''');
    FRec.Add('c2 the bare Bump binds externally to TLibCcList.Bump', (Dx.Count = 1) and (Dx.Cell(0, 't') = 'LibCcLib.TLibCcList.Bump'), 'got ''' + Dx.Cell(0, 't') + ''' rows=' + IntToStr(Dx.Count));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2n1ResolvePurityChainTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2n1ResolvePurityChainTest.N6PurityChainCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('N6PurityChainCheck', ['c1 ChainBump carries no s', 'c1 the continued-chain .Bump has no external_target', 'c2 positive control: DirectBump carries s', 'c2 the bare Bump binds externally to TLibCcList.Bump']);
  TDUnitX.RegisterTestFixture(TDLT2n1ResolvePurityChainTest);

end.
