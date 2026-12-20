unit DRagLint.Storage.IndexAge;

/// <summary>What a user sees when a question needs a table or column that an index built by an older drag-lint does not
/// hold: one sentence with the command that updates the index, never the SQL error.</summary>
/// <remarks>The readers probe for most of what a newer version added, but no one can prove that every statement of every verb
/// does. So the guard sits on the connection, which every reader and writer opens through DRagLint.Storage.FileMembership.
/// An index that IS current keeps the SQL error: there it is a defect of the engine, not the age of the file.</remarks>

interface

uses
  System.SysUtils,
  FireDAC.Comp.Client;

type
  /// <summary>The index was built by an older drag-lint and does not hold what the statement asked for.</summary>
  /// <remarks>Message is the sentence for the user; a handler may print it as it is.</remarks>
  EIndexTooOld = class(Exception)
  strict private
    FSqlError: string;
  public
    /// <summary>Creates the exception.</summary>
    /// <param name="pMessage">The sentence for the user.</param>
    /// <param name="pSqlError">The message of SQLite; '' when no statement failed.</param>
    constructor Create(const pMessage, pSqlError: string);
    /// <summary>The message of SQLite, for a verb that runs the caller's own SQL (`sql`).</summary>
    property SqlError: string read FSqlError;
  end;

/// <summary>Makes a connection to an index raise EIndexTooOld in place of "no such table" / "no such column" when the index
/// was built by an older version.</summary>
/// <param name="pConn">The connection; must not be nil. Its OnError event is taken.</param>
/// <param name="pDbPath">The index file, named in the sentence.</param>
/// <remarks>The guard is a component owned by pConn and freed with it. The age is read from the index when a statement fails,
/// so a writer that has migrated the file meanwhile gets the SQL error again. Same threading contract as the connection.</remarks>
procedure AttachIndexAgeGuard(pConn: TFDConnection; const pDbPath: string);

/// <summary>True when an index with these stamps was built by an older version than this engine.</summary>
/// <param name="pSchema">The stored schema_version; 0 = no stamp.</param>
/// <param name="pFingerprint">The stored indexer fingerprint (`v=1.69.0-alpha;schema=30;...`); may be ''.</param>
/// <returns>False without a schema stamp: such a file is not old, it is no finished index.</returns>
function IsOlderIndex(pSchema: Integer; const pFingerprint: string): Boolean;

const
  /// <summary>pEffect of OlderIndexSentence when a statement failed.</summary>
  OLDER_INDEX_LACKS = 'lacks what this question needs';
  /// <summary>pEffect of OlderIndexSentence when the verb goes on and answers.</summary>
  OLDER_INDEX_ANSWERS = 'answers with what that version recorded';

/// <summary>The sentence of EIndexTooOld, and the note a reader prints before an answer.</summary>
/// <param name="pDbPath">The index file.</param>
/// <param name="pSchema">The stored schema_version.</param>
/// <param name="pFingerprint">The stored indexer fingerprint; may be ''.</param>
/// <param name="pScanType">The stored scan type; '' in an index too old to have one.</param>
/// <param name="pEffect">What follows from the age: OLDER_INDEX_LACKS or OLDER_INDEX_ANSWERS.</param>
/// <returns>'this index was built by an older drag-lint (...) and lacks what this question needs; update it with: drag-lint
/// index ...'. The command names the project file when it stands where the naming rule puts it
/// (`X\App.dproj` for `X\_D-RAG\App.sqlite`), else a placeholder.</returns>
function OlderIndexSentence(const pDbPath: string; pSchema: Integer; const pFingerprint, pScanType, pEffect: string): string;

implementation

uses
  System.Classes,
  System.StrUtils,
  System.Variants,
  DRagLint.Core.Model,   // dl:unit DRagLint.Core.Model accepted -- DRAGLINT_EXTRACTOR_VERSION is the version an index is stamped with
  DRagLint.Core.Versions,  // dl:unit DRagLint.Core.Versions accepted -- the fingerprint key and the version order are the two things an age test needs
  DRagLint.Storage.Schema; // dl:unit DRagLint.Storage.Schema accepted -- SCHEMA_VERSION is the schema an index is compared with

type
  TIndexAgeGuard = class(TComponent)
  strict private
    FDbPath : string;
    FReading: Boolean; { a statement of the guard itself fails: leave its error alone }
    function Stamp(pConn: TFDConnection; const pKey: string): string;
  public
    constructor Create(pConn: TFDConnection; const pDbPath: string); reintroduce;
    procedure ConnectionError(pSender, pInitiator: TObject; var pException: Exception);
  end;

