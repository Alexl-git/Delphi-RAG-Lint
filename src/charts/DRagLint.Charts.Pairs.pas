unit DRagLint.Charts.Pairs;

(* report-pairs.json: which SERVER and SQL-script index belong with a CLIENT project index, and
  the engine asked as a child process (resolve-dbs) to check what the pairing file names.

  ONE implementation of Ask-Report.ps1's step 2 ("the other indexes, from the pairing file"),
  shared by the two engine paths that must answer exactly as Ask-Report does: `drag-lint ask`
  (DRagLint.Charts.AskVerb) and the in-process producer `drag-lint compare` uses
  (DRagLint.Charts.Producer.Delphi). Every refusal is an EReportPairStop carrying Ask-Report's
  exit code and message. *)

interface

uses
  System.SysUtils, System.JSON;

type
  /// <summary>One entry of report-pairs.json.</summary>
  /// <remarks>
  /// A value record; every path is as written in the file.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.Pairs.pas) ?, DRagLint.Charts.AskVerb.TAskRun.ResolveProject (DRagLint.Charts.AskVerb.pas) ?, DRagLint.Charts.Pairs.FindReportPair (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Pairs.LoadReportPairs (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Pairs.PairOtherIndexes (DRagLint.Charts.Pairs.pas) ?</para>
  /// <para>Used in units: DRagLint.Charts.AskVerb, DRagLint.Charts.Pairs</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReportPair = record
    /// <summary>The pair's name, for messages.</summary>
    Name      : string;
    /// <summary>The CLIENT project index.</summary>
    Client    : string;
    /// <summary>The SERVER project index.</summary>
    Server    : string;
    /// <summary>The SQL-script index.</summary>
    Sql       : string;
    /// <summary>The manifest section that indexes Sql ('' = none named).</summary>
    SqlSection: string;
  end;

  /// <summary>A loaded pairing file.</summary>
  /// <remarks>
  /// A value record. Found False means FileName does not exist and Pairs is empty.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.AskVerb.pas) ?, declaration (DRagLint.Charts.Pairs.pas) ?, DRagLint.Charts.Pairs.CheckConfigured (DRagLint.Charts.Pairs.pas) ?, DRagLint.Charts.Pairs.LoadReportPairs (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Pairs.RefuseUnpaired (DRagLint.Charts.Pairs.pas) ? (+1 more)</para>
  /// <para>Used in units: DRagLint.Charts.AskVerb, DRagLint.Charts.Pairs</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TReportPairs = record
    /// <summary>The report-pairs.json looked at (named in every message).</summary>
    FileName: string;
    /// <summary>True when FileName exists.</summary>
    Found   : Boolean;
    /// <summary>Its entries, in file order.</summary>
    Pairs   : TArray<TReportPair>;
  end;

  /// <summary>A refusal of Ask-Report's: the exit code travels with the message (Stop-Ask).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.Charts.Pairs.CheckConfigured (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Pairs.LoadReportPairs (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Pairs.PairOtherIndexes (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Pairs.RefuseUnpaired (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Producer.Delphi.ProjectIndex (DRagLint.Charts.Producer.Delphi.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.Charts.AskVerb, DRagLint.Charts.Pairs, DRagLint.Charts.Producer.Delphi</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EReportPairStop = class(Exception)
  private
    FCode: Integer;
  public
    /// <summary>Creates the refusal.</summary>
    /// <param name="pCode">Ask-Report's exit code: 1 refused, 2 setup, 3 stale.</param>
    /// <param name="pMessage">The message, without the 'ask-report: ' prefix.</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Charts.AskVerb.RunAskCore (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.AskVerb.TAskRun.Stop (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.Pairs.CheckConfigured (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Pairs.LoadReportPairs (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Pairs.PairOtherIndexes (DRagLint.Charts.Pairs.pas) (+2 more)</para>
    /// <para>Calls: System.SysUtils.Exception.Create/1</para>
    /// <para>constructor</para>
    /// <para>Writes: FCode</para>
    /// <seealso cref="System.SysUtils.Exception.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor CreateCode(pCode: Integer; const pMessage: string);
    /// <summary>Ask-Report's exit code.</summary>
    property Code: Integer read FCode;
  end;

