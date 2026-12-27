unit DRagLint.Lint.ScanShard;

/// <summary>2.9: what a scan process of lint-all --jobs is given and what it hands back. The plan holds the files of the run in the
/// order of the report; the result holds, per file, the findings and everything else the scan of that file left behind, so that the
/// parent can go on as if it had scanned the file itself.</summary>
/// <remarks>The files live in a folder of the run and are read by the same program that wrote them: no version, no other reader.
/// A result without its end mark is a process that did not finish; it is never taken for a short one.</remarks>

interface

uses
  System.Classes,
  System.SysUtils,
  DRagLint.Core.LintBudget,
  DRagLint.Core.Model,
  DRagLint.Lint.Linter,
  DRagLint.Lint.RuleGuard,
  DRagLint.Lint.SharedScope,
  DRagLint.V220.TypedFacts;

type
  /// <summary>A plan or a result that cannot be used: cut short, or of another program.</summary>
  EScanShard = class(Exception);

  /// <summary>A source file that could not be read.</summary>
  TUnreadSource = record
    /// <summary>The file.</summary>
    Path: string;
    /// <summary>Why.</summary>
    Reason: string;
  end;

  /// <summary>What a scan process is told.</summary>
  TScanPlan = record
    /// <summary>Every file of the run, in the order of the report.</summary>
    FilePaths: TArray<string>;
    /// <summary>Indexes into FilePaths in the order they are handed out.</summary>
    Order: TArray<Integer>;
    /// <summary>Names of the project-wide passes the processes do too, in the order of the report.</summary>
    Phases: TArray<string>;
    /// <summary>The rule ids named by review markers; the parent has looked for them once.</summary>
    MarkedRules: TArray<string>;
    /// <summary>The name of the shared counters.</summary>
    BoardName: string;
    /// <summary>Files that ended a scan process of an earlier try: they are named as not read and not looked at.</summary>
    Fatal: TArray<TUnreadSource>;
  end;

  /// <summary>One scanned file, one part of doc-drift, or one project-wide pass.</summary>
  TShardFile = record
    /// <summary>Its index in the plan's FilePaths or Phases; the number of the part.</summary>
    Index: Integer;
    /// <summary>The findings, in the order of the checks.</summary>
    Findings: TArray<TLintFinding>;
    /// <summary>Rules that raised on it.</summary>
    RuleSkips: TArray<TRuleSkip>;
    /// <summary>Files its checks could not read.</summary>
    Unread: TArray<TUnreadSource>;
    /// <summary>Exception classes it raises with a message (exceptions unit only).</summary>
    ExcCandidates: TArray<TDragExcCand>;
    /// <summary>Its bare raises (exceptions unit only).</summary>
    ExcSites: TArray<TDragExcSite>;
    /// <summary>doc-drift: changed files whose facts were not used.</summary>
    StaleFiles: TArray<string>;
    /// <summary>doc-drift: declarations that were not graded because of them.</summary>
    StaleDecls: Integer;
    /// <summary>Checks that gave no answer because the index of another project could not be asked.</summary>
    Withheld: TArray<TUndecidedSite>;
    /// <summary>What was asked of the indexes of other projects.</summary>
    OtherIndexes: TArray<TOtherIndexUse>;
    /// <summary>A project-wide pass that raised: nothing of this record counts, the parent does the pass itself.</summary>
    Undone: Boolean;
    /// <summary>Where the process's stderr stood when the work on it began.</summary>
    SaidFrom: Int64;
    /// <summary>Where it stood when the file was done.</summary>
    SaidUpTo: Int64;
  end;

  /// <summary>The time of one check slot, summed over the files of the process.</summary>
  TShardSlot = record
    /// <summary>Stopwatch ticks.</summary>
    Ticks: Int64;
    /// <summary>Files it ran on.</summary>
    Files: Int64;
    /// <summary>A rule of the run needed it.</summary>
    Ran: Boolean;
  end;

  /// <summary>The end of a result.</summary>
  TShardTotals = record
    /// <summary>Scanned files; must equal the number of file rows.</summary>
    Files: Integer;
    /// <summary>Parts of doc-drift; must equal the number of part rows.</summary>
    Docs: Integer;
    /// <summary>Project-wide passes; must equal the number of their rows.</summary>
    Phases: Integer;
    /// <summary>Processor seconds of them in this process.</summary>
    PhaseSeconds: Double;
    /// <summary>How many declarations doc-drift has in all processes together; -1 = the parent must do doc-drift itself.</summary>
    DocDecls: Integer;
    /// <summary>Processor seconds of doc-drift in this process.</summary>
    DocSeconds: Double;
    /// <summary>Processor seconds of the process so far.</summary>
    CpuSeconds: Double;
    /// <summary>False when no rule of the run looks at single files.</summary>
    AnyRule: Boolean;
    /// <summary>One per check slot of the scan.</summary>
    Slots: TArray<TShardSlot>;
    /// <summary>Ticks spent collecting findings.</summary>
    AppendTicks: Int64;
    /// <summary>Lookups of DelphiLSP types.</summary>
    Typed: TTypedCounts;
    /// <summary>A rule with typed facts has judged a unit.</summary>
    TypedRan: Boolean;
    /// <summary>The line about the field repository is written.</summary>
    SchemaSaid: Boolean;
    /// <summary>Rules left out by the time budget.</summary>
    Budget: TRuleBudgetTally;
  end;

  /// <summary>Everything one process handed back.</summary>
  TShardResult = record
    /// <summary>The project-wide passes it did, before the files.</summary>
    Phases: TArray<TShardFile>;
    /// <summary>In the order it scanned them.</summary>
    Files: TArray<TShardFile>;
    /// <summary>Its parts of doc-drift, in the order it did them, after the files.</summary>
    Docs: TArray<TShardFile>;
    /// <summary>The end.</summary>
    Totals: TShardTotals;
  end;

  /// <summary>Writes the result of one process, file by file.</summary>
  /// <remarks>Not thread-safe. Without Finish the result has no end mark.</remarks>
  TShardWriter = class
  strict private
    FStream: TBufferedFileStream;
    FFiles : Integer;
    FDocs  : Integer;
    FPhases: Integer;
    procedure PutRow(AKind: Integer; const AFile: TShardFile);
  public
    /// <summary>Creates the result file.</summary>
    /// <param name="APath">The file; replaced.</param>
    /// <remarks>An EFCreateError comes out when the file cannot be created.</remarks>
    constructor Create(const APath: string);
    /// <summary>Closes the file.</summary>
    destructor Destroy; override;
    /// <summary>Appends one project-wide pass.</summary>
    /// <param name="APhase">The pass with all it left behind.</param>
    /// <remarks>Before the first Add.</remarks>
    procedure AddPhase(const APhase: TShardFile);
    /// <summary>Appends one scanned file.</summary>
    /// <param name="AFile">The file with all it left behind.</param>
    procedure Add(const AFile: TShardFile);
    /// <summary>Appends one part of doc-drift.</summary>
    /// <param name="APart">The part with all it left behind.</param>
    /// <remarks>After the last Add.</remarks>
    procedure AddDoc(const APart: TShardFile);
    /// <summary>Appends the totals and the end mark and closes the file.</summary>
    /// <param name="ATotals">The totals; Files, Docs and Phases are set here.</param>
    procedure Finish(const ATotals: TShardTotals);
  end;