constructor EIndexTooOld.Create(const pMessage, pSqlError: string);
begin
  inherited Create(pMessage);
  FSqlError:= pSqlError;
end;

function VersionOf(const pFingerprint: string): string;
const
  VERSION_KEY = 'v=';
begin
  Result:= '';
  for var Part: string in pFingerprint.Split([';']) do
    if Part.StartsWith(VERSION_KEY) then Exit(Part.Substring(Length(VERSION_KEY)));
end;

function IsOlderIndex(pSchema: Integer; const pFingerprint: string): Boolean;
begin
  if pSchema <= 0 then Exit(False);
  if pSchema <> SCHEMA_VERSION then Exit(pSchema < SCHEMA_VERSION);
  var Version: string:= VersionOf(pFingerprint);
  Result:= (Version <> '') and (CompareDottedVersions(Version, DRAGLINT_EXTRACTOR_VERSION) < 0);
end;

{ The project file of X\_D-RAG\App.sqlite; '' when it is not there. }
function ProjectFileOf(const pDbPath: string): string;
const
  INDEX_FOLDER = '_D-RAG';
begin
  var Folder: string:= ExcludeTrailingPathDelimiter(ExtractFilePath(pDbPath));
  Result:= ExtractFilePath(Folder) + ChangeFileExt(ExtractFileName(pDbPath), '.dproj');
  if not SameText(ExtractFileName(Folder), INDEX_FOLDER) or not FileExists(Result) then Result:= '';
end;

function OlderIndexSentence(const pDbPath: string; pSchema: Integer; const pFingerprint, pScanType, pEffect: string): string;
const
  SCAN_PROJECT = 'project';
begin
  var Version: string:= VersionOf(pFingerprint);
  if Version <> '' then Version:= 'version ' + Version + ', ';
  var ProjectFile: string:= ProjectFileOf(pDbPath);
  var Project: string:= if ProjectFile <> '' then '"' + ProjectFile + '"' else '<file.dproj>';
  var ForProject: string:= Format('drag-lint index --project %s --db "%s"', [Project, pDbPath]);
  var ForLibrary: string:= Format('drag-lint index <dir> --db "%s"', [pDbPath]);
  var Command: string:=
    if SameText(pScanType, SCAN_PROJECT) or (ProjectFile <> '') then ForProject
    else if pScanType <> '' then ForLibrary
    else ForProject + ' (for a library index: ' + ForLibrary + ')';
  Result:= Format('this index was built by an older drag-lint (%sschema v%d) and %s; update it with: %s',
    [Version, pSchema, pEffect, Command]);
end;

constructor TIndexAgeGuard.Create(pConn: TFDConnection; const pDbPath: string);
begin
  inherited Create(pConn);
  FDbPath:= pDbPath;
  pConn.OnError:= ConnectionError;
end;

{ '' when the row or the table is absent. }
function TIndexAgeGuard.Stamp(pConn: TFDConnection; const pKey: string): string;
begin
  Result:= VarToStrDef(pConn.ExecSQLScalar('SELECT value FROM schema_meta WHERE key = ?', [pKey]), '');
end;

procedure TIndexAgeGuard.ConnectionError(pSender, pInitiator: TObject; var pException: Exception);
const
  MISSING: array of string = ['no such column', 'no such table', 'has no column named'];
begin
  if FReading then Exit;
  var IsMissing: Boolean:= False;
  for var Text: string in MISSING do IsMissing:= IsMissing or ContainsText(pException.Message, Text);
  if not IsMissing then Exit;
  FReading:= True;
  try
    try
      var Conn: TFDConnection:= Owner as TFDConnection;
      var Schema: Integer:= StrToIntDef(Stamp(Conn, 'schema_version'), 0);
      var Fingerprint: string:= Stamp(Conn, INDEXER_FINGERPRINT_META_KEY);
      if IsOlderIndex(Schema, Fingerprint) then
        pException:= EIndexTooOld.Create(OlderIndexSentence(FDbPath, Schema, Fingerprint, Stamp(Conn, 'scan_type'), OLDER_INDEX_LACKS), pException.Message);
    except  // dl:ok try-except-swallowed@5e7f -- REVIEWED 2026-12-20 UPGRADE20: the stamps could not be read, so the original SQL error is raised unchanged by FireDAC; nothing is lost
      on Exception do { no readable stamps: the first error is the one to report }  // dl:ok empty-on-handler@5292 -- REVIEWED 2026-12-20 UPGRADE20: see the line above
    end;
  finally
    FReading:= False;
  end;
end;

procedure AttachIndexAgeGuard(pConn: TFDConnection; const pDbPath: string);
begin
  TIndexAgeGuard.Create(pConn, pDbPath);
end;

end.