/// <summary>Whether two index paths name the same file, as Windows compares them.</summary>
/// <param name="pA">A path, relative or full.</param>
/// <param name="pB">A path, relative or full.</param>
/// <returns>False when either is ''. Pure.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.TAskRun.ReindexCommand (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.Pairs.CheckConfigured (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Pairs.FindReportPair (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Pairs.PairOtherIndexes (DRagLint.Charts.Pairs.pas)</para>
/// <para>Calls: System.SysUtils.ExpandFileName, System.SysUtils.SameText/2</para>
/// <para>Returns: (pA &lt;&gt; '') and (pB &lt;&gt; '') and SameText(ExpandFileName(pA), ExpandFileName(pB))</para>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function SameIndexPath(const pA, pB: string): Boolean;

/// <summary>The default report-pairs.json: ONE order for the engine and Ask-Report.ps1 (Resolve-ReportPairsFile).</summary>
/// <param name="pScriptPath">A file or folder in the charts scripts folder, for the charts-home step (3); '' resolves
/// it (DRagLint.Charts.Tools.ResolveChartsHome: DRAGLINT_CHARTS_DIR, then the layout beside the exe).</param>
/// <returns>After an explicit --pairs-file, in order: (1) report-pairs.json in the charts home that DRAGLINT_CHARTS_DIR
/// names (the folder above the scripts folder it points at), when the variable is set and the file exists -- the
/// explicit override; (2) the user's %APPDATA%\drag-lint\report-pairs.json, when it exists; (3) the report-pairs.json
/// shipped in the charts home (pScriptPath, else the layout beside the exe), when it exists; (4) the %APPDATA% path,
/// the place to create it (the charts-home path when APPDATA is unset).</returns>
/// <remarks>
/// Pairs are user data (the installer ships only report-pairs.example.json), so a user's own file beats the charts-home
/// copy. CHARTSDIR25 made the engine and Ask-Report.ps1 agree: the script used to ignore DRAGLINT_CHARTS_DIR.
/// Reads the environment; otherwise pure.
/// </remarks>
function ResolveReportPairsFile(const pScriptPath: string = ''): string;  // dl:ok unused-public-symbol@81ba, default-parameter@81ba -- REVIEWED 2026-12-23 INT25-C: public for DLTester v250chartsdir25; '' is the documented no-script case

/// <summary>Loads a pairing file.</summary>
/// <param name="pFile">The report-pairs.json; '' = ResolveReportPairsFile(pScriptPath).</param>
/// <param name="pScriptPath">Passed to ResolveReportPairsFile when pFile is ''.</param>
/// <returns>The file name looked at, whether it exists, and its 'pairs' entries.</returns>
/// <exception cref="EReportPairStop">Code 1 when the file exists and is not valid JSON.</exception>
/// <exception cref="EJSONParseException"><!-- drag-lint:auto exc -->via System.JSON.TJSONValue.ParseJSONValue</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.RunAskCore (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.Producer.Delphi.PairedIndexes (DRagLint.Charts.Producer.Delphi.pas)</para>
/// <para>Calls: Default, DRagLint.Charts.Pairs.EReportPairStop.CreateCode, DRagLint.Charts.Pairs.ResolveReportPairsFile, System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.JSON.TJSONArray.GetEnumerator, System.JSON.TJSONValue.GetValue/1, System.JSON.TJSONValue.ParseJSONValue/3, System.JSON.TJSONValue.TryGetValue/1, TJSONObject</para>
/// <para>Returns: Default(TReportPairs)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Charts.Pairs.EReportPairStop.CreateCode"/>
/// <seealso cref="DRagLint.Charts.Pairs.ResolveReportPairsFile"/>
/// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
/// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
/// <seealso cref="System.JSON.TJSONArray.GetEnumerator"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function LoadReportPairs(const pFile: string; const pScriptPath: string = ''): TReportPairs;

