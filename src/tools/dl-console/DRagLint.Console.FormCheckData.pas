unit DRagLint.Console.FormCheckData;

/// <summary>What the form check page of the DL Console asks the engine and reads from its answers (form-check, form-realign).</summary>
/// <remarks>No VCL. The page is DRagLint.Console.FormCheck.</remarks>

interface

const
  /// <summary>The exit code of an engine that answered, but could not read every file. A refused command has it too, without an answer.</summary>
  FILES_NOT_READ = 2;
  /// <summary>What the engine says of each such file.</summary>
  NOT_READ_MARK = 'this run did not read it';

type
  /// <summary>A change to try, as the user filled it in. Nothing filled in = the forms as they are.</summary>
  TDLFormWhatIf = record
    /// <summary>The font to replace; '' with FontTo = no other font.</summary>
    FontFrom: string;
    /// <summary>The new font.</summary>
    FontTo: string;
    /// <summary>The size in points that changes too, as old=new; '' = every size stays.</summary>
    Sizes: string;
    /// <summary>Screen scaling in percent; 0 = as stored.</summary>
    Scale: Integer;
    /// <summary>How much longer the texts become, in percent; 0 = as they are.</summary>
    Growth: Integer;
    /// <summary>The Delphi that loads the forms, as --target-compiler takes it; '' = the one the index says.</summary>
    Compiler: string;
    /// <summary>Fonts that stand in for missing ones: Missing=Installed, several with ; between them; '' = none.</summary>
    FontAs: string;
    /// <summary>What is wrong with the fields.</summary>
    /// <returns>A sentence without a full stop; '' when they can be used.</returns>
    function Problem: string;
    /// <summary>The switches of form-check.</summary>
    /// <returns>Each with a blank before it; '' when nothing is filled in. Only valid when Problem is ''.</returns>
    function Args: string;
  end;

  /// <summary>One finding on a form.</summary>
  TDLFormFinding = record
    /// <summary>The number of its frame in the picture.</summary>
    No: Integer;
    /// <summary>'new', 'kept' or 'unsure' after a change; '' without one.</summary>
    Change: string;
    /// <summary>The rule.</summary>
    Rule: string;
    /// <summary>The control; '' for the form.</summary>
    Control: string;
    /// <summary>The line in the form file.</summary>
    Line: Integer;
    /// <summary>The text of the finding.</summary>
    MessageText: string;
  end;

  /// <summary>One form.</summary>
  TDLFormRow = record
    /// <summary>The name of the form.</summary>
    Name: string;
    /// <summary>The form file.</summary>
    FileName: string;
    /// <summary>The page with its picture.</summary>
    Page: string;
    /// <summary>Its findings.</summary>
    Findings: TArray<TDLFormFinding>;
    /// <summary>What the check says about the form beside the findings.</summary>
    Notes: TArray<string>;
    /// <summary>The findings a change makes.</summary>
    /// <returns>0 without a change.</returns>
    function NewCount: Integer;
  end;

  /// <summary>The answer of form-check.</summary>
  TDLFormAnswer = record
    /// <summary>False = the output is no answer; then Problem says why.</summary>
    IsRead: Boolean;
    /// <summary>The first error the engine printed, or what else went wrong.</summary>
    Problem: string;
    /// <summary>The changes that were tried; nil = none.</summary>
    WhatIf: TArray<string>;
    /// <summary>The forms: most new findings first, then most findings, then by name.</summary>
    Forms: TArray<TDLFormRow>;
    /// <summary>Forms that could not be read, and what else holds for the whole project.</summary>
    Notes: TArray<string>;
    /// <summary>The findings of all forms.</summary>
    /// <returns>The sum.</returns>
    function FindingCount: Integer;
    /// <summary>The new findings of all forms.</summary>
    /// <returns>The sum; 0 without a change.</returns>
    function NewCount: Integer;
    /// <summary>One line for the status bar.</summary>
    /// <returns>The counts, or Problem.</returns>
    function Summary: string;
  end;

  /// <summary>The answer of form-realign.</summary>
  TDLRepairAnswer = record
    /// <summary>False = the output is no answer; then Problem says why.</summary>
    IsRead: Boolean;
    /// <summary>The first error the engine printed, or what else went wrong.</summary>
    Problem: string;
    /// <summary>Findings looked at.</summary>
    Findings: Integer;
    /// <summary>Those that can be repaired.</summary>
    Repaired: Integer;
    /// <summary>The form files with at least one number to change; every one is written by --apply.</summary>
    Files: TArray<string>;
    /// <summary>The form files that could not be read, or not to their end: nothing was changed in them, or only what was read.</summary>
    LeftOut: TArray<string>;
    /// <summary>The backups of an --apply run.</summary>
    Backups: TArray<string>;
  end;

