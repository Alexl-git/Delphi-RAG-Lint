unit DRagLint.FormsMap;  // dl:ok unit-too-large@793d -- REVIEWED SLZ-S11 2026-11-22: measured 3290 lines (limit 2000); a unit split changes the uses graph, outside the mechanical SLZ batch

/// <summary>Builds a per-form tester CSV for a project (algorithm v7): how a
/// tester reaches each form from the application's root form -- the menu /
/// ribbon / tab path, the control, its handler, the routine that opens the form,
/// modality and a confidence. Edges come from the index first (refs to the form
/// class/instance + resolved call_edges walked up to a .dfm-bound handler), with
/// the v5 text scan as the fallback; control locations come from the .dfm tree
/// (DRagLint.FormsMap.Dfm).</summary>
/// <remarks>Engine only. The CLI command forms-csv and the IDE menu item are thin
/// wrappers. Not thread-safe; single-shot per call. v7 (2026-10-06) keeps the v6
/// columns but changes what cells MEAN: Modal is read from the created variable,
/// a form method or the .dfm and a '?' always carries its reason in Notes;
/// Before you start covers every hop, text-scan edges and guard messages; popup
/// forms come from drag-lint-project.json. v8 (2026-10-23) grafts code-added
/// menu items (menu-tree external roots named in the form's own .pas) under
/// their .dfm TMenuItem, so How to open names them. The plugin's EXPECTED_FORMS_CSV_ALGO
/// must move with FORMS_CSV_ALGORITHM, and the exe and plugin deploy together.</remarks>

interface

uses
  System.SysUtils
  , System.Classes
  , System.StrUtils
  , System.Generics.Collections
  , System.Generics.Defaults
  , System.IOUtils
  , Data.DB
  , FireDAC .Comp   .Client
  , FireDAC .Stan   .Param
  , DRagLint.Report.FormsReach
  ;

type
  /// <summary>One navigable form (a .dfm root that descends from a form base).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FormsMap.CaptionForHandler (DRagLint.FormsMap.pas) ?, DRagLint.FormsMap.FindFormViaHook (DRagLint.FormsMap.pas) ?, DRagLint.FormsMap.FindNearestFormCaller (DRagLint.FormsMap.pas) ?, DRagLint.FormsMap.FormNames (DRagLint.FormsMap.pas) ?, DRagLint.FormsMap.LoadInventory (DRagLint.FormsMap.pas) (+21 more)</para>
  /// <para>Used in units: DRagLint.FormsMap</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFormNode = record
    FormClass   : string ; // e.g. TfrmMAIN (the form symbol's signature)
    FormName    : string ; // e.g. frmMAIN  (the design-time Name)
    UnitName    : string ; // e.g. uMain    (paired .pas basename, no extension)
    PasPath     : string ; // full path to the paired .pas
    DfmPath     : string ; // full path to the .dfm
    DfmFileId   : Int64  ; // files.id of the .dfm in the index
    PasLineCount: Integer; // line count of the .pas
  end;

  /// <summary>A launch edge: form FromClass opens form ToClass; Caption is the
  /// resolved control caption to press, or '(via Routine)' when no captioned
  /// control binds the launching routine.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FormsMap.pas) ?, DRagLint.FormsMap.BuildEdges (DRagLint.FormsMap.pas) ?, DRagLint.FormsMap.BuildEdges.ProcessSite (DRagLint.FormsMap.pas), DRagLint.FormsMap.BuildEdges.TryAddEdge (DRagLint.FormsMap.pas), DRagLint.FormsMap.DetectRoot (DRagLint.FormsMap.pas) ? (+3 more)</para>
  /// <para>Used in units: DRagLint.FormsMap</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFormEdge = record
    FromClass: string;
    ToClass  : string;
    Caption  : string;
    Handler  : string; // v6: routine in FromClass that starts the chain (bare name)
    OpenedBy : string; // v6: Owner.Routine / Unit.Routine holding the Create/Show line
    Modal    : string; // v6: Yes / No / ? read from the launch line
    LaunchPath: string;  // R1: file holding the Create/Show line ('' when unknown)
    LaunchLine: Integer; // R1: 1-based line of that Create/Show (0 when unknown)
  end;

/// <summary>Generates the navigation-map CSV text.</summary>
/// <param name="ADbPath">Path to the project's drag-lint index (sqlite).</param>
/// <param name="AProjectFile">Path to the .dproj (used to find the .dpr for root
/// detection). May be '' if ARootForm is supplied.</param>
/// <param name="ARootForm">Root form class (e.g. TfrmMAIN). '' = auto-detect from
/// the .dpr.</param>
/// <returns>The full CSV text (RFC 4180 dialect, CRLF rows).</returns>
/// <exception cref="Exception">If the index cannot be opened or no root can be
/// resolved.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Calls: DRagLint.FormsMap.GenerateFormsCsv/3</para>
/// <para>Returns: GenerateFormsCsv([ADbPath], AProjectFile, ARootForm)</para>
/// <para>Overload 1 of 3</para>
/// <para>Pure</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.FormsMap.GenerateFormsCsv"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GenerateFormsCsv(const ADbPath, AProjectFile, ARootForm: string): string; overload;

/// <summary>Generates the forms navigation-map CSV. ADbPaths[0] is the project
/// index (drives which forms are enumerated + PAS-line counts); ADbPaths[1..] are
/// additional indexes searched ONLY to resolve callers/landings whose call site
/// lives in another DB (e.g. COMMON). A form with no caller in ANY store is
/// reported unresolved with 'no caller found'.</summary>
/// <param name="ADbPaths">1+ SQLite index paths; [0] authoritative, rest search-scope.</param>
/// <param name="AProjectFile">Project (.dpr/.dproj) whose units scope the inventory.</param>
/// <param name="ARootForm">Root form class (e.g. TfrmMAIN); '' = auto-detect.</param>
/// <returns>ANSI CSV text incl. the FORMS_CSV_ALGORITHM provenance footer.</returns>
/// <exception cref="Exception">If ADbPaths is empty, the index cannot be opened,
/// or no root can be resolved.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FormsMap.GenerateFormsCsv/3 (DRagLint.FormsMap.pas)</para>
/// <para>Calls: DRagLint.FormsMap.GenerateFormsCsv/4</para>
/// <para>Returns: GenerateFormsCsv(ADbPaths, AProjectFile, ARootForm, Reach)</para>
/// <para>Overload 2 of 3</para>
/// <para>Pure</para>
/// <para>Directives: overload</para>
/// <seealso cref="DRagLint.FormsMap.GenerateFormsCsv"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GenerateFormsCsv(const ADbPaths: TArray<string>; const AProjectFile, ARootForm: string): string; overload;

/// <summary>FORMS-REACH-1: the same CSV as GenerateFormsCsv(ADbPaths, ...), and the launch-proof
/// summary beside it. Every row ends with Launch proof (PROVED / UNPROVED), Proved launch path and
/// Unproved reason (DRagLint.Report.FormsReach decides them).</summary>
/// <param name="ADbPaths">1+ SQLite index paths; [0] authoritative, rest search-scope.</param>
/// <param name="AProjectFile">Project (.dpr/.dproj) whose units scope the inventory; its .dpr gives the Application.CreateForm facts.</param>
/// <param name="ARootForm">Root form class; '' = auto-detect.</param>
/// <param name="AReach">Proved / unproved counts and the --unproved list (UNPROVED_CSV_HEADER + one row per unproved form).</param>
/// <returns>ANSI CSV text incl. the provenance footer.</returns>
/// <exception cref="Exception">If ADbPaths is empty or the index cannot be opened.</exception>
function GenerateFormsCsv(const ADbPaths: TArray<string>; const AProjectFile, ARootForm: string; out AReach: TFormsReachResult): string; overload;

/// <summary>Same CSV as GenerateFormsCsv(ADbPath, ...) but opens the index READ-ONLY and never runs Migrate, so it cannot write the DB. For lint rules (form-no-ui-path): a lint must not modify the index.</summary>
/// <param name="ADbPath">The project index; must already be at a readable schema.</param>
/// <param name="AProjectFile">Project (.dpr/.dproj) whose units scope the inventory.</param>
/// <param name="ARootForm">Root form class; '' = auto-detect.</param>
/// <returns>ANSI CSV text incl. the provenance footer.</returns>
/// <exception cref="ESchemaUnreadable">Index schema below the readable minimum (never migrated).</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V164.NOUI.Support.TNoUiPath.Run (DRagLint.V164.NOUI.Support.pas)</para>
/// <para>Calls: DRagLint.FormsMap.GenerateFormsCsvCore, DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable</para>
/// <para>Returns: GenerateFormsCsvCore(Primary, nil, AProjectFile, ARootForm, ADbPath, Reach, True)</para>
/// <seealso cref="DRagLint.FormsMap.GenerateFormsCsvCore"/>
/// <seealso cref="DRagLint.Storage.SQLite.TSQLiteSymbolStore.CreateReadable"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function GenerateFormsCsvReadOnly(const ADbPath, AProjectFile, ARootForm: string): string;

implementation

uses
  DRagLint.Core.Encoding, System.RegularExpressions
  , System.JSON
  , System.Math
  , DRagLint.Core.FileTime { 151 Y2: FileMTimeUnix for the dfm_properties currency check }
  , DRagLint.FormsMap.Dfm
  , DRagLint.MenuTree
  , DRagLint.Core.Model  // dl:unit DRagLint.Core.Model accepted -- DRAG_HOME_DIR is the one shared home-dir constant; Core.Model is its owner
  , DRagLint.Storage.SQLite
  , DRagLint.FormsMap.Spelling
  , DRagLint.Lint.ProjectChecks.Parse
  ;

/// <summary>Reads a .pas file as lines with comment content blanked out, for
/// the raw-text scans in this unit. Element i is line i of TFile.ReadAllLines
/// by construction, so a caller may index it with a line number from the symbol
/// index. On any count disagreement it fails OPEN to the raw unscrubbed lines:
/// losing the scrubbing costs a wrong caption, shifting a line costs a wrong
/// line number in every row.</summary>
/// <param name="APath">Path to the .pas file.</param>
/// <returns>Lines with comments blanked; raw lines if the counts disagree;
/// empty if the file does not exist.</returns>
/// <remarks>Not a general-purpose reader -- StripPasCommentsKeepLayout keeps
/// string-literal content, which the launch/show scans want and a directive
/// scan would not (it blanks {$R} too, since a directive is a brace comment).
/// </remarks>
function ReadPasLinesScrubbed(const APath: string): TArray<string>;
var
  Raw       : TArray<string>;
  Scrubbed  : string        ;
  ScrubLines: TArray<string>;
  I         : Integer       ;
