unit DRagLint.Analysis.V163Facts;

/// <summary>1.63 EXT163-FACTS (CONTRACTS-163 C1, rule R1 b / c): the READERS of the 1.63 extraction
/// facts -- refs.access_mode (X6-1), string_exprs (X6-2), member_string_writes (X6-3) and
/// call_arg_counts (X6-5). Each answers PROVED only from a fact the index holds, and DOUBT for
/// everything else, including every index that predates the facts.</summary>
/// <remarks>Read-only; one query per call over the connection the caller owns. Not thread-safe (one
/// TFDQuery per call on the caller's connection). Pinned by tests\autotest\run_v163_X6_readers.ps1
/// through tests\V163FactReadersTests.dpr. All .pas source: strict 7-bit ASCII, CRLF.</remarks>

interface

uses
  FireDAC.Comp.Client;

const
  /// <summary>The first extractor version whose index carries the 1.63 facts (HasV163Facts).</summary>
  V163_FACTS_MIN_EXTRACTOR = '1.63.0-alpha';

type
  /// <summary>A reader's answer: proved from a stored fact, or a doubt (the caller keeps ranking).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.V163Facts.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV163Verdict = (v163Proved, v163Doubt);

  /// <summary>One reader answer: the verdict, the value it proves, and why when it is a doubt.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.Analysis.V163Facts.pas) ?, DRagLint.Analysis.V163Facts.TV163FactReader.Doubt (DRagLint.Analysis.V163Facts.pas) ?, DRagLint.Analysis.V163Facts.TV163FactReader.MemberOnlyRead (DRagLint.Analysis.V163Facts.pas) ?, DRagLint.Analysis.V163Facts.TV163FactReader.Proved (DRagLint.Analysis.V163Facts.pas) ?, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.LoaderSettings (DRagLint.FieldRepo.LookupFacts.pas) (+3 more)</para>
  /// <para>Used in units: DRagLint.Analysis.V163Facts, DRagLint.FieldRepo.LookupFacts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV163Answer = record
    /// <summary>v163Proved or v163Doubt.</summary>
    Verdict: TV163Verdict;
    /// <summary>The proved value ('' for a doubt): a parameter index, a count, or the folded texts
    /// joined by a line feed.</summary>
    Value: string;
    /// <summary>Why the answer is a doubt, or what proved it; never empty.</summary>
    Reason: string;
  end;

  /// <summary>Reads the 1.63 facts of one drag-lint index.</summary>
  /// <remarks>
  /// The caller owns AConn (open, any mode). A pre-1.63 index -- no fact tables, no
  /// refs.access_mode column, or an indexer_fingerprint whose extractor limb (v=) is older than the
  /// minimum -- answers DOUBT to every question (R1 c), never "proved" from an empty table.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.LookupFacts.pas) ?, DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasFacts (DRagLint.FieldRepo.LookupFacts.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.LookupFacts</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV163FactReader = class
  private
    FConn  : TFDConnection;
    FMinExt: string;
    FProbed: Integer;
    /// <param name="ASql"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed:
    /// VarToStrDef(FConn.ExecSQLScalar(ASql), ''); ''.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts (DRagLint.Analysis.V163Facts.pas)</para>
    /// <para>Calls: System.Variants.VarToStrDef</para>
    /// <para>Reads: FConn</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <seealso cref="System.Variants.VarToStrDef"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.ArgCountAt"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Create"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Doubt"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Scalar(const ASql: string): string;
    /// <param name="AReason"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TV163Answer</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.V163Facts.TV163FactReader.ArgCountAt (DRagLint.Analysis.V163Facts.pas), DRagLint.Analysis.V163Facts.TV163FactReader.MemberOnlyRead (DRagLint.Analysis.V163Facts.pas), DRagLint.Analysis.V163Facts.TV163FactReader.MemberStringValues (DRagLint.Analysis.V163Facts.pas), DRagLint.Analysis.V163Facts.TV163FactReader.ParamAfterMarker (DRagLint.Analysis.V163Facts.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.ArgCountAt"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Create"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.MemberOnlyRead"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.MemberStringValues"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Doubt(const AReason: string): TV163Answer; static;
    /// <param name="AValue"><!-- drag-lint:auto type -->const string</param>
    /// <param name="AReason"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto type -->TV163Answer</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.V163Facts.TV163FactReader.ArgCountAt (DRagLint.Analysis.V163Facts.pas), DRagLint.Analysis.V163Facts.TV163FactReader.MemberOnlyRead (DRagLint.Analysis.V163Facts.pas), DRagLint.Analysis.V163Facts.TV163FactReader.MemberStringValues (DRagLint.Analysis.V163Facts.pas), DRagLint.Analysis.V163Facts.TV163FactReader.ParamAfterMarker (DRagLint.Analysis.V163Facts.pas)</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.ArgCountAt"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Create"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Doubt"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.MemberOnlyRead"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Proved(const AValue, AReason: string): TV163Answer; static;
  public
    /// <summary>Binds the reader to an open connection.</summary>
    /// <param name="AConn">An open connection to the index; must not be nil. The caller owns it.</param>
    /// <param name="AMinExtractor">The oldest extractor version accepted as carrying the facts;
    /// V163_FACTS_MIN_EXTRACTOR by default. A lane build before the 1.63 version bump passes its
    /// own extractor version (tests only).</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasFacts (DRagLint.FieldRepo.LookupFacts.pas)</para>
    /// <para>constructor</para>
    /// <para>Writes: FConn, FMinExt, FProbed</para>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.ArgCountAt"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Doubt"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.MemberOnlyRead"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.MemberStringValues"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(AConn: TFDConnection; const AMinExtractor: string = V163_FACTS_MIN_EXTRACTOR);
    /// <summary>True when the index holds the 1.63 facts (contract R2): the three tables and
    /// refs.access_mode exist AND the stored extractor version is at least the minimum.</summary>
    /// <returns>False on a pre-1.63 index, also when a 1.63 engine created the empty tables on
    /// open. Probed once per reader.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.Analysis.V163Facts.TV163FactReader.ArgCountAt (DRagLint.Analysis.V163Facts.pas), DRagLint.Analysis.V163Facts.TV163FactReader.MemberOnlyRead (DRagLint.Analysis.V163Facts.pas), DRagLint.Analysis.V163Facts.TV163FactReader.MemberStringValues (DRagLint.Analysis.V163Facts.pas), DRagLint.Analysis.V163Facts.TV163FactReader.ParamAfterMarker (DRagLint.Analysis.V163Facts.pas), DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.HasFacts (DRagLint.FieldRepo.LookupFacts.pas)</para>
    /// <para>Calls: Copy, DRagLint.Analysis.V163Facts.TV163FactReader.Scalar, DRagLint.Core.Versions.CompareDottedVersions, System.StrUtils.StartsText, System.SysUtils.TStringHelper.Split/1</para>
    /// <para>Returns: FProbed = 1</para>
    /// <para>Reads: FProbed, FMinExt   Writes: FProbed</para>
    /// <para>SQL: reads SCHEMA_META, SQLITE_MASTER</para>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Scalar"/>
    /// <seealso cref="DRagLint.Core.Versions.CompareDottedVersions"/>
    /// <seealso cref="System.StrUtils.StartsText"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Split"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.ArgCountAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function HasV163Facts: Boolean;
    /// <summary>X6-1: is the member named AName only ever READ (LOOKUP: `if Q.Filtered` reads it,
    /// nothing sets it)?</summary>
    /// <param name="AName">The member name ('Filtered'); compared without case.</param>
    /// <returns>Proved (Value '0') when every member-access ref of that name is a read and no
    /// with-target 'write' ref names it; Doubt naming the first write / readwrite / var / addr / '?'
    /// site otherwise, and on a pre-1.63 index.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.V163Facts.TV163FactReader.Doubt, DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts, DRagLint.Analysis.V163Facts.TV163FactReader.Proved, DRagLint.Sql.WideBind.BindText, System.Classes.TStrings.SetTextStr, System.SysUtils.Format/2</para>
    /// <para>Returns: Doubt(Format('%s %s at %s:%d', [Q.Fields[0].AsString, Q.Fields[1].AsString, Q.Fields[2].AsString, Q.Fields[3].AsInteger]))</para>
    /// <para>Reads: FConn</para>
    /// <para>SQL: reads FILES, REFS</para>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Doubt"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Proved"/>
    /// <seealso cref="DRagLint.Sql.WideBind.BindText"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MemberOnlyRead(const AName: string): TV163Answer;
    /// <summary>X6-2: which parameter of routine ARoutine follows the marker AMarker ('TABLE=',
    /// ' WHERE ') in a string concatenation or a Format string it builds.</summary>
    /// <param name="ARoutine">The routine's name (symbols.name of the enclosing routine).</param>
    /// <param name="AMarker">The text the parameter follows; compared without case. In a Format
    /// string the marker must be followed directly by a % directive.</param>
    /// <returns>Proved with Value = the 0-based parameter index; Doubt when no expression places a
    /// parameter right after the marker, and on a pre-1.63 index.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.LookupFacts.TIndexLookupFacts.LoaderSettings (DRagLint.FieldRepo.LookupFacts.pas)</para>
    /// <para>Calls: DRagLint.Analysis.V163Facts.TV163FactReader.Doubt, DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts, DRagLint.Analysis.V163Facts.TV163FactReader.ParamAfterMarker.FmtArgAt, DRagLint.Analysis.V163Facts.TV163FactReader.Proved, DRagLint.Sql.WideBind.BindText, Pos, System.Classes.TStrings.SetTextStr, System.StrUtils.EndsText, System.SysUtils.IntToStr/1, System.SysUtils.UpperCase/1</para>
    /// <para>Returns: Proved(IntToStr(Parts[I + 1].ParamIdx), 'concatenation: the literal ends in the marker'); Proved(IntToStr(Parts[J].ParamIdx), 'Format: the directive after the marker takes a parameter'); Doubt('no expression of ' + ARoutine + ' puts a parameter right after ' + AMarker)</para>
    /// <para>Complexity: 19 (cyclomatic, outer body), 79 lines (full implementation)</para>
    /// <para>Reads: FConn</para>
    /// <para>SQL: reads STRING_EXPRS, SYMBOLS</para>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Doubt"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.ParamAfterMarker.FmtArgAt"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Proved"/>
    /// <seealso cref="DRagLint.Sql.WideBind.BindText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ParamAfterMarker(const ARoutine, AMarker: string): TV163Answer;
    /// <summary>X6-3: the string values assigned to the member path ATarget ('Q.SQL.Text') in code.</summary>
    /// <param name="ATarget">The normalised target text; compared without case.</param>
    /// <returns>Proved with Value = every folded value, in file / ordinal order, joined by a line feed
    /// ('' when the code assigns none); Doubt when any assignment is not foldable at parse time
    /// (complete = 0), and on a pre-1.63 index.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.V163Facts.TV163FactReader.Doubt, DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts, DRagLint.Analysis.V163Facts.TV163FactReader.Proved, DRagLint.Sql.WideBind.BindText, System.Classes.TStrings.SetTextStr, System.SysUtils.Format/2, System.SysUtils.TStringHelper.Join/2</para>
    /// <para>Returns: Doubt(Format('not foldable at parse time: %s:%d', [Q.Fields[2].AsString, Q.Fields[3].AsInteger])); Proved(string.Join(LINE_FEED, Vals), 'every assignment of ' + ATarget + ' folds')</para>
    /// <para>Reads: FConn</para>
    /// <para>SQL: reads FILES, MEMBER_STRING_WRITES</para>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Doubt"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Proved"/>
    /// <seealso cref="DRagLint.Sql.WideBind.BindText"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MemberStringValues(const ATarget: string): TV163Answer;
    /// <summary>X6-5: the argument count of the call ref at (ALine, ACol) of the file whose path ends
    /// in APathSuffix.</summary>
    /// <param name="APathSuffix">The end of files.path ('uArgCount.pas').</param>
    /// <param name="ALine">refs.start_line of the call.</param>
    /// <param name="ACol">refs.start_col of the call.</param>
    /// <returns>Proved with Value = the count; Doubt when no call_arg_counts row exists there
    /// ("count unknown", never 0), and on a pre-1.63 index.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Calls: DRagLint.Analysis.V163Facts.TV163FactReader.Doubt, DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts, DRagLint.Analysis.V163Facts.TV163FactReader.Proved, DRagLint.Sql.WideBind.BindText, System.Classes.TStrings.SetTextStr</para>
    /// <para>Returns: Proved(Q.Fields[0].AsString, 'call_arg_counts')</para>
    /// <para>Reads: FConn</para>
    /// <para>SQL: reads CALL_ARG_COUNTS, FILES</para>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Doubt"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.HasV163Facts"/>
    /// <seealso cref="DRagLint.Analysis.V163Facts.TV163FactReader.Proved"/>
    /// <seealso cref="DRagLint.Sql.WideBind.BindText"/>
    /// <seealso cref="System.Classes.TStrings.SetTextStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ArgCountAt(const APathSuffix: string; ALine, ACol: Integer): TV163Answer;
  end;