/// <summary>Writes a plan.</summary>
/// <param name="APath">The file; replaced.</param>
/// <param name="APlan">The plan.</param>
procedure WriteScanPlan(const APath: string; const APlan: TScanPlan);

/// <summary>Reads a plan.</summary>
/// <param name="APath">The file.</param>
/// <returns>The plan.</returns>
/// <exception cref="EScanShard">It is cut short or no plan.</exception>
function ReadScanPlan(const APath: string): TScanPlan;

/// <summary>Reads the result of one process.</summary>
/// <param name="APath">The file.</param>
/// <returns>The result.</returns>
/// <exception cref="EScanShard">It has no end mark, or fewer files than it says.</exception>
function ReadShardResult(const APath: string): TShardResult;

/// <summary>The order in which the files are handed out: the longest first, so that no process begins a long one at the end.</summary>
/// <param name="APaths">The files.</param>
/// <returns>Indexes into APaths; files of one length keep their order.</returns>
function LongestFirst(const APaths: TArray<string>): TArray<Integer>;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.IOUtils,
  System.Math;

const
  PLAN_MARK   = $4C503932; { also the last thing in the file }
  SHARD_MARK  = $4C533932;
  END_MARK    = $4C453932;
  ROW_FILE    = 1;
  ROW_TOTALS  = 2;
  ROW_DOC     = 3;
  ROW_PHASE   = 4;
  BUFFER_SIZE = 256 * 1024;

