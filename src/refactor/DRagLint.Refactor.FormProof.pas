unit DRagLint.Refactor.FormProof;

{ drag-lint 2.11, lane STYLE311: the new bytes of a form file, and the proof that only the planned values changed. Taken out of
  DRagLint.Refactor.FormRealignApply, so that form-realign and form-colours share it. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.Refactor.DfmValueEdit;

type
  /// <summary>A form file cannot be changed as planned; the message names the file and the reason. Nothing was written.</summary>
  EFormProof = class(Exception);

/// <summary>The bytes a form file gets.</summary>
/// <param name="pPath">The form file, text or binary; it is read and not written.</param>
/// <param name="pEdits">The values to change.</param>
/// <returns>The old and the new bytes.</returns>
/// <exception cref="EFormProof">The file does not have the old values any more, or Delphi could not read the new form.</exception>
function FormOutput(const pPath: string; const pEdits: TArray<TDfmValueEdit>): TDfmwOutput;

/// <summary>Compares every value of a written form with the old file and the plan.</summary>
/// <param name="pPath">The written file.</param>
/// <param name="pBackup">The file as it was.</param>
/// <param name="pEdits">The planned values.</param>
/// <returns>The first value that is not as planned; '' = all are.</returns>
function FormDifference(const pPath, pBackup: string; const pEdits: TArray<TDfmValueEdit>): string;

implementation

uses
  System.Generics.Collections,
  DRagLint.Core.Encoding,
  DRagLint.Visual.Model;

const
  RESOURCE_BYTE = $FF;
  BINARY_START = 'TPF0';

function IsBinary(const pBytes: TBytes): Boolean;
begin
  Result:= (Length(pBytes) > BINARY_START.Length) and
    ((pBytes[0] = RESOURCE_BYTE) or (TSourcePage.ByteText(pBytes, 0, BINARY_START.Length) = BINARY_START));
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

function FormOutput(const pPath: string; const pEdits: TArray<TDfmValueEdit>): TDfmwOutput;
begin
  Result.FileName:= pPath;
  try
    Result.OldBytes:= TSourceFile.ReadAllBytes(pPath);
    Result.NewBytes:= EditDfmValues(Result.OldBytes, pEdits, pPath);
  except
    on E: Exception do
      Exception.RaiseOuterException(EFormProof.CreateFmt('%s: %s', [pPath, E.Message]));
  end;
  if IsBinary(Result.OldBytes) then
    Exit;
  var Why:= WhyNotRead(Result.NewBytes);
  if Why <> '' then
    raise EFormProof.CreateFmt('%s: Delphi cannot read the new form: %s', [pPath, Why]);
end;

function PlaceOf(pLine: Integer; const pProp: string): string;
begin
  Result:= IntToStr(pLine) + '|' + LowerCase(pProp);
end;

{ The text of a list after the edits of its numbers; pOld when none of them is one of this property. }
function ListAfter(const pOld: string; pLine: Integer; const pProp: string; const pEdits: TArray<TDfmValueEdit>): string;
begin
  var Numbers:= pOld.Split([' ']);
  for var Edit in pEdits do
    if (Edit.Item > 0) and (Edit.Item <= Length(Numbers)) and (Edit.Line = pLine) and SameText(Edit.Prop, pProp) then
      Numbers[Edit.Item - 1]:= Edit.NewValue;
  Result:= string.Join(' ', Numbers);
end;

function FormDifference(const pPath, pBackup: string; const pEdits: TArray<TDfmValueEdit>): string;
begin
  Result:= '';
  var Planned:= TDictionary<string, string>.Create;
  var Old: TVisualForm:= nil;
  var New: TVisualForm:= nil;
  try
    var Added: TArray<TDfmValueEdit>:= nil;
    for var Edit in pEdits do
      if Edit.Before <> '' then
        Added:= Added + [Edit]
      else if Edit.Item = 0 then
        Planned.Add(PlaceOf(Edit.Line, Edit.Prop), Edit.NewValue);
    Old:= TVisualForm.Read(pBackup, nil);
    New:= TVisualForm.Read(pPath, nil);
    if Old.Objects.Count <> New.Objects.Count then
      Exit('the number of controls changed');
    for var Edit in Added do { a new property is one of the form itself }
    begin
      if Old.Root.Has(Edit.Prop) or not SameText(New.Root.Text(Edit.Prop), Edit.NewValue) then
        Exit(Format('%s of the form is not %s', [Edit.Prop, Edit.NewValue]));
      New.Root.RemoveProp(Edit.Prop);
    end;
    for var I:= 0 to Old.Objects.Count - 1 do
    begin
      var A:= Old.Objects[I];
      var B:= New.Objects[I];
      if (A.Key <> B.Key) or (A.Props.Count <> B.Props.Count) then
        Exit(A.Key + ' is not the same control any more');
      for var J:= 0 to A.Props.Count - 1 do
      begin
        var Expected: string;
        if not Planned.TryGetValue(PlaceOf(A.Props[J].Line, A.Props[J].Name), Expected) then
          Expected:= ListAfter(A.Props[J].Text, A.Props[J].Line, A.Props[J].Name, pEdits);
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

end.