/// <summary>The first pair that names an index as its client or its server.</summary>
/// <param name="pPairs">The entries.</param>
/// <param name="pDb">The index.</param>
/// <param name="pPair">The pair found; Default(TReportPair) when none.</param>
/// <returns>True when one names it. Pure.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.TAskRun.ResolveProject (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.Pairs.PairOtherIndexes (DRagLint.Charts.Pairs.pas)</para>
/// <para>Calls: Default, DRagLint.Charts.Pairs.SameIndexPath</para>
/// <para>Returns: True; False</para>
/// <para>Mutates: pPair (out)</para>
/// <seealso cref="DRagLint.Charts.Pairs.SameIndexPath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindReportPair(const pPairs: TArray<TReportPair>; const pDb: string; out pPair: TReportPair): Boolean;

/// <summary>Runs the engine as a child process and returns its JSON document.</summary>
/// <param name="pEngine">The engine executable.</param>
/// <param name="pArgs">Its arguments, each quoted as needed.</param>
/// <param name="pExit">Its exit code; -1 when it could not be started.</param>
/// <param name="pAnyExit">True = read the answer also when the exit code is not zero (a refusal that says why in JSON).</param>
/// <returns>nil on a non-zero exit, a timeout or no JSON; otherwise a document the caller frees.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.TAskRun.ReindexCommand (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.AskVerb.TAskRun.ResolveProject (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.Pairs.CheckConfigured (DRagLint.Charts.Pairs.pas), DRagLint.Charts.Pairs.ResolveProjectIndex (DRagLint.Charts.Pairs.pas)</para>
/// <para>Calls: DRagLint.Charts.Pairs.EngineJson, DRagLint.Charts.Process.QuoteArg, DRagLint.Charts.Process.RunCapture</para>
/// <para>Returns: nil; EngineJson(Run.StdOut)</para>
/// <para>Mutates: pExit (out)</para>
/// <seealso cref="DRagLint.Charts.Pairs.EngineJson"/>
/// <seealso cref="DRagLint.Charts.Process.QuoteArg"/>
/// <seealso cref="DRagLint.Charts.Process.RunCapture"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function AskEngine(const pEngine: string; const pArgs: array of string; out pExit: Integer; pAnyExit: Boolean = False): TJSONValue;

/// <summary>The non-empty strings of a JSON array.</summary>
/// <param name="pValue">Any JSON value, or nil.</param>
/// <returns>Empty for anything but an array. Pure.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.TAskRun.ResolveProject (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.Pairs.CheckConfigured (DRagLint.Charts.Pairs.pas)</para>
/// <para>Calls: System.Generics.Collections.TEnumerator.DoGetCurrent, System.Generics.Collections.TEnumerator.MoveNext, System.JSON.TJSONArray.GetEnumerator, TJSONArray</para>
/// <seealso cref="System.Generics.Collections.TEnumerator.DoGetCurrent"/>
/// <seealso cref="System.Generics.Collections.TEnumerator.MoveNext"/>
/// <seealso cref="System.JSON.TJSONArray.GetEnumerator"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function JsonStrings(const pValue: TJSONValue): TArray<string>;

