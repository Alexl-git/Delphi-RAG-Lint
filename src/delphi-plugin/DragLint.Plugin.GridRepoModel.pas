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

end.
