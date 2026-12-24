unit DRagLint.V152.APP2.Support;

{ Wave v152 lane APP2 -- helpers of DRagLint.V152.APP2 (private to the lane).
  O01: ui-call-in-console-or-service across units. The v151 per-file rule sees a dialog call only
  when it is written in the console program's own file; this pass follows a call from a console
  program into a routine declared in another unit of its uses closure that shows a dialog,
  directly or through other routines. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces  // ISymbolStore
  , DRagLint.V151.Api  // TProgramConsoleProbe
  ;

const
  /// <summary>Host rule id the findings are reported under, so --rule reaches them.</summary>
  APP2_RULE_UI_CALL = 'ui-call-in-console-or-service';
  /// <summary>1.67 IB-D (INBOX-151 #1): the index walk from console / service entry points, OFF by default.</summary>
  /// <remarks>Reports only call sites the host rule did not report in the same run; with the host rule off it
  /// reports every site it reaches.</remarks>
  APP2_RULE_UI_REACH = 'ui-call-reachable-in-console-or-service';

type
  /// <summary>Cross-unit pass of ui-call-in-console-or-service (owner ruling 2026-11-17: follow calls into other units).</summary>
  /// <remarks>
  /// Source-text based like the v151 per-file rule: a routine is matched by its simple name,
  /// restricted to the units the console program uses (transitively), so a same-named routine in an
  /// unused unit never matches. The text pass follows stand-alone routines only (a method call needs a
  /// receiver type, which text alone cannot give). 1.56 G-62: when the run has an index, a second pass
  /// follows METHODS through the resolved call edges (certain, routine calls) back from every routine that
  /// shows a dialog or carries a ui_affinity, over at most 8 hops with a visited set per seed (cycles end),
  /// to a console program's main block or to a method of a TService descendant, and prints the chain.
  /// Its findings are added only at call sites the text pass did not report. Stateless; class methods only.
  /// 1.67 IB-D adds the OFF-by-default rule ui-call-reachable-in-console-or-service: ONE backward walk over the
  /// certain call edges from every dialog routine at once (a visited set for the whole run, so no hop cap),
  /// which also crosses interface and virtual dispatch (a certain dispatch_edges row from the implementing or
  /// overriding method to its base; an `inherited` call of the base is not such a path), and whose entry points
  /// are a console program's main block, a service program's main block (a non-console program that uses
  /// SvcMgr), a method of a TService descendant, and the initialization / finalization section of a unit such a
  /// program uses (where a dialog shown directly is reported too).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V152.APP2.TV152APP2Rules.CheckProject (DRagLint.V152.APP2.pas)</para>
  /// <para>Used in units: DRagLint.V152.APP2</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TApp2CrossUnit = class
  public
    /// <summary>Reports, in every console program of the project, each call of a dialog-showing routine declared in another unit.</summary>
    /// <param name="AFilePaths">Every file of the run; programs are the .dpr files, units the .pas files.</param>
    /// <param name="AProjectPath">The --project file, or '' for a database-wide run; when set, only the program with that base name is checked.</param>
    /// <param name="AProgramHasConsole">The run's program probe (lint-all's, as writeln-in-gui-app gets it); nil = unknown.
    /// A program is a console program when its own directives say so (ProgramSrcHasConsole) or the probe does.</param>
    /// <param name="AStore">The run's index; nil = text pass only (no method following, no reachability walk).</param>
    /// <param name="AHost">Run the ui-call-in-console-or-service passes (text pass and 1.56 method following).</param>
    /// <param name="AReach">Run the 1.67 ui-call-reachable-in-console-or-service walk; it skips every call site the
    /// host passes reported in this call.</param>
    /// <returns>One warning per call, located in the program file (or, for a service, in the calling method's file;
    /// for an initialization section, in that unit); nil when there is none or neither rule is asked for.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, DRagLint.V152.APP2.TV152APP2Rules.CheckProject (DRagLint.V152.APP2.pas)</para>
    /// <para>Calls: AProgramHasConsole, DRagLint.Core.Interfaces.ISymbolStore.FindDescendantNames, DRagLint.V151.APP.Support.ProgramSrcHasConsole, DRagLint.V151.APP.Support.ReadAppSource, DRagLint.V151.APP.Support.TAppSrc.Create, DRagLint.V152.APP2.Support.AddInitUnits, DRagLint.V152.APP2.Support.CheckProgram, DRagLint.V152.APP2.Support.CollectSeeds, DRagLint.V152.APP2.Support.FollowMethods, DRagLint.V152.APP2.Support.IsServiceProgram (+17 more)</para>
    /// <para>Returns: nil; Acc.ToArray</para>
    /// <para>Complexity: 26 (cyclomatic, outer body), 96 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindDescendantNames"/>
    /// <seealso cref="DRagLint.V151.APP.Support.ProgramSrcHasConsole"/>
    /// <seealso cref="DRagLint.V151.APP.Support.ReadAppSource"/>
    /// <seealso cref="DRagLint.V151.APP.Support.TAppSrc.Create"/>
    /// <seealso cref="DRagLint.V152.APP2.Support.AddInitUnits"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Run(const AFilePaths: TArray<string>; const AProjectPath: string;
      const AProgramHasConsole: TProgramConsoleProbe; const AStore: ISymbolStore = nil;
      AHost: Boolean = True; AReach: Boolean = False): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.Math
  , System.IOUtils
  , System.RegularExpressions
  , DRagLint.Core.Encoding  // ReadSourceFileLines
  , DRagLint.V151.APP.Support
  ;