/// <summary>The index of a project: the one the engine's own `resolve-dbs --project` names (the manifest section that claims the
/// project file), else the index at the usual place beside the project (_D-RAG\[name].sqlite) when that file exists. Shared by the
/// ask verb and the in-process producer so the two cannot resolve a project differently.</summary>
/// <param name="pEngine">The engine executable asked.</param>
/// <param name="pProject">The project file (.dproj / .dpr); a relative path resolves against the
/// current directory.</param>
/// <param name="pDb">Receives the index the engine names, or '' when it names none.</param>
/// <param name="pWhy">Receives the refusal when the result is False ('project file not found: ...', or 'no index for ...' with
/// the command that builds one); '' otherwise.</param>
/// <returns>True when the engine names an index. Whether that file exists is NOT tested: an index
/// the manifest names may not have been built yet, and the caller words that refusal.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.TAskRun.ResolveProject (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.Producer.Delphi.ProjectIndex (DRagLint.Charts.Producer.Delphi.pas)</para>
/// <para>Calls: DRagLint.Charts.Pairs.AskEngine, System.JSON.TJSONValue.GetValue/1, System.SysUtils.ExpandFileName, System.SysUtils.Format/2, TJSONObject</para>
/// <para>Returns: False; pDb &lt;&gt; ''</para>
/// <para>Mutates: pDb (out), pWhy (out)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.Charts.Pairs.AskEngine"/>
/// <seealso cref="System.JSON.TJSONValue.GetValue"/>
/// <seealso cref="System.SysUtils.ExpandFileName"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ResolveProjectIndex(const pEngine, pProject: string; out pDb, pWhy: string): Boolean;

/// <summary>The index beside the project that holds a source file, for a file no manifest section covers.</summary>
/// <param name="pFile">A .pas or .dfm; a relative path resolves against the current directory.</param>
/// <returns>The one index in the nearest _D-RAG folder upwards that belongs to a project there and lists the file; '' when there is
/// none or more than one.</returns>
/// <remarks>Reads the indexes; writes nothing.</remarks>
function IndexBesideUnit(const pFile: string): string;

type
  /// <summary>What one question needs paired, and how its caller names its own flags.</summary>
  /// <remarks>
  /// A value record.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.Pairs.pas) ?, DRagLint.Charts.AskVerb.TAskRun.ResolveOthers (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.Pairs.PairOtherIndexes (DRagLint.Charts.Pairs.pas) ?, DRagLint.Charts.Pairs.RefuseUnpaired (DRagLint.Charts.Pairs.pas) ?, DRagLint.Charts.Producer.Delphi.PairedIndexes (DRagLint.Charts.Producer.Delphi.pas)</para>
  /// <para>Used in units: DRagLint.Charts.AskVerb, DRagLint.Charts.Pairs, DRagLint.Charts.Producer.Delphi</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPairRequest = record
    /// <summary>The normalised question id (named in messages).</summary>
    Question  : string;
    /// <summary>The project index as given (named in messages).</summary>
    Db        : string;
    /// <summary>The engine asked `resolve-dbs --json` to check a path taken from the file.</summary>
    Engine    : string;
    /// <summary>The question reads the SERVER index (round-trip, lands-where).</summary>
    NeedServer: Boolean;
    /// <summary>The question reads the SQL-script index.</summary>
    NeedSql   : Boolean;
    /// <summary>The question draws a counterpart (crosses-boundary).</summary>
    WantOther : Boolean;
    /// <summary>The caller's server override flag, named in a refusal: '-ServerDbPath' (Ask-Report)
    /// or '--server-db' (the ask verb).</summary>
    ServerFlag: string;
    /// <summary>The caller's SQL override flag, named in a refusal: '-SqlDbPath' (Ask-Report) or
    /// '--sql-db' (the ask verb).</summary>
    SqlFlag   : string;
  end;

  /// <summary>The other indexes of one question: as given, then as paired.</summary>
  /// <remarks>
  /// A value record; '' = not given.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Charts.Pairs.pas) ?, DRagLint.Charts.AskVerb.TAskRun.ResolveOthers (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.Pairs.PairOtherIndexes (DRagLint.Charts.Pairs.pas) ?, DRagLint.Charts.Producer.Delphi.PairedIndexes (DRagLint.Charts.Producer.Delphi.pas), DRagLint.Charts.Producer.Delphi.TDelphiProducer.Produce (DRagLint.Charts.Producer.Delphi.pas) ?</para>
  /// <para>Used in units: DRagLint.Charts.AskVerb, DRagLint.Charts.Pairs, DRagLint.Charts.Producer.Delphi</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TPairedIndexes = record
    /// <summary>The SERVER index.</summary>
    Server: string;
    /// <summary>The SQL-script index.</summary>
    Sql   : string;
    /// <summary>The crosses-boundary counterpart.</summary>
    Other : string;
  end;

