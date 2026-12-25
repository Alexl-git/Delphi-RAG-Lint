unit DRagLint.V270.UiStarts;

{ 2.8 -- where code of a project starts to run on the main thread because of an event of a form or frame. Shared by
  ui-handler-reaches-blocking-wait and main-thread-deadlock. Events of components that call their handlers on a thread of
  their own (Indy servers and the like) are left out. }

interface

uses
  System.Generics.Collections
  , DRagLint.V270.CallPaths
  ;

type
  /// <summary>Lists the event handlers of the forms and frames of a project.</summary>
  /// <remarks>Not thread-safe. Reads the index in Create and in Handlers, never writes it.</remarks>
  TUiStarts = class
  strict private type
    TAncestor = record
      Name: string;
      Id: Int64;
    end;
  strict private
    FPaths: TCallPaths;
    FAncestors: TDictionary<Int64, TArray<TAncestor>>;
  public
    /// <summary>Reads the ancestors of the classes.</summary>
    /// <param name="APaths">The project's calls; must outlive this object.</param>
    constructor Create(APaths: TCallPaths);
    destructor Destroy; override;
    /// <summary>Whether a class is a form or a frame.</summary>
    /// <param name="AId">Symbol id of the class.</param>
    /// <returns>Where the chain leaves the project, the ancestor's name decides (TForm, TdxRibbonForm).</returns>
    function IsWindowClass(AId: Int64): Boolean;
    /// <summary>The event handlers with a body that belong to a form or frame.</summary>
    /// <param name="AWithClosing">True to list the handlers of OnClose and OnDestroy as well.</param>
    /// <returns>Routine id to the first event it handles, e.g. `btnGo.OnClick`. The caller frees it.</returns>
    function Handlers(AWithClosing: Boolean): TDictionary<Int64, string>;
  end;

implementation

uses
  System.SysUtils
  , System.StrUtils
  ;

const
  EVENT_IN_CODE = 'event';
  { events set in code: the class of the sender is not known there, so only names that belong to the window }
  WINDOW_EVENTS: array[0..28] of string = ('onclick', 'ondblclick', 'onchange', 'onshow', 'onhide', 'oncreate', 'onactivate',
    'ondeactivate', 'onclosequery', 'onkeydown', 'onkeyup', 'onkeypress', 'onmousedown', 'onmouseup',
    'onmousemove', 'onmouseenter', 'onmouseleave', 'onenter', 'onexit', 'onresize', 'onpaint', 'ontimer', 'onselect',
    'onpopup', 'oneditvaluechanged', 'onvalidate', 'onbuttonclick', 'ondragdrop', 'onscroll');
  CLOSING_EVENTS: array[0..1] of string = ('onclose', 'ondestroy');
  { classes that call their handlers on their own thread }
  THREAD_SENDERS: array[0..3] of string = ('server', 'thread', 'worker', 'service');
  WINDOW_CLASSES: array[0..3] of string = ('TCustomForm', 'TCommonCustomForm', 'TCustomFrame', 'TFrame');

  SQL_HANDLERS =
    'SELECT e.target_symbol_id, e.kind, e.via_text, COALESCE((SELECT o.class_name FROM dfm_objects o ' +
    'WHERE o.file_id = e.bind_file_id AND o.name = substr(e.via_text, 1, instr(e.via_text, ''.'') - 1) LIMIT 1), '''') ' +
    'FROM indirect_edges e WHERE e.kind IN (''event'', ''dfm-event'') AND e.confidence = ''resolved'' ORDER BY e.id';
  SQL_ANCESTORS =
    'SELECT symbol_id, ancestor_name, COALESCE(ancestor_symbol_id, 0) FROM type_ancestors WHERE COALESCE(ancestor_kind, '''') <> ''interface''';

constructor TUiStarts.Create(APaths: TCallPaths);
begin
  inherited Create;
  FPaths:= APaths;
  FAncestors:= TDictionary<Int64, TArray<TAncestor>>.Create;
  PathQuery(FPaths.Ctx, SQL_ANCESTORS,
    procedure(ARow: TArray<string>)
    var
      LList: TArray<TAncestor>;
      LAncestor: TAncestor;
    begin
      LAncestor.Name:= ARow[1];
      LAncestor.Id:= StrToInt64(ARow[2]);
      if not FAncestors.TryGetValue(StrToInt64(ARow[0]), LList) then LList:= nil;
      FAncestors.AddOrSetValue(StrToInt64(ARow[0]), LList + [LAncestor]);
    end);
end;

destructor TUiStarts.Destroy;
begin
  FAncestors.Free;
  inherited Destroy;
end;

function TUiStarts.IsWindowClass(AId: Int64): Boolean;
var
  LList: TArray<TAncestor>;
begin
  Result:= False;
  if not FAncestors.TryGetValue(AId, LList) then Exit;
  for var LAncestor: TAncestor in LList do
  begin
    if MatchText(LAncestor.Name, WINDOW_CLASSES) then Exit(True);
    if (LAncestor.Id = 0) and StartsText('T', LAncestor.Name) and
      (EndsText('Form', LAncestor.Name) or EndsText('Frame', LAncestor.Name)) then Exit(True);
    if (LAncestor.Id <> 0) and (LAncestor.Id <> AId) and IsWindowClass(LAncestor.Id) then Exit(True);
  end;
end;

function TUiStarts.Handlers(AWithClosing: Boolean): TDictionary<Int64, string>;
var
  LFound: TDictionary<Int64, string>;
begin
  LFound:= TDictionary<Int64, string>.Create;
  PathQuery(FPaths.Ctx, SQL_HANDLERS,
    procedure(ARow: TArray<string>)
    var
      LRoutine: TPathRoutine;
    begin
      var LId: Int64:= StrToInt64(ARow[0]);
      if LFound.ContainsKey(LId) or not FPaths.Find(LId, LRoutine) or not IsWindowClass(LRoutine.OwnerId) then Exit;
      var LEvent: string:= LowerCase(Copy(ARow[2], LastDelimiter('.', ARow[2]) + 1, MaxInt));
      var LIsClosing: Boolean:= MatchStr(LEvent, CLOSING_EVENTS);
      if LIsClosing and not AWithClosing then Exit;
      if (ARow[1] = EVENT_IN_CODE) and not LIsClosing and not MatchStr(LEvent, WINDOW_EVENTS) then Exit;
      for var LWord: string in THREAD_SENDERS do
        if ContainsText(ARow[3], LWord) then Exit;
      LFound.Add(LId, ARow[2]);
    end);
  Result:= LFound;
end;

end.
