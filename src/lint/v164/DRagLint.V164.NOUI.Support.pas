unit DRagLint.V164.NOUI.Support;

{ Wave v164 (1.64.0-alpha) lane NOUI -- the checks behind form-no-ui-path (PLAN-RULES-165 D1).
  The navigation facts come from the forms-csv walker (DRagLint.FormsMap.GenerateFormsCsv, the
  same algorithm the tester CSV uses); this unit only reads its unresolved rows back and removes
  the forms a class registry, a by-name lookup or the .dpr itself can open. }

interface

uses
  System.SysUtils
  , System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.Core.Interfaces
  ;

const
  /// <summary>Rule id: a form of the program that no menu / click path from the main form reaches.</summary>
  RULE_FORM_NO_UI_PATH = 'form-no-ui-path';

type
  /// <summary>One forms-csv row the walker marked unresolved and that is not a declared popup form.</summary>
  /// <remarks>
  /// Value type; built by TNoUiPath.UnresolvedRows.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V164.NOUI.Support.pas) ?, DRagLint.V164.NOUI.Support.TNoUiPath.MessageFor (DRagLint.V164.NOUI.Support.pas) ?, DRagLint.V164.NOUI.Support.TNoUiPath.Run (DRagLint.V164.NOUI.Support.pas) ?, DRagLint.V164.NOUI.Support.TNoUiPath.UnresolvedRows (DRagLint.V164.NOUI.Support.pas)</para>
  /// <para>Used in units: DRagLint.V164.NOUI.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TNoUiRow = record
    /// <summary>Design-time form name (frmX), the CSV "Form" cell.</summary>
    FormName : string;
    /// <summary>Unit basename without extension, the CSV "Unit" cell.</summary>
    UnitName : string;
    /// <summary>True when some form opens it but no chain of those reaches the main form.</summary>
    HasCaller: Boolean;
    /// <summary>The CSV "How to open" cell (names the unreachable caller when HasCaller).</summary>
    How      : string;
  end;

  /// <summary>form-no-ui-path: reads the forms-csv walker's verdict and filters the possible callers
  /// the walker cannot see (PLAN-RULES-165 D1 exclusions a, b and d; c is the walker's handler-only).</summary>
  /// <remarks>
  /// Stateless; class methods only. Not thread-safe only in the sense that Run opens its
  /// own connections to the index through GenerateFormsCsv.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.V164.NOUI.Support.TNoUiPath.Run (DRagLint.V164.NOUI.Support.pas), DRagLint.V164.NOUI.TV164NoUiRules.CheckProject (DRagLint.V164.NOUI.pas)</para>
  /// <para>Used in units: DRagLint.V164.NOUI</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TNoUiPath = class  // dl:ok high-response@fe64 -- one rule's whole check (CSV read, registry scan, dpr scan, findings); splitting it spreads one algorithm over two classes
  public
    /// <summary>Splits RFC 4180 CSV text (the forms-csv dialect: CRLF rows, quoted cells, doubled
    /// quotes) into records of cells.</summary>
    /// <param name="AText">CSV text.</param>
    /// <returns>One array of cells per record; a trailing empty line yields no record.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.NOUI.Support.TNoUiPath.UnresolvedRows (DRagLint.V164.NOUI.Support.pas)</para>
    /// <para>Calls: DRagLint.V164.NOUI.Support.TNoUiPath.ParseCsv.EndCell, DRagLint.V164.NOUI.Support.TNoUiPath.ParseCsv.EndRow, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/0, System.SysUtils.TStringBuilder.GetLength</para>
    /// <para>Returns: Rows.ToArray</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 60 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.ParseCsv.EndCell"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.ParseCsv.EndRow"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="System.SysUtils.TStringBuilder.Append"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ParseCsv(const AText: string): TArray<TArray<string>>; static;
    /// <summary>The rows of a forms-csv text whose Confidence is "unresolved", minus the popup forms
    /// the project declares (their Notes cell carries the popup note instead of "no caller found").</summary>
    /// <param name="ACsv">The text GenerateFormsCsv returned.</param>
    /// <returns>The rows to judge; empty when the header is not a forms-csv header or no root form
    /// was detected (then every form reads unresolved and none of them is a finding).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.NOUI.Support.TNoUiPath.Run (DRagLint.V164.NOUI.Support.pas)</para>
    /// <para>Calls: Default, DRagLint.V164.NOUI.Support.TNoUiPath.ParseCsv, DRagLint.V164.NOUI.Support.TNoUiPath.UnresolvedRows.Col, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.StrUtils.ContainsText, System.StrUtils.StartsText, System.SysUtils.SameText/2</para>
    /// <para>Returns: nil; Found.ToArray</para>
    /// <para>Complexity: 14 (cyclomatic, outer body), 43 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.ParseCsv"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.UnresolvedRows.Col"/>
    /// <seealso cref="System.Generics.Collections.TList.Add"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function UnresolvedRows(const ACsv: string): TArray<TNoUiRow>; static;
    /// <summary>Marks every class of AClasses that AText uses as a metaclass VALUE or names in a string
    /// literal: an element of a class array / list, an argument of RegisterClass / a factory / a
    /// TFormClass parameter, the right side of :=, a RegisterType / Resolve generic argument, or a
    /// literal 'TfrmX' (FindClass / GetClass by name).</summary>
    /// <param name="AText">Source text with comments blanked (StripPasCommentsKeepLayout).</param>
    /// <param name="AClasses">Case-insensitive class-name keys; a key found in such a use gets True.
    /// Owned by the caller.</param>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.SetItem</exception>
    /// <remarks>
    /// Not a use: a type annotation (": TfrmX", "array of TfrmX", "is" / "as"), member
    /// access ("TfrmX.Create", which the walker traces), the heritage "class(TfrmX)", a type-only
    /// generic argument ("TList&lt;TfrmX&gt;") and Application.CreateForm (the walker's root
    /// detection).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.NOUI.Support.TNoUiPath.Run (DRagLint.V164.NOUI.Support.pas)</para>
    /// <para>Calls: Copy, DRagLint.V164.NOUI.Support.IsIdentChar, DRagLint.V164.NOUI.Support.IsIdentStart, DRagLint.V164.NOUI.Support.IsValueContext, System.Generics.Collections.TDictionary.ContainsKey, System.Generics.Collections.TDictionary.SetItem, System.SysUtils.CharInSet/2, System.SysUtils.Trim</para>
    /// <para>Complexity: 17 (cyclomatic, outer body), 38 lines (full implementation)</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.NOUI.Support.IsIdentChar"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.IsIdentStart"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.IsValueContext"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.ContainsKey"/>
    /// <seealso cref="System.Generics.Collections.TDictionary.SetItem"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class procedure MarkRegistryUses(const AText: string; const AClasses: TDictionary<string, Boolean>); static;
    /// <summary>True when the .dpr shows the form itself: "frmX.Show" / "frmX.ShowModal" or
    /// "TfrmX.Create" in the program body (a splash or login form).</summary>
    /// <param name="ADprText">The .dpr text with comments blanked.</param>
    /// <param name="AFormName">Design-time form name.</param>
    /// <param name="AFormClass">Form class name.</param>
    /// <returns>True when the .dpr creates or shows the form.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.NOUI.Support.TNoUiPath.Run (DRagLint.V164.NOUI.Support.pas)</para>
    /// <para>Returns: ((AFormName &lt;&gt; '') and TRegEx.IsMatch(ADprText, '\b' + AFormName + '\s*\.\s*Show', [roIgnoreCase]))</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.IsProgramDpr"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.MarkRegistryUses"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.MessageFor"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.ParseCsv"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.Run"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function ShownFromDpr(const ADprText, AFormName, AFormClass: string): Boolean; static;
    /// <summary>True when the text (comments blanked) starts with the reserved word program.</summary>
    /// <param name="ADprText">The .dpr text with comments blanked.</param>
    /// <returns>False for a library or package source.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.NOUI.Support.TNoUiPath.Run (DRagLint.V164.NOUI.Support.pas)</para>
    /// <para>Calls: DRagLint.V164.NOUI.Support.IsIdentChar, System.StrUtils.StartsText, System.SysUtils.TrimLeft</para>
    /// <para>Returns: StartsText(WORD_PROGRAM, T) and ((Length(T) = Length(WORD_PROGRAM)) or not IsIdentChar(T[Length(WORD_PROGRAM) + 1]))</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.V164.NOUI.Support.IsIdentChar"/>
    /// <seealso cref="System.StrUtils.StartsText"/>
    /// <seealso cref="System.SysUtils.TrimLeft"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.MarkRegistryUses"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.MessageFor"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function IsProgramDpr(const ADprText: string): Boolean; static;
    /// <summary>The finding message for one row.</summary>
    /// <param name="ARow">The unresolved row.</param>
    /// <param name="AFormClass">Its form class.</param>
    /// <returns>The message text.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.V164.NOUI.Support.TNoUiPath.Run (DRagLint.V164.NOUI.Support.pas)</para>
    /// <para>Calls: System.SysUtils.Format/2</para>
    /// <para>Returns: Format('Form %s (%s): no menu/click path found %s', [ARow.FormName, AFormClass, Why]) + ADVICE</para>
    /// <para>Directives: static</para>
    /// <seealso cref="System.SysUtils.Format"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.IsProgramDpr"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.MarkRegistryUses"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.ParseCsv"/>
    /// <seealso cref="DRagLint.V164.NOUI.Support.TNoUiPath.Run"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function MessageFor(const ARow: TNoUiRow; const AFormClass: string): string; static;
    /// <summary>Runs the rule over one program: forms-csv walker, then the exclusions, then one
    /// finding per remaining form on its class declaration.</summary>
    /// <param name="AStore">The project index (not nil); its DbPath feeds the walker.</param>
    /// <param name="AProjectPath">The run's --project (.dproj or .dpr) or ''.</param>
    /// <param name="AFiles">The files lint-all walked; their .pas / .dpr are scanned for registry uses,
    /// and the one .dpr among them stands in for an empty AProjectPath.</param>
    /// <returns>Findings; nil when the project is not a program, has no forms, no root form or the
    /// walker fails (the failure is written to stderr, never raised).</returns>
    /// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.Add</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas) ?, DRagLint.V164.NOUI.TV164NoUiRules.CheckProject (DRagLint.V164.NOUI.pas)</para>
    /// <para>Calls: Default, DRagLint.Core.Encoding.ReadSourceFileText, DRagLint.Core.Interfaces.ISymbolStore.DbPath, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByKind, DRagLint.Core.Interfaces.ISymbolStore.GetFilePath, DRagLint.FormsMap.GenerateFormsCsvReadOnly, DRagLint.Lint.ProjectChecks.Parse.StripPasCommentsKeepLayout, DRagLint.V164.NOUI.Support.ResolveDpr, DRagLint.V164.NOUI.Support.TNoUiPath.IsProgramDpr, DRagLint.V164.NOUI.Support.TNoUiPath.MarkRegistryUses (+13 more)</para>
    /// <para>Returns: nil; Found.ToArray</para>
    /// <para>Complexity: 21 (cyclomatic, outer body), 84 lines (full implementation)</para>
    /// <para>Catches: Exception (swallowed)</para>
    /// <para>Touches: file system</para>
    /// <para>Directives: static</para>
    /// <seealso cref="DRagLint.Core.Encoding.ReadSourceFileText"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.DbPath"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByKind"/>
    /// <seealso cref="DRagLint.Core.Interfaces.ISymbolStore.GetFilePath"/>
    /// <seealso cref="DRagLint.FormsMap.GenerateFormsCsvReadOnly"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    class function Run(const AStore: ISymbolStore; const AProjectPath: string; const AFiles: TArray<string>): TArray<TLintFinding>; static;
  end;

