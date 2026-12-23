unit DLT.T5bs2.RttiUnavailable;
// positive-control: rtti-unavailable

/// <summary>Twin of run_rtti_unavailable.ps1: the rtti-unavailable project rule fires on exactly the EXPECT lines with sub-kind and severity, ships ON, honours --enable, answers the same for lint &lt;file&gt;, and with the stand-in library index the LIBONLY line fires too.</summary>
/// <remarks>One test per Check of the runner. The engine is SPAWNED (TT3.Go); the lane engine carries no drag-lint.json, so the runner's Get-HermeticEngine copy is not needed. Category t5bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rtti_unavailable.ps1 twin.</summary>
  [TestFixture]
  [Category('t5bs2')]
  TDLT5bs2RttiUnavailableTest = class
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
    procedure T1RttiUnavailableCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs2.Common;

const
  CRule = 'rtti-unavailable';
  CDir = 'tests\lint-project\rtti-unavailable';
  CMinExpect = 10;

function RuleFindings(pFx: TC4Fx; const pArgs: array of string): TArray<TTwinFind>;
begin
  var A: TArray<string>:= ['lint-all'];
  for var S: string in pArgs do
    A:= A + [S];
  Result:= nil;
  for var F: TTwinFind in TT5.Json(pFx, A) do
    if F.Rule = CRule then
      Result:= Result + [F];
end;

function InObjects(const pAll: TArray<TTwinFind>): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if SameText(F.FileName, 'uRttiObjects.pas') then
      Result:= Result + [F];
end;

function Expected(const pFile, pTag: string): TArray<string>;
begin
  Result:= nil;
  var Ls: TArray<string>:= TFile.ReadAllLines(pFile, TEncoding.ASCII);
  for var I: Integer:= 0 to High(Ls) do
  begin
    var M: TMatch:= TRegEx.Match(Ls[I], '//\s*' + pTag + '\s+(\S+)\s+(\S+)');
    if M.Success then
      Result:= Result + [Format('%d %s %s', [I + 1, M.Groups[1].Value, M.Groups[2].Value])];
  end;
end;

function SortedKeys(const pKeys: TArray<string>): string;
begin
  var K: TArray<string>:= Copy(pKeys);
  TArray.Sort<string>(K);
  Result:= string.Join(' | ', K);
end;

function KeysOf(const pAll: TArray<TTwinFind>): string;
begin
  var K: TArray<string>:= nil;
  for var F: TTwinFind in pAll do
  begin
    var P: Integer:= F.Msg.IndexOf(':');
    K:= K + [Format('%d %s %s', [F.Line, (if P >= 0 then F.Msg.Substring(0, P) else F.Msg), F.Severity])];
  end;
  Result:= SortedKeys(K);
end;

function CountWhere(const pAll: TArray<TTwinFind>; const pMsg1, pMsg2, pSeverity: string): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
    if TRegEx.IsMatch(F.Msg, pMsg1, [roIgnoreCase]) and ((pMsg2 = '') or TRegEx.IsMatch(F.Msg, pMsg2, [roIgnoreCase])) and ((pSeverity = '') or SameText(F.Severity, pSeverity)) then
      Inc(Result);
end;

