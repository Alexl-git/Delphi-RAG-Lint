unit DRagLint.Site.History;

{ drag-lint 2.9 -- lane HISTORY29: the "last changed" line of a routine on the pages of `site --history`. }

interface

uses
  System.Generics.Collections;

type
  /// <summary>The last change of every routine of an index, as HTML.</summary>
  /// <remarks>Create asks git or hg for the files that changed since the last time and keeps the answer beside the index. Not
  /// thread-safe.</remarks>
  TSiteHistory = class
  strict private
    FLines: TDictionary<Int64, string>;
    FNotes: TArray<string>;
  public
    /// <summary>Reads the history.</summary>
    /// <param name="pDbPath">The index.</param>
    /// <param name="pHideNames">True = letters for the people.</param>
    /// <exception cref="EDatabaseError">The index cannot be read.</exception>
    constructor Create(const pDbPath: string; pHideNames: Boolean);
    destructor Destroy; override;
    /// <summary>The line of a routine.</summary>
    /// <param name="pSymbolId">symbols.id.</param>
    /// <returns>One paragraph, or '' for a symbol without a body or without a history.</returns>
    function HtmlOf(pSymbolId: Int64): string;
    /// <summary>What was read, and what could not be.</summary>
    property Notes: TArray<string> read FNotes;
  end;

implementation

uses
  System.SysUtils, DRagLint.Site.Html,
  DRagLint.Report.RoutineHistoryStore, // dl:unit DRagLint.Report.RoutineHistoryStore accepted -- the limit of files per run is one number for every caller
  DRagLint.Report.RoutineHistory; // dl:unit DRagLint.Report.RoutineHistory accepted -- history_limits is one text for every place that shows the numbers

constructor TSiteHistory.Create(const pDbPath: string; pHideNames: Boolean);
begin
  inherited Create;
  FLines:= TDictionary<Int64, string>.Create;
  var Rows:= LoadRoutineRows(pDbPath);
  var Store:= TRoutineHistoryStore.Create(pDbPath);
  try
    FNotes:= ['history: ' + Store.Refresh(FilesOfRoutines(Rows), ROUTINE_HISTORY_MAX_FILES, True).Text];
    for var Problem in Store.Problems do
      FNotes:= FNotes + ['history: ' + Problem];
    FillHistories(Rows, Store);
    var Names:= TShownNames.Create(Store.Names, pHideNames);
    try
      for var Row in Rows do
        if Row.History.Known then
          FLines.AddOrSetValue(Row.Id, '<p class="rel history"><span class="doc-label" title="' + HtmlEscape(HISTORY_LIMITS) + '">last changed</span> ' +
            HtmlEscape(HistoryText(Row.History, Names)) + '</p>' + #10);
    finally
      Names.Free;
    end;
  finally
    Store.Free;
  end;
end;

destructor TSiteHistory.Destroy;
begin
  FLines.Free;
  inherited;
end;

function TSiteHistory.HtmlOf(pSymbolId: Int64): string;
begin
  if not FLines.TryGetValue(pSymbolId, Result) then
    Result:= '';
end;

end.
