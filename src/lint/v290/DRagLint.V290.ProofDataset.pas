unit DRagLint.V290.ProofDataset;

{ dataset-loop-without-disablecontrols: `while not Q.Eof do .. Q.Next` in the unit of a form whose own form file shows Q in a grid or an
  edit control. Each Next moves the row of the grid and draws it.

  PROOF. The dataset is a component of the form; a data source of the same form file names it as DataSet; a visible data-aware control of the
  same form file names that data source. A dataset of another form or data module is left out: which of its data sources is on the screen is
  not known here.

  SILENT when the routine, a routine it calls or a routine that calls it switches the controls off (DisableControls, BeginUpdate), when it takes
  the dataset off its data source, and in OnCreate and constructors, where nothing is on the screen yet. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V270.CallPaths
  ;

const
  /// <summary>Rule id: a loop walks a dataset that a grid shows.</summary>
  RULE_DATASET_LOOP = 'dataset-loop-without-disablecontrols';

/// <summary>Finds loops over a dataset that a control of the same form shows.</summary>
/// <param name="APaths">The call graph of the project.</param>
/// <returns>One finding per loop, on its first line.</returns>
function DatasetLoopsOnScreen(APaths: TCallPaths): TArray<TLintFinding>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Generics.Collections
  , TreeSitter
  , DRagLint.V151.CMP.Support
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  SEP = '|';
  WORD_EOF  = 'Eof';
  WORD_NEXT = 'Next';
  LOOPS: array[0..1] of string = ('while', 'repeat');
  SWITCHES_OFF: array[0..3] of string = ('DisableControls', 'BeginUpdate', 'LockWindowUpdate', 'DisableConstraints');
  VISIBLE_CLASSES: array[0..10] of string = ('Grid', 'DBEdit', 'DBText', 'DBMemo', 'Navigator', 'DBCheck', 'DBCombo', 'DBLookup', 'DBLabel', 'DBImage', 'DBRich');
  { form file, dataset, data source, control, class of the control; the first control of a dataset stands first }
  SQL_SHOWN =
    'SELECT f.path, p.value_text, o.name, g.name, g.class_name FROM dfm_properties p ' +
    'JOIN dfm_objects o ON o.file_id = p.file_id AND o.ordinal = p.object_ordinal AND o.class_name LIKE ''%DataSource'' ' +
    'JOIN dfm_properties q ON q.file_id = p.file_id AND q.name LIKE ''%DataSource'' AND LOWER(q.value_text) = LOWER(o.name) ' +
    'JOIN dfm_objects g ON g.file_id = q.file_id AND g.ordinal = q.object_ordinal JOIN files f ON f.id = p.file_id ' +
    'WHERE p.name = ''DataSet'' AND p.value_text NOT LIKE ''%.%'' AND q.name NOT LIKE ''%Lookup%'' AND q.name NOT LIKE ''%ListSource%'' ' +
    'ORDER BY f.path, g.start_line';
  SQL_CREATE = 'SELECT f.path, p.value_text FROM dfm_properties p JOIN files f ON f.id = p.file_id WHERE p.name = ''OnCreate''';
  SQL_CONSTRUCTORS = 'SELECT id FROM symbols WHERE kind = ''constructor'' AND impl_start_line > 0';
  MSG = '%0:s walks %1:s record by record while %2:s (%3:s) shows it: each Next moves the row on the screen and draws it. ' +
    'Call %1:s.DisableControls before the loop and EnableControls in a finally';

type
  TShown = record
    DataSource, Control, ControlClass: string;
  end;

  TDatasetLoopRun = class
  strict private
    FPaths: TCallPaths;
    FShown: TDictionary<string, TShown>;     { form file without extension | dataset, lower case }
    FCreators: TDictionary<string, Boolean>; { form file without extension | OnCreate handler; '|id' of a constructor }
    FFound: TList<TLintFinding>;
    FSuspects: TList<TPathRoutine>;          { the routine of each finding, same index }
    FQuiet: TDictionary<Int64, Boolean>;     { routines that switch the controls off }
    procedure Load;
    procedure ReadLoops(ARoutine: TPathRoutine);
    function IsWalked(const ASource: TBytes; const ALoop: TTSNode; out ADataset: string): Boolean;
    procedure DropGuarded;
  public
    constructor Create(APaths: TCallPaths);
    destructor Destroy; override;
    function Run: TArray<TLintFinding>;
  end;

function FormKey(const APath, AName: string): string;
begin
  Result:= LowerCase(ChangeFileExt(APath, '') + SEP + AName);
end;

constructor TDatasetLoopRun.Create(APaths: TCallPaths);
begin
  inherited Create;
  FPaths:= APaths;
  FShown:= TDictionary<string, TShown>.Create;
  FCreators:= TDictionary<string, Boolean>.Create;
  FFound:= TList<TLintFinding>.Create;
  FSuspects:= TList<TPathRoutine>.Create;
  FQuiet:= TDictionary<Int64, Boolean>.Create;
end;

destructor TDatasetLoopRun.Destroy;
begin
  FQuiet.Free;
  FSuspects.Free;
  FFound.Free;
  FCreators.Free;
  FShown.Free;
  inherited Destroy;
end;

procedure TDatasetLoopRun.Load;
begin
  PathQuery(FPaths.Ctx, SQL_SHOWN,
    procedure(ARow: TArray<string>)
    begin
      for var LClass: string in VISIBLE_CLASSES do
        if ContainsText(ARow[4], LClass) then
        begin
          var LShown: TShown;
          LShown.DataSource:= ARow[2];
          LShown.Control:= ARow[3];
          LShown.ControlClass:= ARow[4];
          FShown.TryAdd(FormKey(ARow[0], ARow[1]), LShown);
          Exit;
        end;
    end);
  PathQuery(FPaths.Ctx, SQL_CREATE, procedure(ARow: TArray<string>) begin FCreators.AddOrSetValue(FormKey(ARow[0], ARow[1]), True); end);
  PathQuery(FPaths.Ctx, SQL_CONSTRUCTORS, procedure(ARow: TArray<string>) begin FCreators.AddOrSetValue(SEP + ARow[0], True); end);
end;

{ `<dataset>.<member>` for a component of this form; '' for every other expression. }
function DatasetOf(const ASource: TBytes; const ADot: TTSNode; const AMember: string): string;
begin
  if not SameText(CmpText(ASource, ADot.ChildByField(V210_F_RHS)), AMember) then Exit('');
  var LLeft: TTSNode:= ADot.ChildByField(V210_F_LHS);
  if (LLeft.NodeType = V210_DOT) and SameText(CmpText(ASource, LLeft.ChildByField(V210_F_LHS)), 'Self') then LLeft:= LLeft.ChildByField(V210_F_RHS);
  Result:= if LLeft.NodeType = V210_IDENT then CmpText(ASource, LLeft) else '';
end;

{ The first dataset whose AMember stands under ANode; AWanted '' = any. }
function FindMember(const ASource: TBytes; const ANode: TTSNode; const AMember, AWanted: string): string;
begin
  Result:= '';
  var LDots: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    V210Collect(ANode, V210_DOT, LDots);
    for var LDot: TTSNode in LDots do
    begin
      Result:= DatasetOf(ASource, LDot, AMember);
      if (Result <> '') and ((AWanted = '') or SameText(Result, AWanted)) then Exit;
    end;
    Result:= '';
  finally
    LDots.Free;
  end;
end;

{ The loop ends at the end of ADataset and steps through it. }
function TDatasetLoopRun.IsWalked(const ASource: TBytes; const ALoop: TTSNode; out ADataset: string): Boolean;  // dl:ok method-could-be-static -- REVIEWED 2026-12-25 W38: one question of this walk
begin
  ADataset:= FindMember(ASource, ALoop.ChildByField(V210_F_CONDITION), WORD_EOF, '');
  Result:= (ADataset <> '') and (FindMember(ASource, ALoop, WORD_NEXT, ADataset) <> '');
end;

procedure TDatasetLoopRun.ReadLoops(ARoutine: TPathRoutine);
var
  LShown: TShown;
  LDataset: string;
begin
  var LBody: TTSNode:= FPaths.Body(ARoutine);
  if LBody.IsNull then Exit;
  var LSource: TBytes:= FPaths.SourceOf(ARoutine);
  var LLoops: TList<TTSNode>:= TList<TTSNode>.Create;
  try
    for var LKind: string in LOOPS do V210Collect(LBody, LKind, LLoops);
    if LLoops.Count = 0 then Exit;
    var LText: string:= LowerCase(CmpText(LSource, LBody));
    for var LLoop: TTSNode in LLoops do
    begin
      if not IsWalked(LSource, LLoop, LDataset) or not FShown.TryGetValue(FormKey(ARoutine.Path, LDataset), LShown) or FPaths.IsDead(ARoutine, LLoop) then Continue;
      if LText.Contains(LowerCase(LShown.DataSource) + '.dataset') or LText.Contains(LowerCase(LShown.DataSource) + '.enabled') then Continue;
      var LFinding: TLintFinding:= Default(TLintFinding);
      LFinding.RuleId:= RULE_DATASET_LOOP;
      LFinding.Severity:= V210_HINT;
      LFinding.FilePath:= ARoutine.Path;
      LFinding.StartLine:= Integer(LLoop.StartPoint.Row) + 1;
      LFinding.EndLine:= LFinding.StartLine;
      LFinding.StartCol:= Integer(LLoop.StartPoint.Column) + 1;
      LFinding.EndCol:= LFinding.StartCol + Length(LLoop.NodeType);
      LFinding.SymbolName:= ARoutine.Name;
      LFinding.Message:= Format(MSG, [ARoutine.ShortName, LDataset, LShown.Control, LShown.ControlClass]);
      FFound.Add(LFinding);
      FSuspects.Add(ARoutine);
    end;
  finally
    LLoops.Free;
  end;
end;

{ Drops the loops whose routine, or a routine one call away from it, switches the controls off. }
procedure TDatasetLoopRun.DropGuarded;
begin
  if FFound.Count = 0 then Exit;
  var LWanted: TDictionary<Int64, Boolean>:= TDictionary<Int64, Boolean>.Create;  { routines with a guarded caller or callee }
  try
    var LAll: TArray<TPathRoutine>:= FPaths.Routines;
    for var LRoutine: TPathRoutine in LAll do
      for var LCall: TPathCall in LRoutine.Calls do
        if MatchText(LCall.Name, SWITCHES_OFF) then FQuiet.AddOrSetValue(LRoutine.Id, True);
    for var LRoutine: TPathRoutine in LAll do
      for var LCall: TPathCall in LRoutine.Calls do
      begin
        if LCall.TargetId = 0 then Continue;
        if FQuiet.ContainsKey(LRoutine.Id) then LWanted.AddOrSetValue(LCall.TargetId, True);
        if FQuiet.ContainsKey(LCall.TargetId) then LWanted.AddOrSetValue(LRoutine.Id, True);
      end;
    for var I: Integer:= FFound.Count - 1 downto 0 do
      if FQuiet.ContainsKey(FSuspects[I].Id) or LWanted.ContainsKey(FSuspects[I].Id) then
      begin
        FFound.Delete(I);
        FSuspects.Delete(I);
      end;
  finally
    LWanted.Free;
  end;
end;

function TDatasetLoopRun.Run: TArray<TLintFinding>;
begin
  Load;
  if FShown.Count > 0 then
    for var LRoutine: TPathRoutine in FPaths.Routines do
    begin
      var LName: string:= LRoutine.Name.Substring(LRoutine.Name.LastIndexOf('.') + 1);
      if not (FCreators.ContainsKey(FormKey(LRoutine.Path, LName)) or FCreators.ContainsKey(SEP + IntToStr(LRoutine.Id))) then ReadLoops(LRoutine);
    end;
  DropGuarded;
  Result:= FFound.ToArray;
end;

function DatasetLoopsOnScreen(APaths: TCallPaths): TArray<TLintFinding>;
begin
  var LRun: TDatasetLoopRun:= TDatasetLoopRun.Create(APaths);
  try
    Result:= LRun.Run;
  finally
    LRun.Free;
  end;
end;

end.
