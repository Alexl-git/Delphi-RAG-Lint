unit DRagLint.Refactor.FormRealignApply;

{ drag-lint 2.10 -- Form Check, lane FORM-V14: writes the plan of `form-realign` into the form files, proves what was written, and takes
  the last run back. Only the planned numbers change: text stays text and binary stays binary, see DRagLint.Refactor.DfmValueEdit. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.DfmWrite, // the output record and the all-or-nothing writer
  DRagLint.Refactor.FormRealign;

type
  /// <summary>A form that cannot be written, or a run that cannot be taken back; the message names the file and the reason.</summary>
  ERealignWrite = class(Exception);

/// <summary>The new content of every form that changes.</summary>
/// <param name="pPlans">The plans.</param>
/// <returns>One entry per form with a change: the bytes ApplyRealign would write. The files are read and nothing is written.</returns>
/// <exception cref="ERealignWrite">A file does not have the old values any more, or Delphi could not read the new form.</exception>
function RealignOutputs(const pPlans: TArray<TRealignPlan>): TArray<TDfmwOutput>;

/// <summary>Writes the forms, all or none, reads them again and compares every value with the plan.</summary>
/// <param name="pPlans">The plans.</param>
/// <param name="pJournal">The file that remembers this run for UndoRealign; an older one is replaced.</param>
/// <returns>The backup of each written file.</returns>
/// <exception cref="ERealignWrite">Nothing was written, or the files have their old bytes again.</exception>
/// <exception cref="EDfmWriteError">A file changed or is held by another program; nothing was written.</exception>
function ApplyRealign(const pPlans: TArray<TRealignPlan>; const pJournal: string): TArray<string>;

/// <summary>Gives the files of the last run their old bytes.</summary>
/// <param name="pJournal">The file ApplyRealign wrote; it is removed afterwards.</param>
/// <returns>The files.</returns>
/// <exception cref="ERealignWrite">There is no such run, a backup is missing, or a file was changed since. Nothing was written.</exception>
function UndoRealign(const pJournal: string): TArray<string>;

implementation

uses
  DRagLint.Refactor.DfmValueEdit,
  DRagLint.Refactor.FormProof,
  DRagLint.Refactor.UndoJournal;

const
  SCHEMA = 'form-realign-undo/1';
  PROP_SCALED = 'Scaled';

function EditsOf(const pPlan: TRealignPlan): TArray<TDfmValueEdit>;
begin
  Result:= nil;
  for var Change in pPlan.Changes do
  begin
    var Edit:= Default(TDfmValueEdit);
    Edit.Line:= Change.Line;
    Edit.Prop:= Change.Prop;
    Edit.Item:= Change.Item;
    Edit.OldValue:= IntToStr(Change.OldValue);
    Edit.NewValue:= IntToStr(Change.NewValue);
    Edit.IsNumber:= True;
    Result:= Result + [Edit];
  end;
  if pPlan.Scaled.Line = 0 then
    Exit;
  var Switch:= Default(TDfmValueEdit);
  Switch.Line:= pPlan.Scaled.Line;
  Switch.Prop:= PROP_SCALED;
  Switch.OldValue:= 'True';
  Switch.NewValue:= 'False';
  Switch.IsWord:= True;
  if not SameText(pPlan.Scaled.Next, PROP_SCALED) then
    Switch.Before:= pPlan.Scaled.Next;
  Result:= Result + [Switch];
end;

function RealignOutputs(const pPlans: TArray<TRealignPlan>): TArray<TDfmwOutput>;
begin
  Result:= nil;
  try
    for var Plan in pPlans do
      if Plan.Writes then
        Result:= Result + [FormOutput(Plan.Path, EditsOf(Plan))];
  except
    on E: EFormProof do
      Exception.RaiseOuterException(ERealignWrite.Create(E.Message));
  end;
end;

procedure Prove(const pPlans: TArray<TRealignPlan>; const pOutputs: TArray<TDfmwOutput>; const pBackups: TArray<string>);
begin
  for var I:= 0 to High(pOutputs) do
    for var Plan in pPlans do
      if Plan.Writes and SameText(Plan.Path, pOutputs[I].FileName) then
      begin
        var Wrong:= FormDifference(Plan.Path, pBackups[I], EditsOf(Plan));
        if Wrong <> '' then
          raise ERealignWrite.CreateFmt('%s was not written as planned: %s', [Plan.Path, Wrong]);
      end;
end;
function ApplyRealign(const pPlans: TArray<TRealignPlan>; const pJournal: string): TArray<string>;
begin
  var Outputs:= RealignOutputs(pPlans);
  if Outputs = nil then
    Exit(nil);
  Result:= WriteOutputs(Outputs);
  try
    Prove(pPlans, Outputs, Result);
    WriteUndoJournal(pJournal, SCHEMA, Outputs, Result);
  except
    on E: Exception do
    begin
      WriteOutputs(ReversedOutputs(Outputs));
      Exception.RaiseOuterException(ERealignWrite.Create(E.Message + '; the files have their old bytes again'));
    end;
  end;
end;

function UndoRealign(const pJournal: string): TArray<string>;
begin
  try
    Result:= UndoFromJournal(pJournal, SCHEMA);
  except
    on E: EUndoJournal do
      Exception.RaiseOuterException(ERealignWrite.Create(E.Message));
  end;
end;

end.
