unit DRagLint.Refactor.RemoveContainerWrite;

{ drag-lint 2.14 (2.15: Align, Anchors): makes the new form file and the new unit from a plan of DRagLint.Refactor.RemoveContainer, proves them, writes both or none, and takes
  the last run back. Bytes that are not part of the plan stay as they are: line ends, code page and layout. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.Refactor.CompileGate,
  DRagLint.Refactor.RemoveContainer;

type
  /// <summary>The files cannot be made or written as planned, or a run cannot be taken back. The message names the file and the reason.</summary>
  EContainerWrite = class(Exception);

/// <summary>The new form file and the new unit.</summary>
/// <param name="pPlan">A plan without obstacles.</param>
/// <returns>The form file, then the unit. Nothing is written.</returns>
/// <exception cref="EContainerWrite">A line holds more than one object or property, or the new form is not what the plan says.</exception>
function ContainerOutputs(const pPlan: TContainerPlan): TArray<TDfmwOutput>;

/// <summary>Writes both files or none, without a build.</summary>
/// <param name="pOutputs">The answer of ContainerOutputs.</param>
/// <param name="pJournal">The file that remembers this run for UndoContainer; an older one is replaced.</param>
/// <returns>The backup of each file.</returns>
/// <exception cref="EContainerWrite">The files have their old bytes again.</exception>
/// <exception cref="EDfmWriteError">A file changed or is held by another program; nothing was written.</exception>
function WriteContainer(const pOutputs: TArray<TDfmwOutput>; const pJournal: string): TArray<string>;

/// <summary>Writes both files through the compile gate: the project must build before and after, else the old bytes come back.</summary>
/// <param name="pOutputs">The answer of ContainerOutputs.</param>
/// <param name="pRequest">Project, platform and the other settings of the gate; its files are filled here.</param>
/// <param name="pJournal">As for WriteContainer.</param>
/// <param name="pGate">What the gate did.</param>
/// <returns>The backup of each file; nil when the gate refused, see pGate.</returns>
/// <exception cref="EContainerWrite">The files are not as planned after the build; they have their old bytes again.</exception>
function WriteContainerGated(const pOutputs: TArray<TDfmwOutput>; pRequest: TGateRequest; const pJournal: string; out pGate: TGateOutcome): TArray<string>;

/// <summary>Gives the files of the last run their old bytes.</summary>
/// <param name="pJournal">The file of that run; it is removed afterwards.</param>
/// <returns>The files.</returns>
/// <exception cref="EContainerWrite">There is no such run, a backup is missing, or a file was changed since. Nothing was written.</exception>
function UndoContainer(const pJournal: string): TArray<string>;  // dl:ok doc-drift@6a6f -- raised with Exception.RaiseOuterException, which the rule does not see

implementation

uses
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.StrUtils,
  DRagLint.Core.Encoding,
  DRagLint.Refactor.UndoJournal;

const
  SCHEMA = 'form-remove-container-undo/1';
  LINE_FEED = 10;
  BLANK = 32;
  CARRIAGE_RETURN = 13;
  { where a new property goes: before the first of them, which is where Delphi has it }
  AFTER_FONT: array[0..5] of string = ('ParentFont', 'ParentShowHint', 'PopupMenu', 'ShowHint', 'TabOrder', 'Visible');
  { these new ones follow the place of the control }
  WITH_PLACE: array[0..2] of string = ('Align', 'Anchors', 'AutoSize');
  PLACE_LINES: array[0..3] of string = ('Left', 'Top', 'Width', 'Height');


type
  TByteEdit = record
    Pos, Len: Integer;
    Text: string;
  end;

  { the new bytes of one form file }
  TFormWriter = class
  strict private
    FPlan: TContainerPlan;
    FBytes: TBytes;
    FDoc: TDfmDocument;
    FEdits: TList<TByteEdit>;
    procedure Fail(pPos: Integer; const pWhy: string);
    procedure Add(pPos, pLen: Integer; const pText: string);
    function LineStart(pPos: Integer): Integer;
    function NextLine(pPos: Integer): Integer;
    procedure CheckStart(pFrom: Integer);
    procedure CheckLines(pFrom, pTo: Integer);
    function Find(const pName: string): Integer;
    function PropOf(pObject: Integer; const pName: string): Integer;
    procedure RemoveShell(pObject: Integer);
    function PlaceOfNew(const pItem: TDfmwObject; const pName: string): Integer;
    procedure Change(const pChange: TContainerChange; pStep: Integer);
    function Merged: TBytes;
  public
    constructor Create(const pPlan: TContainerPlan);
    destructor Destroy; override;
    function NewBytes: TBytes;
  end;

{ ---------- the form file ---------- }

constructor TFormWriter.Create(const pPlan: TContainerPlan);
begin
  inherited Create;
  FPlan:= pPlan;
  FBytes:= pPlan.FormBytes;
  FEdits:= TList<TByteEdit>.Create;
  FDoc:= TDfmDocument.Create(FBytes, pPlan.FormPath);
end;

destructor TFormWriter.Destroy;
begin
  FDoc.Free;
  FEdits.Free;
  inherited;
end;

procedure TFormWriter.Fail(pPos: Integer; const pWhy: string);
begin
  var Line:= 1;
  for var I:= 0 to pPos - 1 do
    if FBytes[I] = LINE_FEED then
      Inc(Line);
  raise EContainerWrite.CreateFmt('%s:%d: %s', [FPlan.FormPath, Line, pWhy]);
end;

procedure TFormWriter.Add(pPos, pLen: Integer; const pText: string);
begin
  var Edit: TByteEdit;
  Edit.Pos:= pPos;
  Edit.Len:= pLen;
  Edit.Text:= pText;
  FEdits.Add(Edit);
end;

function TFormWriter.LineStart(pPos: Integer): Integer;
begin
  Result:= pPos;
  while (Result > 0) and (FBytes[Result - 1] <> LINE_FEED) do
    Dec(Result);
end;

function TFormWriter.NextLine(pPos: Integer): Integer;
begin
  Result:= pPos;
  while (Result < Length(FBytes)) and (FBytes[Result] <> LINE_FEED) do
    Inc(Result);
  if Result < Length(FBytes) then
    Inc(Result);
end;

procedure TFormWriter.CheckStart(pFrom: Integer);
begin
  for var I:= LineStart(pFrom) to pFrom - 1 do
    if FBytes[I] > BLANK then
      Fail(pFrom, 'other text stands on this line');
end;

{ What goes from pFrom to pTo stands alone on its lines. }
procedure TFormWriter.CheckLines(pFrom, pTo: Integer);
begin
  CheckStart(pFrom);
  for var I:= pTo to NextLine(pTo) - 1 do
    if FBytes[I] > BLANK then
      Fail(pTo, 'other text stands on this line');
end;

function TFormWriter.Find(const pName: string): Integer;
begin
  for Result:= 1 to High(FDoc.Objects) do
    if SameText(FDoc.Objects[Result].Name, pName) and (FDoc.Objects[Result].Kind = 'object') then
      Exit;
  raise EContainerWrite.CreateFmt('%s: there is no %s', [FPlan.FormPath, pName]);
end;

function TFormWriter.PropOf(pObject: Integer; const pName: string): Integer;
begin
  for Result:= 0 to High(FDoc.Objects[pObject].Props) do
    if SameText(FDoc.Objects[pObject].Props[Result].Name, pName) then
      Exit;
  Result:= -1;
end;

{ Takes the first line, the properties and the last line of the container away and moves its controls to the left. }
procedure TFormWriter.RemoveShell(pObject: Integer);
begin
  var Item:= FDoc.Objects[pObject];
  var First:= -1;
  for var I:= High(FDoc.Objects) downto 0 do
    if FDoc.Objects[I].Parent = pObject then
      First:= I;
  if First < 0 then
  begin
    CheckLines(Item.Start, Item.Finish);
    Add(LineStart(Item.Start), NextLine(Item.Finish) - LineStart(Item.Start), '');
    Exit;
  end;
  var Child:= FDoc.Objects[First];
  for var I:= LineStart(Child.Start) to Child.Start - 1 do
    if FBytes[I] <> BLANK then
      Fail(Child.Start, 'the line does not start with blanks');
  CheckStart(Item.Start);
  CheckLines(Item.EndStart, Item.Finish);
  Add(LineStart(Item.Start), LineStart(Child.Start) - LineStart(Item.Start), '');
  Add(LineStart(Item.EndStart), NextLine(Item.Finish) - LineStart(Item.EndStart), '');
  var Step:= (Child.Start - LineStart(Child.Start)) - (Item.Start - LineStart(Item.Start));
  var Line:= LineStart(Child.Start);
  while (Step > 0) and (Line < LineStart(Item.EndStart)) do
  begin
    var Blanks:= 0;
    while (Blanks < Step) and (FBytes[Line + Blanks] = BLANK) do
      Inc(Blanks);
    { Delphi puts an empty line before a string that it cuts into parts }
    if (Blanks < Step) and (FBytes[Line + Blanks] > BLANK) then
      Fail(Line, 'the line starts further left than the control it belongs to');
    if Blanks > 0 then
      Add(Line, Blanks, '');
    Line:= NextLine(Line);
  end;
end;

{ Where the line of a new property starts. }
function TFormWriter.PlaceOfNew(const pItem: TDfmwObject; const pName: string): Integer;
begin
  Result:= -1;
  if MatchText(pName, WITH_PLACE) then
    for var Prop in pItem.Props do
      if MatchText(Prop.Name, PLACE_LINES) then
        Result:= NextLine(Prop.ValueEnd);
  if Result >= 0 then
    Exit;
  Result:= NextLine(pItem.Props[High(pItem.Props)].ValueEnd);
  for var Prop in pItem.Props do
    if MatchText(Prop.Name, AFTER_FONT) or StartsText('On', Prop.Name) then
      Exit(LineStart(Prop.Start));
end;

{ pStep = how far the line moves to the left, 0 for a control that is not in the container. }
procedure TFormWriter.Change(const pChange: TContainerChange; pStep: Integer);
begin
  var At:= Find(pChange.Control);
  var Item:= FDoc.Objects[At];
  var PropNo:= PropOf(At, pChange.Prop);
  if PropNo >= 0 then
  begin
    var Prop:= Item.Props[PropNo];
    if pChange.NewValue <> '' then
    begin
      Add(Prop.ValueStart, Prop.ValueEnd - Prop.ValueStart, pChange.NewValue);
      Exit;
    end;
    CheckLines(Prop.Start, Prop.ValueEnd);
    var From:= LineStart(Prop.Start);
    { the blanks in front go with the line }
    for var I:= FEdits.Count - 1 downto 0 do
      if (FEdits[I].Pos >= From) and (FEdits[I].Pos < Prop.ValueEnd) and (FEdits[I].Len > 0) then
        FEdits.Delete(I);
    Add(From, NextLine(Prop.ValueEnd) - From, '');
    Exit;
  end;
  if Item.Props = nil then
    Fail(Item.Start, 'the control has no properties');
  var Before:= PlaceOfNew(Item, pChange.Prop);
  CheckStart(Item.Props[0].Start);
  var Indent:= Item.Props[0].Start - LineStart(Item.Props[0].Start) - pStep;
  var LineEnd:= NextLine(Item.Props[0].Start);
  var Eol:= if (LineEnd > 1) and (FBytes[LineEnd - 2] = CARRIAGE_RETURN) then #13#10 else #10;
  Add(Before, 0, StringOfChar(' ', Indent) + pChange.Prop + ' = ' + pChange.NewValue + Eol);
end;

function TFormWriter.Merged: TBytes;
begin
  { an insertion stands before the removal of the blanks at the same place, and insertions keep their order }
  var Order:= TList<Integer>.Create;
  var Output:= TBytesStream.Create;
  try
    for var I:= 0 to FEdits.Count - 1 do
      Order.Add(I);
    Order.Sort(TComparer<Integer>.Construct(
      function(const pA, pB: Integer): Integer
      begin
        Result:= FEdits[pA].Pos - FEdits[pB].Pos;
        if Result = 0 then
          Result:= Ord(FEdits[pA].Len > 0) - Ord(FEdits[pB].Len > 0);
        if Result = 0 then
          Result:= pA - pB;
      end));
    var Done:= 0;
    for var I in Order do
    begin
      var Edit:= FEdits[I];
      if Edit.Pos < Done then
        Fail(Edit.Pos, 'two changes meet on this line');
      Output.WriteData(Copy(FBytes, Done, Edit.Pos - Done), Edit.Pos - Done);
      for var Sign in Edit.Text do
        Output.WriteData(Byte(Ord(Sign))); { one character per byte of the file }
      Done:= Edit.Pos + Edit.Len;
    end;
    Output.WriteData(Copy(FBytes, Done, Length(FBytes) - Done), Length(FBytes) - Done);
    Result:= Copy(Output.Bytes, 0, Output.Size);
  finally
    Output.Free;
    Order.Free;
  end;
end;

function TFormWriter.NewBytes: TBytes;
begin
  var Box:= Find(FPlan.Name);
  RemoveShell(Box);
  var Step:= 0;
  for var Item in FDoc.Objects do
    if (Item.Parent = Box) and (Step = 0) then
      Step:= (Item.Start - LineStart(Item.Start)) - (FDoc.Objects[Box].Start - LineStart(FDoc.Objects[Box].Start));
  for var Planned in FPlan.Changes do
    Change(Planned, if FDoc.Objects[Find(Planned.Control)].Parent = Box then Step else 0);
  Result:= Merged;
end;

{ ---------- the proof ---------- }

{ The value without its line breaks and the blanks around them. }
function ValueOf(const pBytes: TBytes; const pProp: TDfmwProp): string;
begin
  var Lines:= TSourcePage.ByteText(pBytes, pProp.ValueStart, pProp.ValueEnd - pProp.ValueStart).Split([#10]);
  for var I:= 0 to High(Lines) do
    Lines[I]:= Lines[I].Trim;
  Result:= string.Join(#10, Lines) + #10;
end;

{ All properties an object must have: name -> value. }
function Expected(const pPlan: TContainerPlan; const pObject: TDfmwObject; const pBytes: TBytes): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  for var Prop in pObject.Props do
    Result.AddOrSetValue(LowerCase(Prop.Name), ValueOf(pBytes, Prop));
  if pObject.Name = '' then
    Exit;
  for var Change in pPlan.Changes do
    if SameText(Change.Control, pObject.Name) then
      if Change.NewValue = '' then
        Result.Remove(LowerCase(Change.Prop))
      else
        Result.AddOrSetValue(LowerCase(Change.Prop), Change.NewValue + #10);
end;

{ The new form has every old object but the container, in the old order, each below the right parent and with the planned values. }
procedure Prove(const pPlan: TContainerPlan; const pNew: TBytes);

  procedure Fail(const pWhat: string);
  begin
    raise EContainerWrite.CreateFmt('%s: the new form is not as planned: %s', [pPlan.FormPath, pWhat]);
  end;

begin
  var After: TDfmDocument:= nil;
  var Before:= TDfmDocument.Create(pPlan.FormBytes, pPlan.FormPath);
  try
    After:= TDfmDocument.Create(pNew, pPlan.FormPath); { Delphi itself reads the text here }
    if Length(After.Objects) <> Length(Before.Objects) - 1 then
      Fail('the number of objects');
    var Box:= -1;
    for var I:= 1 to High(Before.Objects) do
      if (Box < 0) and SameText(Before.Objects[I].Name, pPlan.Name) and (Before.Objects[I].Kind = 'object') then
        Box:= I;
    var J:= 0;
    for var I:= 0 to High(Before.Objects) do
    begin
      if I = Box then
        Continue;
      var Old:= Before.Objects[I];
      var New:= After.Objects[J];
      Inc(J);
      if (Old.Kind <> New.Kind) or (Old.Name <> New.Name) or (Old.ObjClass <> New.ObjClass) then
        Fail(Old.Name);
      var Parent:= if Old.Parent = Box then Before.Objects[Box].Parent else Old.Parent;
      if Parent > Box then
        Dec(Parent);
      if New.Parent <> Parent then
        Fail('the parent of ' + Old.Name);
      var Wanted:= Expected(pPlan, Old, pPlan.FormBytes);
      try
        if Wanted.Count <> Length(New.Props) then
          Fail('the properties of ' + Old.Name);
        for var Prop in New.Props do
        begin
          var Value: string;
          if not Wanted.TryGetValue(LowerCase(Prop.Name), Value) or (Value <> ValueOf(pNew, Prop)) then
            Fail(Old.Name + '.' + Prop.Name);
        end;
      finally
        Wanted.Free;
      end;
    end;
  finally
    After.Free;
    Before.Free;
  end;
end;

function ContainerOutputs(const pPlan: TContainerPlan): TArray<TDfmwOutput>;
begin
  if not pPlan.CanGo then
    raise EContainerWrite.CreateFmt('%s: %s cannot be taken away', [pPlan.FormPath, pPlan.Name]);
  SetLength(Result, 2);
  try
    var Writer:= TFormWriter.Create(pPlan);
    try
      Result[0].FileName:= pPlan.FormPath;
      Result[0].OldBytes:= pPlan.FormBytes;
      Result[0].NewBytes:= Writer.NewBytes;
    finally
      Writer.Free;
    end;
    Prove(pPlan, Result[0].NewBytes);
    var Source:= TDfmUnitDocument.Create(pPlan.UnitBytes, pPlan.UnitPath);
    try
      Source.RemoveField(pPlan.FormClass, pPlan.Name);
      Result[1].FileName:= pPlan.UnitPath;
      Result[1].OldBytes:= pPlan.UnitBytes;
      Result[1].NewBytes:= Source.Output;
    finally
      Source.Free;
    end;
    if Length(Result[1].NewBytes) >= Length(Result[1].OldBytes) then
      raise EContainerWrite.CreateFmt('%s: the field %s was not found', [pPlan.UnitPath, pPlan.Name]);
  except
    on E: EDfmWriteError do
      Exception.RaiseOuterException(EContainerWrite.Create(E.Message));
  end;
end;

{ ---------- writing ---------- }

procedure CheckWritten(const pOutputs: TArray<TDfmwOutput>);
begin
  for var Output in pOutputs do
  begin
    var Now:= TSourceFile.ReadAllBytes(Output.FileName);
    if (Length(Now) <> Length(Output.NewBytes)) or not CompareMem(Pointer(Now), Pointer(Output.NewBytes), Length(Now)) then
      raise EContainerWrite.CreateFmt('%s was not written as planned', [Output.FileName]);
  end;
end;

function WriteContainer(const pOutputs: TArray<TDfmwOutput>; const pJournal: string): TArray<string>;
begin
  Result:= WriteOutputs(pOutputs);
  try
    CheckWritten(pOutputs);
    WriteUndoJournal(pJournal, SCHEMA, pOutputs, Result);
  except
    on E: Exception do
    begin
      WriteOutputs(ReversedOutputs(pOutputs));
      Exception.RaiseOuterException(EContainerWrite.Create(E.Message + '; the files have their old bytes again'));
    end;
  end;
end;

function WriteContainerGated(const pOutputs: TArray<TDfmwOutput>; pRequest: TGateRequest; const pJournal: string; out pGate: TGateOutcome): TArray<string>;
const
  ARROW = ' -> ';
begin
  Result:= nil;
  { the gate reads the old bytes itself: they must be the ones of the plan }
  for var Output in pOutputs do
  begin
    var Now:= TSourceFile.ReadAllBytes(Output.FileName);
    if (Length(Now) <> Length(Output.OldBytes)) or not CompareMem(Pointer(Now), Pointer(Output.OldBytes), Length(Now)) then
      raise EContainerWrite.CreateFmt('%s was changed in the meantime; nothing was written', [Output.FileName]);
    var Item: TGateFile;
    Item.Path:= Output.FileName;
    Item.Bytes:= Output.NewBytes;
    pRequest.Files:= pRequest.Files + [Item];
  end;
  pRequest.NoBackup:= False; { --undo needs them }
  pGate:= ApplyGated(pRequest);
  if not pGate.Applied then
    Exit;
  try
    CheckWritten(pOutputs);
    for var Output in pOutputs do
      for var Line in pGate.Tx.Backups do
        if StartsText(Output.FileName + ARROW, Line) then
          Result:= Result + [Line.Substring(Output.FileName.Length + ARROW.Length)];
    if Length(Result) <> Length(pOutputs) then
      raise EContainerWrite.Create('the gate did not name a backup for each file');
    WriteUndoJournal(pJournal, SCHEMA, pOutputs, Result);
  except
    on E: Exception do
    begin
      var Left:= RollBack(pGate.Tx);
      Exception.RaiseOuterException(EContainerWrite.Create(E.Message + (if Left = '' then '; the files have their old bytes again' else '; NOT restored: ' + Left)));
    end;
  end;
end;

function UndoContainer(const pJournal: string): TArray<string>;
begin
  try
    Result:= UndoFromJournal(pJournal, SCHEMA);
  except
    on E: EUndoJournal do
      Exception.RaiseOuterException(EContainerWrite.Create(E.Message));
  end;
end;

end.
