unit DRagLint.Report.FormsReach;

/// <summary>forms-csv launch proof (FORMS-REACH-1, P1026-2h slice 1): decides per form whether a
/// launch path from program start is PROVED by static facts, and when it is not, says WHY.</summary>
/// <remarks>
/// A path is PROVED when every link is a fact the index states, never an inference:
/// the root form is created by an Application.CreateForm of the .dpr; every hop is an index edge
/// (not the text scan) reached through plain calls or SETTLED dispatch hops, and
/// its launch line either names the form class (TfrmX.Create, a factory whose body creates it, a
/// class method of the form, or a `class of` parameter the caller hands a class literal the index
/// resolved with certainty) or shows the form's global instance that an Application.CreateForm
/// of the .dpr creates. FORMS-REACH-2 (algo v11): a dispatch hop is settled when the index has
/// exactly one implementation / override below each base on the climb, every edge is certain,
/// an overridden virtual base is abstract and the launcher itself is not overridden
/// (DRagLint.FormsMap TNavBuilder.DispatchCallers decides it; the hop carries ViaProof / ViaGap).
/// Still UNPROVED, with the missing fact named: a dispatch with several implementations (the
/// index does not bind the receiver), a class held in a variable or registry (no class-value
/// facts), an uncertain hand-over. v12 (1.69 STORE-REQ): a hop through a procedure-variable hook
/// (indirect_edges method-pointer) is settled when the hook variable has exactly one assignment that is
/// not a := nil reset (TNavBuilder.HookCallers); otherwise 'hook X assigned N times'.
/// Engine only; single-shot per forms-csv run; not thread-safe.
/// </remarks>

interface

uses
  System.SysUtils,
  System.Classes,
  DRagLint.Storage.SQLite;

const
  /// <summary>Launch proof cell of a proved form.</summary>
  REACH_PROVED = 'PROVED';
  /// <summary>Launch proof cell of a form whose launch is not proved.</summary>
  REACH_UNPROVED = 'UNPROVED';
  /// <summary>The three columns forms-csv appends after Notes, in order.</summary>
  REACH_CSV_COLUMNS = 'Launch proof,Proved launch path,Unproved reason';
  /// <summary>Header of the --unproved list.</summary>
  UNPROVED_CSV_HEADER = 'Form,Unit,Unproved reason,Evidence';
  /// <summary>v12 (STORE-REQ): first word of TReachHop.ViaGap when the unsettled hop is a procedure-variable hook
  /// ('hook X assigned N times (sites)'); HopRefusal reports such a hop as a 'hook hop'.</summary>
  HOOK_GAP_PREFIX = 'hook ';