implementation

uses
  System.StrUtils
  , System.Generics.Defaults
  , System.IOUtils
  , System.RegularExpressions
  , DRagLint.Core.Encoding
  , DRagLint.FormsMap
  , DRagLint.Lint.ProjectChecks.Parse
  ;

const
  CONF_UNRESOLVED  = 'unresolved';
  NOTE_NO_CALLER   = 'no caller found';
  NOTE_FOUND_BY    = 'found by:';
  HOW_NO_ROOT      = '(no root form detected)';
  COL_FORM         = 'Form';
  COL_UNIT         = 'Unit';
  COL_HOW          = 'How to open';
  COL_CONFIDENCE   = 'Confidence';
  COL_NOTES        = 'Notes';
  SYMBOL_LIMIT     = 1000000; // dl:ok unreadable-literal@a4b0 -- sanity cap on a kind listing, not a magnitude to read
  WORD_PROGRAM     = 'program';

class function TNoUiPath.ParseCsv(const AText: string): TArray<TArray<string>>;
var
  Rows : TList<TArray<string>>;
  Cells: TList<string>;
  Cell : TStringBuilder;
  I    : Integer;
  InQ  : Boolean;

  procedure EndCell;
  begin
    Cells.Add(Cell.ToString);
    Cell.Clear;
  end;

  procedure EndRow;
  begin
    EndCell;
    if not ((Cells.Count = 1) and (Cells[0] = '')) then Rows.Add(Cells.ToArray);
    Cells.Clear;
  end;

