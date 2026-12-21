unit DRagLint.Query.HappensBefore.Pump;

{ drag-lint 1.68 -- lane HB-LOGIN (competitor row G-67, 1.52 question HBEVORD-Q1): where the program-block
  prefix (the statements before Application.Run) can pump messages -- a modal login form, a dialog,
  ProcessMessages -- written in the block itself OR inside a routine the block calls, at any depth.

  Two readers:
    * the handler-order heuristic (DRagLint.Query.HappensBefore.Handlers, ruling HB5): a pump anywhere in
      the prefix lets an event handler run before Application.Run, so the handlers stay unordered. Until
      1.68 only a pump WRITTEN in the block was seen;
    * the `app-modal:` event of `happens-before` and its preset `before-login`: the pump sites are event B.

  Read-only over existing facts (refs, call_edges, symbols); nothing is persisted (no extractor change).
  The walk follows resolved call edges only: a pump behind a virtual / interface call, a method pointer or a
  routine the index does not hold is not seen. A pump is matched by NAME (HB_PUMP_WORDS). }

interface

uses
  System.Generics.Collections
, DRagLint.Charts.Index
, DRagLint.Query.HappensBefore.Types
  ;

const
  /// <summary>Names that pump messages (a modal or explicit message loop, a dialog, a direct fire) when they
  /// are called inside a routine the program-block prefix reaches. Whole names, case-insensitive.
  /// `Execute` is left out on purpose: inside a routine it names far more than dialogs (datasets,
  /// commands, threads); written in the block itself it still counts (HB_PREFIX_PUMP_WORDS).</summary>
  HB_PUMP_WORDS: array[0..10] of string = ('ShowModal', 'ProcessMessages', 'HandleMessage', 'MessageDlg',
    'MessageDlgPos', 'ShowMessage', 'ShowMessageFmt', 'MessageBox', 'InputQuery', 'InputBox', 'Click');

  /// <summary>The most routines the walk below the prefix visits; past it the answer is "a pump cannot be
  /// ruled out" (every doubt counts as a pump).</summary>
  HB_PUMP_MAX_ROUTINES = 2000;

type
  /// <summary>One place where the program-block prefix can pump messages.</summary>
  /// <remarks>
  /// Site.RoutineId is 0 and Site.Routine '' for a pump written in the program block; else the routine
  /// that holds it. Via is '' for a pump written in the block, else the call chain from the block to that
  /// routine (`uLogin.DoLogin -> uLogin.TLoginBox.ShowLogin`), and FromLine the line of the block that
  /// starts the chain.
  /// </remarks>
  THbPumpSite = record
    /// <summary>The pump call (file, line, column of its name).</summary>
    Site: THbSite;
    /// <summary>The name that matched (as written).</summary>
    Word: string;
    /// <summary>The call chain from the program block; '' for a pump written in the block.</summary>
    Via: string;
    /// <summary>The program-block line that starts the chain; the pump's own line when Via is ''.</summary>
    FromLine: Integer;
  end;

  /// <summary>Finds the pump sites of a program-block prefix through the call graph of one index.</summary>
  /// <remarks>
  /// Read-only; owns its name cache, not the index. Not thread-safe.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Query.HappensBefore.Handlers.THbHandlerOrderer.ReadProgram (DRagLint.Query.HappensBefore.Handlers.pas)</para>
  /// <para>Used in units: DRagLint.Query.HappensBefore.Handlers</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  THbPumpWalker = class
  strict private
    FIndex: TChartsIndex;
    FNames: TDictionary<Int64, string>;
    /// <summary>Loads the qualified names of pIds into FNames.</summary>
    /// <param name="pIds">symbols.id values; nil loads nothing.</param>
    procedure LoadNames(const pIds: TArray<Int64>);
    /// <summary>The call chain that reached pRoutineId, from the program block down to it.</summary>
    /// <param name="pRoutineId">symbols.id of the routine at the end of the chain.</param>
    /// <param name="pParent">routine -> the routine that reached it first (0 = the program block).</param>
    /// <returns>`A -> B -> C` with qualified names (`#id` for an unnamed one).</returns>
    function ChainOf(pRoutineId: Int64; const pParent: TDictionary<Int64, Int64>): string;
  public
    /// <summary>Creates a walker over an open index.</summary>
    /// <param name="pIndex">The project index; must stay open while the walker lives. Not owned.</param>
    constructor Create(const pIndex: TChartsIndex);
    /// <summary>Frees the name cache (not the index).</summary>
    destructor Destroy; override;
    /// <summary>Every place where the lines pFirstLine..pLastLine of a program block can pump messages:
    /// a reference named in pDirectWords written there, and a reference named in HB_PUMP_WORDS in any
    /// routine those lines reach through resolved call edges.</summary>
    /// <param name="pFileId">files.id of the program file.</param>
    /// <param name="pProgramId">symbols.id of the program (a reference of the block may carry it as its
    /// enclosing symbol).</param>
    /// <param name="pFirstLine">First line of the prefix (1-based).</param>
    /// <param name="pLastLine">Last line of the prefix (1-based, inclusive).</param>
    /// <param name="pDirectWords">The names that count when written in the block itself.</param>
    /// <param name="pWhyIncomplete">Out: '' or why the list may miss a pump (the walk hit
    /// HB_PUMP_MAX_ROUTINES).</param>
    /// <returns>The sites sorted by file, line and column, one per position; nil when none.</returns>
    function SitesOf(pFileId, pProgramId: Int64; pFirstLine, pLastLine: Integer; const pDirectWords: array of string;
      out pWhyIncomplete: string): TArray<THbPumpSite>;
  end;

