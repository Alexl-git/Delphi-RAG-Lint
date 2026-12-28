unit DRagLint.Charts.Q.ThreadMap;

{ drag-lint 1.66 -- lane CH2b: the chart question `thread-map` (`ask thread-map`).
  The code of one index that runs on a thread, and what it touches: on the left one node per thread entry, on the
  right what those entries reach, in three groups -- UI objects, global variables, DI resolves.

  Thread entries (the set ui-access-in-thread-typed calls thread code):
    TThread     Execute of a class that descends from TThread (the project ancestry, by heritage name);
    task start  a lambda passed to TTask.Run / Create / Future, TParallel.For or TThread.CreateAnonymousThread:
                its span is read from the source (the first `procedure` / `function` inside the call's
                parentheses to its matching `end`); a routine passed by name instead (TTask.Run(DoWork)) is
                followed as a call. The entry is the routine that holds the start, captioned with the start.
  Not thread code: the arguments of Synchronize / Queue / ForceQueue (a method named there is a read, not a call,
  so it is never walked), and a called routine that itself names Synchronize, Queue or ForceQueue -- it is taken to
  marshal itself (drawn as `marshalled`, yellow, and not walked), as ui-access-in-thread-transitive does.

  What an entry reaches: its own references plus those of every routine reached over resolved calls (call_edges),
  breadth first, up to --depth hops (default 4). Per entry and target the nearest hop wins; `via` names the routine
  that holds the reference ('' = the entry itself).
    ui       a reference to a variable / field / property whose declared type is a UI class, a member of a UI
             class, a member access whose receiver's static type is a UI class, or the unbound globals
             Application / Screen. A UI class is TControl, TWinControl, TCustomControl, TGraphicControl,
             TCustomForm, TForm, TCustomFrame, TFrame, TApplication, TScreen, TFmxObject or a project class that
             descends from one (the library ancestry is not followed: a bare TLabel field of a non-UI class is
             silent). The target is the UI class (one node per form), red.
    global   a reference to a unit-level variable (parent symbol a unit / program / library) that is not of a UI
             type; mode write for a write / write-through reference or the argument of Inc / Dec / Include /
             Exclude, else read. Orange when two or more entries touch it and one writes, yellow when two or more
             only read it, grey when one entry does.
    di       a Resolve<I> site (refs di-resolve); mode = the lifetime(s) di_bindings registers I with:
             singleton orange (one instance shared by every thread), singleton-per-thread green, other grey,
             `unregistered` when nothing in this index registers I.
  Target: `project` draws every entry; any other text keeps the entries whose name contains it (case-insensitive).
  Cap (default 30): the entries with the most touches win, ties by name.
  Output: the chart files plus thread_map.csv (every row of every matched entry, drawn or not):
    entry,entry_kind,touch,target,mode,via,hops,path,line
  Counts: LeftCount = entries drawn, RightCount = UI touches that are not marshalled.
  The id, its menu caption and its two count labels are a row of V156_QUESTIONS in DRagLint.Charts.Question. }

interface

const
  /// <summary>The registered question id.</summary>
  THREAD_MAP_ID = 'thread-map';

implementation

uses
  DRagLint.Core.DirWalk,
  DRagLint.Core.Encoding,
  System.SysUtils, System.Classes, System.IOUtils, System.Math, System.StrUtils, System.Generics.Collections,
  System.Generics.Defaults, DRagLint.Charts.Question, DRagLint.Charts.Index, DRagLint.Charts.Text,
  DRagLint.Charts.Dot;

const
  DEFAULT_CAP = 30;
  DEFAULT_HOPS = 4;
  BASE_NAME = 'thread_map';
  CSV_NAME = 'thread_map.csv';
  CSV_HEADER = 'entry,entry_kind,touch,target,mode,via,hops,path,line';
  TARGET_PROJECT = 'project';
  NO_ID = 0;
  SHARED_MIN = 2;

  TOUCH_UI = 'ui';
  TOUCH_MARSHALLED = 'ui-marshalled';
  TOUCH_GLOBAL = 'global';
  TOUCH_DI = 'di';
  TOUCH_KINDS: array[0..3] of string = (TOUCH_UI, TOUCH_MARSHALLED, TOUCH_GLOBAL, TOUCH_DI);
  MODE_READ = 'read';
  MODE_WRITE = 'write';
  LIFE_SINGLETON = 'singleton';
  LIFE_PER_THREAD = 'singleton-per-thread';
  LIFE_NONE = 'unregistered';
  KIND_THREAD = 'TThread';

  UI_ROOTS: array[0..11] of string = ('tcontrol', 'twincontrol', 'tcustomcontrol', 'tgraphiccontrol', 'tcustomform',
    'tform', 'tcustomframe', 'tframe', 'tapplication', 'tscreen', 'tfmxobject', 'tcommoncustomform');
  UI_GLOBALS: array[0..1] of string = ('application', 'screen');
  MARSHAL_CALLS: array[0..2] of string = ('synchronize', 'queue', 'forcequeue');
  WRITE_CALLS: array[0..3] of string = ('inc', 'dec', 'include', 'exclude');
  ROUTINE_KINDS: array[0..4] of string = ('procedure', 'function', 'method', 'constructor', 'destructor');
  UNIT_KINDS: array[0..2] of string = ('unit', 'program', 'library');

  ENTRY_FILL = '#DCE8F7';
  ENTRY_BORDER = '#1D4ED8';
  RED_FILL = '#F4B6BC';
  RED_BORDER = '#B42318';
  YELLOW_FILL = '#FFF4CC';
  YELLOW_BORDER = '#B08900';
  ORANGE_FILL = '#FBD9B5';
  ORANGE_BORDER = '#B45309';
  GREEN_FILL = '#E2F1EF';
  GREEN_BORDER = '#0F766E';
  GREY_FILL = '#EEF0F3';
  GREY_BORDER = '#8A94A6';
  LINE_INK = '#8A94A6';
  FONT_MONO = 'Consolas';
  FONT_SANS = 'Segoe UI';