begin
  Rows := TList<TArray<string>>.Create;
  Cells:= nil;
  Cell := nil;
  try
    Cells:= TList<string>.Create;  // dl:ok create-inside-try@856a -- Cells and Cell are nil before the try, so a raising constructor leaves nil and the finally's Free is a no-op
    Cell := TStringBuilder.Create;
    InQ:= False;
    I  := 1;
    while I <= Length(AText) do
    begin
      var C: Char:= AText[I];
      if InQ then
      begin
        if C <> '"' then Cell.Append(C)
        else if (I < Length(AText)) and (AText[I + 1] = '"') then
        begin
          Cell.Append('"');
          Inc(I);
        end
        else InQ:= False;
      end
      else if C <> #13 then  // the LF of a CRLF row end closes the row
        case C of
          '"': InQ:= True;
          ',': EndCell;
          #10: EndRow;
        else
          Cell.Append(C);
        end;
      Inc(I);
    end;
    if (Cell.Length > 0) or (Cells.Count > 0) then EndRow;
    Result:= Rows.ToArray;
  finally
    Cell.Free;
    Cells.Free;
    Rows.Free;
  end;
end;

class function TNoUiPath.UnresolvedRows(const ACsv: string): TArray<TNoUiRow>;
var
  Recs: TArray<TArray<string>>;
  Hdr : TArray<string>;

  function Col(const AName: string): Integer;
  begin
    for var K: Integer:= 0 to High(Hdr) do
      if SameText(Hdr[K], AName) then Exit(K);
    Result:= -1;
  end;

