unit DRagLint.Sql.FbConnString;

{ The one place that decides which FireDAC connection-string keys a read-only Firebird verb may pass on.
  Pure: no FireDAC, no I/O, no secrets are ever put into a message. }

interface

uses
  System.SysUtils;

type
  /// <summary>Raised when a Firebird connection string carries a key the read-only verbs refuse.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoRegen.RunRepoRegenPlan (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.CLI.RepoRegen.RunRepoRegenVerify (DRagLint.CLI.RepoRegen.pas) ?, DRagLint.FieldRepo.FbImport.OpenSourceConnection (DRagLint.FieldRepo.FbImport.pas), DRagLint.FieldRepo.RegenBuildFb.TBuild.Run (DRagLint.FieldRepo.RegenBuildFb.pas) ?, DRagLint.Sql.FbConnString.RequireFbConnectionSafe (DRagLint.Sql.FbConnString.pas)</para>
  /// <para>Used in units: DRagLint.CLI.RepoRegen, DRagLint.FieldRepo.FbImport, DRagLint.FieldRepo.RegenBuildFb, DRagLint.Sql.FbConnString</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EFbConnStringError = class(Exception);

  /// <summary>Raised when a Firebird database is not opened; the message names the database and the reason (FbOpenProblem).</summary>
  EFbOpenError = class(Exception);

const
  /// <summary>FireDAC parameters that create, drop or re-open a database in another mode, or pull in a stored definition.</summary>
  FB_FORBIDDEN_KEYS: array[0..4] of string = ('OpenMode', 'CreateDatabase', 'DropDatabase', 'ConnectionDef', 'ConnectionDefName');

/// <summary>The first refused key of a ';' separated key=value connection string.</summary>
/// <param name="pConnection">'Database=..;User_Name=..;Password=..' pairs.</param>
/// <returns>The refused key in its canonical spelling (keys are trimmed and compared case-insensitively; a bare key
/// with no '=' counts too); 'line break' when the string holds a CR or LF; '' when the string is acceptable.</returns>
/// <remarks>
/// Pure and thread-safe. Only a canonical key name or 'line break' is returned, never a value, so the
/// result is safe to print.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Sql.FbConnString.RequireFbConnectionSafe (DRagLint.Sql.FbConnString.pas)</para>
/// <para>Calls: Copy, Pos, System.SysUtils.SameText/2, System.SysUtils.Trim, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.TStringHelper.Split/2</para>
/// <para>Returns: KEY_LINE_BREAK; VForbidden; ''</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.Contains"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FbForbiddenKey(const pConnection: string): string;

/// <summary>Refuses a connection string with a forbidden key before anything is opened.</summary>
/// <param name="pConnection">The --connection value.</param>
/// <exception cref="EFbConnStringError">Raised, naming the key (never a value, never the password), when the string
/// holds one of FB_FORBIDDEN_KEYS or a line break.</exception>
/// <remarks>
/// Call it before the first TFDConnection is created: nothing is opened when it raises.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoAlter.RunRepoAlterTable (DRagLint.CLI.RepoAlter.pas), DRagLint.CLI.RepoRegen.ReadSource (DRagLint.CLI.RepoRegen.pas), DRagLint.FieldRepo.DbProviderFb.TFrFirebirdProvider.Create (DRagLint.FieldRepo.DbProviderFb.pas), DRagLint.FieldRepo.EnumCandDb.OpenFb (DRagLint.FieldRepo.EnumCandDb.pas), DRagLint.FieldRepo.FbBackup.OpenLocal (DRagLint.FieldRepo.FbBackup.pas) (+6 more)</para>
/// <para>Calls: DRagLint.Sql.FbConnString.FbForbiddenKey, System.SysUtils.Exception.CreateFmt</para>
/// <seealso cref="DRagLint.Sql.FbConnString.FbForbiddenKey"/>
/// <seealso cref="System.SysUtils.Exception.CreateFmt"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure RequireFbConnectionSafe(const pConnection: string);

