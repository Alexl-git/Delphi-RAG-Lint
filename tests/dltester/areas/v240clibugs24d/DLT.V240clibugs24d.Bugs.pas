unit DLT.V240clibugs24d.Bugs;

/// <summary>2.4 row CLIBUGS24-D: (a) `workspace status` counts the files of a project entered as a .dproj (it matched the
/// path prefix "X.dproj\", which no stored path has, so every project printed 0); (b) a one-column seed CSV with a
/// stray blank line at its end loaded a NULL row into its NOT NULL key column and failed the build.</summary>
/// <remarks>Category v240clibugs24d. (a) runs `workspace index` then `workspace status` on a scratch workspace (P1.dproj entry
/// with 2 units, P2.dproj in another folder; the shared index takes the first project only). (b) runs repo regen-build against a PRIVATE embedded Firebird 4 copied into
/// the fixture folder (FIREBIRD restored afterwards); without Firebird 4 the (b) tests pass with a SKIP. Controls: the second
/// project (a folder with no indexed file shows 0), an INTERIOR blank line of a one-column file (still a NULL row), a clean one-column file.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The two CLI bug checks.</summary>
  [TestFixture]
  [Category('v240clibugs24d')]
  TDLV240clibugs24dBugs = class
  strict private
    FStatus: string;
    FSkipped: Boolean;
    FTrailingRows: string;
    FInteriorRows: string;
    FCleanRows: string;
  public
    /// <summary>Runs the workspace index/status once and the three regen-builds once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>RED on the base (prints 0): the .dproj entry shows its 2 files.</summary>
    [Test] procedure StatusCountsTheFilesOfADprojEntry;
    /// <summary>Control: a second .dproj entry in another folder (the shared index holds one project only, so none of its files are there) shows 0, so an entry counts only its own folder.</summary>
    [Test] procedure StatusDoesNotCountAnotherFoldersFiles;
    /// <summary>RED on the base (build fails on NULL): a trailing blank line of a one-column seed loads the 2 real rows only.</summary>
    [Test] procedure TrailingBlankLineOfOneColumnSeedIsNotARow;
    /// <summary>Control: an interior blank line of a one-column seed is still a NULL row (3 rows, 1 NULL).</summary>
    [Test] procedure InteriorBlankLineStaysANullRow;
    /// <summary>Control: a clean one-column seed loads its 2 rows.</summary>
    [Test] procedure CleanOneColumnSeedLoads;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  FB_CANDIDATES: array[0..1] of string = ('C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0');  // dl:ok hardcoded-absolute-path@4f6e -- REVIEWED 2026-12-23 CLIBUGS24-D: installed-Firebird probe, nothing is written there
  ISQL_TIMEOUT_MS = 120000;
  MAX_ERR_CHARS = 300;

function FbHome: string;
begin
  Result:= '';
  for var C: string in FB_CANDIDATES do
    if TFile.Exists(TPath.Combine(C, 'plugins\engine13.dll')) then
      Exit(C);
end;