begin
  Result:= nil;
  Recs:= ParseCsv(ACsv);
  if Length(Recs) = 0 then Exit;
  Hdr:= Recs[0];
  var CForm: Integer:= Col(COL_FORM);
  var CUnit: Integer:= Col(COL_UNIT);
  var CHow : Integer:= Col(COL_HOW);
  var CConf: Integer:= Col(COL_CONFIDENCE);
  var CNote: Integer:= Col(COL_NOTES);
  if (CForm < 0) or (CUnit < 0) or (CHow < 0) or (CConf < 0) or (CNote < 0) then Exit;
  var Found: TList<TNoUiRow>:= TList<TNoUiRow>.Create;
  try
    for var I: Integer:= 1 to High(Recs) do
    begin
      var F: TArray<string>:= Recs[I];
      if Length(F) <= CNote then Continue;
      if not SameText(F[CConf], CONF_UNRESOLVED) then Continue;
      if ContainsText(F[CHow], HOW_NO_ROOT) then Exit(nil);
      var R: TNoUiRow:= Default(TNoUiRow);
      R.FormName:= F[CForm];
      R.UnitName:= F[CUnit];
      R.How     := F[CHow];
      if StartsText(NOTE_FOUND_BY, F[CNote]) then R.HasCaller:= True
      else if not StartsText(NOTE_NO_CALLER, F[CNote]) then Continue; // a popupForms entry: its note replaces "no caller found"
      if R.FormName <> '' then Found.Add(R);
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
  end;
end;

function IsIdentStart(const C: Char): Boolean; inline;
begin
  Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '_']);
end;

function IsIdentChar(const C: Char): Boolean; inline;
begin
  Result:= CharInSet(C, ['A'..'Z', 'a'..'z', '_', '0'..'9']);
end;

/// <summary>The identifier that ends right before position AEnd (whitespace skipped); '' when none.</summary>
function IdentBefore(const AText: string; AEnd: Integer): string;
begin
  var P: Integer:= AEnd;
  while (P >= 1) and (AText[P] <= ' ') do Dec(P);
  var E: Integer:= P;
  while (P >= 1) and IsIdentChar(AText[P]) do Dec(P);
  Result:= Copy(AText, P + 1, E - P);
end;

