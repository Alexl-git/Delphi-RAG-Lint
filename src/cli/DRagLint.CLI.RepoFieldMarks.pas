unit DRagLint.CLI.RepoFieldMarks;

{ drag-lint 2.15 -- lane SCHEMA315: `repo long-label` and `repo sensitive`, the two texts of repository schema 15. The rules are in
  DRagLint.FieldRepo.FieldMarks. }

interface

const
  /// <summary>The sub-verbs of this unit, for the list of `repo` sub-verbs.</summary>
  REPO_FIELDMARK_SUBS = ', long-label, sensitive';

/// <summary>True for the sub-verbs this unit runs: long-label and sensitive.</summary>
/// <param name="pSub">Sub-verb after `repo`.</param>
/// <returns>Case does not count.</returns>
function IsRepoFieldMarkSub(const pSub: string): Boolean;

/// <summary>Runs `repo long-label` or `repo sensitive`: --list [--table T] or --set TABLE.FIELD=value (repeatable).</summary>
/// <param name="pSub">The sub-verb.</param>
/// <param name="pPath">Repository file.</param>
/// <param name="pJson">--list as one JSON document.</param>
/// <returns>0; 1 = no repository, or one before schema 15 for --set; 2 = usage, an unknown field or value (nothing written).</returns>
/// <remarks>The other flags are read from the command line. Several --set are written together or not at all. No command here
/// changes the schema of the file.</remarks>
function RunRepoFieldMarkVerb(const pSub, pPath: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.Core.CmdArgs,
  DRagLint.FieldRepo.FieldMarks,
  DRagLint.FieldRepo.Schema; // dl:unit DRagLint.FieldRepo.Schema accepted -- opens the repository of that schema

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_LONG_LABEL = 'long-label';
  SUB_SENSITIVE = 'sensitive';
  SUBS: array[TFieldMarkKind] of string = (SUB_LONG_LABEL, SUB_SENSITIVE);
  SET_FORMS: array[TFieldMarkKind] of string = ('--set "TABLE.FIELD=text" (an empty text takes it away)',
    '--set TABLE.FIELD=personal|health|financial|secret|other|none');

function KindOf(const pSub: string; out pKind: TFieldMarkKind): Boolean;
begin
  pKind := if SameText(pSub, SUB_SENSITIVE) then fmSensitive else fmLongLabel;
  Result := SameText(pSub, SUB_LONG_LABEL) or SameText(pSub, SUB_SENSITIVE);
end;

function IsRepoFieldMarkSub(const pSub: string): Boolean;
var
  VKind: TFieldMarkKind;
begin
  Result := KindOf(pSub, VKind);
end;

function CommandLineFlag(const pFlag: string): Boolean;
var
  VI: Integer;
begin
  Result := False;
  for VI := 1 to ParamCount do
    if SameText(ParamStr(VI), pFlag) then
      Exit(True);
end;

function CommandLineValues(const pFlag: string): TArray<string>;
var
  VI: Integer;
begin
  Result := nil;
  for VI := 1 to ParamCount - 1 do
    if SameText(ParamStr(VI), pFlag) then
      Result := Result + [ParamStr(VI + 1)];
end;

function MarkLine(pKind: TFieldMarkKind; const pMark: TFieldMark): string;
begin
  if pKind = fmSensitive then
    Exit(pMark.Path + ' = ' + (if pMark.Sensitive = '' then SENSITIVE_NONE else pMark.Sensitive));
  Result := pMark.Path + ' = ' + (if pMark.LongLabel = '' then '(no long label)' else pMark.LongLabel) +
    (if pMark.ShortLabel = '' then '' else ' (short: ' + pMark.ShortLabel + ')');
end;

function MarksJson(pKind: TFieldMarkKind; const pMarks: TArray<TFieldMark>): TJSONArray;
var
  VMark: TFieldMark;
  VItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for VMark in pMarks do
  begin
    VItem := TJSONObject.Create;
    VItem.AddPair('table', VMark.TableName);
    VItem.AddPair('field', VMark.FieldName);
    VItem.AddPair('label', VMark.ShortLabel);
    if pKind = fmLongLabel then
      VItem.AddPair('longLabel', VMark.LongLabel)
    else
      VItem.AddPair('sensitive', VMark.Sensitive);
    Result.AddElement(VItem);
  end;
end;

procedure ListMarks(pRepo: TFDConnection; pKind: TFieldMarkKind; const pPath, pTable: string; pJson: Boolean);
var
  VMarks: TArray<TFieldMark>;
  VMark: TFieldMark;
  VRoot: TJSONObject;
  VNote: string;
begin
  VMarks := LoadFieldMarks(pRepo, pKind, pTable);
  VNote := FieldMarkSchemaNote(pRepo, pPath);
  if VNote <> '' then
    Writeln(ErrOutput, 'note: ', VNote); // an empty list alone would read as "nothing is sensitive"
  if not pJson then
  begin
    for VMark in VMarks do
      Writeln(MarkLine(pKind, VMark));
    Writeln(Format(if pKind = fmLongLabel then '%d fields with a long label' else '%d sensitive fields', [Length(VMarks)]));
    Exit;
  end;
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('verb', SUBS[pKind]);
    VRoot.AddPair('repo', pPath);
    VRoot.AddPair('schema', TJSONNumber.Create(RepoSchemaVersion(pRepo)));
    VRoot.AddPair('fields', MarksJson(pKind, VMarks));
    Writeln(VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

procedure SetMarks(pRepo: TFDConnection; pKind: TFieldMarkKind; const pAssignments: TArray<string>);
var
  VAssignment, VLine: string;
  VLines: TArray<string>;
begin
  VLines := nil;
  pRepo.StartTransaction;
  try
    for VAssignment in pAssignments do
      VLines := VLines + [MarkLine(pKind, SetFieldMark(pRepo, pKind, VAssignment))];
    pRepo.Commit;
  except
    pRepo.Rollback;
    raise;
  end;
  for VLine in VLines do
    Writeln(VLine);
end;

{ The work on an existing file; the result is '' or what stopped it. }
function RunOn(const pPath: string; pKind: TFieldMarkKind; const pAssignments: TArray<string>; pJson: Boolean): string;
var
  VRepo: TFDConnection;
begin
  Result := '';
  VRepo := OpenRepository(pPath, pAssignments = nil);
  try
    if pAssignments = nil then
      ListMarks(VRepo, pKind, pPath, string.Join('', Copy(CommandLineValues('--table'), 0, 1)), pJson)
    else
    begin
      Result := FieldMarkSchemaNote(VRepo, pPath);
      if Result = '' then
        SetMarks(VRepo, pKind, pAssignments);
    end;
  finally
    VRepo.Free;
  end;
end;

function RunRepoFieldMarkVerb(const pSub, pPath: string; pJson: Boolean): Integer;
var
  VKind: TFieldMarkKind;
  VAssignments: TArray<string>;
  VError: string;
begin
  KindOf(pSub, VKind);
  VAssignments := CommandLineValues('--set');
  Result := EXIT_USAGE;
  if CommandLineFlag('--list') = (VAssignments <> nil) then
    VError := 'give one of --list [--table T] [--json], ' + SET_FORMS[VKind]
  else if not TFile.Exists(pPath) then
  begin
    Result := EXIT_FAIL;
    VError := 'the repository does not exist (run repo init first): ' + pPath;
  end
  else
    try
      VError := RunOn(pPath, VKind, VAssignments, pJson);
      Result := if VError = '' then EXIT_OK else EXIT_FAIL;
    except
      on E: EFieldMarkError do
        VError := E.Message;
      on E: Exception do
      begin
        Result := EXIT_FAIL;
        VError := E.Message;
      end;
    end;
  if VError <> '' then
    Writeln(ErrOutput, 'repo ', SUBS[VKind], ': ', VError);
end;

end.