/// <summary>The form files of an answer that were left out, for the end of a status line.</summary>
/// <param name="pAnswer">From RepairAnswerOf.</param>
/// <returns>'; 2 form file(s) could not be read, or not to the end: A.dfm, B.dfm'; '' for none. The first three are named.</returns>
function LeftOutText(const pAnswer: TDLRepairAnswer): string;

/// <summary>The command that checks all forms of an index and writes a page for each.</summary>
/// <param name="pDb">The index.</param>
/// <param name="pWhatIf">The change to try.</param>
/// <param name="pFolder">Where the pages go.</param>
/// <returns>The arguments, quoted.</returns>
function FormCheckArgs(const pDb: string; const pWhatIf: TDLFormWhatIf; const pFolder: string): string;

/// <summary>The command that shows how the findings would be repaired.</summary>
/// <param name="pDb">The index.</param>
/// <param name="pForm">Only this form file; '' = all.</param>
/// <param name="pPage">The page to write.</param>
/// <param name="pCompiler">See TDLFormWhatIf.Compiler.</param>
/// <returns>The arguments, quoted. It writes no form.</returns>
function RepairPreviewArgs(const pDb, pForm, pPage: string; const pCompiler: string = ''): string;

/// <summary>The command that writes the repairs.</summary>
/// <param name="pDb">The index.</param>
/// <param name="pFiles">The form files that may be written, at least one; no other form is looked at.</param>
/// <param name="pCompiler">The one of the preview, see TDLFormWhatIf.Compiler.</param>
/// <returns>The arguments, quoted; '' when the list is empty or too long for a command line.</returns>
function RepairApplyArgs(const pDb: string; const pFiles: TArray<string>; const pCompiler: string = ''): string;

/// <summary>Reads the output of form-check --json.</summary>
/// <param name="pExit">The exit code.</param>
/// <param name="pOutput">Everything the engine printed.</param>
/// <returns>The answer.</returns>
function FormAnswerOf(pExit: Integer; const pOutput: string): TDLFormAnswer;

/// <summary>Reads the output of form-realign --json.</summary>
/// <param name="pExit">The exit code.</param>
/// <param name="pOutput">Everything the engine printed.</param>
/// <returns>The answer.</returns>
function RepairAnswerOf(pExit: Integer; const pOutput: string): TDLRepairAnswer;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.SysUtils,
  DragLint.Plugin.ProcRun,
  DRagLint.Report.FormCheckName,
  DRagLint.Console.Model;

const
  REALIGN_VERB = 'form-realign';
  FLAG_DB = ' --db ';
  FLAG_FORM = ' --form ';
  FLAG_COMPILER = ' --target-compiler ';
  CHANGE_NEW = 'new';
  MOST_ARGUMENTS = 30000; { CreateProcess takes 32767 characters with the program }
  MOST_POINTS = 400;
  ERROR_WORD = 'ERROR';
  { these take part in the syntax of --font-change or of the command line }
  NOT_IN_A_FONT = '":=';

{ ---------- the questions ---------- }

function IsSizePair(const pText: string; out pOld, pNew: Integer): Boolean;
begin
  var Parts: TArray<string> := pText.Split(['=']);
  pOld := 0;
  pNew := 0;
  Result := (Length(Parts) = 2) and TryStrToInt(Parts[0].Trim, pOld) and TryStrToInt(Parts[1].Trim, pNew) and InRange(pOld, 1, MOST_POINTS)
    and InRange(pNew, 1, MOST_POINTS);
end;

{ Missing=Installed, several with ; between them. }
function AreFontPairs(const pText: string): Boolean;
begin
  Result := True;
  for var Pair: string in pText.Split([';'], TStringSplitOptions.ExcludeEmpty) do
  begin
    var Sides: TArray<string> := Pair.Split(['=']);
    Result := Result and (Length(Sides) = 2) and (Sides[0].Trim <> '') and (Sides[1].Trim <> '');
  end;
end;

function TDLFormWhatIf.Problem: string;
begin
  var Old, New: Integer;
  Result := '';
  if (FontFrom = '') <> (FontTo = '') then
    Result := 'name both fonts: the one to replace and the new one'
  else if (FontFrom + FontTo).IndexOfAny(NOT_IN_A_FONT.ToCharArray) >= 0 then
    Result := 'a font name cannot hold a quote, a colon or an equals sign'
  else if (Sizes <> '') and (FontFrom = '') then
    Result := 'a size changes together with a font: name both fonts too'
  else if (Sizes <> '') and not IsSizePair(Sizes, Old, New) then
    Result := 'write the size as old=new, for example 8=9'
  else if FontAs.Contains('"') or not AreFontPairs(FontAs) then
    Result := 'write a font that stands in as Missing=Installed, several with ; between them';
end;

