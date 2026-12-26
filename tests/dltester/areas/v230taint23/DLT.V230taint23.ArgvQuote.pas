unit DLT.V230taint23.ArgvQuote;

/// <summary>2.3 TAINT23 (FPTAINTQUOTE23): an argv-quoting sanitiser (QuoteArg) clears taint-command-injection at a no-shell
/// CreateProcess sink, and only there.</summary>
/// <remarks>
/// <para>Fixture tests\lint-project\taint-argv\uArgvQuote.pas: lines tagged // CLEAN carry no taint-command-injection finding
/// (quoted argument into CreateProcess, directly and through a helper the ShellExecute site shares, so a memoised summary cannot
/// leak between the two sink kinds); lines tagged // FIRES carry exactly one, severity hint (2.8: the user's own command line) -- the positive controls: unquoted
/// text into CreateProcess, quoted text into ShellExecute, quoted text into a command line that starts cmd /c or powershell.</para>
/// <para>The fixture is indexed into a scratch DB and linted by the spawned engine (DLTESTER_ENGINE_EXE). Category v230taint23.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One test per check: index, marker counts, one check per CLEAN line and one per FIRES line.</summary>
  [TestFixture]
  [Category('v230taint23')]
  TDLTV230ArgvQuoteTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, lints it and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V230ArgvQuoteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  CFixture = 'tests\lint-project\taint-argv\uArgvQuote.pas';
  CRule = 'taint-command-injection';
  CCleanRx = '//\s*CLEAN';
  CFiresRx = '//\s*FIRES';
  CCleanCount = 2;
  CFiresCount = 5;

/// <summary>1-based lines of the fixture carrying a marker comment.</summary>
function MarkerLines(const pLines: TArray<string>; const pRe: string): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], pRe) then
      Result:= Result + [I + 1];
end;

/// <summary>The check ids, built from the fixture's marker lines.</summary>
/// <returns>The ids.</returns>
function CheckIds: TArray<string>;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(CFixture));
  Result:= ['fixture index built', Format('fixture names %d CLEAN and %d FIRES lines', [CCleanCount, CFiresCount])];
  for var N: Integer in MarkerLines(Lines, CCleanRx) do
    Result:= Result + ['line ' + N.ToString + ' (quoted, no shell): no finding'];
  for var N: Integer in MarkerLines(Lines, CFiresRx) do
    Result:= Result + ['line ' + N.ToString + ' (positive control): one finding, severity hint'];
end;

/// <summary>The findings of the rule on one line.</summary>
function At(const pAll: TArray<TTwinFind>; pLine: Integer): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if (F.Rule = CRule) and (F.Line = pLine) then
      Result:= Result + [F];
end;

procedure TDLTV230ArgvQuoteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v230argv');
  try
    var Unit1: string:= TDLPaths.Repo(CFixture);
    Fx.Put('src\uArgvQuote.pas', TFile.ReadAllText(Unit1, TEncoding.ASCII));
    var Db: string:= Fx.P('argv.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Ids: TArray<string>:= CheckIds;
    FRec.Add(Ids[0], TFile.Exists(Db), 'no db');
    Fx.Put('empty.json', '{}');
    var Found: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint-all', '--db', Db, '--library-db', 'none', '--config', Fx.P('empty.json'),
      '--rule', CRule, '--json', '--quiet']).StdOut);
    var Lines: TArray<string>:= TFile.ReadAllLines(Unit1);
    var Cln: TArray<Integer>:= MarkerLines(Lines, CCleanRx);
    var Frs: TArray<Integer>:= MarkerLines(Lines, CFiresRx);
    FRec.Add(Ids[1], (Length(Cln) = CCleanCount) and (Length(Frs) = CFiresCount), Format('clean=%d fires=%d', [Length(Cln), Length(Frs)]));
    var K: Integer:= 2;
    for var N: Integer in Cln do
    begin
      var At1: TArray<TTwinFind>:= At(Found, N);
      FRec.Add(Ids[K], Length(At1) = 0, Format('count=%d', [Length(At1)]));
      Inc(K);
    end;
    for var N: Integer in Frs do
    begin
      var At2: TArray<TTwinFind>:= At(Found, N);
      FRec.Add(Ids[K], (Length(At2) = 1) and (At2[0].Severity = 'hint'), Format('count=%d', [Length(At2)]));
      Inc(K);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV230ArgvQuoteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV230ArgvQuoteTest.T1V230ArgvQuoteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V230ArgvQuoteCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV230ArgvQuoteTest);

end.