type
  /// <summary>A symbol row the walk needs (cached by id).</summary>
  TTmSym = record
    Id, ParentId: Int64;
    Kind, Name, QName, Sig, Path, ParentKind, ParentName: string;
    Line: Integer;
  end;

  /// <summary>One reference inside a routine, with its call edge target (0 = none).</summary>
  TTmRef = record
    Kind, Name, RecvType, Access: string;
    SymbolId, Target: Int64;
    Line, Col: Integer;
  end;

  /// <summary>One thing an entry reaches.</summary>
  TTmTouch = record
    Touch, Target, Mode, Via, Path, TargetPath: string;
    Hops, Line, TargetLine: Integer;
  end;

  /// <summary>One thread entry and what it reaches.</summary>
  TTmEntry = class
    RoutineId: Int64;
    Display, Kind, Path: string;
    Line, SpanFrom, SpanTo: Integer;
    PtrTargets: TArray<Int64>;
    Touches: TList<TTmTouch>;
    constructor Create;
    destructor Destroy; override;
  end;

  /// <summary>One run of the question: the facts read from the index and the chart built from them.</summary>
  /// <remarks>Owns the index handle, every cache and every entry; one instance per Emit call.</remarks>
  TThreadMap = class  // dl:ok god-class@4bbf, high-response@4bbf -- REVIEWED 2026-12-03 CH2b: one chart question end to end (entries, walk, csv, dot), like container-map and field-journey; the methods are its steps and the fields its caches; the response set is the charts helpers it draws with
  strict private
    FArgs: TQuestionArgs;
    FOutDir: string;
    FIndex: TChartsIndex;
    FEntries: TObjectList<TTmEntry>;
    FSyms: TDictionary<Int64, TTmSym>;
    FRefs: TDictionary<Int64, TArray<TTmRef>>;
    FSources: TDictionary<string, TArray<string>>;
    FLifetimes: TDictionary<string, string>;
    FDecls: TDictionary<string, TTmSym>;
    FUiTypes, FThreadTypes: TStringList;
    FShown: TArray<TTmEntry>;
    FHops, FCap, FHidden, FExpected, FThreadClasses, FTaskStarts: Integer;
    function Sym(pId: Int64): TTmSym;
    function RefsOf(pRoutine: Int64): TArray<TTmRef>;
    function SourceOf(const pPath: string): TArray<string>;
    function DeclOf(const pKind, pName: string): TTmSym;
    function DisplayOf(const pSym: TTmSym): string;
    procedure LoadClasses;
    procedure LoadLifetimes;
    procedure LoadThreadEntries;
    procedure LoadTaskEntries;
    procedure Walk(pEntry: TTmEntry);
    function MarshalTouch(pEntry: TTmEntry; const pRoutine: TTmSym; pHops: Integer; const pRefs: TArray<TTmRef>): Boolean;
    function SymbolTouch(const pRef: TTmRef; const pRefs: TArray<TTmRef>; var pTouch: TTmTouch): Boolean;
    function RefTouch(const pRef: TTmRef; const pRefs: TArray<TTmRef>; var pTouch: TTmTouch): Boolean;
    procedure ScanRoutine(pEntry: TTmEntry; const pRoutine: TTmSym; pHops: Integer; pQueue: TQueue<TPair<Int64, Integer>>;
      pSeen: TDictionary<Int64, Boolean>);
    class procedure AddTouch(pEntry: TTmEntry; const pTouch: TTmTouch); static;
    procedure FilterAndCap;
    procedure WriteCsv;
    function BuildDot: string;
  public
    constructor Create(const pArgs: TQuestionArgs; const pOutDir: string);
    destructor Destroy; override;
    function Run: TChartResult;
  end;

constructor TTmEntry.Create;
begin
  inherited Create;
  Touches:= TList<TTmTouch>.Create;
end;

destructor TTmEntry.Destroy;
begin
  Touches.Free;
  inherited;
end;

function InList(const pValue: string; const pList: array of string): Boolean;
begin
  for var S in pList do
    if SameText(S, pValue) then
      Exit(True);
  Result:= False;
end;

// the last dotted segment of a type or name, generic arguments and blanks dropped, lower case
function Leaf(const pText: string): string;
begin
  Result:= pText.Replace(' ', '');
  var Lt:= Result.IndexOf('<');
  if Lt >= 0 then
    Result:= Result.Substring(0, Lt);
  var Dot:= Result.LastIndexOf('.');
  if Dot >= 0 then
    Result:= Result.Substring(Dot + 1);
  Result:= Result.ToLowerInvariant;
end;

// the first name of a heritage list ('TBaseWorker, IFoo' -> 'tbaseworker')
function FirstAncestor(const pHeritage: string): string;
begin
  var Comma:= pHeritage.IndexOf(',');
  Result:= Leaf(if Comma >= 0 then pHeritage.Substring(0, Comma) else pHeritage);
end;

