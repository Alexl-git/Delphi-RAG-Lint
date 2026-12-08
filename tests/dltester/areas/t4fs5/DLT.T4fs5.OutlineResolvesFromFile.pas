unit DLT.T4fs5.OutlineResolvesFromFile;

/// <summary>Twin of run_outline_resolves_from_file.ps1: `outline --file X` must resolve a database the same way `resolve-dbs --in X` does (no "no project database resolves here" when resolve-dbs found one), a file in NO index is still REFUSED, and an explicit --db is honoured unchanged.</summary>
/// <remarks>Same 5 checks as the runner (1:1). The runner relied on the repo's own configured index and SKIPPED T1/T2 when its hermetic engine resolved nothing; the twin makes the premise real: a private engine copy whose own drag-lint.json names ONE scratch section (a fixture folder indexed with `index --all --config`), every call from a neutral scratch cwd so only the file-keyed membership probe can find the DB. No real DB is read. Category t4fs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_outline_resolves_from_file.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs5')]
  TDLT4fs5OutlineResolvesFromFileTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the calls once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1OutlineResolvesCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs1.Common;

const
  OutlSrc = 'unit uOutl;'#10#10'interface'#10#10'type'#10'  TOutl = class'#10'  public'#10'    procedure Probe;'#10'  end;'#10#10'procedure OutlFree;'#10#10'implementation'#10#10 +
    'procedure TOutl.Probe;'#10'begin'#10'end;'#10#10'procedure OutlFree;'#10'begin'#10'end;'#10#10'end.'#10;
  SymbolRx = '(?m)^\s*(unit|type|class|function|procedure|method)\b';

procedure TDLT4fs5OutlineResolvesFromFileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs5-outline');
  SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', PChar(Fx.P('no-defaults.json')));
  try
    Fx.Put('fix\src\uOutl.pas', OutlSrc);
    var Target: string:= Fx.P('fix\src\uOutl.pas');
    var Eng: string:= TT4s1.EngineCopy(Fx.P('eng'));
    var Manifest: string:= TPath.Combine(ExtractFileDir(Eng), 'drag-lint.json');
    TFile.WriteAllText(Manifest, '{"indexes":{"outDir":' + TT4fRpc.JStr(Fx.P('out')) + ',"sections":[{"name":"SecOutl","db":"outl.sqlite","include":[' + TT4fRpc.JStr(Fx.P('fix\src')) + ']}]}}'#13#10, TEncoding.ASCII);
    TDirectory.CreateDirectory(Fx.P('neutral'));
    var Neutral: string:= Fx.P('neutral');
    var Ix: TDLProcResult:= TDLProcess.Run(Eng, ['index', '--all', '--config', Manifest, '--jobs', '1'], Neutral, 180000);  // dl:ok large-magic-number@7d31 -- REVIEWED 2026-12-08 DTEST4F: hard timeout in ms, as TT3.Go's own default
    var Db: string:= Fx.P('out\outl.sqlite');
    FRec.Add('V the probe target exists', TFile.Exists(Target) and TFile.Exists(Db), Target + ' / index exit=' + IntToStr(Ix.ExitCode) + ' ' + Ix.Both.Substring(0, 200));
    var Rd: TDLProcResult:= TDLProcess.Run(Eng, ['resolve-dbs', '--in', Target], Neutral, 120000);  // dl:ok large-magic-number@c1e4 -- REVIEWED 2026-12-08 DTEST4F: hard timeout in ms
    var RdPaths: Integer:= 0;
    for var L: string in Rd.Both.Replace(#13#10, #10).Split([#10]) do
      if TRegEx.IsMatch(L, '\.sqlite\s*$') then
        Inc(RdPaths);
    var Ol: TDLProcResult:= TDLProcess.Run(Eng, ['outline', '--file', Target], Neutral, 120000);  // dl:ok large-magic-number@c1e4 -- REVIEWED 2026-12-08 DTEST4F: hard timeout in ms
    FRec.Add('T1 outline does NOT claim "no project database resolves here" when resolve-dbs found one', (RdPaths > 0) and not Ol.Both.Contains('no project database resolves here'),
      'resolve-dbs --in found ' + IntToStr(RdPaths) + ' db(s) for the same file:'#10 + Ol.Both);
    FRec.Add('T2 outline exits 0 and returns symbols for an indexed file', (Ol.ExitCode = 0) and TRegEx.IsMatch(Ol.Both, SymbolRx), 'exit=' + IntToStr(Ol.ExitCode) + #10 + Ol.Both);
    Fx.Put('ghost\uGhost.pas', 'unit uGhost;'#10#10'interface'#10#10'implementation'#10#10'end.'#10);
    var Gh: TDLProcResult:= TDLProcess.Run(Eng, ['outline', '--file', Fx.P('ghost\uGhost.pas')], Neutral, 120000);  // dl:ok large-magic-number@c1e4 -- REVIEWED 2026-12-08 DTEST4F: hard timeout in ms
    FRec.Add('T3 DISCRIMINATION a file in no index is REFUSED, not answered with an empty outline', Gh.ExitCode <> 0,
      'exit=' + IntToStr(Gh.ExitCode) + ' -- an unindexed file must not look like a file with no symbols:'#10 + Gh.Both);
    var Ex: TDLProcResult:= TDLProcess.Run(Eng, ['outline', '--file', Target, '--db', TT4fDb.Guard(Db)], Neutral, 120000);  // dl:ok large-magic-number@c1e4 -- REVIEWED 2026-12-08 DTEST4F: hard timeout in ms
    FRec.Add('T4 an explicit --db is honoured unchanged', (Ex.ExitCode = 0) and TRegEx.IsMatch(Ex.Both, SymbolRx), 'exit=' + IntToStr(Ex.ExitCode) + #10 + Ex.Both);
  finally
    SetEnvironmentVariable('DRAGLINT_CONTEXT_DEFAULTS', nil);
    Fx.Free;
  end;
end;

procedure TDLT4fs5OutlineResolvesFromFileTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs5OutlineResolvesFromFileTest.T1OutlineResolvesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OutlineResolvesCheck', ['V the probe target exists', 'T1 outline does NOT claim "no project database resolves here" when resolve-dbs found one',
    'T2 outline exits 0 and returns symbols for an indexed file', 'T3 DISCRIMINATION a file in no index is REFUSED, not answered with an empty outline',
    'T4 an explicit --db is honoured unchanged']);
  TDUnitX.RegisterTestFixture(TDLT4fs5OutlineResolvesFromFileTest);

end.