/// <summary>Ask-Report's step 2: fills the SERVER / SQL / counterpart index a question reads from
/// the pairing file, when it was not given.</summary>
/// <param name="pPairs">The loaded pairing file.</param>
/// <param name="pRequest">The question, its project index, the engine and the caller's flag names.</param>
/// <param name="pIndexes">The indexes given; on return each empty one the question needs is filled
/// from the pair that names pRequest.Db (Server and Sql from the pair, Other from its far side).</param>
/// <exception cref="EReportPairStop">Code 2 -- a server or SQL index is needed and no pair names
/// the project index (the file is missing, or has no entry); a server is needed and the project
/// index is the pair's SERVER; or a path taken from the file is neither one resolve-dbs lists nor an index beside its project.</exception>
/// <remarks>
/// A crosses-boundary question with no pair keeps Other '' and does not refuse (the
/// bundler draws one side and says so). A round-trip with no pair reads the project index for every part that was not given: a program
/// without a server of its own is one index. Asks the engine only when a path came from the file.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.Charts.AskVerb.TAskRun.ResolveOthers (DRagLint.Charts.AskVerb.pas), DRagLint.Charts.Producer.Delphi.PairedIndexes (DRagLint.Charts.Producer.Delphi.pas)</para>
/// <para>Calls: DRagLint.Charts.Pairs.CheckConfigured, DRagLint.Charts.Pairs.EReportPairStop.CreateCode, DRagLint.Charts.Pairs.FindReportPair, DRagLint.Charts.Pairs.RefuseUnpaired, DRagLint.Charts.Pairs.SameIndexPath, System.SysUtils.Format/2</para>
/// <para>Complexity: 15 (cyclomatic, outer body), 35 lines (full implementation)</para>
/// <seealso cref="DRagLint.Charts.Pairs.CheckConfigured"/>
/// <seealso cref="DRagLint.Charts.Pairs.EReportPairStop.CreateCode"/>
/// <seealso cref="DRagLint.Charts.Pairs.FindReportPair"/>
/// <seealso cref="DRagLint.Charts.Pairs.RefuseUnpaired"/>
/// <seealso cref="DRagLint.Charts.Pairs.SameIndexPath"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure PairOtherIndexes(const pPairs: TReportPairs; const pRequest: TPairRequest; var pIndexes: TPairedIndexes);

implementation

uses
  System.IOUtils, DRagLint.Charts.Index, DRagLint.Charts.Process, DRagLint.Charts.DocInsight
  , DRagLint.Core.Model  // dl:unit DRagLint.Core.Model accepted -- the name of the index folder is one constant of the engine
  , DRagLint.Charts.Tools  // dl:unit DRagLint.Charts.Tools accepted -- the variable that names the charts folder
  ;

const
  PAIRS_FILE_NAME = 'report-pairs.json';
  USER_PAIRS_REL = 'drag-lint\' + PAIRS_FILE_NAME;
  ONE_INDEX_QUESTION = 'round-trip'; { answers from one index when nothing else is named }
  ENGINE_TIMEOUT_MS = 120000;
  EXIT_REFUSED = 1;
  EXIT_SETUP = 2;

constructor EReportPairStop.CreateCode(pCode: Integer; const pMessage: string);
begin
  inherited Create(pMessage);
  FCode:= pCode;
end;

function SameIndexPath(const pA, pB: string): Boolean;
begin
  Result:= (pA <> '') and (pB <> '') and SameText(ExpandFileName(pA), ExpandFileName(pB));
end;