implementation

uses
  DRagLint.Sql.WideBind,
  System.SysUtils,
  System.StrUtils,
  System.Variants,
  FireDAC.Stan.Param,
  DRagLint.Core.Versions;

const
  { the extractor limb of schema_meta.indexer_fingerprint: 'v=1.61.0-alpha;schema=28;...' }
  FP_VERSION_LIMB = 'v=';
  FP_SEPARATOR    = ';';
  LINE_FEED       = #10;

constructor TV163FactReader.Create(AConn: TFDConnection; const AMinExtractor: string);
begin
  inherited Create;
  FConn  := AConn;
  FMinExt:= AMinExtractor;
  FProbed:= -1;
end;

function TV163FactReader.Scalar(const ASql: string): string;
begin
  try
    Result:= VarToStrDef(FConn.ExecSQLScalar(ASql), '');
  except
    on E: Exception do Result:= '';
  end;
end;

class function TV163FactReader.Doubt(const AReason: string): TV163Answer;
begin
  Result.Verdict:= v163Doubt;
  Result.Value  := '';
  Result.Reason := AReason;
end;

class function TV163FactReader.Proved(const AValue, AReason: string): TV163Answer;
begin
  Result.Verdict:= v163Proved;
  Result.Value  := AValue;
  Result.Reason := AReason;
