unit DRagLint.Core.IndexRunState;

/// <summary>The "started, not finished" mark an index run keeps in its database (schema_meta), and the one
/// wording every reader (CLI, LSP server, MCP server) uses for it.</summary>
/// <remarks>Written only by DRagLint.CLI.IndexRunMark: set before the first file is walked, removed when the
/// run has stamped its fingerprint. A run that is stopped, crashes or is killed leaves it behind. A database
/// WITHOUT the key says nothing: every index an engine before 2.6 wrote reads as "no mark", never as
/// incomplete. Not a schema change (one schema_meta row) and not part of any fingerprint.</remarks>

interface

const
  /// <summary>schema_meta key of the marks: a JSON array, '' or absent = no unfinished run.</summary>
  INDEX_RUN_STATE_META_KEY = 'index_run_state';

type
  /// <summary>Where an unfinished run was: walking files, or linking them (uses, calls, facts).</summary>
  TIndexRunPhase = (irpFiles, irpLinks);

  /// <summary>One index run that started and did not finish.</summary>
  TIndexRunMark = record
    /// <summary>What it indexes, lower case (project file, folder, file or section roots): the same target
    /// run again replaces and then removes this mark.</summary>
    Target     : string;
    /// <summary>A command line that finishes it.</summary>
    Command    : string;
    /// <summary>Start, UTC epoch seconds.</summary>
    StartedUnix: Int64;
    /// <summary>The stage it was in.</summary>
    Phase      : TIndexRunPhase;
    /// <summary>Files stored or found up to date when the mark was last written (a lower bound).</summary>
    FilesDone  : Integer;
    /// <summary>Files the run has to process; 0 = not known yet.</summary>
    FilesTotal : Integer;
    /// <summary>True when folders were still waiting to be counted, so FilesTotal is a lower bound.</summary>
    TotalIsMin : Boolean;
  end;

/// <summary>Reads the marks out of the stored text.</summary>
/// <param name="AText">The value of INDEX_RUN_STATE_META_KEY.</param>
/// <returns>The marks, oldest first; empty for '', for text that is not a JSON array, and for an array with no object.</returns>
function ParseIndexRunMarks(const AText: string): TArray<TIndexRunMark>;

/// <summary>The stored form of the marks.</summary>
/// <param name="AMarks">The marks.</param>
/// <returns>A JSON array ParseIndexRunMarks reads back; '' for no marks.</returns>
function IndexRunMarksToText(const AMarks: TArray<TIndexRunMark>): string;

/// <summary>Is an index run writing this database right now?</summary>
/// <param name="ADbPath">The index file.</param>
/// <returns>True while a run holds its lock file; the file goes with the process that holds it.</returns>
function IndexRunIsLive(const ADbPath: string): Boolean;

/// <summary>Why a database is incomplete, in words: when the unfinished run started and how far it came.</summary>
/// <param name="AMarks">The marks of the database.</param>
/// <returns>A clause without a final stop, about the oldest mark (and how many more there are); '' for none.</returns>
function IndexRunReason(const AMarks: TArray<TIndexRunMark>): string;

/// <summary>The complete sentence a reader shows for an unfinished run.</summary>
/// <param name="ADbPath">The index file, named in the text.</param>
/// <param name="AText">The value of INDEX_RUN_STATE_META_KEY.</param>
/// <returns>'&lt;db&gt; is INCOMPLETE -- &lt;reason&gt;; answers are short until ...'; '' when there is no mark or a
/// run is writing the database right now.</returns>
function IndexRunNote(const ADbPath, AText: string): string;

implementation

uses
  System.SysUtils
  , System.IOUtils
  , System.DateUtils
  , System.JSON
  ;

