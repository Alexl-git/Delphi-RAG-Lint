unit DRagLint.FieldRepo.FibReaders;

{ drag-lint 1.61 -- lane FIBINV: the FIB$ reader inventory. A pure classifier over the
  `query --text 'FIB$' --substring` hits of a project index: each hit gets one reference class,
  hits are grouped per routine, and the groups print as text or JSON. No database access here;
  DRagLint.CLI.RepoFib asks the store and feeds the hits in. Origin: plan 2026-11-20 tt-fib-removal
  section "Classifier" (superseded as a plan, kept as the design of this unit). }

interface

uses
  DRagLint.Core.Model;

type
  /// <summary>How one text hit refers to a FIB$ object.</summary>
  /// <remarks>
  /// Order of the test in ClassifyFibHit: frcMention (comment / doc kind), frcPipeTable,
  /// frcSqlWrite, frcSqlRead by SELECT, frcMessage, frcSqlRead by FROM / JOIN FIB$, frcNameLiteral.
  /// Prose wins over FROM so `Cannot Load from FIB$X` is a message.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FibReaders.pas) ?, DRagLint.FieldRepo.FibReaders.ClassifyFibHit (DRagLint.FieldRepo.FibReaders.pas) ?, DRagLint.FieldRepo.FibReaders.ClassWords (DRagLint.FieldRepo.FibReaders.pas), DRagLint.FieldRepo.FibReaders.FibReadersJson (DRagLint.FieldRepo.FibReaders.pas), DRagLint.FieldRepo.FibReaders.FibReadersLines (DRagLint.FieldRepo.FibReaders.pas) (+3 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFibRefClass = (
    /// <summary>INSERT / UPDATE / DELETE / MERGE text naming a FIB$ object.</summary>
    frcSqlWrite,
    /// <summary>SELECT text, or FROM / JOIN followed by a FIB$ object.</summary>
    frcSqlRead,
    /// <summary>A pipe table-load spec, `TABLE=FIB$...`.</summary>
    frcPipeTable,
    /// <summary>Any other literal naming a FIB$ object: a table or generator name, a DFM TableName.</summary>
    frcNameLiteral,
    /// <summary>Prose in a literal (three or more words with a lower-case letter, no SQL verb, no
    /// SELECT): an error or log message.</summary>
    frcMessage,
    /// <summary>A comment or doc comment; not a reader, listed only on request.</summary>
    frcMention);

  /// <summary>A set of reference classes.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FibReaders.pas), DRagLint.FieldRepo.FibReaders.ClassWords (DRagLint.FieldRepo.FibReaders.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFibRefClasses = set of TFibRefClass;

  /// <summary>One reader: every FIB$ hit of one routine (or one unit / DFM owner) of one file.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.FibReaders.pas) ?, DRagLint.CLI.RepoFib.RunRepoFibVerb (DRagLint.CLI.RepoFib.pas) ?, DRagLint.FieldRepo.FibReaders.AddHit (DRagLint.FieldRepo.FibReaders.pas) ?, DRagLint.FieldRepo.FibReaders.CompareReaders (DRagLint.FieldRepo.FibReaders.pas) ?, DRagLint.FieldRepo.FibReaders.GroupFibReaders (DRagLint.FieldRepo.FibReaders.pas) (+4 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoFib, DRagLint.FieldRepo.FibReaders</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFibReader = record
    /// <summary>The file path as the index stores it.</summary>
    FilePath: string;
    /// <summary>The enclosing routine; for a DFM hit the component path and property
    /// (`Form.Component.TableName`); else `&lt;unit&gt;`.</summary>
    Routine: string;
    /// <summary>The union of the classes of the hits.</summary>
    Classes: TFibRefClasses;
    /// <summary>FIB$ object names, upper case, sorted, no duplicates; may be empty.</summary>
    Tables: TArray<string>;
    /// <summary>Distinct start lines of the hits, ascending.</summary>
    Lines: TArray<Integer>;
    /// <summary>The first start line (Lines[0]).</summary>
    FirstLine: Integer;
    /// <summary>Number of hits grouped here.</summary>
    Hits: Integer;
  end;

const
  /// <summary>The word for each class in the text and JSON output.</summary>
  FIB_CLASS_WORDS: array[TFibRefClass] of string = ('write', 'read', 'pipe', 'name', 'message', 'mention');

