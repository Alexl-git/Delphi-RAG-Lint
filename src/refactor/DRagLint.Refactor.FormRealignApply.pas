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
  System.Generics.Collections,
  System.Hash,
  System.IOUtils,
  System.JSON,
  DRagLint.Core.Encoding, // TSourceFile
  DRagLint.Core.JsonFile,
  DRagLint.Refactor.DfmValueEdit,
  DRagLint.Visual.Model;

const
  SCHEMA = 'form-realign-undo/1';
  JSON_INDENT = 2;
  RESOURCE_BYTE = $FF;
  BINARY_START = 'TPF0';

function HashOf(const pBytes: TBytes): string;
begin
  var Hash:= THashSHA2.Create;
  Hash.Update(pBytes);
  Result:= Hash.HashAsString;
end;

function IsBinary(const pBytes: TBytes): Boolean;
begin
  Result:= (Length(pBytes) > BINARY_START.Length) and
    ((pBytes[0] = RESOURCE_BYTE) or (TEncoding.ANSI.GetString(pBytes, 0, BINARY_START.Length) = BINARY_START));
end;

{ '' when Delphi can turn the text into the form it puts into the program. }
function WhyNotRead(const pText: TBytes): string;
begin
  Result:= '';
  try
    DfmTextToBinary(pText);
  except
    on E: Exception do
      Result:= E.Message;
  end;
end;

function RealignOutputs(const pPlans: TArray<TRealignPlan>): TArray<TDfmwOutput>;
begin
  Result:= nil;
  for var Plan in pPlans do
  begin
    if Plan.Changes = nil then
      Continue;
    var Edits: TArray<TDfmValueEdit>:= nil;
    for var Change in Plan.Changes do
    begin
      var Edit: TDfmValueEdit;
      Edit.Line:= Change.Line;
      Edit.Prop:= Change.Prop;
      Edit.OldValue:= IntToStr(Change.OldValue);
      Edit.NewValue:= IntToStr(Change.NewValue);
      Edit.IsNumber:= True;
      Edits:= Edits + [Edit];
    end;
    var Output: TDfmwOutput;
    Output.FileName:= Plan.Path;
    try
      Output.OldBytes:= TSourceFile.ReadAllBytes(Plan.Path);
      Output.NewBytes:= EditDfmValues(Output.OldBytes, Edits);
    except
      on E: Exception do
        Exception.RaiseOuterException(ERealignWrite.CreateFmt('%s: %s', [Plan.Path, E.Message]));
    end;
    if not IsBinary(Output.OldBytes) then
    begin
      var Why:= WhyNotRead(Output.NewBytes);
      if Why <> '' then
        raise ERealignWrite.CreateFmt('%s: Delphi cannot read the new form: %s', [Plan.Path, Why]);
    end;
    Result:= Result + [Output];
  end;
end;

{ The first value that is not as planned; '' = all are. Every value of the file counts, not only the planned ones. }
function Difference(const pPlan: TRealignPlan; const pBackup: string): string;
begin
  Result:= '';
  var Planned:= TDictionary<string, string>.Create;
  var Old: TVisualForm:= nil;
  var New: TVisualForm:= nil;
  try
    for var Change in pPlan.Changes do
      Planned.Add(IntToStr(Change.Line) + '|' + LowerCase(Change.Prop), IntToStr(Change.NewValue));
    Old:= TVisualForm.Read(pBackup, nil);
    New:= TVisualForm.Read(pPlan.Path, nil);
    if Old.Objects.Count <> New.Objects.Count then
      Exit('the number of controls changed');
    for var I:= 0 to Old.Objects.Count - 1 do
    begin
      var A:= Old.Objects[I];
      var B:= New.Objects[I];
      if (A.Key <> B.Key) or (A.Props.Count <> B.Props.Count) then
        Exit(A.Key + ' is not the same control any more');
      for var J:= 0 to A.Props.Count - 1 do
      begin
        var Expected: string;
        if not Planned.TryGetValue(IntToStr(A.Props[J].Line) + '|' + LowerCase(A.Props[J].Name), Expected) then
          Expected:= A.Props[J].Text;
        if B.Props[J].Text <> Expected then
          Exit(Format('%s.%s is %s and not %s', [A.Key, A.Props[J].Name, B.Props[J].Text, Expected]));
      end;
    end;
  finally
    New.Free;
    Old.Free;
    Planned.Free;
  end;