const
  DIALOG_RE =
    '(?<![\w\.])(?:(?:(?:Vcl|FMX)\.)?Dialogs\.)?' +
    '(?:ShowMessage|ShowMessageFmt|ShowMessagePos|MessageDlg|MessageDlgPos|TaskMessageDlg|InputBox|InputQuery)\s*\(' +
    '|\bApplication\s*\.\s*MessageBox\s*\(|\bTDialogService\s*\.\s*\w+\s*\(';
  USES_RE    = '\buses\b([^;]*);';
  IDENT_RE   = '[A-Za-z_][\w\.]*';
  DECL_LOOKBACK = 24;  { chars before a name that cover procedure / function plus blanks }
  MAX_HOPS      = 8;   { G-62: resolved call hops walked back from a dialog routine }
  CONF_CERTAIN  = 'certain';
  UNIT_CLASS_METHOD_PARTS = 3;  { Unit.Class.Method }
  SERVICE_BASE  = 'TService';
  SVCMGR_UNITS: array[0..1] of string = ('vcl.svcmgr', 'svcmgr');
  CHAIN_ARROW    = ' -> ';
  DISPATCH_ARROW = ' => ';  { 1.67 IB-D: base => implementor / overrider in a chain }
  KW_INHERITED   = 'inherited';
  KW_FINALIZATION = 'finalization';
  INHERITED_TAIL_RE = '\binherited\s*\z';
  SECTION_RE     = '\b(?:initialization|finalization)\b';
  WHY_DIALOG     = 'shows a dialog';
  WHY_UI         = 'touches ';
  WHERE_CONSOLE  = 'in a console program';
  WHERE_SERVICE_METHOD = 'in a method of a Windows service';
  WHERE_SERVICE_MAIN   = 'in the main block of a Windows service program';
  RUNS_CONSOLE   = 'a console program';
  RUNS_SERVICE   = 'a Windows service';
  NO_DESKTOP     = ' -- there is no desktop to show it on, so the call blocks forever or fails.';

type
  /// <summary>One scanned file of the run.</summary>
  TApp2File = record
    Path: string;
    Src : TAppSrc;
  end;

  /// <summary>A routine the method walks start from: it shows a dialog itself or carries a ui_affinity.</summary>
  TApp2Seed = record
    SymId: Int64;
    QName: string;
    Why  : string;   // 'shows a dialog' | 'touches <ui_affinity>'
    Real : Boolean;  // 1.67 IB-D: the dialog call is code (not only comment or string text) or the seed is a ui_affinity fact
  end;

  /// <summary>1.67 IB-D: a unit whose initialization / finalization section runs in an entry program.</summary>
  TApp2InitUnit = record
    Path    : string;
    Name    : string;   // the unit's file base name
    Src     : TAppSrc;  // owned by the run's unit map
    InitLine: Integer;  // 1-based line of the first section keyword
    FinLine : Integer;  // 1-based line of finalization; 0 when there is none
    Runs    : string;   // RUNS_CONSOLE | RUNS_SERVICE
  end;

  /// <summary>1.67 IB-D: the entry points of the reachability walk; the run owns every container.</summary>
  TApp2Entries = record
    Services: TDictionary<string, Boolean>;  // TService descendants, lower case
    Programs: TDictionary<string, string>;   // lower-case program path -> where its main block runs
    Inits   : TList<TApp2InitUnit>;          // units with a section an entry program runs
  end;

function UnitOf(const APath: string): string;
begin
  Result:= LowerCase(TPath.GetFileNameWithoutExtension(APath));
end;

procedure UsesOf(const ASrc: TAppSrc; AOut: TList<string>);
var
  U, W: TMatch;
begin
  for U in TRegEx.Matches(ASrc.Masked, USES_RE, [roIgnoreCase]) do
    for W in TRegEx.Matches(U.Groups[1].Value, IDENT_RE) do
      if not SameText(W.Value, 'in') then AOut.Add(LowerCase(W.Value));
end;

function ClosureOf(const AProgram: TAppSrc; const AUnits: TDictionary<string, TApp2File>): TList<string>;
var
  Todo: TStack<string>;
  Name, Used: string;
  Direct: TList<string>;
begin
  Result:= TList<string>.Create;
  Todo:= TStack<string>.Create;
  Direct:= TList<string>.Create;
  try
    UsesOf(AProgram, Direct);
    for Used in Direct do Todo.Push(Used);
    while Todo.Count > 0 do
    begin
      Name:= Todo.Pop;
      if Result.Contains(Name) or not AUnits.ContainsKey(Name) then Continue;
      Result.Add(Name);
      Direct.Clear;
      UsesOf(AUnits[Name].Src, Direct);
      for Used in Direct do Todo.Push(Used);
    end;
  finally
    Direct.Free;
    Todo.Free;
  end;
end;

{ Name (lower case) -> declaring unit, for every stand-alone routine of the closure that shows a dialog, directly or by calling one. }
function DialogRoutines(const AClosure: TList<string>; const AUnits: TDictionary<string, TApp2File>): TDictionary<string, string>;
var
  Added, Shows: Boolean;
  UnitName, Key, Body, Other: string;
  R: TAppRoutine;
begin
  Result:= TDictionary<string, string>.Create;
  repeat
    Added:= False;
    for UnitName in AClosure do
      for R in AUnits[UnitName].Src.Routines do
      begin
        Key:= LowerCase(R.Name);
        if Key.Contains('.') or Result.ContainsKey(Key) then Continue;
        Body:= AUnits[UnitName].Src.BodyOf(R);
        Shows:= TRegEx.IsMatch(Body, DIALOG_RE, [roIgnoreCase]);
        if not Shows then
          for Other in Result.Keys do
            if TRegEx.IsMatch(Body, '(?<![\w\.])' + TRegEx.Escape(Other) + '\b', [roIgnoreCase]) then
            begin
              Shows:= True;
              Break;
            end;
        if Shows then
        begin
          Result.Add(Key, UnitName);
          Added:= True;
        end;
      end;
  until not Added;
end;

{ True when the word at AIndex (0-based) is the name in a procedure / function header rather than a call. }
function IsDeclarationAt(const AMasked: string; AIndex: Integer): Boolean;
var
  Start: Integer;
begin
  Start:= Max(1, AIndex - DECL_LOOKBACK + 1);
  Result:= TRegEx.IsMatch(Copy(AMasked, Start, AIndex - Start + 1), '\b(?:procedure|function)\s+\z', [roIgnoreCase]);
end;