type
  { Plain values and strings to and from a stream. A string keeps its UTF-16 units: a message can quote source text that is no valid UTF-8. }
  TShardStream = class helper for TStream
  public
    procedure PutInt(AValue: Integer);
    procedure PutInt64(AValue: Int64);
    procedure PutBool(AValue: Boolean);
    procedure PutText(const AValue: string);
    function GetInt: Integer;
    function GetInt64: Int64;
    function GetBool: Boolean;
    function GetText: string;
    function GetCount: Integer;
  end;

procedure TShardStream.PutInt(AValue: Integer);
begin
  WriteBuffer(AValue, SizeOf(AValue));
end;

procedure TShardStream.PutInt64(AValue: Int64);
begin
  WriteBuffer(AValue, SizeOf(AValue));
end;

procedure TShardStream.PutBool(AValue: Boolean);
begin
  PutInt(Ord(AValue));
end;

procedure TShardStream.PutText(const AValue: string);
begin
  PutInt(Length(AValue));
  if AValue <> '' then WriteBuffer(PChar(AValue)^, Length(AValue) * SizeOf(Char));
end;

function TShardStream.GetInt: Integer;
begin
  ReadBuffer(Result, SizeOf(Result));
end;

function TShardStream.GetInt64: Int64;
begin
  ReadBuffer(Result, SizeOf(Result));
end;

function TShardStream.GetBool: Boolean;
begin
  Result:= GetInt <> 0;
end;

function TShardStream.GetCount: Integer;
begin
  Result:= GetInt;
  if (Result < 0) or (Result > Size) then raise EScanShard.Create('a length in it is impossible');
end;

function TShardStream.GetText: string;
begin
  SetLength(Result, GetCount);
  if Result <> '' then ReadBuffer(PChar(Result)^, Length(Result) * SizeOf(Char));
end;

procedure PutTexts(AStream: TStream; const AValues: TArray<string>);
begin
  AStream.PutInt(Length(AValues));
  for var Value: string in AValues do AStream.PutText(Value);
end;

function GetTexts(AStream: TStream): TArray<string>;
begin
  SetLength(Result, AStream.GetCount);
  for var I: Integer:= 0 to High(Result) do Result[I]:= AStream.GetText;
end;

procedure PutUnread(AStream: TStream; const AValues: TArray<TUnreadSource>);
begin
  AStream.PutInt(Length(AValues));
  for var Source: TUnreadSource in AValues do
  begin
    AStream.PutText(Source.Path);
    AStream.PutText(Source.Reason);
  end;
end;

function GetUnread(AStream: TStream): TArray<TUnreadSource>;
begin
  SetLength(Result, AStream.GetCount);
  for var I: Integer:= 0 to High(Result) do
  begin
    Result[I].Path  := AStream.GetText;
    Result[I].Reason:= AStream.GetText;
  end;
end;

procedure PutLocations(AStream: TStream; const AValues: TArray<TLintLocation>);
begin
  AStream.PutInt(Length(AValues));
  for var Hop: TLintLocation in AValues do
  begin
    AStream.PutText(Hop.FilePath);
    AStream.PutInt(Hop.Line);
    AStream.PutInt(Hop.Col);
    AStream.PutText(Hop.Routine);
    AStream.PutText(Hop.Note);
  end;
end;

function GetLocations(AStream: TStream): TArray<TLintLocation>;
begin
  SetLength(Result, AStream.GetCount);
  for var I: Integer:= 0 to High(Result) do
  begin
    Result[I].FilePath:= AStream.GetText;
    Result[I].Line    := AStream.GetInt;
    Result[I].Col     := AStream.GetInt;
    Result[I].Routine := AStream.GetText;
    Result[I].Note    := AStream.GetText;
  end;
end;

