unit DRagLint.V152.UNCONN.Support;

{ Wave v152 lane UNCONN -- helpers of DRagLint.V152.UNCONN (private to the lane).
  The .dfm and .pas models come from DRagLint.V151.DFMA.Support (LoadDfm /
  LoadPas); this unit adds only what the two rules need on top of them:
  * the default-event control table of ruling D12 and the "is this node wired
    in its own form file" test (event, Action, data binding, LiveBindings ...);
  * identifier counts over the raw unit text (the evidence when no index is
    available, and for FindComponent('Name') strings that no index records);
  * the by-name reference count across the project index. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Interfaces
  , DRagLint.V151.DFMA.Support
  ;

type
  /// <summary>Lower-case identifier -> number of occurrences in one source text.</summary>
  /// <remarks>
  /// Counts every identifier-shaped token, including those inside string
  /// literals and comments: a name in `FindComponent('btnOk')` or in a comment counts
  /// as a use. Over-counting only silences a finding, never adds one.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V152.UNCONN.Support.pas) ?, DRagLint.V152.UNCONN.CheckHanging (DRagLint.V152.UNCONN.pas) ?, DRagLint.V152.UNCONN.CheckUnconnected (DRagLint.V152.UNCONN.pas) ?, DRagLint.V152.UNCONN.Support.UcCountIdents (DRagLint.V152.UNCONN.Support.pas), DRagLint.V152.UNCONN.Support.UcIdentCount (DRagLint.V152.UNCONN.Support.pas) ? (+1 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TUcIdentCounts = TDictionary<string, Integer>;

/// <summary>True when AClass is a control class with a default event that ruling D12
/// reports (buttons, menu and toolbar items, check / radio boxes, edits, combos, lists; since
/// 1.68 also list / tree views, grids, data-aware editors and more DevExpress editors).</summary>
/// <param name="AClass">The .dfm class name, e.g. TButton; compared case-insensitively.</param>
/// <returns>False for every passive class (labels, panels, bevels, layout items ...).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V152.UNCONN.CheckUnconnected (DRagLint.V152.UNCONN.pas)</para>
/// <para>Calls: System.SysUtils.LowerCase/1</para>
/// <para>Returns: False</para>
/// <para>Effect-free (proven)</para>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UcIsDefaultEventClass(const AClass: string): Boolean;

/// <summary>True when AClass is a command: a push button, a tool button, a menu item or a bar button.</summary>
/// <param name="AClass">The class name in the form file; compared case-insensitively.</param>
/// <returns>False for a radio button and for every input control.</returns>
function UcIsCommandClass(const AClass: string): Boolean;

/// <summary>True when node AIndex of ADfm is wired inside its own form file, or is a
/// variant that never acts on its own.</summary>
/// <param name="ADfm">The loaded form file.</param>
/// <param name="AIndex">Index of the node in ADfm.Nodes.</param>
/// <param name="ALines">The lines of the same .dfm (string values such as Caption are '' in the
/// node model, so a separator caption is read from its line); may be empty.</param>
/// <returns>True for: any On* event property; Action; DataSource / DataField / DataBinding.*;
/// ModalResult other than 0 / mrNone; a BitBtn Kind; a DropdownMenu / DropDownMenu / MenuItem;
/// a node with child nodes (a sub-menu); a separator menu item (Caption '-') or tool button
/// (Style tbsSeparator / tbsDivider); a memo that shows a text of its own (Lines.Strings) and an input control that is
/// ReadOnly: they are there to be read; and a node named by another node's LiveBindings
/// property (Control, Component, SourceComponent, ControlComponent).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V152.UNCONN.CheckUnconnected (DRagLint.V152.UNCONN.pas), DRagLint.V152.UNCONN.HasWorkingCommand (DRagLint.V152.UNCONN.pas)</para>
/// <para>Calls: DRagLint.V151.DFMA.Support.LastSegment, DRagLint.V152.UNCONN.Support.OwnPropsWire, System.SysUtils.SameText/2, System.SysUtils.Trim</para>
/// <para>Returns: False</para>
/// <seealso cref="DRagLint.V151.DFMA.Support.LastSegment"/>
/// <seealso cref="DRagLint.V152.UNCONN.Support.OwnPropsWire"/>
/// <seealso cref="System.SysUtils.SameText"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UcNodeWiredInDfm(const ADfm: TDfmDoc; AIndex: Integer; const ALines: TArray<string>): Boolean;

/// <summary>Counts the identifier tokens of AText.</summary>
/// <param name="AText">Source text of a unit (any decoding that keeps ASCII intact).</param>
/// <returns>A new dictionary keyed by the lower-case identifier; the caller frees it.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V152.UNCONN.TV152UNCONNRules.CheckDfm (DRagLint.V152.UNCONN.pas)</para>
/// <para>Calls: Copy, DRagLint.V152.UNCONN.Support.IsIdentChar, System.Generics.Collections.TDictionary.Add, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.SetItem, System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.CharInSet/2, System.SysUtils.LowerCase/1</para>
/// <para>Returns: TUcIdentCounts.Create</para>
/// <para>Complexity: 10 (cyclomatic, outer body), 22 lines (full implementation)</para>
/// <para>Owns returned: new (caller owns)</para>
/// <seealso cref="DRagLint.V152.UNCONN.Support.IsIdentChar"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Add"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <seealso cref="System.Generics.Collections.TDictionary.SetItem"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UcCountIdents(const AText: string): TUcIdentCounts;

/// <summary>Number of occurrences of AName in ACounts (0 when absent).</summary>
/// <param name="ACounts">Counts from UcCountIdents; must not be nil.</param>
/// <param name="AName">Identifier; compared case-insensitively.</param>
/// <returns>The count.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V152.UNCONN.CheckHanging (DRagLint.V152.UNCONN.pas), DRagLint.V152.UNCONN.CheckUnconnected (DRagLint.V152.UNCONN.pas)</para>
/// <para>Calls: System.Generics.Collections.TDictionary.TryGetValue, System.SysUtils.LowerCase/1</para>
/// <para>Returns: 0</para>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <seealso cref="System.SysUtils.LowerCase"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UcIdentCount(const ACounts: TUcIdentCounts; const AName: string): Integer;

/// <summary>For each name, True when the project index holds at least one reference
/// whose name is that name, in any file and of any kind (code read, write, call,
/// member access, and the event-binding rows the indexer writes for .dfm On* lines).</summary>
/// <param name="AStore">Project index; must not be nil.</param>
/// <param name="ANames">Names to look up; one indexed query for all of them.</param>
/// <returns>One flag per name, same order.</returns>
/// <remarks>
/// By name, not by resolved symbol: a homonym anywhere in the project counts as
/// a use. That keeps both rules on the silent side when resolution is incomplete.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V152.UNCONN.Support.UcControlsReferenced (DRagLint.V152.UNCONN.Support.pas), DRagLint.V152.UNCONN.UsedInIndex (DRagLint.V152.UNCONN.pas)</para>
/// <para>Calls: DRagLint.Core.Interfaces.ISymbolStore.CountCallerSitesByNames</para>
/// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.CountCallerSitesByNames"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function UcNamesReferenced(const AStore: ISymbolStore; const ANames: TArray<string>): TArray<Boolean>;

/// <summary>For each control name of one form: True when the project index references that
/// control -- by symbol where the index can tell (1.68 G-69), by name otherwise.</summary>
/// <param name="AStore">The project index; must not be nil.</param>
/// <param name="APath">The form unit (.pas) as the index records it.</param>
/// <param name="AFormClass">The form class the .dfm root names (TMyForm); '' = no class known.</param>
/// <param name="ANames">Control names of that form.</param>
/// <returns>One flag per name, same order.</returns>
/// <remarks>
/// Starts from <see cref="UcNamesReferenced"/>. For a name with references, when the index
/// holds the form class of APath and its field of that name, a reference counts only when it is
/// bound to that field (a use from code, a descendant form or another unit) or bound to nothing
/// (unresolved -- kept on the silent side). A reference the index bound to ANOTHER symbol -- the
/// same-named control of another form -- no longer hides a dead control. Without the class or
/// the field in the index the by-name answer stands. Read-only.
/// </remarks>
function UcControlsReferenced(const AStore: ISymbolStore; const APath, AFormClass: string;
  const ANames: TArray<string>): TArray<Boolean>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Math
  , DRagLint.Core.Model
  , DRagLint.V151.Dfm.Common
  ;

const
  { Ruling D12: controls whose purpose is an event (their default event). Lower case. The second
    block is 1.68 G-69 (list / tree views, grids, data-aware editors -- wired by DataSource /
    DataField / DataBinding -- and more DevExpress editors and bar items). }
  DEFAULT_EVENT_CLASSES: array[0..103] of string = (
    'tbutton', 'tbitbtn', 'tspeedbutton', 'ttoolbutton', 'tmenuitem',
    'tcheckbox', 'tradiobutton', 'tradiogroup', 'tedit', 'tmaskedit',
    'tlabelededit', 'tbuttonededit', 'tmemo', 'trichedit', 'tcombobox',
    'tcomboboxex', 'tlistbox', 'tchecklistbox', 'tspinedit', 'ttrackbar',
    'tdatetimepicker', 'tupdown', 'tcxbutton', 'tcxcheckbox',
    'tcxradiobutton', 'tcxradiogroup', 'tcxtextedit', 'tcxmaskedit', 'tcxmemo',
    'tcxcombobox', 'tcxspinedit', 'tcxdateedit', 'tcxcurrencyedit', 'tcxcalcedit',
    'tcxbuttonedit', 'tcxlookupcombobox', 'tcxchecklistbox', 'tcxlistbox', 'tcxtrackbar',
    'tcxtimeedit', 'tcxcheckcombobox', 'tcxhyperlinkedit', 'tdxbarbutton', 'tdxbarlargebutton',
    'tdxbarcombo', 'tdxbaredit',
    'tlistview', 'ttreeview', 'tcolorbox', 'tscrollbar', 'thotkey', 'ttoggleswitch', 'tsearchbox',
    'tnumberbox', 'tstringgrid', 'tdrawgrid', 'tvaluelisteditor', 'tbuttongroup', 'tcategorybuttons',
    'tdbedit', 'tdbmemo', 'tdbcombobox', 'tdbcheckbox', 'tdbradiogroup', 'tdblistbox',
    'tdblookupcombobox', 'tdblookuplistbox', 'tdbrichedit', 'tdbgrid', 'tdbnavigator',
    'tcximagecombobox', 'tcxblobedit', 'tcxpopupedit', 'tcxextlookupcombobox', 'tcxcolorcombobox',
    'tcxfontnamecombobox', 'tcxmruedit', 'tcxrichedit', 'tcxspinbutton', 'tcxzoomtrackbar',
    'tcxlistview', 'tcxtreeview', 'tcxcheckgroup', 'tcxdbtextedit', 'tcxdbmaskedit', 'tcxdbmemo',
    'tcxdbcombobox', 'tcxdbcheckbox', 'tcxdbradiogroup', 'tcxdbspinedit', 'tcxdbdateedit',
    'tcxdbcurrencyedit', 'tcxdbcalcedit', 'tcxdbbuttonedit', 'tcxdblookupcombobox',
    'tcxdbimagecombobox', 'tcxdbtimeedit', 'tcxdbcheckcombobox', 'tcxdbblobedit', 'tcxdbrichedit',
    'tdxbarspinedit', 'tdxbardatecombo', 'tcxbaredititem', 'tdxtoggleswitch');

  { Properties of ANOTHER node that bind this control (LiveBindings links). Lower case. }
  BINDING_REF_PROPS: array[0..3] of string = ('control', 'component', 'sourcecomponent', 'controlcomponent');

  { Push buttons, tool buttons and menu items. Lower case. }
  COMMAND_CLASSES: array[0..7] of string = ('tbutton', 'tbitbtn', 'tspeedbutton', 'ttoolbutton', 'tmenuitem', 'tcxbutton',
    'tdxbarbutton', 'tdxbarlargebutton');

  { Own properties that wire a control whatever their value. Lower case. }
  WIRING_PROPS: array[0..4] of string = ('action', 'datasource', 'datafield', 'dropdownmenu', 'menuitem');

function UcIsDefaultEventClass(const AClass: string): Boolean;
begin
  var L: string:= LowerCase(AClass);
  for var C in DEFAULT_EVENT_CLASSES do
    if C = L then Exit(True);
  Result:= False;
end;

function UcIsCommandClass(const AClass: string): Boolean;
begin
  Result:= MatchText(AClass, COMMAND_CLASSES);
end;

/// True when P holds the lines of a memo and they are more than the name the designer wrote there.
function ShowsText(const N: TDfmNode; const P: TDfmProp; const ALines: TArray<string>): Boolean;
begin
  Result:= SameText(P.Name, 'Lines.Strings') and InRange(P.Line, 1, Length(ALines) - 1)
    and not SameText(Trim(ALines[P.Line]), QuotedStr(N.Name) + ')');
end;

/// True when the value of a ModalResult property means "closes the modal form".
function ModalResultActs(const AValue: string): Boolean;
begin
  var V: string:= Trim(AValue);
  Result:= (V <> '') and (V <> '0') and not SameText(V, 'mrNone');
end;

/// True when node N has a property that wires it (see UcNodeWiredInDfm).
/// True when the Caption property P of a node is the menu separator '-'; the node model
/// keeps string values as '', so the .dfm line itself is read.
function IsSeparatorCaption(const P: TDfmProp; const ALines: TArray<string>): Boolean;
begin
  Result:= InRange(P.Line, 1, Length(ALines)) and SameText(Trim(ALines[P.Line - 1]), 'Caption = ''-''');
end;

/// True when the one property P of node N wires the node (see UcNodeWiredInDfm).
function PropWires(const N: TDfmNode; const P: TDfmProp; const ALines: TArray<string>): Boolean;  // dl:ok too-many-exit-points@97d7 -- REVIEWED 2026-12-27 UIRULES311C: one guard clause per property that wires a control
begin
  var Name: string:= LowerCase(P.Name);
  var Last: string:= LowerCase(LastSegment(P.Name));
  var V   : string:= Trim(P.Value);
  if StartsStr('on', Last) and (Length(Last) > 2) then Exit(V <> '');
  if MatchStr(Name, WIRING_PROPS) or StartsStr('databinding.', Name) then Exit(True);
  if ShowsText(N, P, ALines) or ((Name = 'readonly') and SameText(V, 'True')) then Exit(True);
  if Name = 'modalresult' then Exit(ModalResultActs(V));
  if Name = 'kind' then Exit(SameText(N.CompClass, 'TBitBtn'));
  if Name = 'style' then Exit(SameText(V, 'tbsSeparator') or SameText(V, 'tbsDivider'));
  Result:= (Name = 'caption') and IsSeparatorCaption(P, ALines);
end;

/// True when node N has a property that wires it (see UcNodeWiredInDfm).
function OwnPropsWire(const N: TDfmNode; const ALines: TArray<string>): Boolean;
begin
  for var P in N.Props do
    if PropWires(N, P, ALines) then Exit(True);
  Result:= False;
end;

function UcNodeWiredInDfm(const ADfm: TDfmDoc; AIndex: Integer; const ALines: TArray<string>): Boolean;
begin
  var N: TDfmNode:= ADfm.Nodes[AIndex];
  if OwnPropsWire(N, ALines) then Exit(True);
  for var I: Integer:= 0 to High(ADfm.Nodes) do
  begin
    if ADfm.Nodes[I].Parent = AIndex then Exit(True);  // a sub-menu / container item
    if I = AIndex then Continue;
    for var P in ADfm.Nodes[I].Props do
      for var B in BINDING_REF_PROPS do
        if SameText(LastSegment(P.Name), B) and SameText(Trim(P.Value), N.Name) then Exit(True);
  end;
  Result:= False;
end;

/// True for A-Z, a-z, 0-9 and underscore.
function IsIdentChar(C: Char): Boolean;
begin
  Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

function UcCountIdents(const AText: string): TUcIdentCounts;
begin
  Result:= TUcIdentCounts.Create;
  var I: Integer:= 1;
  var Len: Integer:= Length(AText);
  while I <= Len do
  begin
    if IsIdentChar(AText[I]) and not CharInSet(AText[I], ['0'..'9']) then
    begin
      var S: Integer:= I;
      while (I <= Len) and IsIdentChar(AText[I]) do Inc(I);
      var Key: string:= LowerCase(Copy(AText, S, I - S));
      var N: Integer;
      if Result.TryGetValue(Key, N) then Result[Key]:= N + 1
      else Result.Add(Key, 1);
    end
    else if CharInSet(AText[I], ['0'..'9']) then
    begin
      while (I <= Len) and IsIdentChar(AText[I]) do Inc(I);  // a number with a suffix is not an identifier
    end
    else Inc(I);
  end;
end;

function UcIdentCount(const ACounts: TUcIdentCounts; const AName: string): Integer;
begin
  if not ACounts.TryGetValue(LowerCase(AName), Result) then Result:= 0;
end;

function UcNamesReferenced(const AStore: ISymbolStore; const ANames: TArray<string>): TArray<Boolean>;
begin
  SetLength(Result, Length(ANames));
  if Length(ANames) = 0 then Exit;
  var Counts: TArray<Integer>:= AStore.CountCallerSitesByNames(ANames);
  for var I: Integer:= 0 to High(ANames) do
    Result[I]:= (I <= High(Counts)) and (Counts[I] > 0);
end;

/// The id of field AName of class AFormClass among the symbols of one file; 0 when the
/// index does not hold both.
function FormFieldId(const ASyms: TArray<TSymbol>; const AFormClass, AName: string): Int64;
begin
  Result:= 0;
  var ClassId: Int64:= 0;
  for var S: TSymbol in ASyms do
    if (S.Kind in [skClass, skForm]) and SameText(S.Name, AFormClass) then
    begin
      ClassId:= S.Id;
      Break;
    end;
  if ClassId = 0 then Exit;
  for var S: TSymbol in ASyms do
    if (S.ParentId = ClassId) and SameText(S.Name, AName) then Exit(S.Id);
end;

/// True when one of ARefs is bound to AFieldId or to nothing (unresolved).
function RefsReachField(const ARefs: TArray<TReference>; AFieldId: Int64): Boolean;
begin
  for var R: TReference in ARefs do
    if (R.SymbolId = 0) or (R.SymbolId = AFieldId) then Exit(True);
  Result:= False;
end;

function UcControlsReferenced(const AStore: ISymbolStore; const APath, AFormClass: string;
  const ANames: TArray<string>): TArray<Boolean>;
begin
  Result:= UcNamesReferenced(AStore, ANames);
  if AFormClass = '' then Exit;
  var Syms: TArray<TSymbol>:= nil;
  var Loaded: Boolean:= False;
  for var I: Integer:= 0 to High(ANames) do
  begin
    if not Result[I] then Continue;
    if not Loaded then
    begin
      Syms:= AStore.FindSymbolsByFile(APath);
      Loaded:= True;
    end;
    var FieldId: Int64:= FormFieldId(Syms, AFormClass, ANames[I]);
    if FieldId <> 0 then Result[I]:= RefsReachField(AStore.FindCallersByName(ANames[I]), FieldId);
  end;
end;

end.
