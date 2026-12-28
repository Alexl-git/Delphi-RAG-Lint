unit DRagLint.V152.APP2.Support;

{ Wave v152 lane APP2 -- helpers of DRagLint.V152.APP2 (private to the lane).
  O01: ui-call-in-console-or-service across units. The v151 per-file rule sees a dialog call only
  when it is written in a console program's main block or in a service method; this pass follows the
  index call graph from those entry points into the routines that show a dialog.
  2.5 UICALLREACH25 (owner ruling 2026-12-23): the host rule fires only when the walk PROVES the path
  (certain call / dispatch edges only, fail-closed); the source-text pass that matched routine names in
  the uses closure is gone. }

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
  /// 2.5 UICALLREACH25 (owner ruling 2026-12-23): the host rule reports a call site only when the index proves
  /// that a VCL UI call (ShowMessage, MessageDlg, InputBox / InputQuery, Application.MessageBox, TDialogService,
  /// X.ShowModal) is reachable from (a) the main block of a console program or (b) a method of a TService
  /// descendant. ONE backward walk over the certain call edges from every routine whose body makes such a call
  /// (code, not comment or string text), with a visited set for the whole run (no hop cap), which also crosses
  /// interface and virtual dispatch (a certain dispatch_edges row from the implementing or overriding method to its
  /// base; an `inherited` call of the base is not such a path). An unresolved or uncertain edge never counts
  /// (fail-closed), so a shared GUI unit a console program uses only through such edges, or not at all, stays
  /// silent. The message names the entry point and one call path ending in the UI call
  /// (UiProg -> UAsk.Ask -> ShowMessage). Before 2.5 a source-text pass matched routine names in the uses closure
  /// and an 8-hop walk also started from ui_affinity facts; both reported paths no edge proves (FPJUDGE25 0/4).
  /// The OFF-by-default rule ui-call-reachable-in-console-or-service runs the same walk with more entry points:
  /// a service program's main block (a non-console program that uses SvcMgr), the initialization / finalization
  /// section of a unit an entry program uses (where a dialog shown directly is reported too), and routines that
  /// carry a ui_affinity fact as seeds; it skips the sites the host rule reported in the same run.
  /// Stateless; class methods only.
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
    /// <param name="AStore">The run's index; nil = no walk, so nothing is proven and only the reach rule's direct
    /// dialogs in initialization sections are reported.</param>
    /// <param name="AHost">Run the ui-call-in-console-or-service walk (console main blocks and TService methods).</param>
    /// <param name="AReach">Run the 1.67 ui-call-reachable-in-console-or-service walk; it skips every call site the
    /// host walk reported in this call.</param>
    /// <returns>One warning per entry call site, located in the program file (or, for a service, in the calling
    /// method's file; for an initialization section, in that unit); nil when there is none or neither rule is asked
    /// for.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, DRagLint.V152.APP2.TV152APP2Rules.CheckProject (DRagLint.V152.APP2.pas)</para>
    /// <para>Calls: AProgramHasConsole, DRagLint.Core.Interfaces.ISymbolStore.FindDescendantNames, DRagLint.V151.APP.Support.ProgramSrcHasConsole, DRagLint.V151.APP.Support.ReadAppSource, DRagLint.V151.APP.Support.TAppSrc.Create, DRagLint.V152.APP2.Support.AddInitUnits, DRagLint.V152.APP2.Support.CollectSeeds, DRagLint.V152.APP2.Support.IsServiceProgram, DRagLint.V152.APP2.Support.TApp2Unit.AddPath, DRagLint.V152.APP2.Support.TReachMemo.Create (+18 more)</para>
    /// <para>Returns: nil; Acc.ToArray</para>
    /// <para>Complexity: 25 (cyclomatic, outer body), 106 lines (full implementation)</para>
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
  DRagLint.Lint.InReach,
  System.Math
  , System.IOUtils
  , System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.Core.Encoding  // ReadSourceFileLines
  , DRagLint.V151.APP.Support
  ;

const
  DIALOG_RE =
    '(?<![\w\.])(?:(?:(?:Vcl|FMX)\.)?Dialogs\.)?' +
    '(?:ShowMessage|ShowMessageFmt|ShowMessagePos|MessageDlg|MessageDlgPos|TaskMessageDlg|InputBox|InputQuery)\s*\(' +
    '|\bApplication\s*\.\s*MessageBox\s*\(|\bTDialogService\s*\.\s*\w+\s*\(' +
    '|\b[A-Za-z_]\w*\s*\.\s*ShowModal\b';  // 2.5 UICALLREACH25: a modal form
  DIALOG_UNIT_RE = '\A(?:(?:Vcl|FMX)\.)?Dialogs\.';
  USES_RE    = '\buses\b([^;]*);';
  IDENT_RE   = '[A-Za-z_][\w\.]*';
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
  WHY_UI         = 'UI code that touches ';
  WHERE_CONSOLE  = 'the main block of console program ';
  WHERE_SERVICE_MAIN   = 'the main block of Windows service program ';
  RUNS_CONSOLE   = 'a console program';
  RUNS_SERVICE   = 'a Windows service';
  NO_DESKTOP     = ' -- a console program or a service often runs with nobody at a desktop (service, scheduler, ' +
    'pipe, CI), so the call blocks forever or fails.';

type
  /// <summary>One scanned file of the run.</summary>
  TApp2File = record
    Path: string;
    Src : TAppSrc;
  end;

  /// <summary>A routine the walks start from: it shows a dialog itself or carries a ui_affinity.</summary>
  TApp2Seed = record
    SymId: Int64;
    QName: string;
    Lead : string;   // 2.5: the UI call the path ends in ('ShowMessage', 'Application.MessageBox', 'F.ShowModal')
                     // or WHY_UI + the ui_affinity
    Dialog: Boolean; // 2.5: a dialog call in the body (the host rule's seeds); False = a ui_affinity seed
    Real : Boolean;  // 1.67 IB-D: the dialog call is code (not only comment or string text) or the seed is a ui_affinity fact
  end;

  /// <summary>2.5 UICALLREACH25: one dialog call of a file (masked text: code only).</summary>
  TApp2Hit = record
    Line: Integer;  // 1-based
    Name: string;   // the call as written, unit qualifier and blanks dropped
  end;

  /// <summary>The place of a dialog call in a unit's section.</summary>
  TApp2Place = record
    Line, Col: Integer;
  end;

  /// <summary>1.67 IB-D: a unit whose initialization / finalization section runs in an entry program.</summary>
  TApp2InitUnit = record
    Path    : string;
    Name    : string;   // the unit's file base name
    InitLine: Integer;  // 1-based line of the first section keyword
    FinLine : Integer;  // 1-based line of finalization; 0 when there is none
    Dialogs : TArray<TApp2Place>;  // the dialog calls of its sections, in the order of the text
    Runs    : string;   // RUNS_CONSOLE | RUNS_SERVICE
  end;

  /// <summary>2.11: a unit of the run, read when a program's uses closure first comes to it. Its text is not kept: the
  /// texts of all units of a large library took 2 GB.</summary>
  TApp2Unit = class
  strict private
    FPaths: TArray<string>;
    FRead : Boolean;
    FUsed : TArray<string>;
    FInit : TApp2InitUnit;
    procedure Read;
  public
    { One more file of this unit name. The last one that can be read is the unit. }
    procedure AddPath(const APath: string);
    { The lower-case names of its uses clauses. }
    function Used: TArray<string>;
    { Its sections; InitLine = 0 when it has none. Runs is not set. }
    function Init: TApp2InitUnit;
  end;

  /// <summary>Lower-case unit name to unit.</summary>
  TApp2Units = TObjectDictionary<string, TApp2Unit>;

  /// <summary>1.67 IB-D: the entry points of the reachability walk; the run owns every container.</summary>
  TApp2Entries = record
    Services: TDictionary<string, Boolean>;  // TService descendants, lower case
    Programs: TDictionary<string, string>;   // lower-case program path -> its entry phrase (WHERE_* + program name)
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

