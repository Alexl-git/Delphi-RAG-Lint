unit DLT.V240fpfix245.SinkCreate;

/// <summary>2.4 FPFIX24-5 P1: a taint sink named Create (regex, ssrf, path) matches only the catalogued API type; `Exception.Create(Tainted)`
/// is not a sink. Fixture tests\lint-project\taint-sink-create\uSinkCreate.pas: a `// CLEAN rule` line carries no taint finding of
/// the three rules; a `// FIRES rule` line carries exactly one (TRegEx.Create, THTTPClient.Get, TFileStream.Create).
/// Category v240fpfix245.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One test per check: index, marker counts, one check per CLEAN line and one per FIRES line.</summary>
  [TestFixture]
  [Category('v240fpfix245')]
  TDLTV240SinkCreateTest = class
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
    procedure T1V240SinkCreateCheck(const pId: string);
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
  CFixture = 'tests\lint-project\taint-sink-create\uSinkCreate.pas';
  CRules = 'taint-regex-injection,taint-ssrf,taint-path-traversal';
  CMarkRx = '//\s*(CLEAN|FIRES)\s+(taint-[a-z-]+)';
  CCleanCount = 7;
  CFiresCount = 4;

type
  /// <summary>One marker line of the fixture.</summary>
  TMark = record
    Line: Integer;
    Fires: Boolean;
    Rule: string;
  end;

/// <summary>The marker lines of the fixture, in file order.</summary>
function Marks(const pLines: TArray<string>): TArray<TMark>;
begin
  Result:= nil;
  var Rx: TRegEx:= TRegEx.Create(CMarkRx);
  for var I: Integer:= 0 to High(pLines) do
  begin
    var M: TMatch:= Rx.Match(pLines[I]);
    if not M.Success then Continue;
    var K: TMark;
    K.Line:= I + 1;
    K.Fires:= M.Groups[1].Value = 'FIRES';
    K.Rule:= M.Groups[2].Value;
    Result:= Result + [K];
  end;
end;

/// <summary>The check ids, built from the fixture's marker lines.</summary>
/// <returns>The ids.</returns>
function CheckIds: TArray<string>;
begin
  Result:= ['fixture index built', Format('fixture names %d CLEAN and %d FIRES lines', [CCleanCount, CFiresCount])];
  for var K: TMark in Marks(TFile.ReadAllLines(TDLPaths.Repo(CFixture))) do
    if K.Fires then Result:= Result + ['line ' + K.Line.ToString + ' (positive control): one ' + K.Rule]
    else Result:= Result + ['line ' + K.Line.ToString + ' (host / other field): no ' + K.Rule];
end;

/// <summary>The findings of rule pRule on one line.</summary>
function At(const pAll: TArray<TTwinFind>; const pRule: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if (F.Rule = pRule) and (F.Line = pLine) then Inc(Result);
end;

procedure TDLTV240SinkCreateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240fpfix245');
  try
    var Unit1: string:= TDLPaths.Repo(CFixture);
    Fx.Put('src\uSinkCreate.pas', TFile.ReadAllText(Unit1, TEncoding.ASCII));
    var Db: string:= Fx.P('sc.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Ids: TArray<string>:= CheckIds;
    FRec.Add(Ids[0], TFile.Exists(Db), 'no db');
    Fx.Put('empty.json', '{}');
    var Found: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint-all', '--db', Db, '--library-db', 'none', '--config',
      Fx.P('empty.json'), '--rule', CRules, '--json', '--quiet']).StdOut);
    var All: TArray<TMark>:= Marks(TFile.ReadAllLines(Unit1));
    var Cln: Integer:= 0;
    for var K: TMark in All do
      if not K.Fires then Inc(Cln);
    FRec.Add(Ids[1], (Cln = CCleanCount) and (Length(All) - Cln = CFiresCount), Format('clean=%d fires=%d', [Cln, Length(All) - Cln]));
    for var I: Integer:= 0 to High(All) do
    begin
      var N: Integer:= At(Found, All[I].Rule, All[I].Line);
      if not All[I].Fires then N:= At(Found, 'taint-regex-injection', All[I].Line) + At(Found, 'taint-ssrf', All[I].Line) + At(Found, 'taint-path-traversal', All[I].Line);
      FRec.Add(Ids[I + 2], N = (if All[I].Fires then 1 else 0), Format('count=%d', [N]));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240SinkCreateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240SinkCreateTest.T1V240SinkCreateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V240SinkCreateCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV240SinkCreateTest);

end.