/// <summary>The plain refusal for a SQL dialect 1 database, recognised from the server's connect error.</summary>
/// <param name="pServerMessage">The message of the exception the connect raised (FireDAC over Firebird 4 asks for
/// SET BIND OF TIME WITH TIME ZONE, which a dialect 1 database answers with 'SQL dialect 1 does not support ...').</param>
/// <param name="pDatabase">The Database value of the connection string (printed; never the password).</param>
/// <returns>'' when the message is not the dialect 1 answer; otherwise one sentence: the database is SQL dialect 1,
/// drag-lint reads and regenerates dialect 3 databases only, and why a dialect 1 file cannot simply be rebuilt as
/// dialect 3 (DATE, NUMERIC above 9 digits, double-quoted strings).</returns>
/// <remarks>
/// Pure and thread-safe. Lane v166 RG-C (RG-DIALECT): seed-fb, regen-plan, regen-verify and regen-build
/// raise this text instead of the FireDAC set_bind message.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.FbImport.OpenSourceConnection (DRagLint.FieldRepo.FbImport.pas), DRagLint.FieldRepo.RegenBuildFb.OpenFb (DRagLint.FieldRepo.RegenBuildFb.pas)</para>
/// <para>Calls: System.StrUtils.ContainsText</para>
/// <para>Returns: ''</para>
/// <seealso cref="System.StrUtils.ContainsText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FbDialectRefusal(const pServerMessage, pDatabase: string): string;

/// <summary>Which database a connection string means, for a message.</summary>
/// <param name="pConnection">'Database=..;Server=..;User_Name=..;Password=..' pairs.</param>
/// <returns>'C:\data\x.fdb', 'host:C:\data\x.fdb' or 'host/3051:C:\data\x.fdb'; '' without a Database. Never user or password.</returns>
/// <remarks>Pure and thread-safe.</remarks>
function FbPlaceOf(const pConnection: string): string;

/// <summary>One line that says which database was not opened and why.</summary>
/// <param name="pServerMessage">The message of the exception the connect raised.</param>
/// <param name="pConnection">The --connection value.</param>
/// <returns>The place, the reason in plain words, then what Firebird said; without a known reason only the place and what
/// Firebird said. The caller masks a password Firebird may repeat.</returns>
/// <remarks>Without a Server the file itself is asked (missing, no right to read, open in another program), so that the reason does
/// not depend on the language of Windows. The file is opened for reading and closed again; nothing is written. Since 2.16.</remarks>
function FbOpenProblem(const pServerMessage, pConnection: string): string;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  System.RegularExpressions,
  System.StrUtils;

const
  KEY_LINE_BREAK = 'line break';
  KEY_DATABASE = 'Database';
  KEY_SERVER = 'Server';
  KEY_PORT = 'Port';

function FbForbiddenKey(const pConnection: string): string;
var
  VPair, VKey, VForbidden: string;