type
  /// <summary>One name hit of FindNameHits: 0-based Index / Length of the whole match (qualifier included).</summary>
  TApp2NameHit = record
    Index    : Integer;
    Length   : Integer;
    Qualifier: string;
    Name     : string;
  end;

function IsWordChar(AChar: Char): Boolean;
begin
  Result:= CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

/// <summary>2.5 APP2REGEX25: the identifier chains of AText whose last word, or a word after a dot of the chain, is a
/// key of ANames (lower case) -- exactly what the former alternation regex
/// (?<![\w\.])(?:(?<q>[A-Za-z_][\w\.]*)\.)?(?<n>a|b|..)\b matched, without building a regex from the name
/// list: with thousands of names that pattern passed PCRE's 64 KB limit ("regular expression is too large") and the
/// whole project check was skipped.</summary>
/// <param name="AText">Masked program source.</param>
/// <param name="ANames">Lower-case names to find; never nil.</param>
/// <returns>One hit per chain, in source order; the qualifier is the longest chain prefix that leaves a name (greedy, as the regex was).</returns>
/// <remarks>A chain is a maximal run of word characters and dots whose previous character is neither; the regex
/// consumed the whole rest of a chain after a hit, so one hit per chain at most.</remarks>
function FindNameHits(const AText: string; const ANames: TDictionary<string, Boolean>): TArray<TApp2NameHit>;
var
  I, J, K, L, Last, Dot: Integer;
  Hit: TApp2NameHit;
  Hits: TList<TApp2NameHit>;
begin
  Hits:= TList<TApp2NameHit>.Create;
  try
    L:= Length(AText);
    I:= 1;
    while I <= L do
    begin
      if not (IsWordChar(AText[I]) or (AText[I] = '.')) then
      begin
        Inc(I);
        Continue;
      end;
      J:= I;
      while (J <= L) and (IsWordChar(AText[J]) or (AText[J] = '.')) do Inc(J);
      Last:= J - 1;  { the chain is AText[I..Last] }
      Hit.Length:= 0;
      { qualified: longest qualifier first, as the greedy group backtracked }
      if CharInSet(AText[I], ['A'..'Z', 'a'..'z', '_']) then
        for Dot:= Last downto I + 1 do
          if AText[Dot] = '.' then
          begin
            K:= Dot + 1;
            while (K <= Last) and IsWordChar(AText[K]) do Inc(K);
            if (K > Dot + 1) and ANames.ContainsKey(LowerCase(Copy(AText, Dot + 1, K - Dot - 1))) then
            begin
              Hit.Index:= I - 1;
              Hit.Length:= K - I;
              Hit.Qualifier:= Copy(AText, I, Dot - I);
              Hit.Name:= Copy(AText, Dot + 1, K - Dot - 1);
              Break;
            end;
          end;
      if Hit.Length = 0 then
      begin
        K:= I;
        while (K <= Last) and IsWordChar(AText[K]) do Inc(K);
        if (K > I) and ANames.ContainsKey(LowerCase(Copy(AText, I, K - I))) then
        begin
          Hit.Index:= I - 1;
          Hit.Length:= K - I;
          Hit.Qualifier:= '';
          Hit.Name:= Copy(AText, I, K - I);
        end;
      end;
      if Hit.Length > 0 then Hits.Add(Hit);
      I:= J;
    end;
    Result:= Hits.ToArray;
  finally
    Hits.Free;
  end;
end;

procedure CheckProgram(const AProgPath: string; const AProgram: TAppSrc; const AUnits: TDictionary<string, TApp2File>;
  AAcc: TList<TLintFinding>);
var
  Closure: TList<string>;
  Dialogs: TDictionary<string, string>;
  Own: TList<string>;
  Names: TDictionary<string, Boolean>;
  R: TAppRoutine;
  M: TApp2NameHit;
  Key, Qualifier, DeclUnit: string;
  F: TLintFinding;
begin
  Closure:= ClosureOf(AProgram, AUnits);
  Dialogs:= DialogRoutines(Closure, AUnits);
  Own:= TList<string>.Create;
  Names:= TDictionary<string, Boolean>.Create;
  try
    for R in AProgram.Routines do Own.Add(LowerCase(R.Name));
    for Key in Dialogs.Keys do
      if not Own.Contains(Key) then Names.AddOrSetValue(Key, True);
    if Names.Count = 0 then Exit;
    for M in FindNameHits(AProgram.Masked, Names) do
    begin
      Key:= LowerCase(M.Name);
      Qualifier:= LowerCase(M.Qualifier);
      DeclUnit:= Dialogs[Key];
      if (Qualifier <> '') and (Qualifier <> DeclUnit) then Continue;
      if IsDeclarationAt(AProgram.Masked, M.Index) then Continue;
      F:= Default(TLintFinding);
      F.RuleId   := APP2_RULE_UI_CALL;
      F.FilePath := AProgPath;
      F.StartLine:= AProgram.LineOf(M.Index + 1);
      F.StartCol := AProgram.ColOf(M.Index + 1);
      F.EndLine  := AProgram.LineOf(M.Index + M.Length + 1);
      F.EndCol   := AProgram.ColOf(M.Index + M.Length + 1);
      F.Severity := 'warning';
      F.Message  := 'Call to ' + M.Name + ' (unit ' + DeclUnit + ') shows a dialog in a console program -- ' +
        'there is no desktop to show it on, so the call blocks forever or fails.';
      AAcc.Add(F);
    end;
  finally
    Names.Free;
    Own.Free;
    Dialogs.Free;
    Closure.Free;
  end;
end;

function ShortQName(const AQName: string): string;
var
  Parts: TArray<string>;
begin
  Parts:= AQName.Split(['.']);
  Result:= if Length(Parts) >= 2 then Parts[High(Parts) - 1] + '.' + Parts[High(Parts)] else AQName;
end;

function AnyLineIn(const ALines: TArray<Integer>; AFirst, ALast: Integer): Boolean; forward;

{ 1.68 LINTPERF3: 1-based lines of ALines that hold a dialog call outside a // comment, read once per
  file with one compiled ARe. The per-routine test below compiled DIALOG_RE once per body LINE
  (TRegEx.IsMatch class form) -- on ORM3 SERVER most of the v151 project phase. }