{ Every field of the record: the test of this unit fills them all through RTTI and compares, so a new one cannot be forgotten here. }
procedure PutFinding(AStream: TStream; const AFinding: TLintFinding);
begin
  AStream.PutInt64(AFinding.Id);
  AStream.PutText(AFinding.RuleId);
  AStream.PutInt64(AFinding.FileId);
  AStream.PutText(AFinding.FilePath);
  AStream.PutInt(AFinding.StartLine);
  AStream.PutInt(AFinding.StartCol);
  AStream.PutInt(AFinding.EndLine);
  AStream.PutInt(AFinding.EndCol);
  AStream.PutText(AFinding.Severity);
  AStream.PutText(AFinding.Message);
  AStream.PutText(AFinding.SymbolName);
  AStream.PutInt(AFinding.Metric);
  AStream.PutText(AFinding.RelatedFile);
  AStream.PutInt(AFinding.RelatedLine);
  AStream.PutText(AFinding.ScopeFile);
  AStream.PutInt(AFinding.ScopeLine);
  AStream.PutText(AFinding.FixHint);
  AStream.PutInt(Ord(AFinding.FixKind));
  AStream.PutText(AFinding.FixText);
  AStream.PutText(AFinding.FixUses);
  AStream.PutText(AFinding.NoFixReason);
  PutLocations(AStream, AFinding.Path);
  AStream.PutInt(Length(AFinding.Paths));
  for var Way: TArray<TLintLocation> in AFinding.Paths do PutLocations(AStream, Way);
  AStream.PutText(AFinding.Via);
  AStream.PutText(AFinding.Certainty);
end;

function GetFinding(AStream: TStream): TLintFinding;
begin
  Result:= Default(TLintFinding);
  Result.Id         := AStream.GetInt64;
  Result.RuleId     := AStream.GetText;
  Result.FileId     := AStream.GetInt64;
  Result.FilePath   := AStream.GetText;
  Result.StartLine  := AStream.GetInt;
  Result.StartCol   := AStream.GetInt;
  Result.EndLine    := AStream.GetInt;
  Result.EndCol     := AStream.GetInt;
  Result.Severity   := AStream.GetText;
  Result.Message    := AStream.GetText;
  Result.SymbolName := AStream.GetText;
  Result.Metric     := AStream.GetInt;
  Result.RelatedFile:= AStream.GetText;
  Result.RelatedLine:= AStream.GetInt;
  Result.ScopeFile  := AStream.GetText;
  Result.ScopeLine  := AStream.GetInt;
  Result.FixHint    := AStream.GetText;
  Result.FixKind    := TLintFixKind(AStream.GetInt);
  Result.FixText    := AStream.GetText;
  Result.FixUses    := AStream.GetText;
  Result.NoFixReason:= AStream.GetText;
  Result.Path       := GetLocations(AStream);
  SetLength(Result.Paths, AStream.GetCount);
  for var I: Integer:= 0 to High(Result.Paths) do Result.Paths[I]:= GetLocations(AStream);
  Result.Via        := AStream.GetText;
  Result.Certainty  := AStream.GetText;
end;

{ TShardWriter }

constructor TShardWriter.Create(const APath: string);
begin
  inherited Create;
  FStream:= TBufferedFileStream.Create(APath, fmCreate, BUFFER_SIZE);
  FStream.PutInt(SHARD_MARK);
end;

destructor TShardWriter.Destroy;
begin
  FStream.Free;
  inherited Destroy;
end;

procedure TShardWriter.AddPhase(const APhase: TShardFile);
begin
  PutRow(ROW_PHASE, APhase);
  Inc(FPhases);
end;

procedure TShardWriter.Add(const AFile: TShardFile);
begin
  PutRow(ROW_FILE, AFile);
  Inc(FFiles);
end;

procedure TShardWriter.AddDoc(const APart: TShardFile);
begin
  PutRow(ROW_DOC, APart);
  Inc(FDocs);
end;

