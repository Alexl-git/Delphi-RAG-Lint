unit DRagLint.FieldRepo.OrmSensitive;

{ drag-lint 2.15 -- lane SCHEMA315: what the generated data services do with fields marked as sensitive (repo sensitive). It warns
  and changes no line of the generated code. }

interface

uses
  System.Classes,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.OrmGen;

/// <summary>Adds one line per generated unit that hands out or logs a sensitive field of its table.</summary>
/// <param name="pRepo">The open repository; not owned, read only.</param>
/// <param name="pPlan">The units of the run.</param>
/// <param name="pNotes">Receives `&lt;file&gt;: WARNING, ...` lines; not cleared.</param>
/// <remarks>Three places are known: List of a _SERVER unit returns every column of the table, a line with Log( names the
/// field, and KeyText gives it to the log of the base class. A repository before schema 15 has no marks and gives no line.</remarks>
procedure WarnOfSensitiveFields(pRepo: TFDConnection; const pPlan: TArray<TOrmFileChange>; pNotes: TStrings);

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DRagLint.FieldRepo.FieldMarks,
  DRagLint.FieldRepo.OrmListService,
  DRagLint.FieldRepo.OrmNames;

const
  UNIT_ENDS: array[0..1] of string = ('_SERVER', '_CLIENT');

{ True for u<T>_SERVER and u<T>_CLIENT. }
function IsServiceOf(const pFile, pTable: string): Boolean;
var
  VStem, VEnd: string;
begin
  VStem := ChangeFileExt(ExtractFileName(pFile), '');
  for VEnd in UNIT_ENDS do
    if SameText(VStem, ORM_PAS_PREFIX + OrmIdentifier(pTable) + VEnd) then
      Exit(True);
  Result := False;
end;

{ A Log call that names the field outside its text, `Log(mtInfo, Format('...', [pObj.EMAIL]))`, or KeyText, whose result the base
  class logs. }
function IsLogged(const pText, pField: string): Boolean;
const
  LOGS: array[0..1] of string = ('(?im)^\s*Log\((?:[^''\r\n]|''[^''\r\n]*'')*\b%s\b', '(?is)\.KeyText\((?:(?!\bend;).)*\b%s\b');
var
  VLog: string;
begin
  for VLog in LOGS do
    if TRegEx.IsMatch(pText, Format(VLog, [TRegEx.Escape(OrmIdentifier(pField))])) then
      Exit(True);
  Result := False;
end;

procedure WarnOfUnit(const pChange: TOrmFileChange; const pMarks: TArray<TFieldMark>; pNotes: TStrings);
var
  VMark: TFieldMark;
  VListed, VLogged: TArray<string>;
begin
  VListed := nil;
  VLogged := nil;
  for VMark in pMarks do
    if IsServiceOf(pChange.FileName, VMark.TableName) then
    begin
      VListed := VListed + [VMark.FieldName + ' (' + VMark.Sensitive + ')'];
      if IsLogged(pChange.NewText, VMark.FieldName) then
        VLogged := VLogged + [VMark.FieldName + ' (' + VMark.Sensitive + ')'];
    end;
  if (VListed <> nil) and OrmHasListService(pChange.NewText) then
    pNotes.Add(Format('%s: WARNING, List returns sensitive fields in every row: %s', [pChange.FileName, string.Join(', ', VListed)]));
  if VLogged <> nil then
    pNotes.Add(Format('%s: WARNING, sensitive fields are written to the log: %s', [pChange.FileName, string.Join(', ', VLogged)]));
end;

procedure WarnOfSensitiveFields(pRepo: TFDConnection; const pPlan: TArray<TOrmFileChange>; pNotes: TStrings);
var
  VMarks: TArray<TFieldMark>;
  VChange: TOrmFileChange;
begin
  VMarks := LoadFieldMarks(pRepo, fmSensitive);
  if VMarks <> nil then
    for VChange in pPlan do
      WarnOfUnit(VChange, VMarks, pNotes);
end;

end.
