unit DLT.FbScratch;

/// <summary>The ONE scratch-Firebird helper of the DLTester twins (first made as FirebirdEmbed.ps1 and
/// FirebirdScratch.ps1): a private embedded Firebird 4 copied into a scratch folder, and scratch databases created with it.</summary>
/// <remarks>Safety contract: the copy runs with `Providers = Engine13` and an empty databases.conf, so it opens local files only -
/// no server, no alias, no network database. No connection string is ever read from the environment (DL_TEST_FB_CONNECTION is
/// ignored). Each engine child must run between UseEmbed and RestoreEnv, or be given FIREBIRD by the caller. Files are
/// written only under the folders the caller passes; the caller owns them. No state; UseEmbed changes the process environment,
/// so it is not thread-safe.</remarks>

interface

uses
  System.SysUtils;

const
  /// <summary>Password of every scratch connection string; a twin asserts that no engine output holds it.</summary>
  FB_SCRATCH_PASSWORD = 'masterkey';  // dl:ok hardcoded-credential@d199 -- REVIEWED 2026-12-23 PS26-02A: login of a private embedded database the test itself creates in its scratch folder; no project or user database

type
  /// <summary>Raised when an installed Firebird 4 is present but the scratch database could not be created.</summary>
  EDLFbScratch = class(Exception);

  /// <summary>Static helpers for a private embedded Firebird 4 and its scratch databases.</summary>
  TDLFbScratch = class
  public
    /// <summary>The installed Firebird 4 the private copy is made from (read only).</summary>
    /// <returns>Its folder (the one holding plugins\engine13.dll), or '' when none is installed: the only reason a twin may SKIP.</returns>
    /// <remarks>For the 32-bit engine an installation counts only when it has the 32-bit engine13.dll too (its WOW64 folder); without it the tests skip and stderr says why.</remarks>
    class function Home: string;
    /// <summary>Copies client, engine and isql of the installed Firebird 4 into pTarget and writes its firebird.conf.</summary>
    /// <param name="pTarget">Folder to create.</param>
    /// <returns>pTarget, or '' when no Firebird 4 is installed (nothing is created then).</returns>
    /// <remarks>For the 32-bit engine a second, 32-bit root is made in its x86 folder, from WOW64. It has no intl folder (Firebird ships fbintl.dll there for 64 bits only):
    /// UTF8, ASCII, NONE and OCTETS work, a WIN125x column does not.</remarks>
    class function Embed(const pTarget: string): string;
    /// <summary>Where a copy of the engine stands beside a client it can load.</summary>
    /// <param name="pEmbed">Folder made by Embed.</param>
    /// <returns>pEmbed; its x86 folder when the engine under test is the 32-bit one. isql.exe always stands in pEmbed.</returns>
    class function EngineDir(const pEmbed: string): string;
    /// <summary>A connection string of CreateDb for a 64-bit test program.</summary>
    /// <param name="pConnection">The string for the engine.</param>
    /// <returns>The same with the 64-bit client; unchanged when the engine is the 64-bit one.</returns>
    class function For64Bit(const pConnection: string): string;
    /// <summary>Creates a scratch database by running a repo SQL script through the private isql.</summary>
    /// <param name="pEmbed">Folder made by Embed.</param>
    /// <param name="pDb">Path of the database file to create.</param>
    /// <param name="pScript">Script path relative to the repo root; it starts with CREATE DATABASE and names the file as @DB@ or $FDB$.</param>
    /// <returns>The connection string of the new database, with VendorLib = the private fbclient.dll the engine under test can load.</returns>
    /// <exception cref="EDLFbScratch">isql did not create the database, or reported an error in the script.</exception>
    class function CreateDb(const pEmbed, pDb, pScript: string): string;
    /// <summary>Embed + CreateDb of the live field-repository schema (tests\fixtures\fieldrepo\fbscratch\schema.sql).</summary>
    /// <param name="pWork">Scratch folder.</param>
    /// <param name="pEmbed">Receives the embedded folder, '' when no Firebird 4 is installed.</param>
    /// <returns>The connection string, or '' when no Firebird 4 is installed.</returns>
    /// <exception cref="EDLFbScratch">The database was not created.</exception>
    class function SchemaDb(const pWork: string; out pEmbed: string): string;
    /// <summary>Points FIREBIRD at the private copy for every child started from now on.</summary>
    /// <param name="pEmbed">Folder made by Embed.</param>
    /// <returns>The previous value, for RestoreEnv.</returns>
    class function UseEmbed(const pEmbed: string): string;
    /// <summary>Puts FIREBIRD back; '' removes the variable.</summary>
    /// <param name="pSaved">The value UseEmbed returned.</param>
    class procedure RestoreEnv(const pSaved: string);
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Companions,
  DLT.FbTurn,
  DLT.Paths,
  DLT.Process,
  DLT.Temp;