/// <summary>Classifies one text hit.</summary>
/// <param name="pHit">A text-search hit; its Text should contain `FIB$` (any case).</param>
/// <returns>frcMention for Kind comment / doc; otherwise the first rule that fits in the order of
/// TFibRefClass's remarks, case-insensitive, SQL verbs as whole words.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.FibReaders.GroupFibReaders (DRagLint.FieldRepo.FibReaders.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.FibReaders.IsMatch, DRagLint.FieldRepo.FibReaders.IsProse, System.SysUtils.SameText/2</para>
/// <para>Returns: if IsProse(pHit.Text) then frcMessage</para>
/// <seealso cref="DRagLint.FieldRepo.FibReaders.IsMatch"/>
/// <seealso cref="DRagLint.FieldRepo.FibReaders.IsProse"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function ClassifyFibHit(const pHit: TStringLitMatch): TFibRefClass;  // dl:ok unused-public-symbol@b5db -- REVIEWED 2026-11-30 FIBINV: the pure part is the test seam; FibReadersTests.dpr (outside the indexed project) calls it

/// <summary>The FIB$ object names in a text.</summary>
/// <param name="pText">Any text.</param>
/// <returns>Every `FIB$` + [A-Z0-9_$]+ token not glued to a preceding identifier character, upper case,
/// sorted, no duplicates. `PK_FIB$X` and a bare `FIB$` give nothing.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.FibReaders.AddHit (DRagLint.FieldRepo.FibReaders.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.FibReaders.AddSortedUnique, System.SysUtils.UpperCase/1</para>
/// <para>Returns: nil</para>
/// <seealso cref="DRagLint.FieldRepo.FibReaders.AddSortedUnique"/>
/// <seealso cref="System.SysUtils.UpperCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FibTableNames(const pText: string): TArray<string>;  // dl:ok unused-public-symbol@5635 -- REVIEWED 2026-11-30 FIBINV: the pure part is the test seam; FibReadersTests.dpr (outside the indexed project) calls it

/// <summary>Groups text hits into readers.</summary>
/// <param name="pHits">Hits of `FIB$` searches (any sources); hits whose Text has no `FIB$` are ignored.</param>
/// <param name="pIncludeMentions">False drops frcMention hits before grouping.</param>
/// <returns>One reader per file + routine, ordered by file (case-insensitive), then first line.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoFib.RunRepoFibVerb (DRagLint.CLI.RepoFib.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.FibReaders.AddHit, DRagLint.FieldRepo.FibReaders.ClassifyFibHit, DRagLint.FieldRepo.FibReaders.RoutineOf, System.Generics.Collections.TArray.Sort/1, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.TStringHelper.Contains/1, System.SysUtils.UpperCase/1</para>
/// <seealso cref="DRagLint.FieldRepo.FibReaders.AddHit"/>
/// <seealso cref="DRagLint.FieldRepo.FibReaders.ClassifyFibHit"/>
/// <seealso cref="DRagLint.FieldRepo.FibReaders.RoutineOf"/>
/// <seealso cref="System.Generics.Collections.TArray.Sort"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GroupFibReaders(const pHits: TArray<TStringLitMatch>; pIncludeMentions: Boolean): TArray<TFibReader>;

/// <summary>The text report.</summary>
/// <param name="pReaders">GroupFibReaders' result.</param>
/// <param name="pCapped">True when a search returned its full limit (the list may be short).</param>
/// <returns>One line `file:line  routine  classes  tables` per reader, then
/// `readers: N (write w, read r, pipe p, name n, message m, mention c)` (readers having each class),
/// then `capped` when pCapped.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoFib.RunRepoFibVerb (DRagLint.CLI.RepoFib.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.FibReaders.ClassWords, DRagLint.FieldRepo.FibReaders.CountWith, System.SysUtils.Format/2, System.SysUtils.IntToStr/1, System.SysUtils.TStringHelper.TrimRight/0</para>
/// <seealso cref="DRagLint.FieldRepo.FibReaders.ClassWords"/>
/// <seealso cref="DRagLint.FieldRepo.FibReaders.CountWith"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <seealso cref="System.SysUtils.IntToStr"/>
/// <seealso cref="System.SysUtils.TStringHelper.TrimRight"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FibReadersLines(const pReaders: TArray<TFibReader>; pCapped: Boolean): TArray<string>;

/// <summary>The JSON report, one line.</summary>
/// <param name="pReaders">GroupFibReaders' result.</param>
/// <param name="pCapped">As in FibReadersLines.</param>
/// <returns>`{"readers":[{"file","routine","line","lines","hits","classes","tables"}],"counts":{...},"capped":b}`;
/// counts has `readers` and one key per class word.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoFib.RunRepoFibVerb (DRagLint.CLI.RepoFib.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.FibReaders.CountWith, DRagLint.FieldRepo.FibReaders.ReaderJson, System.JSON.TJSONAncestor.ToJSON/0, System.JSON.TJSONArray.AddElement, System.JSON.TJSONArray.Create/0, System.JSON.TJSONBool.Create, System.JSON.TJSONNumber.Create/1, System.JSON.TJSONObject.AddPair/2, System.JSON.TJSONObject.Create/0</para>
/// <para>Returns: VRoot.ToJSON</para>
/// <seealso cref="DRagLint.FieldRepo.FibReaders.CountWith"/>
/// <seealso cref="DRagLint.FieldRepo.FibReaders.ReaderJson"/>
/// <seealso cref="System.JSON.TJSONAncestor.ToJSON"/>
/// <seealso cref="System.JSON.TJSONArray.AddElement"/>
/// <seealso cref="System.JSON.TJSONArray.Create"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FibReadersJson(const pReaders: TArray<TFibReader>; pCapped: Boolean): string;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.JSON;