end;

function TV163FactReader.HasV163Facts: Boolean;
var
  Fp, Ver: string;
begin
  if FProbed < 0 then
  begin
    FProbed:= 0;
    if (Scalar('SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name IN ' +
               '(''string_exprs'', ''member_string_writes'', ''call_arg_counts'')') = '3')
       and (Scalar('SELECT COUNT(*) FROM pragma_table_info(''refs'') WHERE name = ''access_mode''') = '1') then
    begin
      Fp := Scalar('SELECT value FROM schema_meta WHERE key = ''indexer_fingerprint''');
      Ver:= '';
      for var Limb in Fp.Split([FP_SEPARATOR]) do
        if StartsText(FP_VERSION_LIMB, Limb) then Ver:= Copy(Limb, Length(FP_VERSION_LIMB) + 1, MaxInt);
      if (Ver <> '') and (CompareDottedVersions(Ver, FMinExt) >= 0) then FProbed:= 1;
    end;
  end;
  Result:= FProbed = 1;
end;

function TV163FactReader.MemberOnlyRead(const AName: string): TV163Answer;
var
  Q: TFDQuery;
begin
  if not HasV163Facts then Exit(Doubt('pre-1.63 index: no refs.access_mode facts'));
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT r.kind, COALESCE(r.access_mode, ''<null>''), f.path, r.start_line FROM refs r ' +
      'JOIN files f ON f.id = r.file_id WHERE r.name_text = :n COLLATE NOCASE ' +
      'AND (r.kind = ''write'' OR (r.kind = ''member-access'' AND COALESCE(r.access_mode, '''') <> ''read'')) ' +
      'ORDER BY f.path, r.start_line LIMIT 1';
    BindText(Q.ParamByName('n'), AName);
    Q.Open;
    if Q.Eof then Exit(Proved('0', 'every access of ' + AName + ' is a read'));
    Result:= Doubt(Format('%s %s at %s:%d', [Q.Fields[0].AsString, Q.Fields[1].AsString, Q.Fields[2].AsString, Q.Fields[3].AsInteger]));
  finally
    Q.Free;
  end;
end;

function TV163FactReader.ParamAfterMarker(const ARoutine, AMarker: string): TV163Answer;
type
  TPart = record
    Ordinal, ParamIdx, FmtArg: Integer;
    Shape, Kind, Text: string;
    FileId: Int64;
  end;
var
  Q    : TFDQuery;
  Parts: TArray<TPart>;
  P    : TPart;

  { the 0-based Format argument the directive at text position APos consumes; -1 = no directive there }
  function FmtArgAt(const AText: string; APos: Integer): Integer;
  var
    I, N: Integer;
  begin
    Result:= -1;
    if (APos > Length(AText)) or (AText[APos] <> '%') then Exit;
    N:= 0;
    I:= 1;
    while I < APos do
    begin
      if AText[I] = '%' then
        if (I + 1 <= Length(AText)) and (AText[I + 1] = '%') then Inc(I) else Inc(N);
      Inc(I);
    end;
    Result:= N;
  end;

begin
  if not HasV163Facts then Exit(Doubt('pre-1.63 index: no string_exprs facts'));
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT se.file_id, se.ordinal, se.shape, se.part_kind, se.part_text, se.param_index, se.fmt_arg_index ' +
      'FROM string_exprs se JOIN symbols s ON s.id = se.symbol_id WHERE s.name = :r COLLATE NOCASE ' +
      'ORDER BY se.file_id, se.ordinal, se.part_index';
    BindText(Q.ParamByName('r'), ARoutine);
    Q.Open;
    Parts:= nil;
    while not Q.Eof do
    begin
      P.FileId  := Q.Fields[0].AsLargeInt;
      P.Ordinal := Q.Fields[1].AsInteger;
      P.Shape   := Q.Fields[2].AsString;
      P.Kind    := Q.Fields[3].AsString;
      P.Text    := Q.Fields[4].AsString;
      P.ParamIdx:= Q.Fields[5].AsInteger;
      P.FmtArg  := Q.Fields[6].AsInteger;
      Parts:= Parts + [P];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  for var I:= 0 to High(Parts) do
  begin
    if Parts[I].Kind <> 'lit' then Continue;
    if Parts[I].Shape = 'concat' then
    begin
      if not EndsText(AMarker, Parts[I].Text) then Continue;
      if (I < High(Parts)) and (Parts[I + 1].FileId = Parts[I].FileId) and (Parts[I + 1].Ordinal = Parts[I].Ordinal)
         and (Parts[I + 1].Kind = 'param') then
        Exit(Proved(IntToStr(Parts[I + 1].ParamIdx), 'concatenation: the literal ends in the marker'));
    end
    else if Parts[I].FmtArg = -1 then
    begin
      var At:= Pos(UpperCase(AMarker), UpperCase(Parts[I].Text));
      if At = 0 then Continue;
      var Arg:= FmtArgAt(Parts[I].Text, At + Length(AMarker));
      if Arg < 0 then Continue;
      for var J:= 0 to High(Parts) do
        if (Parts[J].FileId = Parts[I].FileId) and (Parts[J].Ordinal = Parts[I].Ordinal) and (Parts[J].FmtArg = Arg)
           and (Parts[J].Kind = 'param') then
          Exit(Proved(IntToStr(Parts[J].ParamIdx), 'Format: the directive after the marker takes a parameter'));
    end;
  end;
  Result:= Doubt('no expression of ' + ARoutine + ' puts a parameter right after ' + AMarker);
end;

function TV163FactReader.MemberStringValues(const ATarget: string): TV163Answer;
var
  Q   : TFDQuery;
  Vals: TArray<string>;
begin
  if not HasV163Facts then Exit(Doubt('pre-1.63 index: no member_string_writes facts'));
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT w.complete, w.value, f.path, w.line FROM member_string_writes w JOIN files f ON f.id = w.file_id ' +
      'WHERE w.target_text = :t COLLATE NOCASE ORDER BY f.path, w.ordinal';
    BindText(Q.ParamByName('t'), ATarget);
    Q.Open;
    Vals:= nil;
    while not Q.Eof do
    begin
      if Q.Fields[0].AsInteger <> 1 then
        Exit(Doubt(Format('not foldable at parse time: %s:%d', [Q.Fields[2].AsString, Q.Fields[3].AsInteger])));
      Vals:= Vals + [Q.Fields[1].AsString];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  Result:= Proved(string.Join(LINE_FEED, Vals), 'every assignment of ' + ATarget + ' folds');
end;

function TV163FactReader.ArgCountAt(const APathSuffix: string; ALine, ACol: Integer): TV163Answer;
var
  Q: TFDQuery;
begin
  if not HasV163Facts then Exit(Doubt('pre-1.63 index: no call_arg_counts facts'));
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= FConn;
    Q.SQL.Text:= 'SELECT a.arg_count FROM call_arg_counts a JOIN files f ON f.id = a.file_id ' +
      'WHERE f.path LIKE :p AND a.call_line = :l AND a.call_col = :c';
    BindText(Q.ParamByName('p'), '%' + APathSuffix);
    Q.ParamByName('l').AsInteger:= ALine;
    Q.ParamByName('c').AsInteger:= ACol;
    Q.Open;
    if Q.Eof then Exit(Doubt('count unknown: no call_arg_counts row at that call'));
    Result:= Proved(Q.Fields[0].AsString, 'call_arg_counts');
  finally
    Q.Free;
  end;
end;

end.
