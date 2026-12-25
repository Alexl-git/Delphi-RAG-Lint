unit DRagLint.CLI.ReindexProgress;

/// <summary>2.8: how far an index run has come, read from its database by another process: the progress lines a lint run prints
/// while its child engine refreshes the index, and what a stopped refresh leaves to do.</summary>
/// <remarks>The counters are the mark DRagLint.CLI.IndexRunMark keeps in schema_meta. It is written in the same transaction as the
/// files, so a number read here is work that is stored: a run that stops keeps it and the next one skips it.</remarks>

interface

/// <summary>One progress line of the index run that writes a database.</summary>
/// <param name="pVerb">The verb that waits ('lint', 'lint-all'); it starts the line.</param>
/// <param name="pDb">The index being written.</param>
/// <param name="pSeconds">How long the run has been going on.</param>
/// <returns>'lint-all: 120 of 900 file(s) read, 13% refreshing the index, 40 s so far'. The IDE status bar reads the number before the
/// '%' and the text after it.</returns>
function ReindexProgressLine(const pVerb, pDb: string; pSeconds: Int64): string;

/// <summary>What an index run that was stopped leaves in a database.</summary>
/// <param name="pDb">The index.</param>
/// <returns>'19 of 31 file(s) are read and stay, 12 remain', 'all 31 file(s) are read and stay, linking them remains', or '' when the
/// database holds no unfinished run or cannot be read.</returns>
function ReindexRemains(const pDb: string): string;

implementation

uses
  System.SysUtils,
  System.Math,
  DRagLint.Core.Interfaces,
  DRagLint.Core.IndexRunState, // dl:unit DRagLint.Core.IndexRunState accepted -- the schema_meta key travels with the parser of its value
  DRagLint.Storage.SQLite;

const
  PERCENT_FULL = 100;

{ The newest mark of pDb. False: none, or the database cannot be read at this moment. }
function TryReadMark(const pDb: string; out pMark: TIndexRunMark): Boolean;
begin
  Result:= False;
  pMark:= Default(TIndexRunMark);
  var Why: string;
  var Store: ISymbolStore:= TSQLiteSymbolStore.OpenReadable(pDb, Why);
  if not Assigned(Store) then Exit;
  var Marks: TArray<TIndexRunMark>:= ParseIndexRunMarks(Store.GetMetaValue(INDEX_RUN_STATE_META_KEY));
  if Length(Marks) = 0 then Exit;
  pMark:= Marks[High(Marks)];
  Result:= True;
end;

function ReindexProgressLine(const pVerb, pDb: string; pSeconds: Int64): string;
var
  Mark: TIndexRunMark;
begin
  if not TryReadMark(pDb, Mark) or (Mark.FilesTotal = 0) then Exit(Format('%s: refreshing the index, %d s so far', [pVerb, pSeconds]));
  Result:= Format('%s: %d of %d file(s) read, %d%% %s, %d s so far', [pVerb, Mark.FilesDone, Mark.FilesTotal,
    Min(PERCENT_FULL, Mark.FilesDone * PERCENT_FULL div Mark.FilesTotal),
    if Mark.Phase = irpLinks then 'linking the files' else 'refreshing the index', pSeconds]);
end;

function ReindexRemains(const pDb: string): string;
var
  Mark: TIndexRunMark;
begin
  if not TryReadMark(pDb, Mark) or (Mark.FilesTotal = 0) then Exit('');
  Result:= if Mark.Phase = irpLinks then Format('all %d file(s) are read and stay, linking them remains', [Mark.FilesTotal])
    else Format('%d of %d file(s) are read and stay, %d remain', [Mark.FilesDone, Mark.FilesTotal, Max(0, Mark.FilesTotal - Mark.FilesDone)]);
end;

end.