procedure TShardWriter.PutRow(AKind: Integer; const AFile: TShardFile);
begin
  FStream.PutInt(AKind);
  FStream.PutInt(AFile.Index);
  FStream.PutInt(Length(AFile.Findings));
  for var Finding: TLintFinding in AFile.Findings do PutFinding(FStream, Finding);
  FStream.PutInt(Length(AFile.RuleSkips));
  for var Skip: TRuleSkip in AFile.RuleSkips do
  begin
    PutTexts(FStream, Skip.RuleIds);
    FStream.PutText(Skip.FilePath);
    FStream.PutText(Skip.Reason);
    FStream.PutBool(Skip.OverBudget);
    FStream.PutText(Skip.Notice);
    FStream.PutText(Skip.Sentence);
    FStream.PutBool(Skip.Harmless);
  end;
  PutUnread(FStream, AFile.Unread);
  FStream.PutInt(Length(AFile.ExcCandidates));
  for var Cand: TDragExcCand in AFile.ExcCandidates do
  begin
    FStream.PutText(Cand.ClsName);
    FStream.PutText(Cand.Msg);
  end;
  FStream.PutInt(Length(AFile.ExcSites));
  for var Site: TDragExcSite in AFile.ExcSites do
  begin
    FStream.PutText(Site.FilePath);
    FStream.PutInt(Site.Line);
    FStream.PutInt(Site.Col);
    FStream.PutText(Site.Msg);
    FStream.PutText(Site.Raw);
  end;
  PutTexts(FStream, AFile.StaleFiles);
  FStream.PutInt(AFile.StaleDecls);
  FStream.PutInt(Length(AFile.Withheld));
  for var Site: TUndecidedSite in AFile.Withheld do
  begin
    FStream.PutText(Site.FilePath);
    FStream.PutInt(Site.Line);
    FStream.PutText(Site.Rule);
    FStream.PutText(Site.Project);
  end;
  FStream.PutInt(Length(AFile.OtherIndexes));
  for var Use: TOtherIndexUse in AFile.OtherIndexes do
  begin
    FStream.PutText(Use.Name);
    FStream.PutText(Use.Db);
    FStream.PutBool(Use.Opened);
    FStream.PutBool(Use.Asked);
    FStream.PutInt(Use.UsedThere);
  end;
  FStream.PutBool(AFile.Undone);
  FStream.PutInt64(AFile.SaidFrom);
  FStream.PutInt64(AFile.SaidUpTo);
end;

procedure TShardWriter.Finish(const ATotals: TShardTotals);
begin
  FStream.PutInt(ROW_TOTALS);
  FStream.PutInt(FFiles);
  FStream.PutInt(FDocs);
  FStream.PutInt(FPhases);
  FStream.WriteBuffer(ATotals.PhaseSeconds, SizeOf(ATotals.PhaseSeconds));
  FStream.PutInt(ATotals.DocDecls);
  FStream.WriteBuffer(ATotals.DocSeconds, SizeOf(ATotals.DocSeconds));
  FStream.WriteBuffer(ATotals.CpuSeconds, SizeOf(ATotals.CpuSeconds));
  FStream.PutBool(ATotals.AnyRule);
  FStream.PutInt(Length(ATotals.Slots));
  for var Slot: TShardSlot in ATotals.Slots do
  begin
    FStream.PutInt64(Slot.Ticks);
    FStream.PutInt64(Slot.Files);
    FStream.PutBool(Slot.Ran);
  end;
  FStream.PutInt64(ATotals.AppendTicks);
  FStream.PutInt(ATotals.Typed.Used);
  FStream.PutInt(ATotals.Typed.Stale);
  FStream.PutInt(ATotals.Typed.Missing);
  FStream.PutBool(ATotals.TypedRan);
  FStream.PutBool(ATotals.SchemaSaid);
  FStream.PutInt(ATotals.Budget.Files);
  PutTexts(FStream, ATotals.Budget.RuleIds);
  for var Count: Integer in ATotals.Budget.Counts do FStream.PutInt(Count);
  FStream.PutInt(END_MARK);
  FreeAndNil(FStream);
end;

{ ---- readers --------------------------------------------------------------------------------- }