function DotQuoted(const pText: string): string;
begin
  Result:= pText.Replace('\', '\\').Replace('"', '\"');
end;

function CsvField(const pText: string): string;
begin
  Result:= if pText.Contains(',') or pText.Contains('"') then '"' + pText.Replace('"', '""') + '"' else pText;
end;

{ ---- the lambda span ---- }

type
  /// <summary>A forward-only word scanner over source lines that skips strings and the three comment forms.</summary>
  TTmScanner = record
    Lines: TArray<string>;
    Row, Col: Integer;
    procedure SkipPast(const pClose: string; pFrom: Integer);
    function Next(out pWord: string; out pLine: Integer): Boolean;
  end;

function IsWordChar(C: Char): Boolean;
begin
  Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

// the next word (lower case) or one-character symbol; False at the end of the source
// moves past the next pClose at or after column pFrom, across lines; to the end of the source when there is none
procedure TTmScanner.SkipPast(const pClose: string; pFrom: Integer);
begin
  var Close:= Lines[Row].IndexOf(pClose, pFrom);
  while (Close < 0) and (Row < High(Lines)) do
  begin
    Inc(Row);
    Close:= Lines[Row].IndexOf(pClose);
  end;
  Col:= if Close < 0 then Length(Lines[Row]) else Close + Length(pClose);
end;

function TTmScanner.Next(out pWord: string; out pLine: Integer): Boolean;
begin
  pWord:= '';
  pLine:= 0;
  while Row <= High(Lines) do
  begin
    var S:= Lines[Row];
    if Col >= Length(S) then
    begin
      Inc(Row);
      Col:= 0;
      Continue;
    end;
    var C:= S.Chars[Col];
    if C = '{' then
      SkipPast('}', Col)
    else if (C = '(') and (Col + 1 < Length(S)) and (S.Chars[Col + 1] = '*') then
      SkipPast('*)', Col + 2)
    else if (C = '/') and (Col + 1 < Length(S)) and (S.Chars[Col + 1] = '/') then
      Col:= Length(S)
    else if C = '''' then
    begin
      var Close:= S.IndexOf('''', Col + 1);
      Col:= if Close < 0 then Length(S) else Close + 1;
    end
    else if IsWordChar(C) then
    begin
      var Start:= Col;
      while (Col < Length(S)) and IsWordChar(S.Chars[Col]) do
        Inc(Col);
      pWord:= S.Substring(Start, Col - Start).ToLowerInvariant;
      pLine:= Row + 1;
      Exit(True);
    end
    else if C <= ' ' then
      Inc(Col)
    else
    begin
      pWord:= C;
      pLine:= Row + 1;
      Inc(Col);
      Exit(True);
    end;
  end;
  Result:= False;
end;

{ From the start call (1-based line and column of its name): the anonymous method among its arguments, as the line
  of its `procedure` / `function` word and the line of its matching `end`. False when the parentheses close first
  (a routine passed by name) or the source ends. }
function LambdaSpan(const pLines: TArray<string>; pLine, pCol: Integer; out pFrom, pTo, pClose: Integer): Boolean;
var
  W: string;
  L: Integer;
begin
  pFrom:= 0;
  pTo:= 0;
  pClose:= pLine;
  var Sc:= Default(TTmScanner);
  Sc.Lines:= pLines;
  Sc.Row:= pLine - 1;
  Sc.Col:= Max(pCol - 1, 0);
  var Parens:= 0;
  var Opened:= False;
  while Sc.Next(W, L) do
  begin
    if W = '(' then
    begin
      Inc(Parens);
      Opened:= True;
    end
    else if W = ')' then
    begin
      Dec(Parens);
      if Opened and (Parens <= 0) then
      begin
        pClose:= L;
        Exit(False);
      end;
    end
    else if Opened and ((W = 'procedure') or (W = 'function')) then
    begin
      pFrom:= L;
      Break;
    end;
  end;
  if pFrom = 0 then
    Exit(False);
  repeat
    if not Sc.Next(W, L) then
      Exit(False);
  until W = 'begin';
  var Depth:= 1;
  while Sc.Next(W, L) do
    if (W = 'begin') or (W = 'try') or (W = 'case') or (W = 'asm') then
      Inc(Depth)
    else if W = 'end' then
    begin
      Dec(Depth);
      if Depth = 0 then
      begin
        pTo:= L;
        Exit(True);
      end;
    end;
  Result:= False;
end;

{ ---- the run ---- }

constructor TThreadMap.Create(const pArgs: TQuestionArgs; const pOutDir: string);
begin
  inherited Create;
  FArgs:= pArgs;
  FOutDir:= pOutDir;
  FIndex:= TChartsIndex.Create(pArgs.GuardedDb);
  FEntries:= TObjectList<TTmEntry>.Create(True);
  FSyms:= TDictionary<Int64, TTmSym>.Create;
  FRefs:= TDictionary<Int64, TArray<TTmRef>>.Create;
  FSources:= TDictionary<string, TArray<string>>.Create;
  FLifetimes:= TDictionary<string, string>.Create;
  FDecls:= TDictionary<string, TTmSym>.Create;
  FUiTypes:= TStringList.Create(dupIgnore, True, False);
  FThreadTypes:= TStringList.Create(dupIgnore, True, False);
  FHops:= if FArgs.Command.Has('Depth') and (FArgs.Depth > 0) then FArgs.Depth else DEFAULT_HOPS;
  // the frame fills Cap with its own default; ours applies unless --cap was given
  FCap:= if FArgs.Command.Has('Cap') and (FArgs.Cap > 0) then FArgs.Cap else DEFAULT_CAP;
end;

destructor TThreadMap.Destroy;
begin
  FThreadTypes.Free;
  FUiTypes.Free;
  FDecls.Free;
  FLifetimes.Free;
  FSources.Free;
  FRefs.Free;
  FSyms.Free;
  FEntries.Free;
  FIndex.Free;
  inherited;
end;

function SymOfRow(const pRow: TIndexRow): TTmSym;
begin
  Result:= Default(TTmSym);
  Result.Id:= StrToInt64Def(pRow.S('id'), NO_ID);
  Result.ParentId:= StrToInt64Def(pRow.S('pid'), NO_ID);
  Result.Kind:= pRow.S('k');
  Result.Name:= pRow.S('n');
  Result.QName:= pRow.S('q');
  Result.Sig:= pRow.S('sg');
  Result.Path:= pRow.S('p');
  Result.Line:= pRow.I('l');
  Result.ParentKind:= pRow.S('pk');
  Result.ParentName:= pRow.S('pn');
end;

const
  SYM_SELECT = 'SELECT s.id AS id, s.parent_id AS pid, s.kind AS k, s.name AS n, s.qualified_name AS q, ' +
    'COALESCE(s.signature, '''') AS sg, f.path AS p, s.start_line AS l, COALESCE(p.kind, '''') AS pk, ' +
    'COALESCE(p.name, '''') AS pn FROM symbols s JOIN files f ON f.id = s.file_id LEFT JOIN symbols p ON p.id = s.parent_id ';

function TThreadMap.Sym(pId: Int64): TTmSym;
begin
  if FSyms.TryGetValue(pId, Result) then
    Exit;
  Result:= Default(TTmSym);
  var Rows:= FIndex.Query(SYM_SELECT + 'WHERE s.id = ' + IntToStr(pId));
  try
    if Rows.Count > 0 then
      Result:= SymOfRow(Rows[0]);
  finally
    Rows.Free;
  end;
  FSyms.Add(pId, Result);
end;

// the declaration of a class / interface by leaf name (first by path); Id = 0 when the index has none
function TThreadMap.DeclOf(const pKind, pName: string): TTmSym;
begin
  var Key:= pKind + '|' + Leaf(pName);
  if FDecls.TryGetValue(Key, Result) then
    Exit;
  Result:= Default(TTmSym);
  var Rows:= FIndex.Query(SYM_SELECT + 'WHERE s.kind = ''' + TChartsIndex.SqlText(pKind) + ''' AND LOWER(s.name) = ''' +
    TChartsIndex.SqlText(Leaf(pName)) + ''' ORDER BY f.path, s.start_line LIMIT 1');
  try
    if Rows.Count > 0 then
      Result:= SymOfRow(Rows[0]);
  finally
    Rows.Free;
  end;
  FDecls.Add(Key, Result);
end;

function TThreadMap.RefsOf(pRoutine: Int64): TArray<TTmRef>;
begin
  if FRefs.TryGetValue(pRoutine, Result) then
    Exit;
  Result:= [];
  var Rows:= FIndex.Query(
    'SELECT r.kind AS k, r.name_text AS n, COALESCE(r.receiver_type_text, '''') AS rt, COALESCE(r.access_mode, '''') AS am,' + sLineBreak +
    '       COALESCE(r.symbol_id, 0) AS s, COALESCE(c.target_symbol_id, 0) AS t, r.start_line AS l, r.start_col AS c' + sLineBreak +
    '  FROM refs r LEFT JOIN call_edges c ON c.ref_id = r.id' + sLineBreak +
    ' WHERE r.enclosing_symbol_id = ' + IntToStr(pRoutine) + sLineBreak +
    ' ORDER BY r.start_line, r.start_col');
  try
    for var R in Rows do
    begin
      var X:= Default(TTmRef);
      X.Kind:= R.S('k');
      X.Name:= R.S('n');
      X.RecvType:= R.S('rt');
      X.Access:= R.S('am');
      X.SymbolId:= StrToInt64Def(R.S('s'), NO_ID);
      X.Target:= StrToInt64Def(R.S('t'), NO_ID);
      X.Line:= R.I('l');
      X.Col:= R.I('c');
      Result:= Result + [X];
    end;
  finally
    Rows.Free;
  end;
  FRefs.Add(pRoutine, Result);
end;

function TThreadMap.SourceOf(const pPath: string): TArray<string>;
begin
  if FSources.TryGetValue(pPath.ToLowerInvariant, Result) then
    Exit;
  Result:= [];
  if TFile.Exists(pPath) then
    Result:= TSourceFile.ReadAllLines(pPath);
  FSources.Add(pPath.ToLowerInvariant, Result);
end;

function TThreadMap.DisplayOf(const pSym: TTmSym): string;
begin
  Result:= pSym.QName;
  var UnitName:= UnitNameOf(pSym.Path);
  if StartsText(UnitName + '.', Result) and (Length(Result) > Length(UnitName) + 1) then
    Result:= Result.Substring(Length(UnitName) + 1);
end;

// the descendants of the seed names among the project classes, by the first name of each heritage
procedure Descend(pInto: TStringList; const pClasses: TList<TPair<string, string>>);
begin
  var Grew:= True;
  while Grew do
  begin
    Grew:= False;
    for var C in pClasses do
      if (pInto.IndexOf(C.Key) < 0) and (pInto.IndexOf(C.Value) >= 0) then
      begin
        pInto.Add(C.Key);
        Grew:= True;
      end;
  end;
end;

procedure TThreadMap.LoadClasses;
begin
  var Classes:= TList<TPair<string, string>>.Create;
  try
    var Rows:= FIndex.Query('SELECT s.name AS n, COALESCE(s.heritage, '''') AS h FROM symbols s WHERE s.kind = ''class''');
    try
      for var R in Rows do
        if R.S('h') <> '' then
          Classes.Add(TPair<string, string>.Create(Leaf(R.S('n')), FirstAncestor(R.S('h'))));
    finally
      Rows.Free;
    end;
    for var Root in UI_ROOTS do
      FUiTypes.Add(Root);
    Descend(FUiTypes, Classes);
    FThreadTypes.Add('tthread');
    Descend(FThreadTypes, Classes);
  finally
    Classes.Free;
  end;
