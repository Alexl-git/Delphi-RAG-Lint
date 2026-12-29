unit DragLint.Plugin.ChangeSignatureModel;

{ The pure half of the Change Signature dialog (2.1 row F12): the routine's parameter list as grid rows, the rule
  "exactly one operation per Apply", the --add / --remove / --order arguments the grid becomes, which row buttons
  may be used, and picking the routine out of `query --exact --json`.

  No VCL and no ToolsAPI: DLTester links it (area v210f12). The command unit is
  DragLint.Plugin.Cmd.ChangeSignature; the dialog is the shared DragLint.Plugin.RefactorDialog (its RowButtons
  grid and Compose hook).

  The verb is `change-signature --name <QName[/N]> (--add "<decl>=<value>" [--position N] [--keep-default] |
  --remove <param> | --order a,b,c)`. The grid holds the current parameters; the user adds a row, removes a row
  or moves rows, and the dialog reads WHICH ONE operation that is. Rows that were there at the start are
  recognised by their declaration text (the dialog keeps them read-only). }

interface

uses
  DragLint.Plugin.RefactorDialogModel;

const
  /// <summary>The verb of the dialog.</summary>
  CS_VERB = 'change-signature';
  /// <summary>Field index of the routine name.</summary>
  CS_FIELD_ROUTINE = 0;
  /// <summary>Field index of the parameter grid.</summary>
  CS_FIELD_PARAMS = 1;
  /// <summary>Field index of the "keep default" combo.</summary>
  CS_FIELD_KEEP = 2;
  /// <summary>The combo item that makes --keep-default.</summary>
  CS_KEEP_YES = 'Yes (only when last)';
  /// <summary>The combo item that leaves the default out of the declaration.</summary>
  CS_KEEP_NO = 'No';

type
  /// <summary>One parameter of a routine as the dialog shows it.</summary>
  TSigParam = record
    /// <summary>The declaration without the separator: 'const pText: string'.</summary>
    Decl: string;
    /// <summary>The parameter's name: 'pText'.</summary>
    Name: string;
  end;

  /// <summary>The routine the dialog opens on.</summary>
  TCsRoutine = record
    /// <summary>The --name value: the qualified name, with /N when the name is overloaded, or with the types when two overloads have the same
    /// number of parameters.</summary>
    Target: string;
    /// <summary>The current parameters, in order.</summary>
    Params: TArray<TSigParam>;
    /// <summary>What the user should know about the choice; '' = nothing.</summary>
    Notice: string;
  end;

  /// <summary>The operation the grid describes.</summary>
  TCsOperation = (csNone, csAdd, csRemove, csReorder, csMixed);

/// <summary>The parameters of a routine from the index's signature column.</summary>
/// <param name="pSignature">'(const a, b: Integer; var c: string = ''x''): Boolean', ': Boolean' or ''.</param>
/// <returns>One entry per parameter, a group `a, b: T` split into `a: T` and `b: T`; empty without a parameter list.</returns>
/// <remarks>Semicolons and commas inside strings, parentheses and brackets do not split.</remarks>
function ParseSignatureParams(const pSignature: string): TArray<TSigParam>;  // dl:ok unused-public-symbol@53d9 -- public as the test seam: DLTester area v210f12 calls it (not a member of this project's index)

/// <summary>The grid value of a parameter list: one row per parameter, declaration then an empty call-site cell.</summary>
/// <param name="pParams">The parameters.</param>
/// <returns>Rows joined by #10, cells by #9.</returns>
function ParamsToRows(const pParams: TArray<TSigParam>): string;  // dl:ok unused-public-symbol@b8ac -- public as the test seam: DLTester area v210f12 calls it (not a member of this project's index)

/// <summary>Picks the routine the caret is on out of the output of `query --name X --exact --json`.</summary>
/// <param name="pJson">The query output (notes before the JSON array are skipped).</param>
/// <param name="pFile">The caret's file ('' = unknown).</param>
/// <param name="pLine">The caret's 1-based line (0 = unknown).</param>
/// <param name="pRoutine">The routine; valid only when the result is ''.</param>
/// <returns>'' on success; else why there is no routine (none found, not a routine, no JSON).</returns>
/// <remarks>Several routines of one name (overloads): the one whose declaration or body holds the caret, else the first, and Notice says
/// so. Its Target then ends in /N, N = its parameter count; when another routine of that qualified name has the same count, in its
/// parameter types: Run(Integer, string).</remarks>
function PickRoutine(const pJson, pFile: string; pLine: Integer; out pRoutine: TCsRoutine): string;

