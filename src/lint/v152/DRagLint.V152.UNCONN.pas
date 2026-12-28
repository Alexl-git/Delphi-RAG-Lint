unit DRagLint.V152.UNCONN;

{ Wave v152 (1.52.0-alpha) lane UNCONN -- unconnected-control and hanging-handler (ruling B2).
  Scaffold created EMPTY by lane FRAME; lane UNCONN owns this unit, its
  DRagLint.V152.UNCONN.Support helpers and DRagLint.Fix.V152.UNCONN. Called only by
  DRagLint.V151.Dispatch (the ONE provider mechanism; v152 lanes reuse the
  DRagLint.V151.Api types). How-to: C:\TEMP\claude\lanes\v152\FRAME\HOWTO-RULE-LANE.md. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V151.Api
  ;

const
  /// <summary>Rule id: a control with a default event that nothing wires (ruling B2, D12).</summary>
  RULE_UNCONNECTED_CONTROL = 'unconnected-control';
  /// <summary>Rule id: a button or menu item that nothing wires, in a form whose other commands work (2.11).</summary>
  RULE_COMMAND_DOES_NOTHING = 'command-does-nothing';
  /// <summary>Rule id: an event-handler-shaped form method that nothing binds, assigns or calls (ruling B2).</summary>
  RULE_HANGING_HANDLER     = 'hanging-handler';

type
  /// <summary>Checker entry points of v152 lane UNCONN; every method is called by TV151Dispatch.</summary>
  /// <remarks>
  /// Stateless; class methods only. A method that has nothing to check returns nil.
  /// Findings for ids not declared in Catalog are a lane bug: --rule would never reach them.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
  /// <para>Used in units: DRagLint.V151.Dispatch</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TV152UNCONNRules = class
  public
    /// <summary>Declares every rule id this lane may emit: new ids (V151Rule) and host ids of in-place expansions (V151Host).</summary>
    /// <param name="ADecls">List to append to; owned by the caller.</param>
    /// <remarks>
    /// Called ONCE at start-up (unit initialization of DRagLint.V151.Dispatch); must not touch files or stores.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.V151Rule, System.Generics.Collections.TList.Add</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.V151Rule"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.CheckFile"/>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure Catalog(const ADecls: TList<TV151RuleDecl>); static;
    /// <summary>Per-file check of one .pas (parse tree, index, library).</summary>
    /// <param name="ACtx">The file being linted; Store / LibStore may be nil.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.Catalog"/>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.CheckProject"/>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the .pas unit's sibling form file.</summary>
    /// <param name="ACtx">The file being linted; ACtx.DfmPath is not empty when this is called.</param>
    /// <returns>Findings (FilePath may be the .dfm); nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Calls: DRagLint.V151.Api.TV151FileCtx.Wants, DRagLint.V151.DFMA.Support.LoadDfm, DRagLint.V151.DFMA.Support.LoadPas, DRagLint.V151.DFMA.Support.TDfmDoc.IsEmpty, DRagLint.V151.DFMA.Support.TPasUnit.ClassIndex, DRagLint.V152.UNCONN.CheckHanging, DRagLint.V152.UNCONN.CheckUnconnected, DRagLint.V152.UNCONN.Support.UcCountIdents, DRagLint.V152.UNCONN.UnitText</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V151.Api.TV151FileCtx.Wants"/>
    /// <seealso cref="DRagLint.V151.DFMA.Support.LoadDfm"/>
    /// <seealso cref="DRagLint.V151.DFMA.Support.LoadPas"/>
    /// <seealso cref="DRagLint.V151.DFMA.Support.TDfmDoc.IsEmpty"/>
    /// <seealso cref="DRagLint.V151.DFMA.Support.TPasUnit.ClassIndex"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>; static;
    /// <summary>Per-file check of the raw bytes of the .pas and of its sibling .dfm, before any decoding.</summary>
    /// <param name="ACtx">The file being linted.</param>
    /// <param name="AFilePath">The file the bytes come from (ACtx.Path or ACtx.DfmPath).</param>
    /// <param name="ABytes">The file content exactly as on disk.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.Catalog"/>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.CheckFile"/>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.CheckProject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>; static;
    /// <summary>Project-wide check, lint-all only, run once after the per-file loop.</summary>
    /// <param name="ACtx">The project; Store is not nil.</param>
    /// <returns>Findings; nil when none.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V151.Dispatch.BuildLanes (DRagLint.V151.Dispatch.pas)</para>
    /// <para>Returns: nil</para>
    /// <para>Effect-free (proven)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.Catalog"/>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.CheckDfm"/>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.CheckFile"/>
    /// <seealso cref="DRagLint.V152.UNCONN.TV152UNCONNRules.CheckRawBytes"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>; static;
  end;

implementation

uses
  DRagLint.Core.Encoding, System.RegularExpressions, DRagLint.Core.NameRegEx
  , DRagLint.V151.Dfm.Common
  , DRagLint.V151.DFMA.Support
  , DRagLint.V152.UNCONN.Support
  ;

const
  SEV_WARNING = 'warning';
  { a control of class %0:s taken out of Controls[] / Components[]: asked or cast in place, or through a variable }
  REACHED_BY_LOOP_RX = '\b(?:Controls|Components)\s*\[[^\]]*\]\s*(?:is|as)\s+%0:s\b'
    + '|\b%0:s\s*\(\s*[\w.]*\b(?:Controls|Components)\s*\['
    + '|\b(\w+)\s*:=\s*[\w.]*\b(?:Controls|Components)\s*\[[\s\S]{0,600}?\b\1\s+is\s+%0:s\b';
  { 2.9: what is done to such a control up to the next routine: TButton(..).Member, (.. as TButton).Member; group 1 is set when the
    member is one that every control has and gets a value: that says nothing about its event }
  TOUCHED_BY_LOOP_RX = '(?:\b%0:s\s*\((?:[^()]|\([^()]*\))*\)|\bas\s+%0:s\s*\))\s*\.\s*'
    + '(?:((?:Enabled|Visible|Color|Font\s*\.\s*\w+|Hint|ShowHint|Cursor|Left|Top|Width|Height|Caption)\s*:=)|\w+)';

{ 2.11: a button or a menu item belongs to command-does-nothing, every other control to unconnected-control. }
class procedure TV152UNCONNRules.Catalog(const ADecls: TList<TV151RuleDecl>);
begin
  ADecls.Add(V151Rule(RULE_UNCONNECTED_CONTROL, 'dead-code', SEV_WARNING,
    'Input control that has no event, no Action, no binding and no code reference', False));
  ADecls.Add(V151Rule(RULE_COMMAND_DOES_NOTHING, 'dead-code', SEV_WARNING,
    'Button or menu item without a click event, Action, ModalResult or use in code: the user clicks and nothing happens'));
  ADecls.Add(V151Rule(RULE_HANGING_HANDLER, 'dead-code', SEV_WARNING,
    'Event-handler-shaped method bound in no form file and assigned or called nowhere in code'));
end;

class function TV152UNCONNRules.CheckFile(const ACtx: TV151FileCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@b081 -- REVIEWED 2026-11-17 v152 FRAME: fixed TV151 frame hook signature; the lane stub has no rule yet (the owning lane drops this marker once it reads the parameter)
begin
  Result:= nil;
end;

/// Source text of the unit for identifier counting; ANSI decoding keeps every ASCII
/// identifier intact and never raises on a stray byte.
function UnitText(const U: TPasUnit): string;
begin
  Result:= TEncoding.ANSI.GetString(if Length(U.RawSrc) > 0 then U.RawSrc else U.Src);
end;

/// One flag per name: True when the project index references that name anywhere. All
/// False when the index cannot answer for this file (no store, or the file is not indexed):
/// the own-unit evidence the caller already applied is then the only evidence.
function UsedInIndex(const ACtx: TV151FileCtx; const ANames: TList<string>): TArray<Boolean>;
begin
  if (ACtx.Store <> nil) and (ACtx.FileId <> 0) then Result:= UcNamesReferenced(ACtx.Store, ANames.ToArray)
  else SetLength(Result, ANames.Count);
end;

/// 2.8 PREC28-B: the code reaches the control without its name: a TUpDown is bound to it, or the unit walks
/// Controls[] / Components[] and asks for its class.
function IsReachedOtherwise(const AUnitText: string; const ANode: TDfmNode; const ALines: TArray<string>): Boolean;
begin
  for var Line: string in ALines do
    if SameText(Trim(Line), 'Associate = ' + ANode.Name) then Exit(True);
  for var Loop: TMatch in TRegEx.Matches(AUnitText, Format(REACHED_BY_LOOP_RX, [TRegEx.Escape(ANode.CompClass)]), [roIgnoreCase]) do
  begin
    var Rest: string:= AUnitText.Substring(Loop.Index - 1);
    var Next: TMatch:= TRegEx.Match(Rest, '^(?:procedure|function|constructor|destructor|end\.)', [roIgnoreCase, roMultiLine]);  // dl:ok regex-created-in-loop@f01c -- REVIEWED 2026-12-26 GUARDS28: one short pattern on a few names of one routine or unit; TRegEx keeps the pattern beside its use
    if Next.Success then Rest:= Rest.Substring(0, Next.Index - 1);
    var Touched: TMatchCollection:= TRegEx.Matches(Rest, Format(TOUCHED_BY_LOOP_RX, [TRegEx.Escape(ANode.CompClass)]), [roIgnoreCase]);
    if Touched.Count = 0 then Exit(True); { handed on as it is }
    for var T: TMatch in Touched do
      if T.Groups.Count = 1 then Exit(True);
  end;
  Result:= False;
end;

/// An item of a DevExpress bar manager that no bar and no menu links to: the user never sees it.
function IsUnlinkedBarItem(const pNode: TDfmNode; const pLines: TArray<string>): Boolean;
begin
  Result:= pNode.CompClass.StartsWith('TdxBar', True);
  if not Result then Exit;
  for var Line: string in pLines do
    if SameText(Trim(Line), 'ItemName = ' + QuotedStr(pNode.Name)) then Exit(False);
end;

/// Hidden, or an input control that is grey: nobody can use it, that is what dfm-control-never-on reports. A grey menu item without a
/// handler is a heading.
function IsSwitchedOff(const pNode: TDfmNode): Boolean;
begin
  Result:= False;
  for var P: TDfmProp in pNode.Props do
    { a menu item that checks itself holds a state, and code reads it with its neighbours; RadioItem alone changes nothing on a click }
    if SameText(P.Value, 'ivNever') or (SameText(P.Value, 'True') and SameText(P.Name, 'AutoCheck')) then Exit(True)
    else if SameText(P.Value, 'False') and (SameText(P.Name, 'Visible') or (SameText(P.Name, 'Enabled') and (not UcIsCommandClass(pNode.CompClass) or SameText(pNode.CompClass, 'TMenuItem')))) then Exit(True);
end;

/// True when a button or menu item of the form is wired: the form is more than a drawing.
function HasWorkingCommand(const pDfm: TDfmDoc; const pLines: TArray<string>): Boolean;
begin
  for var I: Integer:= 1 to High(pDfm.Nodes) do
    if (pDfm.Nodes[I].Kind = dnkObject) and UcIsCommandClass(pDfm.Nodes[I].CompClass) and UcNodeWiredInDfm(pDfm, I, pLines) then Exit(True);
  Result:= False;
end;

/// unconnected-control and command-does-nothing: candidates are the form's own default-event controls that are
/// not wired in the .dfm; a candidate is silent when its name occurs in the unit text
/// beyond its field declaration, or (index available) is referenced anywhere -- by its field
/// symbol, or unresolved by name; a reference bound to another symbol does not count (1.68 G-69).
function CheckUnconnected(const ACtx: TV151FileCtx; const U: TPasUnit; const ADfm: TDfmDoc;
  ACls: Integer; const ACounts: TUcIdentCounts): TArray<TLintFinding>;
var
  Lines: TArray<string>;
  Cand : TList<Integer>;
  Names: TList<string>;
begin
  Result:= nil;
  Lines:= ReadSourceFileLines(ACtx.DfmPath);  // LoadDfm just read it; a failure is logged by the dispatcher
  Cand := TList<Integer>.Create;
  Names:= TList<string>.Create;
  try
    var WantControls: Boolean:= ACtx.Wants(RULE_UNCONNECTED_CONTROL);
    var WantCommands: Boolean:= ACtx.Wants(RULE_COMMAND_DOES_NOTHING) and HasWorkingCommand(ADfm, Lines);
    for var I: Integer:= 1 to High(ADfm.Nodes) do
    begin
      var N: TDfmNode:= ADfm.Nodes[I];
      if (N.Kind <> dnkObject) or N.InInline or (N.Name = '') then Continue;
      if not UcIsDefaultEventClass(N.CompClass) or UcNodeWiredInDfm(ADfm, I, Lines) then Continue;
      if not (if UcIsCommandClass(N.CompClass) then WantCommands else WantControls) or IsSwitchedOff(N) or IsUnlinkedBarItem(N, Lines) then Continue;
      var FieldIdx: Integer:= if ACls >= 0 then U.Classes[ACls].FieldIndex(N.Name) else -1;
      var Baseline: Integer:= if FieldIdx >= 0 then 1 else 0;
      if UcIdentCount(ACounts, N.Name) > Baseline then Continue;
      if IsReachedOtherwise(UnitText(U), N, Lines) then Continue;
      Cand.Add(I);
      Names.Add(N.Name);
    end;
    if Cand.Count = 0 then Exit;
    { 1.68 G-69: by symbol where the index binds the reference, so another form's same-named
      control no longer hides this one }
    var Used: TArray<Boolean>:= if (ACtx.Store <> nil) and (ACtx.FileId <> 0)
      then UcControlsReferenced(ACtx.Store, ACtx.Path, ADfm.Nodes[0].CompClass, Names.ToArray)
      else UsedInIndex(ACtx, Names);
    for var I: Integer:= 0 to Cand.Count - 1 do
    begin
      if Used[I] then Continue;
      var N: TDfmNode:= ADfm.Nodes[Cand[I]];
      var IsCommand: Boolean:= UcIsCommandClass(N.CompClass);
      var Rule: string:= if IsCommand then RULE_COMMAND_DOES_NOTHING else RULE_UNCONNECTED_CONTROL;
      var Msg: string:= Format(if IsCommand
        then '%s: nothing happens when the user clicks this %s: it has no click event, no Action, no ModalResult and no use in code. '
          + 'Connect it or remove it'
        else '%s: %s has no event handler, no Action, no data binding and no reference in code '
          + '-- the control does nothing; bind an event or an Action, or remove it', [N.Name, N.CompClass]);
      var FieldIdx: Integer:= if ACls >= 0 then U.Classes[ACls].FieldIndex(N.Name) else -1;
      Result:= Result + [if FieldIdx >= 0
        then MakeFinding(Rule, ACtx.Path, U.Classes[ACls].Fields[FieldIdx].Line,
          U.Classes[ACls].Fields[FieldIdx].Col, SEV_WARNING, Msg)
        else MakeFinding(Rule, ACtx.DfmPath, N.Line, N.Col, SEV_WARNING, Msg)];
    end;
  finally
    Names.Free;
    Cand.Free;
  end;
end;

/// hanging-handler: candidates are the form class's implemented methods with a
/// `Sender: TObject` parameter whose name the .dfm does not bind; a candidate is silent
/// when its name occurs in the unit text beyond its declaration and implementation
/// header (two per overload), or (index available) is referenced anywhere by name,
/// which includes the event-binding rows of every indexed form file.
function CheckHanging(const ACtx: TV151FileCtx; const U: TPasUnit; const ADfm: TDfmDoc;
  ACls: Integer; const ACounts: TUcIdentCounts): TArray<TLintFinding>;
var
  Cand : TList<Integer>;
  Names: TList<string>;
begin
  Result:= nil;
  if ACls < 0 then Exit;
  var Cls: string:= U.Classes[ACls].Name;
  var Bound: TArray<string>:= ADfm.HandlerNames;
  Cand := TList<Integer>.Create;
  Names:= TList<string>.Create;
  try
    for var I: Integer:= 0 to High(U.Routines) do
    begin
      var R: TPasRoutine:= U.Routines[I];
      if not SameText(R.OwnerClass, Cls) or not R.SenderObj or R.IsCtor or R.Body.IsNull then Continue;
      var Lower: string:= LowerCase(R.Name);
      var IsBound: Boolean:= False;
      for var B in Bound do
        if B = Lower then IsBound:= True;
      if IsBound then Continue;
      var Overloads: Integer:= 0;
      for var R2 in U.Routines do
        if SameText(R2.OwnerClass, Cls) and SameText(R2.Name, R.Name) then Inc(Overloads);
      if UcIdentCount(ACounts, R.Name) > 2 * Overloads then Continue;
      Cand.Add(I);
      Names.Add(R.Name);
    end;
    if Cand.Count = 0 then Exit;
    var Used: TArray<Boolean>:= UsedInIndex(ACtx, Names);
    for var I: Integer:= 0 to Cand.Count - 1 do
    begin
      if Used[I] then Continue;
      var R: TPasRoutine:= U.Routines[Cand[I]];
      Result:= Result + [MakeFinding(RULE_HANGING_HANDLER, ACtx.Path, R.Line, R.Col, SEV_WARNING,
        Format('%s.%s looks like an event handler (Sender: TObject) but no form file binds it and no code '
        + 'assigns, passes or calls it -- bind it to an event or remove it', [Cls, R.Name]))];
    end;
  finally
    Names.Free;
    Cand.Free;
  end;
end;

class function TV152UNCONNRules.CheckDfm(const ACtx: TV151FileCtx): TArray<TLintFinding>;
begin
  Result:= nil;
  var WantU: Boolean:= ACtx.Wants(RULE_UNCONNECTED_CONTROL) or ACtx.Wants(RULE_COMMAND_DOES_NOTHING);
  var WantH: Boolean:= ACtx.Wants(RULE_HANGING_HANDLER);
  if not (WantU or WantH) then Exit;
  var Dfm: TDfmDoc:= LoadDfm(ACtx.DfmPath);
  if Dfm.IsEmpty then Exit;
  var U: TPasUnit:= LoadPas(ACtx.Path);
  if not U.Ok then Exit;
  var Cls: Integer:= U.ClassIndex(Dfm.Nodes[0].CompClass);
  var Counts: TUcIdentCounts:= UcCountIdents(UnitText(U));
  try
    if WantU then Result:= Result + CheckUnconnected(ACtx, U, Dfm, Cls, Counts);
    if WantH then Result:= Result + CheckHanging(ACtx, U, Dfm, Cls, Counts);
  finally
    Counts.Free;
  end;
end;

class function TV152UNCONNRules.CheckRawBytes(const ACtx: TV151FileCtx; const AFilePath: string; const ABytes: TBytes): TArray<TLintFinding>;  // dl:ok unused-parameter@fbae -- REVIEWED 2026-11-17 v152 FRAME: fixed TV151 frame hook signature; the lane stub has no rule yet (the owning lane drops this marker once it reads the parameter)
begin
  Result:= nil;
end;

class function TV152UNCONNRules.CheckProject(const ACtx: TV151ProjectCtx): TArray<TLintFinding>;  // dl:ok unused-parameter@54e9 -- REVIEWED 2026-11-17 v152 FRAME: fixed TV151 frame hook signature; the lane stub has no rule yet (the owning lane drops this marker once it reads the parameter)
begin
  Result:= nil;
end;

end.