{ The units of the run that AProgram uses, directly or not, in the order the walk comes to them. }
function ClosureOf(const AProgram: TAppSrc; const AUnits: TApp2Units): TList<string>;
var
  Todo: TStack<string>;
  Seen: TDictionary<string, Boolean>;
  Name, Used: string;
  Direct: TList<string>;
  U: TApp2Unit;
begin
  Result:= TList<string>.Create;
  Todo:= TStack<string>.Create;
  Seen:= TDictionary<string, Boolean>.Create;
  Direct:= TList<string>.Create;
  try
    UsesOf(AProgram, Direct);
    for Used in Direct do Todo.Push(Used);
    while Todo.Count > 0 do
    begin
      Name:= Todo.Pop;
      if not AUnits.TryGetValue(Name, U) or not Seen.TryAdd(Name, True) then Continue;
      Result.Add(Name);
      for Used in U.Used do Todo.Push(Used);
    end;
  finally
    Direct.Free;
    Seen.Free;
    Todo.Free;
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

type
  { What the search for dialog calls keeps of a file: not its text. }
  TPlainFile = record
    Count: Integer;           // its number of lines
    Lines: TArray<Integer>;   // the 1-based lines with a dialog call outside a // comment
  end;

{ The source lines of APath; nil when it cannot be read. }
function ReadLines(const APath: string): TArray<string>;
begin
  try
    Result:= ReadSourceFileLines(APath);
  except  // dl:ok bare-except@8ac3 -- REVIEWED 2026-11-27 v156 G62R: one unreadable source file must cost its own findings, never abort the lint run
    Result:= nil;
  end;
end;

{ 1.68 LINTPERF3: the lines of a file that hold a dialog call outside a // comment, read once per
  file with one compiled ARe. The per-routine test below compiled DIALOG_RE once per body LINE
  (TRegEx.IsMatch class form) -- on ORM3 SERVER most of the v151 project phase. }
function PlainFileOf(ACache: TDictionary<string, TPlainFile>; const APath: string; const ARe: TRegEx): TPlainFile;
var
  I: Integer;
begin
  if ACache.TryGetValue(APath, Result) then Exit;
  var Lines: TArray<string>:= ReadLines(APath);
  Result.Count:= Length(Lines);
  Result.Lines:= nil;
  for I:= 0 to High(Lines) do
    if (Lines[I].Contains('(') or Lines[I].Contains('.')) and not Trim(Lines[I]).StartsWith('//') and ARe.IsMatch(Lines[I]) then { every dialog call has one of the two }
      Result.Lines:= Result.Lines + [I + 1];
  ACache.Add(APath, Result);
end;

