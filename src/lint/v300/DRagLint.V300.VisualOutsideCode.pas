unit DRagLint.V300.VisualOutsideCode;

{ drag-lint 2.17: what the code of a project does to the places and sizes that a form file stores, as the rules dfm-control-outside-parent and dfm-control-cut-at-open
  need it. Every answer is a reason for silence: '' when the numbers of the form file count. }

interface

uses
  System.Generics.Collections,
  DRagLint.V300.VisualRun,
  DRagLint.Visual.Model,
  DRagLint.Visual.Stacks;

type
  /// <summary>Asks the index what code does to the controls of a form.</summary>
  /// <remarks>Reads the index once, when it is made. Not thread-safe.</remarks>
  TOutsideCode = class
  strict private
    FRun: TVisualRun; { not owned }
    { the unit in lower case, '|' and the component, '' for the form itself; True when code sets the size, False for the place only }
    FMoves: TDictionary<string, Boolean>;
    procedure LoadMoves;
    procedure AddMove(const pPath, pReceiver: string; pSize: Boolean);
    procedure AddName(const pKey: string; pSize: Boolean);
    function OtherSizeWhenOpen(const pForm: TVisualForm): string;
  public
    /// <summary>Reads the writes of places and sizes.</summary>
    /// <param name="pRun">The forms of the project; not owned, must live longer.</param>
    constructor Create(const pRun: TVisualRun);
    /// <summary>Frees what was read.</summary>
    destructor Destroy; override;
    /// <summary>Does code set the place or the size of the control?</summary>
    /// <param name="pForm">Its form.</param>
    /// <param name="pObj">The control, or the form itself.</param>
    /// <param name="pSizeOnly">True: only a write of the size counts.</param>
    /// <returns>True when a unit of the form, or another unit that names the form, does.</returns>
    function MovedInCode(const pForm: TVisualForm; const pObj: TVisualObject; pSizeOnly: Boolean): Boolean;
    /// <summary>Does code do anything to the control that can change what is seen of it?</summary>
    /// <param name="pForm">Its form.</param>
    /// <param name="pObj">The control.</param>
    /// <returns>True for a new place, size, text, font, or a control that is handed to other code.</returns>
    function Changed(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
    /// <summary>Can code make the parent larger, by its own size or by that of a control it follows?</summary>
    /// <param name="pForm">Its form.</param>
    /// <param name="pParent">The parent.</param>
    /// <param name="pWide">The axis: True for the width.</param>
    /// <returns>The reason, or ''.</returns>
    function SizedByCode(const pForm: TVisualForm; const pParent: TVisualObject; pWide: Boolean): string;
    /// <summary>Can code put the control elsewhere? A new text or font counts only for a control that is as large as its text.</summary>
    /// <param name="pForm">Its form.</param>
    /// <param name="pObj">The control.</param>
    /// <returns>The reason, or ''.</returns>
    function PlacedByCode(const pForm: TVisualForm; const pObj: TVisualObject): string;
    /// <summary>Does code change the room a stack needs?</summary>
    /// <param name="pForm">Its form.</param>
    /// <param name="pStack">The stack.</param>
    /// <returns>The reason with the name of the member, or ''.</returns>
    function ChangedStack(const pForm: TVisualForm; const pStack: TVisualStack): string;
    /// <summary>Why it cannot be said that the parent has as much room as in the form file.</summary>
    /// <param name="pForm">Its form.</param>
    /// <param name="pParent">The parent.</param>
    /// <param name="pWide">The axis: True for the width.</param>
    /// <returns>The reason, or ''.</returns>
    function NotSure(const pForm: TVisualForm; const pParent: TVisualObject; pWide: Boolean): string;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DRagLint.V270.Support;

const
  UNIT_EXTENSION = '.pas';
  SELF_NAME = 'self';
  { with these Windows chooses the size of the window }
  SIZE_BY_WINDOWS: array[0..1] of string = ('poDefault', 'poDefaultSizeOnly');
  { what code can do to a member of a stack, so that the stack needs another room }
  STACK_CHANGES = [ccSize, ccPlace, ccShown, ccHanded, ccWith];
  { what code can do to a parent, so that it has another room; its text, colour and Visible are no reason }
  ROOM_CHANGES = [ccSize, ccHanded, ccWith];
  { what code can do to a control, so that it ends elsewhere }
  PLACE_CHANGES = [ccSize, ccPlace, ccHanded, ccWith];
  { the third column: 1 when the size changes, 0 when only the place does }
  SQL_MOVES = 'SELECT f.path, COALESCE(r.receiver_text, ''''), LOWER(r.name_text) NOT IN (''left'', ''top'', ''parent'') FROM refs r ' +
    'JOIN files f ON f.id = r.file_id WHERE ' +
    '((r.kind = ''write'' OR r.access_mode = ''write'') AND LOWER(r.name_text) IN (''left'', ''top'', ''width'', ''height'', ''clientwidth'', ' +
    '''clientheight'', ''boundsrect'', ''align'', ''anchors'', ''autosize'', ''parent'', ''windowstate'', ''borderstyle'')) ' +
    'OR LOWER(r.name_text) IN (''setbounds'', ''scaleby'', ''changescale'')';