function GetFile(AStream: TStream): TShardFile;
begin
  Result:= Default(TShardFile);
  Result.Index:= AStream.GetInt;
  SetLength(Result.Findings, AStream.GetCount);
  for var I: Integer:= 0 to High(Result.Findings) do Result.Findings[I]:= GetFinding(AStream);
  SetLength(Result.RuleSkips, AStream.GetCount);
  for var I: Integer:= 0 to High(Result.RuleSkips) do
  begin
    Result.RuleSkips[I].RuleIds := GetTexts(AStream);
    Result.RuleSkips[I].FilePath:= AStream.GetText;
    Result.RuleSkips[I].Reason  := AStream.GetText;
    Result.RuleSkips[I].OverBudget:= AStream.GetBool;
    Result.RuleSkips[I].Notice  := AStream.GetText;
    Result.RuleSkips[I].Sentence:= AStream.GetText;
    Result.RuleSkips[I].Harmless:= AStream.GetBool;
  end;
  Result.Unread:= GetUnread(AStream);
  SetLength(Result.ExcCandidates, AStream.GetCount);
  for var I: Integer:= 0 to High(Result.ExcCandidates) do
  begin
    Result.ExcCandidates[I].ClsName:= AStream.GetText;
    Result.ExcCandidates[I].Msg    := AStream.GetText;
  end;
  SetLength(Result.ExcSites, AStream.GetCount);
  for var I: Integer:= 0 to High(Result.ExcSites) do
  begin
    Result.ExcSites[I].FilePath:= AStream.GetText;
    Result.ExcSites[I].Line    := AStream.GetInt;
    Result.ExcSites[I].Col     := AStream.GetInt;
    Result.ExcSites[I].Msg     := AStream.GetText;
    Result.ExcSites[I].Raw     := AStream.GetText;
  end;
  Result.StaleFiles:= GetTexts(AStream);
  Result.StaleDecls:= AStream.GetInt;
  SetLength(Result.Withheld, AStream.GetCount);
  for var I: Integer:= 0 to High(Result.Withheld) do
  begin
    Result.Withheld[I].FilePath:= AStream.GetText;
    Result.Withheld[I].Line    := AStream.GetInt;
    Result.Withheld[I].Rule    := AStream.GetText;
    Result.Withheld[I].Project := AStream.GetText;
  end;
  SetLength(Result.OtherIndexes, AStream.GetCount);
  for var I: Integer:= 0 to High(Result.OtherIndexes) do
  begin
    Result.OtherIndexes[I].Name     := AStream.GetText;
    Result.OtherIndexes[I].Db       := AStream.GetText;
    Result.OtherIndexes[I].Opened   := AStream.GetBool;
    Result.OtherIndexes[I].Asked    := AStream.GetBool;
    Result.OtherIndexes[I].UsedThere:= AStream.GetInt;
  end;
  Result.Undone    := AStream.GetBool;
  Result.SaidFrom  := AStream.GetInt64;
  Result.SaidUpTo  := AStream.GetInt64;
end;

function GetTotals(AStream: TStream): TShardTotals;
begin
  Result:= Default(TShardTotals);
  Result.Files   := AStream.GetInt;
  Result.Docs    := AStream.GetInt;
  Result.Phases  := AStream.GetInt;
  AStream.ReadBuffer(Result.PhaseSeconds, SizeOf(Result.PhaseSeconds));
  Result.DocDecls:= AStream.GetInt;
  AStream.ReadBuffer(Result.DocSeconds, SizeOf(Result.DocSeconds));
  AStream.ReadBuffer(Result.CpuSeconds, SizeOf(Result.CpuSeconds));
  Result.AnyRule:= AStream.GetBool;
  SetLength(Result.Slots, AStream.GetCount);
  for var I: Integer:= 0 to High(Result.Slots) do
  begin
    Result.Slots[I].Ticks:= AStream.GetInt64;
    Result.Slots[I].Files:= AStream.GetInt64;
    Result.Slots[I].Ran  := AStream.GetBool;
  end;
  Result.AppendTicks  := AStream.GetInt64;
  Result.Typed.Used   := AStream.GetInt;
  Result.Typed.Stale  := AStream.GetInt;
  Result.Typed.Missing:= AStream.GetInt;
  Result.TypedRan     := AStream.GetBool;
  Result.SchemaSaid   := AStream.GetBool;
  Result.Budget.Files  := AStream.GetInt;
  Result.Budget.RuleIds:= GetTexts(AStream);
  SetLength(Result.Budget.Counts, Length(Result.Budget.RuleIds));
  for var I: Integer:= 0 to High(Result.Budget.Counts) do Result.Budget.Counts[I]:= AStream.GetInt;
end;

