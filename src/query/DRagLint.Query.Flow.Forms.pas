unit DRagLint.Query.Flow.Forms;

{ 2.7 -- the form files the index has no rows for: a binary .dfm (what Delphi 5 writes unless told otherwise) and one over the
  size limit of the indexer. `drag-lint flow` reads them from disk, so that a timer or an event of such a form has its handler. }

interface

uses
  DRagLint.V151.Api
  ;

type
  /// <summary>An event, Enabled or Interval of one component.</summary>
  TFlowFormProp = record
    /// <summary>Class of the form.</summary>
    RootClass: string;
    /// <summary>Name of the form.</summary>
    RootName: string;
    /// <summary>The component; the form itself when equal to RootName.</summary>
    ObjectName: string;
    /// <summary>Class of the component.</summary>
    ClassName: string;
    /// <summary>The component it stands in: the dataset of a field.</summary>
    ParentName: string;
    /// <summary>OnClick, Enabled, Interval ..</summary>
    Name: string;
    /// <summary>The value as written: the handler of an event.</summary>
    Value: string;
  end;

/// <summary>Reads every form file beside a unit of the project that has no rows in the index.</summary>
/// <param name="ACtx">The project.</param>
/// <param name="ARoots">Receives the form classes read here.</param>
/// <returns>The events and the Enabled and Interval values, in file order.</returns>
/// <remarks>Reads only. A file that is damaged or cannot be opened is left out: its class is then not in ARoots.</remarks>
function ReadUnindexedForms(const ACtx: TV151ProjectCtx; out ARoots: TArray<string>): TArray<TFlowFormProp>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Classes
  , System.IOUtils
  , System.Generics.Collections
  , DRagLint.Core.Interfaces
  , DRagLint.Core.Model
  , DRagLint.Core.Encoding
  , DRagLint.Parser.DFM
  , DRagLint.Refactor.Preview
  , DRagLint.V270.CallPaths
  ;

const
  EXT_PAS = '.pas';
  EXT_DFM = '.dfm';
  EVENT_PREFIX = 'On';
  STATE_PROPS: array[0..3] of string = ('Enabled', 'Interval', 'DataSet', 'FieldName');
  SQL_INDEXED = 'SELECT DISTINCT f.path FROM files f JOIN dfm_objects o ON o.file_id = f.id';

procedure ReadForm(const APath: string; ARows: TList<TFlowFormProp>; var ARoots: TArray<string>);
var
  LRow: TFlowFormProp;
begin
  var LBytes: TBytes;
  var LForm: TParseResult;
  try
    LBytes:= TSourceFile.ReadAllBytes(APath);
    if LBytes = nil then Exit;
    LBytes:= if IsBinaryDfmBytes(APath, LBytes) then TEncoding.UTF8.GetBytes(DfmBinaryText(LBytes)) else EnsureUtf8Bytes(LBytes);
    var LParser: IParser:= TDFMParser.Create;
    LForm:= LParser.Parse(LBytes, '');
  except  // dl:ok try-except-swallowed@66ef -- REVIEWED 2026-12-25 FLOW28: a locked or damaged form is reported to the user as not in the index
    on EStreamError do Exit;
    on EInOutError do Exit;
  end;
  if LForm.DfmObjects = nil then Exit;
  LRow.RootClass:= LForm.DfmObjects[0].ClassName;
  LRow.RootName:= LForm.DfmObjects[0].Name;
  ARoots:= ARoots + [LRow.RootClass];
  for var LProp: TDfmPropertyRow in ExtractDfmPropertyRowsFromBytes(LBytes) do
  begin
    if (LProp.ObjectOrdinal < 0) or not (StartsStr(EVENT_PREFIX, LProp.Name) or StartsStr('Before', LProp.Name) or StartsStr('After', LProp.Name) or MatchText(LProp.Name, STATE_PROPS)) then Continue;
    LRow.ObjectName:= LForm.DfmObjects[LProp.ObjectOrdinal].Name;
    LRow.ClassName:= LForm.DfmObjects[LProp.ObjectOrdinal].ClassName;
    LRow.ParentName:= LForm.DfmObjects[LProp.ObjectOrdinal].ParentName;
    LRow.Name:= LProp.Name;
    LRow.Value:= LProp.ValueText;
    ARows.Add(LRow);
  end;
end;

function ReadUnindexedForms(const ACtx: TV151ProjectCtx; out ARoots: TArray<string>): TArray<TFlowFormProp>;
begin
  ARoots:= nil;
  var LIndexed: TDictionary<string, Boolean>:= TDictionary<string, Boolean>.Create;
  var LRows: TList<TFlowFormProp>:= TList<TFlowFormProp>.Create;
  try
    PathQuery(ACtx, SQL_INDEXED,
      procedure(ARow: TArray<string>)
      begin
        LIndexed.AddOrSetValue(LowerCase(ARow[0]), True);
      end);
    for var LPath: string in ACtx.FilePaths do
    begin
      if not SameText(ExtractFileExt(LPath), EXT_PAS) then Continue;
      var LForm: string:= ChangeFileExt(LPath, EXT_DFM);
      if not LIndexed.ContainsKey(LowerCase(LForm)) and TFile.Exists(LForm) then ReadForm(LForm, LRows, ARoots);
    end;
    Result:= LRows.ToArray;
  finally
    LRows.Free;
    LIndexed.Free;
  end;
end;

end.