/// <summary>The text that names one pump site in an answer: `ShowModal, line 16` for a pump written in the
/// block (the pre-1.68 form), else `ShowModal in uLogin.TLoginBox.ShowLogin (uLogin.pas:24), reached from
/// line 14 through uLogin.DoLogin -> uLogin.TLoginBox.ShowLogin`.</summary>
/// <param name="pSite">The site.</param>
/// <returns>The text; never empty.</returns>
function HbPumpText(const pSite: THbPumpSite): string;

implementation

uses
  System.SysUtils
, System.Generics.Defaults
  ;

const
  CHAIN_SEP = ' -> ';
  LIST_SEP = ',';

function IdList(const pIds: TArray<Int64>): string;
begin
  Result:= '';
  for var Id in pIds do Result:= (if Result <> '' then Result + LIST_SEP else '') + IntToStr(Id);
end;

function WordList(const pWords: array of string): string;
begin
  Result:= '';
  for var W in pWords do
    Result:= (if Result <> '' then Result + LIST_SEP else '') + '''' + TChartsIndex.SqlText(LowerCase(W)) + '''';
end;

{ The routine that holds a reference row (column enc); 0 for the program block (no enclosing symbol, or the
  program itself). }
function RoutineOf(const pRow: TIndexRow; pProgramId: Int64): Int64;
begin
  Result:= StrToInt64Def(pRow.S('enc'), 0);
  if Result = pProgramId then Result:= 0;
end;

function HbPumpText(const pSite: THbPumpSite): string;
begin
  Result:= if pSite.Via = '' then Format('%s, line %d', [pSite.Word, pSite.Site.Line])
    else Format('%s in %s (%s:%d), reached from line %d through %s', [pSite.Word, pSite.Site.Routine,
      ExtractFileName(pSite.Site.FileName), pSite.Site.Line, pSite.FromLine, pSite.Via]);
end;

procedure THbPumpWalker.LoadNames(const pIds: TArray<Int64>);
begin
  if pIds = nil then Exit;
  var R:= FIndex.Query('SELECT id, qualified_name AS q FROM symbols WHERE id IN (' + IdList(pIds) + ')');
  try
    for var Row in R do FNames.AddOrSetValue(StrToInt64Def(Row.S('id'), 0), Row.S('q'));
  finally
    R.Free;
  end;
end;

function THbPumpWalker.ChainOf(pRoutineId: Int64; const pParent: TDictionary<Int64, Int64>): string;
begin
  Result:= '';
  var Id:= pRoutineId;
  var Steps:= 0;
  { Parent is a tree (first discovery wins), so the walk up ends at a start routine (parent 0) }
  while (Id <> 0) and (Steps <= HB_PUMP_MAX_ROUTINES) do
  begin
    var Name: string;
    if not FNames.TryGetValue(Id, Name) then Name:= '#' + IntToStr(Id);
    Result:= if Result <> '' then Name + CHAIN_SEP + Result else Name;
    var Up: Int64;
    Id:= if pParent.TryGetValue(Id, Up) then Up else 0;
    Inc(Steps);
  end;
end;

constructor THbPumpWalker.Create(const pIndex: TChartsIndex);
begin
  inherited Create;
  FIndex:= pIndex;
  FNames:= TDictionary<Int64, string>.Create;
end;

destructor THbPumpWalker.Destroy;
begin
  FNames.Free;
  inherited;
end;

function THbPumpWalker.SitesOf(pFileId, pProgramId: Int64; pFirstLine, pLastLine: Integer;
  const pDirectWords: array of string; out pWhyIncomplete: string): TArray<THbPumpSite>;
const
  SQL_PUMPS = 'SELECT f.path, r.start_line AS ln, r.start_col AS col, r.name_text AS w, ' +
    'COALESCE(r.enclosing_symbol_id, 0) AS enc FROM refs r JOIN files f ON f.id = r.file_id WHERE ';
  SQL_EDGES = 'SELECT COALESCE(r.enclosing_symbol_id, 0) AS enc, c.target_symbol_id AS t, MIN(r.start_line) AS ln ' +
    'FROM call_edges c JOIN refs r ON r.id = c.ref_id WHERE ';