{ Runs ARead on the file; a stream that ends early is an EScanShard. }
procedure ReadWhole(const APath: string; AMark: Integer; const ARead: TProc<TStream>);
begin
  var Stream: TBufferedFileStream:= TBufferedFileStream.Create(APath, fmOpenRead or fmShareDenyWrite, BUFFER_SIZE);
  try
    try
      if Stream.GetInt <> AMark then raise EScanShard.CreateFmt('%s: not what this program writes', [APath]);
      ARead(Stream);
    except
      on E: EReadError do raise EScanShard.CreateFmt('%s: cut short', [APath]);
    end;
  finally
    Stream.Free;
  end;
end;

function ReadShardResult(const APath: string): TShardResult;
begin
  var Got: TShardResult:= Default(TShardResult);
  ReadWhole(APath, SHARD_MARK, procedure(AStream: TStream)
    begin
      var Rows: TList<TShardFile>:= TList<TShardFile>.Create;
      try
        var Kind: Integer:= AStream.GetInt;
        while Kind = ROW_PHASE do
        begin
          Rows.Add(GetFile(AStream));
          Kind:= AStream.GetInt;
        end;
        Got.Phases:= Rows.ToArray;
        Rows.Clear;
        while Kind = ROW_FILE do
        begin
          Rows.Add(GetFile(AStream));
          Kind:= AStream.GetInt;
        end;
        Got.Files:= Rows.ToArray;
        Rows.Clear;
        while Kind = ROW_DOC do
        begin
          Rows.Add(GetFile(AStream));
          Kind:= AStream.GetInt;
        end;
        Got.Docs:= Rows.ToArray;
        if Kind <> ROW_TOTALS then raise EScanShard.CreateFmt('%s: damaged', [APath]);
        Got.Totals:= GetTotals(AStream);
      finally
        Rows.Free;
      end;
      if (AStream.GetInt <> END_MARK) or (Got.Totals.Files <> Length(Got.Files)) or (Got.Totals.Docs <> Length(Got.Docs))
        or (Got.Totals.Phases <> Length(Got.Phases)) then raise EScanShard.CreateFmt('%s: no end mark', [APath]);
    end);
  Result:= Got;
end;

procedure WriteScanPlan(const APath: string; const APlan: TScanPlan);
begin
  var Stream: TBufferedFileStream:= TBufferedFileStream.Create(APath, fmCreate, BUFFER_SIZE);
  try
    Stream.PutInt(PLAN_MARK);
    PutTexts(Stream, APlan.FilePaths);
    Stream.PutInt(Length(APlan.Order));
    for var Index: Integer in APlan.Order do Stream.PutInt(Index);
    PutTexts(Stream, APlan.Phases);
    PutTexts(Stream, APlan.MarkedRules);
    Stream.PutText(APlan.BoardName);
    PutUnread(Stream, APlan.Fatal);
    Stream.PutInt(PLAN_MARK);
  finally
    Stream.Free;
  end;
end;

function ReadScanPlan(const APath: string): TScanPlan;
begin
  var Got: TScanPlan:= Default(TScanPlan);
  ReadWhole(APath, PLAN_MARK, procedure(AStream: TStream)
    begin
      Got.FilePaths:= GetTexts(AStream);
      SetLength(Got.Order, AStream.GetCount);
      for var I: Integer:= 0 to High(Got.Order) do Got.Order[I]:= AStream.GetInt;
      Got.Phases     := GetTexts(AStream);
      Got.MarkedRules:= GetTexts(AStream);
      Got.BoardName  := AStream.GetText;
      Got.Fatal      := GetUnread(AStream);
      if AStream.GetInt <> PLAN_MARK then raise EScanShard.CreateFmt('%s: no end mark', [APath]);
    end);
  Result:= Got;
end;

function LongestFirst(const APaths: TArray<string>): TArray<Integer>;
var
  Sizes: TArray<Int64>;
begin
  SetLength(Sizes, Length(APaths));
  SetLength(Result, Length(APaths));
  for var I: Integer:= 0 to High(APaths) do
  begin
    Result[I]:= I;
    try
      Sizes[I]:= TFile.GetSize(APaths[I]);
    except
      on EInOutError do Sizes[I]:= 0; { the scan itself names a file that cannot be read }
    end;
  end;
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(function(const ALeft, ARight: Integer): Integer
    begin
      Result:= CompareValue(Sizes[ARight], Sizes[ALeft]);
      if Result = 0 then Result:= ALeft - ARight;
    end));
end;

end.