function DialogLinesOf(ACache: TDictionary<string, TArray<Integer>>; const APath: string;
  const ALines: TArray<string>; const ARe: TRegEx): TArray<Integer>;
var
  I: Integer;
begin
  if ACache.TryGetValue(APath, Result) then Exit;
  Result:= nil;
  for I:= 0 to High(ALines) do
    if not Trim(ALines[I]).StartsWith('//') and ARe.IsMatch(ALines[I]) then Result:= Result + [I + 1];
  ACache.Add(APath, Result);
end;

{ True when the routine's body (ImplStartLine..ImplEndLine) holds a dialog call outside a // comment.
  ADialogLines: DialogLinesOf the same file's ALines. }
function BodyShowsDialog(const ALines: TArray<string>; const ADialogLines: TArray<Integer>; const ASym: TSymbol): Boolean;
begin
  Result:= False;
  if (ALines = nil) or (ASym.ImplStartLine <= 0) or (ASym.ImplEndLine > Length(ALines)) then Exit;
  Result:= AnyLineIn(ADialogLines, ASym.ImplStartLine, ASym.ImplEndLine);
end;

function SourceLinesOf(ACache: TDictionary<string, TArray<string>>; const APath: string): TArray<string>;
begin
  if not ACache.TryGetValue(APath, Result) then
  begin
    try
      Result:= ReadSourceFileLines(APath);
    except  // dl:ok bare-except@8ac3 -- REVIEWED 2026-11-27 v156 G62R: one unreadable source file must cost its own findings, never abort the lint run
      Result:= nil;
    end;
    ACache.Add(APath, Result);
  end;
end;

function IsServiceMethod(AServices: TDictionary<string, Boolean>; const ASym: TSymbol): Boolean;
var
  Parts: TArray<string>;
begin
  Parts:= ASym.QualifiedName.Split(['.']);
  Result:= (Length(Parts) >= UNIT_CLASS_METHOD_PARTS) and AServices.ContainsKey(LowerCase(Parts[High(Parts) - 1]));
end;

{ 1.67 IB-D: 1-based lines of APath holding a dialog call outside comments and strings; read once per file. }
function MaskedDialogLines(ACache: TDictionary<string, TArray<Integer>>; const APath: string): TArray<Integer>;
var
  Text: string;
  Src: TAppSrc;
  M: TMatch;
begin
  if ACache.TryGetValue(APath, Result) then Exit;
  Result:= nil;
  Text:= ReadAppSource(APath);
  if Text <> '' then
  begin
    Src:= TAppSrc.Create(Text);
    try
      for M in TRegEx.Matches(Src.Masked, DIALOG_RE, [roIgnoreCase]) do Result:= Result + [Src.LineOf(M.Index + 1)];
    finally
      Src.Free;
    end;
  end;
  ACache.Add(APath, Result);
end;

function AnyLineIn(const ALines: TArray<Integer>; AFirst, ALast: Integer): Boolean;
var
  N: Integer;
begin
  Result:= False;
  for N in ALines do
    if InRange(N, AFirst, ALast) then Exit(True);
end;

{ Every routine that shows a dialog in its body or carries a ui_affinity, in GetAllSymbolFacts order. Caller frees.
  The host's text test (BodyShowsDialog) decides membership; 1.67 IB-D marks Real by the masked text. }
function CollectSeeds(const AStore: ISymbolStore; ALines: TDictionary<string, TArray<string>>): TList<TApp2Seed>;
var
  SF: TSymbolFacts;
  U: TSymbol;
  Seed: TApp2Seed;
  Path: string;
  Masked, Plain: TDictionary<string, TArray<Integer>>;
  Paths: TDictionary<Int64, string>;
  Re: TRegEx;
  Src: TArray<string>;
begin
  Result:= TList<TApp2Seed>.Create;
  Masked:= TDictionary<string, TArray<Integer>>.Create;
  Plain:= TDictionary<string, TArray<Integer>>.Create;
  Paths:= TDictionary<Int64, string>.Create;
  Re:= TRegEx.Create(DIALOG_RE, [roIgnoreCase]);
  try
    for SF in AStore.GetAllSymbolFacts do
    begin
      U:= AStore.GetSymbolById(SF.SymbolId);
      if U.Id = 0 then Continue;
      Seed.Real:= True;
      if SF.UiAffinity <> '' then Seed.Why:= WHY_UI + SF.UiAffinity
      else
      begin
        if not Paths.TryGetValue(U.FileId, Path) then
        begin
          Path:= AStore.GetFilePath(U.FileId);
          Paths.Add(U.FileId, Path);
        end;
        Src:= SourceLinesOf(ALines, Path);
        if not BodyShowsDialog(Src, DialogLinesOf(Plain, Path, Src, Re), U) then Continue;
        Seed.Why:= WHY_DIALOG;
        Seed.Real:= AnyLineIn(MaskedDialogLines(Masked, Path), U.ImplStartLine, U.ImplEndLine);
      end;
      Seed.SymId:= U.Id;
      Seed.QName:= U.QualifiedName;
      Result.Add(Seed);
    end;
  finally
    Paths.Free;
    Plain.Free;
    Masked.Free;
  end;
end;

{ G-62: walks the resolved call edges back from every dialog routine to a console program's main block
  (caller id 0 in a program file) or to a method of a TService descendant; one finding per call site. }
procedure FollowMethods(const AStore: ISymbolStore; AServices: TDictionary<string, Boolean>; AProgramPaths: TList<string>;
  ASeeds: TList<TApp2Seed>; AAcc: TList<TLintFinding>);
type
  TStep = record
    SymId: Int64;
    Chain: string;
  end;
var
  Emitted, Reported: TDictionary<string, Boolean>;
  Visited: TDictionary<Int64, Boolean>;
  Frontier, Next: TList<TStep>;
  Seed: TApp2Seed;
  Caller: TSymbol;
  Step, First: TStep;
  C: TResolvedCaller;
  F: TLintFinding;
  Hop: Integer;
  Key, Where: string;
begin
  if (AServices.Count = 0) and (AProgramPaths.Count = 0) then Exit;
  Emitted:= TDictionary<string, Boolean>.Create;
  Reported:= TDictionary<string, Boolean>.Create;
  Visited:= TDictionary<Int64, Boolean>.Create;
  Frontier:= TList<TStep>.Create;
  Next:= TList<TStep>.Create;
  try
    for F in AAcc do Reported.AddOrSetValue(LowerCase(F.FilePath) + '|' + IntToStr(F.StartLine), True);
    for Seed in ASeeds do
    begin
      if not Seed.Real then Continue;  // 1.67 TAILS167: a dialog name only in comment / string text is no dialog call
      Visited.Clear;
      Visited.Add(Seed.SymId, True);
      Frontier.Clear;
      First.SymId:= Seed.SymId;
      First.Chain:= ShortQName(Seed.QName);
      Frontier.Add(First);
      for Hop:= 1 to MAX_HOPS do
      begin
        Next.Clear;
        for Step in Frontier do
          for C in ResolvedCallsOnly(AStore.FindResolvedCallers(Step.SymId)) do
          begin
            if (C.Mode <> '') or (C.Confidence <> CONF_CERTAIN) or (C.FullPath = '') or (C.CallSiteLine <= 0) then Continue;
            if C.EnclosingSymbolId = 0 then
            begin
              if not AProgramPaths.Contains(LowerCase(C.FullPath)) then Continue;
              Where:= WHERE_CONSOLE;
              Caller:= Default(TSymbol);
            end
            else
            begin
              if Visited.ContainsKey(C.EnclosingSymbolId) then Continue;
              Caller:= AStore.GetSymbolById(C.EnclosingSymbolId);
              if Caller.Id = 0 then Continue;
              if not IsServiceMethod(AServices, Caller) then
              begin
                Visited.Add(C.EnclosingSymbolId, True);
                First.SymId:= Caller.Id;
                First.Chain:= ShortQName(Caller.QualifiedName) + CHAIN_ARROW + Step.Chain;
                Next.Add(First);
                Continue;
              end;
              Where:= WHERE_SERVICE_METHOD;
            end;
            Key:= LowerCase(C.FullPath) + '|' + IntToStr(C.CallSiteLine);
            if Reported.ContainsKey(Key) or Emitted.ContainsKey(Key) then Continue;
            Emitted.Add(Key, True);
            F:= Default(TLintFinding);
            F.RuleId   := APP2_RULE_UI_CALL;
            F.FilePath := C.FullPath;
            F.StartLine:= C.CallSiteLine;
            F.EndLine  := C.CallSiteLine;
            F.StartCol := 1;
            F.EndCol   := 1;
            F.Severity := 'warning';
            F.Message  := 'Call chain ' + (if Caller.Id = 0 then '' else ShortQName(Caller.QualifiedName) + CHAIN_ARROW) + Step.Chain +
              ' reaches a routine that ' + Seed.Why + ' ' + Where + NO_DESKTOP;
            AAcc.Add(F);
          end;
        if Next.Count = 0 then Break;
        Frontier.Clear;
        Frontier.AddRange(Next);
      end;
    end;
  finally
    Next.Free;
    Frontier.Free;
    Visited.Free;
    Reported.Free;
    Emitted.Free;
  end;
end;

{ 1.67 IB-D: True when the program's uses clause names Vcl.SvcMgr (or SvcMgr) -- a Windows service program. }
function IsServiceProgram(const ASrc: TAppSrc): Boolean;
var
  Used: TList<string>;
  Name: string;
begin
  Result:= False;
  Used:= TList<string>.Create;
  try
    UsesOf(ASrc, Used);
    for Name in SVCMGR_UNITS do
      if Used.Contains(Name) then Exit(True);
  finally
    Used.Free;
  end;
end;

{ 1.67 IB-D: lines of the first section keyword (initialization or finalization) and of finalization; 0 = none. }
procedure SectionLines(const ASrc: TAppSrc; out AFirst, AFin: Integer);
var
  M: TMatch;
begin
  AFirst:= 0;
  AFin:= 0;
  for M in TRegEx.Matches(ASrc.Masked, SECTION_RE, [roIgnoreCase]) do
  begin
    if AFirst = 0 then AFirst:= ASrc.LineOf(M.Index + 1);
    if (AFin = 0) and SameText(M.Value, KW_FINALIZATION) then AFin:= ASrc.LineOf(M.Index + 1);
  end;
end;

function IndexOfInit(AInits: TList<TApp2InitUnit>; const APath: string): Integer;
var
  I: Integer;
begin
  for I:= 0 to AInits.Count - 1 do
    if SameText(AInits[I].Path, APath) then Exit(I);
  Result:= -1;
end;

{ 1.67 IB-D: appends every unit of AProgram's uses closure that has an initialization / finalization section. }
procedure AddInitUnits(const AProgram: TAppSrc; const AUnits: TDictionary<string, TApp2File>; const ARuns: string;
  AInits: TList<TApp2InitUnit>);
var
  Closure: TList<string>;
  Name: string;
  U: TApp2File;
  Init: TApp2InitUnit;
begin
  Closure:= ClosureOf(AProgram, AUnits);
  try
    for Name in Closure do
    begin
      if not AUnits.TryGetValue(Name, U) or (IndexOfInit(AInits, U.Path) >= 0) then Continue;
      Init:= Default(TApp2InitUnit);
      SectionLines(U.Src, Init.InitLine, Init.FinLine);
      if Init.InitLine = 0 then Continue;
      Init.Path:= U.Path;
      Init.Name:= TPath.GetFileNameWithoutExtension(U.Path);
      Init.Src := U.Src;
      Init.Runs:= ARuns;
      AInits.Add(Init);
    end;
  finally
    Closure.Free;
  end;
end;

function SectionWhere(const AInit: TApp2InitUnit; AFinalization: Boolean): string;
begin
  Result:= 'in the ' + (if AFinalization then KW_FINALIZATION else 'initialization') +
    ' section of unit ' + AInit.Name + ', which runs in ' + AInit.Runs;
end;

{ 1.67 IB-D: True when the call site is an `inherited` call -- a static call of the base, never a dispatch to an override. }
function IsInheritedCall(const ALines: TArray<string>; const ACaller: TResolvedCaller): Boolean;
var
  Line: string;
begin
  Result:= False;
  if (ACaller.CallSiteLine < 1) or (ACaller.CallSiteLine > Length(ALines)) then Exit;
  Line:= ALines[ACaller.CallSiteLine - 1];
  if ACaller.CallSiteCol <= 1 then Exit(TRegEx.IsMatch(Line, '\b' + KW_INHERITED + '\b', [roIgnoreCase]));
  Result:= TRegEx.IsMatch(Copy(Line, 1, ACaller.CallSiteCol - 1), INHERITED_TAIL_RE, [roIgnoreCase]) or
    Copy(Line, ACaller.CallSiteCol, MaxInt).StartsWith(KW_INHERITED, True);
end;

{ 2.3 UIREACH23: the simple name of the class, record or interface that declares the routine AId; '' when it has none. }
function OwnerClassOf(const AStore: ISymbolStore; AId: Int64): string;
var
  S: TSymbol;
begin
  Result:= '';
  S:= AStore.GetSymbolById(AId);
  if (S.Id = 0) or (S.ParentId = 0) then Exit;
  S:= AStore.GetSymbolById(S.ParentId);
  if (S.Id <> 0) and (S.Kind in [skClass, skRecord, skInterface]) then Result:= S.Name;
end;

{ 2.3 UIREACH23: True when AClass is AAncestor or one of its transitive descendants. ACache: lower-case ancestor
  name -> its descendant names, filled on first use. }
function InFamily(const AStore: ISymbolStore; ACache: TDictionary<string, TArray<string>>;
  const AClass, AAncestor: string): Boolean;
var
  Names: TArray<string>;
  N: string;
begin
  if SameText(AClass, AAncestor) then Exit(True);
  if not ACache.TryGetValue(LowerCase(AAncestor), Names) then
  begin
    Names:= AStore.FindDescendantNames(AAncestor);
    ACache.Add(LowerCase(AAncestor), Names);
  end;
  for N in Names do
    if SameText(N, AClass) then Exit(True);
  Result:= False;
end;

{ 2.3 UIREACH23: the class a constructor call site builds, read from its source line -- 'TFoo' for `TFoo.Create(..)`;
  AInherited = True (and '') for an `inherited` call, which builds the enclosing constructor's class or a descendant;
  '' when the line names no class identifier at the site. }
function ConstructedClassAt(const ALines: TArray<string>; const ACaller: TResolvedCaller; const ACtorName: string;
  out AInherited: Boolean): string;
var
  Line: string;
  M: TMatch;
  Col: Integer;
begin
  Result:= '';
  AInherited:= IsInheritedCall(ALines, ACaller);
  if AInherited or (ACaller.CallSiteLine < 1) or (ACaller.CallSiteLine > Length(ALines)) then Exit;
  Line:= ALines[ACaller.CallSiteLine - 1];
  Col:= ACaller.CallSiteCol - 1;  // 0-based like TMatch.Index - 1
  for M in TRegEx.Matches(Line, '\b[A-Za-z_]\w*\s*\.\s*' + TRegEx.Escape(ACtorName) + '\b', [roIgnoreCase]) do
    if (Col < 0) or ((M.Index - 1 <= Col) and (Col < M.Index - 1 + M.Length)) then
      Exit(Trim(Copy(M.Value, 1, Pos('.', M.Value) - 1)));
end;

{ 2.3 UIREACH23: False when the constructor call site C cannot build an object of class ANeed (the walk must not
  follow it); otherwise ANewNeed is the class still required above the site ('' when the site builds an ANeed). }
function CtorSiteCanBuild(const AStore: ISymbolStore; AFamilies: TDictionary<string, TArray<string>>;
  const ALines: TArray<string>; const C: TResolvedCaller; const ACtorName, ANeed: string; out ANewNeed: string): Boolean;
var
  Built: string;
  Inh: Boolean;
begin
  ANewNeed:= ANeed;
  Built:= ConstructedClassAt(ALines, C, ACtorName, Inh);
  if Inh and (C.EnclosingSymbolId <> 0) then Built:= OwnerClassOf(AStore, C.EnclosingSymbolId);
  if (Built = '') or (Length(AStore.FindSymbolsByNameOfKinds(Built, [skClass])) = 0) then Exit(True);
  if InFamily(AStore, AFamilies, Built, ANeed) then
  begin
    ANewNeed:= '';
    Exit(True);
  end;
  Result:= Inh and InFamily(AStore, AFamilies, ANeed, Built);
end;

function DispatchNote(const AChain: string): string;
begin
  Result:= if AChain.Contains(DISPATCH_ARROW) then
    ' (' + Trim(DISPATCH_ARROW) + ' is an interface or virtual dispatch: the dialog runs when the object is of that class)'
  else '';
end;

{ 1.67 IB-D (INBOX-151 #1): reports, under APP2_RULE_UI_REACH, (1) a dialog shown directly in the initialization /
  finalization section of a unit an entry program uses, and (2) every call site at an entry point -- a program
  main block in AEntries.Programs, a method of a TService descendant, the initialization / finalization section symbol of a
  unit in AEntries.Inits -- from which a seed is reached
  backwards over certain call edges and certain dispatch_edges (implementor / overrider -> base). ONE breadth-first
  walk for all seeds with one visited set: every routine is expanded once (twice at most: as a dispatch base, then
  reached directly), so there is no hop cap and the cost is linear in the reached call graph. ASkip: sites another
  rule already reported in this run. AStore / ASeeds nil = part (1) only.
  2.3 UIREACH23 (FP-20): crossing a dispatch link from an override of class X records X as the class the object must
  have. A constructor call of such a step is followed only when it can build an X: `TFoo.Create` when TFoo is X or a
  descendant (the constraint is then met), `inherited Create` in a constructor of TFoo when TFoo is X, a descendant
  or an ancestor of X; a site that names no class keeps the constraint. So `TQuiet.Create` -> TThread.Create ->
  ThreadProc -> TThread.Execute => TUi.Execute is not a path. The visited set is per (routine, required class). }
procedure WalkReach(const AStore: ISymbolStore; const AEntries: TApp2Entries; ASeeds: TList<TApp2Seed>;
  ALines: TDictionary<string, TArray<string>>; ASkip: TDictionary<string, Boolean>; AAcc: TList<TLintFinding>);
type
  TReachStep = record
    SymId   : Int64;
    Chain   : string;
    Why     : string;
    Dispatch: Boolean;  // reached only as the base of a dispatch link: an `inherited` call of it leads nowhere
    Need    : string;   // 2.3 UIREACH23: the class the object must have since the last dispatch link; '' = any
  end;
var
  Visited: TDictionary<string, Boolean>;  // "symbol id|need" -> reached directly (False: only as a dispatch base)
  Queue: TQueue<TReachStep>;
  Emitted: TDictionary<string, Boolean>;
  Families: TDictionary<string, TArray<string>>;
  Init: TApp2InitUnit;
  Seed: TApp2Seed;
  Step: TReachStep;
  L: TDispatchLink;
  C: TResolvedCaller;
  Caller: TSymbol;
  M: TMatch;
  Direct, IsCtor: Boolean;
  Idx, Line: Integer;
  Where, Prefix, Need, CtorName: string;

  function VisitKey(AId: Int64; const ANeed: string): string;
  begin
    Result:= IntToStr(AId) + '|' + LowerCase(ANeed);
  end;

  procedure Push(AId: Int64; const AChain, AWhy: string; ADispatch: Boolean; const ANeed: string);
  var
    Was: Boolean;
    S: TReachStep;
  begin
    if Visited.TryGetValue(VisitKey(AId, ANeed), Was) and (Was or ADispatch) then Exit;
    Visited.AddOrSetValue(VisitKey(AId, ANeed), not ADispatch);
    S.SymId   := AId;
    S.Chain   := AChain;
    S.Why     := AWhy;
    S.Dispatch:= ADispatch;
    S.Need    := ANeed;
    Queue.Enqueue(S);
  end;

  procedure Report(const APath: string; ALine, ACol: Integer; const AMsg: string);
  var
    Key: string;
    F: TLintFinding;
  begin
    Key:= LowerCase(APath) + '|' + IntToStr(ALine);
    if ASkip.ContainsKey(Key) or Emitted.ContainsKey(Key) then Exit;
    Emitted.Add(Key, True);
    F:= Default(TLintFinding);
    F.RuleId   := APP2_RULE_UI_REACH;
    F.FilePath := APath;
    F.StartLine:= ALine;
    F.EndLine  := ALine;
    F.StartCol := Max(1, ACol);
    F.EndCol   := F.StartCol;
    F.Severity := 'warning';
    F.Message  := AMsg;
    AAcc.Add(F);
  end;

begin
  Emitted:= TDictionary<string, Boolean>.Create;
  Visited:= TDictionary<string, Boolean>.Create;
  Queue:= TQueue<TReachStep>.Create;
  Families:= TDictionary<string, TArray<string>>.Create;
  try
    for Init in AEntries.Inits do
      for M in TRegEx.Matches(Init.Src.Masked, DIALOG_RE, [roIgnoreCase]) do
      begin
        Line:= Init.Src.LineOf(M.Index + 1);
        if Line >= Init.InitLine then
          Report(Init.Path, Line, Init.Src.ColOf(M.Index + 1), 'A dialog is shown ' +
            SectionWhere(Init, (Init.FinLine > 0) and (Line >= Init.FinLine)) + NO_DESKTOP);
      end;
    if (AStore = nil) or (ASeeds = nil) or ((AEntries.Services.Count = 0) and (AEntries.Programs.Count = 0)) then Exit;
    for Seed in ASeeds do
      if Seed.Real then Push(Seed.SymId, ShortQName(Seed.QName), Seed.Why, False, '');
    while Queue.Count > 0 do
    begin
      Step:= Queue.Dequeue;
      Need:= Step.Need;
      for L in AStore.FindDispatchLinks(Step.SymId, True) do
        if L.Confidence = CONF_CERTAIN then
        begin
          if Need = '' then Need:= OwnerClassOf(AStore, Step.SymId);
          Push(L.OtherId, ShortQName(L.OtherQName) + DISPATCH_ARROW + Step.Chain, Step.Why, True, Need);
        end;
      IsCtor:= False;
      CtorName:= '';
      if Step.Need <> '' then
      begin
        Caller:= AStore.GetSymbolById(Step.SymId);
        IsCtor:= Caller.Kind = skConstructor;
        CtorName:= Caller.Name;
      end;
      for C in AStore.FindResolvedCallers(Step.SymId) do
      begin
        if (C.Mode <> '') or (C.Confidence <> CONF_CERTAIN) or (C.FullPath = '') or (C.CallSiteLine <= 0) then Continue;
        if Step.Dispatch and IsInheritedCall(SourceLinesOf(ALines, C.FullPath), C) then Continue;
        Need:= Step.Need;
        // 2.3 UIREACH23: follow a constructor call only when it can build an object of the required class
        if IsCtor and not CtorSiteCanBuild(AStore, Families, SourceLinesOf(ALines, C.FullPath), C, CtorName, Step.Need, Need) then
          Continue;
        Prefix:= '';
        if C.EnclosingSymbolId = 0 then
        begin
          if not AEntries.Programs.TryGetValue(LowerCase(C.FullPath), Where) then Continue;
        end
        else
        begin
          if Visited.TryGetValue(VisitKey(C.EnclosingSymbolId, Need), Direct) and Direct then Continue;
          Caller:= AStore.GetSymbolById(C.EnclosingSymbolId);
          if Caller.Id = 0 then Continue;
          if Caller.Kind in [skInitialization, skFinalization] then
          begin
            // the section symbol of a unit: an entry when an entry program uses that unit
            Idx:= IndexOfInit(AEntries.Inits, C.FullPath);
            if Idx < 0 then Continue;
            Where:= SectionWhere(AEntries.Inits[Idx], Caller.Kind = skFinalization);
          end
          else if not IsServiceMethod(AEntries.Services, Caller) then
          begin
            Push(Caller.Id, ShortQName(Caller.QualifiedName) + CHAIN_ARROW + Step.Chain, Step.Why, False, Need);
            Continue;
          end
          else
          begin
            Where:= WHERE_SERVICE_METHOD;
            Prefix:= ShortQName(Caller.QualifiedName) + CHAIN_ARROW;
          end;
        end;
        Report(C.FullPath, C.CallSiteLine, C.CallSiteCol, 'Call chain ' + Prefix + Step.Chain + ' reaches a routine that ' +
          Step.Why + ' ' + Where + DispatchNote(Step.Chain) + NO_DESKTOP);
      end;
    end;
  finally
    Families.Free;
    Queue.Free;
    Visited.Free;
    Emitted.Free;
  end;
end;

class function TApp2CrossUnit.Run(const AFilePaths: TArray<string>; const AProjectPath: string;
  const AProgramHasConsole: TProgramConsoleProbe; const AStore: ISymbolStore; AHost, AReach: Boolean): TArray<TLintFinding>;
var
  Units: TDictionary<string, TApp2File>;
  ProgramPaths: TList<string>;
  Programs, SvcPrograms: TList<TApp2File>;
  Acc: TList<TLintFinding>;
  Services, Skip: TDictionary<string, Boolean>;
  Entries: TApp2Entries;
  Lines: TDictionary<string, TArray<string>>;
  Seeds: TList<TApp2Seed>;
  P, Text, ProjBase, Name: string;
  Item, Prev: TApp2File;
  F: TLintFinding;
  Mine: Boolean;
begin
  Result:= nil;
  if not (AHost or AReach) then Exit;
  ProjBase:= if AProjectPath = '' then '' else UnitOf(AProjectPath);
  Seeds:= nil;
  Units:= TDictionary<string, TApp2File>.Create;
  Programs:= TList<TApp2File>.Create;
  SvcPrograms:= TList<TApp2File>.Create;
  Acc:= TList<TLintFinding>.Create;
  ProgramPaths:= TList<string>.Create;
  Services:= TDictionary<string, Boolean>.Create;
  Skip:= TDictionary<string, Boolean>.Create;
  Entries.Services:= Services;
  Entries.Programs:= TDictionary<string, string>.Create;
  Entries.Inits:= TList<TApp2InitUnit>.Create;
  Lines:= TDictionary<string, TArray<string>>.Create;
  try
    try
      for P in AFilePaths do
      begin
        if not (SameText(ExtractFileExt(P), '.pas') or SameText(ExtractFileExt(P), '.dpr')) then Continue;
        Text:= ReadAppSource(P);
        if Text = '' then Continue;
        Item.Path:= P;
        Item.Src := TAppSrc.Create(Text);
        Mine:= (ProjBase = '') or (UnitOf(P) = ProjBase);
        if not SameText(ExtractFileExt(P), '.dpr') then
        begin
          // L4-PRODSMALL-167 T3-03: a second file of the same unit name replaces the first; free the replaced source
          if Units.TryGetValue(UnitOf(P), Prev) then Prev.Src.Free;
          Units.AddOrSetValue(UnitOf(P), Item);
        end
        // 1.54.1 INT: the writeln-in-gui-app decision (directives, not raw text; DCC_ConsoleTarget via the probe)
        else if Mine and (ProgramSrcHasConsole(Item.Src, '', '', '') or
          (Assigned(AProgramHasConsole) and AProgramHasConsole())) then
          Programs.Add(Item)
        // 1.67 IB-D: a non-console program that uses SvcMgr is a service program, an entry of the reachability walk
        else if Mine and AReach and IsServiceProgram(Item.Src) then
          SvcPrograms.Add(Item)
        else
          Item.Src.Free;
      end;
      if AHost then
        for Item in Programs do CheckProgram(Item.Path, Item.Src, Units, Acc);
      for Item in Programs do ProgramPaths.Add(LowerCase(Item.Path));
      if AStore <> nil then
      begin
        for Name in AStore.FindDescendantNames(SERVICE_BASE) do Services.AddOrSetValue(LowerCase(Name), True);
        Services.Remove(LowerCase(SERVICE_BASE));
        if (Services.Count > 0) or (Programs.Count > 0) or (SvcPrograms.Count > 0) then Seeds:= CollectSeeds(AStore, Lines);
        if AHost and (Seeds <> nil) then FollowMethods(AStore, Services, ProgramPaths, Seeds, Acc);
      end;
      if AReach then
      begin
        if AHost then
          for F in Acc do Skip.AddOrSetValue(LowerCase(F.FilePath) + '|' + IntToStr(F.StartLine), True);
        for Item in Programs do Entries.Programs.AddOrSetValue(LowerCase(Item.Path), WHERE_CONSOLE);
        for Item in SvcPrograms do Entries.Programs.AddOrSetValue(LowerCase(Item.Path), WHERE_SERVICE_MAIN);
        for Item in Programs do AddInitUnits(Item.Src, Units, RUNS_CONSOLE, Entries.Inits);
        for Item in SvcPrograms do AddInitUnits(Item.Src, Units, RUNS_SERVICE, Entries.Inits);
        WalkReach(AStore, Entries, Seeds, Lines, Skip, Acc);
      end;
      Result:= Acc.ToArray;
    finally
      for Item in Programs do Item.Src.Free;
      for Item in SvcPrograms do Item.Src.Free;
      for Item in Units.Values do Item.Src.Free;
    end;
  finally
    Seeds.Free;
    Lines.Free;
    Entries.Inits.Free;
    Entries.Programs.Free;
    Skip.Free;
    Services.Free;
    ProgramPaths.Free;
    Acc.Free;
    SvcPrograms.Free;
    Programs.Free;
    Units.Free;
  end;
end;

end.