function TDLFormWhatIf.Args: string;
begin
  Result := '';
  if FontFrom <> '' then
  begin
    var Old, New: Integer;
    var Change: string := if IsSizePair(Sizes, Old, New) then Format('%s:%d=%s:%d', [FontFrom, Old, FontTo, New]) else FontFrom + '=' + FontTo;
    Result := ' --font-change ' + QuoteArg(Change);
  end;
  if Scale > 0 then
    Result := Result + ' --scale ' + Scale.ToString;
  if Growth > 0 then
    Result := Result + ' --text-growth ' + Growth.ToString;
  if Compiler <> '' then
    Result := Result + FLAG_COMPILER + QuoteArg(Compiler);
  if FontAs <> '' then
    Result := Result + ' --font-as ' + QuoteArg(FontAs);
end;

function FormCheckArgs(const pDb: string; const pWhatIf: TDLFormWhatIf; const pFolder: string): string;
begin
  Result := FORM_CHECK_VERB + FLAG_DB + QuoteArg(pDb) + pWhatIf.Args + ' --pages ' + QuoteArg(pFolder) + ' --json';
end;

{ The fonts that stand in are no switch of form-realign. }
function RealignArgs(const pDb, pForms, pCompiler: string): string;
begin
  Result := REALIGN_VERB + FLAG_DB + QuoteArg(pDb) + (if pForms = '' then '' else FLAG_FORM + QuoteArg(pForms))
    + (if pCompiler = '' then '' else FLAG_COMPILER + QuoteArg(pCompiler));
end;

function RepairPreviewArgs(const pDb, pForm, pPage, pCompiler: string): string;
begin
  Result := RealignArgs(pDb, pForm, pCompiler)
    + ' --html --output ' + QuoteArg(pPage) + ' --json';
end;

function RepairApplyArgs(const pDb: string; const pFiles: TArray<string>; const pCompiler: string): string;
begin
  Result := '';
  if pFiles = nil then
    Exit;
  Result := RealignArgs(pDb, string.Join(';', pFiles), pCompiler) + ' --apply --json';
  if Result.Length > MOST_ARGUMENTS then
    Result := '';
end;

{ ---------- the answers ---------- }