procedure TDLT5bs2RttiUnavailableTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5bs2rtti');
  try
    TT5.CopySrc(Fx, CDir, 'src');
    TT5.CopySrc(Fx, CDir + '\lib', 'lib');
    var Db: string:= Fx.P('rtti.sqlite');
    var LibDb: string:= Fx.P('library-rtti.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add('project index exits 0', Ix.ExitCode = 0, IntToStr(Ix.ExitCode));
    Ix:= TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]);
    FRec.Add('library index exits 0', Ix.ExitCode = 0, IntToStr(Ix.ExitCode));
    var Objects: string:= Fx.P('src\uRttiObjects.pas');
    var WantK: TArray<string>:= Expected(Objects, 'EXPECT');
    var LibK: TArray<string>:= Expected(Objects, 'LIBONLY');
    var Want: string:= SortedKeys(WantK);
    FRec.Add('CONTROL the fixture names expectations', (Length(WantK) >= CMinExpect) and (Length(LibK) = 1), Format('%d EXPECT, %d LIBONLY', [Length(WantK), Length(LibK)]));

    var Hits: TArray<TTwinFind>:= RuleFindings(Fx, ['--db', Db, '--library-db', 'none', '--rule', CRule]);
    var InObj: TArray<TTwinFind>:= InObjects(Hits);
    var Got: string:= KeysOf(InObj);
    FRec.Add('RUN 1 exactly the EXPECT lines fire, with sub-kind and severity', Got = Want, 'got [' + Got + '] want [' + Want + ']');
    FRec.Add('RUN 1 the clean unit stays silent', Length(Hits) = Length(InObj), IntToStr(Length(Hits) - Length(InObj)) + ' outside uRttiObjects.pas');
    FRec.Add('RUN 1 the enum message names the E2134 consequence', CountWhere(InObj, 'TGap', 'E2134', '') >= 1);
    { v240 ORMGEN24 (owner Q1): DefineProperties naming the property = streamed, so no finding at all (2.3: info) }
    FRec.Add('RUN 1 the DefineProperties case is silent (v240)', CountWhere(InObj, 'TObj\.Stamp\b', '', '') = 0);
    FRec.Add('RUN 1 FP-F2: a record the DefineProperties handler streams by its backing field is silent (v240)', CountWhere(InObj, 'TStamped\.When\b', '', '') = 0);

    var Off: TArray<TTwinFind>:= RuleFindings(Fx, ['--db', Db, '--library-db', 'none']);
    var OffGot: string:= KeysOf(InObjects(Off));
    FRec.Add('RUN 2 plain lint-all: the rule is ON by default (1.67 DEFAULTS167), exactly the RUN 1 findings', (Length(Off) = Length(Hits)) and (Length(Off) >= 1) and (OffGot = Want),
      Format('%d vs %d finding(s); got [%s]', [Length(Off), Length(Hits), OffGot]));

    var CliPas: string:= TDLPaths.Repo('src\cli\DRagLint.CLI.pas');
    if TFile.Exists(CliPas) and TFile.ReadAllText(CliPas).Contains('''' + CRule + '''') then
    begin
      var OnE: TArray<TTwinFind>:= RuleFindings(Fx, ['--db', Db, '--library-db', 'none', '--enable', CRule]);
      FRec.Add('RUN 3 --enable turns it on (same findings as --rule)', Length(OnE) = Length(Hits), Format('%d vs %d', [Length(OnE), Length(Hits)]));
    end
    else
      FRec.Add('RUN 3 --enable turns it on (same findings as --rule)', True, 'SKIP: DRagLint.CLI.pas does not name the rule (the runner skips too)');

    var OneF: TArray<TTwinFind>:= nil;
    for var F: TTwinFind in TT5.Json(Fx, ['lint', Objects, '--db', Db, '--library-db', 'none', '--rule', CRule]) do
      if F.Rule = CRule then
        OneF:= OneF + [F];
    var OneGot: string:= KeysOf(OneF);
    FRec.Add('RUN 4 lint <file> --rule: the same findings', OneGot = Want, 'got [' + OneGot + ']');

    var LibGot: string:= KeysOf(InObjects(RuleFindings(Fx, ['--db', Db, '--db', LibDb, '--rule', CRule])));
    var LibExpect: string:= SortedKeys(WantK + LibK);
    FRec.Add('RUN 5 with the library: the LIBONLY record property fires too, TViaLib stays silent', LibGot = LibExpect, 'got [' + LibGot + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT5bs2RttiUnavailableTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5bs2RttiUnavailableTest.T1RttiUnavailableCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RttiUnavailableCheck', ['project index exits 0', 'library index exits 0', 'CONTROL the fixture names expectations',
    'RUN 1 exactly the EXPECT lines fire, with sub-kind and severity', 'RUN 1 the clean unit stays silent', 'RUN 1 the enum message names the E2134 consequence',
    'RUN 1 the DefineProperties case is silent (v240)', 'RUN 1 FP-F2: a record the DefineProperties handler streams by its backing field is silent (v240)',
    'RUN 2 plain lint-all: the rule is ON by default (1.67 DEFAULTS167), exactly the RUN 1 findings', 'RUN 3 --enable turns it on (same findings as --rule)',
    'RUN 4 lint <file> --rule: the same findings', 'RUN 5 with the library: the LIBONLY record property fires too, TViaLib stays silent']);
  TDUnitX.RegisterTestFixture(TDLT5bs2RttiUnavailableTest);

end.
