unit DRagLint.Refactor.ColourRepairApply;

{ drag-lint 2.11, lane STYLE311: writes the plan of `form-colours` into form files and units, proves what was written, and takes the last
  run back. Only the planned values change: a binary form stays binary, a unit keeps its encoding and line ends. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.Refactor.ColourRepair;

type
  /// <summary>A file that cannot be written, or a run that cannot be taken back; the message names the file and the reason.</summary>
  EColourWrite = class(Exception);

/// <summary>The new content of every file that changes.</summary>
/// <param name="pItems">The plan, sorted by file.</param>
/// <returns>One entry per file with a change. The files are read and nothing is written.</returns>
/// <exception cref="EColourWrite">A file does not have the old values any more, or Delphi could not read the new form.</exception>
function ColourOutputs(const pItems: TArray<TColourItem>): TArray<TDfmwOutput>;

/// <summary>Writes the files, all or none, reads them again and compares them with the plan.</summary>
/// <param name="pItems">The plan, sorted by file.</param>
/// <param name="pJournal">The file that remembers this run for UndoColours; an older one is replaced.</param>
/// <returns>The backup of each written file; nil when nothing changes.</returns>
/// <exception cref="EColourWrite">Nothing was written, or the files have their old bytes again.</exception>
/// <exception cref="EDfmWriteError">A file changed or is held by another program; nothing was written.</exception>
function ApplyColours(const pItems: TArray<TColourItem>; const pJournal: string): TArray<string>;

/// <summary>Gives the files of the last run their old bytes.</summary>
/// <param name="pJournal">The file ApplyColours wrote; it is removed afterwards.</param>
/// <returns>The files.</returns>
/// <exception cref="EColourWrite">There is no such run, a backup is missing, or a file was changed since. Nothing was written.</exception>
function UndoColours(const pJournal: string): TArray<string>;  // dl:ok doc-drift@e610 -- raised with Exception.RaiseOuterException, which the rule does not see

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  DRagLint.Core.Encoding,
  DRagLint.Refactor.DfmValueEdit,
  DRagLint.Refactor.FormProof,
  DRagLint.Refactor.UndoJournal;

const
  SCHEMA = 'form-colours-undo/1';
  LINE_FEED = #10;
  CARRIAGE_RETURN = #13;

type
  { the planned values of one file }
  TFilePlan = record
    Path: string;
    Items: TArray<TColourItem>;
    function IsCode: Boolean;
    function Edits: TArray<TDfmValueEdit>;
  end;

function TFilePlan.IsCode: Boolean;
begin
  Result:= SameText(ExtractFileExt(Path), '.pas');
end;

function TFilePlan.Edits: TArray<TDfmValueEdit>;
begin
  Result:= nil;
  for var Item in Items do
  begin
    var Edit:= Default(TDfmValueEdit);
    Edit.Line:= Item.Line;
    Edit.Prop:= Item.Prop;
    Edit.OldValue:= Item.OldValue;
    Edit.NewValue:= Item.NewValue;
    Edit.IsWord:= True;
    Result:= Result + [Edit];
  end;
end;

function PlansOf(const pItems: TArray<TColourItem>): TArray<TFilePlan>;
begin
  Result:= nil;
  for var Item in pItems do
  begin
    if not Item.Changes then
      Continue;
    if (Result = nil) or not SameText(Result[High(Result)].Path, Item.Path) then
    begin
      var One: TFilePlan;
      One.Path:= Item.Path;
      One.Items:= nil;
      Result:= Result + [One];
    end;
    Result[High(Result)].Items:= Result[High(Result)].Items + [Item];
  end;
end;

{ Where a word starts for the nth time, in characters from 1; 0 = not so often. pLine: the line it is in. }
function PlaceOf(const pText, pWord: string; pOrdinal: Integer; out pLine: Integer): Integer;
begin
  Result:= 0;
  pLine:= 1;
  for var I:= 1 to pOrdinal do
  begin
    Result:= Pos(pWord, pText, Result + 1);
    if Result = 0 then
      Exit;
  end;
  for var I:= 1 to Result - 1 do
    if (pText[I] = LINE_FEED) or ((pText[I] = CARRIAGE_RETURN) and (pText[I + 1] <> LINE_FEED)) then
      Inc(pLine);
end;

{ One byte or two bytes for a character of the words of the plan. In UTF-8 every byte counts as a character: the words are ASCII. }
function CharsOf(const pBytes: TBytes; out pEncoding: TEncoding): string;
begin
  pEncoding:= nil;
  if TEncoding.GetBufferEncoding(pBytes, pEncoding, TEncoding.ASCII) = 0 then
    pEncoding:= nil;
  if (pEncoding <> TEncoding.Unicode) and (pEncoding <> TEncoding.BigEndianUnicode) then
  begin
    pEncoding:= TEncoding.ASCII;
    SetLength(Result, Length(pBytes));
    for var I:= 0 to High(pBytes) do
      Result[I + 1]:= Char(pBytes[I]);
    Exit;
  end;
  Result:= pEncoding.GetString(pBytes);
end;

type
  TPatch = record
    At, Count: Integer;
    Bytes: TBytes;
  end;

{ A unit: the words of the plan, found by their number and checked by their line. }
function CodeOutput(const pPlan: TFilePlan): TDfmwOutput;
begin
  Result.FileName:= pPlan.Path;
  Result.OldBytes:= TSourceFile.ReadAllBytes(pPlan.Path);
  var Coding: TEncoding;
  var Text:= CharsOf(Result.OldBytes, Coding);
  var Size:= Coding.GetByteCount('x');
  var Patches: TArray<TPatch>:= nil;
  for var Item in pPlan.Items do
  begin
    var Line: Integer;
    var At:= PlaceOf(Text, Item.OldValue, Item.Ordinal, Line);
    if (At = 0) or (Line <> Item.Line) then
      raise EColourWrite.CreateFmt('%s: %s is not in line %d any more', [pPlan.Path, Item.OldValue, Item.Line]);
    var Patch: TPatch;
    Patch.At:= (At - 1) * Size;
    Patch.Count:= Length(Item.OldValue) * Size;
    Patch.Bytes:= Coding.GetBytes(Item.NewValue);
    Patches:= Patches + [Patch];
  end;
  TArray.Sort<TPatch>(Patches, TComparer<TPatch>.Construct(
    function(const pA, pB: TPatch): Integer
    begin
      Result:= pA.At - pB.At;
    end));
  Result.NewBytes:= nil;
  var From:= 0;
  for var Patch in Patches do
  begin
    Result.NewBytes:= Result.NewBytes + Copy(Result.OldBytes, From, Patch.At - From) + Patch.Bytes;
    From:= Patch.At + Patch.Count;
  end;
  Result.NewBytes:= Result.NewBytes + Copy(Result.OldBytes, From, MaxInt);
end;

function ColourOutputs(const pItems: TArray<TColourItem>): TArray<TDfmwOutput>;
begin
  Result:= nil;
  try
    for var Plan in PlansOf(pItems) do
      Result:= Result + [if Plan.IsCode then CodeOutput(Plan) else FormOutput(Plan.Path, Plan.Edits)];
  except
    on E: EFormProof do
      Exception.RaiseOuterException(EColourWrite.Create(E.Message));
  end;
end;

{ Reads what was written. }
procedure Prove(const pPlans: TArray<TFilePlan>; const pOutputs: TArray<TDfmwOutput>; const pBackups: TArray<string>);
begin
  for var I:= 0 to High(pPlans) do
  begin
    var Wrong:= if not pPlans[I].IsCode then FormDifference(pPlans[I].Path, pBackups[I], pPlans[I].Edits)
      else if TEqualityComparer<TBytes>.Default.Equals(TSourceFile.ReadAllBytes(pPlans[I].Path), pOutputs[I].NewBytes) then '' else 'other bytes than planned';
    if Wrong <> '' then
      raise EColourWrite.CreateFmt('%s was not written as planned: %s', [pPlans[I].Path, Wrong]);
  end;
end;

function ApplyColours(const pItems: TArray<TColourItem>; const pJournal: string): TArray<string>;
begin
  var Outputs:= ColourOutputs(pItems);
  if Outputs = nil then
    Exit(nil);
  Result:= WriteOutputs(Outputs);
  try
    Prove(PlansOf(pItems), Outputs, Result);
    WriteUndoJournal(pJournal, SCHEMA, Outputs, Result);
  except
    on E: Exception do
    begin
      WriteOutputs(ReversedOutputs(Outputs));
      Exception.RaiseOuterException(EColourWrite.Create(E.Message + '; the files have their old bytes again'));
    end;
  end;
end;

function UndoColours(const pJournal: string): TArray<string>;
begin
  try
    Result:= UndoFromJournal(pJournal, SCHEMA);
  except
    on E: EUndoJournal do
      Exception.RaiseOuterException(EColourWrite.Create(E.Message));
  end;
end;

end.