function LineWith(const pOutput, pWord: string): string;
begin
  Result := '';
  for var Line: string in pOutput.Split([#13, #10]) do
    if Line.TrimLeft.StartsWith(pWord) then
      Exit(Line.Trim);
end;


{ The JSON document in the output, or nil with the reason. The engine prints its warnings around it. }
function DocumentOf(pExit: Integer; const pOutput: string; out pProblem: string): TJSONObject;
begin
  Result := nil;
  pProblem := '';
  if pExit in [0, FILES_NOT_READ] then
  begin
    var Start: Integer := JsonDocStart(pOutput);
    if Start > 0 then
    begin
      var Text: string := Copy(pOutput, Start, pOutput.LastIndexOf('}') + 2 - Start);
      var Doc: TJSONValue := TJSONObject.ParseJSONValue(Text);
      if Doc is TJSONObject then
        Exit(TJSONObject(Doc));
      Doc.Free;
    end;
  end;
  pProblem := LineWith(pOutput, ERROR_WORD);
  if pProblem = '' then
    pProblem := Format('the engine gave no answer (exit %d)', [pExit]) + if pOutput.Trim = '' then '' else ': ' + pOutput.Trim.Split([#13, #10])[0];
end;

function TextsOf(const pDoc: TJSONValue; const pName: string): TArray<string>;
begin
  Result := nil;
  var List: TJSONArray;
  if pDoc.TryGetValue<TJSONArray>(pName, List) then
    for var Item: TJSONValue in List do
      Result := Result + [Item.Value];
end;

function FindingOf(const pItem: TJSONValue): TDLFormFinding;
begin
  Result.No := pItem.GetValue<Integer>('no', 0);
  Result.Change := pItem.GetValue<string>('change', '');
  Result.Rule := pItem.GetValue<string>('rule', '');
  Result.Control := pItem.GetValue<string>('control', '');
  Result.Line := pItem.GetValue<Integer>('line', 0);
  Result.MessageText := pItem.GetValue<string>('message', '');
end;

function FormOf(const pItem: TJSONValue): TDLFormRow;
begin
  Result := Default(TDLFormRow);
  Result.Name := pItem.GetValue<string>('name', '');
  Result.FileName := pItem.GetValue<string>('file', '');
  Result.Page := pItem.GetValue<string>('page', '');
  var Places: TJSONArray;
  if pItem.TryGetValue<TJSONArray>('possible', Places) then
    for var Place: TJSONValue in Places do
      Result.Notes := Result.Notes + [Format('possible, look yourself: line %d %s Not certain: %s', [Place.GetValue<Integer>('line', 0), Place.GetValue<string>('message', ''),
        Place.GetValue<string>('why', '')])];
  Result.Notes := Result.Notes + TextsOf(pItem, 'notes');
  for var Gone: string in TextsOf(pItem, 'gone') do
    Result.Notes := Result.Notes + ['no longer a finding: ' + Gone];
  var List: TJSONArray;
  if pItem.TryGetValue<TJSONArray>('findings', List) then
    for var Item: TJSONValue in List do
      Result.Findings := Result.Findings + [FindingOf(Item)];
end;

function FormAnswerOf(pExit: Integer; const pOutput: string): TDLFormAnswer;
begin
  Result := Default(TDLFormAnswer);
  var Doc: TJSONObject := DocumentOf(pExit, pOutput, Result.Problem);
  if Doc = nil then
    Exit;
  try
    Result.IsRead := True;
    Result.WhatIf := TextsOf(Doc, 'what_if');
    for var Path: string in TextsOf(Doc, 'not_read') do
      Result.Notes := Result.Notes + ['could not be read: ' + Path];
    for var Path: string in TextsOf(Doc, 'partly_read') do
      Result.Notes := Result.Notes + ['not read to its end: ' + Path];
    Result.Notes := Result.Notes + TextsOf(Doc, 'notes');
    var List: TJSONArray;
    if Doc.TryGetValue<TJSONArray>('forms', List) then
      for var Item: TJSONValue in List do
        Result.Forms := Result.Forms + [FormOf(Item)];
  finally
    Doc.Free;
  end;
  TArray.Sort<TDLFormRow>(Result.Forms, TComparer<TDLFormRow>.Construct(
    function(const pLeft, pRight: TDLFormRow): Integer
    begin
      Result := pRight.NewCount - pLeft.NewCount;
      if Result = 0 then
        Result := Length(pRight.Findings) - Length(pLeft.Findings);
      if Result = 0 then
        Result := CompareText(pLeft.Name + pLeft.FileName, pRight.Name + pRight.FileName);
    end));
end;

function LeftOutText(const pAnswer: TDLRepairAnswer): string;
const
  NAMED = 3;
begin
  if pAnswer.LeftOut = nil then
    Exit('');
  var Names: TArray<string> := nil;
  for var Path: string in Copy(pAnswer.LeftOut, 0, NAMED) do
    Names := Names + [TPath.GetFileName(Path)];
  Result := Format('; %d form file(s) could not be read, or not to the end: %s', [Length(pAnswer.LeftOut), string.Join(', ', Names)]);
  if Length(pAnswer.LeftOut) > NAMED then
    Result := Result + Format(' and %d more', [Length(pAnswer.LeftOut) - NAMED]);
end;

function RepairAnswerOf(pExit: Integer; const pOutput: string): TDLRepairAnswer;
begin
  Result := Default(TDLRepairAnswer);
  var Doc: TJSONObject := DocumentOf(pExit, pOutput, Result.Problem);
  if Doc = nil then
    Exit;
  try
    Result.IsRead := True;
    Result.Findings := Doc.GetValue<Integer>('findings', 0);
    Result.Repaired := Doc.GetValue<Integer>('repaired', 0);
    Result.Backups := TextsOf(Doc, 'backups');
    Result.LeftOut := TextsOf(Doc, 'not_read') + TextsOf(Doc, 'partly_read');
    var List, Changes: TJSONArray;
    if Doc.TryGetValue<TJSONArray>('forms', List) then
      for var Item: TJSONValue in List do
        if Item.TryGetValue<TJSONArray>('changes', Changes) and (Changes.Count > 0) then
          Result.Files := Result.Files + [Item.GetValue<string>('file', '')];
  finally
    Doc.Free;
  end;
end;

function TDLFormRow.NewCount: Integer;
begin
  Result := 0;
  for var Finding: TDLFormFinding in Findings do
    if Finding.Change = CHANGE_NEW then
      Inc(Result);
end;

function TDLFormAnswer.FindingCount: Integer;
begin
  Result := 0;
  for var Form: TDLFormRow in Forms do
    Inc(Result, Length(Form.Findings));
end;

function TDLFormAnswer.NewCount: Integer;
begin
  Result := 0;
  for var Form: TDLFormRow in Forms do
    Inc(Result, Form.NewCount);
end;

function TDLFormAnswer.Summary: string;
begin
  if not IsRead then
    Exit(Problem);
  Result := Format('%d finding(s) in %d form(s)', [FindingCount, Length(Forms)]);
  if WhatIf <> nil then
    Result := Format('%s, %d new; what if: %s', [Result, NewCount, string.Join('; ', WhatIf)]);
  if Notes <> nil then
    Result := Format('%s; %d note(s) in the row of all forms', [Result, Length(Notes)]);
end;

end.