end;

{ The outputs that put the old bytes back. }
function Reversed(const pOutputs: TArray<TDfmwOutput>): TArray<TDfmwOutput>;
begin
  Result:= nil;
  for var Output in pOutputs do
  begin
    var Back:= Output;
    Back.OldBytes:= Output.NewBytes;
    Back.NewBytes:= Output.OldBytes;
    Result:= Result + [Back];
  end;
end;

procedure WriteJournal(const pJournal: string; const pOutputs: TArray<TDfmwOutput>; const pBackups: TArray<string>);
begin
  var Root:= TJSONObject.Create;
  try
    var Files:= TJSONArray.Create;
    Root.AddPair('schema', SCHEMA).AddPair('files', Files);
    for var I:= 0 to High(pOutputs) do
      Files.AddElement(TJSONObject.Create.AddPair('file', pOutputs[I].FileName).AddPair('backup', pBackups[I]).AddPair('sha256', HashOf(pOutputs[I].NewBytes)));
    TFile.WriteAllBytes(pJournal, TEncoding.UTF8.GetBytes(JsonDocText(Root, JSON_INDENT)));
  finally
    Root.Free;
  end;
end;

procedure Prove(const pPlans: TArray<TRealignPlan>; const pOutputs: TArray<TDfmwOutput>; const pBackups: TArray<string>);
begin
  for var I:= 0 to High(pOutputs) do
    for var Plan in pPlans do
      if (Plan.Changes <> nil) and SameText(Plan.Path, pOutputs[I].FileName) then
      begin
        var Wrong:= Difference(Plan, pBackups[I]);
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
    WriteJournal(pJournal, Outputs, Result);
  except
    on E: Exception do
    begin
      WriteOutputs(Reversed(Outputs));
      Exception.RaiseOuterException(ERealignWrite.Create(E.Message + '; the files have their old bytes again'));
    end;
  end;
end;

function UndoRealign(const pJournal: string): TArray<string>;
begin
  Result:= nil;
  if not TFile.Exists(pJournal) then
    raise ERealignWrite.Create('there is no run to take back: ' + pJournal + ' does not exist');
  var Outputs: TArray<TDfmwOutput>:= nil;
  var Root:= TJSONObject.ParseJSONValue(TFile.ReadAllBytes(pJournal), 0);
  try
    var Files: TJSONArray;
    if (Root is not TJSONObject) or (Root.GetValue<string>('schema', '') <> SCHEMA) or not Root.TryGetValue<TJSONArray>('files', Files) then
      raise ERealignWrite.Create(pJournal + ' is damaged');
    for var Item in Files do
    begin
      var Output: TDfmwOutput;
      Output.FileName:= Item.GetValue<string>('file', '');
      var Backup:= Item.GetValue<string>('backup', '');
      if not TFile.Exists(Output.FileName) or not TFile.Exists(Backup) then
        raise ERealignWrite.CreateFmt('%s or its backup %s is not there any more', [Output.FileName, Backup]);
      Output.OldBytes:= TSourceFile.ReadAllBytes(Output.FileName);
      if HashOf(Output.OldBytes) <> Item.GetValue<string>('sha256', '') then
        raise ERealignWrite.CreateFmt('%s was changed after the run; its old content is in %s', [Output.FileName, Backup]);
      Output.NewBytes:= TSourceFile.ReadAllBytes(Backup);
      Outputs:= Outputs + [Output];
      Result:= Result + [Output.FileName];
    end;
  finally
    Root.Free;
  end;
  WriteOutputs(Outputs);
  TFile.Delete(pJournal);
end;

end.