type
  /// <summary>How the launch line of one hop names the form it opens.</summary>
  TReachSiteKind = (
    /// <summary>Not classified (the zero value of a fresh edge); never provable.</summary>
    rskUnknown,
    /// <summary>The line names the class: TfrmX.Create, a factory body, a class method of TfrmX.</summary>
    rskDirect,
    /// <summary>The line shows the form's global instance (frmX.ShowModal).</summary>
    rskInstance,
    /// <summary>The class reaches a `class of` parameter whose routine creates it (metaclass hand-over).</summary>
    rskClassRef,
    /// <summary>Found by the text scan only; no index fact behind it.</summary>
    rskText);

  /// <summary>One hop of a launch chain as forms-csv found it.</summary>
  TReachHop = record
    /// <summary>Qualified handler the hop starts from (TfrmMain.btnOpenClick).</summary>
    Handler : string;
    /// <summary>Routine holding the launch line.</summary>
    OpenedBy: string;
    /// <summary>Class of the form the hop opens.</summary>
    ToClass : string;
    /// <summary>File of the launch line ('' when unknown).</summary>
    SitePath: string;
    /// <summary>1-based line of the launch line (0 when unknown).</summary>
    SiteLine: Integer;
    /// <summary>How the launch line names the form.</summary>
    Kind    : TReachSiteKind;
    /// <summary>Dispatch hop on the call chain ('via X (interface dispatch)'); '' for plain calls.</summary>
    Via     : string;
    /// <summary>FORMS-REACH-2: when Via is set, the index fact that settles every dispatch hop on the chain
    /// ('sole implementation of IFoo.Bar: TFoo.Bar'); '' = the dispatch is not settled.</summary>
    ViaProof: string;
    /// <summary>FORMS-REACH-2: when Via is set and ViaProof is '', why the index cannot settle it.</summary>
    ViaGap  : string;
    /// <summary>FORMS-REACH-2, rskClassRef: True when the hand-over call passes a class literal the index resolved
    /// with certainty (classref_args confidence 'certain').</summary>
    HandCertain: Boolean;
    /// <summary>rskClassRef only: file of the call that hands the class over.</summary>
    HandPath: string;
    /// <summary>rskClassRef only: 1-based line of that call (0 when unknown).</summary>
    HandLine: Integer;
  end;

  /// <summary>One Application.CreateForm(TfrmX, frmX) statement of the .dpr.</summary>
  TDprCreateForm = record
    /// <summary>The form class argument.</summary>
    FormClass: string;
    /// <summary>The instance variable argument.</summary>
    VarName  : string;
    /// <summary>1-based .dpr line.</summary>
    Line     : Integer;
  end;

  /// <summary>The proof verdict of one form.</summary>
  TReachVerdict = record
    /// <summary>True = PROVED.</summary>
    Proved  : Boolean;
    /// <summary>PROVED: the launch chain from program start, links joined by ' >> '; '' otherwise.</summary>
    Path    : string;
    /// <summary>UNPROVED: why; '' when proved.</summary>
    Reason  : string;
    /// <summary>UNPROVED: the file:line the reason is about; '' when there is none.</summary>
    Evidence: string;
  end;

  /// <summary>What forms-csv hands back besides the CSV: the counts and the --unproved list.</summary>
  TFormsReachResult = record
    /// <summary>Forms whose launch is PROVED.</summary>
    Proved     : Integer;
    /// <summary>Forms whose launch is UNPROVED.</summary>
    Unproved   : Integer;
    /// <summary>The --unproved list: UNPROVED_CSV_HEADER then one CRLF row per unproved form.</summary>
    UnprovedCsv: string;
  end;

  /// <summary>Launch-proof decisions for one forms-csv run.</summary>
  /// <remarks>
  /// Owns its unproved-list buffer. Tally every form once, in output order.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FormsMap.GenerateFormsCsvCore (DRagLint.FormsMap.pas)</para>
  /// <para>Used in units: DRagLint.FormsMap</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TFormsReach = class
  strict private
    FDprName : string;
    FCreated : TArray<TDprCreateForm>;
    FProved  : Integer;
    FUnproved: Integer;
    FList    : TStringBuilder;
    FRootText: string; // the proved root's CreateForm, set by ProveRoot
    class function Site(const APath: string; ALine: Integer): string; static;
    function HopText(const AHop: TReachHop): string;
    function CreateFormText(AIx: Integer): string;
  public
    /// <summary>Reads the Application.CreateForm statements of the project's .dpr.</summary>
    /// <param name="AProjectFile">The .dproj or .dpr; the .dpr is the same name with .dpr. '' or a
    /// missing .dpr = no CreateForm facts (every root is then UNPROVED).</param>
    constructor Create(const AProjectFile: string);
    /// <summary>Frees the list buffer.</summary>
    destructor Destroy; override;
    /// <summary>The .dpr CreateForm statement of a class.</summary>
    /// <param name="AFormClass">Form class, case-insensitive.</param>
    /// <returns>Index of its LAST CreateForm statement in the .dpr's order; -1 when absent.</returns>
    function CreateFormIndex(const AFormClass: string): Integer;
    /// <summary>Why one hop cannot be part of a proved chain.</summary>
    /// <param name="AHop">The hop.</param>
    /// <returns>'' when the hop is provable; otherwise the reason, naming its site.</returns>
    function HopRefusal(const AHop: TReachHop): string;
    /// <summary>Verdict for the root (main) form.</summary>
    /// <param name="ARootClass">Detected or --root form class.</param>
    /// <returns>PROVED when an Application.CreateForm of the .dpr creates it; the path is that statement.</returns>
    function ProveRoot(const ARootClass: string): TReachVerdict;
    /// <summary>Verdict for a form with a chain of provable hops from the root.</summary>
    /// <param name="AHops">The chain, root side first; every hop has an empty HopRefusal. Call after a PROVED ProveRoot.</param>
    /// <returns>PROVED; Path = the root's CreateForm then every hop with its file:line.</returns>
    function ProvePath(const AHops: TArray<TReachHop>): TReachVerdict;
    /// <summary>Verdict for a form with no provable chain.</summary>
    /// <param name="AFormClass">The form class.</param>
    /// <param name="AShown">The chain forms-csv shows for it (may be empty).</param>
    /// <param name="ABest">The best edge into it when AShown is empty (Kind/sites set) and AHasBest.</param>
    /// <param name="AHasBest">True when ABest is meaningful.</param>
    /// <param name="ARootClass">Root form class; when the root itself is not proved, that is the reason.</param>
    /// <param name="AValueRef">'file:line' of a reference to the class outside its own unit; ''.</param>
    /// <param name="APopupNote">The drag-lint-project.json popup note; '' when not declared.</param>
    /// <returns>UNPROVED with the first reason that applies.</returns>
    function Unproved(const AFormClass: string; const AShown: TArray<TReachHop>; const ABest: TReachHop; AHasBest: Boolean;
      const ARootClass, AValueRef, APopupNote: string): TReachVerdict;
    /// <summary>Counts a verdict and, when UNPROVED, adds its row to the --unproved list.</summary>
    /// <param name="AFormName">Form name.</param>
    /// <param name="AUnitName">Unit name.</param>
    /// <param name="AVerdict">The verdict.</param>
    procedure Tally(const AFormName, AUnitName: string; const AVerdict: TReachVerdict);
    /// <summary>The three CSV cells of a verdict, comma-joined, in REACH_CSV_COLUMNS order.</summary>
    /// <param name="AVerdict">The verdict.</param>
    /// <returns>Cells quoted the forms-csv way (non-empty text always quoted).</returns>
    class function Cells(const AVerdict: TReachVerdict): string; static;
    /// <summary>Counts and the --unproved list of everything tallied so far.</summary>
    /// <returns>The result record.</returns>
    function Summary: TFormsReachResult;
  end;