/// <summary>True when the identifier at [AStart, AEnd) stands as a metaclass value (see MarkRegistryUses).</summary>
function IsValueContext(const AText: string; AStart, AEnd: Integer): Boolean;
begin
  var P: Integer:= AStart - 1;
  while (P >= 1) and (AText[P] <= ' ') do Dec(P);
  var Q: Integer:= AEnd;
  while (Q <= Length(AText)) and (AText[Q] <= ' ') do Inc(Q);
  var Prev: Char:= if P >= 1 then AText[P] else #0;
  var Next: Char:= if Q <= Length(AText) then AText[Q] else #0;
  if Next = '.' then Exit(False);
  if Prev = '<' then
  begin
    var G: string:= IdentBefore(AText, P - 1);
    Exit(ContainsText(G, 'Register') or ContainsText(G, 'Resolve'));
  end;
  if Prev = '(' then
  begin
    var W: string:= IdentBefore(AText, P - 1);
    if SameText(W, 'class') or SameText(W, 'CreateForm') then Exit(False);
  end;
  var PrevOk: Boolean:= CharInSet(Prev, ['(', ',', '[']) or ((Prev = '=') and (P > 1) and (AText[P - 1] = ':'));
  Result:= PrevOk and CharInSet(Next, [',', ')', ']', ';']);
end;