/// <summary>Which single operation the grid rows describe against the starting parameters.</summary>
/// <param name="pStart">The parameters the dialog opened with.</param>
/// <param name="pRows">The grid value (FieldValues form).</param>
/// <returns>csNone = unchanged; csAdd / csRemove / csReorder = exactly one operation; csMixed = more than one.</returns>
function ClassifyRows(const pStart: TArray<TSigParam>; const pRows: string): TCsOperation;  // dl:ok unused-public-symbol@6dc5 -- public as the test seam: DLTester area v210f12 calls it (not a member of this project's index)

/// <summary>Builds the dialog spec's fields, Compose and RowActions for one routine.</summary>
/// <param name="pSpec">The spec from NewIdeRefactorSpec; Fields, Compose and RowActions are set here.</param>
/// <param name="pRoutine">The routine and its starting parameters.</param>
procedure FillChangeSignatureSpec(var pSpec: TRefactorDialogSpec; const pRoutine: TCsRoutine);

implementation

uses
  System.SysUtils,
  System.Math,
  System.Classes,
  System.StrUtils,
  System.Generics.Collections,
  System.JSON;

const
  ROW_SEP = #10;
  CELL_SEP = #9;
  COL_PARAM = 'Parameter';
  COL_VALUE = 'Value at every call site (new parameter)';
  ROUTINE_KINDS: array[0..4] of string = ('procedure', 'function', 'method', 'constructor', 'destructor');

{ Splits at pSep outside strings and outside (), [] and <> -- depth 0 only. }
function SplitTop(const pText: string; pSep: Char): TArray<string>;
begin
  Result:= nil;
  var Depth:= 0;
  var InStr:= False;
  var Start:= 1;
  for var I:= 1 to Length(pText) do
  begin
    var C:= pText[I];
    if C = '''' then InStr:= not InStr
    else if InStr then Continue
    else if CharInSet(C, ['(', '[', '<']) then Inc(Depth)
    else if CharInSet(C, [')', ']', '>']) then Dec(Depth)
    else if (C = pSep) and (Depth = 0) then
    begin
      Result:= Result + [Copy(pText, Start, I - Start)];
      Start:= I + 1;
    end;
  end;
  Result:= Result + [Copy(pText, Start, MaxInt)];
end;

{ The text between the first '(' and its matching ')'; '' without a parameter list. }
function ParamListOf(const pSignature: string): string;
begin
  Result:= '';
  var Open:= Pos('(', pSignature);
  if (Open = 0) or Copy(pSignature, 1, Open - 1).Contains(':') then Exit;
  var Depth:= 0;
  var InStr:= False;
  for var I:= Open to Length(pSignature) do
  begin
    var C:= pSignature[I];
    if C = '''' then InStr:= not InStr
    else if InStr then Continue
    else if C = '(' then Inc(Depth)
    else if C = ')' then
    begin
      Dec(Depth);
      if Depth = 0 then Exit(Copy(pSignature, Open + 1, I - Open - 1));
    end;
  end;
end;