/// <summary>Every Application.CreateForm(TClass, Var) statement of a .dpr text, in order.</summary>
/// <param name="ADprText">The .dpr source.</param>
/// <returns>The statements; a commented-out one ({ }, (* *), //) is not one.</returns>
function ParseDprCreateForms(const ADprText: string): TArray<TDprCreateForm>;  // dl:ok unused-public-symbol@e9c2 -- REVIEWED FORMS-REACH-1 2026-12-12: public for the DLTester white-box check (area v169formsreach1), which no project index covers

/// <summary>The first reference to a class outside its own unit file, across stores.</summary>
/// <param name="AStores">Index stores (nil entries skipped).</param>
/// <param name="AFormClass">The class name.</param>
/// <param name="AOwnPas">The class's own .pas path (excluded).</param>
/// <param name="AExcludeLines">'file|line' keys (lower case) that are known launch lines, excluded.</param>
/// <returns>'File.pas:line' or '' when none.</returns>
function FirstForeignRef(const AStores: TArray<TSQLiteSymbolStore>; const AFormClass, AOwnPas: string;
  AExcludeLines: TStrings): string;

implementation

uses
  System.IOUtils,
  System.Math,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Param,
  DRagLint.Core.Encoding;

const
  LINK_SEP = ' >> ';
  CREATE_FORM_RX = '\bApplication\s*\.\s*CreateForm\s*\(\s*([A-Za-z_][A-Za-z0-9_]*)\s*,\s*([A-Za-z_][A-Za-z0-9_.]*)\s*\)';

function CsvCell(const S: string): string;
begin
  Result:= if S = '' then '' else '"' + StringReplace(S, '"', '""', [rfReplaceAll]) + '"';
end;

{ The .dpr text with comment content blanked, line structure kept. }
function BlankComments(const AText: string): string;
var
  I    : Integer;
  Depth: Char; // #0 none, '{' brace, '(' paren-star, '/' line
  InStr: Boolean;