const
  LOCK_SUFFIX = '.indexing.lock'; { AcquireIndexLock's file, opened delete-on-close }
  PHASE_FILES = 'files';
  PHASE_LINKS = 'links';

function ParseIndexRunMarks(const AText: string): TArray<TIndexRunMark>;
var
  M: TIndexRunMark;
begin
  Result:= nil;
  if Trim(AText) = '' then Exit;
  var Root: TJSONValue:= TJSONObject.ParseJSONValue(AText);
  try
    if Root is not TJSONArray then Exit;
    for var Item: TJSONValue in TJSONArray(Root) do
    begin
      if Item is not TJSONObject then Continue;
      M.Target     := Item.GetValue<string >('target' , '');
      M.Command    := Item.GetValue<string >('command', '');
      M.StartedUnix:= Item.GetValue<Int64  >('started', 0);
      M.Phase      := if Item.GetValue<string>('phase', '') = PHASE_LINKS then irpLinks else irpFiles;
      M.FilesDone  := Item.GetValue<Integer>('files_done' , 0);
      M.FilesTotal := Item.GetValue<Integer>('files_total', 0);
      M.TotalIsMin := Item.GetValue<Boolean>('total_is_min', False);
      Result:= Result + [M];
    end;
  finally
    Root.Free;
  end;
end;

function IndexRunMarksToText(const AMarks: TArray<TIndexRunMark>): string;
begin
  if Length(AMarks) = 0 then Exit('');
  var Root: TJSONArray:= TJSONArray.Create;
  try
    for var M: TIndexRunMark in AMarks do
    begin
      var J: TJSONObject:= TJSONObject.Create;
      Root.AddElement(J);
      J.AddPair('target'      , M.Target);
      J.AddPair('command'     , M.Command);
      J.AddPair('started'     , TJSONNumber.Create(M.StartedUnix));
      J.AddPair('phase'       , if M.Phase = irpLinks then PHASE_LINKS else PHASE_FILES);
      J.AddPair('files_done'  , TJSONNumber.Create(M.FilesDone));
      J.AddPair('files_total' , TJSONNumber.Create(M.FilesTotal));
      J.AddPair('total_is_min', TJSONBool.Create(M.TotalIsMin));
    end;
    Result:= Root.ToJSON;
  finally
    Root.Free;
  end;
end;

function IndexRunIsLive(const ADbPath: string): Boolean;
begin
  Result:= TFile.Exists(ADbPath + LOCK_SUFFIX);
end;

function IndexRunReason(const AMarks: TArray<TIndexRunMark>): string;
begin
  if Length(AMarks) = 0 then Exit('');
  var M: TIndexRunMark:= AMarks[0];
  var Far: string:=
    if M.Phase = irpLinks then Format('all %d file(s) were read, but linking them (uses, calls) was not completed', [M.FilesDone])
    { an old total that the run has passed already says nothing: "4616 of more than 134" }
    else if M.TotalIsMin and (M.FilesTotal > 0) and (M.FilesDone >= M.FilesTotal) then Format('at least %d file(s) were done, their total was not known yet', [M.FilesDone])
    else if M.FilesTotal > 0 then Format('at least %d of %s%d file(s) were done', [M.FilesDone, if M.TotalIsMin then 'more than ' else '', M.FilesTotal])
    else Format('at least %d file(s) were done, their total was not stored yet', [M.FilesDone]);
  Result:= Format('the index run started %s UTC did not finish (%s)',
    [FormatDateTime('yyyy-mm-dd hh":"nn":"ss', UnixToDateTime(M.StartedUnix, {AReturnUTC=}True)), Far]);
  if Length(AMarks) > 1 then Result:= Result + Format(', nor did %d more', [Length(AMarks) - 1]);
end;

function IndexRunNote(const ADbPath, AText: string): string;
begin
  var Marks: TArray<TIndexRunMark>:= ParseIndexRunMarks(AText);
  if (Length(Marks) = 0) or IndexRunIsLive(ADbPath) then Exit('');
  Result:= Format('%s is INCOMPLETE -- %s; answers are short until the same index command has run to its end: %s',
    [ADbPath, IndexRunReason(Marks), Marks[0].Command]);
end;

end.