{ One `[attr] const a, b: T = d` group as one parameter per name. }
procedure AddGroup(var pParams: TArray<TSigParam>; const pGroup: string);
begin
  var Colon:= Pos(':', pGroup);
  var Names:= if Colon > 0 then Copy(pGroup, 1, Colon - 1) else pGroup;
  var Rest:= if Colon > 0 then Trim(Copy(pGroup, Colon + 1, MaxInt)) else '';
  var Prefix:= '';
  var List:= SplitTop(Names, ',');
  for var I:= 0 to High(List) do
  begin
    var Words:= Trim(List[I]).Split([' ', #9], TStringSplitOptions.ExcludeEmpty);
    if Length(Words) = 0 then Continue;
    var Name:= Words[High(Words)];
    if I = 0 then
    begin
      Prefix:= '';
      for var W:= 0 to High(Words) - 1 do Prefix:= Prefix + Words[W] + ' ';
    end;
    var P: TSigParam;
    P.Name:= Name;
    P.Decl:= Prefix + Name + (if Rest <> '' then ': ' + Rest else '');
    pParams:= pParams + [P];
  end;
end;

function ParseSignatureParams(const pSignature: string): TArray<TSigParam>;
begin
  Result:= nil;
  var Inner:= Trim(ParamListOf(pSignature));
  if Inner = '' then Exit;
  for var Group in SplitTop(Inner, ';') do
    if Trim(Group) <> '' then AddGroup(Result, Trim(Group));
end;

function ParamsToRows(const pParams: TArray<TSigParam>): string;
begin
  Result:= '';
  for var P in pParams do Result:= Result + (if Result = '' then '' else ROW_SEP) + P.Decl + CELL_SEP;
end;

{ The types of the parameters as change-signature takes them: `Integer, string`. }
function TypesOfParams(const pParams: TArray<TSigParam>): string;
begin
  var Types: TArray<string>:= nil;
  for var P in pParams do
  begin
    var Colon:= Pos(':', P.Decl);
    Types:= Types + [if Colon = 0 then '' else Trim(SplitTop(Copy(P.Decl, Colon + 1, MaxInt), '=')[0])];
  end;
  Result:= string.Join(', ', Types);
end;

function PickRoutine(const pJson, pFile: string; pLine: Integer; out pRoutine: TCsRoutine): string;
begin
  pRoutine:= Default(TCsRoutine);
  var From:= Pos('[', pJson);
  if From = 0 then Exit('no symbol of that name in the index (reindex the project?)');
  var Root:= TJSONObject.ParseJSONValue(Copy(pJson, From, MaxInt));
  try
    if Root is not TJSONArray then Exit('the index answer is not a symbol list');
    var Found:= TList<TJSONObject>.Create;
    try
      for var Item in TJSONArray(Root) do
        if (Item is TJSONObject) and MatchText(TJSONObject(Item).GetValue<string>('kind', ''), ROUTINE_KINDS) then
          Found.Add(TJSONObject(Item));
      if Found.Count = 0 then Exit('the name at the caret is not a procedure, function or method');
      var Pick:= Found[0];
      var AtCaret:= False;
      for var O in Found do
        if (pLine > 0) and SameText(O.GetValue<string>('file', ''), pFile)
          and (InRange(pLine, O.GetValue<Integer>('start_line', 0), O.GetValue<Integer>('end_line', 0))
          or InRange(pLine, O.GetValue<Integer>('impl_start_line', 0), O.GetValue<Integer>('impl_end_line', 0))) then
        begin
          Pick:= O;
          AtCaret:= True;
        end;
      pRoutine.Params:= ParseSignatureParams(Pick.GetValue<string>('signature', ''));
      pRoutine.Target:= Pick.GetValue<string>('qualified_name', '');
      var SameCount:= 0;
      for var O in Found do
        if SameText(O.GetValue<string>('qualified_name', ''), pRoutine.Target)
          and (Length(ParseSignatureParams(O.GetValue<string>('signature', ''))) = Length(pRoutine.Params)) then Inc(SameCount);
      if SameCount > 1 then pRoutine.Target:= pRoutine.Target + '(' + TypesOfParams(pRoutine.Params) + ')'
      else if Found.Count > 1 then pRoutine.Target:= pRoutine.Target + '/' + IntToStr(Length(pRoutine.Params));
      if (Found.Count > 1) and not AtCaret then
        pRoutine.Notice:= Format('%d routines have this name and the caret is in none of them; the first one is shown. For another one put the caret in its declaration or body.', [Found.Count]);
      Result:= '';
    finally
      Found.Free;
    end;
  finally
    Root.Free;
  end;
end;

type
  { What the rows say, counted. }
  TRowReading = record
    Added: Integer;
    Removed: Integer;
    Reordered: Boolean;
    NewDecls: TArray<string>;
    NewValues: TArray<string>;
    NewAt: Integer;       // 1-based place of the first new row
    ExistingNames: TArray<string>; // the kept parameters in their new order
    Count: Integer;       // rows in all
    RemovedName: string;
  end;

function ReadRows(const pStart: TArray<TSigParam>; const pRows: string): TRowReading;
begin
  Result:= Default(TRowReading);
  var Seen:= TList<Integer>.Create;   // start index of each kept row, in row order
  try
    var Used:= TList<Integer>.Create;
    try
      var Place:= 0;
      for var Row in pRows.Split([#13#10, #10], TStringSplitOptions.ExcludeEmpty) do
      begin
        var Cells:= Row.Split([CELL_SEP]);
        var Decl:= Trim(Cells[0]);
        var Value:= if Length(Cells) > 1 then Trim(Cells[1]) else '';
        if (Decl = '') and (Value = '') then Continue;
        Inc(Place);
        var At:= -1;
        for var I:= 0 to High(pStart) do
          if (pStart[I].Decl = Decl) and not Used.Contains(I) then
          begin
            At:= I;
            Break;
          end;
        if At >= 0 then
        begin
          Used.Add(At);
          Seen.Add(At);
          Result.ExistingNames:= Result.ExistingNames + [pStart[At].Name];
        end
        else
        begin
          Inc(Result.Added);
          if Result.Added = 1 then Result.NewAt:= Place;
          Result.NewDecls:= Result.NewDecls + [Decl];
          Result.NewValues:= Result.NewValues + [Value];
        end;
      end;
      Result.Count:= Place;
      for var I:= 0 to High(pStart) do
        if not Used.Contains(I) then
        begin
          Inc(Result.Removed);
          if Result.Removed = 1 then Result.RemovedName:= pStart[I].Name;
        end;
      for var K:= 1 to Seen.Count - 1 do
        if Seen[K] < Seen[K - 1] then Result.Reordered:= True;
    finally
      Used.Free;
    end;
  finally
    Seen.Free;
  end;
end;

function OperationOf(const pReading: TRowReading): TCsOperation;
begin
  var Kinds:= Ord(pReading.Added > 0) + Ord(pReading.Removed > 0) + Ord(pReading.Reordered);
  if Kinds = 0 then Exit(csNone);
  if (Kinds > 1) or (pReading.Added > 1) or (pReading.Removed > 1) then Exit(csMixed);
  if pReading.Added > 0 then Result:= csAdd
  else if pReading.Removed > 0 then Result:= csRemove
  else Result:= csReorder;
end;

function ClassifyRows(const pStart: TArray<TSigParam>; const pRows: string): TCsOperation;
begin
  Result:= OperationOf(ReadRows(pStart, pRows));
end;

function MixedText(const pReading: TRowReading): string;
begin
  var Parts: TArray<string>:= nil;
  if pReading.Added > 0 then Parts:= Parts + [Format('%d added', [pReading.Added])];
  if pReading.Removed > 0 then Parts:= Parts + [Format('%d removed', [pReading.Removed])];
  if pReading.Reordered then Parts:= Parts + ['moved'];
  Result:= string.Join(', ', Parts);
end;

{ The arguments of an add; the error text when the new row is not a declaration plus a call-site value. }
function AddArgs(const pReading: TRowReading; const pRoutine: string; pKeep: Boolean; out pArgs: TArray<string>): string;
begin
  pArgs:= nil;
  var Decl:= pReading.NewDecls[0];
  Result:= '';
  if Decl = '' then Result:= 'The new row needs a declaration, e.g. pTag: string.'
  else if Decl.Contains('=') then
    Result:= 'Write the new parameter without "= default"; the default goes in the call-site column (and "Keep default" for the declaration).'
  else if pReading.NewValues[0] = '' then Result:= 'Type the value every existing call receives in the call-site column of the new row.';
  if Result <> '' then Exit;
  pArgs:= ['--name', pRoutine, '--add', Decl + '=' + pReading.NewValues[0]];
  if pReading.NewAt < pReading.Count then pArgs:= pArgs + ['--position', IntToStr(pReading.NewAt)];
  if pKeep then pArgs:= pArgs + ['--keep-default'];
end;

{ The arguments of the one operation; the error text when the rows are not exactly one valid operation. }
function ComposeArgs(const pStart: TArray<TSigParam>; const pValues: TArray<string>; out pArgs: TArray<string>): string;
begin
  pArgs:= nil;
  var Routine:= if Length(pValues) > CS_FIELD_ROUTINE then Trim(pValues[CS_FIELD_ROUTINE]) else '';
  if Routine = '' then Exit('Fill in Routine first.');
  var Rows:= if Length(pValues) > CS_FIELD_PARAMS then pValues[CS_FIELD_PARAMS] else '';
  var Keep:= (Length(pValues) > CS_FIELD_KEEP) and (pValues[CS_FIELD_KEEP] = CS_KEEP_YES);
  var R:= ReadRows(pStart, Rows);
  case OperationOf(R) of
    csNone:
      Exit('Change one parameter first: Add, Remove, Up or Down -- then Preview.');
    csMixed:
      Exit('One change per Apply (' + MixedText(R) + '): the verb plans one operation at a time. Press Reset, make a single '
        + 'change, Preview and Apply it; then open the dialog again for the next.');
    csAdd:
      Exit(AddArgs(R, Routine, Keep, pArgs));
    csRemove:
      pArgs:= ['--name', Routine, '--remove', R.RemovedName];
  else
    pArgs:= ['--name', Routine, '--order', string.Join(',', R.ExistingNames)];
  end;
  Result:= '';
end;

{ The row buttons for the grid state; pRow is the selected row among the non-empty rows. }
function ActionsFor(const pStart: TArray<TSigParam>; const pRows: string; pRow: Integer): TRowActions;
begin
  var R:= ReadRows(pStart, pRows);
  var Has:= pRow >= 0;
  var IsNew:= False;
  if Has then
  begin
    var Rows:= pRows.Split([#13#10, #10], TStringSplitOptions.ExcludeEmpty);
    if pRow <= High(Rows) then
    begin
      var Decl:= Trim(Rows[pRow].Split([CELL_SEP])[0]);
      IsNew:= True;
      for var P in pStart do
        if P.Decl = Decl then IsNew:= False;
    end;
  end;
  Result:= [];
  case OperationOf(R) of
    csNone:
      begin
        Result:= [raAdd];
        if Has then Result:= Result + [raRemove, raUp, raDown];
      end;
    csAdd:
      begin
        Result:= [raReset];
        if Has and IsNew then Result:= Result + [raRemove, raUp, raDown];
      end;
    csReorder:
      begin
        Result:= [raReset];
        if Has then Result:= Result + [raUp, raDown];
      end;
  else
    Result:= [raReset];
  end;
end;

procedure FillChangeSignatureSpec(var pSpec: TRefactorDialogSpec; const pRoutine: TCsRoutine);
begin
  if pRoutine.Notice <> '' then pSpec.Notice:= pRoutine.Notice;
  var Start:= pRoutine.Params;
  var Grid: TRefactorField;
  Grid:= Default(TRefactorField);
  Grid.Caption:= 'Parameters';
  Grid.Kind:= rfkGrid;
  Grid.Columns:= [COL_PARAM, COL_VALUE];
  Grid.Value:= ParamsToRows(Start);
  Grid.RowButtons:= True;
  Grid.LockInitialRows:= True;
  var Keep: TRefactorField;
  Keep:= Default(TRefactorField);
  Keep.Caption:= 'Keep default';
  Keep.Kind:= rfkCombo;
  Keep.Items:= [CS_KEEP_NO, CS_KEEP_YES];
  Keep.Value:= CS_KEEP_NO;
  pSpec.Fields:= [TRefactorField.Edit('Routine', '--name', pRoutine.Target, True), Grid, Keep];
  pSpec.Compose:=
    function(const pValues: TArray<string>; out pArgs: TArray<string>): string
    begin
      Result:= ComposeArgs(Start, pValues, pArgs);
    end;
  pSpec.RowActions:=
    function(const pValues: TArray<string>; pRow: Integer): TRowActions
    begin
      Result:= ActionsFor(Start, if Length(pValues) > CS_FIELD_PARAMS then pValues[CS_FIELD_PARAMS] else '', pRow);
    end;
end;

end.