{ the user's own pairs file; '' without a user profile }
function UserPairsFile: string;
begin
  var AppData:= GetEnvironmentVariable('APPDATA');
  Result:= if AppData <> '' then TPath.Combine(AppData, USER_PAIRS_REL) else '';
end;

function ResolveReportPairsFile(const pScriptPath: string): string;
begin
  var User:= UserPairsFile;
  var Root, Scripts, Why: string;
  { 1: DRAGLINT_CHARTS_DIR, the explicit override }
  if (GetEnvironmentVariable(CHARTS_DIR_ENV_VAR) <> '') and ResolveChartsHome('', Root, Scripts, Why) then
  begin
    var Override: string:= TPath.Combine(Root, PAIRS_FILE_NAME);
    if TFile.Exists(Override) then Exit(Override);
  end;
  { 2: the user's own file }
  if (User <> '') and TFile.Exists(User) then Exit(User);
  { 3: the copy in the charts home }
  var Shipped: string:= if ResolveChartsHome(pScriptPath, Root, Scripts, Why) then TPath.Combine(Root, PAIRS_FILE_NAME) else '';
  if (Shipped <> '') and TFile.Exists(Shipped) then Exit(Shipped);
  { 4: where to create it }
  Result:= if User <> '' then User else Shipped;
end;

function LoadReportPairs(const pFile: string; const pScriptPath: string): TReportPairs;
begin
  Result:= Default(TReportPairs);
  Result.FileName:= if pFile <> '' then pFile else ResolveReportPairsFile(pScriptPath);
  Result.Found:= (Result.FileName <> '') and TFile.Exists(Result.FileName);
  if not Result.Found then Exit;
  var Doc:= TJSONObject.ParseJSONValue(TFile.ReadAllText(Result.FileName));
  if Doc = nil then
    raise EReportPairStop.CreateCode(EXIT_REFUSED, Result.FileName + ' is not valid JSON');
  try
    var Arr: TJSONArray;
    if not ((Doc is TJSONObject) and TJSONObject(Doc).TryGetValue<TJSONArray>('pairs', Arr)) then Exit;
    for var V in Arr do
    begin
      if (V is not TJSONObject) then Continue;
      var O:= TJSONObject(V);
      var P:= Default(TReportPair);
      P.Name:= O.GetValue<string>('name', '');
      P.Client:= O.GetValue<string>('client', '');
      P.Server:= O.GetValue<string>('server', '');
      P.Sql:= O.GetValue<string>('sql', '');
      P.SqlSection:= O.GetValue<string>('sqlSection', '');
      Result.Pairs:= Result.Pairs + [P];
    end;
  finally
    Doc.Free;
  end;
end;

function FindReportPair(const pPairs: TArray<TReportPair>; const pDb: string; out pPair: TReportPair): Boolean;
begin
  for var P in pPairs do
    if SameIndexPath(P.Client, pDb) or SameIndexPath(P.Server, pDb) then
    begin
      pPair:= P;
      Exit(True);
    end;
  pPair:= Default(TReportPair);
  Result:= False;
end;

{ The JSON document of an engine answer: the first LINE from which the rest parses (a note line
  such as '[note] ...' also starts with '['). nil when there is none; the caller frees it. }
function EngineJson(const pText: string): TJSONValue;
begin
  var Lines:= SplitAnswerLines(pText);
  for var I:= 0 to High(Lines) do
  begin
    var T:= Lines[I].TrimLeft;
    if not (T.StartsWith('{') or T.StartsWith('[')) then Continue;
    var Rest:= string.Join(#10, Lines, I, Length(Lines) - I);
    Result:= TJSONObject.ParseJSONValue(Rest);
    if Result <> nil then Exit;
  end;
  Result:= nil;
end;

function AskEngine(const pEngine: string; const pArgs: array of string; out pExit: Integer; pAnyExit: Boolean): TJSONValue;
var
  Run: TProcessResult;
begin
  Result:= nil;
  pExit:= -1;
  var Line:= QuoteArg(pEngine);
  for var A in pArgs do Line:= Line + ' ' + QuoteArg(A);
  if not RunCapture(Line, '', ENGINE_TIMEOUT_MS, Run) then Exit;
  pExit:= Run.ExitCode;
  if Run.TimedOut or ((Run.ExitCode <> 0) and not pAnyExit) then Exit;
  Result:= EngineJson(Run.StdOut);
end;

function JsonStrings(const pValue: TJSONValue): TArray<string>;
begin
  Result:= nil;
  if (pValue is not TJSONArray) then Exit;
  for var V in TJSONArray(pValue) do
    if (V is TJSONString) and (V.Value <> '') then Result:= Result + [V.Value];
end;

{ is pFile one of the files of the index pDb? }
function HoldsFile(const pDb, pFile: string): Boolean;
begin
  var Index:= TChartsIndex.Create(pDb);
  try
    var Rows:= Index.Query('SELECT 1 AS n FROM files WHERE LOWER(path) = ''' + LowerCase(TChartsIndex.SqlText(pFile)) + ''' LIMIT 1');
    try
      Result:= Rows.Count > 0;
    finally
      Rows.Free;
    end;
  finally
    Index.Free;
  end;
end;

function ResolveProjectIndex(const pEngine, pProject: string; out pDb, pWhy: string): Boolean;
var
  Code: Integer;
begin
  pDb:= '';
  pWhy:= '';
  if not TFile.Exists(pProject) then
  begin
    pWhy:= 'project file not found: ' + pProject;
    Exit(False);
  end;
  var Pj:= ExpandFileName(pProject);
  var Beside:= '';
  { a project outside the manifest answers with a non-zero exit code and still names the index beside the project }
  var J:= AskEngine(pEngine, ['resolve-dbs', '--project', Pj, '--json'], Code, True);
  try
    if J is TJSONObject then
    begin
      pDb:= TJSONObject(J).GetValue<string>('db', '');
      Beside:= TJSONObject(J).GetValue<string>('convention_db', '');
    end;
  finally
    J.Free;
  end;
  if (pDb = '') and (Beside <> '') and TFile.Exists(Beside) then pDb:= Beside;
  Result:= pDb <> '';
  if Result then Exit;
  pWhy:= Format('no index for %s (resolve-dbs --project, exit %d): no manifest section names the project', [Pj, Code]);
  if Beside <> '' then
    pWhy:= pWhy + Format(', and there is none beside it at %s -- build it: drag-lint index --project "%s" --db "%s"', [Beside, Pj, Beside]);
end;

{ <folder>\_D-RAG\<name>.sqlite with <name>.dproj or <name>.dpr in <folder>: the index of that project, in the manifest or not. }
function IsBesideItsProject(const pDb: string): Boolean;
begin
  var Dir:= ExtractFileDir(pDb);
  var Project:= TPath.Combine(ExtractFileDir(Dir), ChangeFileExt(ExtractFileName(pDb), ''));
  Result:= SameText(ExtractFileName(Dir), DRAG_HOME_DIR) and TFile.Exists(pDb) and (TFile.Exists(Project + '.dproj') or TFile.Exists(Project + '.dpr'));
end;

function IndexBesideUnit(const pFile: string): string;
begin
  Result:= '';
  var Dir:= ExtractFileDir(ExpandFileName(pFile));
  while True do
  begin
    var Home: string:= TPath.Combine(Dir, DRAG_HOME_DIR);
    if TDirectory.Exists(Home) then
    begin
      for var Db: string in TDirectory.GetFiles(Home, '*.sqlite') do
        if IsBesideItsProject(Db) and HoldsFile(Db, ExpandFileName(pFile)) then
        begin
          if Result <> '' then Exit('');
          Result:= Db;
        end;
      Exit;
    end;
    var Up:= ExtractFileDir(Dir);
    if (Up = '') or SameText(Up, Dir) then Exit;
    Dir:= Up;
  end;
end;

{ No pair names the project index and a server or SQL index is needed. The place to write a pair is the user's own file, also when the pairs
  were read from another one; what goes in is written out, no file of the program's own sources is named. }
procedure RefuseUnpaired(const pPairs: TReportPairs; const pRequest: TPairRequest);
const
  PAIR_EXAMPLE = '{"pairs":[{"name":"Orders","client":"<client index>","server":"<server index>","sql":"<SQL-script index>"}]}';
begin
  var Reads:= if pRequest.NeedServer then 'the SERVER index and ' else '';
  var Pass:= (if pRequest.NeedServer then pRequest.ServerFlag + ' and ' else '') + pRequest.SqlFlag;
  var Root, Scripts, Why: string;
  var Place:= pPairs.FileName;
  if (UserPairsFile <> '') and ResolveChartsHome('', Root, Scripts, Why) and SameIndexPath(TPath.Combine(Root, PAIRS_FILE_NAME), Place) then
    Place:= UserPairsFile;
  raise EReportPairStop.CreateCode(EXIT_SETUP, Format('%s also reads %sthe SQL-script index, and no pair names them for %s -- pass %s, or write ' +
    'the pair into %s: %s', [pRequest.Question, Reads, pRequest.Db, Pass, Place, PAIR_EXAMPLE]));
end;

{ A pairing-file path must still be one the manifest configures. }
procedure CheckConfigured(const pPairs: TReportPairs; const pEngine: string; const pFromPairs: TArray<string>);
var
  Code: Integer;
begin
  var J:= AskEngine(pEngine, ['resolve-dbs', '--json'], Code);
  var Known: TArray<string>;
  try
    Known:= JsonStrings(J);
  finally
    J.Free;
  end;
  for var F in pFromPairs do
  begin
    var Found:= False;
    for var K in Known do
      if SameIndexPath(K, F) then Found:= True;
    if not Found and not IsBesideItsProject(ExpandFileName(F)) then
      raise EReportPairStop.CreateCode(EXIT_SETUP, Format('%s names %s, which the engine''s manifest no longer configures (resolve-dbs) -- fix the pair',
        [pPairs.FileName, F]));
  end;
end;

procedure PairOtherIndexes(const pPairs: TReportPairs; const pRequest: TPairRequest; var pIndexes: TPairedIndexes);
var
  Pair: TReportPair;
begin
  var MissServer:= pRequest.NeedServer and (pIndexes.Server = '');
  var MissSql:= pRequest.NeedSql and (pIndexes.Sql = '');
  var MissOther:= pRequest.WantOther and (pIndexes.Other = '');
  if not (MissServer or MissSql or MissOther) then Exit;
  if not FindReportPair(pPairs.Pairs, pRequest.Db, Pair) then
  begin
    if SameText(pRequest.Question, ONE_INDEX_QUESTION) then
    begin
      { a program without a server of its own is the ordinary case: the trace reads the one index for every part and says what it lacks }
      if MissServer then pIndexes.Server:= pRequest.Db;
      if MissSql then pIndexes.Sql:= pRequest.Db;
      Exit;
    end;
    if pRequest.NeedServer or pRequest.NeedSql then
      RefuseUnpaired(pPairs, pRequest);
    { crosses-boundary without a counterpart draws one side and says so (the bundler's own behaviour) }
    Exit;
  end;
  var FromPairs: TArray<string>:= nil;
  if MissServer then
  begin
    if not SameIndexPath(Pair.Client, pRequest.Db) then
      raise EReportPairStop.CreateCode(EXIT_SETUP, Format('%s starts from the CLIENT index; %s is the SERVER of pair ''%s'' in %s -- pass the client project',
        [pRequest.Question, pRequest.Db, Pair.Name, pPairs.FileName]));
    pIndexes.Server:= Pair.Server;
    FromPairs:= FromPairs + [Pair.Server];
  end;
  if MissSql then
  begin
    pIndexes.Sql:= Pair.Sql;
    FromPairs:= FromPairs + [Pair.Sql];
  end;
  if MissOther then
  begin
    pIndexes.Other:= if SameIndexPath(Pair.Client, pRequest.Db) then Pair.Server else Pair.Client;
    FromPairs:= FromPairs + [pIndexes.Other];
  end;
  CheckConfigured(pPairs, pRequest.Engine, FromPairs);
end;

end.
