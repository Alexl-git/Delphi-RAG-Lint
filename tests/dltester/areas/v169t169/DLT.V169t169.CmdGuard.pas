unit DLT.V169t169.CmdGuard;

/// <summary>1.69 TEST169 twin of tests\autotest\run_v168_FP151_5_cmdguard.ps1 (FP151-5, owner ruling OQ10), check for check.</summary>
/// <remarks>
/// <para>FileExists is no sanitizer for CWE-78, but a taint-command-injection sink whose tainted value is guarded by FileExists /
/// DirectoryExists / TFile.Exists earlier in the sink routine is reported at severity hint; an unguarded one stays error.</para>
/// <para>Fixture tests\lint-project\taint-cmdguard\uCmdGuard.pas (// GUARDED / // UNGUARDED lines), indexed into a scratch DB; the
/// engine is spawned (DLTESTER_ENGINE_EXE). Check ids carry the fixture line numbers, as the runner's names do. Category v169t169.</para>
/// </remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One test per runner check: index, count of marker lines, T1/T3 per guarded line, T2 per unguarded line.</summary>
  [TestFixture]
  [Category('v169t169')]
  TDLTV169CmdGuardTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, lints it and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id (the runner's check name).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V169CmdGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  CFixture = 'tests\lint-project\taint-cmdguard\uCmdGuard.pas';
  CRule = 'taint-command-injection';

/// <summary>1-based lines of the fixture carrying a marker comment.</summary>
function MarkerLines(const pLines: TArray<string>; const pRe: string): TArray<Integer>;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], pRe, [roIgnoreCase]) then
      Result:= Result + [I + 1];
end;

/// <summary>The check ids in the runner's order, built from the fixture's marker lines.</summary>
/// <returns>The ids.</returns>
function CheckIds: TArray<string>;
begin
  var Lines: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(CFixture));
  Result:= ['fixture index built', 'fixture names 3 GUARDED and 2 UNGUARDED lines'];
  for var N: Integer in MarkerLines(Lines, '//\s*GUARDED') do
    Result:= Result + ['T1 line ' + N.ToString + ' (guarded): one finding, severity hint',
      'T3 line ' + N.ToString + ' message names the FileExists guard'];
  for var N: Integer in MarkerLines(Lines, '//\s*UNGUARDED') do
    Result:= Result + ['T2 line ' + N.ToString + ' (positive control, unguarded): one finding, severity error'];
end;

/// <summary>The findings of the rule on one line.</summary>
function At(const pAll: TArray<TTwinFind>; pLine: Integer): TArray<TTwinFind>;
begin
  Result:= nil;
  for var F: TTwinFind in pAll do
    if (F.Rule = CRule) and (F.Line = pLine) then
      Result:= Result + [F];
end;

procedure TDLTV169CmdGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v169cmdg');
  try
    var Unit1: string:= TDLPaths.Repo(CFixture);
    Fx.Put('src\uCmdGuard.pas', TFile.ReadAllText(Unit1, TEncoding.ASCII));
    var Db: string:= Fx.P('cmdguard.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Ids: TArray<string>:= CheckIds;
    FRec.Add(Ids[0], TFile.Exists(Db), 'no db');
    Fx.Put('empty.json', '{}');
    var Found: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, ['lint-all', '--db', Db, '--library-db', 'none', '--config', Fx.P('empty.json'),
      '--rule', CRule, '--json', '--quiet']).StdOut);
    var Lines: TArray<string>:= TFile.ReadAllLines(Unit1);
    var Grd: TArray<Integer>:= MarkerLines(Lines, '//\s*GUARDED');
    var Ung: TArray<Integer>:= MarkerLines(Lines, '//\s*UNGUARDED');
    FRec.Add(Ids[1], (Length(Grd) = 3) and (Length(Ung) = 2), Format('grd=%d ung=%d', [Length(Grd), Length(Ung)]));  // dl:ok magic-literal@d19b -- REVIEWED 2026-12-12 FIX-INT1: the fixture's planted marker counts, ported verbatim from the runner check
    var K: Integer:= 2;
    for var N: Integer in Grd do
    begin
      var At1: TArray<TTwinFind>:= At(Found, N);
      FRec.Add(Ids[K], (Length(At1) = 1) and (At1[0].Severity = 'hint'), Format('count=%d', [Length(At1)]));
      FRec.Add(Ids[K + 1], (Length(At1) = 1) and At1[0].Msg.Contains('FileExists'), Format('count=%d', [Length(At1)]));
      Inc(K, 2);
    end;
    for var N: Integer in Ung do
    begin
      var At2: TArray<TTwinFind>:= At(Found, N);
      FRec.Add(Ids[K], (Length(At2) = 1) and (At2[0].Severity = 'error'), Format('count=%d', [Length(At2)]));
      Inc(K);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV169CmdGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV169CmdGuardTest.T1V169CmdGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V169CmdGuardCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV169CmdGuardTest);

end.