var
  Found: TList<THbPumpSite>;
  Seen: TDictionary<string, Boolean>;
  Parent: TDictionary<Int64, Int64>;
  StartLine: TDictionary<Int64, Integer>;

  procedure Add(const pPath: string; pLine, pCol: Integer; pRoutineId: Int64; const pWord: string);
  begin
    var Key:= Format('%s|%d|%d', [pPath, pLine, pCol]);
    if Seen.ContainsKey(Key) then Exit;
    Seen.Add(Key, True);
    var P:= Default(THbPumpSite);
    P.Site.FileName:= pPath;
    P.Site.Line:= pLine;
    P.Site.Col:= pCol;
    P.Site.RoutineId:= pRoutineId;
    P.Word:= pWord;
    P.FromLine:= pLine;
    if pRoutineId <> 0 then
    begin
      if not FNames.TryGetValue(pRoutineId, P.Site.Routine) then P.Site.Routine:= '';
      P.Via:= ChainOf(pRoutineId, Parent);
      var Top:= pRoutineId;
      var Up: Int64;
      while Parent.TryGetValue(Top, Up) and (Up <> 0) do Top:= Up;
      if not StartLine.TryGetValue(Top, P.FromLine) then P.FromLine:= 0;
    end;
    Found.Add(P);
  end;

  { the pump references a WHERE clause selects }
  procedure ReadPumps(const pWhere: string);
  begin
    var R:= FIndex.Query(SQL_PUMPS + pWhere);
    try
      for var Row in R do
        Add(Row.S('path'), Row.I('ln'), Row.I('col'), RoutineOf(Row, pProgramId), Row.S('w'));
    finally
      R.Free;
    end;
  end;

  { the routines the calls a WHERE clause selects reach, not seen before; a root (the program block calls
    it) has parent 0 and remembers the line of its first call }
  function ReadEdges(const pWhere: string): TArray<Int64>;
  begin
    Result:= nil;
    var R:= FIndex.Query(SQL_EDGES + pWhere + ' AND ' + FIndex.CallsOnlySql('c') +
      ' GROUP BY enc, c.target_symbol_id ORDER BY enc, c.target_symbol_id');
    try
      for var Row in R do
      begin
        var T:= StrToInt64Def(Row.S('t'), 0);
        if (T = 0) or Parent.ContainsKey(T) then Continue;
        var Enc:= RoutineOf(Row, pProgramId);
        Parent.Add(T, Enc);
        if Enc = 0 then StartLine.Add(T, Row.I('ln'));
        Result:= Result + [T];
      end;
    finally
      R.Free;
    end;
  end;

begin
  pWhyIncomplete:= '';
  Found:= TList<THbPumpSite>.Create;
  Seen:= TDictionary<string, Boolean>.Create;
  Parent:= TDictionary<Int64, Int64>.Create;
  StartLine:= TDictionary<Int64, Integer>.Create;
  try
    var InBlock:= Format('r.file_id = %d AND r.start_line BETWEEN %d AND %d AND (r.enclosing_symbol_id IS NULL ' +
      'OR r.enclosing_symbol_id = %d)', [pFileId, pFirstLine, pLastLine, pProgramId]);
    ReadPumps(InBlock + ' AND lower(r.name_text) IN (' + WordList(pDirectWords) + ')');
    var Words:= WordList(HB_PUMP_WORDS);
    var Frontier:= ReadEdges(InBlock);
    while Frontier <> nil do
    begin
      if Parent.Count > HB_PUMP_MAX_ROUTINES then
      begin
        pWhyIncomplete:= Format('the routines below the program block exceed %d: a pump cannot be ruled out',
          [HB_PUMP_MAX_ROUTINES]);
        Break;
      end;
      LoadNames(Frontier);
      var InFrontier:= 'r.enclosing_symbol_id IN (' + IdList(Frontier) + ')';
      ReadPumps(InFrontier + ' AND lower(r.name_text) IN (' + Words + ')');
      Frontier:= ReadEdges(InFrontier);
    end;
    Found.Sort(TComparer<THbPumpSite>.Construct(
      function(const pLeft, pRight: THbPumpSite): Integer
      begin
        Result:= CompareText(pLeft.Site.FileName, pRight.Site.FileName);
        if Result = 0 then Result:= pLeft.Site.Line - pRight.Site.Line;
        if Result = 0 then Result:= pLeft.Site.Col - pRight.Site.Col;
      end));
    Result:= Found.ToArray;
  finally
    StartLine.Free;
    Parent.Free;
    Seen.Free;
    Found.Free;
  end;
end;

end.