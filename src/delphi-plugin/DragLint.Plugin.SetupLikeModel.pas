unit DragLint.Plugin.SetupLikeModel;

{ 2.14, lane LIKETHAT314: what the dialog "Set Up Dataset and Grid Like" knows: the datasets of a form with their grids
  (`repo setup-like --list --json`), what the user chose, and the arguments of the run. No VCL, no ToolsAPI, no I/O. }

interface

const
  /// <summary>The sub-verb.</summary>
  SUB_SETUP_LIKE = 'setup-like';
  /// <summary>As a view: the grid is no part of the run.</summary>
  SL_NO_VIEW = 'none';
  /// <summary>The character sets the dialog offers; the command line takes every one Firebird has.</summary>
  SL_CHARSETS: array[0..12] of string = ('NONE', 'UTF8', 'WIN1250', 'WIN1251', 'WIN1252', 'WIN1253', 'WIN1254', 'WIN1255', 'WIN1256',
    'WIN1257', 'WIN1258', 'ISO8859_1', 'ISO8859_2');

type
  /// <summary>One dataset of a form.</summary>
  TSlDataset = record
    /// <summary>Component name.</summary>
    Name: string;
    /// <summary>Number of its persistent fields.</summary>
    FieldCount: Integer;
    /// <summary>The grid views that show it.</summary>
    Views: TArray<string>;
  end;

  /// <summary>One side of the run.</summary>
  TSlSide = record
    /// <summary>The .dfm file.</summary>
    Dfm: string;
    /// <summary>The dataset; '' = not chosen.</summary>
    Dataset: string;
    /// <summary>The grid view; SL_NO_VIEW = leave the grid alone; '' = not chosen.</summary>
    View: string;
  end;

  /// <summary>What the user chose.</summary>
  TSlRequest = record
    /// <summary>The finished dataset.</summary>
    Source: TSlSide;
    /// <summary>The dataset to set up.</summary>
    Target: TSlSide;
    /// <summary>Character set of the connection of the dataset to set up, NONE = it has none; '' = as the forms state it (2.16).</summary>
    Charset: string;
    /// <summary>What is missing or wrong, for the status line; '' = the plan can be made.</summary>
    /// <returns>One sentence.</returns>
    function Problem: string;
    /// <summary>The arguments of the run, without --apply and --select.</summary>
    /// <returns>For the command line behind `repo setup-like`; the plan id is the same with and without --json.</returns>
    function Args: string;
  end;

/// <summary>The arguments that name the datasets of a form.</summary>
/// <param name="pDfm">The .dfm file.</param>
/// <returns>With --json.</returns>
function SlListArgs(const pDfm: string): string;

/// <summary>The arguments that take the last run on a form back.</summary>
/// <param name="pDfm">The .dfm file.</param>
/// <returns>Without --json: the user reads the output.</returns>
function SlUndoArgs(const pDfm: string): string;

/// <summary>The file that shows that a run on a form can be taken back.</summary>
/// <param name="pDfm">The .dfm file.</param>
/// <returns>The path the engine uses.</returns>
function SlUndoFile(const pDfm: string): string;

/// <summary>Reads the output of a --list run.</summary>
/// <param name="pOutput">What the engine printed; text in front of the JSON is skipped.</param>
/// <param name="pDatasets">The datasets in the order of the form.</param>
/// <returns>'' or why there are none.</returns>
function ParseSlDatasets(const pOutput: string; out pDatasets: TArray<TSlDataset>): string;

/// <summary>The view to start with for a dataset.</summary>
/// <param name="pDataset">The dataset.</param>
/// <returns>The only view; SL_NO_VIEW when it has none; '' when the user has to choose.</returns>
function SlDefaultView(const pDataset: TSlDataset): string;

implementation

uses
  System.SysUtils,
  System.JSON;

const
  UNDO_EXTENSION = '.setup-like-undo.json'; // SetupLikeJournal of the engine

function SlListArgs(const pDfm: string): string;
begin
  Result := '--list --to "' + pDfm + '" --json';
end;

function SlUndoArgs(const pDfm: string): string;
begin
  Result := '--undo --to "' + pDfm + '"';
end;

function SlUndoFile(const pDfm: string): string;
begin
  Result := pDfm + UNDO_EXTENSION;
end;

function SlDefaultView(const pDataset: TSlDataset): string;
begin
  case Length(pDataset.Views) of
    0: Result := SL_NO_VIEW;
    1: Result := pDataset.Views[0];
  else
    Result := '';
  end;
end;

function ParseSlDatasets(const pOutput: string; out pDatasets: TArray<TSlDataset>): string;
var
  VRoot, VItem, VView: TJSONValue;
  VItems: TJSONArray;
  VOne: TSlDataset;
begin
  pDatasets := nil;
  Result := 'the list of datasets cannot be read: ' + Trim(pOutput);
  if pOutput.IndexOf('{') < 0 then
    Exit;
  VRoot := TJSONObject.ParseJSONValue(pOutput.Substring(pOutput.IndexOf('{')));
  try
    if (VRoot = nil) or not VRoot.TryGetValue<TJSONArray>('datasets', VItems) then
      Exit;
    for VItem in VItems do
    begin
      VOne := Default(TSlDataset);
      VOne.Name := VItem.GetValue<string>('name');
      VOne.FieldCount := VItem.GetValue<Integer>('fields');
      for VView in VItem.GetValue<TJSONArray>('views') do
        VOne.Views := VOne.Views + [VView.Value];
      pDatasets := pDatasets + [VOne];
    end;
  finally
    VRoot.Free;
  end;
  Result := if pDatasets = nil then 'the form has no dataset' else '';
end;

{ TSlRequest }

function TSlRequest.Problem: string;
begin
  Result := '';
  if Source.Dataset = '' then
    Exit('Choose the dataset that is finished.');
  if Target.Dataset = '' then
    Exit('Choose the dataset to set up.');
  if SameText(Source.Dfm, Target.Dfm) and SameText(Source.Dataset, Target.Dataset) then
    Exit('Source and target are the same dataset.');
  if (Source.View = '') or (Target.View = '') then
    Exit('Several grids show the dataset: choose one.');
end;

function TSlRequest.Args: string;
begin
  Result := Format('--from "%s" --dataset %s --view %s --to "%s" --to-dataset %s --to-view %s',
    [Source.Dfm, Source.Dataset, Source.View, Target.Dfm, Target.Dataset, Target.View]);
  if Charset <> '' then
    Result := Result + ' --charset ' + Charset;
end;

end.