end;

procedure TThreadMap.LoadLifetimes;
begin
  var Rows:= FIndex.Query('SELECT d.interface_name AS i, d.lifetime AS l FROM di_bindings d ORDER BY d.lifetime');
  try
    for var R in Rows do
    begin
      var Key:= Leaf(R.S('i'));
      var Cur: string;
      if not FLifetimes.TryGetValue(Key, Cur) then
        FLifetimes.Add(Key, R.S('l'))
      else if not (';' + Cur + ';').Contains(';' + R.S('l') + ';') then
        FLifetimes[Key]:= Cur + ';' + R.S('l');
    end;
  finally
    Rows.Free;
  end;
end;

procedure TThreadMap.LoadThreadEntries;
begin
  var Rows:= FIndex.Query(SYM_SELECT +
    'WHERE s.kind IN (''method'', ''procedure'') AND LOWER(s.name) = ''execute'' AND s.impl_start_line > 0 ' +
    'AND p.kind = ''class'' ORDER BY f.path, s.start_line');
  try
    for var R in Rows do
    begin
      var S:= SymOfRow(R);
      if FThreadTypes.IndexOf(Leaf(S.ParentName)) < 0 then
        Continue;
      if SameText(S.ParentName, KIND_THREAD) then
        Continue;
      var E:= TTmEntry.Create;
      E.RoutineId:= S.Id;
      E.Display:= DisplayOf(S);
      E.Kind:= KIND_THREAD;
      E.Path:= S.Path;
      E.Line:= S.Line;
      FEntries.Add(E);
      FSyms.AddOrSetValue(S.Id, S);
      Inc(FThreadClasses);
    end;
  finally
    Rows.Free;
  end;
end;