const
  ENV_FIREBIRD = 'FIREBIRD';
  ENGINE_DLL = 'plugins\engine13.dll';
  WOW64 = 'WOW64';  // the folder of an installed Firebird with its 32-bit half
  ISQL_TIMEOUT_MS = 120_000;
  FB_HOMES: array[0..1] of string = ('C:\Firebird\Firebird_4_0', 'C:\Program Files\Firebird\Firebird_4_0');  // dl-hyg:ok the two Firebird 4 install folders lib\FirebirdEmbed.ps1 probes; copied FROM only  dl:ok hardcoded-absolute-path@2ea9 -- REVIEWED 2026-12-23 PS26-02A: the install folders the retired helper probed; probed with FileExists, never written
  FB_FILES: array[0..4] of string = ('fbclient.dll', 'firebird.msg', 'ib_util.dll', 'plugins.conf', 'isql.exe');
  FB_DIRS: array[0..1] of string = ('intl', 'tzdata');
  FB_CONF = 'Providers = Engine13'#13#10'ServerMode = Super'#13#10'DefaultDbCachePages = 256'#13#10;

class function TDLFbScratch.Home: string;
begin
  Result:= '';
  for var H: string in FB_HOMES do
    if TFile.Exists(TPath.Combine(H, ENGINE_DLL)) then
    begin
      if not TDLCompanions.EngineIs32Bit or TFile.Exists(TPath.Combine(TPath.Combine(H, WOW64), ENGINE_DLL)) then
        Exit(H);
      TDLTemp.Say('MISSING-INPUT ' + TPath.Combine(TPath.Combine(H, WOW64), ENGINE_DLL) + ' is not there: the 32-bit engine cannot open a scratch database, the checks with one are skipped');
    end;
end;

{ The 32-bit root for the 32-bit engine; message file, time zones and plugins.conf are the same for both. }
procedure EmbedX86(const pSrc, pTarget: string);
begin
  var Half: string:= TPath.Combine(pTarget, FB_X86);
  var Source: string:= TPath.Combine(pSrc, WOW64);
  TDirectory.CreateDirectory(TPath.Combine(Half, 'plugins'));
  for var F: string in TDirectory.GetFiles(Source, '*.dll') do
    TFile.Copy(F, TPath.Combine(Half, TPath.GetFileName(F)), True);
  TFile.Copy(TPath.Combine(Source, ENGINE_DLL), TPath.Combine(Half, ENGINE_DLL), True);
  for var N: string in ['firebird.msg', 'plugins.conf'] do
    TFile.Copy(TPath.Combine(pSrc, N), TPath.Combine(Half, N), True);
  TDirectory.Copy(TPath.Combine(pSrc, 'tzdata'), TPath.Combine(Half, 'tzdata'));
  TFile.WriteAllText(TPath.Combine(Half, 'firebird.conf'), FB_CONF, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Half, 'databases.conf'), '', TEncoding.ASCII);
end;

class function TDLFbScratch.EngineDir(const pEmbed: string): string;
begin
  Result:= if TDLCompanions.EngineIs32Bit then TPath.Combine(pEmbed, FB_X86) else pEmbed;