const
  FIB_MARK        = 'FIB$';
  UNIT_ROUTINE    = '<unit>';
  MESSAGE_WORDS   = 3; // prose = at least this many words besides the FIB$ names
  RX_TABLE_NAME   = '(?<![A-Za-z0-9_$])FIB\$[A-Za-z0-9_$]+';
  RX_PIPE         = '\bTABLE\s*=\s*FIB\$';
  RX_WRITE        = '\b(INSERT|UPDATE|DELETE|MERGE)\b';
  RX_SELECT       = '\bSELECT\b';
  RX_FROM_FIB     = '\b(FROM|JOIN)\s+"?FIB\$';
  RX_PROSE_WORD   = '\b[A-Za-z]*[a-z][A-Za-z]*\b'; // a word with a lower-case letter: SQL here is upper case

function IsMatch(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

{ Prose: three or more words with a lower-case letter once the FIB$ names are taken out. }
function IsProse(const pText: string): Boolean;
begin
  Result:= TRegEx.Matches(TRegEx.Replace(pText, RX_TABLE_NAME, ' ', [roIgnoreCase]), RX_PROSE_WORD).Count >= MESSAGE_WORDS;
end;

function ClassifyFibHit(const pHit: TStringLitMatch): TFibRefClass;
begin
  if SameText(pHit.Kind, 'comment') or SameText(pHit.Kind, 'doc') then Exit(frcMention);
  if IsMatch(pHit.Text, RX_PIPE) then Exit(frcPipeTable);
  if IsMatch(pHit.Text, RX_WRITE) then Exit(frcSqlWrite);
  if IsMatch(pHit.Text, RX_SELECT) then Exit(frcSqlRead);
  Result:= if IsProse(pHit.Text) then frcMessage
    else if IsMatch(pHit.Text, RX_FROM_FIB) then frcSqlRead
    else frcNameLiteral;
end;

procedure AddSortedUnique(var pList: TArray<string>; const pName: string);
var
  VAt: Integer;
begin
  if TArray.BinarySearch<string>(pList, pName, VAt) then Exit;
  Insert(pName, pList, VAt);
end;

function FibTableNames(const pText: string): TArray<string>;
var
  VMatch: TMatch;
begin
  Result:= nil;
  for VMatch in TRegEx.Matches(pText, RX_TABLE_NAME, [roIgnoreCase]) do
    AddSortedUnique(Result, UpperCase(VMatch.Value));
end;

procedure AddLine(var pLines: TArray<Integer>; pLine: Integer);
var
  VAt: Integer;
begin
  if TArray.BinarySearch<Integer>(pLines, pLine, VAt) then Exit;
  Insert(pLine, pLines, VAt);
end;

{ .pas: the enclosing routine (OwnerName); .dfm: the component path + the property; else the unit. }
function RoutineOf(const pHit: TStringLitMatch): string;
begin
  Result:= if SameText(pHit.Source, 'dfm') and (pHit.EnclosingQName <> '') and (pHit.OwnerName <> '')
      then pHit.EnclosingQName + '.' + pHit.OwnerName
    else if pHit.OwnerName <> '' then pHit.OwnerName
    else if pHit.EnclosingQName <> '' then pHit.EnclosingQName
    else UNIT_ROUTINE;
end;

procedure AddHit(var pReader: TFibReader; const pHit: TStringLitMatch; pClass: TFibRefClass);
var
  VName: string;
begin
  Include(pReader.Classes, pClass);
  for VName in FibTableNames(pHit.Text) do AddSortedUnique(pReader.Tables, VName);
  AddLine(pReader.Lines, pHit.StartLine);
  pReader.FirstLine:= pReader.Lines[0];
  Inc(pReader.Hits);
end;

function CompareReaders(const pLeft, pRight: TFibReader): Integer;
begin
  Result:= CompareText(pLeft.FilePath, pRight.FilePath);
  if Result = 0 then Result:= pLeft.FirstLine - pRight.FirstLine;
  if Result = 0 then Result:= CompareText(pLeft.Routine, pRight.Routine);
end;

function GroupFibReaders(const pHits: TArray<TStringLitMatch>; pIncludeMentions: Boolean): TArray<TFibReader>;
var
  VIndex: TDictionary<string, Integer>;
  VHit: TStringLitMatch;
  VClass: TFibRefClass;
  VKey: string;
  VAt: Integer;
  VNew: TFibReader;
begin
  Result:= nil;
  VIndex:= TDictionary<string, Integer>.Create;
  try
    for VHit in pHits do
    begin
      if not UpperCase(VHit.Text).Contains(FIB_MARK) then Continue;
      VClass:= ClassifyFibHit(VHit);
      if (VClass = frcMention) and not pIncludeMentions then Continue;
      VKey:= UpperCase(VHit.FilePath) + #0 + UpperCase(RoutineOf(VHit));
      if not VIndex.TryGetValue(VKey, VAt) then
      begin
        VNew:= Default(TFibReader);
        VNew.FilePath:= VHit.FilePath;
        VNew.Routine:= RoutineOf(VHit);
        Result:= Result + [VNew];
        VAt:= High(Result);
        VIndex.Add(VKey, VAt);
      end;
      AddHit(Result[VAt], VHit, VClass);
    end;
  finally
    VIndex.Free;
  end;
  TArray.Sort<TFibReader>(Result, TComparer<TFibReader>.Construct(CompareReaders));
end;

function ClassWords(pClasses: TFibRefClasses): TArray<string>;
var
  VClass: TFibRefClass;
begin
  Result:= nil;
  for VClass:= Low(TFibRefClass) to High(TFibRefClass) do
    if VClass in pClasses then Result:= Result + [FIB_CLASS_WORDS[VClass]];
end;

function CountWith(const pReaders: TArray<TFibReader>; pClass: TFibRefClass): Integer;
var
  VReader: TFibReader;
begin
  Result:= 0;
  for VReader in pReaders do
    if pClass in VReader.Classes then Inc(Result);
end;

function FibReadersLines(const pReaders: TArray<TFibReader>; pCapped: Boolean): TArray<string>;
var
  VReader: TFibReader;
  VClass: TFibRefClass;
  VCounts: TArray<string>;
begin
  Result:= nil;
  for VReader in pReaders do
    Result:= Result + [Format('%s:%d  %s  %s  %s', [VReader.FilePath, VReader.FirstLine, VReader.Routine,
      string.Join(',', ClassWords(VReader.Classes)), string.Join(',', VReader.Tables)]).TrimRight];
  VCounts:= nil;
  for VClass:= Low(TFibRefClass) to High(TFibRefClass) do
    VCounts:= VCounts + [FIB_CLASS_WORDS[VClass] + ' ' + IntToStr(CountWith(pReaders, VClass))];
  Result:= Result + [Format('readers: %d (%s)', [Length(pReaders), string.Join(', ', VCounts)])];
  if pCapped then Result:= Result + ['capped'];
end;

function StringArray(const pItems: TArray<string>): TJSONArray;
var
  VItem: string;
begin
  Result:= TJSONArray.Create;
  for VItem in pItems do Result.Add(VItem);
end;

function ReaderJson(const pReader: TFibReader): TJSONObject;
var
  VLines: TJSONArray;
  VLine: Integer;
begin
  Result:= TJSONObject.Create;
  Result.AddPair('file', pReader.FilePath);
  Result.AddPair('routine', pReader.Routine);
  Result.AddPair('line', TJSONNumber.Create(pReader.FirstLine));
  VLines:= TJSONArray.Create;
  for VLine in pReader.Lines do VLines.Add(VLine);
  Result.AddPair('lines', VLines);
  Result.AddPair('hits', TJSONNumber.Create(pReader.Hits));
  Result.AddPair('classes', StringArray(ClassWords(pReader.Classes)));
  Result.AddPair('tables', StringArray(pReader.Tables));
end;

function FibReadersJson(const pReaders: TArray<TFibReader>; pCapped: Boolean): string;
var
  VRoot, VCounts: TJSONObject;
  VList: TJSONArray;
  VReader: TFibReader;
  VClass: TFibRefClass;
begin
  VRoot:= TJSONObject.Create;
  try
    VList:= TJSONArray.Create;
    VRoot.AddPair('readers', VList);
    for VReader in pReaders do VList.AddElement(ReaderJson(VReader));
    VCounts:= TJSONObject.Create;
    VRoot.AddPair('counts', VCounts);
    VCounts.AddPair('readers', TJSONNumber.Create(Length(pReaders)));
    for VClass:= Low(TFibRefClass) to High(TFibRefClass) do
      VCounts.AddPair(FIB_CLASS_WORDS[VClass], TJSONNumber.Create(CountWith(pReaders, VClass)));
    VRoot.AddPair('capped', TJSONBool.Create(pCapped));
    Result:= VRoot.ToJSON;
  finally
    VRoot.Free;
  end;
end;

end.