// the starter a call names, '' when it is no thread start: TTask.Run / Create / Future, TParallel.For,
// TThread.CreateAnonymousThread
function StarterOf(const pName, pReceiver: string): string;
begin
  var N:= pName.ToLowerInvariant;
  var R:= Leaf(pReceiver);
  Result:= '';
  if (R = 'ttask') and ((N = 'run') or (N = 'create') or (N = 'future')) then
    Result:= 'TTask.' + pName
  else if (R = 'tparallel') and (N = 'for') then
    Result:= 'TParallel.For'
  else if (R = 'tthread') and (N = 'createanonymousthread') then
    Result:= 'TThread.CreateAnonymousThread';
end;

procedure TThreadMap.LoadTaskEntries;
begin
  var Rows:= FIndex.Query(
    'SELECT r.name_text AS n, COALESCE(r.receiver_text, '''') AS rc, r.start_line AS l, r.start_col AS c,' + sLineBreak +
    '       r.enclosing_symbol_id AS e' + sLineBreak +
    '  FROM refs r WHERE r.kind = ''call'' AND r.enclosing_symbol_id IS NOT NULL' + sLineBreak +
    '   AND LOWER(r.name_text) IN (''run'', ''create'', ''future'', ''for'', ''createanonymousthread'')' + sLineBreak +
    ' ORDER BY r.file_id, r.start_line, r.start_col');
  try
    var Names:= TDictionary<string, Integer>.Create;
    try
      for var R in Rows do
      begin
        var Starter:= StarterOf(R.S('n'), R.S('rc'));
        if Starter = '' then
          Continue;
        var Holder:= Sym(StrToInt64Def(R.S('e'), NO_ID));
        if Holder.Id = NO_ID then
          Continue;
        var E:= TTmEntry.Create;
        E.RoutineId:= Holder.Id;
        E.Display:= DisplayOf(Holder);
        var Seen: Integer;
        if Names.TryGetValue(E.Display, Seen) then
        begin
          Names[E.Display]:= Seen + 1;
          E.Display:= Format('%s#%d', [E.Display, Seen + 1]);
        end
        else
          Names.Add(E.Display, 1);
        E.Kind:= Starter;
        E.Path:= Holder.Path;
        E.Line:= R.I('l');
        var Close: Integer;
        if not LambdaSpan(SourceOf(Holder.Path), R.I('l'), R.I('c'), E.SpanFrom, E.SpanTo, Close) then
        begin
          // a routine passed by name: every routine read between the call and its closing parenthesis
          E.SpanFrom:= R.I('l');
          E.SpanTo:= Max(Close, E.SpanFrom);
          for var X in RefsOf(Holder.Id) do
            if InRange(X.Line, E.SpanFrom, E.SpanTo) and (X.Kind = 'read') and (X.SymbolId <> NO_ID) and
              InList(Sym(X.SymbolId).Kind, ROUTINE_KINDS) then
              E.PtrTargets:= E.PtrTargets + [X.SymbolId];
          E.SpanTo:= -1;  // nothing of the holder itself runs on the thread
        end;
        FEntries.Add(E);
        Inc(FTaskStarts);
      end;
    finally
      Names.Free;
    end;
  finally
    Rows.Free;
  end;
end;

class procedure TThreadMap.AddTouch(pEntry: TTmEntry; const pTouch: TTmTouch);
begin
  for var K:= 0 to pEntry.Touches.Count - 1 do
  begin
    var T:= pEntry.Touches[K];
    if (T.Touch = pTouch.Touch) and SameText(T.Target, pTouch.Target) then
    begin
      if (pTouch.Mode = MODE_WRITE) and (T.Mode = MODE_READ) and (pTouch.Hops = T.Hops) then
      begin
        T.Mode:= MODE_WRITE;
        pEntry.Touches[K]:= T;
      end;
      Exit;
    end;
  end;
  pEntry.Touches.Add(pTouch);
end;

// a called routine (pHops > 0) that names Synchronize / Queue / ForceQueue marshals itself: one touch, not walked
function TThreadMap.MarshalTouch(pEntry: TTmEntry; const pRoutine: TTmSym; pHops: Integer; const pRefs: TArray<TTmRef>): Boolean;
begin
  Result:= False;
  if pHops = 0 then
    Exit;
  for var X in pRefs do
    if (X.Kind = 'call') and InList(X.Name, MARSHAL_CALLS) then
    begin
      var T:= Default(TTmTouch);
      T.Touch:= TOUCH_MARSHALLED;
      T.Target:= DisplayOf(pRoutine);
      T.Mode:= X.Name;
      T.Via:= T.Target;
      T.Hops:= pHops;
      T.Path:= pRoutine.Path;
      T.Line:= X.Line;
      T.TargetPath:= pRoutine.Path;
      T.TargetLine:= pRoutine.Line;
      AddTouch(pEntry, T);
      Exit(True);
    end;
end;

// the UI or global touch a bound reference makes; False for anything else
function TThreadMap.SymbolTouch(const pRef: TTmRef; const pRefs: TArray<TTmRef>; var pTouch: TTmTouch): Boolean;
begin
  var S:= Sym(pRef.SymbolId);
  var IsData:= (S.Kind = 'var') or (S.Kind = 'field') or (S.Kind = 'property');
  var D: TTmSym;
  if IsData and (FUiTypes.IndexOf(Leaf(S.Sig)) >= 0) then
  begin
    D:= DeclOf('class', S.Sig);
    pTouch.Touch:= TOUCH_UI;
    pTouch.Target:= if D.Id <> NO_ID then D.Name else S.Sig.Trim;
  end
  else if (S.Kind <> 'var') and (S.ParentKind = 'class') and (FUiTypes.IndexOf(Leaf(S.ParentName)) >= 0) and
    not InList(S.Kind, ROUTINE_KINDS) then
  begin
    D:= Sym(S.ParentId);
    pTouch.Touch:= TOUCH_UI;
    pTouch.Target:= D.Name;
  end
  else if (S.Kind = 'var') and InList(S.ParentKind, UNIT_KINDS) then
  begin
    D:= S;
    pTouch.Touch:= TOUCH_GLOBAL;
    pTouch.Target:= S.Name;
    for var W in pRefs do
      if (W.Line = pRef.Line) and (W.Col < pRef.Col) and (W.Kind = 'call') and InList(W.Name, WRITE_CALLS) then
        pTouch.Mode:= MODE_WRITE;
  end
  else
    Exit(False);
  pTouch.TargetPath:= D.Path;
  pTouch.TargetLine:= D.Line;
  Result:= True;
end;

// the touch one non-call reference makes: a DI resolve, a bound UI / global reference, a UI-typed member access,
// Application / Screen; False for anything else
function TThreadMap.RefTouch(const pRef: TTmRef; const pRefs: TArray<TTmRef>; var pTouch: TTmTouch): Boolean;
begin
  Result:= True;
  if pRef.Kind = 'di-resolve' then
  begin
    pTouch.Touch:= TOUCH_DI;
    pTouch.Target:= pRef.Name.Replace(' ', '');
    if not FLifetimes.TryGetValue(Leaf(pRef.Name), pTouch.Mode) then
      pTouch.Mode:= LIFE_NONE;
    var D:= DeclOf('interface', pRef.Name);
    pTouch.TargetPath:= D.Path;
    pTouch.TargetLine:= D.Line;
  end
  else if pRef.Kind = 'type_use' then
    Result:= False
  else if pRef.SymbolId <> NO_ID then
    Result:= SymbolTouch(pRef, pRefs, pTouch)
  else if (pRef.Kind = 'member-access') and (pRef.RecvType <> '') and (FUiTypes.IndexOf(Leaf(pRef.RecvType)) >= 0) then
  begin
    var D:= DeclOf('class', pRef.RecvType);
    pTouch.Touch:= TOUCH_UI;
    pTouch.Target:= if D.Id <> NO_ID then D.Name else pRef.RecvType;
    pTouch.TargetPath:= D.Path;
    pTouch.TargetLine:= D.Line;
  end
  else if (pRef.Kind = 'read') and InList(pRef.Name, UI_GLOBALS) then
  begin
    pTouch.Touch:= TOUCH_UI;
    pTouch.Target:= pRef.Name;
  end
  else
    Result:= False;
end;

procedure TThreadMap.ScanRoutine(pEntry: TTmEntry; const pRoutine: TTmSym; pHops: Integer;
  pQueue: TQueue<TPair<Int64, Integer>>; pSeen: TDictionary<Int64, Boolean>);
begin
  var Refs: TArray<TTmRef>:= [];
  for var X in RefsOf(pRoutine.Id) do
    if (pHops > 0) or (pEntry.SpanFrom = 0) or InRange(X.Line, pEntry.SpanFrom, pEntry.SpanTo) then
      Refs:= Refs + [X];
  if MarshalTouch(pEntry, pRoutine, pHops, Refs) then
    Exit;
  var Via:= if pHops = 0 then '' else DisplayOf(pRoutine);
  for var X in Refs do
  begin
    if X.Kind = 'call' then
    begin
      if (X.Target <> NO_ID) and (pHops < FHops) and not pSeen.ContainsKey(X.Target) then
      begin
        pSeen.Add(X.Target, True);
        pQueue.Enqueue(TPair<Int64, Integer>.Create(X.Target, pHops + 1));
      end;
      Continue;
    end;
    var T:= Default(TTmTouch);
    T.Via:= Via;
    T.Hops:= pHops;
    T.Path:= pRoutine.Path;
    T.Line:= X.Line;
    T.Mode:= if (X.Kind = 'write') or (X.Kind = 'write-through') or (X.Access = MODE_WRITE) then MODE_WRITE else MODE_READ;
    if RefTouch(X, Refs, T) then
      AddTouch(pEntry, T);
  end;
end;

procedure TThreadMap.Walk(pEntry: TTmEntry);
begin
  var Queue:= TQueue<TPair<Int64, Integer>>.Create;
  var Seen:= TDictionary<Int64, Boolean>.Create;
  try
    Seen.Add(pEntry.RoutineId, True);
    if pEntry.SpanTo >= 0 then
      Queue.Enqueue(TPair<Int64, Integer>.Create(pEntry.RoutineId, 0));
    for var P in pEntry.PtrTargets do
      if not Seen.ContainsKey(P) then
      begin
        Seen.Add(P, True);
        Queue.Enqueue(TPair<Int64, Integer>.Create(P, 1));
      end;
    while Queue.Count > 0 do
    begin
      var Item:= Queue.Dequeue;
      var R:= Sym(Item.Key);
      if R.Id <> NO_ID then
        ScanRoutine(pEntry, R, Item.Value, Queue, Seen);
    end;
  finally
    Seen.Free;
    Queue.Free;
  end;
end;

procedure TThreadMap.FilterAndCap;
begin
  var Target:= FArgs.Target.Trim;
  if (Target <> '') and not SameText(Target, TARGET_PROJECT) then
    for var K:= FEntries.Count - 1 downto 0 do
      if not ContainsText(FEntries[K].Display, Target) then
        FEntries.Delete(K);
  FEntries.Sort(TComparer<TTmEntry>.Construct(
    function(const pA, pB: TTmEntry): Integer
    begin
      Result:= CompareValue(pB.Touches.Count, pA.Touches.Count);
      if Result = 0 then
        Result:= CompareText(pA.Display, pB.Display);
    end));
  FShown:= [];
  for var K:= 0 to Min(FCap, FEntries.Count) - 1 do
    FShown:= FShown + [FEntries[K]];
  FHidden:= FEntries.Count - Length(FShown);
end;

function TouchOrder(const pA, pB: TTmTouch): Integer;
begin
  Result:= CompareText(pA.Touch, pB.Touch);
  if Result = 0 then
    Result:= CompareText(pA.Target, pB.Target);
end;

procedure TThreadMap.WriteCsv;
begin
  var Csv:= TStringList.Create;
  try
    Csv.Add(CSV_HEADER);
    var Sorted:= FEntries.ToArray;
    TArray.Sort<TTmEntry>(Sorted, TComparer<TTmEntry>.Construct(
      function(const pA, pB: TTmEntry): Integer
      begin
        Result:= CompareText(pA.Display, pB.Display);
      end));
    for var E in Sorted do
    begin
      var Ts:= E.Touches.ToArray;
      TArray.Sort<TTmTouch>(Ts, TComparer<TTmTouch>.Construct(TouchOrder));
      for var T in Ts do
        Csv.Add(Format('%s,%s,%s,%s,%s,%s,%d,%s,%d', [CsvField(E.Display), CsvField(E.Kind), T.Touch, CsvField(T.Target),
          CsvField(T.Mode), CsvField(T.Via), T.Hops, CsvField(T.Path), T.Line]));
    end;
    CreateFolderIfMissing(FOutDir);
    Csv.SaveToFile(TPath.Combine(FOutDir, CSV_NAME), TEncoding.UTF8);
  finally
    Csv.Free;
  end;
end;

type
  /// <summary>One drawn target node: what it is and which entries reach it.</summary>
  TTmNode = record
    Id, Touch, Target, Mode, TargetPath: string;
    TargetLine, Threads: Integer;
    AnyWrite: Boolean;
  end;

function NodeColours(const pNode: TTmNode; out pBorder: string): string;
begin
  if pNode.Touch = TOUCH_UI then
  begin
    pBorder:= RED_BORDER;
    Exit(RED_FILL);
  end;
  if pNode.Touch = TOUCH_MARSHALLED then
  begin
    pBorder:= YELLOW_BORDER;
    Exit(YELLOW_FILL);
  end;
  if pNode.Touch = TOUCH_DI then
  begin
    if pNode.Mode = LIFE_SINGLETON then
    begin
      pBorder:= ORANGE_BORDER;
      Exit(ORANGE_FILL);
    end;
    if pNode.Mode = LIFE_PER_THREAD then
    begin
      pBorder:= GREEN_BORDER;
      Exit(GREEN_FILL);
    end;
  end
  else if pNode.Threads >= SHARED_MIN then
  begin
    pBorder:= if pNode.AnyWrite then ORANGE_BORDER else YELLOW_BORDER;
    Exit(if pNode.AnyWrite then ORANGE_FILL else YELLOW_FILL);
  end;
  pBorder:= GREY_BORDER;
  Result:= GREY_FILL;
end;

function TouchText(const pTouch: string): string;
begin
  if pTouch = TOUCH_UI then
    Result:= 'UI'
  else if pTouch = TOUCH_MARSHALLED then
    Result:= 'marshals'
  else if pTouch = TOUCH_DI then
    Result:= 'DI'
  else
    Result:= 'global';
end;

function TThreadMap.BuildDot: string;
begin
  var Nodes:= TList<TTmNode>.Create;
  var Sb:= TStringBuilder.Create;
  var Edges:= TStringList.Create;
  try
    Sb.AppendLine('digraph thread_map {');
    Sb.AppendLine('  rankdir=LR; bgcolor="transparent"; compound=true;');
    Sb.AppendLine('  nodesep=0.3; ranksep=1.8; splines=spline;');
    Sb.AppendLine(Format('  graph [fontname="%s"];', [FONT_SANS]));
    Sb.AppendLine(Format('  node  [shape=box, style="rounded,filled", fontname="%s", fontsize=12, penwidth=2];', [FONT_MONO]));
    Sb.AppendLine(Format('  edge  [fontname="%s", fontsize=10, color="%s", penwidth=1.4, arrowsize=0.7];', [FONT_MONO, LINE_INK]));
    for var N:= 0 to High(FShown) do
    begin
      var E:= FShown[N];
      Inc(FExpected);
      Sb.AppendLine(Format('  e%d [fillcolor="%s", color="%s", label="%s\n%s", href="%s", tooltip="%s"];',
        [N + 1, ENTRY_FILL, ENTRY_BORDER, DotQuoted(E.Display), DotQuoted(E.Kind), RowHref(E.Path, E.Line),
         DotQuoted(Format('%s -- %s -- %d touch(es) -- %s:%d', [E.Display, E.Kind, E.Touches.Count, FileNameOf(E.Path), E.Line]))]));
      for var T in E.Touches do
      begin
        var Key:= T.Touch + '|' + T.Target.ToLowerInvariant;
        var At:= -1;
        for var K:= 0 to Nodes.Count - 1 do
          if Nodes[K].Id = Key then
            At:= K;
        if At < 0 then
        begin
          var Nd:= Default(TTmNode);
          Nd.Id:= Key;
          Nd.Touch:= T.Touch;
          Nd.Target:= T.Target;
          Nd.Mode:= T.Mode;
          Nd.TargetPath:= T.TargetPath;
          Nd.TargetLine:= T.TargetLine;
          Nodes.Add(Nd);
          At:= Nodes.Count - 1;
        end;
        var Nd:= Nodes[At];
        Inc(Nd.Threads);
        Nd.AnyWrite:= Nd.AnyWrite or (T.Mode = MODE_WRITE);
        Nodes[At]:= Nd;
        var Ink:= if T.Touch = TOUCH_UI then RED_BORDER else if T.Touch = TOUCH_MARSHALLED then YELLOW_BORDER
          else if T.Touch = TOUCH_DI then ORANGE_BORDER else GREY_BORDER;
        var EdgeText:= if T.Via = '' then T.Mode else Format('%s via %s (%d hop%s)', [T.Mode, T.Via, T.Hops,
          if T.Hops <> 1 then 's' else '']);
        Edges.Add(Format('  e%d -> t%d [color="%s", style="%s", label="%s"];', [N + 1, At + 1, Ink,
          if T.Mode = MODE_READ then 'dashed' else 'solid', DotQuoted(EdgeText)]));
      end;
    end;
    for var Kind in TOUCH_KINDS do
    begin
      var Any:= False;
      for var K:= 0 to Nodes.Count - 1 do
        if Nodes[K].Touch = Kind then
        begin
          if not Any then
          begin
            Sb.AppendLine(Format('  subgraph cluster_%s { label="%s"; style="rounded"; color="%s"; fontname="%s";',
              [Kind.Replace('-', '_'), TouchText(Kind), LINE_INK, FONT_SANS]));
            Any:= True;
          end;
          var Nd:= Nodes[K];
          var Border: string;
          var Fill:= NodeColours(Nd, Border);
          var Link:= '';
          if Nd.TargetPath <> '' then
          begin
            Inc(FExpected);
            Link:= Format(', href="%s", tooltip="%s"', [RowHref(Nd.TargetPath, Nd.TargetLine),
              DotQuoted(Format('%s -- %s -- %s:%d', [Nd.Target, TouchText(Kind), FileNameOf(Nd.TargetPath), Nd.TargetLine]))]);
          end;
          Sb.AppendLine(Format('    t%d [fillcolor="%s", color="%s", label="%s\n%s  %s\n%d thread%s"%s];', [K + 1, Fill, Border,
            DotQuoted(Nd.Target), TouchText(Kind), DotQuoted(if Kind = TOUCH_GLOBAL then (if Nd.AnyWrite then MODE_WRITE else MODE_READ) else Nd.Mode),
            Nd.Threads, if Nd.Threads <> 1 then 's' else '', Link]));
        end;
      if Any then
        Sb.AppendLine('  }');
    end;
    if FHidden > 0 then
      Sb.AppendLine(Format('  notes [shape=note, style=filled, fillcolor="%s", color="%s", label="%d more thread entr%s not drawn (--cap %d); all are in %s"];',
        [GREY_FILL, GREY_BORDER, FHidden, if FHidden <> 1 then 'ies' else 'y', FCap, CSV_NAME]));
    for var E in Edges do
      Sb.AppendLine(E);
    Sb.AppendLine('}');
    Result:= Sb.ToString;
  finally
    Edges.Free;
    Sb.Free;
    Nodes.Free;
  end;
end;

function TThreadMap.Run: TChartResult;
begin
  Result:= Default(TChartResult);
  LoadClasses;
  LoadLifetimes;
  LoadThreadEntries;
  LoadTaskEntries;
  if FEntries.Count = 0 then
    raise EChartsQuestion.Create('thread-map: this index has NO thread code (no Execute of a TThread descendant, ' +
      'no TTask.Run / Create / Future, TParallel.For or TThread.CreateAnonymousThread call). Ask the index of the project that starts the threads.');
  for var E in FEntries do
    Walk(E);
  FilterAndCap;
  if FEntries.Count = 0 then
    raise EChartsQuestion.CreateFmt('thread-map: no thread entry matches "%s"; use --target project for every entry.', [FArgs.Target]);
  WriteCsv;
  var Ui:= 0;
  var Marshalled:= 0;
  var GlobalWrites:= 0;
  var DiRows:= 0;
  var DiSingle:= 0;
  var DiPer:= 0;
  var Globals:= TDictionary<string, Integer>.Create;
  try
    for var E in FEntries do
      for var T in E.Touches do
        if T.Touch = TOUCH_UI then
          Inc(Ui)
        else if T.Touch = TOUCH_MARSHALLED then
          Inc(Marshalled)
        else if T.Touch = TOUCH_DI then
        begin
          Inc(DiRows);
          if T.Mode = LIFE_SINGLETON then Inc(DiSingle);
          if T.Mode = LIFE_PER_THREAD then Inc(DiPer);
        end
        else
        begin
          if T.Mode = MODE_WRITE then Inc(GlobalWrites);
          var Key:= T.Target.ToLowerInvariant;
          var N: Integer;
          if Globals.TryGetValue(Key, N) then Globals[Key]:= N + 1 else Globals.Add(Key, 1);
        end;
    var Shared:= 0;
    for var P in Globals do
      if P.Value >= SHARED_MIN then
        Inc(Shared);
    var Msgs: TArray<string>;
    Result.Layout:= DotLayout(FArgs.Dot, BuildDot, FOutDir, BASE_NAME, Msgs);
    Result.LeftCount:= Length(FShown);
    Result.RightCount:= Ui;
    Result.ClickTargets:= Result.Layout.Anchors;
    Result.AllClickable:= Result.Layout.Anchors >= FExpected;
    Result.Fields:= [TMetaField.Int('Entries', FEntries.Count), TMetaField.Int('ThreadClasses', FThreadClasses),
      TMetaField.Int('TaskStarts', FTaskStarts), TMetaField.Int('UiTouches', Ui), TMetaField.Int('UiMarshalled', Marshalled),
      TMetaField.Int('Globals', Globals.Count), TMetaField.Int('GlobalWrites', GlobalWrites), TMetaField.Int('SharedGlobals', Shared),
      TMetaField.Int('DiResolves', DiRows), TMetaField.Int('DiSingletons', DiSingle), TMetaField.Int('DiPerThread', DiPer),
      TMetaField.Int('MaxHops', FHops), TMetaField.Int('Hidden', FHidden), TMetaField.Int('ClickTargets', Result.Layout.Anchors),
      TMetaField.Int('Expected', FExpected), TMetaField.Bool('AllClickable', Result.AllClickable)];
  finally
    Globals.Free;
  end;
end;

/// <summary>Answers `thread-map`: every thread entry of the index and the UI objects, globals and DI resolves it reaches.</summary>
/// <param name="pArgs">The question arguments: Target = `project` (every entry) or a text the entry name contains;
/// Cap bounds the entries drawn (default 30); Depth bounds the call hops walked (default 4).</param>
/// <param name="pOutDir">Where the dot / svg / plain / png / pdf files and thread_map.csv are written.</param>
/// <returns>The chart result: LeftCount = entries drawn, RightCount = UI touches that are not marshalled.</returns>
/// <exception cref="EChartsQuestion">The index holds no thread entry, or none matches the target.</exception>
/// <remarks>Read-only; reads the source files of the task-start holders to find the lambda spans. Meta fields:
/// Entries, ThreadClasses, TaskStarts, UiTouches, UiMarshalled, Globals, GlobalWrites, SharedGlobals, DiResolves,
/// DiSingletons, DiPerThread, MaxHops, Hidden, ClickTargets, Expected, AllClickable.</remarks>
function Emit(const pArgs: TQuestionArgs; const pOutDir: string): TChartResult;
begin
  var Map:= TThreadMap.Create(pArgs, pOutDir);
  try
    Result:= Map.Run;
  finally
    Map.Free;
  end;
end;

initialization
  RegisterChartQuestion(THREAD_MAP_ID, Emit, DEFAULT_CAP);

end.
