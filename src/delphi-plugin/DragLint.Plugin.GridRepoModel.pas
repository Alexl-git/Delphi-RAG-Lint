unit DragLint.Plugin.GridRepoModel;

{ 1.60 lane FR-MENU: the pure part of the grid rows of drag-lint > Field Repository (Read from Grid or Layout, Read from
  All Grids on This Form, Write to Grid or Layout...). The command lines of `repo read-grid` / `repo write-grid`, the
  reading of the grid views out of their --json output, and the view pick. No VCL, no ToolsAPI, no I/O: the console
  runner tests\plugin\gridrepo\GridRepoModelTests.dpr pins it. The IDE part lives in DragLint.Plugin.Cmd.FieldRepo. }

interface

uses
  DragLint.Plugin.FieldSelectModel;

const
  /// <summary>Sub-verb of the read rows.</summary>
  SUB_READ_GRID = 'read-grid';
  /// <summary>Sub-verb of the write row.</summary>
  SUB_WRITE_GRID = 'write-grid';

/// <summary>The arguments of one grid sub-verb.</summary>
/// <param name="pSub">SUB_READ_GRID or SUB_WRITE_GRID.</param>
/// <param name="pDfm">The form's .dfm on disk.</param>
/// <param name="pView">The view; '' = every grid (read only).</param>
/// <param name="pJson">True = the dry run the dialog reads; False = the run that applies a --select file.</param>
/// <returns>`--dfm "x.dfm"`, then ` --from V` (read; no view = every grid) or ` --to V` (write), then ` --json` when pJson.</returns>
function GridArgs(const pSub, pDfm, pView: string; pJson: Boolean): string;

/// <summary>The grid views of a `repo read-grid --json` output.</summary>
/// <param name="pOutput">What the engine printed.</param>
/// <param name="pViews">Name = the view, DatasetClass = its class, TableName = its table ('' = unknown).</param>
/// <param name="pError">Why there are none; '' on success.</param>
/// <returns>True when the output is a read-grid object with a views array (which may be empty).</returns>
function ParseGridViews(const pOutput: string; out pViews: TArray<TFsDataset>; out pError: string): Boolean;
/// <summary>The columns a `repo write-grid --json` dry run says the view already has (`new` false).</summary>
/// <param name="pOutput">What the engine printed.</param>
/// <returns>The component names (the `column` key), in plan order; empty when the output is no write-grid plan.</returns>
function GridExistingColumns(const pOutput: string): TArray<string>;

/// <summary>The part of the designer selection that is a column of the view.</summary>
/// <param name="pSelected">Names of the components selected in the form designer.</param>
/// <param name="pExisting">GridExistingColumns of the dry run.</param>
/// <returns>The existing columns that are selected (any case; the plan's spelling), in selection order, no duplicates;
/// empty when none is.</returns>
function GridColumnsOfSelection(const pSelected, pExisting: TArray<string>): TArray<string>;

/// <summary>The `--columns` argument of write-grid.</summary>
/// <param name="pNames">The compared columns.</param>
/// <returns>` --columns "a,b"`; '' when there are none (no argument: the plan id stays the 1.61 one).</returns>
/// <remarks>The dry run and the apply run must pass the same list: the selection is part of the plan id.</remarks>
function GridColumnsArg(const pNames: TArray<string>): string;
implementation

uses
  System.SysUtils,
  System.JSON;

const
  KEY_VIEWS = 'views';

function ArgsOf(const pDfm, pTail: string; pJson: Boolean): string;
begin
  Result:= '--dfm "' + pDfm + '"' + pTail + (if pJson then ' --json' else '');
end;

function GridArgs(const pSub, pDfm, pView: string; pJson: Boolean): string;
begin
  Result:= ArgsOf(pDfm, if pSub <> SUB_READ_GRID then ' --to ' + pView else if pView = '' then '' else ' --from ' + pView, pJson);
end;

function ParseGridViews(const pOutput: string; out pViews: TArray<TFsDataset>; out pError: string): Boolean;
var
  Root: TJSONValue;
  List: TJSONArray;
  Item: TJSONValue;
  View: TFsDataset;
begin
  pViews:= nil;
  pError:= 'the engine printed no result: ' + Trim(pOutput);
  Root:= TJSONObject.ParseJSONValue(pOutput);
  try
    Result:= False;
    if Root is not TJSONObject then Exit;
    if not TJSONObject(Root).TryGetValue<TJSONArray>(KEY_VIEWS, List) then Exit;
    Result:= True;
    pError:= '';
    for Item in List do
    begin
      View:= Default(TFsDataset);
      View.Name:= Item.GetValue<string>('view', '');
      View.DatasetClass:= Item.GetValue<string>('class', '');
      View.TableName:= Item.GetValue<string>('table', '');
      pViews:= pViews + [View];
    end;
  finally
    Root.Free;
  end;
end;

function GridExistingColumns(const pOutput: string): TArray<string>;
var
  Root: TJSONValue;
  List: TJSONArray;
  Item: TJSONValue;
begin
  Result:= nil;
  Root:= TJSONObject.ParseJSONValue(pOutput);
  try
    if Root is not TJSONObject then Exit;
    if not TJSONObject(Root).TryGetValue<TJSONArray>('columns', List) then Exit;
    for Item in List do
      if not Item.GetValue<Boolean>('new', False) then Result:= Result + [Item.GetValue<string>('column', '')];
  finally
    Root.Free;
  end;
end;

function GridColumnsOfSelection(const pSelected, pExisting: TArray<string>): TArray<string>;
var
  Name, Column, Taken: string;
  Seen: Boolean;
begin
  Result:= nil;
  for Name in pSelected do
    for Column in pExisting do
    begin
      if not SameText(Name, Column) then Continue;
      Seen:= False;
      for Taken in Result do Seen:= Seen or (Taken = Column);
      if not Seen then Result:= Result + [Column];
    end;
end;

function GridColumnsArg(const pNames: TArray<string>): string;
begin
  Result:= (if Length(pNames) = 0 then '' else ' --columns "' + string.Join(',', pNames) + '"');
end;
end.