begin
  Result:= AText;
  Depth:= #0;
  InStr:= False;
  I:= 1;
  while I <= Length(Result) do
  begin
    var C:= Result[I];
    if Depth = #0 then
    begin
      if InStr then
      begin
        if C = '''' then InStr:= False;
      end
      else if C = '''' then InStr:= True
      else if C = '{' then Depth:= '{'
      else if (C = '(') and (I < Length(Result)) and (Result[I + 1] = '*') then Depth:= '('
      else if (C = '/') and (I < Length(Result)) and (Result[I + 1] = '/') then Depth:= '/';
      if Depth <> #0 then Result[I]:= ' ';
    end
    else
    begin
      if (Depth = '{') and (C = '}') then Depth:= #0
      else if (Depth = '(') and (C = ')') and (I > 1) and (AText[I - 1] = '*') then Depth:= #0
      else if (Depth = '/') and ((C = #13) or (C = #10)) then Depth:= #0;
      if (C <> #13) and (C <> #10) then Result[I]:= ' ';
    end;
    Inc(I);
  end;
end;

function ParseDprCreateForms(const ADprText: string): TArray<TDprCreateForm>;
begin
  Result:= nil;
  var Lines:= BlankComments(ADprText).Split([#10]);
  for var I:= 0 to High(Lines) do
    for var M: TMatch in TRegEx.Matches(Lines[I], CREATE_FORM_RX, [roIgnoreCase]) do
    begin
      var F: TDprCreateForm;
      F.FormClass:= M.Groups[1].Value;
      F.VarName  := M.Groups[2].Value;
      F.Line     := I + 1;
      Result:= Result + [F];
    end;
end;

function FirstForeignRef(const AStores: TArray<TSQLiteSymbolStore>; const AFormClass, AOwnPas: string;
  AExcludeLines: TStrings): string;
begin
  Result:= '';
  for var St in AStores do
  begin
    if St = nil then Continue;
    var Q:= TFDQuery.Create(nil);
    try
      Q.Connection:= St.GetConnection;
      Q.SQL.Text:=
        'SELECT f.path AS p, r.start_line AS sl FROM refs r JOIN files f ON f.id = r.file_id ' +
        'WHERE r.name_text = :cls COLLATE NOCASE AND f.language LIKE ''delphi%'' ORDER BY f.path, r.start_line';
      Q.ParamByName('cls').AsWideString:= AFormClass;
      Q.Open;
      var FldP:= Q.FieldByName('p');
      var FldL:= Q.FieldByName('sl');
      while not Q.Eof do
      begin
        var P:= FldP.AsString;
        var L:= FldL.AsInteger;
        Q.Next;
        if SameText(P, AOwnPas) or SameText(ExtractFileExt(P), '.dpr') then Continue;
        if (AExcludeLines <> nil) and (AExcludeLines.IndexOf(LowerCase(P) + '|' + IntToStr(L)) >= 0) then Continue;
        Exit(ExtractFileName(P) + ':' + IntToStr(L));
      end;
    finally
      Q.Free;
    end;
  end;
end;

{ TFormsReach }

constructor TFormsReach.Create(const AProjectFile: string);
begin
  inherited Create;
  FList:= TStringBuilder.Create;
  FList.Append(UNPROVED_CSV_HEADER).Append(#13#10);
  if AProjectFile = '' then Exit;
  var Dpr:= TPath.ChangeExtension(AProjectFile, '.dpr');
  FDprName:= ExtractFileName(Dpr);
  if TFile.Exists(Dpr) then FCreated:= ParseDprCreateForms(ReadSourceFileText(Dpr));
end;

destructor TFormsReach.Destroy;
begin
  FList.Free;
  inherited;
end;

function TFormsReach.CreateFormIndex(const AFormClass: string): Integer;
begin
  // the LAST one: a bootstrap procedure may create a class before the main block does
  for var I:= High(FCreated) downto 0 do
    if SameText(FCreated[I].FormClass, AFormClass) then Exit(I);
  Result:= -1;
end;

class function TFormsReach.Site(const APath: string; ALine: Integer): string;
begin
  Result:= if (APath <> '') and (ALine > 0) then ExtractFileName(APath) + ':' + IntToStr(ALine) else '(site unknown)';
end;

function TFormsReach.CreateFormText(AIx: Integer): string;
begin
  Result:= if InRange(AIx, 0, High(FCreated)) then
    FDprName + ':' + IntToStr(FCreated[AIx].Line) + ' Application.CreateForm(' + FCreated[AIx].FormClass + ', ' + FCreated[AIx].VarName + ')'
  else '';
end;

function TFormsReach.HopRefusal(const AHop: TReachHop): string;  // dl:ok too-many-exit-points@1d1e -- REVIEWED 2026-12-15 v169 INT-ROLL6: one exit per refusal reason, each returns its own text
begin
  Result:= '';
  case AHop.Kind of
    rskUnknown:
      Exit('launch site at ' + Site(AHop.SitePath, AHop.SiteLine) + ' (' + AHop.OpenedBy + ') is not classified; nothing proves it');
    rskText:
      Exit('launch found by the text scan only at ' + Site(AHop.SitePath, AHop.SiteLine) + ' (' + AHop.OpenedBy + '); no index fact proves it');
    rskClassRef:
      if not AHop.HandCertain or (AHop.HandLine <= 0) then
        Exit('metaclass hand-over: ' + AHop.ToClass + ' is passed as a class reference at ' + Site(AHop.HandPath, AHop.HandLine) +
          ' and created by ' + AHop.OpenedBy + ' at ' + Site(AHop.SitePath, AHop.SiteLine) +
          ' -- polymorphic launch; the index does not resolve that argument to the class with certainty');
  else
    Result:= ''; // rskDirect, rskInstance: decided below
  end;
  { v12 (STORE-REQ): a hook hop that is not settled says so first -- 'hook X assigned N times (sites)' }
  if (AHop.Via <> '') and (AHop.ViaProof = '') and AHop.ViaGap.StartsWith(HOOK_GAP_PREFIX, True) then
    Exit('hook hop: ' + AHop.Handler + ' reaches ' + AHop.OpenedBy + ' ' + AHop.Via + ' -- ' + AHop.ViaGap);
  if (AHop.Via <> '') and (AHop.ViaProof = '') then
    Exit('dispatch hop: ' + AHop.Handler + ' reaches ' + AHop.OpenedBy + ' ' + AHop.Via + ' -- polymorphic launch the index does not settle' +
      (if AHop.ViaGap <> '' then ': ' + AHop.ViaGap else ''));
  if (AHop.Kind = rskInstance) and (CreateFormIndex(AHop.ToClass) < 0) then
    Exit('shown through its global instance at ' + Site(AHop.SitePath, AHop.SiteLine) + ' but no Application.CreateForm(' + AHop.ToClass +
      ') in ' + (if FDprName <> '' then FDprName else 'the .dpr') + ' creates it');
end;

function TFormsReach.HopText(const AHop: TReachHop): string;
begin
  Result:= AHop.Handler;
  if AHop.Via <> '' then Result:= Result + ' (' + AHop.Via + '; ' + AHop.ViaProof + ')';
  if AHop.Kind = rskClassRef then Result:= Result + ' (' + AHop.ToClass + ' handed over at ' + Site(AHop.HandPath, AHop.HandLine) + ')';
  if not SameText(AHop.OpenedBy, AHop.Handler) and (AHop.OpenedBy <> '') then Result:= Result + ' -> ' + AHop.OpenedBy;
  Result:= Result + ' @ ' + Site(AHop.SitePath, AHop.SiteLine);
  var Created:= if AHop.Kind = rskInstance then CreateFormText(CreateFormIndex(AHop.ToClass)) else '';
  Result:= if Created <> '' then Result + ' shows the instance from ' + Created else Result + ' creates ' + AHop.ToClass;
end;

function TFormsReach.ProveRoot(const ARootClass: string): TReachVerdict;
begin
  Result:= Default(TReachVerdict);
  var Ix:= CreateFormIndex(ARootClass);
  if Ix >= 0 then
  begin
    Result.Proved:= True;
    Result.Path  := CreateFormText(Ix);
    FRootText    := Result.Path;
  end
  else
    Result.Reason:= 'no Application.CreateForm(' + ARootClass + ') in ' + (if FDprName <> '' then FDprName else 'the .dpr (no project file)') +
      '; the root form was detected, not proved';
end;

function TFormsReach.ProvePath(const AHops: TArray<TReachHop>): TReachVerdict;
begin
  Result:= Default(TReachVerdict);
  var Parts: TArray<string>:= [FRootText];
  for var H in AHops do Parts:= Parts + [HopText(H)];
  Result.Proved:= True;
  Result.Path  := string.Join(LINK_SEP, Parts);
end;

function TFormsReach.Unproved(const AFormClass: string; const AShown: TArray<TReachHop>; const ABest: TReachHop; AHasBest: Boolean;  // dl:ok too-many-exit-points@1380 -- REVIEWED FORMS-REACH-1 2026-12-12: an ordered ladder of reasons, the first that applies wins; each Exit is one rung
  const ARootClass, AValueRef, APopupNote: string): TReachVerdict;
begin
  Result:= Default(TReachVerdict);
  // 1. a chain is shown but one of its hops cannot be proved
  for var H in AShown do
  begin
    Result.Reason:= HopRefusal(H);
    if Result.Reason <> '' then
    begin
      Result.Evidence:= if H.Kind = rskClassRef then Site(H.HandPath, H.HandLine) else Site(H.SitePath, H.SiteLine);
      Exit;
    end;
  end;
  if Length(AShown) > 0 then
  begin
    // every hop is provable, so the root is what fails
    var Root:= ProveRoot(ARootClass);
    Result.Reason  := 'the root form is not proved: ' + Root.Reason;
    Result.Evidence:= Root.Evidence;
    Exit;
  end;
  // 2. a launch site exists but no chain reaches it from the root
  if AHasBest then
  begin
    Result.Reason:= HopRefusal(ABest);
    if Result.Reason <> '' then
    begin
      Result.Evidence:= if ABest.Kind = rskClassRef then Site(ABest.HandPath, ABest.HandLine) else Site(ABest.SitePath, ABest.SiteLine);
      Exit;
    end;
    Result.Reason  := 'launched by ' + ABest.OpenedBy + ' at ' + Site(ABest.SitePath, ABest.SiteLine) + ' but no launch chain from ' +
      (if ARootClass <> '' then ARootClass else 'a root form') + ' reaches ' + ABest.Handler;
    Result.Evidence:= Site(ABest.SitePath, ABest.SiteLine);
    Exit;
  end;
  // 3. nothing launches it
  if APopupNote <> '' then
  begin
    Result.Reason:= 'declared a popup in drag-lint-project.json (' + APopupNote + '); declared, not proved';
    Exit;
  end;
  if AValueRef <> '' then
  begin
    Result.Reason  := 'class referenced as a value at ' + AValueRef + ' (class variable, registry or an unresolved hand-over) -- ' +
      'polymorphic launch; the index holds no fact that ties that value to a Create';
    Result.Evidence:= AValueRef;
    Exit;
  end;
  var Ix:= CreateFormIndex(AFormClass);
  if Ix >= 0 then
  begin
    Result.Reason  := 'auto-created by Application.CreateForm at ' + FDprName + ':' + IntToStr(FCreated[Ix].Line) + ' but never shown on a traced path';
    Result.Evidence:= FDprName + ':' + IntToStr(FCreated[Ix].Line);
    Exit;
  end;
  Result.Reason:= 'no launch site: the class is never created or shown in indexed code';
end;

procedure TFormsReach.Tally(const AFormName, AUnitName: string; const AVerdict: TReachVerdict);
begin
  if AVerdict.Proved then
  begin
    Inc(FProved);
    Exit;
  end;
  Inc(FUnproved);
  FList.Append(CsvCell(AFormName)).Append(',').Append(CsvCell(AUnitName)).Append(',')
    .Append(CsvCell(AVerdict.Reason)).Append(',').Append(CsvCell(AVerdict.Evidence)).Append(#13#10);
end;

class function TFormsReach.Cells(const AVerdict: TReachVerdict): string;
begin
  Result:= CsvCell(if AVerdict.Proved then REACH_PROVED else REACH_UNPROVED) + ',' + CsvCell(AVerdict.Path) + ',' + CsvCell(AVerdict.Reason);
end;

function TFormsReach.Summary: TFormsReachResult;
begin
  Result.Proved     := FProved;
  Result.Unproved   := FUnproved;
  Result.UnprovedCsv:= FList.ToString;
end;

end.