{ True when the routine's body (ImplStartLine..ImplEndLine) holds a dialog call outside a // comment. }
function BodyShowsDialog(const AFile: TPlainFile; const ASym: TSymbol): Boolean;
begin
  Result:= (ASym.ImplStartLine > 0) and (ASym.ImplEndLine <= AFile.Count) and AnyLineIn(AFile.Lines, ASym.ImplStartLine, ASym.ImplEndLine);
end;
function IsServiceMethod(AServices: TDictionary<string, Boolean>; const ASym: TSymbol): Boolean;
var
  Parts: TArray<string>;
begin
  Parts:= ASym.QualifiedName.Split(['.']);
  Result:= (Length(Parts) >= UNIT_CLASS_METHOD_PARTS) and AServices.ContainsKey(LowerCase(Parts[High(Parts) - 1]));
end;

{ 2.5 UICALLREACH25: the call as written in the match AText, for a message -- the trailing "(" and every blank
  dropped, a Vcl.Dialogs. / FMX.Dialogs. / Dialogs. qualifier dropped. }
function DialogCallName(const AText: string): string;
begin
  Result:= TRegEx.Replace(AText, '[\s(]', '');
  Result:= TRegEx.Replace(Result, DIALOG_UNIT_RE, '', [roIgnoreCase]);
end;

{ 1.67 IB-D: the dialog calls of APath outside comments and strings; read once per file. 2.5 UICALLREACH25: with
  the call's name, so a message can end its path in it. }
function MaskedDialogHits(ACache: TDictionary<string, TArray<TApp2Hit>>; const APath: string): TArray<TApp2Hit>;
var
  Text: string;
  Src: TAppSrc;
  M: TMatch;
  H: TApp2Hit;
begin
  if ACache.TryGetValue(APath, Result) then Exit;
  Result:= nil;
  Text:= ReadAppSource(APath);
  if Text <> '' then
  begin
    Src:= TAppSrc.Create(Text);
    try
      for M in TRegEx.Matches(Src.Masked, DIALOG_RE, [roIgnoreCase]) do
      begin
        H.Line:= Src.LineOf(M.Index + 1);
        H.Name:= DialogCallName(M.Value);
        Result:= Result + [H];
      end;
    finally
      Src.Free;
    end;
  end;
  ACache.Add(APath, Result);
end;

{ 2.5 UICALLREACH25: the name of the first hit on lines AFirst..ALast; '' when there is none (no code dialog call). }
function FirstHitIn(const AHits: TArray<TApp2Hit>; AFirst, ALast: Integer): string;
var
  H: TApp2Hit;
begin
  Result:= '';
  for H in AHits do
    if InRange(H.Line, AFirst, ALast) then Exit(H.Name);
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
  The plain text test (BodyShowsDialog) decides membership; 1.67 IB-D marks Real by the masked text. 2.5
  UICALLREACH25: a routine whose code makes a dialog call is a Dialog seed (the host rule's), led by that call,
  even when it also carries a ui_affinity; otherwise a ui_affinity makes it a UI seed (the reach rule's only). }
function CollectSeeds(const AStore: ISymbolStore): TList<TApp2Seed>;
var
  SF: TSymbolFacts;
  U: TSymbol;
  Seed: TApp2Seed;
  Path: string;
  Call: string;
  Masked: TDictionary<string, TArray<TApp2Hit>>;
  Plain: TDictionary<string, TPlainFile>;
  Paths: TDictionary<Int64, string>;
  Re: TRegEx;
  Shows: Boolean;
begin
  Result:= TList<TApp2Seed>.Create;
  Masked:= TDictionary<string, TArray<TApp2Hit>>.Create;
  Plain:= TDictionary<string, TPlainFile>.Create;
  Paths:= TDictionary<Int64, string>.Create;
  Re:= TRegEx.Create(DIALOG_RE, [roIgnoreCase]);
  try
    for SF in AStore.GetAllSymbolFacts do
    begin
      U:= AStore.GetSymbolById(SF.SymbolId);
      if U.Id = 0 then Continue;
      if not Paths.TryGetValue(U.FileId, Path) then
      begin
        Path:= AStore.GetFilePath(U.FileId);
        Paths.Add(U.FileId, Path);
      end;
      Shows:= BodyShowsDialog(PlainFileOf(Plain, Path, Re), U);
      Call:= if Shows then FirstHitIn(MaskedDialogHits(Masked, Path), U.ImplStartLine, U.ImplEndLine) else '';
      if Call <> '' then
      begin
        Seed.Lead:= Call;
        Seed.Dialog:= True;
        Seed.Real:= True;
      end
      else if SF.UiAffinity <> '' then
      begin
        Seed.Lead:= WHY_UI + SF.UiAffinity;
        Seed.Dialog:= False;
        Seed.Real:= True;
      end
      else
        Continue;  // 1.67 TAILS167: a dialog name only in comment / string text is no dialog call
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

procedure TApp2Unit.AddPath(const APath: string);
begin
  FPaths:= FPaths + [APath];
end;

procedure TApp2Unit.Read;
begin
  if FRead then Exit;
  FRead:= True;
  for var I: Integer:= High(FPaths) downto 0 do
  begin
    var Text: string:= ReadAppSource(FPaths[I]);
    if Text = '' then Continue;
    var Names: TList<string>:= TList<string>.Create;
    var Src: TAppSrc:= TAppSrc.Create(Text);
    try
      UsesOf(Src, Names);
      FUsed:= Names.ToArray;
      SectionLines(Src, FInit.InitLine, FInit.FinLine);
      FInit.Path:= FPaths[I];
      FInit.Name:= TPath.GetFileNameWithoutExtension(FPaths[I]);
      if FInit.InitLine > 0 then
        for var M: TMatch in TRegEx.Matches(Src.Masked, DIALOG_RE, [roIgnoreCase]) do
        begin
          var Place: TApp2Place;
          Place.Line:= Src.LineOf(M.Index + 1);
          Place.Col := Src.ColOf(M.Index + 1);
          if Place.Line >= FInit.InitLine then FInit.Dialogs:= FInit.Dialogs + [Place];
        end;
    finally
      Src.Free;
      Names.Free;
    end;
    Exit;
  end;
end;

function TApp2Unit.Used: TArray<string>;
begin
  Read;
  Result:= FUsed;
end;

function TApp2Unit.Init: TApp2InitUnit;
begin
  Read;
  Result:= FInit;
end;

{ 1.67 IB-D: appends every unit of AProgram's uses closure that has an initialization / finalization section. }
procedure AddInitUnits(const AProgram: TAppSrc; const AUnits: TApp2Units; const ARuns: string;
  AInits: TList<TApp2InitUnit>);
var
  Closure: TList<string>;
  Name: string;
  Held: TApp2Unit;
  Init: TApp2InitUnit;
begin
  Closure:= ClosureOf(AProgram, AUnits);
  try
    for Name in Closure do
    begin
      if not AUnits.TryGetValue(Name, Held) then Continue;
      Init:= Held.Init;
      if (Init.InitLine = 0) or (IndexOfInit(AInits, Init.Path) >= 0) then Continue;
      Init.Runs:= ARuns;
      AInits.Add(Init);
    end;
  finally
    Closure.Free;
  end;
end;

function SectionWhere(const AInit: TApp2InitUnit; AFinalization: Boolean): string;
begin
  Result:= 'the ' + (if AFinalization then KW_FINALIZATION else 'initialization') +
    ' section of unit ' + AInit.Name + ', which runs in ' + AInit.Runs;
end;

type
  { What the walk needs of a call: it keeps the calls of every routine that leads to a dialog. }
  TCallPlace = record
    EnclosingSymbolId: Int64;
    FullPath         : string;
    CallSiteLine     : Integer;
    CallSiteCol      : Integer;
  end;

{ 1.67 IB-D: True when the call site is an `inherited` call -- a static call of the base, never a dispatch to an override. }
function IsInheritedCall(const ALines: TArray<string>; const ACaller: TCallPlace): Boolean;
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

{ 2.3 UIREACH23: the class a constructor call site builds, read from its source line -- 'TFoo' for `TFoo.Create(..)`;
  AInherited = True (and '') for an `inherited` call, which builds the enclosing constructor's class or a descendant;
  '' when the line names no class identifier at the site. }
function ConstructedClassAt(const ALines: TArray<string>; const ACaller: TCallPlace; const ACtorName: string;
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

function DispatchNote(const AChain: string): string;
begin
  Result:= if AChain.Contains(DISPATCH_ARROW) then
    ' (' + Trim(DISPATCH_ARROW) + ' is an interface or virtual dispatch: the dialog runs when the object is of that class)'
  else '';
end;

type
  { One certain call of a routine, with what its source line says; that is read when first asked for. }
  TReachSite = record
    Call     : TCallPlace;
    InhKnown : Boolean;
    Inh      : Boolean;  // an `inherited` call
    BuildSeen: Boolean;
    Build    : string;   // a constructor site: the class it builds; '' when no class of the index is named
  end;

  { A symbol of the walk, asked for at every call site: a record of this size is not copied each time. }
  TKeptSymbol = class
    S: TSymbol;
  end;

  { What the index says about a routine, asked once for each routine; both walks of a run share it. A walk visits a routine once for
    each class the object must have: on a large library that is far more visits than routines. }
  TReachMemo = class
  strict private
    FStore   : ISymbolStore;
    FEntries : TApp2Entries;
    FLines   : TDictionary<string, TArray<string>>;  // files read of late -- see LinesOf
    FLineSize: Int64;                                // characters in FLines
    FBuilds  : TList<string>;                        // lower-case classes built by a constructor call that leads to an entry
    FBases   : TList<string>;                        // those of an `inherited` call
    FAlike   : TDictionary<string, Integer>;         // see AlikeClass
    FAlikeOf : TDictionary<string, Integer>;
    FLinks   : TDictionary<Int64, TArray<TDispatchLink>>;
    FSites   : TDictionary<Int64, TArray<TReachSite>>;
    FPaths   : TDictionary<string, string>;          // one string for each file, not one for each call
    FSymbols : TObjectDictionary<Int64, TKeptSymbol>;
    FFamilies: TObjectDictionary<string, TDictionary<string, Boolean>>;  // lower-case ancestor -> it and its descendants
    FLeads   : TDictionary<Int64, Boolean>;
    FServices: TDictionary<Int64, Boolean>;  // routine -> it is a method of a service
    { 2.3 UIREACH23: True when AClass is AAncestor or one of its transitive descendants. }
    function InFamily(const AClass, AAncestor: string): Boolean;
    function FamilyOf(const AAncestor: string): TDictionary<string, Boolean>;
    { The source lines of a file. Only some files are kept: all of a large library take more than 1 GB. }
    function LinesOf(const APath: string): TArray<string>;
    { Fills ASite.Build. }
    procedure SeeBuild(var ASite: TReachSite; const ACtorName: string);
    { Fills FBuilds and FBases from the constructors that lead to an entry. }
    procedure FindBuilds;
  public
    constructor Create(const AStore: ISymbolStore; const AEntries: TApp2Entries);
    destructor Destroy; override;
    { The certain links from a routine to the ones it overrides or implements. }
    function BasesOf(AId: Int64): TArray<TDispatchLink>;
    { The certain calls of a routine; an address taken (2.5: P:= AskLater) is no call. The array is the memo's own. }
    function SitesOf(AId: Int64): TArray<TReachSite>;
    function SymbolOf(AId: Int64): TKeptSymbol;
    { 2.3 UIREACH23: the simple name of the class, record or interface that declares the routine AId; '' when it has none. }
    function OwnerClassOf(AId: Int64): string;
    function IsInherited(var ASite: TReachSite): Boolean;
    { 2.3 UIREACH23: False when the constructor call ASite cannot build an object of class ANeed (the walk must not
      follow it); otherwise ANewNeed is the class still required above the site ('' when the site builds an ANeed). }
    function CanBuild(var ASite: TReachSite; const ACtorName, ANeed: string; out ANewNeed: string): Boolean;
    { True when the call stands at an entry point: AWhere and AEntry are its words in the message. }
    function EntryAt(const ACall: TCallPlace; out AWhere, AEntry: string): Boolean;
    { Finds the routines from which a walk without any condition on the class comes to an entry point. The others
      cannot give a finding, so the walk leaves them out. Every routine and call is looked at once. }
    procedure FindLeads(ASeeds: TList<TApp2Seed>);
    function LeadsToEntry(AId: Int64): Boolean;
    { 2.11: a number that is the same for two classes exactly when CanBuild answers the same for both at every constructor
      call of the walk. What a walk finds for one of them, it finds for the other: a routine is visited once for both.
      Never 0 (no class). Valid until the next FindLeads. }
    function AlikeClass(const ANeed: string): Integer;
  end;

constructor TReachMemo.Create(const AStore: ISymbolStore; const AEntries: TApp2Entries);
begin
  inherited Create;
  FStore   := AStore;
  FEntries := AEntries;
  FLines   := TDictionary<string, TArray<string>>.Create;
  FBuilds  := TList<string>.Create;
  FBases   := TList<string>.Create;
  FAlike   := TDictionary<string, Integer>.Create;
  FAlikeOf := TDictionary<string, Integer>.Create;
  FLinks   := TDictionary<Int64, TArray<TDispatchLink>>.Create;
  FSites   := TDictionary<Int64, TArray<TReachSite>>.Create;
  FPaths   := TDictionary<string, string>.Create;
  FSymbols := TObjectDictionary<Int64, TKeptSymbol>.Create([doOwnsValues]);
  FFamilies:= TObjectDictionary<string, TDictionary<string, Boolean>>.Create([doOwnsValues]);
  FLeads   := TDictionary<Int64, Boolean>.Create;
  FServices:= TDictionary<Int64, Boolean>.Create;
end;

destructor TReachMemo.Destroy;
begin
  FServices.Free;
  FLeads.Free;
  FFamilies.Free;
  FSymbols.Free;
  FSites.Free;
  FPaths.Free;
  FLinks.Free;
  FAlikeOf.Free;
  FAlike.Free;
  FBases.Free;
  FBuilds.Free;
  FLines.Free;
  inherited;
end;

function TReachMemo.BasesOf(AId: Int64): TArray<TDispatchLink>;
begin
  if FLinks.TryGetValue(AId, Result) then Exit;
  Result:= nil;
  for var L: TDispatchLink in FStore.FindDispatchLinks(AId, True) do
    if L.Confidence = CONF_CERTAIN then Result:= Result + [L];
  FLinks.Add(AId, Result);
end;

function TReachMemo.SitesOf(AId: Int64): TArray<TReachSite>;
begin
  if FSites.TryGetValue(AId, Result) then Exit;
  var Calls: TArray<TResolvedCaller>:= FStore.FindResolvedCallers(AId);
  Result:= nil;
  SetLength(Result, Length(Calls));
  var Kept: Integer:= 0;
  for var C: TResolvedCaller in Calls do
    if (C.Mode = '') and (C.Confidence = CONF_CERTAIN) and (C.FullPath <> '') and (C.CallSiteLine > 0) and (C.EdgeKind = '') then
    begin
      Result[Kept].Call.EnclosingSymbolId:= C.EnclosingSymbolId;
      Result[Kept].Call.CallSiteLine     := C.CallSiteLine;
      Result[Kept].Call.CallSiteCol      := C.CallSiteCol;
      if not FPaths.TryGetValue(C.FullPath, Result[Kept].Call.FullPath) then
      begin
        FPaths.Add(C.FullPath, C.FullPath);
        Result[Kept].Call.FullPath:= C.FullPath;
      end;
      Inc(Kept);
    end;
  SetLength(Result, Kept);
  FSites.Add(AId, Result);
end;

function TReachMemo.SymbolOf(AId: Int64): TKeptSymbol;
begin
  if FSymbols.TryGetValue(AId, Result) then Exit;
  Result:= TKeptSymbol.Create;
  Result.S:= FStore.GetSymbolById(AId);
  FSymbols.Add(AId, Result);
end;

function TReachMemo.OwnerClassOf(AId: Int64): string;
var
  S: TSymbol;
begin
  Result:= '';
  S:= SymbolOf(AId).S;
  if (S.Id = 0) or (S.ParentId = 0) then Exit;
  S:= SymbolOf(S.ParentId).S;
  if (S.Id <> 0) and (S.Kind in [skClass, skRecord, skInterface]) then Result:= S.Name;
end;

function TReachMemo.IsInherited(var ASite: TReachSite): Boolean;
begin
  if not ASite.InhKnown then
  begin
    ASite.Inh     := IsInheritedCall(LinesOf(ASite.Call.FullPath), ASite.Call);
    ASite.InhKnown:= True;
  end;
  Result:= ASite.Inh;
end;

function TReachMemo.LinesOf(const APath: string): TArray<string>;
const
  MOST_CHARS = 60_000_000;
begin
  if FLines.TryGetValue(APath, Result) then Exit;
  Result:= ReadLines(APath);
  if FLineSize > MOST_CHARS then
  begin
    FLines.Clear;
    FLineSize:= 0;
  end;
  for var S: string in Result do Inc(FLineSize, Length(S));
  FLines.Add(APath, Result);
end;

function TReachMemo.FamilyOf(const AAncestor: string): TDictionary<string, Boolean>;
begin
  var Key: string:= LowerCase(AAncestor);
  if FFamilies.TryGetValue(Key, Result) then Exit;
  Result:= TDictionary<string, Boolean>.Create;
  FFamilies.Add(Key, Result);
  Result.Add(Key, True);
  for var N: string in FStore.FindDescendantNames(AAncestor) do Result.AddOrSetValue(LowerCase(N), True);
end;

function TReachMemo.InFamily(const AClass, AAncestor: string): Boolean;
begin
  Result:= FamilyOf(AAncestor).ContainsKey(LowerCase(AClass));
end;

procedure TReachMemo.SeeBuild(var ASite: TReachSite; const ACtorName: string);
var
  Inh: Boolean;
begin
  if ASite.BuildSeen then Exit;
  ASite.Build:= ConstructedClassAt(LinesOf(ASite.Call.FullPath), ASite.Call, ACtorName, Inh);
  if Inh and (ASite.Call.EnclosingSymbolId <> 0) then ASite.Build:= OwnerClassOf(ASite.Call.EnclosingSymbolId);
  if (ASite.Build <> '') and (InReach(FStore, FStore.FindFileIdByPath(ASite.Call.FullPath),
    FStore.FindSymbolsByNameOfKinds(ASite.Build, [skClass])) = nil) then ASite.Build:= '';
  ASite.BuildSeen:= True;
end;

procedure TReachMemo.FindBuilds;
var
  Seen: TDictionary<string, Boolean>;
begin
  FBuilds.Clear;
  FBases.Clear;
  FAlike.Clear;
  FAlikeOf.Clear;
  Seen:= TDictionary<string, Boolean>.Create;
  try
    for var Id: Int64 in FLeads.Keys do
    begin
      var Ctor: TSymbol:= SymbolOf(Id).S;
      if Ctor.Kind <> skConstructor then Continue;
      var Sites: TArray<TReachSite>:= SitesOf(Id);
      for var I: Integer:= 0 to High(Sites) do
      begin
        SeeBuild(Sites[I], Ctor.Name);
        if Sites[I].Build = '' then Continue;
        var Build: string:= LowerCase(Sites[I].Build);
        if Seen.TryAdd(Build, True) then FBuilds.Add(Build);
        if IsInherited(Sites[I]) and Seen.TryAdd('^' + Build, True) then FBases.Add(Build);
      end;
    end;
  finally
    Seen.Free;
  end;
end;

function TReachMemo.AlikeClass(const ANeed: string): Integer;
begin
  var Need: string:= LowerCase(ANeed);
  if FAlikeOf.TryGetValue(Need, Result) then Exit;
  var Family: TDictionary<string, Boolean>:= FamilyOf(ANeed);
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= 0 to FBuilds.Count - 1 do
      if Family.ContainsKey(FBuilds[I]) then Text.Append(I).Append(',');
    Text.Append('|');
    for var I: Integer:= 0 to FBases.Count - 1 do
      if FamilyOf(FBases[I]).ContainsKey(Need) then Text.Append(I).Append(',');
    var Key: string:= Text.ToString;
    if not FAlike.TryGetValue(Key, Result) then
    begin
      Result:= FAlike.Count + 1;
      FAlike.Add(Key, Result);
    end;
  finally
    Text.Free;
  end;
  FAlikeOf.Add(Need, Result);
end;

function TReachMemo.CanBuild(var ASite: TReachSite; const ACtorName, ANeed: string; out ANewNeed: string): Boolean;
begin
  ANewNeed:= ANeed;
  SeeBuild(ASite, ACtorName);
  if ASite.Build = '' then Exit(True);
  if InFamily(ASite.Build, ANeed) then
  begin
    ANewNeed:= '';
    Exit(True);
  end;
  Result:= IsInherited(ASite) and InFamily(ANeed, ASite.Build);
end;

function TReachMemo.EntryAt(const ACall: TCallPlace; out AWhere, AEntry: string): Boolean;
begin
  AWhere:= '';
  AEntry:= '';
  if ACall.EnclosingSymbolId = 0 then
  begin
    Result:= FEntries.Programs.TryGetValue(LowerCase(ACall.FullPath), AWhere);
    if Result then AEntry:= TPath.GetFileNameWithoutExtension(ACall.FullPath);
    Exit;
  end;
  var Kept: TKeptSymbol:= SymbolOf(ACall.EnclosingSymbolId);
  if Kept.S.Id = 0 then Exit(False);
  if (Kept.S.Kind not in [skInitialization, skFinalization]) and FServices.TryGetValue(Kept.S.Id, Result) and not Result then Exit;
  var Caller: TSymbol:= Kept.S;
  if Caller.Kind in [skInitialization, skFinalization] then
  begin
    // the section symbol of a unit: an entry when an entry program uses that unit
    var Idx: Integer:= IndexOfInit(FEntries.Inits, ACall.FullPath);
    if Idx < 0 then Exit(False);
    AWhere:= SectionWhere(FEntries.Inits[Idx], Caller.Kind = skFinalization);
    AEntry:= FEntries.Inits[Idx].Name + '.' + (if Caller.Kind = skFinalization then KW_FINALIZATION else 'initialization');
    Exit(True);
  end;
  if not FServices.TryGetValue(Caller.Id, Result) then
  begin
    Result:= IsServiceMethod(FEntries.Services, Caller);
    FServices.Add(Caller.Id, Result);
  end;
  if Result then
  begin
    AEntry:= ShortQName(Caller.QualifiedName);
    AWhere:= 'service method ' + AEntry + ' (its class descends from ' + SERVICE_BASE + ')';
  end;
end;

procedure TReachMemo.FindLeads(ASeeds: TList<TApp2Seed>);
var
  Seen   : TDictionary<Int64, Boolean>;
  From   : TObjectDictionary<Int64, TList<Int64>>;  // a routine -> the routines that lead to it
  Todo   : TQueue<Int64>;
  Origins: TList<Int64>;
  Id     : Int64;
  Where, Entry: string;

  procedure Link(ATo: Int64);
  begin
    if not From.TryGetValue(ATo, Origins) then
    begin
      Origins:= TList<Int64>.Create;
      From.Add(ATo, Origins);
    end;
    Origins.Add(Id);
    if Seen.TryAdd(ATo, True) then Todo.Enqueue(ATo);
  end;

  procedure Mark(AId: Int64);
  begin
    if FLeads.TryAdd(AId, True) then Todo.Enqueue(AId);
  end;

begin
  FLeads.Clear;  // the second walk has more entry points
  Seen:= TDictionary<Int64, Boolean>.Create;
  From:= TObjectDictionary<Int64, TList<Int64>>.Create([doOwnsValues]);
  Todo:= TQueue<Int64>.Create;
  var Ends: TList<Int64>:= TList<Int64>.Create;
  try
    for var Seed: TApp2Seed in ASeeds do
      if Seed.Real and Seen.TryAdd(Seed.SymId, True) then Todo.Enqueue(Seed.SymId);
    while Todo.Count > 0 do
    begin
      Id:= Todo.Dequeue;
      for var L: TDispatchLink in BasesOf(Id) do Link(L.OtherId);
      for var Site: TReachSite in SitesOf(Id) do
        if EntryAt(Site.Call, Where, Entry) then Ends.Add(Id)
        else if Site.Call.EnclosingSymbolId <> 0 then Link(Site.Call.EnclosingSymbolId);
    end;
    for Id in Ends do Mark(Id);
    while Todo.Count > 0 do
      if From.TryGetValue(Todo.Dequeue, Origins) then
        for Id in Origins do Mark(Id);
    FindBuilds;
  finally
    Ends.Free;
    Todo.Free;
    From.Free;
    Seen.Free;
  end;
end;

function TReachMemo.LeadsToEntry(AId: Int64): Boolean;
begin
  Result:= FLeads.ContainsKey(AId);
end;

type
  { The visited pairs of the walk, tens of millions on a large library: one Int64 for each, where a dictionary takes three.
    A key is above 0 and below FLAG. }
  TVisitSet = class
  strict private const
    FLAG       = Int64(1) shl 62;      // reached directly
    FIRST_BITS = 12;
    KEY_BITS   = 64;
    FREE_PART  = 4;                    // one place of four stays empty
    MIX        = UInt64($9E3779B97F4A7C15);
  strict private
    FKeys : TArray<Int64>;
    FBits : Integer;                   // Length(FKeys) is 1 shl FBits
    FCount: Integer;
    function PlaceOf(AKey: Int64): Integer;
    procedure Grow;
  public
    constructor Create;
    function Find(AKey: Int64; out ADirect: Boolean): Boolean;
    procedure Put(AKey: Int64; ADirect: Boolean);
  end;

  TReachStep = record
    SymId   : Int64;
    From    : Integer;  // the step it was reached from; below 0: the seed -1 - From
    Need    : Integer;  // 2.3 UIREACH23: in Needs, the class the object must have since the last dispatch link; 0 = any
    Dispatch: Boolean;  // reached only as the base of a dispatch link: an `inherited` call of it leads nowhere
  end;

  { All steps in the order of the walk, in pieces: a list that doubles would hold three times the memory while it moves. }
  TStepList = class
  strict private type
    TPacked = record
      SymId  : Int64;
      From   : Integer;
      NeedUse: Integer;                // Need shl 1, and Dispatch
    end;
  const
    PIECE_BITS = 16;
    PIECE      = 1 shl PIECE_BITS;
  var
    FPieces: TArray<TArray<TPacked>>;
    FCount : Integer;
    function GetItems(AIndex: Integer): TReachStep;
  public
    procedure Add(const AStep: TReachStep);
    property Count: Integer read FCount;
    property Items[AIndex: Integer]: TReachStep read GetItems; default;
  end;

constructor TVisitSet.Create;
begin
  inherited Create;
  FBits:= FIRST_BITS;
  SetLength(FKeys, 1 shl FBits);
end;

{ Where AKey stands or would stand. }
function TVisitSet.PlaceOf(AKey: Int64): Integer;
begin
{$IFOPT Q+}{$DEFINE HAD_Q}{$Q-}{$ENDIF}
  Result:= Integer((UInt64(AKey) * MIX) shr (KEY_BITS - FBits));
{$IFDEF HAD_Q}{$Q+}{$UNDEF HAD_Q}{$ENDIF}
  while (FKeys[Result] <> 0) and (FKeys[Result] and not FLAG <> AKey) do Result:= (Result + 1) and High(FKeys);
end;

procedure TVisitSet.Grow;
begin
  var Old: TArray<Int64>:= FKeys;
  FKeys:= nil;
  Inc(FBits);
  SetLength(FKeys, 1 shl FBits);
  for var Key: Int64 in Old do
    if Key <> 0 then FKeys[PlaceOf(Key and not FLAG)]:= Key;
end;

function TVisitSet.Find(AKey: Int64; out ADirect: Boolean): Boolean;
begin
  var Held: Int64:= FKeys[PlaceOf(AKey)];
  Result := Held <> 0;
  ADirect:= Held and FLAG <> 0;
end;

procedure TVisitSet.Put(AKey: Int64; ADirect: Boolean);
begin
  var At: Integer:= PlaceOf(AKey);
  if FKeys[At] = 0 then
  begin
    Inc(FCount);
    if FCount > Length(FKeys) - Length(FKeys) div FREE_PART then
    begin
      Grow;
      At:= PlaceOf(AKey);
    end;
  end;
  FKeys[At]:= if ADirect then AKey or FLAG else AKey;
end;

procedure TStepList.Add(const AStep: TReachStep);
begin
  if FCount = Length(FPieces) * PIECE then
  begin
    SetLength(FPieces, Length(FPieces) + 1);
    SetLength(FPieces[High(FPieces)], PIECE);
  end;
  var Kept: ^TPacked:= @FPieces[FCount shr PIECE_BITS][FCount and (PIECE - 1)];
  Kept.SymId  := AStep.SymId;
  Kept.From   := AStep.From;
  Kept.NeedUse:= AStep.Need shl 1 + Ord(AStep.Dispatch);
  Inc(FCount);
end;

function TStepList.GetItems(AIndex: Integer): TReachStep;
begin
  var Kept: ^TPacked:= @FPieces[AIndex shr PIECE_BITS][AIndex and (PIECE - 1)];
  Result.SymId   := Kept.SymId;
  Result.From    := Kept.From;
  Result.Need    := Kept.NeedUse shr 1;
  Result.Dispatch:= Odd(Kept.NeedUse);
end;

{ 1.67 IB-D (INBOX-151 #1): reports, under ARule, (1) a dialog shown directly in the initialization /
  finalization section of a unit an entry program uses, and (2) every call site at an entry point -- a program
  main block in AEntries.Programs, a method of a TService descendant, the initialization / finalization section symbol of a
  unit in AEntries.Inits -- from which a seed is reached
  backwards over certain call edges and certain dispatch_edges (implementor / overrider -> base). ONE breadth-first
  walk for all seeds with one visited set, no hop cap: a routine is expanded once for each class the object must have
  (2.3), so only routines that lead to an entry point are visited, and a step holds a link, not its text. ASkip: sites another
  rule already reported in this run. AStore / ASeeds nil = part (1) only.
  2.11: classes for which no constructor call of the walk makes a difference share a visit (TReachMemo.AlikeClass).
  2.3 UIREACH23 (FP-20): crossing a dispatch link from an override of class X records X as the class the object must
  have. A constructor call of such a step is followed only when it can build an X: `TFoo.Create` when TFoo is X or a
  descendant (the constraint is then met), `inherited Create` in a constructor of TFoo when TFoo is X, a descendant
  or an ancestor of X; a site that names no class keeps the constraint. So `TQuiet.Create` -> TThread.Create ->
  ThreadProc -> TThread.Execute => TUi.Execute is not a path. The visited set is per (routine, required class).
  2.5 UICALLREACH25: ARule is the id the findings carry (the host rule passes only the Dialog seeds: the ui_affinity
  seeds are the reach rule's). The message names the entry point and the path from it to the UI
  call: "ShowMessage is reachable from the main block of console program P: P -> U.Ask -> ShowMessage". }
procedure WalkReach(const AStore: ISymbolStore; const AEntries: TApp2Entries; ASeeds: TList<TApp2Seed>;
  AMemo: TReachMemo; ASkip: TDictionary<string, Boolean>; const ARule: string;
  AAcc: TList<TLintFinding>);
const
  NEED_BITS = 24;  // the visited key: symbol id above, AlikeClass below
var
  Visited: TVisitSet;                    // symbol and class -> reached directly (False: only as a dispatch base)
  Steps  : TStepList;                    // all steps in the order of the walk
  Emitted: TDictionary<string, Boolean>;
  Needs  : TList<string>;
  NeedIds: TDictionary<string, Integer>; // lower-case class name -> its place in Needs
  Alike  : TList<Integer>;               // for each of Needs: AlikeClass, 0 for no class
  Init   : TApp2InitUnit;
  Step   : TReachStep;
  L      : TDispatchLink;
  Direct, IsCtor: Boolean;
  Where, Entry, Need, StepName: string;

  function NeedId(const ANeed: string): Integer;
  begin
    if ANeed = Needs[Step.Need] then Exit(Step.Need);  // the class of the step in hand, nearly always
    if NeedIds.TryGetValue(LowerCase(ANeed), Result) then Exit;
    Result:= Needs.Add(ANeed);
    NeedIds.Add(LowerCase(ANeed), Result);
    Alike.Add(if ANeed = '' then 0 else AMemo.AlikeClass(ANeed));
  end;

  function VisitKey(AId: Int64; ANeed: Integer): Int64;
  begin
    Result:= (AId shl NEED_BITS) or Alike[ANeed];
  end;

  procedure Push(AId: Int64; AFrom: Integer; ADispatch: Boolean; ANeed: Integer);
  var
    Was: Boolean;
    S: TReachStep;
  begin
    if not AMemo.LeadsToEntry(AId) then
    begin
      if AFrom < 0 then Visited.Put(VisitKey(AId, ANeed), True);  // a seed counts as reached all the same: its own calls give no finding
      Exit;
    end;
    if Visited.Find(VisitKey(AId, ANeed), Was) and (Was or ADispatch) then Exit;
    Visited.Put(VisitKey(AId, ANeed), not ADispatch);
    S.SymId   := AId;
    S.From    := AFrom;
    S.Need    := ANeed;
    S.Dispatch:= ADispatch;
    Steps.Add(S);
  end;

  { The seed a step comes from. }
  function SeedOf(AStep: Integer): TApp2Seed;
  begin
    while AStep >= 0 do AStep:= Steps[AStep].From;
    Result:= ASeeds[-1 - AStep];
  end;

  { The way from the step's routine to the UI call. }
  function ChainOf(AStep: Integer): string;
  begin
    var Seed: TApp2Seed:= SeedOf(AStep);
    var Text: TStringBuilder:= TStringBuilder.Create;
    try
      while Steps[AStep].From >= 0 do
      begin
        Text.Append(ShortQName(AMemo.SymbolOf(Steps[AStep].SymId).S.QualifiedName)).Append(if Steps[AStep].Dispatch then DISPATCH_ARROW else CHAIN_ARROW);
        AStep:= Steps[AStep].From;
      end;
      Text.Append(ShortQName(Seed.QName)).Append(if Seed.Dialog then CHAIN_ARROW + Seed.Lead else '');
      Result:= Text.ToString;
    finally
      Text.Free;
    end;
  end;

  function IsReported(const APath: string; ALine: Integer): Boolean;
  begin
    var Key: string:= LowerCase(APath) + '|' + IntToStr(ALine);
    Result:= ASkip.ContainsKey(Key) or Emitted.ContainsKey(Key);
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
    F.RuleId   := ARule;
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
  Visited:= TVisitSet.Create;
  Steps  := TStepList.Create;
  Needs  := TList<string>.Create;
  NeedIds:= TDictionary<string, Integer>.Create;
  Alike  := TList<Integer>.Create;
  try
    for Init in AEntries.Inits do
      for var Place: TApp2Place in Init.Dialogs do
        Report(Init.Path, Place.Line, Place.Col, 'A dialog is shown in ' +
          SectionWhere(Init, (Init.FinLine > 0) and (Place.Line >= Init.FinLine)) + NO_DESKTOP);
    if (AStore = nil) or (ASeeds = nil) or ((AEntries.Services.Count = 0) and (AEntries.Programs.Count = 0)) then Exit;
    Needs.Add('');  // number 0
    NeedIds.Add('', 0);
    Alike.Add(0);
    Step:= Default(TReachStep);
    AMemo.FindLeads(ASeeds);
    for var I: Integer:= 0 to ASeeds.Count - 1 do
      if ASeeds[I].Real then Push(ASeeds[I].SymId, -1 - I, False, 0);
    var Head: Integer:= 0;
    while Head < Steps.Count do
    begin
      Step:= Steps[Head];
      Need:= Needs[Step.Need];
      for L in AMemo.BasesOf(Step.SymId) do
      begin
        if Need = '' then Need:= AMemo.OwnerClassOf(Step.SymId);
        Push(L.OtherId, Head, True, NeedId(Need));
      end;
      IsCtor:= (Step.Need <> 0) and (AMemo.SymbolOf(Step.SymId).S.Kind = skConstructor);
      StepName:= if IsCtor then AMemo.SymbolOf(Step.SymId).S.Name else '';
      var Sites: TArray<TReachSite>:= AMemo.SitesOf(Step.SymId);
      for var I: Integer:= 0 to High(Sites) do
      begin
        if Step.Dispatch and AMemo.IsInherited(Sites[I]) then Continue;
        Need:= Needs[Step.Need];
        // 2.3 UIREACH23: follow a constructor call only when it can build an object of the required class
        if IsCtor and not AMemo.CanBuild(Sites[I], StepName, Needs[Step.Need], Need) then Continue;
        var Call: TCallPlace:= Sites[I].Call;
        if (Call.EnclosingSymbolId <> 0) and Visited.Find(VisitKey(Call.EnclosingSymbolId, NeedId(Need)), Direct) and Direct then Continue;
        if AMemo.EntryAt(Call, Where, Entry) then
        begin
          if IsReported(Call.FullPath, Call.CallSiteLine) then Continue;
          var Chain: string:= ChainOf(Head);
          Report(Call.FullPath, Call.CallSiteLine, Call.CallSiteCol, SeedOf(Head).Lead + ' is reachable from ' + Where + ': ' + Entry +
            CHAIN_ARROW + Chain + DispatchNote(Chain) + NO_DESKTOP);
        end
        else if (AMemo.SymbolOf(Call.EnclosingSymbolId).S.Id <> 0)
          and (AMemo.SymbolOf(Call.EnclosingSymbolId).S.Kind not in [skInitialization, skFinalization]) then
          Push(Call.EnclosingSymbolId, Head, False, NeedId(Need));
      end;
      Inc(Head);
    end;
  finally
    Alike.Free;
    NeedIds.Free;
    Needs.Free;
    Steps.Free;
    Visited.Free;
    Emitted.Free;
  end;
end;

class function TApp2CrossUnit.Run(const AFilePaths: TArray<string>; const AProjectPath: string;
  const AProgramHasConsole: TProgramConsoleProbe; const AStore: ISymbolStore; AHost, AReach: Boolean): TArray<TLintFinding>;
var
  Units: TApp2Units;
  U: TApp2Unit;
  Programs, SvcPrograms: TList<TApp2File>;
  Acc: TList<TLintFinding>;
  Services, Skip: TDictionary<string, Boolean>;
  Entries: TApp2Entries;
  Memo: TReachMemo;
  Seeds: TList<TApp2Seed>;
  Dialogs: TList<TApp2Seed>;  // 2.5: the Dialog seeds, the host walk's
  S: TApp2Seed;
  P, Text, ProjBase, Name: string;
  Item: TApp2File;
  F: TLintFinding;
  Mine: Boolean;
begin
  Result:= nil;
  if not (AHost or AReach) then Exit;
  ProjBase:= if AProjectPath = '' then '' else UnitOf(AProjectPath);
  Seeds:= nil;
  Dialogs:= nil;
  Units:= TApp2Units.Create([doOwnsValues]);
  Programs:= TList<TApp2File>.Create;
  SvcPrograms:= TList<TApp2File>.Create;
  Acc:= TList<TLintFinding>.Create;
  Services:= TDictionary<string, Boolean>.Create;
  Skip:= TDictionary<string, Boolean>.Create;
  Entries.Services:= Services;
  Entries.Programs:= TDictionary<string, string>.Create;
  Entries.Inits:= TList<TApp2InitUnit>.Create;
  Memo:= TReachMemo.Create(AStore, Entries);
  try
    try
      for P in AFilePaths do
      begin
        if SameText(ExtractFileExt(P), '.pas') then
        begin
          // L4-PRODSMALL-167 T3-03: a second file of the same unit name replaces the first
          if not Units.TryGetValue(UnitOf(P), U) then
          begin
            U:= TApp2Unit.Create;
            Units.Add(UnitOf(P), U);
          end;
          U.AddPath(P);
        end;
        if not SameText(ExtractFileExt(P), '.dpr') then Continue;
        Text:= ReadAppSource(P);
        if Text = '' then Continue;
        Item.Path:= P;
        Item.Src := TAppSrc.Create(Text);
        Mine:= (ProjBase = '') or (UnitOf(P) = ProjBase);
        // 1.54.1 INT: the writeln-in-gui-app decision (directives, not raw text; DCC_ConsoleTarget via the probe)
        if Mine and (ProgramSrcHasConsole(Item.Src, '', '', '') or
          (Assigned(AProgramHasConsole) and AProgramHasConsole())) then
          Programs.Add(Item)
        // 1.67 IB-D: a non-console program that uses SvcMgr is a service program, an entry of the reachability walk
        else if Mine and AReach and IsServiceProgram(Item.Src) then
          SvcPrograms.Add(Item)
        else
          Item.Src.Free;
      end;
      if AStore <> nil then
      begin
        for Name in AStore.FindDescendantNames(SERVICE_BASE) do Services.AddOrSetValue(LowerCase(Name), True);
        Services.Remove(LowerCase(SERVICE_BASE));
        if (Services.Count > 0) or (Programs.Count > 0) or (SvcPrograms.Count > 0) then Seeds:= CollectSeeds(AStore);
      end;
      for Item in Programs do
        Entries.Programs.AddOrSetValue(LowerCase(Item.Path), WHERE_CONSOLE + TPath.GetFileNameWithoutExtension(Item.Path));
      // 2.5 UICALLREACH25: the host rule = the walk from console main blocks and TService methods, dialog seeds only
      if AHost and Assigned(Seeds) then
      begin
        Dialogs:= TList<TApp2Seed>.Create;
        for S in Seeds do
          if S.Dialog then Dialogs.Add(S);
      end;
      if AHost then WalkReach(AStore, Entries, Dialogs, Memo, Skip, APP2_RULE_UI_CALL, Acc);
      if AReach then
      begin
        for F in Acc do Skip.AddOrSetValue(LowerCase(F.FilePath) + '|' + IntToStr(F.StartLine), True);
        for Item in SvcPrograms do
          Entries.Programs.AddOrSetValue(LowerCase(Item.Path), WHERE_SERVICE_MAIN + TPath.GetFileNameWithoutExtension(Item.Path));
        for Item in Programs do AddInitUnits(Item.Src, Units, RUNS_CONSOLE, Entries.Inits);
        for Item in SvcPrograms do AddInitUnits(Item.Src, Units, RUNS_SERVICE, Entries.Inits);
        WalkReach(AStore, Entries, Seeds, Memo, Skip, APP2_RULE_UI_REACH, Acc);
      end;
      Result:= Acc.ToArray;
    finally
      for Item in Programs do Item.Src.Free;
      for Item in SvcPrograms do Item.Src.Free;
    end;
  finally
    Dialogs.Free;
    Seeds.Free;
    Memo.Free;
    Entries.Inits.Free;
    Entries.Programs.Free;
    Skip.Free;
    Services.Free;
    Acc.Free;
    SvcPrograms.Free;
    Programs.Free;
    Units.Free;
  end;
end;

end.
