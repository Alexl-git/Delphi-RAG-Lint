unit DRagLint.CLI.RepoRuntimeSources;

{ drag-lint 2.16 -- lane FIELDREPO316: `repo runtime-sources`, the report of DRagLint.FieldRepo.RuntimeSources. Reads the index and the
  units it names; writes nothing. }

interface

const
  /// <summary>This unit's part of the `repo` sub-verb list in the "use one of" message.</summary>
  /// <remarks>Starts with ', '.</remarks>
  REPO_RUNTIMESOURCES_SUBS = ', runtime-sources';

/// <summary>True for the sub-verb this unit runs: runtime-sources.</summary>
/// <param name="pSub">The `repo` sub-verb.</param>
/// <returns>True when RunRepoRuntimeSourcesVerb handles it.</returns>
function IsRepoRuntimeSourcesSub(const pSub: string): Boolean;

/// <summary>Runs `repo runtime-sources (--db INDEX | --project P)`: one line per data source, grid view or control that the program
/// connects in code, whose dataset it is, then the data sources nobody connects, then the counts.</summary>
/// <param name="pDbFile">The project index; '' = none was found.</param>
/// <param name="pJson">One object repo-runtime-sources/1 instead of text.</param>
/// <returns>0 = the report was printed, 1 = the index cannot be read or is too old, 2 = no index.</returns>
function RunRepoRuntimeSourcesVerb(const pDbFile: string; pJson: Boolean): Integer;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  FireDAC.Comp.Client,
  DRagLint.Storage.FileMembership,
  DRagLint.FieldRepo.RuntimeSources;

const
  EXIT_OK = 0;
  EXIT_FAIL = 1;
  EXIT_USAGE = 2;
  SUB_NAME = 'runtime-sources';
  JSON_SCHEMA = 'repo-runtime-sources/1';
  BUSY_MS = 5000;
  KIND_TEXTS: array[TRuntimeSourceKind] of string = ('view model', 'of', 'its own', 'a parameter or local variable', 'taken away', 'not clear');
  COUNT_TEXTS: array[TRuntimeSourceKind] of string = ('from view models', 'from another form or data module', 'of the class itself',
    'from a parameter or local variable', 'take it away (nil)', 'not clear');

function IsRepoRuntimeSourcesSub(const pSub: string): Boolean;
begin
  Result := SameText(pSub, SUB_NAME);
end;

function KindText(const pSource: TRuntimeSource): string;
begin
  Result := KIND_TEXTS[pSource.Kind];
  if pSource.Kind in [rskViewModel, rskForm] then
    Result := Result + ' ' + pSource.Owner;
  if (pSource.Kind = rskUnclear) and (pSource.Value = '') then
    Result := Result + ': the unit is not as the index knows it, index it again';
end;

function CountOf(const pSources: TArray<TRuntimeSource>; pKind: TRuntimeSourceKind): Integer;
var
  VSource: TRuntimeSource;
begin
  Result := 0;
  for VSource in pSources do
    if VSource.Kind = pKind then
      Inc(Result);
end;

procedure PrintText(const pSources: TArray<TRuntimeSource>; const pOpen: TArray<TOpenDataSource>);
var
  VSource: TRuntimeSource;
  VOne: TOpenDataSource;
  VKind: TRuntimeSourceKind;
begin
  for VSource in pSources do
    Writeln(Format('%s:%d: %s.%s := %s  [%s]', [VSource.FileName, VSource.Line, VSource.Component, VSource.Member,
      if VSource.Value = '' then '?' else VSource.Value, KindText(VSource)]));
  for VOne in pOpen do
    Writeln(Format('%s:%d: %s of %s gets no dataset that this index shows', [VOne.FileName, VOne.Line, VOne.Component, VOne.FormClass]));
  Writeln(Length(pSources), ' places connect a dataset or data source in code:');
  for VKind := Low(TRuntimeSourceKind) to High(TRuntimeSourceKind) do
    if CountOf(pSources, VKind) > 0 then
      Writeln('  ', CountOf(pSources, VKind), ' ', COUNT_TEXTS[VKind]);
  Writeln(Length(pOpen), ' data sources without a dataset in the form or in code');
end;

procedure PrintJson(const pSources: TArray<TRuntimeSource>; const pOpen: TArray<TOpenDataSource>);
var
  VRoot, VItem, VCounts: TJSONObject;
  VList: TJSONArray;
  VSource: TRuntimeSource;
  VOne: TOpenDataSource;
  VKind: TRuntimeSourceKind;
begin
  VRoot := TJSONObject.Create;
  try
    VRoot.AddPair('schema', JSON_SCHEMA);
    VCounts := TJSONObject.Create;
    VRoot.AddPair('counts', VCounts);
    for VKind := Low(TRuntimeSourceKind) to High(TRuntimeSourceKind) do
      VCounts.AddPair(RUNTIME_SOURCE_WORDS[VKind], TJSONNumber.Create(CountOf(pSources, VKind)));
    VList := TJSONArray.Create;
    VRoot.AddPair('places', VList);
    for VSource in pSources do
    begin
      VItem := TJSONObject.Create;
      VList.AddElement(VItem);
      VItem.AddPair('file', VSource.FileName);
      VItem.AddPair('line', TJSONNumber.Create(VSource.Line));
      VItem.AddPair('class', VSource.ClassName);
      VItem.AddPair('component', VSource.Component);
      VItem.AddPair('member', VSource.Member);
      VItem.AddPair('value', VSource.Value);
      VItem.AddPair('owner', VSource.Owner);
      VItem.AddPair('kind', RUNTIME_SOURCE_WORDS[VSource.Kind]);
    end;
    VList := TJSONArray.Create;
    VRoot.AddPair('open', VList);
    for VOne in pOpen do
    begin
      VItem := TJSONObject.Create;
      VList.AddElement(VItem);
      VItem.AddPair('file', VOne.FileName);
      VItem.AddPair('line', TJSONNumber.Create(VOne.Line));
      VItem.AddPair('form', VOne.FormClass);
      VItem.AddPair('component', VOne.Component);
    end;
    Writeln(VRoot.ToJSON);
  finally
    VRoot.Free;
  end;
end;

function RunRepoRuntimeSourcesVerb(const pDbFile: string; pJson: Boolean): Integer;
var
  VIndex: TFDConnection;
  VSources: TArray<TRuntimeSource>;
  VOpen: TArray<TOpenDataSource>;
begin
  if (pDbFile = '') or not TFile.Exists(pDbFile) then
  begin
    Writeln(ErrOutput, 'repo ', SUB_NAME, ': no project index; give --db <file> or --project <project file> with an index');
    Exit(EXIT_USAGE);
  end;
  VIndex := TFDConnection.Create(nil);
  try
    try
      ConnectReadOnly(VIndex, pDbFile, BUSY_MS);
      VSources := RuntimeSources(VIndex);
      VOpen := OpenDataSources(VIndex, VSources);
    except
      on E: Exception do
      begin
        Writeln(ErrOutput, 'repo ', SUB_NAME, ': the index cannot be read (one of an older drag-lint has to be made again): ', E.Message);
        Exit(EXIT_FAIL);
      end;
    end;
    if pJson then
      PrintJson(VSources, VOpen)
    else
      PrintText(VSources, VOpen);
    Result := EXIT_OK;
  finally
    VIndex.Free;
  end;
end;

end.