class procedure TNoUiPath.MarkRegistryUses(const AText: string; const AClasses: TDictionary<string, Boolean>);
begin
  var N: Integer:= Length(AText);
  var I: Integer:= 1;
  while I <= N do
  begin
    var C: Char:= AText[I];
    if C = '''' then
    begin
      var J: Integer:= I + 1;
      while (J <= N) and not CharInSet(AText[J], [#10, #13]) do
      begin
        if AText[J] = '''' then
        begin
          if (J < N) and (AText[J + 1] = '''') then Inc(J, 2)
          else Break;
        end
        else Inc(J);
      end;
      var Lit: string:= Trim(Copy(AText, I + 1, J - I - 1));
      if AClasses.ContainsKey(Lit) then AClasses[Lit]:= True;
      I:= J + 1;
    end
    else if IsIdentStart(C) then
    begin
      var J: Integer:= I;
      while (J <= N) and IsIdentChar(AText[J]) do Inc(J);
      var Id: string:= Copy(AText, I, J - I);
      if AClasses.ContainsKey(Id) and IsValueContext(AText, I, J) then AClasses[Id]:= True;
      I:= J;
    end
    else if CharInSet(C, ['0'..'9', '$', '#']) then
    begin
      Inc(I);
      while (I <= N) and IsIdentChar(AText[I]) do Inc(I);
    end
    else Inc(I);
  end;
end;

class function TNoUiPath.ShownFromDpr(const ADprText, AFormName, AFormClass: string): Boolean;
begin
  Result:= ((AFormName <> '') and TRegEx.IsMatch(ADprText, '\b' + AFormName + '\s*\.\s*Show', [roIgnoreCase]))
    or ((AFormClass <> '') and TRegEx.IsMatch(ADprText, '\b' + AFormClass + '\s*\.\s*Create\b', [roIgnoreCase]));
end;

class function TNoUiPath.IsProgramDpr(const ADprText: string): Boolean;
begin
  var T: string:= TrimLeft(ADprText);
  Result:= StartsText(WORD_PROGRAM, T) and ((Length(T) = Length(WORD_PROGRAM)) or not IsIdentChar(T[Length(WORD_PROGRAM) + 1]));
end;

class function TNoUiPath.MessageFor(const ARow: TNoUiRow; const AFormClass: string): string;
const
  ADVICE = ' If it is opened through a class registry or by name, register it in popupForms '
    + '(_D-RAG\drag-lint-project.json) or the registry so the tool can see it; otherwise it is dead.';
begin
  var Why: string:= if ARow.HasCaller then 'from the main form -- its only openers are themselves unreachable: ' + ARow.How + '.'
    else '-- nothing opens it (index or text scan).';
  Result:= Format('Form %s (%s): no menu/click path found %s', [ARow.FormName, AFormClass, Why]) + ADVICE;
end;

/// <summary>The .dpr of the run: AProjectPath's sibling, else the single .dpr among AFiles; '' when none or ambiguous.</summary>
function ResolveDpr(const AProjectPath: string; const AFiles: TArray<string>): string;
begin
  if AProjectPath <> '' then
  begin
    var D: string:= TPath.ChangeExtension(AProjectPath, '.dpr');
    if TFile.Exists(D) then Exit(D);
  end;
  Result:= '';
  for var F: string in AFiles do
    if SameText(TPath.GetExtension(F), '.dpr') then
    begin
      if (Result <> '') and not SameText(Result, F) then Exit('');
      Result:= F;
    end;
end;

class function TNoUiPath.Run(const AStore: ISymbolStore; const AProjectPath: string; const AFiles: TArray<string>): TArray<TLintFinding>;
begin
  Result:= nil;
  var Dpr: string:= ResolveDpr(AProjectPath, AFiles);
  var DprText: string:= if Dpr <> '' then StripPasCommentsKeepLayout(ReadSourceFileText(Dpr)) else '';
  if not IsProgramDpr(DprText) then Exit;
  var FormSyms: TArray<TSymbol>:= AStore.FindSymbolsByKind('form', False, SYMBOL_LIMIT);
  if Length(FormSyms) = 0 then Exit;
  var Csv: string;
  try
    Csv:= GenerateFormsCsvReadOnly(AStore.DbPath, if AProjectPath <> '' then AProjectPath else Dpr, '');
  except
    on E: Exception do
    begin
      Writeln(ErrOutput, RULE_FORM_NO_UI_PATH + ': forms-csv walker failed, rule skipped (' + E.Message + ')');
      Exit;
    end;
  end;
  var Rows: TArray<TNoUiRow>:= UnresolvedRows(Csv);
  if Length(Rows) = 0 then Exit;

  // form name -> class (the form symbol's signature), then class -> its declaration in the form's unit
  var ClassOf: TDictionary<string, string>:= TDictionary<string, string>.Create(TIStringComparer.Ordinal);
  var Seen   : TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
  var Found  : TList<TLintFinding>:= TList<TLintFinding>.Create;
  try
    for var S: TSymbol in FormSyms do ClassOf.AddOrSetValue(S.Name, S.Signature);
    for var R: TNoUiRow in Rows do
    begin
      var Cls: string;
      if ClassOf.TryGetValue(R.FormName, Cls) and (Cls <> '') then Seen.AddOrSetValue(Cls, False);
    end;
    if Seen.Count = 0 then Exit;

    // (b) class registries, factories, by-name lookups anywhere in the project (and the .dpr)
    var Scanned: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create(TIStringComparer.Ordinal);
    try
      for var F: string in AFiles + [Dpr] do
      begin
        var Ext: string:= TPath.GetExtension(F);
        if not (SameText(Ext, '.pas') or SameText(Ext, '.dpr')) then Continue;
        if Scanned.ContainsKey(F) or not TFile.Exists(F) then Continue;
        Scanned.Add(F, True);
        TNoUiPath.MarkRegistryUses(StripPasCommentsKeepLayout(ReadSourceFileText(F)), Seen);
      end;
    finally
      Scanned.Free;
    end;

    var Classes: TArray<TSymbol>:= AStore.FindSymbolsByKind('class', False, SYMBOL_LIMIT);
    for var R: TNoUiRow in Rows do
    begin
      var Cls: string;
      if not ClassOf.TryGetValue(R.FormName, Cls) or (Cls = '') then Continue;
      var Used: Boolean;
      if Seen.TryGetValue(Cls, Used) and Used then Continue;      // (b)
      if ShownFromDpr(DprText, R.FormName, Cls) then Continue;     // (d)
      var Decl: TSymbol:= Default(TSymbol);
      for var S: TSymbol in Classes do
        if SameText(S.Name, Cls) and SameText(TPath.GetFileNameWithoutExtension(AStore.GetFilePath(S.FileId)), R.UnitName) then
        begin
          Decl:= S;
          Break;
        end;
      if Decl.FileId = 0 then Continue;
      var Fd: TLintFinding:= Default(TLintFinding);
      Fd.RuleId    := RULE_FORM_NO_UI_PATH;
      Fd.FileId    := Decl.FileId;
      Fd.FilePath  := AStore.GetFilePath(Decl.FileId);
      Fd.StartLine := Decl.StartLine;
      Fd.StartCol  := 1;
      Fd.EndLine   := Decl.StartLine;
      Fd.EndCol    := 1;
      Fd.Severity  := 'warning';
      Fd.SymbolName:= Cls;
      Fd.Message   := MessageFor(R, Cls);
      Found.Add(Fd);
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
    Seen.Free;
    ClassOf.Free;
  end;
end;

end.