constructor TOutsideCode.Create(const pRun: TVisualRun);
begin
  inherited Create;
  FMoves:= TDictionary<string, Boolean>.Create;
  FRun:= pRun;
  LoadMoves;
end;

destructor TOutsideCode.Destroy;
begin
  FMoves.Free;
  inherited;
end;
procedure TOutsideCode.LoadMoves;
begin
  var Index:= TIndexReader.Create(FRun.Project.Store);
  try
    if not Index.Ready then
      Exit;
    var Query:= Index.Open(SQL_MOVES, []);
    try
      while not Query.Eof do
      begin
        AddMove(LowerCase(Query.Fields[0].AsString), LowerCase(Query.Fields[1].AsString), Query.Fields[2].AsInteger <> 0);
        Query.Next;
      end;
    finally
      Query.Free;
    end;
  finally
    Index.Free;
  end;
end;

procedure TOutsideCode.AddName(const pKey: string; pSize: Boolean);
begin
  var Known: Boolean;
  if not FMoves.TryGetValue(pKey, Known) then
    Known:= False;
  FMoves.AddOrSetValue(pKey, Known or pSize);
end;

{ `Panel1.Width:= ..` moves panel1 of the form beside the unit; `Form2.Panel1.Width:= ..` moves a panel1 of any form. Without a receiver it is
  the form itself. }
procedure TOutsideCode.AddMove(const pPath, pReceiver: string; pSize: Boolean);
begin
  if pReceiver = '' then
  begin
    AddName(pPath + '|', pSize);
    Exit;
  end;
  var Before:= False;
  for var Part in pReceiver.Split(['.']) do
  begin
    var Name:= Part.Trim;
    if Name = SELF_NAME then
      Name:= '';
    AddName(pPath + '|' + Name, pSize);
    if Before then
      AddName('|' + Name, pSize);
    Before:= Name <> '';
  end;
end;

function TOutsideCode.MovedInCode(const pForm: TVisualForm; const pObj: TVisualObject; pSizeOnly: Boolean): Boolean;

  function Moves(const pKey: string): Boolean;
  begin
    var Size: Boolean;
    Result:= FMoves.TryGetValue(pKey, Size) and (Size or not pSizeOnly);
  end;

begin
  var Name:= LowerCase(pObj.ObjName);
  Result:= Moves(LowerCase(ChangeFileExt(pForm.Path, UNIT_EXTENSION)) + '|' + Name) or (Name <> '') and Moves('|' + Name) or
    (pObj.Parent = nil) and Moves(LowerCase(ChangeFileExt(pForm.Path, UNIT_EXTENSION)) + '|');
  if not Result then
    for var Prop in pObj.Props do
      if Moves(LowerCase(ChangeFileExt(Prop.Path, UNIT_EXTENSION)) + '|' + (if pObj.Parent = nil then '' else Name)) then
        Exit(True);
end;

function TOutsideCode.Changed(const pForm: TVisualForm; const pObj: TVisualObject): Boolean;
begin
  Result:= FRun.ChangedInCode(pForm, pObj) or MovedInCode(pForm, pObj, False);
end;

{ Does the size of the parent follow that of the control around it? }
function Follows(const pObj: TVisualObject; pWide: Boolean): Boolean;
begin
  if SameText(pObj.Align, 'alNone') then
    Result:= if pWide then [anLeft, anRight] <= pObj.Anchors else [anTop, anBottom] <= pObj.Anchors
  else
    Result:= if pWide then not MatchText(pObj.Align, ['alLeft', 'alRight']) else not MatchText(pObj.Align, ['alTop', 'alBottom']);