procedure NewEmbed(const pSrc, pTarget: string);
begin
  for var D: string in [pTarget, TPath.Combine(pTarget, 'plugins'), TPath.Combine(pTarget, 'intl'), TPath.Combine(pTarget, 'tzdata')] do
    TDirectory.CreateDirectory(D);
  for var N: string in ['fbclient.dll', 'firebird.msg', 'ib_util.dll', 'plugins.conf', 'isql.exe'] do
    TFile.Copy(TPath.Combine(pSrc, N), TPath.Combine(pTarget, N), True);
  for var F: string in TDirectory.GetFiles(pSrc) do
    if TRegEx.IsMatch(TPath.GetFileName(F), '^(icu|msvcp|vcruntime|zlib)', [roIgnoreCase]) then
      TFile.Copy(F, TPath.Combine(pTarget, TPath.GetFileName(F)), True);
  TFile.Copy(TPath.Combine(pSrc, 'plugins\engine13.dll'), TPath.Combine(pTarget, 'plugins\engine13.dll'), True);
  for var F: string in TDirectory.GetFiles(TPath.Combine(pSrc, 'intl')) do
    TFile.Copy(F, TPath.Combine(pTarget, 'intl\' + TPath.GetFileName(F)), True);
  for var F: string in TDirectory.GetFiles(TPath.Combine(pSrc, 'tzdata')) do
    TFile.Copy(F, TPath.Combine(pTarget, 'tzdata\' + TPath.GetFileName(F)), True);
  TFile.WriteAllText(TPath.Combine(pTarget, 'firebird.conf'), 'Providers = Engine13'#13#10'ServerMode = Super'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pTarget, 'databases.conf'), '', TEncoding.ASCII);
end;

/// <summary>Row count and NULL count of T as 'rows/nulls', or 'no build'.</summary>
function Rows(const pIsql, pWork, pDb, pTable: string): string;
begin
  var F: string:= TPath.Combine(pWork, 'q-' + pTable + '.sql');
  TFile.WriteAllText(F, 'SELECT ''R='' || CAST(COUNT(*) AS VARCHAR(10)) || '' N='' || CAST(COUNT(*) - COUNT(ID) AS VARCHAR(10)) FROM ' + pTable + ';'#13#10, TEncoding.ASCII);
  var M: TMatch:= TRegEx.Match(TDLProcess.Run(pIsql, ['-q', '-user', 'SYSDBA', '-password', 'masterkey', '-i', F, pDb], pWork, ISQL_TIMEOUT_MS).Both,
    'R=(\d+) N=(\d+)');
  Result:= (if M.Success then M.Groups[1].Value + '/' + M.Groups[2].Value else 'unreadable');
end;

/// <summary>Builds a target from a one-table seed folder and reads the table back.</summary>
/// <param name="pFx">Scratch folder.</param>
/// <param name="pIsql">isql of the private embedded Firebird.</param>
/// <param name="pTable">Table name (also the seed file name).</param>
/// <param name="pIdDef">Definition of the ID column.</param>
/// <param name="pCsv">Seed text.</param>
/// <returns>'rows/nulls' of the target table, or 'build failed' plus the engine output.</returns>
function SeedRows(pFx: TC4Fx; const pIsql, pTable, pIdDef, pCsv: string): string;
begin
  var Seed: string:= pFx.P('seed-' + pTable);
  TDirectory.CreateDirectory(Seed);
  pFx.Put('s-' + pTable + '.sql', 'CREATE TABLE ' + pTable + ' (' + pIdDef + ');'#13#10);
  pFx.Put('seed-' + pTable + '\' + pTable + '.csv', pCsv);
  var R: string:= pFx.P(pTable + '.dlrepo');
  var T: string:= pFx.P(pTable + '.fdb');
  var Last: TDLProcResult;
  Last:= TT3.Go(pFx, ['repo', 'init', '--repo', R]);
  if Last.ExitCode = 0 then
    Last:= TT3.Go(pFx, ['repo', 'seed-fb', '--repo', R, '--ddl', pFx.P('s-' + pTable + '.sql'), '--apply']);
  if Last.ExitCode = 0 then
    Last:= TT3.Go(pFx, ['repo', 'regen-plan', '--repo', R, '--seed-dir', Seed, '--output', pFx.P('plan-' + pTable)]);
  if Last.ExitCode = 0 then
    Last:= TT3.Go(pFx, ['repo', 'regen-build', '--plan-dir', pFx.P('plan-' + pTable), '--seed-dir', Seed,
      '--target', 'Database=' + T + ';User_Name=SYSDBA;Password=masterkey', '--apply']);  // dl:ok hardcoded-connection-string -- REVIEWED 2026-12-23 CLIBUGS24-D: private embedded Firebird scratch database with the test SYSDBA login
  if Last.ExitCode <> 0 then
    Exit('build failed: ' + Copy(Last.Both.Trim, 1, MAX_ERR_CHARS));
  Result:= Rows(pIsql, pFx.Work, T, pTable);
end;
procedure TDLV240clibugs24dBugs.SetupFixture;
begin
  // (a) workspace
  var Fx: TC4Fx:= TC4Fx.Create('v240cb24dws');
  try
    Fx.Put('ws\.drag-lint-workspace.json', '{"name":"w","shared_db":"shared.sqlite","projects":[{"path":"P1\\P1.dproj"},{"path":"P2\\P2.dproj"}]}');
    Fx.Put('ws\P1\P1.dproj', '<Project><ItemGroup><DCCReference Include="U1.pas"/><DCCReference Include="U2.pas"/></ItemGroup></Project>');
    Fx.Put('ws\P1\U1.pas', 'unit U1;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    Fx.Put('ws\P1\U2.pas', 'unit U2;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    Fx.Put('ws\P2\P2.dproj', '<Project><ItemGroup><DCCReference Include="U3.pas"/></ItemGroup></Project>');
    Fx.Put('ws\P2\U3.pas','unit U3;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10);
    var Cfg: string:= Fx.P('ws\.drag-lint-workspace.json');
    TT3.Go(Fx, ['workspace', 'index', '--config', Cfg]);
    FStatus:= TT3.Go(Fx, ['workspace', 'status', '--config', Cfg]).Both;
  finally
    Fx.Free;
  end;
  // (b) one-column seeds: one repo + build per table, so a failing table cannot hide the controls
  var Fb: string:= FbHome;
  FSkipped:= Fb = '';
  if FSkipped then
    Exit;
  Fx:= TC4Fx.Create('v240cb24dseed');
  var Saved: string:= GetEnvironmentVariable('FIREBIRD');
  try
    var Embed: string:= TPath.Combine(Fx.Work, 'fb');
    NewEmbed(Fb, Embed);
    SetEnvironmentVariable('FIREBIRD', PChar(Embed));
    var Isql: string:= TPath.Combine(Embed, 'isql.exe');
    FTrailingRows:= SeedRows(Fx, Isql, 'T_TRAIL', 'ID BIGINT NOT NULL PRIMARY KEY', 'ID'#13#10'3'#13#10'7'#13#10#13#10);
    FInteriorRows:= SeedRows(Fx, Isql, 'T_INNER', 'ID BIGINT', 'ID'#13#10'3'#13#10#13#10'7'#13#10);
    FCleanRows:= SeedRows(Fx, Isql, 'T_CLEAN', 'ID BIGINT NOT NULL PRIMARY KEY', 'ID'#13#10'3'#13#10'7'#13#10);
  finally
    SetEnvironmentVariable('FIREBIRD', (if Saved = '' then nil else PChar(Saved)));
    Fx.Free;
  end;
end;

procedure TDLV240clibugs24dBugs.StatusCountsTheFilesOfADprojEntry;
begin
  Assert.IsTrue(TRegEx.IsMatch(FStatus, 'P1\\P1\.dproj\s+2 file\(s\)'), 'workspace status of the .dproj entry (2 units): ' + FStatus);
end;

procedure TDLV240clibugs24dBugs.StatusDoesNotCountAnotherFoldersFiles;
begin
  Assert.IsTrue(TRegEx.IsMatch(FStatus, 'P2\\P2\.dproj\s+0 file\(s\)'), 'workspace status of the second .dproj entry (a folder that holds none of the indexed files): ' + FStatus);
end;

procedure TDLV240clibugs24dBugs.TrailingBlankLineOfOneColumnSeedIsNotARow;
begin
  if FSkipped then
    Assert.Pass('SKIP: no Firebird 4 on this machine')
  else
    Assert.AreEqual('2/0', FTrailingRows, 'T_TRAIL rows/nulls');
end;

procedure TDLV240clibugs24dBugs.InteriorBlankLineStaysANullRow;
begin
  if FSkipped then
    Assert.Pass('SKIP: no Firebird 4 on this machine')
  else
    Assert.AreEqual('3/1', FInteriorRows, 'T_INNER rows/nulls');
end;

procedure TDLV240clibugs24dBugs.CleanOneColumnSeedLoads;
begin
  if FSkipped then
    Assert.Pass('SKIP: no Firebird 4 on this machine')
  else
    Assert.AreEqual('2/0', FCleanRows, 'T_CLEAN rows/nulls');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240clibugs24dBugs);

end.