begin
  if pConnection.Contains(#13) or pConnection.Contains(#10) then
    Exit(KEY_LINE_BREAK);
  for VPair in pConnection.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    VKey := Trim(Copy(VPair, 1, Pos('=', VPair + '=') - 1));
    for VForbidden in FB_FORBIDDEN_KEYS do
      if SameText(VKey, VForbidden) then
        Exit(VForbidden);
  end;
  Result := '';
end;

procedure RequireFbConnectionSafe(const pConnection: string);
var
  VKey: string;
begin
  VKey := FbForbiddenKey(pConnection);
  if VKey <> '' then
    raise EFbConnStringError.CreateFmt('%s is not allowed in --connection: this verb only reads a database and never creates, drops or re-opens one', [VKey]);
end;

function FbDialectRefusal(const pServerMessage, pDatabase: string): string;
begin
  if not ContainsText(pServerMessage, 'SQL dialect 1') then
    Exit('');
  Result := pDatabase + ' is a SQL dialect 1 database: drag-lint reads and regenerates dialect 3 databases only ' +
    '(in dialect 1 a DATE holds a time, a NUMERIC of more than 9 digits is a DOUBLE PRECISION and "..." is a string, ' +
    'so a dialect 3 rebuild would change the data); migrate a COPY to dialect 3 first (gfix -sql_dialect 3 after ' +
    'reviewing those columns)';
end;

{ The value of one key; the last one counts, as in the parameters of FireDAC. }
function LastValueOf(const pConnection, pKey: string): string;
var
  VPair: string;
  VEqual: Integer;
begin
  Result := '';
  for VPair in pConnection.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    VEqual := Pos('=', VPair);
    if (VEqual > 0) and SameText(Trim(Copy(VPair, 1, VEqual - 1)), pKey) then
      Result := Trim(Copy(VPair, VEqual + 1, MaxInt));
  end;
end;

function FbPlaceOf(const pConnection: string): string;
var
  VServer, VPort: string;
begin
  Result := LastValueOf(pConnection, KEY_DATABASE);
  VServer := LastValueOf(pConnection, KEY_SERVER);
  VPort := LastValueOf(pConnection, KEY_PORT);
  if (Result <> '') and (VServer <> '') then
    Result := VServer + (if VPort = '' then '' else '/' + VPort) + ':' + Result;
end;

{ Why this PC cannot read a database file; '' = it can, or Windows gives a reason that is not known here. }
function FileProblem(const pFile: string): string;
var
  VHandle: THandle;
  VError: DWORD;
begin
  if TDirectory.Exists(pFile) then
    Exit('this is a folder, not a database file');
  if not TFile.Exists(pFile) then
    Exit(if TDirectory.Exists(ExtractFilePath(pFile)) then 'there is no such file' else 'the folder does not exist');
  VHandle := CreateFile(PChar(pFile), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, 0, 0);
  if VHandle <> INVALID_HANDLE_VALUE then
  begin
    CloseHandle(VHandle);
    Exit('');
  end;
  VError := GetLastError;
  case VError of
    ERROR_SHARING_VIOLATION, ERROR_LOCK_VIOLATION: Result := 'the file is open in another program, for example a Firebird server: name the server with Server=';
    ERROR_ACCESS_DENIED: Result := 'you have no right to read the file';
  else
    Result := '';
  end;
end;

{ The texts are those of firebird.msg, which is English on every PC. }
function ReasonOf(const pServerMessage, pServer: string): string;
begin
  if ContainsText(pServerMessage, 'network request') then
    Result := Format('the server %s does not answer: check its name and port, and that Firebird runs there', [pServer])
  else if ContainsText(pServerMessage, 'user name and password') then
    Result := 'the user name or the password is wrong'
  else if ContainsText(pServerMessage, 'not a valid database') then
    Result := 'the file is no Firebird database'
  else if ContainsText(pServerMessage, 'on-disk structure') then
    Result := 'the file is of another Firebird version than the one that opens it'
  else if ContainsText(pServerMessage, 'I/O error') and (pServer <> '') then
    Result := 'the server cannot open the file; the path counts on the server, not on this PC'
  else
    Result := '';
end;

function FbOpenProblem(const pServerMessage, pConnection: string): string;
var
  VDatabase, VServer, VReason, VSaid: string;
begin
  VDatabase := LastValueOf(pConnection, KEY_DATABASE);
  if VDatabase = '' then
    Exit('the connection names no Database');
  VServer := LastValueOf(pConnection, KEY_SERVER);
  VSaid := Trim(TRegEx.Replace(TRegEx.Replace(pServerMessage, '^(\[[^\]]*\])+', ''), '\s+', ' '));
  VReason := '';
  if (VServer = '') and TRegEx.IsMatch(VDatabase, '^([A-Za-z]:|\\\\)') then
    VReason := FileProblem(VDatabase);
  if VReason = '' then
    VReason := ReasonOf(VSaid, VServer);
  Result := FbPlaceOf(pConnection) + ' cannot be opened: ' + (if VReason = '' then '' else VReason + '. Firebird: ') + VSaid;
end;

end.