begin
  Result:= [];
  if not TFile.Exists(APath) then Exit;

  // ReadAllLines' count is authoritative: it is what every OTHER read in this
  // unit produces, and what the line numbers in the index are relative to.
  Raw:= ReadSourceFileLines(APath);

  // Layout-preserving: StripPasCommentsKeepLayout starts from Result := ASrc
  // and only overwrites non-EOL characters with spaces, so the scrubbed text
  // is byte-parallel to the raw text and line i maps to line i.
  Scrubbed:= StripPasCommentsKeepLayout(ReadSourceFileText(APath));

  // Split on LF ONLY, and KEEP empty elements, then drop the CR.
  //
  // Both halves of that are load-bearing, and getting either wrong disables
  // this function silently rather than loudly:
  //   - splitting on [#10, #13] treats a CRLF pair as TWO separators, so every
  //     line boundary yields a spurious empty element between them;
  //   - TStringSplitOptions.ExcludeEmpty then deletes those AND every genuine
  //     blank line, so ScrubLines can never reach Raw's count on any file that
  //     has a blank line in it -- i.e. every real file. The fallback below
  //     would fire every time and the scrubbing would never once be applied,
  //     while the unit test suite kept passing because the result is exactly
  //     the raw text the caller used to read anyway.
  ScrubLines:= Scrubbed.Split([#10]);
  for I:= 0 to High(ScrubLines) do
    if ScrubLines[I].EndsWith(#13) then
      ScrubLines[I]:= Copy(ScrubLines[I], 1, Length(ScrubLines[I]) - 1);

  // A trailing newline leaves one empty element that ReadAllLines does not
  // report; truncating to Raw's count absorbs exactly that, and makes the two
  // indexings identical by construction rather than by argument.
  if Length(ScrubLines) >= Length(Raw) then
  begin
    SetLength(ScrubLines, Length(Raw));
    Result:= ScrubLines;
  end
  else
    Result:= Raw; // fail OPEN -- never shift a reported line number
end;

const
  // v5: the raw-text scans in this unit (caller lookup, launch/show
  // confirmation, hook map) now read comment-scrubbed lines, so edges whose
  // caption used to be resolved from a commented-out call site change.
  // v6: index-first edges (refs + call_edges) with the text scan as fallback, a
  // .dfm-tree location per control (menu / bar / ribbon / tab path), and the
  // tester columns (Click, Handler, Opened by, Modal, Confidence ...).
  // v12 (1.69 STORE-REQ): the launch walk climbs procedure-variable hooks (indirect_edges
  // method-pointer rows, TNavBuilder.HookCallers); settled when the hook has one non-nil assignment.
  FORMS_CSV_ALGORITHM = '12'; // bump when the edge or path algorithm, or a cell's meaning, changes

  POPUP_FORMS_KEY  = 'popupForms'; // R1: key in <project>\_D-RAG\drag-lint-project.json
  POPUP_NOTE_DEFAULT = 'opened as a popup (declared in drag-lint-project.json)';

/// <summary>R1: reads the popup forms a project declares in
/// &lt;project folder&gt;\_D-RAG\drag-lint-project.json under "popupForms":
/// [{"form": "frmX", "note": "popup via ..."}]. A popup form is opened by a
/// mechanism the index cannot trace (a shared right-click menu, a component's
/// own popup); the note is what the CSV prints instead of "no caller found".</summary>
/// <param name="AProjectFile">The .dproj/.dpr; its folder anchors the json.</param>
/// <returns>A new dictionary, lower-case form name -> note; empty when the file
/// or the key is absent. The caller owns it.</returns>
/// <remarks>A missing file is normal. A malformed file or entry is ignored with
/// one stderr line (the CSV must still be produced), never guessed at. An entry
/// without "note" gets POPUP_NOTE_DEFAULT.</remarks>
function LoadPopupForms(const AProjectFile: string): TDictionary<string, string>;
var
  CfgPath: string     ;
  JVal   : TJSONValue ;
  V      : TJSONValue ;
  Arr    : TJSONArray ;
  Item   : TJSONValue ;
  FormVal: TJSONValue ;
  NoteVal: TJSONValue ;
  Form   : string     ;
  Note   : string     ;
begin
  // Everything that can raise runs before the dictionary exists, so nothing leaks.
  CfgPath:= '';
  if AProjectFile <> '' then
    CfgPath:= TPath.Combine(TPath.Combine(ExtractFileDir(ExpandFileName(AProjectFile)), DRAG_HOME_DIR), 'drag-lint-project.json');
  Result:= TDictionary<string, string>.Create;
  if (CfgPath = '') or not TFile.Exists(CfgPath) then Exit;
  try
    JVal:= TJSONObject.ParseJSONValue(TSourceFile.ReadAllText(CfgPath));
    try
      if (JVal is not TJSONObject) then
        raise EJSONException.Create('the file is not a JSON object');
      V:= TJSONObject(JVal).GetValue(POPUP_FORMS_KEY);
      if V = nil then Exit;
      if (V is not TJSONArray) then
        raise EJSONException.Create('"' + POPUP_FORMS_KEY + '" is not an array');
      Arr:= TJSONArray(V);
      for Item in Arr do
      begin
        // One bad entry skips that entry only, with its own stderr line.
        FormVal:= nil;
        NoteVal:= nil;
        if Item is TJSONObject then
        begin
          FormVal:= TJSONObject(Item).GetValue('form');
          NoteVal:= TJSONObject(Item).GetValue('note');
        end;
        if (FormVal <> nil) and (FormVal is not TJSONString) then
        begin
          Writeln(ErrOutput, 'forms-csv: ' + CfgPath + ': a "' + POPUP_FORMS_KEY + '" entry whose "form" is not a string -- skipped');
          Continue;
        end;
        Form:= if FormVal <> nil then Trim(FormVal.Value) else '';
        if Form = '' then
        begin
          Writeln(ErrOutput, 'forms-csv: ' + CfgPath + ': a "' + POPUP_FORMS_KEY + '" entry has no "form" -- skipped');
          Continue;
        end;
        Note:= if NoteVal is TJSONString then Trim(NoteVal.Value) else '';
        if Note = '' then Note:= POPUP_NOTE_DEFAULT;
        Result.AddOrSetValue(LowerCase(Form), Note);
      end;
    finally
      JVal.Free;
    end;
  except
    on E: Exception do
      Writeln(ErrOutput, 'forms-csv: ' + CfgPath + ': "' + POPUP_FORMS_KEY + '" ignored (' + E.Message + ')');
  end;
end;

/// <summary>R1: why the .dfm alone settles that a form is shown non-modally
/// as soon as it is created: 'FormStyle = fsMDIChild' (an MDI child is shown on
/// creation and can never be modal) or 'Visible = True' (shown on creation;
/// ShowModal on a visible form raises). '' when neither root property is set.</summary>
/// <param name="ADfmPath">Path to a text .dfm.</param>
/// <returns>The deciding property as it reads in the .dfm, or ''.</returns>
/// <remarks>Reads only the root object's own properties (up to its first child
/// object). An inherited form whose ancestor sets the property is not seen.</remarks>
function DfmShownOnCreate(const ADfmPath: string): string;
var
  Lines: TArray<string>;
  I    : Integer;
  T    : string;
begin
  Result:= '';
  if (ADfmPath = '') or not TFile.Exists(ADfmPath) then Exit;
  Lines:= ReadSourceFileLines(ADfmPath);
  for I:= 1 to High(Lines) do
  begin
    T:= Trim(Lines[I]);
    if StartsText('object ', T) or StartsText('inherited ', T) or StartsText('inline ', T) or SameText(T, 'end') then Exit;
    if SameText(StringReplace(T, ' ', '', [rfReplaceAll]), 'FormStyle=fsMDIChild') then Exit('FormStyle = fsMDIChild');
    if SameText(StringReplace(T, ' ', '', [rfReplaceAll]), 'Visible=True') then Result:= 'Visible = True';
  end;
end;

/// <summary>Reads the immediate ancestor class name from a .pas class
/// declaration at the given 1-based line (handles "T = class(TAncestor)").</summary>
function ReadAncestor(const APasPath: string; AStartLine: Integer): string;
var
  Lines: TArray<string>;
  Buf  : string        ;
  I    : Integer       ;
  P    : Integer       ;
  Q    : Integer       ;
begin
  Result:= '';
  if not TFile.Exists(APasPath) then Exit;
  Lines:= ReadSourceFileLines(APasPath);
  Buf:= '';
  for I:= AStartLine - 1 to Length(Lines) - 1 do
  begin
    Buf:= Buf + ' ' + Lines[I];
    if Buf.Contains(')') then Break;
    if (LowerCase(Buf).Contains('class')) and (not Buf.Contains('(')) and (Buf.Contains(';')) then Exit;
    if I > AStartLine + 3 then Break;  // dl:ok magic-literal@f82d -- REVIEWED SLZ-S11 2026-11-22: literal 3; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
  end;
  P:= Pos('(', Buf);
  if P = 0 then Exit;
  Q:= P + 1;
  while (Q <= Length(Buf)) and CharInSet(Buf[Q], [' ', #9]) do Inc(Q);
  P:= Q;
  while (P <= Length(Buf)) and (CharInSet(Buf[P], ['A'..'Z','a'..'z','0'..'9','_'])) do Inc(P);
  Result:= Copy(Buf, Q, P - Q);
end; // function

/// <summary>Classifies a form-root class as a navigable form (True) or a data
/// module / frame (False) by walking project-class ancestry; VCL bases terminate
/// the walk.</summary>
function IsNavigableForm(AStore: TSQLiteSymbolStore; const AFormClass: string): Boolean;
var
  Q        : TFDQuery;
  Cls      : string  ;
  Anc      : string  ;
  Path     : string  ;
  StartLine: Integer ;
  Hops     : Integer ;
begin
  Cls := AFormClass;
  Hops:= 0;
  while (Cls <> '') and (Hops < 16) do  // dl:ok magic-literal@531a -- REVIEWED SLZ-S11 2026-11-22: literal 16; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
  begin
    Inc(Hops);
    if SameText(Cls, 'TDataModule') or SameText(Cls, 'TFrame'     ) or SameText(Cls, 'TCustomFrame'     ) then Exit(False);
    if SameText(Cls, 'TForm'      ) or SameText(Cls, 'TCustomForm') or SameText(Cls, 'TfrmMicroniteBase') then Exit(True );
    Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= AStore.GetConnection;
      Q.SQL.Text:= 'SELECT f.path AS p, s.start_line AS sl FROM symbols s ' + 'JOIN files f ON f.id = s.file_id ' + 'WHERE s.kind = ''class'' AND s.name = :n LIMIT 1';
      Q.ParamByName('n').AsWideString:= Cls;
      Q.Open;
      if Q.IsEmpty then Break;
      Path     := Q.FieldByName('p' ).AsString;  // dl:ok field-by-name-in-loop@4ba3 -- REVIEWED SLZ-S11 2026-11-22: one FieldByName per row over a short metadata/index result; caching TField refs is a perf refactor with no measured cost
      StartLine:= Q.FieldByName('sl').AsInteger;
    finally
      Q.Free;
    end;
    Anc:= ReadAncestor(Path, StartLine);
    if Anc = '' then Break;
    Cls:= Anc;
  end; // while
  Result:= True;
end; // function

/// <summary>Returns True if the path matches a known backup-file pattern:
/// case-insensitive contains ' - copy' or '-copy', or ends with .bak/.bck/.old/.orig.</summary>
function IsBackupPath(const APath: string): Boolean;
var
  Lc: string;
begin
  Lc:= LowerCase(APath);
  Result:= (Lc.Contains(' - copy')) or (Lc.Contains('-copy')) or (Copy(Lc, Length(Lc) - 3, 4) = '.bak') or (Copy(Lc, Length(Lc) - 3, 4) = '.bck') or  // dl:ok boolean-expression-complexity@0c5a, magic-literal@0c5a -- REVIEWED SLZ-S11 2026-11-22: literal 3,4,0,2026,11,22,5; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
  (Copy(Lc, Length(Lc) - 3, 4) = '.old') or (Copy(Lc, Length(Lc) - 4, 5) = '.orig');  // dl:ok magic-literal@ff08 -- REVIEWED SLZ-S11 2026-11-22: literal 3,4,5; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
end;

/// <summary>Reads lowercased unit basenames from the uses clause of the sibling
/// .dpr file. Returns an empty array if AProjectFile is '' or the .dpr is absent.
/// Used to restrict inventory to real project units (skips backup/generated
/// files that happen to be in the indexed directory).</summary>
/// <param name="AProjectFile">Path to the .dproj; the .dpr is derived by
/// changing the extension.</param>
/// <returns>Lowercased basenames without extension, e.g. 'udemomain'.</returns>
function LoadProjectUnits(const AProjectFile: string): TArray<string>;
var
  DprPath: string     ;
  Content: string     ;
  P      : Integer    ;
  Q      : Integer    ;
  Name   : string     ;
  List   : TStringList;
begin
  Result:= [];
  if AProjectFile = '' then Exit;
  DprPath:= TPath.ChangeExtension(AProjectFile, '.dpr');
  if not TFile.Exists(DprPath) then Exit;
  Content:= ReadSourceFileText(DprPath);
  List:= TStringList.Create;
  try
    P:= 1;
    while P <= Length(Content) do
    begin
      Q:= PosEx('''', Content, P);
      if Q = 0 then Break;
      // Find the closing quote
      var R:= PosEx('''', Content, Q + 1);
      if R = 0 then Break;
      // Extract the text between single quotes
      var Token:= Copy(Content, Q + 1, R - Q - 1);
      // We want entries like 'uDemoMain.pas' - ends with .pas
      if SameText(Copy(Token, Length(Token) - 3, 4), '.pas') then  // dl:ok magic-literal@91c6 -- REVIEWED SLZ-S11 2026-11-22: literal 3,4; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
      begin
        Name:= LowerCase(TPath.GetFileNameWithoutExtension(Token));
        if Name <> '' then List.Add(Name);
      end;
      P:= R + 1;
    end; // while
    Result:= List.ToStringArray;
  finally
    List.Free;
  end; // try
end; // function

/// <summary>Loads every navigable form from the index (kind='form'), pairing the
/// .dfm with its same-basename .pas and counting the .pas lines. Skips backup
/// files and, when AProjectUnits is non-empty, units not listed in the project.</summary>
/// <param name="AStore">The SQLite symbol store.</param>
/// <param name="AProjectUnits">Lowercased unit basenames from LoadProjectUnits;
/// empty array means no project filter (only backup exclusion applies).</param>
function LoadInventory(AStore: TSQLiteSymbolStore; const AProjectUnits: TArray<string>): TList<TFormNode>;
var
  Q        : TFDQuery ;
  Node     : TFormNode;
  UnitLc   : string   ;
  InProject: Boolean  ;
begin
  Result:= TList<TFormNode>.Create;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    Q.SQL.Text:= 'SELECT s.name AS nm, s.signature AS cls, s.file_id AS fid, f.path AS p ' + 'FROM symbols s JOIN files f ON f.id = s.file_id ' +
    'WHERE s.kind = ''form'' ORDER BY s.name';
    Q.Open;
    while not Q.Eof do
    begin
      Node:= Default(TFormNode);
      Node.FormName := Q.FieldByName('nm' ).AsString;  // dl:ok field-by-name-in-loop@4c7f -- REVIEWED SLZ-S11 2026-11-22: one FieldByName per row over a short metadata/index result; caching TField refs is a perf refactor with no measured cost
      Node.FormClass:= Q.FieldByName('cls').AsString;
      Node.DfmFileId:= Q.FieldByName('fid').AsLargeInt;
      Node.DfmPath  := Q.FieldByName('p'  ).AsString;
      Node.PasPath:= TPath.ChangeExtension(Node.DfmPath, '.pas');
      Node.UnitName:= TPath.GetFileNameWithoutExtension(Node.PasPath);
      Q.Next; // advance before any Continue so we do not loop forever
      // (a) backup filter: skip paths / unit names matching backup patterns
      if IsBackupPath(Node.DfmPath) or IsBackupPath(Node.PasPath) or IsBackupPath(Node.UnitName) then Continue;
      // (b) project-unit filter: when a project list is available, skip forms
      // whose unit is not in it
      if Length(AProjectUnits) > 0 then
      begin
        UnitLc:= LowerCase(Node.UnitName);
        InProject:= False;
        for var LItem in AProjectUnits do
          if LItem = UnitLc then
          begin
            InProject:= True;
            Break;
          end;
        if not InProject then Continue;
      end;
      Node.PasLineCount:= if TFile.Exists(Node.PasPath) then Length(ReadSourceFileLines(Node.PasPath)) else 0;
      if IsNavigableForm(AStore, Node.FormClass) then Result.Add(Node);
    end; // while
  finally
    Q.Free;
  end; // try
end; // function

/// <summary>The class names and the instance names of the forms.</summary>
function FormNames(ANodes: TList<TFormNode>): TArray<string>;
begin
  Result:= nil;
  for var Node: TFormNode in ANodes do Result:= Result + [Node.FormClass, Node.FormName];
end;

/// <summary>True if the source line constructs the given form class:
/// "FormClass.Create" (also matches named ctors like .CreateForFolder) or
/// "CreateForm(FormClass".</summary>
function IsLaunchLine(const ALine, AFormClass: string): Boolean;
begin
  Result:= ContainsText(ALine, AFormClass + '.Create') or ContainsText(StringReplace(ALine, ' ', '', [rfReplaceAll]), 'CreateForm(' + AFormClass);
end;

/// <summary>True if ALine shows a global singleton form instance via its design-time
/// instance name: formName.Show* (covers .ShowModal, .Show) or formName.Execute.</summary>
function IsShowLine(const ALine, AFormName: string): Boolean;
begin
  Result:= ContainsText(ALine, AFormName + '.Show') or ContainsText(ALine, AFormName + '.Execute');
end;

/// <summary>2.8 SIBLING28: True when line AIndex (0-based) opens "with formName do" and the body calls a bare ShowModal or
/// Show: that shows formName.</summary>
function ShowsInWith(const ALines: TArray<string>; AIndex: Integer; const AFormName: string): Boolean; forward;

/// <summary>True when ALine calls a plain .Show (not .ShowModal, .ShowHint,
/// .Showing ...): '.show' followed by a non-identifier character or the end.</summary>
function HasShowCall(const ALine: string): Boolean;
const
  SHOW_TOKEN = '.show';
var
  Lc   : string ;
  P    : Integer;
  After: Integer;
begin
  Lc:= LowerCase(ALine);
  P:= Pos(SHOW_TOKEN, Lc);
  while P > 0 do
  begin
    After:= P + Length(SHOW_TOKEN);
    if (After > Length(Lc)) or not CharInSet(Lc[After], ['a'..'z', '0'..'9', '_']) then Exit(True);
    P:= PosEx(SHOW_TOKEN, Lc, P + 1);
  end;
  Result:= False;
end;

/// <summary>Modality read from launch text: 'Yes' when it calls ShowModal,
/// 'No' when it calls a plain Show, '?' otherwise (Execute, or a Create whose
/// Show happens elsewhere).</summary>
function LineModal(const ALine: string): string;
begin
  if ContainsText(ALine, 'ShowModal') then Result:= 'Yes'
  else if HasShowCall(ALine) then Result:= 'No'
  else Result:= '?';
end;

/// <summary>Reads the Caption literal of a control from its .dfm line range
/// (the first "Caption = '...'" before any nested object). Strips '&amp;'
/// accelerators and joins simple multi-line string continuations.</summary>
function ReadCaption(const ADfmPath: string; AStartLine, AEndLine: Integer): string;
var
  Lines: TArray<string>;
  I    : Integer       ;
  P    : Integer       ;
  Q    : Integer       ;
  T    : string        ;
begin
  Result:= '';
  if not TFile.Exists(ADfmPath) then Exit;
  Lines:= ReadSourceFileLines(ADfmPath);
  for I:= AStartLine to AEndLine - 1 do // skip the object header line itself
  begin
    if (I < 0) or (I >= Length(Lines)) then Continue;
    T:= Trim(Lines[I]);
    if (SameText(Copy(T, 1, 7), 'object ')) or (SameText(Copy(T, 1, 5), 'item')) then Exit;  // dl:ok magic-literal@114a -- REVIEWED SLZ-S11 2026-11-22: literal 1,7,5; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
    if SameText(Copy(T, 1, 9), 'caption =') then  // dl:ok magic-literal@6b60 -- REVIEWED SLZ-S11 2026-11-22: literal 1,9; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
    begin
      P:= Pos          ('''', T);
      Q:= LastDelimiter('''', T);
      if (P > 0) and (Q > P) then
      begin
        Result:= Copy(T, P + 1, Q - P - 1);
        Result:= StringReplace(Result, '''''', '''', [rfReplaceAll]);
        Result:= StringReplace(Result, '&'   , ''  , [rfReplaceAll]);
      end;
      Exit;
    end;
  end; // for
end; // function

/// <summary>Scans backward from ALaunchLine (1-based) in ALines to find the
/// nearest "procedure/function/constructor ClassName.MethodName" heading and
/// returns ClassName and MethodName. Returns False if not found within 50 lines.
/// Used because implementation method bodies are not separately indexed.</summary>
function FindEnclosingImpl(const ALines: TArray<string>; ALaunchLine: Integer; out AOwnerClass, ARoutine: string): Boolean;
var
  I   : Integer;
  T   : string ;
  Lc  : string ;
  Rest: string ;
  P   : Integer;
  Q   : Integer;
  Kw  : string ;
begin
  Result     := False;
  AOwnerClass:= '';
  ARoutine   := '';
  for I:= ALaunchLine - 1 downto 0 do
  begin
    if (ALaunchLine - 1 - I) > 100 then Break;  // dl:ok magic-literal@6c75 -- REVIEWED SLZ-S11 2026-11-22: literal 1,100; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
    T:= Trim(ALines[I]);
    Lc:= LowerCase(T);
    Kw:= '';
    if Copy(Lc, 1, 10)      = 'procedure ' then Kw:= 'procedure'  // dl:ok magic-literal@5959 -- REVIEWED SLZ-S11 2026-11-22: literal 1,10; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
    else if Copy(Lc, 1, 9 ) = 'function '    then Kw:= 'function'  // dl:ok magic-literal@13e4 -- REVIEWED SLZ-S11 2026-11-22: literal 1,9; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
    else if Copy(Lc, 1, 12) = 'constructor ' then Kw:= 'constructor'  // dl:ok magic-literal@6afe -- REVIEWED SLZ-S11 2026-11-22: literal 1,12; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
    else if Copy(Lc, 1, 11) = 'destructor ' then Kw:= 'destructor';  // dl:ok magic-literal@5cd9 -- REVIEWED SLZ-S11 2026-11-22: literal 1,11; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
    if Kw                   = '' then Continue;
    Rest:= Copy(T, Length(Kw) + 2, MaxInt); // skip keyword + space
    // Rest now: "ClassName.MethodName(..." or "MethodName(..." (standalone)
    P:= Pos('.', Rest);
    if P = 0 then
    begin
      // Standalone function/procedure -- no class prefix. Return empty owner
      // class so ProcessSite can handle factory/hook patterns without marking
      // the target form DEAD (instead of silently skipping the call site).
      Q:= 1;
      while (Q <= Length(Rest)) and CharInSet(Rest[Q], ['A'..'Z','a'..'z','0'..'9','_']) do Inc(Q);
      ARoutine:= Copy(Rest, 1, Q - 1);
      if ARoutine <> '' then begin AOwnerClass:= '';
      Exit(True); end;
      Continue;
    end;
    // Extract class name (chars before the dot)
    Q:= 1;
    while (Q < P) and CharInSet(Rest[Q], ['A'..'Z','a'..'z','0'..'9','_']) do Inc(Q);
    AOwnerClass:= Copy(Rest, 1, Q - 1);
    // Extract method name (chars after the dot, up to first non-ident char)
    P:= P + 1;
    Q:= P;
    while (Q <= Length(Rest)) and CharInSet(Rest[Q], ['A'..'Z','a'..'z','0'..'9','_']) do Inc(Q);
    ARoutine:= Copy(Rest, P, Q - P);
    if (AOwnerClass <> '') and (ARoutine <> '') then Exit(True);
  end; // for
end; // function

/// <summary>Reads "Action = X" within a control's .dfm line range; '' if none.</summary>
function ReadActionRef(const ADfmPath: string; AStartLine, AEndLine: Integer): string;
var
  Lines: TArray<string>;
  I    : Integer       ;
  P    : Integer       ;
  T    : string        ;
begin
  Result:= '';
  if not TFile.Exists(ADfmPath) then Exit;
  Lines:= ReadSourceFileLines(ADfmPath);
  for I:= AStartLine to AEndLine - 1 do
  begin
    if (I < 0) or (I >= Length(Lines)) then Continue;
    T:= Trim(Lines[I]);
    if SameText(Copy(T, 1, 7), 'object ') then Exit;  // dl:ok magic-literal@1ab7 -- REVIEWED SLZ-S11 2026-11-22: literal 1,7; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
    if SameText(Copy(T, 1, 8), 'action =') then  // dl:ok magic-literal@e011 -- REVIEWED SLZ-S11 2026-11-22: literal 1,8; literal self-describing at its single use site (width/size/index in a renderer table); a named constant would only rename it
    begin
      P:= Pos('=', T);
      Result:= Trim(Copy(T, P + 1, MaxInt));
      Exit;
    end;
  end;
end; // function

{ ---- 151 Y2: the three .dfm line-range readers above, answered from dfm_properties ----
  Table first, text as the fallback (the 150 dfm_nav rule): the table is used only
  when a store has it (HasDfmProperties) and dfm_objects (HasFileFacts), the .dfm is
  indexed, its mtime and size are what the index recorded and it has rows; anything
  else -- and DRAGLINT_NO_FILE_FACTS=1 -- reads the text. The table path EMULATES the
  text readers line by line (their stops, their name match, their value cut), so
  forms-csv is byte-identical either way; a case the rows cannot settle exactly (a
  value over several lines, '+' / #nnn strings, a non-ASCII caption the ANSI text
  read may decode differently, a non-canonical `Name = value` spacing) is handed to
  the text reader. DRAGLINT_DEBUG=1 prints `[dfm-props] table|text <reader> <file>`. }
type
  TDfmLineReader = (dlrCaption, dlrActionRef, dlrShownOnCreate);

  TDfmPropsView = record
    Rows: TArray<TDfmPropertyRow>;
    Objs: TArray<TDfmObjectRow>;
  end;

  { one line event of the emulated text scan }
  TDfmLineEvent = record
    Line: Integer;
    Kind: Integer; { DLE_* }
    Row : Integer; { index into Rows for DLE_PROP / DLE_ITEM }
  end;

const
  ENV_DFM_PROPS_OFF = 'DRAGLINT_NO_FILE_FACTS';
  ENV_DFM_PROPS_DBG = 'DRAGLINT_DEBUG';
  DLR_NAMES: array[TDfmLineReader] of string = ('ReadCaption', 'ReadActionRef', 'DfmShownOnCreate');
  DLE_HEADER_OBJECT = 0; { `object X: T` -- every reader stops }
  DLE_HEADER_OTHER  = 1; { `inherited` / `inline` -- only DfmShownOnCreate stops }
  DLE_ITEM          = 2; { a collection `item` line -- ReadCaption stops }
  DLE_ITEM_END      = 3; { the `end` of a non-last item -- DfmShownOnCreate stops }
  DLE_OBJ_END       = 4; { an object's own `end` -- DfmShownOnCreate stops }
  DLE_PROP          = 5; { a property row's first line }
  DLE_CANON_GAP     = 3; { the ' = ' between a canonical name and its value }
  DLE_QUOTES        = 2; { the two quotes of a one-atom string }
  DLE_ASCII_MAX     = 127;

var
  GDfmPropsKey : string;        { last view's cache key (path|fid|mtime|size|store) }
  GDfmPropsView: TDfmPropsView; { single-shot report: the last file's rows, reused across calls }

function DfmPropsUtf8Len(const S: string): Integer;
begin
  Result:= TEncoding.UTF8.GetByteCount(S);
end;

function DfmPropsIsAscii(const S: string): Boolean;
var
  C: Char;
begin
  for C in S do
    if Ord(C) > DLE_ASCII_MAX then Exit(False);
  Result:= True;
end;

{ True when ARow is `Name = value` on one line with the IDE's spacing and, for a
  string, ONE plain quoted atom -- the only shape whose text-reader answer the row
  reproduces exactly. }
function DfmPropsCanonical(const ARow: TDfmPropertyRow): Boolean;
var
  ValLen: Integer;
begin
  if ARow.StartLine <> ARow.EndLine then Exit(False);
  if ARow.ValueKind = 'string' then
    ValLen:= DfmPropsUtf8Len(StringReplace(ARow.ValueText, '''', '''''', [rfReplaceAll])) + DLE_QUOTES
  else if (ARow.ValueKind = 'ident') or (ARow.ValueKind = 'integer') or (ARow.ValueKind = 'float') or (ARow.ValueKind = 'set') then
    ValLen:= DfmPropsUtf8Len(ARow.ValueText)
  else
    Exit(False);
  Result:= ARow.EndCol - ARow.StartCol = DfmPropsUtf8Len(ARow.Name) + DLE_CANON_GAP + ValLen;
end;

{ The view of ADfmPath from the first store that has current rows for it. }
function LoadDfmPropsView(const ADfmPath: string; const AStores: array of TSQLiteSymbolStore; out AView: TDfmPropsView): Boolean;
var
  St   : TSQLiteSymbolStore;
  Fid  : Int64;
  MTime: Int64;
  Size : Int64;
  Key  : string;
begin
  Result:= False;
  AView := Default(TDfmPropsView);
  if (GetEnvironmentVariable(ENV_DFM_PROPS_OFF) = '1') or (ADfmPath = '') or not TFile.Exists(ADfmPath) then Exit;
  MTime:= FileMTimeUnix(ADfmPath);
  Size := TFile.GetSize(ADfmPath);
  for St in AStores do
  begin
    if (St = nil) or not St.HasDfmProperties or not St.HasFileFacts then Continue;
    Fid:= St.FindFileIdByPath(ADfmPath);
    if Fid <= 0 then Continue;
    { a stale index is not evidence: the indexer's own currency rule }
    if not St.FileStampIsCurrent(ADfmPath, MTime, Size) then Exit;
    Key:= Format('%s|%d|%d|%d|%p', [ADfmPath, Fid, MTime, Size, Pointer(St)]);
    if Key <> GDfmPropsKey then
    begin
      GDfmPropsView.Rows:= St.GetDfmProperties(Fid);
      GDfmPropsView.Objs:= St.GetDfmObjects(Fid);
      GDfmPropsKey:= Key;
    end;
    { present but no rows for this file = not indexed by a producing engine }
    if (Length(GDfmPropsView.Rows) = 0) or (Length(GDfmPropsView.Objs) = 0) then Exit;
    AView:= GDfmPropsView;
    Exit(True);
  end;
end;

{ The line events of AView between AFromLine and AToLine (1-based, inclusive), in
  line order -- what the text readers see when they walk those lines. }
function DfmLineEvents(const AView: TDfmPropsView; AFromLine, AToLine: Integer): TArray<TDfmLineEvent>;
var
  L : TList<TDfmLineEvent>;
  E : TDfmLineEvent;
  I : Integer;
  J : Integer;
  Last: Boolean;
begin
  L:= TList<TDfmLineEvent>.Create;
  try
    for I:= 0 to High(AView.Objs) do
    begin
      E.Row := -1;
      E.Line:= AView.Objs[I].StartLine;
      E.Kind:= if SameText(AView.Objs[I].ObjKind, 'object') then DLE_HEADER_OBJECT else DLE_HEADER_OTHER;
      if InRange(E.Line, AFromLine, AToLine) then L.Add(E);
      E.Line:= AView.Objs[I].EndLine;
      E.Kind:= DLE_OBJ_END;
      if InRange(E.Line, AFromLine, AToLine) then L.Add(E);
    end;
    for I:= 0 to High(AView.Rows) do
    begin
      E.Row:= I;
      if AView.Rows[I].ValueKind = 'item' then
      begin
        E.Line:= AView.Rows[I].StartLine;
        E.Kind:= DLE_ITEM;
        if InRange(E.Line, AFromLine, AToLine) then L.Add(E);
        { the last item of a collection closes with `end>`, the others with a bare `end` }
        Last:= True;
        for J:= I + 1 to High(AView.Rows) do
          if (AView.Rows[J].Parent = AView.Rows[I].Parent) and (AView.Rows[J].ValueKind = 'item') then
          begin
            Last:= False;
            Break;
          end;
        E.Line:= AView.Rows[I].EndLine;
        E.Kind:= DLE_ITEM_END;
        if (not Last) and InRange(E.Line, AFromLine, AToLine) then L.Add(E);
      end
      else if AView.Rows[I].Name <> '' then
      begin
        E.Line:= AView.Rows[I].StartLine;
        E.Kind:= DLE_PROP;
        if InRange(E.Line, AFromLine, AToLine) then L.Add(E);
      end;
    end;
    { stable on equal lines: headers / ends before rows never share a line in a .dfm }
    L.Sort(TComparer<TDfmLineEvent>.Construct(
      function(const A, B: TDfmLineEvent): Integer
      begin
        Result:= A.Line - B.Line;
        if Result = 0 then Result:= A.Kind - B.Kind;
      end));
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

{ One property row of the emulated walk. Returns True when the reader stops at
  this row; ASettled False = the row's shape needs the text reader. }
function DfmPropsAnswerRow(const R: TDfmPropertyRow; AReader: TDfmLineReader; var AValue: string;
  out ASettled: Boolean): Boolean;
begin
  ASettled:= True;
  Result  := False;
  case AReader of
    dlrCaption:
      if SameText(R.Name, 'Caption') then
      begin
        Result  := True;
        ASettled:= (R.ValueKind = 'string') and DfmPropsCanonical(R) and DfmPropsIsAscii(R.ValueText);
        if ASettled then AValue:= StringReplace(R.ValueText, '&', '', [rfReplaceAll]);
      end;
    dlrActionRef:
      if SameText(R.Name, 'Action') then
      begin
        Result  := True;
        ASettled:= (R.ValueKind <> 'string') and DfmPropsCanonical(R) and DfmPropsIsAscii(R.ValueText);
        if ASettled then AValue:= R.ValueText;
      end;
    dlrShownOnCreate:
      if (R.StartLine = R.EndLine) and (R.ValueKind = 'ident') then
        if SameText(R.Name, 'FormStyle') and SameText(R.ValueText, 'fsMDIChild') then
        begin
          AValue:= 'FormStyle = fsMDIChild';
          Result:= True;
        end
        else if SameText(R.Name, 'Visible') and SameText(R.ValueText, 'True') then AValue:= 'Visible = True';
  end;
end;

{ Emulates one text reader over AView. True = settled (AValue is the text reader's
  answer); False = a case the rows cannot settle exactly: read the text. }
function DfmPropsAnswer(const AView: TDfmPropsView; AReader: TDfmLineReader; AFromLine, AToLine: Integer;
  out AValue: string): Boolean;
var
  E   : TDfmLineEvent;
  Stop: Boolean;
begin
  AValue:= '';
  Result:= True;
  for E in DfmLineEvents(AView, AFromLine, AToLine) do
  begin
    Stop:= False;
    case E.Kind of
      DLE_HEADER_OBJECT                         : Stop:= True;
      DLE_HEADER_OTHER, DLE_ITEM_END, DLE_OBJ_END: Stop:= AReader = dlrShownOnCreate;
      DLE_ITEM                                  : Stop:= AReader = dlrCaption;
      DLE_PROP                                  : Stop:= DfmPropsAnswerRow(AView.Rows[E.Row], AReader, AValue, Result);
    end;
    if Stop then Break;
  end;
end;
{ Table-or-text front of the three readers; ARange* as the text reader takes them. }
function DfmPropsRead(AReader: TDfmLineReader; const AStores: array of TSQLiteSymbolStore; const ADfmPath: string;
  AStartLine, AEndLine: Integer): string;
var
  View   : TDfmPropsView;
  ByTable: Boolean;
begin
  ByTable:= False;
  Result := '';
  if LoadDfmPropsView(ADfmPath, AStores, View) then
    { the text DfmShownOnCreate starts at line 2 whatever the root's line: only a root on line 1 is the same walk }
    ByTable:= if AReader = dlrShownOnCreate then (View.Objs[0].StartLine = 1) and DfmPropsAnswer(View, AReader, 2, MaxInt, Result)
              else DfmPropsAnswer(View, AReader, AStartLine + 1, AEndLine, Result);
  if GetEnvironmentVariable(ENV_DFM_PROPS_DBG) = '1' then
    Writeln(ErrOutput, '[dfm-props] ', IfThen(ByTable, 'table', 'text'), ' ', DLR_NAMES[AReader], ' ', ExtractFileName(ADfmPath));
  if ByTable then Exit;
  case AReader of
    dlrCaption      : Result:= ReadCaption(ADfmPath, AStartLine, AEndLine);
    dlrActionRef    : Result:= ReadActionRef(ADfmPath, AStartLine, AEndLine);
    dlrShownOnCreate: Result:= DfmShownOnCreate(ADfmPath);
  end;
end;

/// <summary>Finds a component symbol by name within a .dfm file.</summary>
function FindComponent(AStore: TSQLiteSymbolStore; ADfmFileId: Int64; const AName: string): TSymbol;
var
  Q: TFDQuery;
begin
  Result:= Default(TSymbol);
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    Q.SQL.Text:= 'SELECT * FROM symbols WHERE kind = ''component'' AND name = :n ' + 'AND file_id = :fid LIMIT 1';
    Q.ParamByName('n'  ).AsWideString  := AName;
    Q.ParamByName('fid').AsLargeInt:= ADfmFileId;
    Q.Open;
    if not Q.IsEmpty then Result:= AStore.GetSymbolById(Q.FieldByName('id').AsLargeInt);
  finally
    Q.Free;
  end;
end; // function

/// <summary>Resolves the caption a tester presses in form ANode to invoke the
/// launching routine ARoutine: direct event-binding, Action-linked caption, or by
/// walking callers of ARoutine within the same form. '' if none found.</summary>
function CaptionForHandler(AStore: TSQLiteSymbolStore; const ANode: TFormNode; const ARoutine: string; AVisited: TDictionary<string, Boolean>): string;
var
  Q            : TFDQuery      ;
  Line         : Integer       ;
  Ctrl         : TSymbol       ;
  ActSym       : TSymbol       ;
  ActName      : string        ;
  Cap          : string        ;
  Lines        : TArray<string>;
  LineIdx      : Integer       ;
  OwnerClass   : string        ;
  CallerRoutine: string        ;
begin
  Result:= '';
  if AVisited.ContainsKey(ARoutine) then Exit;
  AVisited.Add(ARoutine, True);

  // (1) direct event-binding in this form's dfm
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    Q.SQL.Text:= 'SELECT start_line FROM refs ' + 'WHERE kind = ''event-binding'' AND name_text = :h AND file_id = :fid ' + 'ORDER BY start_line LIMIT 1';
    Q.ParamByName('h').AsWideString:= ARoutine;
    Q.ParamByName('fid').AsLargeInt:= ANode.DfmFileId;
    Q.Open;
    if not Q.IsEmpty then
    begin
      Line:= Q.FieldByName('start_line').AsInteger;
      Ctrl:= AStore.FindContainingSymbol(ANode.DfmFileId, Line);
      if Ctrl.Name <> '' then
      begin
        Cap:= DfmPropsRead(dlrCaption, [AStore], ANode.DfmPath, Ctrl.StartLine, Ctrl.EndLine); { 151 Y2: table first }
        if Cap <> '' then
        begin
          Q.Free;
          Q:= nil;
          Exit(Cap);
        end;
        // (2) control bound via Action: read "Action = X", resolve X's caption.
        ActName:= DfmPropsRead(dlrActionRef, [AStore], ANode.DfmPath, Ctrl.StartLine, Ctrl.EndLine); { 151 Y2 }
        if ActName <> '' then
        begin
          ActSym:= FindComponent(AStore, ANode.DfmFileId, ActName);
          if ActSym.Name <> '' then
          begin
            Cap:= DfmPropsRead(dlrCaption, [AStore], ANode.DfmPath, ActSym.StartLine, ActSym.EndLine); { 151 Y2 }
            if Cap <> '' then
            begin
              Q.Free;
              Q:= nil;
              Exit(Cap);
            end;
          end;
        end;
      end; // if
    end; // if
  finally
    Q.Free;
  end; // try

  // (3) walk callers of ARoutine WITHIN this form's own .pas.
  // Implementation method bodies are NOT indexed as symbols (method symbols are
  // single-line at their declaration). Reuse FindEnclosingImpl text-scan over
  // the form's own .pas lines to find callers.
  Lines:= ReadPasLinesScrubbed(ANode.PasPath);
  for LineIdx:= 0 to Length(Lines) - 1 do
  begin
    if Pos(ARoutine, Lines[LineIdx]) = 0 then Continue;  // dl:ok pos-for-contains@84f7 -- REVIEWED SLZ-S11 2026-11-22: needle ARoutine may be empty: Pos('',s)=0 but s.Contains('') is True, so Contains is not equivalent here
    OwnerClass   := '';
    CallerRoutine:= '';
    if FindEnclosingImpl(Lines, LineIdx + 1, OwnerClass, CallerRoutine) and SameText(OwnerClass, ANode.FormClass) and not SameText(CallerRoutine, ARoutine) then
    begin
      Cap:= CaptionForHandler(AStore, ANode, CallerRoutine, AVisited);
      if Cap <> '' then Exit(Cap);
    end;
  end;
end; // function

/// <summary>Runs the bare-name caller `refs` query for ARoutine against the
/// primary store PLUS every store in AExtraStores, appending (file_id, start_line,
/// path) rows from each. Multi-DB scope: a call site may live in a different index
/// (e.g. COMMON) than the form being resolved. Rows are NOT deduped here -- the
/// caller's AVisited set already prevents re-walking the same (owner.routine).</summary>
/// <param name="APrimary">The project store (owns form enumeration); queried first.</param>
/// <param name="AExtraStores">Additional caller-search-scope stores; may be empty.</param>
/// <param name="ARoutine">Bare method name to match on refs.name_text.</param>
/// <returns>All matching ref rows across the stores.</returns>
type
  TCallerRefRow = record FileId: Int64; StartLine: Integer; Path: string; Store: TSQLiteSymbolStore; end;

function QueryNameCallerRows(APrimary: TSQLiteSymbolStore;
  const AExtraStores: TArray<TSQLiteSymbolStore>; const ARoutine: string): TArray<TCallerRefRow>;
var
  Stores: TArray<TSQLiteSymbolStore>;
  St    : TSQLiteSymbolStore;
  Q     : TFDQuery;
  Rows  : TList<TCallerRefRow>;
  Row   : TCallerRefRow;
begin
  Rows:= TList<TCallerRefRow>.Create;
  try
    Stores:= [APrimary];
    for St in AExtraStores do Stores:= Stores + [St];
    for St in Stores do
    begin
      if St = nil then Continue;
      Q:= TFDQuery.Create(nil);
      try
        Q.Connection:= St.GetConnection;
        Q.SQL.Text:=
          'SELECT r.file_id AS fid, r.start_line AS sl, f.path AS p ' +
          'FROM refs r JOIN files f ON f.id = r.file_id ' +
          'WHERE r.name_text = :rout AND f.language LIKE ''delphi%''';
        Q.ParamByName('rout').AsWideString:= ARoutine;
        Q.Open;
        while not Q.Eof do
        begin
          Row.FileId   := Q.FieldByName('fid').AsLargeInt;  // dl:ok field-by-name-in-loop@dbb5 -- REVIEWED SLZ-S11 2026-11-22: one FieldByName per row over a short metadata/index result; caching TField refs is a perf refactor with no measured cost
          Row.StartLine:= Q.FieldByName('sl' ).AsInteger;
          Row.Path     := Q.FieldByName('p'  ).AsString;
          Row.Store    := St;
          Rows.Add(Row);
          Q.Next;
        end;
      finally
        Q.Free;
      end;
    end;
    Result:= Rows.ToArray;
  finally
    Rows.Free;
  end;
end;

/// <summary>Recursively walks the call graph upward from (AOwnerClass, ARoutine)
/// to find the nearest ancestor call site that lies within a navigable form.
/// Cycle-safe via AVisited keyed as 'OwnerClass.Routine' -- no depth cap; the
/// visited set is the only termination guard.
/// On success sets AFormClass to the form class and AFormRoutine to the method
/// within that form that initiates the chain; returns True.</summary>
/// <remarks>False positives are possible when method names are non-unique across
/// the codebase; accepted trade-off for unlimited-depth traversal without full
/// type inference.
/// v4 Layer 1 (interface-method dispatch) needs NO extra code here: the caller
/// query below matches by bare method NAME with no owner-class filter, so a call
/// site that dispatches through an interface reference (APlan.EditForm, where the
/// launch body lives in the concrete C.EditForm) is already found -- the concrete
/// method and every interface call site share the same name_text, and the call
/// site's enclosing_symbol_id resolves to the calling form. See the query comment
/// below and docs/superpowers/specs/2026-07-05-forms-csv-v4-hook-and-interface-navigation-design.md
/// section D1 (branch (a) diagnosis).</remarks>
function FindNearestFormCaller(  // dl:ok too-many-parameters@c880 -- REVIEWED SLZ-S11 2026-11-22: measured 9 parameters (max 7); the walker's in/out state, a record is outside the mechanical SLZ batch
  AStore       : TSQLiteSymbolStore;
  const AOwnerClass, ARoutine: string;
  AClassToNode : TDictionary<string, TFormNode>;
  APasLines    : TDictionary<string, TArray<string>>;
  AVisited     : TDictionary<string, Boolean>;
  const AExtraStores: TArray<TSQLiteSymbolStore>;
  out AFormClass  : string;
  out AFormRoutine: string
): Boolean;
var
  Key : string             ;
  Rows: TArray<TCallerRefRow>;
  R   : TCallerRefRow      ;
  Arr : TArray<string>     ;
  COwner: string           ;
  CRout : string           ;
begin
  Result      := False;
  AFormClass  := '';
  AFormRoutine:= '';
  Key:= AOwnerClass + '.' + ARoutine;
  if AVisited.ContainsKey(Key) then Exit;
  AVisited.Add(Key, True);
  { Name-only caller query: match by bare method name_text, NOT by receiver
    type or owner class. This is what makes the v4 Layer 1 interface-method
    bridge work with no extra machinery: when the launch body lives in a
    concrete C.M (e.g. TDirectPlan4.EditThing constructs the editor form) but
    the call site dispatches through an interface reference (APlan.EditThing in
    the calling form), the interface call site is indexed as a plain 'EditThing'
    ref whose enclosing_symbol_id resolves to the calling form's method. Because
    this query keys on name_text alone, that interface-dispatch call site is
    already returned here -- no HeritageInterfaces / type_ancestors lookup is
    needed (would be dead code; YAGNI). The same holds for the Layer 2 hook
    continuation (Task 3): once the hook edge is synthesized, the fan-in lands
    on THookPlan4.EditThing and this same name walk carries it up to the form.
    (Trade-off: name-only matching can over-match a same-named method on an
    unrelated class -- the accepted false-positive noted in <remarks> above;
    a receiver-type index (spec D5.1) would tighten it if that ever bites.)
    Multi-DB: QueryNameCallerRows fans this same query out across AExtraStores
    too, so a call site living in a different index (e.g. COMMON) is found. }
  Rows:= QueryNameCallerRows(AStore, AExtraStores, ARoutine);
  for R in Rows do
  begin
    if not APasLines.TryGetValue(R.Path, Arr) then
    begin
      Arr:= ReadPasLinesScrubbed(R.Path);
      APasLines.Add(R.Path, Arr);
    end;
    COwner:= '';
    CRout := '';
    if (R.StartLine >= 1) and (R.StartLine <= Length(Arr)) and  // dl:ok manual-inrange@a947 -- REVIEWED SLZ-S11 2026-11-22: fixer d8ebefa10 declines this shape (mixed with other operands / no System.Math); the explicit bounds read as clearly as InRange
       FindEnclosingImpl(Arr, R.StartLine, COwner, CRout) and
       (COwner <> '') and (CRout <> '') then
    begin
      if AClassToNode.ContainsKey(COwner) then
      begin
        AFormClass  := COwner;
        AFormRoutine:= CRout;
        Exit(True);
      end
      else if FindNearestFormCaller(AStore, COwner, CRout, AClassToNode,
                                    APasLines, AVisited, AExtraStores,
                                    AFormClass, AFormRoutine) then
        Exit(True);
    end;
  end; // for
end; // function

/// <summary>v4 Layer 2 hook continuation. When the fan-in dead-ends on a
/// standalone form-launching routine R whose only reference is a proc-variable
/// registration (AHookField := R, invisible to refs -- see spec D2), this
/// resumes the walk from the hook field's INVOCATION sites. It finds every
/// 'call' ref to AHookField (e.g. ThingHook() inside THookPlan4.EditThing),
/// takes each call's enclosing class.method via FindEnclosingImpl, and hands it
/// to FindNearestFormCaller so the SAME name-based interface bridge (Task 2)
/// carries it up to a navigable form (frmRoot4.btnPlanClick). Returns the first
/// form ancestor found. AVisited is shared with the caller's walk so the 1->many
/// hook fan-in cannot loop; a hook field seen once is not re-expanded.</summary>
/// <remarks>Detection of the AHookField binding is a text-scan built in
/// BuildEdges (HandlerToHook); this function consumes the resolved field name and
/// only issues indexed refs queries. v4 bridges ONE hook hop (spec Out of scope).</remarks>
function FindFormViaHook(  // dl:ok too-many-parameters@41f6 -- REVIEWED SLZ-S11 2026-11-22: measured 8 parameters (max 7); the walker's in/out state, a record is outside the mechanical SLZ batch
  AStore       : TSQLiteSymbolStore;
  const AHookField: string;
  AClassToNode : TDictionary<string, TFormNode>;
  APasLines    : TDictionary<string, TArray<string>>;
  AVisited     : TDictionary<string, Boolean>;
  const AExtraStores: TArray<TSQLiteSymbolStore>;
  out AFormClass  : string;
  out AFormRoutine: string
): Boolean;
var
  Stores: TArray<TSQLiteSymbolStore>;
  St    : TSQLiteSymbolStore;
  Q     : TFDQuery      ;
  SL    : Integer       ;
  Path  : string        ;
  Arr   : TArray<string>;
  COwner: string        ;
  CRout : string        ;
  HKey  : string        ;
begin
  Result      := False;
  AFormClass  := '';
  AFormRoutine:= '';
  if AHookField = '' then Exit;
  HKey:= '(hook)' + AHookField; // distinct namespace from OwnerClass.Routine keys
  if AVisited.ContainsKey(HKey) then Exit;
  AVisited.Add(HKey, True);
  { Invocation sites of the hook field: the proc-variable is CALLED here
    (ThingHook() inside THookPlan4.EditThing). Unlike the registration line,
    the invocation IS indexed as a plain 'call' ref (verified via dump-refs:
    name=ThingHook kind=call enc=THookPlan4.EditThing). Its enclosing routine
    rejoins the Task-2 name-based interface walk back to the calling form.
    Multi-DB: this query (unlike QueryNameCallerRows) also filters on the
    call-site ref kind, so it fans out across AStore + AExtraStores itself
    rather than reusing the helper. v(ADP3 T3i review round 4): the kind is NOT
    named as a literal here -- it is whatever CallSiteRefKindSql emits, see
    REF_KIND_CALL in DRagLint.Core.Model. }
  Stores:= [AStore];
  for St in AExtraStores do Stores:= Stores + [St];
  for St in Stores do
  begin
    if St = nil then Continue;
    Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= St.GetConnection;
      Q.SQL.Text:=
        'SELECT r.file_id AS fid, r.start_line AS sl, f.path AS p ' +
        'FROM refs r JOIN files f ON f.id = r.file_id ' +
        // v(ADP3 T3i review round 2): CallSiteRefKindSql, not a literal. This asks
        // the same "what kind is a call" question REF_KIND_CALL exists to own, and
        // it was correct only because the value happened to be unchanged.
        'WHERE r.name_text = :h AND ' + CallSiteRefKindSql('r') +
        ' AND f.language LIKE ''delphi%''';
      Q.ParamByName('h').AsWideString:= AHookField;
      Q.Open;
      while not Q.Eof do
      begin
        SL  := Q.FieldByName('sl' ).AsInteger;  // dl:ok field-by-name-in-loop@b1d7 -- REVIEWED SLZ-S11 2026-11-22: one FieldByName per row over a short metadata/index result; caching TField refs is a perf refactor with no measured cost
        Path:= Q.FieldByName('p'  ).AsString;
        if not APasLines.TryGetValue(Path, Arr) then
        begin
          Arr:= ReadPasLinesScrubbed(Path);
          APasLines.Add(Path, Arr);
        end;
        COwner:= '';
        CRout := '';
        if InRange(SL, 1, Length(Arr)) and
           FindEnclosingImpl(Arr, SL, COwner, CRout) and
           (COwner <> '') and (CRout <> '') then
        begin
          if AClassToNode.ContainsKey(COwner) then
          begin
            AFormClass  := COwner;
            AFormRoutine:= CRout;
            Exit(True);
          end
          else if FindNearestFormCaller(AStore, COwner, CRout, AClassToNode,
                                        APasLines, AVisited, AExtraStores,
                                        AFormClass, AFormRoutine) then
            Exit(True);
        end;
        Q.Next;
      end; // while
    finally
      Q.Free;
    end;
  end; // for St
end; // function

/// <summary>Builds launch edges X -> Y across all forms using two passes:
/// (1) construction-site refs by class name (TClass.Create / CreateForm); and
/// (2) singleton show-site refs by instance name (formName.ShowModal/.Execute).
/// When the immediate launch site is in a non-form class, recursively walks the
/// call graph upward (unlimited depth, cycle-safe via visited set) until a
/// navigable form ancestor is found. Duplicate (From, To, Caption) triples are
/// suppressed.</summary>
function BuildEdges(AStore: TSQLiteSymbolStore; ANodes: TList<TFormNode>; AClassToNode: TDictionary<string, TFormNode>; const AExtraStores: TArray<TSQLiteSymbolStore>): TList<TFormEdge>;
var
  Y         : TFormNode                          ;
  Q         : TFDQuery                           ;
  PasLines  : TDictionary<string, TArray<string>>;
  SeenEdges : TStringList                        ;
  St        : TSQLiteSymbolStore                 ;
  Stores    : TArray<TSQLiteSymbolStore>         ;
  { v4 Layer 2: routine-name-lowercased -> hook-field-name. Populated once by
    BuildHookMap from a text-scan (proc-var registrations are invisible to refs;
    see spec D2). Consulted only when a standalone launcher dead-ends. }
  HandlerToHook: TDictionary<string, string>    ;
  Spellings : TNameSpellings                     ;

  function FileLines(const APath: string): TArray<string>;
  begin
    if not PasLines.TryGetValue(APath, Result) then
    begin
      Result:= ReadPasLinesScrubbed(APath);
      PasLines.Add(APath, Result);
    end;
  end;

  /// <summary>v4 Layer 2 pre-pass. Scans every indexed delphi .pas ONCE and
  /// records proc-variable hook registrations of shape "H := R" (optionally
  /// "Unit.H := R"), where R is a KNOWN form-launching routine, into
  /// HandlerToHook (R-lowercased -> H). The launcher set is derived in the same
  /// scan: a routine is a launcher iff a line in its body constructs one of the
  /// project's form classes (IsLaunchLine) -- exactly the launchers the main
  /// passes resolve. Strictness (simple-identifier LHS/RHS, ':=' assignment,
  /// launcher-only RHS) keeps the scan from synthesizing edges for ordinary
  /// assignments: the existing hook-free formsmap fixture yields an empty map.</summary>
  procedure BuildHookMap;
  var
    Launchers: TDictionary<string, Boolean>;
    Paths    : TStringList                 ;
    QF       : TFDQuery                     ;
    PIdx     : Integer                      ;
    Lines    : TArray<string>              ;
    LIdx     : Integer                      ;
    T        : string                      ;
    OC, Rout : string                      ;
    N        : TFormNode                   ;
    Launches : Boolean                     ;

    { True if the trimmed line assigns a bare (optionally single-dot-qualified)
      identifier LHS the value of a bare identifier RHS: "<lhs> := <rhs>" with an
      optional trailing ';'. Returns the LHS field (last dotted segment) and RHS
      identifier. Rejects anything with call parens, operators, or extra tokens. }
    function ParseHookAssign(const ALine: string; out AField, ARhs: string): Boolean;
    var
      S, L, R: string;
      P      : Integer;
      I      : Integer;
      DotP   : Integer;

      function IsIdent(const V: string): Boolean;
      var K: Integer;
      begin
        Result:= V <> '';
        for K:= 1 to Length(V) do
          if not CharInSet(V[K], ['A'..'Z','a'..'z','0'..'9','_']) then Exit(False);
      end;

    begin
      Result:= False;
      AField:= '';
      ARhs:= '';
      S:= Trim(ALine);
      P:= Pos(':=', S);
      if P = 0 then Exit;
      L:= Trim(Copy(S, 1, P - 1));
      R:= Trim(Copy(S, P + 2, MaxInt));
      // strip a single trailing ';' (and any trailing spaces) from the RHS
      if (R <> '') and (R[Length(R)] = ';') then R:= Trim(Copy(R, 1, Length(R) - 1));
      // strip a single leading '@' so the address-of idiom ":= @Routine" matches
      // the same as the bare ":= Routine" form (both bind the same launcher name).
      if (R <> '') and (R[1] = '@') then R:= Trim(Copy(R, 2, MaxInt));
      // RHS must be a single bare identifier (the launcher routine, address-of)
      if not IsIdent(R) then Exit;
      // LHS: bare identifier, or exactly one qualifier "Unit.Field" -- take Field
      DotP:= 0;
      for I:= 1 to Length(L) do
        if L[I] = '.' then
        begin
          if DotP <> 0 then Exit; // more than one dot -> not a simple hook field
          DotP:= I;
        end
        else if not CharInSet(L[I], ['A'..'Z','a'..'z','0'..'9','_']) then
          Exit; // any other char (space, paren, index) -> reject
      AField:= if DotP > 0 then Copy(L, DotP + 1, MaxInt) else L;
      if not IsIdent(AField) then Exit;
      ARhs:= R;
      Result:= True;
    end;

  begin
    Launchers:= TDictionary<string, Boolean>.Create;
    Paths    := TStringList.Create;
    try
      // Collect distinct delphi .pas paths (+ their file ids for line caching).
      QF:= TFDQuery.Create(nil);
      try
        QF.Connection:= AStore.GetConnection;
        QF.SQL.Text:=
          'SELECT DISTINCT f.id AS fid, f.path AS p FROM files f ' +
          'WHERE f.language LIKE ''delphi%''';
        QF.Open;
        while not QF.Eof do
        begin
          Paths.AddObject(QF.FieldByName('p').AsString,  // dl:ok field-by-name-in-loop@a6ae -- REVIEWED SLZ-S11 2026-11-22: one FieldByName per row over a short metadata/index result; caching TField refs is a perf refactor with no measured cost
                          TObject(NativeInt(QF.FieldByName('fid').AsLargeInt)));
          QF.Next;
        end;
      finally
        QF.Free;
      end;

      // Pass A: derive the launcher-routine set (a routine whose body constructs
      // one of the project's form classes).
      for PIdx:= 0 to Paths.Count - 1 do
      begin
        Lines:= FileLines(Paths[PIdx]);
        for LIdx:= 0 to Length(Lines) - 1 do
        begin
          Launches:= False;
          for N in ANodes do
            if IsLaunchLine(Lines[LIdx], N.FormClass) then begin Launches:= True;
            Break; end;
          if not Launches then Continue;
          OC:= '';
          Rout:= '';
          if FindEnclosingImpl(Lines, LIdx + 1, OC, Rout) and (Rout <> '') then
            Launchers.AddOrSetValue(LowerCase(Rout), True);
        end;
      end;

      // Pass B: record H := R registrations whose RHS R is a known launcher.
      for PIdx:= 0 to Paths.Count - 1 do
      begin
        Lines:= FileLines(Paths[PIdx]);
        for var LItem in Lines do
        begin
          T:= LItem;
          if not T.Contains(':=') then Continue;
          if (ParseHookAssign(T, OC, Rout)) and (Launchers.ContainsKey(LowerCase(Rout))) then HandlerToHook.AddOrSetValue(LowerCase(Rout), OC);
        end;
      end;
    finally
      Launchers.Free;
      Paths.Free;
    end;
  end;

  /// <summary>ALaunch carries OpenedBy, Modal, LaunchPath and LaunchLine.</summary>
  procedure TryAddEdge(const AFrom, ATo, ACaption, AHandler: string; const ALaunch: TFormEdge);
  var EKey: string; E: TFormEdge;
  begin
    EKey:= AFrom + #1 + ATo + #1 + ACaption + #1 + AHandler;
    if SeenEdges.IndexOf(EKey) >= 0 then Exit;
    SeenEdges.Add(EKey);
    E:= Default(TFormEdge);
    E.FromClass:= AFrom;
    E.ToClass  := ATo;
    E.Caption  := ACaption;
    E.Handler  := AHandler;
    E.OpenedBy := ALaunch.OpenedBy;
    E.Modal    := ALaunch.Modal;
    E.LaunchPath:= ALaunch.LaunchPath;
    E.LaunchLine:= ALaunch.LaunchLine;
    Result.Add(E);
  end;

  /// <summary>Resolves and records one launch edge from a single ref row.
  /// AIsShowSite = True uses IsShowLine (instance-name show pattern);
  /// False uses IsLaunchLine (class-name construction pattern).
  /// When the enclosing class is not a form, calls FindNearestFormCaller to
  /// walk the call graph upward until a form ancestor is found.</summary>
  procedure ProcessSite(APasFileId: Int64; ALaunchLine: Integer; const APath: string;  // dl:ok too-many-exit-points@6a50, unused-parameter@7a24 -- REVIEWED SLZ-S11 2026-11-22: parameter kept for signature symmetry with the sibling resolver routines
    const ATargetClass, ATargetName: string; AIsShowSite: Boolean);
  var
    Arr     : TArray<string>;
    OC, Rout: string        ;
    Cap     : string        ;
    FormCls : string        ;
    FormRout: string        ;
    XN      : TFormNode     ;
    Opener  : string        ;
    Launch  : TFormEdge     ;
  begin
    Arr:= FileLines(APath);
    if (ALaunchLine < 1) or (ALaunchLine > Length(Arr)) then Exit;
    if AIsShowSite then
    begin
      if not IsShowLine(Arr[ALaunchLine - 1], ATargetName) and not ShowsInWith(Arr, ALaunchLine - 1, ATargetName) then Exit;
    end
    else
      if not IsLaunchLine(Arr[ALaunchLine - 1], ATargetClass) then Exit;
    if not FindEnclosingImpl(Arr, ALaunchLine, OC, Rout) then Exit;
    if SameText(OC, ATargetClass) then Exit; // self-launch
    // v6: who holds the launch line, and whether it is modal, for the tester columns.
    Opener:= if OC <> '' then OC + '.' + Rout else TPath.GetFileNameWithoutExtension(APath) + '.' + Rout;
    Launch:= Default(TFormEdge);
    Launch.OpenedBy  := Opener;
    Launch.Modal     := LineModal(Arr[ALaunchLine - 1]);
    Launch.LaunchPath:= APath;
    Launch.LaunchLine:= ALaunchLine;
    if OC = '' then
    begin
      // Call site is inside a standalone function (no class owner).
      // Try upward graph walk to find a form ancestor; if none, record the
      // unit.function as a synthetic caller so the form is not labelled DEAD
      // (it is reachable via factory/hook, just not statically traceable).
      FormCls := '';
      FormRout:= '';
      var Vis2s:= TDictionary<string, Boolean>.Create;
      try
        var Hooked:= False;  // dl:ok overwrite-before-read@aa58 -- REVIEWED SLZ-S11 2026-11-22: initial value kept as the documented default of the hook search; dead store is harmless
        var HookField:= '';
        if not (FindNearestFormCaller(AStore, '', Rout, AClassToNode, PasLines, Vis2s,  // dl:ok ifthen-to-if-expression@3201 -- REVIEWED SLZ-S11 2026-11-22: fixer d8ebefa10 declines this shape (array-concat or generic-call arm that hit E2010/F2084); kept as if/else
                                      AExtraStores, FormCls, FormRout) and
                AClassToNode.TryGetValue(FormCls, XN)) then
          // v4 Layer 2: the direct fan-in dead-ended. If Rout is a hook handler
          // (registered as HookField := Rout, invisible to refs), resume from the
          // hook field's invocation sites -- which rejoin the interface walk to a
          // form. Reuse the SAME visited set so the fan-in cannot loop.
          Hooked:= if HandlerToHook.TryGetValue(LowerCase(Rout), HookField) then FindFormViaHook(AStore, HookField, AClassToNode, PasLines, Vis2s, AExtraStores, FormCls, FormRout) and AClassToNode.TryGetValue(FormCls, XN) else False
        else
          Hooked:= True; // direct walk already reached a form

        if Hooked then
        begin
          var Vis3s:= TDictionary<string, Boolean>.Create;
          try
            Cap:= CaptionForHandler(AStore, XN, FormRout, Vis3s);
          finally
            Vis3s.Free;
          end;
          if Cap = '' then Cap:= '(via ' + Rout + ')';
          TryAddEdge(FormCls, ATargetClass, Cap, FormRout, Launch);
        end
        else
          TryAddEdge(Opener, ATargetClass, '(via hook)', Rout, Launch);
      finally
        Vis2s.Free;
      end;
      Exit;
    end;
    if AClassToNode.TryGetValue(OC, XN) then
    begin
      // Direct form launcher - resolve caption from DFM event binding
      var Vis1:= TDictionary<string, Boolean>.Create;
      try
        Cap:= CaptionForHandler(AStore, XN, Rout, Vis1);
      finally
        Vis1.Free;
      end;
      if Cap = '' then Cap:= '(via ' + Rout + ')';
      TryAddEdge(OC, ATargetClass, Cap, Rout, Launch);
    end
    else
    begin
      // Non-form launcher: walk the call graph upward to find the ancestor form
      FormCls := '';
      FormRout:= '';
      var Vis2:= TDictionary<string, Boolean>.Create;
      try
        if FindNearestFormCaller(AStore, OC, Rout, AClassToNode, PasLines, Vis2,
                                 AExtraStores, FormCls, FormRout) and
           AClassToNode.TryGetValue(FormCls, XN) then
        begin
          var Vis3:= TDictionary<string, Boolean>.Create;
          try
            Cap:= CaptionForHandler(AStore, XN, FormRout, Vis3);
          finally
            Vis3.Free;
          end;
          if Cap = '' then Cap:= '(via ' + Rout + ')';
          TryAddEdge(FormCls, ATargetClass, Cap, FormRout, Launch);
        end;
      finally
        Vis2.Free;
      end;
    end;
  end;

begin
  Result       := TList<TFormEdge>.Create;
  PasLines     := TDictionary<string, TArray<string>>.Create;
  SeenEdges    := TStringList.Create;
  HandlerToHook:= TDictionary<string, string>.Create;
  SeenEdges.Sorted    := True;
  SeenEdges.Duplicates:= dupIgnore;
  Spellings:= nil;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    // v4 Layer 2: text-scan proc-var hook registrations BEFORE the launch passes
    // so any launcher dead-end can consult HandlerToHook. Empty for hook-free
    // projects (the map stays empty and the branch below is a no-op).
    BuildHookMap;
    // Fan Pass 1/2 across the primary store plus every extra store (mirrors the
    // hook-invocation loop above): with AExtraStores empty this is exactly
    // [AStore], one iteration, so single-DB behavior is unchanged.
    Stores:= [AStore];
    for St in AExtraStores do Stores:= Stores + [St];
    Spellings:= TNameSpellings.Create(Stores, FormNames(ANodes));
    for Y in ANodes do
    begin
      for St in Stores do
      begin
        if St = nil then Continue;
        Q.Connection:= St.GetConnection;

        // Pass 1: construction sites -- refs by class name (TClass.Create / CreateForm)
        Q.Close;
        Q.SQL.Text:=
          'SELECT r.file_id AS fid, r.start_line AS sl, f.path AS p ' +
          'FROM refs r JOIN files f ON f.id = r.file_id ' +
          'WHERE r.name_text IN (' + Spellings.InList(St, Y.FormClass) + ') AND f.language LIKE ''delphi%''';
        Q.Open;
        while not Q.Eof do
        begin
          ProcessSite(Q.FieldByName('fid').AsLargeInt,  // dl:ok field-by-name-in-loop@4ae9 -- REVIEWED SLZ-S11 2026-11-22: one FieldByName per row over a short metadata/index result; caching TField refs is a perf refactor with no measured cost
                      Q.FieldByName('sl' ).AsInteger,
                      Q.FieldByName('p'  ).AsString,
                      Y.FormClass, Y.FormName, False);
          Q.Next;
        end; // while

        // Pass 2: singleton show sites -- refs by instance name (.ShowModal / .Execute)
        Q.Close;
        Q.SQL.Text:=
          'SELECT r.file_id AS fid, r.start_line AS sl, f.path AS p ' +
          'FROM refs r JOIN files f ON f.id = r.file_id ' +
          'WHERE r.name_text IN (' + Spellings.InList(St, Y.FormName) + ') AND f.language LIKE ''delphi%''';
        Q.Open;
        while not Q.Eof do
        begin
          ProcessSite(Q.FieldByName('fid').AsLargeInt,  // dl:ok field-by-name-in-loop@4ae9 -- REVIEWED SLZ-S11 2026-11-22: one FieldByName per row over a short metadata/index result; caching TField refs is a perf refactor with no measured cost
                      Q.FieldByName('sl' ).AsInteger,
                      Q.FieldByName('p'  ).AsString,
                      Y.FormClass, Y.FormName, True);
          Q.Next;
        end; // while
      end; // for St
    end; // for Y
  finally
    Q.Free;
    Spellings.Free;
    PasLines.Free;
    SeenEdges.Free;
    HandlerToHook.Free;
  end; // try
end; // function

/// <summary>Determines the root form class from the sibling .dpr the way the VCL
/// does: TApplication.CreateForm makes the FIRST form it creates the main form.
/// Scans lines in order up to the first line containing Application.Run and
/// returns the first Application.CreateForm(Tclass) whose class is a form node
/// (a data module is not one) inside the block that runs it: a column-0 'begin',
/// 'procedure' or 'function' line starts a new block and forgets what an earlier
/// one created, so a bootstrap procedure above the main block never wins.
/// "CreateForm(TdmStyles,...); CreateForm(TfrmMAIN,...); CreateForm(TfrmAux,...); Application.Run;"
/// yields TfrmMAIN (FORMS-REACH-1 1.69; it was the LAST form before).
/// Application.MainFormOnTaskbar does not change which form is the main form.
/// Fallback when no match: the form node with the highest out-degree in AEdges
/// (the navigation hub).</summary>
/// <param name="AProjectFile">Path to the .dproj; .dpr is derived from it.</param>
/// <param name="ARootForm">Explicit override; returned unchanged if non-empty.</param>
/// <param name="AClassToNode">Form-class to node lookup for membership test.</param>
/// <param name="AEdges">All launch edges; used for the out-degree fallback.</param>
/// <returns>The detected root class name, or '' if none can be resolved.</returns>
function DetectRoot(const AProjectFile, ARootForm: string; AClassToNode: TDictionary<string, TFormNode>; AEdges: TList<TFormEdge>): string;
var
  DprPath : string                      ;
  Lines   : TArray<string>              ;
  L       : string                      ;
  Frag    : string                      ;
  StartPos: Integer                     ;
  FragEnd : Integer                     ;
  Cls     : string                      ;
  Best    : string                      ;
  OutDeg  : TDictionary<string, Integer>;
  E       : TFormEdge                   ;
  MaxDeg  : Integer                     ;
  Deg     : Integer                     ;
  Pair    : TPair<string, Integer>      ;
begin
  if ARootForm <> '' then Exit(ARootForm);
  Result:= '';
  if AProjectFile = '' then Exit;
  DprPath:= TPath.ChangeExtension(AProjectFile, '.dpr');
  if not TFile.Exists(DprPath) then Exit;
  Lines:= ReadSourceFileLines(DprPath);
  Best:= '';
  for L in Lines do
  begin
    // A new top-level block: what an earlier routine created is not the main form.
    if TRegEx.IsMatch(L, '^(begin|procedure|function)\b', [roIgnoreCase]) then Best:= '';
    // Determine scan limit: if this line also contains Application.Run, only
    // consider CreateForm calls that appear BEFORE the Application.Run position.
    var RunPos:= Pos('Application.Run', L);
    var ScanLimit:= Length(L);
    var IsRunLine:= RunPos > 0;
    if IsRunLine then ScanLimit:= RunPos - 1;
    // Scan all Application.CreateForm( occurrences on this line up to ScanLimit.
    StartPos:= 1;
    while True do
    begin
      StartPos:= PosEx('Application.CreateForm(', L, StartPos);
      if (StartPos = 0) or (StartPos > ScanLimit) then Break;
      // Advance StartPos past the matched keyword so the next iteration
      // continues after this occurrence.
      StartPos:= StartPos + Length('Application.CreateForm(');
      // Extract the class name token immediately after the opening paren.
      Frag:= Copy(L, StartPos, MaxInt);
      FragEnd:= 1;
      while (FragEnd <= Length(Frag)) and CharInSet(Frag[FragEnd], [' ', #9]) do Inc(FragEnd);
      var TokenEnd:= FragEnd;
      while (TokenEnd <= Length(Frag)) and CharInSet(Frag[TokenEnd], ['A'..'Z','a'..'z','0'..'9','_']) do Inc(TokenEnd);
      Cls:= Copy(Frag, FragEnd, TokenEnd - FragEnd);
      if (Best = '') and AClassToNode.ContainsKey(Cls) then Best:= Cls; // the FIRST form-node CreateForm of the block is the main form
    end; // while
    // After scanning CreateForms on this line: if it contains Application.Run, stop.
    if IsRunLine then
    begin
      Result:= Best;
      Exit;
    end;
  end; // for
  // Application.Run line not found: return whatever we collected.
  if Best <> '' then
  begin
    Result:= Best;
    Exit;
  end;
  // Out-degree fallback: pick the form node that launches the most other forms.
  OutDeg:= TDictionary<string, Integer>.Create;
  try
    for E in AEdges do
      if AClassToNode.ContainsKey(E.FromClass) then
      begin
        if OutDeg.ContainsKey(E.FromClass) then OutDeg[E.FromClass]:= OutDeg[E.FromClass] + 1  // dl:ok double-dictionary-lookup@8591 -- REVIEWED SLZ-S11 2026-11-22: small per-node map; TryGetValue rewrite is a perf refactor with no measured cost
        else OutDeg.Add(E.FromClass, 1);
      end;
    MaxDeg:= -1;
    Best:= '';
    for Pair in OutDeg do
    begin
      Deg:= Pair.Value;
      if Deg > MaxDeg then
      begin
        MaxDeg:= Deg;
        Best:= Pair.Key;
      end;
    end;
    Result:= Best;
  finally
    OutDeg.Free;
  end; // try
end; // function

const
  FORMS_CALLER_MAX_DEPTH = 6; // call_edges hops walked up from a launch routine
  FORMS_ALSO_MAX         = 3; // other ways listed in Notes before the count says the rest
  METHOD_INDEX           = 'index';
  METHOD_TEXT            = 'text scan';
  CONF_TRACED            = 'traced';
  CONF_HANDLER_ONLY      = 'handler-only';
  CONF_UNRESOLVED        = 'unresolved';
  IDENT_RX               = '[A-Za-z_][A-Za-z0-9_]*'; // R1: a Delphi identifier, for TRegEx patterns

type
  /// <summary>v6: one way into a form as found by the index pass or the text
  /// scan. Ways is empty when the handler is known but no control fires it.</summary>
  TNavEdge = record
    FromClass: string; // launching form class; 'Unit.Routine' for a synthetic text edge
    ToClass  : string;
    Handler  : string; // bare routine name in FromClass that starts the chain
    OpenedBy : string; // Owner.Routine / Unit.Routine holding the Create/Show
    Modal    : string; // Yes / No / ?
    Method   : string; // METHOD_INDEX / METHOD_TEXT
    Hint     : string; // "Before you start"
    Note     : string;
    ModalNote: string; // R1: where a dfm-derived Modal came from, or why it is '?'
    Ways     : TArray<TNavWay>;
    // FORMS-REACH-1: the facts the launch proof reads (DRagLint.Report.FormsReach)
    Kind     : TReachSiteKind; // how the launch line names the form; rskUnknown = never proved
    SitePath : string;         // file of the Create/Show line
    SiteLine : Integer;        // its 1-based line
    Via      : string;         // dispatch hop on the call chain, '' = plain calls
    ViaProof : string;         // FORMS-REACH-2: the fact settling every dispatch hop on the chain; '' = not settled
    ViaGap   : string;         // FORMS-REACH-2: why it is not settled
    HandPath : string;         // rskClassRef: file of the call that hands the class over
    HandLine : Integer;        // rskClassRef: its line
    HandCertain: Boolean;      // FORMS-REACH-2, rskClassRef: classref_args resolved the class with certainty
  end;

  /// <summary>v6: a routine symbol with what the report needs from it.</summary>
  TRoutineInfo = record
    Id           : Int64  ;
    Name         : string ;
    Owner        : string ; // class name; '' for a standalone routine
    UnitName     : string ;
    Path         : string ;
    IsClassMethod: Boolean;
    StartLine    : Integer;
    ImplStart    : Integer;
    ImplEnd      : Integer;
  end;

  /// <summary>R1: one launch site found by the index pass.</summary>
  TLaunchSite = record
    Info     : TRoutineInfo; // the routine holding the Create/Show line
    Line     : Integer;      // 1-based line of that Create/Show
    Modal    : string;
    ModalNote: string;
    StartId  : Int64;        // v10: the routine the upward walk starts from when it is not Info
                             // (a classref_args site: Info is the callee, StartId the caller); 0 = Info.Id
    Kind     : TReachSiteKind; // FORMS-REACH-1: how Line names the form
    HandPath : string;         // FORMS-REACH-1, classref: file of the hand-over call
    HandLine : Integer;        // FORMS-REACH-1, classref: its line
    HandCertain: Boolean;      // FORMS-REACH-2, classref: classref_args confidence 'certain'
  end;

  /// <summary>v10: a routine reached through dispatch_edges, and the hop that reached it.</summary>
  TDispatchCaller = record
    Id   : Int64;
    Note : string; // 'via <base qualified name> (virtual|interface dispatch)'
    Proof: string; // FORMS-REACH-2: 'sole implementation|override of <base>: <impl>' when the index settles the hop; ''
    Gap  : string; // FORMS-REACH-2: why it is not settled; '' when Proof is set
  end;

  /// <summary>v6 edge builder: index-first (refs + call_edges + the .dfm tree),
  /// text-scan edges merged in afterwards as a fallback. Every edge records the
  /// method that found it.</summary>
  TNavBuilder = class  // dl:ok high-response@f32a -- RFC is the index queries and caches one report needs (routines, callers, .dfm trees, scrubbed lines); they share the caches, and splitting would hand the same calls to a second class
  private
    FStores     : TArray<TSQLiteSymbolStore>;
    FNodes      : TList<TFormNode>;
    FClassToNode: TDictionary<string, TFormNode>;
    FTrees      : TObjectDictionary<string, TFormDfmTree>;
    FLines      : TDictionary<string, TArray<string>>;
    FRoutines   : TDictionary<string, TRoutineInfo>;
    FEdgeKeys   : TDictionary<string, Boolean>;
    FSpellings  : TNameSpellings;
    FEdges      : TList<TNavEdge>;
    FCodeMenus  : TMenuTree; // not owned, nil = no code-built menus
    function TreeFor(const AFormClass: string): TFormDfmTree;
    function LinesOf(const APath: string): TArray<string>;
    function Routine(AStore: TSQLiteSymbolStore; AId: Int64): TRoutineInfo;
    function FindMethod(AStore: TSQLiteSymbolStore; const AOwner, AName: string): TRoutineInfo;
    class function CallerIds(AStore: TSQLiteSymbolStore; AId: Int64): TArray<Int64>; static;
    class function DispatchCallers(AStore: TSQLiteSymbolStore; AId: Int64): TArray<TDispatchCaller>; static;
    function HookCallers(AStore: TSQLiteSymbolStore; AId: Int64): TArray<TDispatchCaller>;
    procedure ClassRefSitesFor(AStore: TSQLiteSymbolStore; const AY: TFormNode; ASites: TList<TLaunchSite>);
    class function ActionInvokerIds(AStore: TSQLiteSymbolStore; const AOwner, AAction: string): TArray<Int64>; static;
    function Body(const AInfo: TRoutineInfo): TArray<string>;
    function BodyModal(const AInfo: TRoutineInfo): string;
    class function IsFormField(AStore: TSQLiteSymbolStore; const AFormClass, AName: string): Boolean; static;
    function SelectionHint(AStore: TSQLiteSymbolStore; const AFormClass: string; const AInfos: array of TRoutineInfo): string;
    function EnclosingRoutine(AStore: TSQLiteSymbolStore; const APath: string; ALine: Integer): TRoutineInfo;
    function DfmModal(const AY: TFormNode; out ANote: string): string;
    procedure VarModal(AStore: TSQLiteSymbolStore; const ALine, AVar: string; const AY: TFormNode; var AYes, ANo: Boolean);
    function CallLine(const AInfo: TRoutineInfo; const AName: string): Integer;
    function LaunchModal(AStore: TSQLiteSymbolStore; const AL: TRoutineInfo; ALaunchLine: Integer; const AY: TFormNode; out ANote: string): string;
    function GuardMessages(const AInfo: TRoutineInfo; AUpToLine: Integer): TArray<string>;
    function BeforeYouStart(AStore: TSQLiteSymbolStore; const AH, AL: TRoutineInfo; ALaunchLine: Integer; const ANextName: string): string;
    procedure AddEdge(const AEdge: TNavEdge);
    procedure TraceLaunch(AStore: TSQLiteSymbolStore; const AY: TFormNode; const ASite: TLaunchSite);
    procedure IndexPassFor(AStore: TSQLiteSymbolStore; const AY: TFormNode);
  public
    constructor Create(const AStores: TArray<TSQLiteSymbolStore>; ANodes: TList<TFormNode>; AClassToNode: TDictionary<string, TFormNode>);
    destructor Destroy; override;
    procedure RunIndexPass;
    procedure AddTextEdges(ATextEdges: TList<TFormEdge>);
    procedure AddTextEdge(const T: TFormEdge);
    property Edges: TList<TNavEdge> read FEdges;
    /// <summary>v8: menu-tree output whose external roots are grafted into
    /// each form's .dfm tree. Not owned; set before RunIndexPass.</summary>
    property CodeMenus: TMenuTree read FCodeMenus write FCodeMenus;
  end;

/// <summary>True when the first (best-ranked) way is something a tester can
/// press; ways are sorted so controls come before actions and automatic events.</summary>
function HasControl(const AWays: TArray<TNavWay>): Boolean;
begin
  Result:= (Length(AWays) > 0) and AWays[0].IsControl;
end;

function RoutineDisplay(const AInfo: TRoutineInfo): string;
begin
  Result:= if AInfo.Owner <> '' then AInfo.Owner + '.' + AInfo.Name else AInfo.UnitName + '.' + AInfo.Name;
end;

/// <summary>The identifier right after "AClass." on ALine ('' when absent),
/// e.g. ShowForRegion in "TfrmOcr.ShowForRegion(R)".</summary>
function MemberAfter(const ALine, AClass: string): string;
var
  P: Integer;
  Q: Integer;
begin
  Result:= '';
  P:= Pos(LowerCase(AClass) + '.', LowerCase(ALine));
  if P = 0 then Exit;
  P:= P + Length(AClass) + 1;
  Q:= P;
  while (Q <= Length(ALine)) and CharInSet(ALine[Q], ['A'..'Z', 'a'..'z', '0'..'9', '_']) do Inc(Q);
  Result:= Copy(ALine, P, Q - P);
end;

constructor TNavBuilder.Create(const AStores: TArray<TSQLiteSymbolStore>; ANodes: TList<TFormNode>; AClassToNode: TDictionary<string, TFormNode>);
begin
  inherited Create;
  FStores     := AStores;
  FNodes      := ANodes;
  FClassToNode:= AClassToNode;
  FTrees      := TObjectDictionary<string, TFormDfmTree>.Create([doOwnsValues]);
  FLines      := TDictionary<string, TArray<string>>.Create;
  FRoutines   := TDictionary<string, TRoutineInfo>.Create;
  FEdgeKeys   := TDictionary<string, Boolean>.Create;
  FEdges      := TList<TNavEdge>.Create;
  FSpellings  := TNameSpellings.Create(AStores, FormNames(ANodes));
end;

destructor TNavBuilder.Destroy;
begin
  FSpellings.Free;
  FEdges.Free;
  FEdgeKeys.Free;
  FRoutines.Free;
  FLines.Free;
  FTrees.Free;
  inherited Destroy;
end;

/// <summary>v8: copies the item / submenu children of a code-built menu node
/// under ADfmParent. Separators, headers and dynamic captions add no way a
/// tester can name, so they are skipped.</summary>
procedure GraftCodeMenu(ATree: TFormDfmTree; ADfmParent: TFormDfmNode; AFrom: TMenuNode);
var
  C      : TMenuNode;
  Handler: string;
begin
  for C in AFrom.Children do
  begin
    if (C.Kind not in [mnkItem, mnkSubmenu]) then Continue;
    { qualified Unit.TForm.Method -> the bare method name a .dfm OnClick holds }
    Handler:= Copy(C.Handler, LastDelimiter('.', C.Handler) + 1, MaxInt);
    if StartsStr('<', C.Handler) then Handler:= '';
    GraftCodeMenu(ATree, ATree.AddCodeMenuItem(ADfmParent, C.Caption, Handler), C);
  end;
end;

/// <summary>v9: links the item / submenu children of a code-built DevExpress
/// link owner (a menu-tree external root) under the .dfm bar / popup /
/// sub-item AOwner, at the index a code Insert(i) gave them. Separators,
/// headers and dynamic captions add no way a tester can name: skipped.</summary>
procedure GraftCodeBar(ATree: TFormDfmTree; AOwner: TFormDfmNode; AFrom: TMenuNode);
var
  C      : TMenuNode;
  Handler: string;
  Cls    : string;
begin
  for C in AFrom.Children do
  begin
    if (C.Kind not in [mnkItem, mnkSubmenu]) then Continue;
    Handler:= Copy(C.Handler, LastDelimiter('.', C.Handler) + 1, MaxInt);
    if StartsStr('<', C.Handler) then Handler:= '';
    Cls:= if C.Kind = mnkSubmenu then 'TdxBarSubItem' else 'TdxBarButton';
    GraftCodeBar(ATree, ATree.AddCodeBarItem(AOwner, C.Caption, Handler, Cls, C.LinkIndex), C);
  end;
end;

function TNavBuilder.TreeFor(const AFormClass: string): TFormDfmTree;
var
  N      : TFormNode;
  X      : TMenuNode;
  P      : TFormDfmNode;
  Derived: Boolean;
begin
  if FTrees.TryGetValue(LowerCase(AFormClass), Result) then Exit;
  Result:= TFormDfmTree.Create;
  FTrees.Add(LowerCase(AFormClass), Result);
  if not FClassToNode.TryGetValue(AFormClass, N) then Exit;
  Result.LoadFromIndexOrFile(N.DfmPath, FStores); { 150 Y2: the stored tree, text fallback }
  if FCodeMenus = nil then Exit;
  { an external root named in THIS form's .pas whose ident is one of its .dfm items }
  for X in FCodeMenus.External do
  begin
    if not SameText(X.IdentPath, N.PasPath) then Continue;
    P:= Result.FindMenuItem(X.Ident);   { TFormClass.field as menu-tree keys a field root }
    if P = nil then P:= Result.FindMenuItem(Copy(X.Ident, LastDelimiter('.', X.Ident) + 1, MaxInt));
    if P <> nil then GraftCodeMenu(Result, P, X)
    else
    begin
      { v9: a DevExpress link owner -- bar, popup, sub-item, Bars[n], MainMenuBar, BarByCaption }
      P:= Result.FindBarLinkOwner(X.Ident, Derived);
      if P <> nil then GraftCodeBar(Result, P, X);
    end;
  end;
end;

function TNavBuilder.LinesOf(const APath: string): TArray<string>;
begin
  if not FLines.TryGetValue(APath, Result) then
  begin
    Result:= ReadPasLinesScrubbed(APath);
    FLines.Add(APath, Result);
  end;
end;

function TNavBuilder.Routine(AStore: TSQLiteSymbolStore; AId: Int64): TRoutineInfo;
var
  Key: string  ;
  Q  : TFDQuery;
  PK : string  ;
begin
  Key:= IntToHex(NativeInt(AStore)) + ':' + IntToStr(AId);
  if FRoutines.TryGetValue(Key, Result) then Exit;
  Result:= Default(TRoutineInfo);
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    Q.SQL.Text:=
      'SELECT s.name AS nm, s.modifiers AS md, s.signature AS sg, s.start_line AS sl, ' +
      's.impl_start_line AS isl, s.impl_end_line AS iel, f.path AS p, pa.name AS pn, pa.kind AS pk ' +
      'FROM symbols s JOIN files f ON f.id = s.file_id LEFT JOIN symbols pa ON pa.id = s.parent_id ' +
      'WHERE s.id = :id';
    Q.ParamByName('id').AsLargeInt:= AId;
    Q.Open;
    if not Q.IsEmpty then
    begin
      Result.Id       := AId;
      Result.Name     := Q.FieldByName('nm' ).AsString;
      Result.Path     := Q.FieldByName('p'  ).AsString;
      Result.UnitName := TPath.GetFileNameWithoutExtension(Result.Path);
      Result.StartLine:= Q.FieldByName('sl' ).AsInteger;
      Result.ImplStart:= Q.FieldByName('isl').AsInteger;
      Result.ImplEnd  := Q.FieldByName('iel').AsInteger;
      PK:= Q.FieldByName('pk').AsString;
      if SameText(PK, 'class') or SameText(PK, 'record') then Result.Owner:= Q.FieldByName('pn').AsString;
      Result.IsClassMethod:= ContainsText(Q.FieldByName('md').AsString, 'class') or StartsText('class ', Q.FieldByName('sg').AsString);
    end;
  finally
    Q.Free;
  end;
  FRoutines.Add(Key, Result);
end;

function TNavBuilder.FindMethod(AStore: TSQLiteSymbolStore; const AOwner, AName: string): TRoutineInfo;
var
  Q: TFDQuery;
begin
  Result:= Default(TRoutineInfo);
  if AName = '' then Exit;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    Q.SQL.Text:=
      'SELECT s.id AS id FROM symbols s JOIN symbols pa ON pa.id = s.parent_id ' +
      'WHERE pa.kind = ''class'' AND pa.name = :o AND s.name = :n LIMIT 1';
    Q.ParamByName('o').AsWideString:= AOwner;
    Q.ParamByName('n').AsWideString:= AName;
    Q.Open;
    if not Q.IsEmpty then Result:= Routine(AStore, Q.FieldByName('id').AsLargeInt);
  finally
    Q.Free;
  end;
end;

class function TNavBuilder.CallerIds(AStore: TSQLiteSymbolStore; AId: Int64): TArray<Int64>;
var
  Q  : TFDQuery;
  Fld: TField  ;
begin
  Result:= [];
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    Q.SQL.Text:=
      'SELECT DISTINCT r.enclosing_symbol_id AS e FROM call_edges ce ' +
      'JOIN refs r ON r.id = ce.ref_id ' +
      'WHERE ce.target_symbol_id = :t AND r.enclosing_symbol_id IS NOT NULL';
    Q.ParamByName('t').AsLargeInt:= AId;
    Q.Open;
    Fld:= Q.FieldByName('e');
    while not Q.Eof do
    begin
      Result:= Result + [Fld.AsLargeInt];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

/// <summary>v10 (spec 2026-10-26-extract-polymorphic-form-launches): callers
/// that reach AId only through dynamic dispatch. Climbs dispatch_edges from AId
/// to every base it overrides or implements (transitively, bounded) and returns
/// the direct callers of each base, tagged with that base. Empty on a database
/// without the dispatch tables.
/// FORMS-REACH-2: each caller also says whether the index SETTLES the dispatch
/// (Proof) or why not (Gap). A hop from base B down to the routine below it is
/// settled when its edge is 'certain', B has exactly ONE implementation /
/// override in the index, and an overridden B is abstract (a virtual B with a
/// body may run itself). AId itself must not be overridden. Every hop of the
/// climb must be settled; the first gap wins.</summary>
class function TNavBuilder.DispatchCallers(AStore: TSQLiteSymbolStore; AId: Int64): TArray<TDispatchCaller>;
const
  MAX_BASE_HOPS = 8;
  CONF_CERTAIN  = 'certain';
  KIND_IMPL     = 'implements';
var
  QB   : TFDQuery;
  QC   : TFDQuery;
  QN   : TFDQuery;
  Todo : TQueue<Int64>;
  Seen : TDictionary<Int64, Boolean>;
  Proof: TDictionary<Int64, string>; // FORMS-REACH-2: node -> settled chain text ('' at AId)
  Gap  : TDictionary<Int64, string>; // FORMS-REACH-2: node -> why the climb to it is not settled
  Cur  : Int64;
  Item : TDispatchCaller;
  Hops : Integer;
  FldB, FldK, FldQ, FldE, FldC, FldI: TField;

  { Number of dispatch targets directly below ABase, their names, and whether ABase is abstract. }
  function Below(ABase: Int64; out ANames: string; out AAbstract: Boolean): Integer;
  begin
    QN.ParamByName('b').AsLargeInt := ABase;
    QN.ParamByName('b2').AsLargeInt:= ABase;
    QN.Open;
    try
      Result   := QN.FieldByName('n').AsInteger;
      ANames   := QN.FieldByName('l').AsString;
      AAbstract:= ContainsText(' ' + QN.FieldByName('dir').AsString + ' ', ' abstract ');
    finally
      QN.Close;
    end;
  end;

  { FORMS-REACH-2: settles the hop from base B (edge kind AKind, confidence AConf) down to Cur. }
  procedure Settle(B: Int64; const AKind, AConf, ABaseName, AImplName: string);
  var
    Names: string;
    IsAbs: Boolean;
    N    : Integer;
  begin
    var Prior, Below0: string;
    if not Gap.TryGetValue(Cur, Prior) then Prior:= '';
    if not Proof.TryGetValue(Cur, Below0) then Below0:= '';
    if Prior = '' then
    begin
      N:= Below(B, Names, IsAbs);
      if not SameText(AConf, CONF_CERTAIN) then
        Prior:= 'the dispatch edge from ' + ABaseName + ' to ' + AImplName + ' is ' + AConf
      else if N <> 1 then
        Prior:= ABaseName + ' has ' + IntToStr(N) + (if AKind = KIND_IMPL then ' implementations' else ' overrides') + ' (' + Names + ')'
      else if (AKind <> KIND_IMPL) and not IsAbs then
        Prior:= ABaseName + ' has a body of its own (not abstract), so the call may run it instead of ' + AImplName;
      if Prior = '' then
        Proof.Add(B, 'sole ' + (if AKind = KIND_IMPL then 'implementation' else 'override') + ' of ' + ABaseName +
          (if IsAbs then ' (abstract)' else '') + ': ' + AImplName + (if Below0 <> '' then '; ' + Below0 else ''));
    end;
    Gap.Add(B, Prior);
    if Prior <> '' then Proof.Add(B, '');
  end;

begin
  Result:= [];
  if not AStore.HasDispatchEdges then Exit;
  QB   := TFDQuery.Create(nil);
  QC   := TFDQuery.Create(nil);
  QN   := TFDQuery.Create(nil);
  Todo := TQueue<Int64>.Create;
  Seen := TDictionary<Int64, Boolean>.Create;
  Proof:= TDictionary<Int64, string>.Create;
  Gap  := TDictionary<Int64, string>.Create;
  try
    QB.Connection:= AStore.GetConnection;
    QB.SQL.Text  := 'SELECT d.base_symbol_id AS b, d.kind AS k, d.confidence AS c, s.qualified_name AS q, i.qualified_name AS iq ' +
                    'FROM dispatch_edges d JOIN symbols s ON s.id = d.base_symbol_id JOIN symbols i ON i.id = d.impl_symbol_id ' +
                    'WHERE d.impl_symbol_id = :i';
    QC.Connection:= AStore.GetConnection;
    QC.SQL.Text  := 'SELECT DISTINCT r.enclosing_symbol_id AS e FROM call_edges ce JOIN refs r ON r.id = ce.ref_id ' +
                    'WHERE ce.target_symbol_id = :t AND r.enclosing_symbol_id IS NOT NULL';
    QN.Connection:= AStore.GetConnection;
    QN.SQL.Text  := 'SELECT COUNT(*) AS n, GROUP_CONCAT(s.qualified_name, '', '') AS l, ' +
                    '(SELECT directives FROM symbols WHERE id = :b2) AS dir ' +
                    'FROM dispatch_edges d JOIN symbols s ON s.id = d.impl_symbol_id WHERE d.base_symbol_id = :b';
    Todo.Enqueue(AId);
    Seen.Add(AId, True);
    { the launcher itself: an override below it could run instead }
    var Names: string;
    var IsAbs: Boolean;
    var Over:= Below(AId, Names, IsAbs);
    Proof.Add(AId, '');
    Gap.Add(AId, if Over > 0 then 'the launcher is overridden (' + Names + ')' else '');
    Hops:= 0;
    while (Todo.Count > 0) and (Hops < MAX_BASE_HOPS) do
    begin
      Inc(Hops);
      Cur:= Todo.Dequeue;
      QB.ParamByName('i').AsLargeInt:= Cur;
      QB.Open;
      FldB:= QB.FieldByName('b'); // dl:ok field-by-name-in-loop@da4d -- once per Open: the query is re-opened per base, and Open rebuilds its fields
      FldK:= QB.FieldByName('k');
      FldQ:= QB.FieldByName('q');
      FldC:= QB.FieldByName('c');
      FldI:= QB.FieldByName('iq');
      while not QB.Eof do
      begin
        var B:= FldB.AsLargeInt;
        if not Seen.ContainsKey(B) then
        begin
          Seen.Add(B, True);
          Todo.Enqueue(B);
          Settle(B, FldK.AsString, FldC.AsString, FldQ.AsString, FldI.AsString);
          Item.Note := 'via ' + FldQ.AsString +
            (if FldK.AsString = KIND_IMPL then ' (interface dispatch)' else ' (virtual dispatch)');
          Item.Proof:= Proof[B];
          Item.Gap  := Gap[B];
          QC.ParamByName('t').AsLargeInt:= B;
          QC.Open;
          FldE:= QC.FieldByName('e');
          while not QC.Eof do
          begin
            Item.Id:= FldE.AsLargeInt;
            Result := Result + [Item];
            QC.Next;
          end;
          QC.Close;
        end;
        QB.Next;
      end;
      QB.Close;
    end;
  finally
    Gap.Free;
    Proof.Free;
    Seen.Free;
    Todo.Free;
    QN.Free;
    QC.Free;
    QB.Free;
  end;
end;

/// <summary>v12 (1.69 STORE-REQ): callers that reach AId through a procedure-variable HOOK
/// (`uPLANLIST.PlanEditFormHook:= ShowPlanEditor` ... `PlanEditFormHook(Self)`): every resolved
/// method-pointer row of indirect_edges whose target is AId and whose call ref is a real call site.
/// Id is the routine holding that call.
/// The hop is settled (Proof) when the hook variable has exactly ONE assignment in the index that is not
/// a `:= nil` reset (a reset runs nothing, so it cannot launch another routine); otherwise Gap reads
/// 'hook assigned N times (sites)'. Empty on a database without indirect_edges.</summary>
function TNavBuilder.HookCallers(AStore: TSQLiteSymbolStore; AId: Int64): TArray<TDispatchCaller>;
const
  SQL_HAS = 'SELECT COUNT(*) FROM sqlite_master WHERE type = ''table'' AND name = ''indirect_edges''';
  SQL_HOOKS =
    'SELECT DISTINCT i.caller_symbol_id AS e, r.symbol_id AS hv, COALESCE(h.qualified_name, i.via_text) AS hq, ' +
    'COALESCE(bf.path, '''') AS bp, i.bind_line AS bl, t.name AS tn ' +
    'FROM indirect_edges i JOIN refs r ON r.id = i.ref_id JOIN symbols t ON t.id = i.target_symbol_id ' +
    'LEFT JOIN symbols h ON h.id = r.symbol_id LEFT JOIN files bf ON bf.id = i.bind_file_id ' +
    'WHERE i.target_symbol_id = :t AND i.kind = :k AND i.confidence = :c AND i.caller_symbol_id IS NOT NULL';
  ASSIGN_OP = ':=';
  NIL_WORD  = 'nil';
  SQL_WRITES =
    'SELECT f.path AS p, r.start_line AS sl, r.start_col AS sc, r.name_text AS n FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE r.symbol_id = :v AND (r.kind = ''write'' OR (r.kind = ''member-access'' AND r.access_mode = ''write'')) ' +
    'ORDER BY f.path, r.start_line';
var
  Q, QW : TFDQuery;
  Item  : TDispatchCaller;
  Sites : string;
  N     : Integer;
  Writes: TDictionary<Int64, string>; // hook variable id -> '' (settled) or the gap text

  { True when the write of the variable named ANameLen chars at ACol on line ALine of APath is `:= nil`. }
  function IsNilReset(const APath: string; ALine, ACol, ANameLen: Integer): Boolean;
  begin
    var L:= LinesOf(APath);
    if not InRange(ALine, 1, Length(L)) then Exit(False);
    var Rest:= Trim(Copy(L[ALine - 1], ACol + ANameLen, MaxInt));
    if not StartsStr(ASSIGN_OP, Rest) then Exit(False);
    Rest:= Trim(Copy(Rest, Length(ASSIGN_OP) + 1, MaxInt));
    Result:= StartsText(NIL_WORD, Rest) and ((Length(Rest) = Length(NIL_WORD)) or CharInSet(Rest[Length(NIL_WORD) + 1], [';', ' ', #9]));
  end;

  { '' when variable AVar has exactly one non-nil assignment, else the gap. Cached per variable. }
  function Assignments(AVar: Int64; const AName: string): string;
  begin
    if Writes.TryGetValue(AVar, Result) then Exit;
    N:= 0;
    Sites:= '';
    QW.ParamByName('v').AsLargeInt:= AVar;
    QW.Open;
    try
      while not QW.Eof do
      begin
        var P:= QW.FieldByName('p').AsString;  // dl:ok field-by-name-in-loop@4464 -- REVIEWED 2026-12-13 STORE-REQ: a handful of write sites per hook variable
        var SL:= QW.FieldByName('sl').AsInteger;
        if not IsNilReset(P, SL, QW.FieldByName('sc').AsInteger, Length(QW.FieldByName('n').AsString)) then
        begin
          Inc(N);
          Sites:= Sites + (if Sites = '' then '' else ', ') + ExtractFileName(P) + ':' + IntToStr(SL);
        end;
        QW.Next;
      end;
    finally
      QW.Close;
    end;
    Result:= if N = 1 then '' else HOOK_GAP_PREFIX + AName + ' assigned ' + IntToStr(N) + ' times (' + Sites + ')';
    Writes.Add(AVar, Result);
  end;

begin
  Result:= [];
  if AStore.GetConnection.ExecSQLScalar(SQL_HAS) = 0 then Exit;
  Q     := TFDQuery.Create(nil);
  QW    := TFDQuery.Create(nil);
  Writes:= TDictionary<Int64, string>.Create;
  try
    Q.Connection := AStore.GetConnection;
    Q.SQL.Text   := SQL_HOOKS;
    QW.Connection:= AStore.GetConnection;
    QW.SQL.Text  := SQL_WRITES;
    Q.ParamByName('t').AsLargeInt := AId;
    Q.ParamByName('k').AsWideString:= IE_KIND_METHOD_POINTER;
    Q.ParamByName('c').AsWideString:= IE_CONF_RESOLVED;
    Q.Open;
    while not Q.Eof do
    begin
      var HookName:= Q.FieldByName('hq').AsString;  // dl:ok field-by-name-in-loop@6520 -- REVIEWED 2026-12-13 STORE-REQ: one row per hook call site
      Item.Id  := Q.FieldByName('e').AsLargeInt;
      Item.Note:= 'via hook ' + HookName + ' (procedure variable)';
      Item.Gap := Assignments(Q.FieldByName('hv').AsLargeInt, HookName);
      Item.Proof:= if Item.Gap <> '' then '' else 'sole assignment of ' + HookName + ': ' + Q.FieldByName('tn').AsString +
        ' at ' + ExtractFileName(Q.FieldByName('bp').AsString) + ':' + Q.FieldByName('bl').AsString;
      Result:= Result + [Item];
      Q.Next;
    end;
  finally
    Writes.Free;
    QW.Free;
    Q.Free;
  end;
end;

/// <summary>Routines of AOwner that mention action AAction -- in practice
/// "actX.Execute" from a grid double-click or key handler. They stand in for
/// callers of the action's OnExecute handler, which call_edges cannot show.</summary>
class function TNavBuilder.ActionInvokerIds(AStore: TSQLiteSymbolStore; const AOwner, AAction: string): TArray<Int64>;
var
  Q  : TFDQuery;
  Fld: TField  ;
begin
  Result:= [];
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    Q.SQL.Text:=
      'SELECT DISTINCT r.enclosing_symbol_id AS e FROM refs r ' +
      'JOIN symbols e ON e.id = r.enclosing_symbol_id JOIN symbols pa ON pa.id = e.parent_id ' +
      'WHERE r.name_text = :a AND pa.kind = ''class'' AND pa.name = :o';
    Q.ParamByName('a').AsWideString:= AAction;
    Q.ParamByName('o').AsWideString:= AOwner;
    Q.Open;
    Fld:= Q.FieldByName('e');
    while not Q.Eof do
    begin
      Result:= Result + [Fld.AsLargeInt];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TNavBuilder.Body(const AInfo: TRoutineInfo): TArray<string>;
var
  Lines: TArray<string>;
  First: Integer;
  Last : Integer;
begin
  Result:= [];
  if AInfo.Path = '' then Exit;
  Lines:= LinesOf(AInfo.Path);
  if AInfo.ImplStart > 0 then
  begin
    First:= AInfo.ImplStart;
    Last := AInfo.ImplEnd;
  end
  else
  begin
    First:= AInfo.StartLine;
    Last := AInfo.StartLine;
  end;
  if First < 1 then First:= 1;
  if Last > Length(Lines) then Last:= Length(Lines);
  if Last >= First then Result:= Copy(Lines, First - 1, Last - First + 1);
end;

function TNavBuilder.BodyModal(const AInfo: TRoutineInfo): string;
var
  L      : string ;
  SawShow: Boolean;
begin
  SawShow:= False;
  for L in Body(AInfo) do
  begin
    if ContainsText(L, 'ShowModal') then Exit('Yes');
    if HasShowCall(L) then SawShow:= True;
  end;
  Result:= if SawShow then 'No' else '?';
end;

class function TNavBuilder.IsFormField(AStore: TSQLiteSymbolStore; const AFormClass, AName: string): Boolean;
var
  Q: TFDQuery;
begin
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    Q.SQL.Text:=
      'SELECT 1 FROM symbols s JOIN symbols pa ON pa.id = s.parent_id ' +
      'WHERE pa.kind = ''class'' AND pa.name = :c AND s.name = :n AND s.kind = ''field'' LIMIT 1';
    Q.ParamByName('c').AsWideString:= AFormClass;
    Q.ParamByName('n').AsWideString:= AName;
    Q.Open;
    Result:= not Q.IsEmpty;
  finally
    Q.Free;
  end;
end;

function TNavBuilder.SelectionHint(AStore: TSQLiteSymbolStore; const AFormClass: string; const AInfos: array of TRoutineInfo): string;
var
  Info  : TRoutineInfo;
  L     : string;
  M     : TMatch;
  Member: string;
  N     : TFormNode;
  What  : string;
begin
  Result:= '';
  if not FClassToNode.TryGetValue(AFormClass, N) then Exit;
  // Only a member read on a FIELD of the launching form counts: that is state the
  // tester must have set up on that form. A local or a data-module dataset is
  // not something we can name honestly, so it yields no hint.
  for Info in AInfos do
    for L in Body(Info) do
      for M in TRegEx.Matches(L, '\b([A-Za-z_][A-Za-z0-9_]*)\.(FieldByName|FieldValues|Fields|SelectedRows|Selected|ItemIndex|FocusedRecord|FocusedRow|FocusedNode|DataController|Controller)\b') do
        if IsFormField(AStore, AFormClass, M.Groups[1].Value) then
        begin
          Member:= M.Groups[2].Value;
          What:= if SameText(Member, 'ItemIndex') or SameText(Member, 'Selected') then 'an item' else 'a row';
          Exit(N.FormName + ': select ' + What + ' in ' + M.Groups[1].Value + ' first (the handler reads ' + M.Groups[1].Value + '.' + Member + ')');
        end;
end;

/// <summary>R1: the innermost routine whose implementation spans APath:ALine
/// (a text-scan edge knows its launch line but not its routine).</summary>
function TNavBuilder.EnclosingRoutine(AStore: TSQLiteSymbolStore; const APath: string; ALine: Integer): TRoutineInfo;
var
  Q: TFDQuery;
begin
  Result:= Default(TRoutineInfo);
  if (APath = '') or (ALine < 1) then Exit;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    Q.SQL.Text:=
      'SELECT s.id AS id FROM symbols s JOIN files f ON f.id = s.file_id ' +
      'WHERE f.path = :p AND s.impl_start_line > 0 AND s.impl_start_line <= :l AND s.impl_end_line >= :l ' +
      'AND s.kind IN (''function'', ''procedure'', ''method'', ''constructor'', ''destructor'') ' +
      'ORDER BY s.impl_end_line - s.impl_start_line LIMIT 1';
    Q.ParamByName('p').AsWideString := APath;
    Q.ParamByName('l').AsInteger:= ALine;
    Q.Open;
    if not Q.IsEmpty then Result:= Routine(AStore, Q.FieldByName('id').AsLargeInt);
  finally
    Q.Free;
  end;
end;

/// <summary>R1: 'No' when the form's .dfm settles it (see DfmShownOnCreate),
/// with ANote naming the file and property; '?' and ANote '' otherwise.</summary>
function TNavBuilder.DfmModal(const AY: TFormNode; out ANote: string): string;
var
  Why: string;
begin
  ANote:= '';
  Result:= '?';
  Why:= DfmPropsRead(dlrShownOnCreate, FStores, AY.DfmPath, 0, 0); { 151 Y2: table first }
  if Why = '' then Exit;
  ANote := 'modal from ' + ExtractFileName(AY.DfmPath) + ': ' + Why;
  Result:= 'No';
end;

/// <summary>R1: True when ALine calls a bare ShowModal (AModal) or a bare
/// Show (not AModal). Inside "with F do" that is F's; Self.ShowModal there is
/// the OUTER form's and is deliberately not matched.</summary>
function BareShow(const ALine: string; AModal: Boolean): Boolean;
begin
  Result:= if AModal then TRegEx.IsMatch(ALine, '(?<![A-Za-z0-9_.])ShowModal\b', [roIgnoreCase]) else TRegEx.IsMatch(ALine, '(?<![A-Za-z0-9_.])Show\s*(;|$)', [roIgnoreCase]);
end;

/// <summary>R1: 'Yes' / 'No' / '?' for a line inside a form's OWN method,
/// where a bare or Self. ShowModal / Show shows that form.</summary>
function SelfModal(const ALine: string): string;
begin
  if BareShow(ALine, True) or TRegEx.IsMatch(ALine, '\bSelf\.ShowModal\b', [roIgnoreCase]) then Result:= 'Yes'
  else if BareShow(ALine, False) or TRegEx.IsMatch(ALine, '\bSelf\.Show\b', [roIgnoreCase]) then Result:= 'No'
  else Result:= '?';
end;

/// <summary>R1: the lines of a "with ... do" body. ARest is the text after
/// "do" on line AIndex (0-based into ALines). A body that starts with begin or
/// try runs to its matching end; otherwise it is the single statement after
/// "do", or on the next non-blank line when "do" ends its line.</summary>
function WithBody(const ALines: TArray<string>; AIndex: Integer; const ARest: string): TArray<string>;
var
  Depth: Integer;
  I    : Integer;
  L    : string ;
begin
  Result:= [];
  I:= AIndex;
  L:= ARest;
  if Trim(L) = '' then
  begin
    repeat
      Inc(I);
    until (I > High(ALines)) or (Trim(ALines[I]) <> '');
    if I > High(ALines) then Exit;
    L:= ALines[I];
  end;
  if not TRegEx.IsMatch(L, '^\s*(begin|try)\b', [roIgnoreCase]) then
  begin
    Result:= [L]; // a single statement
    Exit;
  end;
  Depth:= 0;
  repeat
    Result:= Result + [L];
    Depth:= Depth + TRegEx.Matches(L, '\b(begin|try|case|asm)\b', [roIgnoreCase]).Count - TRegEx.Matches(L, '\bend\b', [roIgnoreCase]).Count;
    Inc(I);
    if I <= High(ALines) then L:= ALines[I];
  until (Depth <= 0) or (I > High(ALines));
end;

/// <summary>R1: records a bare ShowModal / Show anywhere in the "with" body
/// starting at ARest on line AIndex.</summary>
procedure WithScan(const ALines: TArray<string>; AIndex: Integer; const ARest: string; var AYes, ANo: Boolean);
var
  L: string;
begin
  for L in WithBody(ALines, AIndex, ARest) do
  begin
    if BareShow(L, True) then AYes:= True;
    if BareShow(L, False) then ANo:= True;
  end;
end;

function ShowsInWith(const ALines: TArray<string>; AIndex: Integer; const AFormName: string): Boolean;
begin
  var Head: TMatch:= TRegEx.Match(ALines[AIndex], '\bwith\s+(?:[^;]*,\s*)?' + AFormName + '\s+do\b(.*)$', [roIgnoreCase]);
  if not Head.Success then Exit(False);
  var Modal: Boolean:= False;
  var Plain: Boolean:= False;
  WithScan(ALines, AIndex, Head.Groups[1].Value, Modal, Plain);
  Result:= Modal or Plain;
end;

/// <summary>R1: records what ALine shows for form variable AVar: AVar.ShowModal
/// (AYes), AVar.Show (ANo), or AVar.Method where Method is a method of AY whose
/// own body shows it (F.Execute -> ShowModal).</summary>
procedure TNavBuilder.VarModal(AStore: TSQLiteSymbolStore; const ALine, AVar: string; const AY: TFormNode; var AYes, ANo: Boolean);
var
  M   : TMatch;
  Meth: TRoutineInfo;
  ML  : string;
  R   : string;
begin
  if TRegEx.IsMatch(ALine, '\b' + AVar + '\.ShowModal\b', [roIgnoreCase]) then AYes:= True;
  if TRegEx.IsMatch(ALine, '\b' + AVar + '\.Show\b', [roIgnoreCase]) then ANo:= True;
  for M in TRegEx.Matches(ALine, '\b' + AVar + '\.(' + IDENT_RX + ')', [roIgnoreCase]) do
  begin
    if SameText(M.Groups[1].Value, 'ShowModal') or SameText(M.Groups[1].Value, 'Show') then Continue;
    Meth:= FindMethod(AStore, AY.FormClass, M.Groups[1].Value);
    if Meth.ImplStart = 0 then Continue; // a field or property, not a method
    R:= '?';
    for ML in Body(Meth) do
      if R = '?' then R:= SelfModal(ML);
    if R = 'Yes' then AYes:= True
    else if R = 'No' then ANo:= True;
  end;
end;

/// <summary>R1: modality of form AY at its launch site in routine AL, read
/// from the code from the launch line to the end of AL: a ShowModal / Show on
/// the variable the form was created into (or its global instance), a bare one
/// INSIDE "with F do" / "with TfrmX.Create(..) do", or a method of the form
/// called on that variable whose own body shows it (F.Execute -> ShowModal).
/// A variable assigned again stops counting. Shown both ways -> '?'. Nothing
/// in the code -> the .dfm (MDI child or Visible). '?' always sets ANote.</summary>
function TNavBuilder.LaunchModal(AStore: TSQLiteSymbolStore; const AL: TRoutineInfo; ALaunchLine: Integer; const AY: TFormNode; out ANote: string): string;
var
  Lines   : TArray<string>;
  Last    : Integer;
  I       : Integer;
  J       : Integer;
  L       : string ;
  P       : Integer;
  Vars    : TStringList;
  M       : TMatch ;
  Created : Boolean;
  SawYes  : Boolean;
  SawNo   : Boolean;
begin
  ANote:= '';
  Result:= '?';
  Lines:= LinesOf(AL.Path);
  if (ALaunchLine < 1) or (ALaunchLine > Length(Lines)) then
  begin
    ANote:= Format('modal unknown: launch line %d is outside %s (%d lines) -- the source changed since indexing; reindex',
      [ALaunchLine, ExtractFileName(AL.Path), Length(Lines)]);
    Exit;
  end;
  Last:= AL.ImplEnd;
  if (Last < ALaunchLine) or (Last > Length(Lines)) then Last:= ALaunchLine;
  L:= Lines[ALaunchLine - 1];
  Created:= IsLaunchLine(L, AY.FormClass);
  SawYes := False;
  SawNo  := False;
  Vars:= TStringList.Create;
  try
    Vars.CaseSensitive:= False;
    Vars.Add(AY.FormName);
    // The launch line itself: TfrmX.Create(..).ShowModal, "X:= TfrmX.Create",
    // "var X: TfrmX:= TfrmX.Create", CreateForm(TfrmX, X), with TfrmX.Create do.
    P:= Pos(LowerCase(AY.FormClass) + '.create', LowerCase(L));
    if P > 0 then
    begin
      SawYes:= LineModal(Copy(L, P, MaxInt)) = 'Yes';
      SawNo := LineModal(Copy(L, P, MaxInt)) = 'No';
    end;
    M:= TRegEx.Match(L, '(' + IDENT_RX + ')\s*(?::\s*[A-Za-z_][A-Za-z0-9_.]*\s*)?:=\s*' + AY.FormClass + '\.Create', [roIgnoreCase]);
    if M.Success then Vars.Add(M.Groups[1].Value);
    M:= TRegEx.Match(L, 'CreateForm\s*\(\s*' + AY.FormClass + '\s*,\s*(' + IDENT_RX + ')', [roIgnoreCase]);
    if M.Success then Vars.Add(M.Groups[1].Value);
    M:= TRegEx.Match(L, '\bwith\s+' + AY.FormClass + '\.Create\b.*?\bdo\b(.*)$', [roIgnoreCase]);
    if M.Success then WithScan(Lines, ALaunchLine - 1, M.Groups[1].Value, SawYes, SawNo);
    for I:= ALaunchLine - 1 to Last - 1 do
    begin
      L:= Lines[I];
      // A variable assigned again after the launch line no longer holds this form.
      if I > ALaunchLine - 1 then
        for J:= Vars.Count - 1 downto 0 do
          if TRegEx.IsMatch(L, '\b' + Vars[J] + '\s*(?::\s*[A-Za-z_][A-Za-z0-9_.]*\s*)?:=', [roIgnoreCase]) then Vars.Delete(J);
      for var LItem in Vars do
      begin
        VarModal(AStore, L, LItem, AY, SawYes, SawNo);  // dl:ok query-in-loop@73ff -- REVIEWED 2026-12-06 INTFIX-167 ITEM2: one FindMethod lookup per variable that holds the launched form (a handful) per line of ONE launch routine; there is no set-based read for a per-call method lookup
        M:= TRegEx.Match(L, '\bwith\s+' + LItem + '\s+do\b(.*)$', [roIgnoreCase]);
        if M.Success then WithScan(Lines, I, M.Groups[1].Value, SawYes, SawNo);
      end;
    end;
  finally
    Vars.Free;
  end;
  if SawYes and SawNo then ANote:= 'modal unknown: shown both modally and modelessly'
  else if SawYes then Result:= 'Yes'
  else if SawNo then Result:= 'No'
  else
  begin
    Result:= DfmModal(AY, ANote);
    if Result <> '?' then Exit;
    ANote:= if Created then 'modal unknown: ' + RoutineDisplay(AL) + ' creates ' + AY.FormName + ' but does not show it there' else 'modal unknown: ' + RoutineDisplay(AL) + ' reaches ' + AY.FormName + ' but does not show it there';
  end;
end;

/// <summary>R1: 1-based line of the first line of AInfo's body (after its
/// header) that mentions AName as a word -- where a handler calls the next
/// routine on the path. 0 when AName is '' or not found.</summary>
function TNavBuilder.CallLine(const AInfo: TRoutineInfo; const AName: string): Integer;
var
  Lines: TArray<string>;
  I    : Integer;
  Last : Integer;
begin
  Result:= 0;
  if (AName = '') or (AInfo.ImplStart < 1) then Exit;
  Lines:= LinesOf(AInfo.Path);
  Last:= AInfo.ImplEnd;
  if Last > Length(Lines) then Last:= Length(Lines);
  for I:= AInfo.ImplStart + 1 to Last do
    if TRegEx.IsMatch(Lines[I - 1], '\b' + AName + '\b', [roIgnoreCase]) then Exit(I);
end;

/// <summary>R1: the messages a routine stops with before the launch -- a
/// conditional "raise E.Create('...')", or a ShowMessage literal (or an
/// mtError / mtWarning MessageDlg that is not compared with an mrXxx result)
/// followed by Exit. Lines from the routine's start up to (not including)
/// AUpToLine; 0 = the whole body.</summary>
function TNavBuilder.GuardMessages(const AInfo: TRoutineInfo; AUpToLine: Integer): TArray<string>;
const
  LIT = '''((?:[^'']|'''')*)''';
var
  Lines : TArray<string>;
  First : Integer;
  Last  : Integer;
  I     : Integer;
  L     : string ;
  Prev  : string ;
  M     : TMatch ;
  Cond  : Boolean;
  Msg   : string ;
begin
  Result:= [];
  if (AInfo.Path = '') or (AInfo.ImplStart < 1) then Exit;
  Lines:= LinesOf(AInfo.Path);
  First:= AInfo.ImplStart;
  Last := AInfo.ImplEnd;
  if (AUpToLine > 0) and (AUpToLine - 1 < Last) then Last:= AUpToLine - 1;
  if Last > Length(Lines) then Last:= Length(Lines);
  Prev:= '';
  for I:= First to Last do
  begin
    L:= Lines[I - 1];
    Cond:= TRegEx.IsMatch(L, '\bif\b', [roIgnoreCase]) or TRegEx.IsMatch(Prev, '\bthen\s*(begin\s*)?$', [roIgnoreCase]);
    Msg:= '';
    if Cond then
    begin
      M:= TRegEx.Match(L, '\braise\s+[A-Za-z_][A-Za-z0-9_.]*\.Create(?:Fmt|Res)?\s*\(\s*' + LIT, [roIgnoreCase]);
      if M.Success then Msg:= M.Groups[1].Value
      else
      begin
        // MessageDlg counts only as an mtError / mtWarning notice: a confirmation
        // ('Delete this job?' ... <> mrYes) is a question, not a precondition.
        M:= TRegEx.Match(L, '\b(?:ShowMessage|ShowMessageFmt)\s*\(\s*' + LIT, [roIgnoreCase]);
        if not M.Success and TRegEx.IsMatch(L, '\bmt(Error|Warning)\b', [roIgnoreCase]) and not TRegEx.IsMatch(L, '\bmr[A-Za-z]+\b', [roIgnoreCase]) then
          M:= TRegEx.Match(L, '\bMessageDlg\s*\(\s*' + LIT, [roIgnoreCase]);
        if M.Success and (TRegEx.IsMatch(L, '\bExit\b', [roIgnoreCase]) or ((I < Length(Lines)) and TRegEx.IsMatch(Lines[I], '\bExit\b', [roIgnoreCase]))) then
          Msg:= M.Groups[1].Value;
      end;
    end;
    if Msg <> '' then Result:= Result + [StringReplace(Msg, '''''', '''', [rfReplaceAll])];
    if Trim(L) <> '' then Prev:= Trim(L);
  end;
end;

/// <summary>R1: the "Before you start" text for one hop: the selection the
/// handler (and an opener on the same form) reads, then each message the
/// handler or the opener stops with before the launch line. Prefixed with the
/// handler's form, where the tester is standing. '' when nothing is derivable.</summary>
function TNavBuilder.BeforeYouStart(AStore: TSQLiteSymbolStore; const AH, AL: TRoutineInfo; ALaunchLine: Integer; const ANextName: string): string;
var
  N    : TFormNode;
  Parts: TStringList;
  Msgs : TArray<string>;
  Added: Integer;
  CallAt: Integer;
  Msg  : string;
  Sel  : string;
begin
  Result:= '';
  if not FClassToNode.TryGetValue(AH.Owner, N) then Exit;
  Parts:= TStringList.Create;
  try
    Sel:= if SameText(AL.Owner, AH.Owner) and (AL.Id <> AH.Id) then SelectionHint(AStore, AH.Owner, [AH, AL]) else SelectionHint(AStore, AH.Owner, [AH]);
    if Sel <> '' then Parts.Add(Sel);
    // The handler's own guards (when it is not also the opener), then the
    // opener's guards above its launch line; at most FORMS_ALSO_MAX messages.
    Msgs:= [];
    Added:= 0;
    // A handler that is not the opener counts only ABOVE its call to the next
    // routine on the path (ANextName): a check after that call is not a
    // precondition. When the call line cannot be found, the handler adds none.
    if AL.Id <> AH.Id then
    begin
      CallAt:= CallLine(AH, ANextName);
      if CallAt > 0 then Msgs:= GuardMessages(AH, CallAt);
    end;
    Msgs:= Msgs + GuardMessages(AL, ALaunchLine);
    for Msg in Msgs do
    begin
      Sel:= N.FormName + ': it refuses with "' + Msg + '" until that is set up';
      if (Parts.IndexOf(Sel) < 0) and (Added < FORMS_ALSO_MAX) then
      begin
        Parts.Add(Sel);
        Inc(Added);
      end;
    end;
    Result:= string.Join('; ', Parts.ToStringArray);
  finally
    Parts.Free;
  end;
end;

procedure TNavBuilder.AddEdge(const AEdge: TNavEdge);
var
  Key: string;
begin
  Key:= LowerCase(AEdge.FromClass + #1 + AEdge.ToClass + #1 + AEdge.Handler);
  if FEdgeKeys.ContainsKey(Key) then Exit;
  FEdgeKeys.Add(Key, True);
  FEdges.Add(AEdge);
end;

procedure TNavBuilder.TraceLaunch(AStore: TSQLiteSymbolStore; const AY: TFormNode; const ASite: TLaunchSite);
type
  TItem = record Id: Int64; Depth: Integer; end;
  TVia = record Note, Proof, Gap: string; end; // FORMS-REACH-2: the dispatch hops on a path and whether the index settles them
var
  Queue    : TQueue<TItem>;
  Visited  : TDictionary<Int64, string>; // routine id -> the name its body calls next on the path ('' for the opener)
  Cur      : TItem;
  Nxt      : TItem;
  S        : TRoutineInfo;
  Cand     : TRoutineInfo;
  CandWays : TArray<TNavWay>;
  HaveCand : Boolean;
  W        : TNavWay;
  Traced   : Boolean;
  Ways     : TArray<TNavWay>;
  E        : TNavEdge;
  C        : Int64;
  DC       : TDispatchCaller;
  ViaNote  : TDictionary<Int64, TVia>; // v10: routine id -> the dispatch hops on its path (absent = none)
  Via      : TVia;
  OldVia   : TVia;
  StartId  : Int64;

  function MakeEdge(const AH: TRoutineInfo; const AWays: TArray<TNavWay>): TNavEdge;
  begin
    Result:= Default(TNavEdge);
    var V: TVia;
    if ViaNote.TryGetValue(AH.Id, V) then
    begin
      Result.Note    := V.Note;
      Result.ViaProof:= V.Proof;
      Result.ViaGap  := V.Gap;
    end;
    Result.FromClass:= AH.Owner;
    Result.ToClass  := AY.FormClass;
    Result.Handler  := AH.Name;
    Result.OpenedBy := RoutineDisplay(ASite.Info);
    Result.Modal    := ASite.Modal;
    Result.ModalNote:= ASite.ModalNote;
    Result.Method   := METHOD_INDEX;
    Result.Ways     := AWays;
    Result.Hint     := BeforeYouStart(AStore, AH, ASite.Info, ASite.Line, Visited[AH.Id]);
    Result.Via      := Result.Note; // the dispatch hop, before any later note is added
    Result.Kind     := ASite.Kind;
    Result.SitePath := ASite.Info.Path;
    Result.SiteLine := ASite.Line;
    Result.HandPath := ASite.HandPath;
    Result.HandLine := ASite.HandLine;
    Result.HandCertain:= ASite.HandCertain;
  end;

begin
  Queue  := TQueue<TItem>.Create;
  Visited:= TDictionary<Int64, string>.Create;
  ViaNote:= TDictionary<Int64, TVia>.Create;
  try
    HaveCand:= False;
    Traced  := False;
    Cand    := Default(TRoutineInfo);
    CandWays:= [];
    StartId := if ASite.StartId <> 0 then ASite.StartId else ASite.Info.Id;
    Cur.Id:= StartId;
    Cur.Depth:= 0;
    Queue.Enqueue(Cur);
    // v10: a classref site starts at the CALLER, whose body calls the launcher next.
    Visited.Add(StartId, if ASite.StartId <> 0 then ASite.Info.Name else '');
    while Queue.Count > 0 do
    begin
      Cur:= Queue.Dequeue;
      S:= Routine(AStore, Cur.Id);
      if (S.Owner <> '') and not SameText(S.Owner, AY.FormClass) and FClassToNode.ContainsKey(S.Owner) then
      begin
        Ways:= TreeFor(S.Owner).WaysForHandler(S.Name);
        if HasControl(Ways) then
        begin
          AddEdge(MakeEdge(S, Ways));
          Traced:= True;
          Continue; // a bound handler is where the tester starts; look no higher
        end;
        if not HaveCand then
        begin
          Cand    := S;
          CandWays:= Ways;
          HaveCand:= True;
        end;
        // An action no control displays is usually run from code (actX.Execute
        // in a grid double-click); those routines are its real callers.
        for W in Ways do
          if not W.IsControl and ContainsText(W.CtrlClass, 'Action') then
            for C in ActionInvokerIds(AStore, S.Owner, W.CompName) do
              if not Visited.ContainsKey(C) then
              begin
                Visited.Add(C, W.CompName); // it calls actX.Execute
                Nxt.Id   := C;
                Nxt.Depth:= Cur.Depth + 1;
                Queue.Enqueue(Nxt);
              end;
      end;
      if Cur.Depth >= FORMS_CALLER_MAX_DEPTH then Continue;
      for C in CallerIds(AStore, Cur.Id) do
        if not Visited.ContainsKey(C) then
        begin
          Visited.Add(C, S.Name);
          if ViaNote.ContainsKey(Cur.Id) then ViaNote.Add(C, ViaNote[Cur.Id]);  // dl:ok double-dictionary-lookup@5ad1 -- REVIEWED SLZ-S11 2026-11-22: small per-node map; TryGetValue rewrite is a perf refactor with no measured cost
          Nxt.Id   := C;
          Nxt.Depth:= Cur.Depth + 1;
          Queue.Enqueue(Nxt);
        end;
      // v10: callers that bind a BASE this routine overrides or implements;
      // v12: callers that run it through a procedure-variable hook.
      for DC in DispatchCallers(AStore, Cur.Id) + HookCallers(AStore, Cur.Id) do
        if not Visited.ContainsKey(DC.Id) then
        begin
          Visited.Add(DC.Id, S.Name);
          Via.Note := DC.Note;
          Via.Proof:= DC.Proof;
          Via.Gap  := DC.Gap;
          if ViaNote.TryGetValue(Cur.Id, OldVia) then
          begin
            { FORMS-REACH-2: a second dispatch / hook hop on the path; both must be settled }
            Via.Note := DC.Note + '; ' + OldVia.Note;
            Via.Gap  := if DC.Gap <> '' then DC.Gap else OldVia.Gap;
            Via.Proof:= if Via.Gap = '' then DC.Proof + '; ' + OldVia.Proof else '';
          end;
          ViaNote.Add(DC.Id, Via);
          Nxt.Id   := DC.Id;
          Nxt.Depth:= Cur.Depth + 1;
          Queue.Enqueue(Nxt);
        end;
    end; // while
    if not Traced and HaveCand then
    begin
      E:= MakeEdge(Cand, CandWays);
      if Length(CandWays) = 0 then
        E.Note:= Cand.Name + ' is not bound to any control in ' + ExtractFileName(TPath.ChangeExtension(Cand.Path, '.dfm')) + ' (assigned in code?)' +
          (if E.Note <> '' then '; ' + E.Note else '');
      AddEdge(E);
    end;
  finally
    ViaNote.Free;
    Visited.Free;
    Queue.Free;
  end;
end;

/// <summary>v10: launch sites of AY found through classref_args -- a call that
/// passes AY's class to a `class of` parameter of a routine whose body does
/// `Param.Create`. Info is that callee (it holds the Create/Show line); the
/// walk starts at the call site's enclosing routine (StartId), so a launcher
/// shared by many forms is attributed per call site, never to all its callers.
/// FORMS-REACH-2: also the class handed over through a LOCAL (`LCls:= TfrmX;
/// Open(LCls)`), read from data_flows: an arg whose value comes from a ref to
/// AY's class through a local. It is certain only when that is the ONLY,
/// unconditional value reaching the arg and the ref resolves to AY's class
/// symbol; a classref_args row is certain when its confidence says so.</summary>
procedure TNavBuilder.ClassRefSitesFor(AStore: TSQLiteSymbolStore; const AY: TFormNode; ASites: TList<TLaunchSite>);
var
  Q    : TFDQuery;
  Seen : TDictionary<Int64, Boolean>;
  Site : TLaunchSite;
  Callee: TRoutineInfo;
  Lines: TArray<string>;
  FldE, FldP, FldT: TField;
begin
  if not AStore.HasDispatchEdges then Exit;
  Q   := TFDQuery.Create(nil);
  Seen:= TDictionary<Int64, Boolean>.Create;
  try
    Q.Connection:= AStore.GetConnection;
    var Sql:=
      'SELECT DISTINCT r.enclosing_symbol_id AS e, ce.target_symbol_id AS t, p.name AS pn, ca.confidence AS cf ' +
      'FROM classref_args ca JOIN refs r ON r.id = ca.ref_id JOIN call_edges ce ON ce.ref_id = ca.ref_id ' +
      'JOIN symbols p ON p.id = ca.param_symbol_id JOIN symbols k ON k.id = ca.class_symbol_id ' +
      'WHERE k.name = :cls COLLATE NOCASE AND r.enclosing_symbol_id IS NOT NULL';
    if AStore.HasDataFlows then
      { FORMS-REACH-2: a ref resolved to AY's class flows through a local into the
        arg of a call; the arg's index picks the callee's parameter. }
      Sql:= Sql + ' UNION ' +
        'SELECT DISTINCT d.symbol_id AS e, ce.target_symbol_id AS t, p.name AS pn, ' +
        '  CASE WHEN d.cond = 0 AND (SELECT COUNT(*) FROM data_flows d2 WHERE d2.symbol_id = d.symbol_id AND d2.dst_kind = ''arg'' ' +
        '    AND d2.dst_line = d.dst_line AND d2.dst_col = d.dst_col AND d2.dst_index = d.dst_index) = 1 ' +
        '  THEN ''certain'' ELSE ''ambiguous'' END AS cf ' +
        'FROM refs rr JOIN symbols kc ON kc.id = rr.symbol_id AND kc.kind = ''class'' ' +
        'JOIN data_flows d ON d.symbol_id = rr.enclosing_symbol_id AND d.dst_kind = ''arg'' AND d.src_kind = ''ref'' AND d.via_local = 1 ' +
        '  AND d.src_line = rr.start_line AND d.src_name = rr.name_text COLLATE NOCASE ' +
        'JOIN refs r ON r.enclosing_symbol_id = d.symbol_id AND r.start_line = d.dst_line AND r.name_text = d.dst_name COLLATE NOCASE ' +
        'JOIN call_edges ce ON ce.ref_id = r.id ' +
        'JOIN symbols p ON p.parent_id = ce.target_symbol_id AND p.kind = ''param'' AND (SELECT COUNT(*) FROM symbols p3 ' +
        '  WHERE p3.parent_id = p.parent_id AND p3.kind = ''param'' AND (p3.start_line < p.start_line ' +
        '  OR (p3.start_line = p.start_line AND p3.start_col < p.start_col))) = d.dst_index ' +
        'WHERE rr.name_text = :cls2 COLLATE NOCASE';
    Q.SQL.Text:= Sql;
    Q.ParamByName('cls').AsWideString := AY.FormClass;
    if AStore.HasDataFlows then Q.ParamByName('cls2').AsWideString:= AY.FormClass;
    Q.Open;
    FldE:= Q.FieldByName('e');
    FldP:= Q.FieldByName('pn');
    FldT:= Q.FieldByName('t');
    var FldCf:= Q.FieldByName('cf');
    while not Q.Eof do
    begin
      var StartId:= FldE.AsLargeInt;
      var Param  := FldP.AsString;
      var Certain:= SameText(FldCf.AsString, 'certain');
      Callee:= Routine(AStore, FldT.AsLargeInt);
      Q.Next;
      if (Callee.Id = 0) or (Callee.ImplStart < 1) or Seen.ContainsKey(StartId) then Continue;
      Lines:= Body(Callee);
      Site:= Default(TLaunchSite);
      for var I:= 0 to High(Lines) do
        if TRegEx.IsMatch(Lines[I], '\b' + TRegEx.Escape(Param) + '\s*\.\s*Create\b', [roIgnoreCase]) then
        begin
          Site.Line:= Callee.ImplStart + I;
          Break;
        end;
      if Site.Line = 0 then Continue; // the callee does not create the class it is passed
      Seen.Add(StartId, True);
      Site.Info   := Callee;
      Site.StartId:= StartId;
      Site.Kind   := rskClassRef;
      Site.HandCertain:= Certain;
      var Caller:= Routine(AStore, StartId);
      Site.HandPath:= Caller.Path;
      Site.HandLine:= if Caller.Id <> 0 then CallLine(Caller, Callee.Name) else 0;
      Site.Modal  := BodyModal(Callee);
      if Site.Modal = '?' then Site.Modal:= DfmModal(AY, Site.ModalNote);
      ASites.Add(Site);
    end;
  finally
    Seen.Free;
    Q.Free;
  end;
end;

procedure TNavBuilder.IndexPassFor(AStore: TSQLiteSymbolStore; const AY: TFormNode);
var
  Q      : TFDQuery;
  FldE   : TField  ;
  FldL   : TField  ;
  FldP   : TField  ;
  L      : TRoutineInfo;
  CM     : TRoutineInfo;
  Lines  : TArray<string>;
  Line   : string ;
  SL     : Integer;
  Member : string ;
  Seen   : TDictionary<Int64, Boolean>;
  Sites  : TList<TLaunchSite>;
  Site   : TLaunchSite;
begin
  Seen := TDictionary<Int64, Boolean>.Create;
  Sites:= TList<TLaunchSite>.Create;
  Q:= TFDQuery.Create(nil);
  try
    Q.Connection:= AStore.GetConnection;
    // Every ref to the form's class or instance name inside a routine body. The
    // ref itself only says "mentions"; the line text below decides "launches".
    Q.SQL.Text:=
      'SELECT DISTINCT r.enclosing_symbol_id AS e, r.start_line AS sl, f.path AS p ' +
      'FROM refs r JOIN files f ON f.id = r.file_id ' +
      'WHERE r.name_text IN (' + FSpellings.InList(AStore, AY.FormClass) + ',' + FSpellings.InList(AStore, AY.FormName) + ') AND r.enclosing_symbol_id IS NOT NULL ' +
      'AND f.language LIKE ''delphi%'' ORDER BY f.path, r.start_line';
    Q.Open;
    FldE:= Q.FieldByName('e');
    FldL:= Q.FieldByName('sl');
    FldP:= Q.FieldByName('p');
    while not Q.Eof do
    begin
      L := Routine(AStore, FldE.AsLargeInt);
      SL:= FldL.AsInteger;
      Lines:= LinesOf(FldP.AsString);
      Q.Next;
      if (L.Id = 0) or SameText(L.Owner, AY.FormClass) or Seen.ContainsKey(L.Id) then Continue;
      if (SL < 1) or (SL > Length(Lines)) then Continue;
      Line:= Lines[SL - 1];
      // TfrmX.ShowForRegion(...): a method of the target called through the
      // class name, i.e. a class method that opens it -- its body decides
      // modality. Checked before the show test, which would substring-match
      // "frmX.Show" inside "TfrmX.ShowForRegion". Constructors (Create*) are
      // launches by the caller and fall through to IsLaunchLine.
      Member:= MemberAfter(Line, AY.FormClass);
      CM:= Default(TRoutineInfo);
      if (Member <> '') and not StartsText('Create', Member) then CM:= FindMethod(AStore, AY.FormClass, Member);
      Site:= Default(TLaunchSite);
      Site.Info:= L;
      Site.Line:= SL;
      // FORMS-REACH-1: a class method of the form and a constructor name the class;
      // a show through the form's name is a show of its global instance.
      Site.Kind:= if (CM.Id <> 0) or IsLaunchLine(Line, AY.FormClass) then rskDirect else rskInstance;
      if CM.Id <> 0 then
      begin
        Site.Modal:= BodyModal(CM);
        if Site.Modal = '?' then Site.Modal:= DfmModal(AY, Site.ModalNote);
        if Site.Modal = '?' then Site.ModalNote:= 'modal unknown: ' + RoutineDisplay(CM) + ' does not show ' + AY.FormName + ' itself';
      end
      else if IsLaunchLine(Line, AY.FormClass) or IsShowLine(Line, AY.FormName) or ShowsInWith(Lines, SL - 1, AY.FormName) then Site.Modal:= LaunchModal(AStore, L, SL, AY, Site.ModalNote)
      else Continue;
      Seen.Add(L.Id, True);
      Sites.Add(Site);
    end;
  finally
    Q.Free;
  end;
  ClassRefSitesFor(AStore, AY, Sites); // v10
  try
    for Site in Sites do TraceLaunch(AStore, AY, Site);
  finally
    Sites.Free;
    Seen.Free;
  end;
end;

procedure TNavBuilder.RunIndexPass;
var
  Y : TFormNode;
  St: TSQLiteSymbolStore;
begin
  for Y in FNodes do
    for St in FStores do
      if St <> nil then IndexPassFor(St, Y);
end;

procedure TNavBuilder.AddTextEdges(ATextEdges: TList<TFormEdge>);
var
  T      : TFormEdge;
  X      : TNavEdge;
  Covered: TDictionary<string, Boolean>;
begin
  // Fallback only: a From -> To pair the index already explains keeps the
  // index's answer, and a form "opening itself" is not a way in.
  Covered:= TDictionary<string, Boolean>.Create;
  try
    for X in FEdges do Covered.AddOrSetValue(LowerCase(X.FromClass + #1 + X.ToClass), True);
    for T in ATextEdges do
    begin
      if SameText(T.FromClass, T.ToClass) or Covered.ContainsKey(LowerCase(T.FromClass + #1 + T.ToClass)) then Continue;
      AddTextEdge(T);
    end;
  finally
    Covered.Free;
  end;
end;

/// <summary>Converts one v5 text-scan edge into a v6 edge, locating its
/// control in the source form's .dfm by handler, then by the v5 caption.</summary>
procedure TNavBuilder.AddTextEdge(const T: TFormEdge);
var
  E  : TNavEdge;
  St : TSQLiteSymbolStore;
  HSt: TSQLiteSymbolStore;
  L  : TRoutineInfo;
  H : TRoutineInfo;
  Y : TFormNode;
begin
  E:= Default(TNavEdge);
  E.FromClass:= T.FromClass;
  E.ToClass  := T.ToClass;
  E.Handler  := T.Handler;
  E.OpenedBy := T.OpenedBy;
  E.Modal    := T.Modal;
  E.Method   := METHOD_TEXT;
  E.Kind     := rskText; // FORMS-REACH-1: no index fact behind it
  E.SitePath := T.LaunchPath;
  E.SiteLine := T.LaunchLine;
  // R1: the text scan read modality from the launch line alone; read it from
  // the launching routine the way the index pass does, and give the edge the
  // same Before-you-start content.
  if FClassToNode.TryGetValue(T.ToClass, Y) then
  begin
    L:= Default(TRoutineInfo);
    for St in FStores do
      if (St <> nil) and (L.Id = 0) then
      begin
        L:= EnclosingRoutine(St, T.LaunchPath, T.LaunchLine);
        if L.Id <> 0 then
        begin
          E.Modal:= LaunchModal(St, L, T.LaunchLine, Y, E.ModalNote);
          // The handler may live in another store than the launch routine.
          for HSt in FStores do
            if HSt <> nil then
            begin
              H:= FindMethod(HSt, T.FromClass, T.Handler);
              if H.Id <> 0 then
              begin
                E.Hint:= BeforeYouStart(HSt, H, L, T.LaunchLine, L.Name);
                Break;
              end;
            end;
        end;
      end;
    if (L.Id = 0) and (E.Modal = '?') then
    begin
      E.Modal:= DfmModal(Y, E.ModalNote);
      if E.Modal = '?' then E.ModalNote:= 'modal unknown: the launch line is not inside an indexed routine';
    end;
  end;
  if FClassToNode.ContainsKey(T.FromClass) then
  begin
    E.Ways:= TreeFor(T.FromClass).WaysForHandler(T.Handler);
    // The v5 caption walk may have found the control through an in-form
    // helper the index has no call edge for; locate that control by caption.
    if (Length(E.Ways) = 0) and (Copy(T.Caption, 1, 1) <> '(') then
      E.Ways:= TreeFor(T.FromClass).WaysForCaption(T.Caption);
    if Length(E.Ways) = 0 then E.Note:= T.Handler + ' is not bound to any control in its form (assigned in code?)';
  end
  else
    E.Note:= 'launched by ' + T.FromClass + '; no form caller found';
  AddEdge(E);
end;

/// <summary>RFC 4180 cell that Excel never reads as a formula or a number:
/// non-empty text is always quoted.</summary>
function CsvText(const S: string): string;
begin
  Result:= if S = '' then '' else '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"';
end;

/// <summary>Shortest chain of edge indexes from ARoot to ATarget, over edges
/// whose source is a form; ATracedOnly restricts it to edges with a control.
/// Empty when unreachable.</summary>
function FindNavPath(AEdges: TList<TNavEdge>; AClassToNode: TDictionary<string, TFormNode>; const ARoot, ATarget: string; ATracedOnly: Boolean): TArray<Integer>;
var
  Queue : TQueue<string>;
  Via   : TDictionary<string, Integer>; // lower(class) -> edge index that reached it
  Cur   : string;
  I     : Integer;
  E     : TNavEdge;
  Walk  : string;
begin
  Result:= [];
  if (ARoot = '') or SameText(ARoot, ATarget) then Exit;
  Queue:= TQueue<string>.Create;
  Via  := TDictionary<string, Integer>.Create;
  try
    Via.Add(LowerCase(ARoot), -1);
    Queue.Enqueue(ARoot);
    while Queue.Count > 0 do
    begin
      Cur:= Queue.Dequeue;
      for I:= 0 to AEdges.Count - 1 do
      begin
        E:= AEdges[I];
        if not SameText(E.FromClass, Cur) or Via.ContainsKey(LowerCase(E.ToClass)) then Continue;
        if not AClassToNode.ContainsKey(E.FromClass) then Continue;
        if ATracedOnly and not HasControl(E.Ways) then Continue;
        Via.Add(LowerCase(E.ToClass), I);
        if SameText(E.ToClass, ATarget) then
        begin
          Walk:= ATarget;
          while Via[LowerCase(Walk)] >= 0 do
          begin
            Result:= [Via[LowerCase(Walk)]] + Result;
            Walk:= AEdges[Via[LowerCase(Walk)]].FromClass;
          end;
          Exit;
        end;
        Queue.Enqueue(E.ToClass);
      end;
    end;
  finally
    Via.Free;
    Queue.Free;
  end;
end;

/// <summary>Text for a hop no control fires. A form-lifecycle handler opens the
/// target by itself when its own form opens, which a tester can act on.</summary>
function NoControlText(const AEdge: TNavEdge; AClassToNode: TDictionary<string, TFormNode>): string;
var
  N: TFormNode;
begin
  Result:= if (SameText(AEdge.Handler, 'FormCreate') or SameText(AEdge.Handler, 'FormShow') or SameText(AEdge.Handler, 'FormActivate')) and AClassToNode.TryGetValue(AEdge.FromClass, N) then '(opens automatically when ' + N.FormName + ' opens: ' + AEdge.Handler + ')' else '(no control: ' + AEdge.FromClass + '.' + AEdge.Handler + ')';
end;

/// <summary>Tester-facing text for one hop; AFirst omits the "in frmX:" prefix
/// because the first hop always happens on the root form.</summary>
function HopText(const AEdge: TNavEdge; AClassToNode: TDictionary<string, TFormNode>; AFirst: Boolean): string;
var
  N: TFormNode;
begin
  Result:= if Length(AEdge.Ways) > 0 then AEdge.Ways[0].Location else NoControlText(AEdge, AClassToNode);
  if not AFirst then
    Result:= if AClassToNode.TryGetValue(AEdge.FromClass, N) then 'in ' + N.FormName + ': ' + Result else 'in ' + AEdge.FromClass + ': ' + Result;
end;

/// <summary>v8: the project's code-built menus (menu-tree walker), or nil when
/// the walk cannot run -- a stale index or a setup problem is reported on
/// stderr and the CSV is written from the .dfm menus alone, as in v7.</summary>
function LoadCodeMenus(const ADbPath, AProjectFile: string): TMenuTree;
var
  W: TMenuWalker;
begin
  Result:= nil;
  try
    W:= TMenuWalker.Create([ADbPath], AProjectFile);
    try
      Result:= W.Walk;
    finally
      W.Free;
    end;
  except
    on E: Exception do
      Writeln(ErrOutput, 'forms-csv: code-built menu items skipped (' + E.ClassName + ': ' + E.Message + ')');
  end;
end;

/// <summary>FORMS-REACH-1: one forms-csv edge as a launch-proof hop.</summary>
function ReachHop(const AEdge: TNavEdge): TReachHop;
begin
  Result:= Default(TReachHop);
  Result.Handler := AEdge.FromClass + '.' + AEdge.Handler;
  Result.OpenedBy:= AEdge.OpenedBy;
  Result.ToClass := AEdge.ToClass;
  Result.SitePath:= AEdge.SitePath;
  Result.SiteLine:= AEdge.SiteLine;
  Result.Kind    := AEdge.Kind;
  Result.Via     := AEdge.Via;
  Result.HandPath:= AEdge.HandPath;
  Result.HandLine:= AEdge.HandLine;
  Result.ViaProof:= AEdge.ViaProof;
  Result.ViaGap  := AEdge.ViaGap;
  Result.HandCertain:= AEdge.HandCertain;
end;

/// <summary>FORMS-REACH-1: the hops of an edge-index chain.</summary>
function ReachHops(AEdges: TList<TNavEdge>; const APath: TArray<Integer>): TArray<TReachHop>;
begin
  Result:= nil;
  for var I in APath do Result:= Result + [ReachHop(AEdges[I])];
end;

/// <summary>Shared body of GenerateFormsCsv, operating on already-constructed
/// stores. APrimary is project-scoped (form enumeration + PAS lines); AExtras
/// are searched only when resolving callers. Caller owns lifetime of both
/// APrimary and AExtras (this function never constructs/frees a store).
/// FORMS-REACH-1: every row ends with the launch-proof cells (REACH_CSV_COLUMNS);
/// AReach returns the proved / unproved counts and the --unproved list.</summary>
function GenerateFormsCsvCore(APrimary: TSQLiteSymbolStore; const AExtras: TArray<TSQLiteSymbolStore>; const AProjectFile, ARootForm, APrimaryDbPath: string; out AReach: TFormsReachResult; AReadOnly: Boolean = False): string;  // dl:ok cyclomatic-complexity@0b34, cognitive-complexity@96a4, too-many-locals@2c11 -- REVIEWED SLZ-S11 2026-11-22: measured 34 locals (max 25); split deferred with the routine's complexity; REVIEWED FORMS-REACH-1 2026-12-12: restamped after the launch-proof cells (36 locals, CC 55, cognitive 124); the proof decisions live in DRagLint.Report.FormsReach, only the per-row wiring is here
var
  Nodes      : TList<TFormNode>              ;
  Sb         : TStringBuilder                ;
  N          : TFormNode                     ;
  Idx        : Integer                       ;
  ClassToNode: TDictionary<string, TFormNode>;
  TextEdges  : TList<TFormEdge>              ;
  Builder    : TNavBuilder                   ;
  RootClass  : string                        ;
  RootName   : string                        ;
  ProjUnits  : TArray<string>                ;
  Stores     : TArray<TSQLiteSymbolStore>    ;
  St         : TSQLiteSymbolStore            ;
  Path       : TArray<Integer>               ;
  Conf       : string                        ;
  How        : string                        ;
  Notes      : string                        ;
  E          : TNavEdge                      ;
  HasEdge    : Boolean                       ;
  I          : Integer                       ;
  W          : TNavWay                       ;
  WayKeys    : TStringList                   ;
  Also       : TStringList                   ;
  Desc       : string                        ;
  ShownKey   : string                        ;
  RootNode   : TFormNode                     ;
  FromNode   : TFormNode                     ;
  Handler    : string                        ;
  OtherWays  : Integer                       ;
  Parts      : TArray<string>                ;
  AlsoShown  : TArray<string>                ;
  Hint       : string                        ;
  Hints      : TStringList                   ;
  Popups     : TDictionary<string, string>   ;
  CodeMenus  : TMenuTree                     ;
  Reach      : TFormsReach                   ; // FORMS-REACH-1
  Provable   : TList<TNavEdge>               ; // FORMS-REACH-1: edges a launch proof may use
begin
  Sb:= TStringBuilder.Create;
  try
    if not AReadOnly then APrimary.Migrate;
    ProjUnits:= LoadProjectUnits(AProjectFile);
    Nodes:= LoadInventory(APrimary, ProjUnits);
    try
      Nodes.Sort(TComparer<TFormNode>.Construct( function(const L, R: TFormNode): Integer begin Result:= CompareText(L.FormName, R.FormName); end));
      ClassToNode:= TDictionary<string, TFormNode>.Create;
      for N in Nodes do ClassToNode.AddOrSetValue(N.FormClass, N);
      TextEdges:= BuildEdges(APrimary, Nodes, ClassToNode, AExtras);
      Stores:= [APrimary];
      for St in AExtras do Stores:= Stores + [St];
      Builder:= TNavBuilder.Create(Stores, Nodes, ClassToNode);
      WayKeys:= TStringList.Create;
      Also   := TStringList.Create;
      Hints  := nil;
      Popups := nil;
      CodeMenus:= nil;
      Reach    := nil;
      Provable := nil;
      try
        Hints := TStringList.Create;
        Popups:= LoadPopupForms(AProjectFile);
        CodeMenus:= LoadCodeMenus(APrimaryDbPath, AProjectFile);
        Builder.CodeMenus:= CodeMenus;
        // v6: index-first edges, then the v5 text scan merged in as a fallback
        // (AddEdge keeps the first edge per From/To/Handler, so index wins).
        Builder.RunIndexPass;
        Builder.AddTextEdges(TextEdges);
        RootClass:= DetectRoot(AProjectFile, ARootForm, ClassToNode, TextEdges);
        RootName:= if ClassToNode.TryGetValue(RootClass, RootNode) then RootNode.FormName else RootClass;
        { Schema version lives in schema_meta (written at migrate), NOT in
          PRAGMA user_version (which the engine never writes -> always 0).
          Mirror IsSchemaCurrent's query; a missing table/row falls back to 0. }
        var SchemaVer:= 0;
        var Qver:= TFDQuery.Create(nil);
        try
          Qver.Connection:= APrimary.GetConnection;
          Qver.SQL.Text  := 'SELECT value FROM schema_meta WHERE key = ''schema_version'' LIMIT 1';
          try
            Qver.Open;
            if not Qver.IsEmpty then SchemaVer:= StrToIntDef(Qver.Fields[0].AsString, 0);
          except  // dl:ok bare-except@2b84 -- REVIEWED 2026-11-19 SLZ-MARK: best-effort probe or file read with a documented fallback; the handler assigns that fallback or exits, so no result is lost silently
            SchemaVer:= 0; // pre-schema_meta db
          end;
        finally
          Qver.Free;
        end;
        Sb.Append('#,Form,Unit,How to open,Click,Control type,Handler,Opened by,Modal,Before you start,Other ways in,Confidence,Tester result,Notes,')
          .Append(REACH_CSV_COLUMNS).Append(#13#10);
        { FORMS-REACH-1: the edges a proof may use, and the root's own verdict. }
        Reach   := TFormsReach.Create(AProjectFile);
        Provable:= TList<TNavEdge>.Create;
        for E in Builder.Edges do
          if Reach.HopRefusal(ReachHop(E)) = '' then Provable.Add(E);
        var RootProof:= Reach.ProveRoot(RootClass);
        Idx:= 0;
        { v4 Layer 0 (spec D0) db-scope guardrail counter: forms with a known
          caller that could not be walked back to the root. }
        var UnresolvedWithCaller:= 0;
        for N in Nodes do
        begin
          Inc(Idx);
          E:= Default(TNavEdge);
          HasEdge:= False;
          Notes:= '';
          OtherWays:= 0;
          Hints.Clear;
          if SameText(N.FormClass, RootClass) then
          begin
            How := 'Main form (opens at startup)';
            Conf:= CONF_TRACED;
          end
          else
          begin
            Conf:= CONF_TRACED;
            Path:= FindNavPath(Builder.Edges, ClassToNode, RootClass, N.FormClass, True);
            if Length(Path) = 0 then
            begin
              Conf:= CONF_HANDLER_ONLY;
              Path:= FindNavPath(Builder.Edges, ClassToNode, RootClass, N.FormClass, False);
            end;
            if Length(Path) > 0 then
            begin
              SetLength(Parts, Length(Path));
              for I:= 0 to High(Path) do Parts[I]:= HopText(Builder.Edges[Path[I]], ClassToNode, I = 0);
              // R1: the tester walks every hop, so every hop's precondition counts.
              for I:= 0 to High(Path) do
                if (Builder.Edges[Path[I]].Hint <> '') and (Hints.IndexOf(Builder.Edges[Path[I]].Hint) < 0) then Hints.Add(Builder.Edges[Path[I]].Hint);
              How:= string.Join(' -> ', Parts);
              E:= Builder.Edges[Path[High(Path)]];
              HasEdge:= True;
            end
            else
            begin
              Conf:= CONF_UNRESOLVED;
              How:= if RootName <> '' then '(no path from ' + RootName + ')' else '(no root form detected)';
              // Best known way in, even though it does not connect to the root:
              // a form source with a control first, then any form source, then any.
              for I:= 0 to Builder.Edges.Count - 1 do
                if SameText(Builder.Edges[I].ToClass, N.FormClass) and ClassToNode.ContainsKey(Builder.Edges[I].FromClass) and (Length(Builder.Edges[I].Ways) > 0) then
                begin
                  E      := Builder.Edges[I];
                  HasEdge:= True;
                  Break;
                end;
              if not HasEdge then
                for I:= 0 to Builder.Edges.Count - 1 do
                  if SameText(Builder.Edges[I].ToClass, N.FormClass) then
                  begin
                    E      := Builder.Edges[I];
                    HasEdge:= True;
                    Break;
                  end;
              if HasEdge then
              begin
                Inc(UnresolvedWithCaller);
                if ClassToNode.ContainsKey(E.FromClass) then How:= How + ' ' + HopText(E, ClassToNode, False);
              end;
            end;
          end;

          if HasEdge then
          begin
            // Every distinct way into this form: one per control, or one per
            // handler when no control fires it.
            WayKeys.Clear;
            Also.Clear;
            ShownKey:= if Length(E.Ways) > 0 then LowerCase(E.FromClass + #1 + E.Ways[0].Location) else LowerCase(E.FromClass + #1 + '#' + E.Handler);
            for I:= 0 to Builder.Edges.Count - 1 do
            begin
              if not SameText(Builder.Edges[I].ToClass, N.FormClass) then Continue;
              if not ClassToNode.TryGetValue(Builder.Edges[I].FromClass, FromNode) then Continue;
              if Length(Builder.Edges[I].Ways) = 0 then
              begin
                Desc:= LowerCase(Builder.Edges[I].FromClass + #1 + '#' + Builder.Edges[I].Handler);
                if WayKeys.IndexOf(Desc) < 0 then
                begin
                  WayKeys.Add(Desc);
                  if Desc <> ShownKey then Also.Add('in ' + FromNode.FormName + ': ' + NoControlText(Builder.Edges[I], ClassToNode));
                end;
              end
              else
                for W in Builder.Edges[I].Ways do
                begin
                  Desc:= LowerCase(Builder.Edges[I].FromClass + #1 + W.Location);
                  if WayKeys.IndexOf(Desc) >= 0 then Continue;
                  WayKeys.Add(Desc);
                  if Desc = ShownKey then Continue;
                  if SameText(Builder.Edges[I].FromClass, E.FromClass) then Also.Add(W.Location)
                  else Also.Add('in ' + FromNode.FormName + ': ' + W.Location);
                end;
            end;
            OtherWays:= Also.Count;
            Parts:= ['found by: ' + E.Method];
            if E.Note <> '' then Parts:= Parts + [E.Note];
            if E.ModalNote <> '' then Parts:= Parts + [E.ModalNote];
            if Also.Count > 0 then
            begin
              // Up to FORMS_ALSO_MAX listed; the rest only counted.
              AlsoShown:= Copy(Also.ToStringArray, 0, FORMS_ALSO_MAX);
              if Also.Count > FORMS_ALSO_MAX then AlsoShown:= AlsoShown + [Format('(+%d more)', [Also.Count - FORMS_ALSO_MAX])];
              Parts:= Parts + ['also: ' + string.Join(' | ', AlsoShown)];
            end;
            Notes:= string.Join('; ', Parts);
          end
          else if Conf = CONF_UNRESOLVED then
          begin
            // R1: a popup form the project declares in its drag-lint-project.json.
            if not Popups.TryGetValue(LowerCase(N.FormName), Notes) then Notes:= 'no caller found (index or text scan)';
          end;

          Hint:= if Hints.Count > 0 then string.Join('; ', Hints.ToStringArray) else E.Hint;
          Handler:= if HasEdge and ClassToNode.ContainsKey(E.FromClass) then E.FromClass + '.' + E.Handler else E.Handler;
          Sb.Append(Idx).Append(',')
            .Append(CsvText(N.FormName)).Append(',')
            .Append(CsvText(N.UnitName)).Append(',')
            .Append(CsvText(How)).Append(',');
          if HasEdge and HasControl(E.Ways) then
            Sb.Append(CsvText(E.Ways[0].Click)).Append(',').Append(CsvText(E.Ways[0].CtrlClass)).Append(',')
          else
            Sb.Append(',,');
          Sb.Append(CsvText(Handler)).Append(',')
            .Append(CsvText(E.OpenedBy)).Append(',')
            .Append(CsvText(E.Modal)).Append(',')
            .Append(CsvText(Hint)).Append(',')
            .Append(OtherWays).Append(',')
            .Append(CsvText(Conf)).Append(',')
            .Append(',') // Tester result: left blank for the tester
            .Append(CsvText(Notes)).Append(',');
          { FORMS-REACH-1: launch proof. A chain of provable edges from a proved
            root proves it; otherwise the first reason that applies. }
          var Proof: TReachVerdict;
          if SameText(N.FormClass, RootClass) then Proof:= RootProof
          else
          begin
            var ProofPath:= if RootProof.Proved then FindNavPath(Provable, ClassToNode, RootClass, N.FormClass, False) else nil;
            if Length(ProofPath) > 0 then Proof:= Reach.ProvePath(ReachHops(Provable, ProofPath))
            else
            begin
              var Shown: TArray<TReachHop>:= if Conf <> CONF_UNRESOLVED then ReachHops(Builder.Edges, Path) else nil;
              var Best: TReachHop:= if HasEdge then ReachHop(E) else Default(TReachHop);
              var HasBest:= HasEdge and (Conf = CONF_UNRESOLVED);
              var Popup: string;
              if not Popups.TryGetValue(LowerCase(N.FormName), Popup) then Popup:= '';
              var ValueRef:= if (Length(Shown) = 0) and not HasBest and (Popup = '') then FirstForeignRef(Stores, N.FormClass, N.PasPath, nil) else '';  // dl:ok query-in-loop@4e0d -- REVIEWED FORMS-REACH-1 2026-12-12: runs only for a form with no launch edge at all (ORM3 CLIENT: 4 of 58), one indexed lookup each
              Proof:= Reach.Unproved(N.FormClass, Shown, Best, HasBest, RootClass, ValueRef, Popup);
            end;
          end;
          Reach.Tally(N.FormName, N.UnitName, Proof);
          Sb.Append(TFormsReach.Cells(Proof)).Append(#13#10);
        end; // for
        AReach:= Reach.Summary;
        { v4 Layer 0 (spec D0) guardrail: announce, on stderr only, when forms
          have an indexed caller that could not be walked back to the root --
          usually a db-scope problem (the launch bodies live in a unit outside
          this db, e.g. COMMON missing from a CLIENT-only index). stderr-only:
          this does NOT alter any CSV cell. }
        if UnresolvedWithCaller > 0 then
          Writeln(ErrOutput, Format('forms-csv: %d form(s) with callers could not be traced to MAIN -- db may not include COMMON (interface-dispatch launch bodies); run against the full-tree index', [UnresolvedWithCaller]));
        { Metadata footer: 13 leading commas put the '#' cell in the 14th (Notes)
          column, out of the numbered-row column so it never reads as a data row. }
        Sb.Append(',,,,,,,,,,,,,')
          .Append(CsvText('# forms-csv algorithm v' + FORMS_CSV_ALGORITHM +
                  ' | db: ' + APrimaryDbPath +
                  ' | schema v' + IntToStr(SchemaVer) +
                  ' | ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now)))
          .Append(#13#10);
        Result:= Sb.ToString;
      finally
        Provable.Free;
        Reach.Free;
        CodeMenus.Free;
        Popups.Free;
        Hints.Free;
        Also.Free;
        WayKeys.Free;
        Builder.Free;
        TextEdges.Free;
        ClassToNode.Free;
      end; // try
    finally
      Nodes.Free;
    end; // try
  finally
    Sb.Free;
  end; // try
end; // function

/// <summary>Generates the forms navigation-map CSV. ADbPaths[0] is the project
/// index (drives which forms are enumerated + PAS-line counts); ADbPaths[1..] are
/// additional indexes searched ONLY to resolve callers/landings whose call site
/// lives in another DB (e.g. COMMON). A form with no caller in ANY store is
/// reported unresolved with 'no caller found'.</summary>
/// <param name="ADbPaths">1+ SQLite index paths; [0] authoritative, rest search-scope.</param>
/// <param name="AProjectFile">Project (.dpr/.dproj) whose units scope the inventory.</param>
/// <param name="ARootForm">Root form class (e.g. TfrmMAIN); '' = auto-detect.</param>
/// <returns>ANSI CSV text incl. the FORMS_CSV_ALGORITHM provenance footer.</returns>
function GenerateFormsCsv(const ADbPaths: TArray<string>; const AProjectFile, ARootForm: string): string;
var
  Reach: TFormsReachResult;
begin
  Result:= GenerateFormsCsv(ADbPaths, AProjectFile, ARootForm, Reach);
end;

function GenerateFormsCsv(const ADbPaths: TArray<string>; const AProjectFile, ARootForm: string; out AReach: TFormsReachResult): string;
var
  Primary: TSQLiteSymbolStore;
  Extras : TArray<TSQLiteSymbolStore>;
  I      : Integer;
begin
  if Length(ADbPaths) = 0 then raise Exception.Create('forms-csv: no DB paths');  // dl:ok raise-bare-exception@c920 -- REVIEWED SLZ-S11 2026-11-22: internal invariant failure, never caught selectively; a dedicated class adds no handling
  Primary:= TSQLiteSymbolStore.CreateReadable(ADbPaths[0], {AReadOnly=}False);
  try
    SetLength(Extras, 0);
    for I:= 1 to High(ADbPaths) do
      Extras:= Extras + [TSQLiteSymbolStore.CreateReadable(ADbPaths[I], {AReadOnly=}False)];
    try
      Result:= GenerateFormsCsvCore(Primary, Extras, AProjectFile, ARootForm, ADbPaths[0], AReach);
    finally
      for var St in Extras do St.Free;
    end;
  finally
    Primary.Free;
  end;
end;

function GenerateFormsCsv(const ADbPath, AProjectFile, ARootForm: string): string;
begin
  Result:= GenerateFormsCsv([ADbPath], AProjectFile, ARootForm);
end;

function GenerateFormsCsvReadOnly(const ADbPath, AProjectFile, ARootForm: string): string;
var
  Primary: TSQLiteSymbolStore;
  Reach  : TFormsReachResult;
begin
  Primary:= TSQLiteSymbolStore.CreateReadable(ADbPath, {AReadOnly=}True);
  try
    Result:= GenerateFormsCsvCore(Primary, nil, AProjectFile, ARootForm, ADbPath, Reach, {AReadOnly=}True);
  finally
    Primary.Free;
  end;
end;

end.