end;

{ Can code make the parent larger, by its own size or by that of a control it follows? '' or the reason. }
function TOutsideCode.SizedByCode(const pForm: TVisualForm; const pParent: TVisualObject; pWide: Boolean): string;
begin
  Result:= '';
  if pParent.Parent <> nil then
    Result:= TVisualRun.InWords(FRun.ChangesInCode(pForm, pParent, ROOM_CHANGES));
  if Result <> '' then
    Exit(Result + ' (' + pParent.ObjName + ')');
  var Up:= pParent;
  while Up <> nil do
  begin
    if MovedInCode(pForm, Up, True) then
      Exit(if Up.Parent = nil then 'code sets the size of the form' else 'code sets the size of ' + Up.ObjName);
    Up:= if Follows(Up, pWide) then Up.Parent else nil;
  end;
end;

{ Can code put the control elsewhere? A new text or font changes only what is as large as its text. '' or the reason. }
function TOutsideCode.PlacedByCode(const pForm: TVisualForm; const pObj: TVisualObject): string;
begin
  var Wanted: TCodeChanges:= PLACE_CHANGES;
  if pObj.Facts.Role in [vrLabel, vrStaticText, vrDataText, vrCheck, vrGraphic, vrUnknown] then
    Wanted:= Wanted + [ccText, ccFont];
  Result:= TVisualRun.InWords(FRun.ChangesInCode(pForm, pObj, Wanted));
  if (Result = '') and MovedInCode(pForm, pObj, False) then
    Result:= 'code moves it';
end;

{ Why the window opens with another size than that of the file; '' when it opens as stored. }
function TOutsideCode.OtherSizeWhenOpen(const pForm: TVisualForm): string;
begin
  var Root:= pForm.Root;
  if pForm.RootKind = rkNotKnown then
    Result:= Format('it is not known whether %s is a form or a frame: no unit of the index declares it', [Root.ClsName])
  else if pForm.RootKind <> rkForm then
    Result:= 'the form around the frame gives it its size'
  else if not MatchText(Root.Text('WindowState'), ['', 'wsNormal']) then
    Result:= 'the window opens with ' + Root.Text('WindowState')
  else if MatchText(Root.Text('Position'), SIZE_BY_WINDOWS) then
    Result:= 'Windows chooses the size of the window'
  else if MovedInCode(pForm, Root, False) then
    Result:= 'code sets the size of the form or puts it into another control'
  else
    Result:= '';
end;

{ Does a container around it give it its size on one axis? '' or the reason. A splitter with two panes (TRzSplitter) does so on the axis it splits; on the other one
  each pane is as large as the splitter. }
function SizedAround(const pObj: TVisualObject; pWide: Boolean): string;
begin
  var Up:= pObj;
  while Up.Parent <> nil do
  begin
    var Around:= Up.Parent;
    if Around.Facts.Role = vrLayout then
    begin
      if not ContainsText(Around.ClsName, 'Splitter') or (SameText(Around.Text('Orientation'), 'orVertical') <> pWide) then
        Exit(Around.ClsName + ' gives ' + Up.ObjName + ' its size');
    end
    else if not Follows(Up, pWide) then
      Exit('');
    Up:= Around;
  end;
  Result:= '';
end;
{ What code does to a member; '' when it does nothing to the room of the stack. }
function TOutsideCode.ChangedStack(const pForm: TVisualForm; const pStack: TVisualStack): string;
begin
  Result:= '';
  for var Member in pStack.Members do
  begin
    Result:= TVisualRun.InWords(FRun.ChangesInCode(pForm, Member.Obj, STACK_CHANGES));
    if (Result = '') and MovedInCode(pForm, Member.Obj, False) then
      Result:= 'code moves it';
    if Result <> '' then
      Exit(Format('of the stack it is in %s: %s', [Member.Obj.ObjName, Result]));
  end;
end;

function TOutsideCode.NotSure(const pForm: TVisualForm; const pParent: TVisualObject; pWide: Boolean): string;
begin
  var Grows:= if pWide then pParent.GrowsWide else pParent.GrowsHigh;
  Result:= SizedByCode(pForm, pParent, pWide);
  if (Result = '') and (Grows <> vaNo) then
    Result:= OtherSizeWhenOpen(pForm);
  if (Result = '') and (Grows = vaNotKnown) then
    Result:= SizedAround(pParent, pWide);
end;

end.