end;

class function TDLFbScratch.For64Bit(const pConnection: string): string;
begin
  Result:= pConnection.Replace('\' + FB_X86 + '\fbclient.dll', '\fbclient.dll');
end;

class function TDLFbScratch.Embed(const pTarget: string): string;
begin
  var Src: string:= Home;
  if Src = '' then
    Exit('');
  TDLFbTurn.Take;  { one tester process of the PC at a time, until the fixture ends }
  TDirectory.CreateDirectory(TPath.Combine(pTarget, 'plugins'));
  for var N: string in FB_FILES do
    TFile.Copy(TPath.Combine(Src, N), TPath.Combine(pTarget, N), True);
  var Runtime: TRegEx:= TRegEx.Create('^(icu|msvcp|vcruntime|zlib)', [roIgnoreCase]);
  for var F: string in TDirectory.GetFiles(Src) do
    if Runtime.IsMatch(TPath.GetFileName(F)) then
      TFile.Copy(F, TPath.Combine(pTarget, TPath.GetFileName(F)), True);
  TFile.Copy(TPath.Combine(Src, ENGINE_DLL), TPath.Combine(pTarget, ENGINE_DLL), True);
  for var D: string in FB_DIRS do
    TDirectory.Copy(TPath.Combine(Src, D), TPath.Combine(pTarget, D));
  TFile.WriteAllText(TPath.Combine(pTarget, 'firebird.conf'), FB_CONF, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(pTarget, 'databases.conf'), '', TEncoding.ASCII);
  if TDLCompanions.EngineIs32Bit then
    EmbedX86(Src, pTarget);
  Result:= pTarget;
end;

class function TDLFbScratch.CreateDb(const pEmbed, pDb, pScript: string): string;
begin
  var SqlFile: string:= TPath.ChangeExtension(pDb, '.create.sql');
  TFile.WriteAllText(SqlFile, TFile.ReadAllText(TDLPaths.Repo(pScript))
    .Replace('@DB@', pDb).Replace('$FDB$', pDb), TEncoding.ASCII);
  var Saved: string:= UseEmbed(pEmbed);
  var R: TDLProcResult;
  try
    R:= TDLProcess.Run(TPath.Combine(pEmbed, 'isql.exe'), ['-q', '-b', '-i', SqlFile], TPath.GetDirectoryName(pDb), ISQL_TIMEOUT_MS);
  finally
    RestoreEnv(Saved);
  end;
  if (R.ExitCode <> 0) or not TFile.Exists(pDb) then
    raise EDLFbScratch.CreateFmt('scratch Firebird database %s was not created by %s (isql exit %d): %s', [pDb, pScript, R.ExitCode, R.Both]);
  Result:= Format('Database=%s;User_Name=SYSDBA;Password=%s;DriverID=FB;VendorLib=%s\fbclient.dll', [pDb, FB_SCRATCH_PASSWORD, EngineDir(pEmbed)]);
end;

class function TDLFbScratch.SchemaDb(const pWork: string; out pEmbed: string): string;
begin
  pEmbed:= Embed(TPath.Combine(pWork, 'fbembed'));
  if pEmbed = '' then
    Exit('');
  Result:= CreateDb(pEmbed, TPath.Combine(pWork, 'scratch.fdb'), 'tests\fixtures\fieldrepo\fbscratch\schema.sql');
end;

class function TDLFbScratch.UseEmbed(const pEmbed: string): string;
begin
  TDLFbTurn.Take;
  Result:= GetEnvironmentVariable(ENV_FIREBIRD);
  SetEnvironmentVariable(ENV_FIREBIRD, PChar(pEmbed));
end;

class procedure TDLFbScratch.RestoreEnv(const pSaved: string);
begin
  SetEnvironmentVariable(ENV_FIREBIRD, if pSaved = '' then nil else PChar(pSaved));
end;

end.