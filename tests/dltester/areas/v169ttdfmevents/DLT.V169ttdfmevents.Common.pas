unit DLT.V169ttdfmevents.Common;

/// <summary>Shared helpers of the area v169ttdfmevents: scratch copies of the eventgen / gridwrite fixtures, a repository
/// with the field and event rows a test needs, text files as bytes.</summary>
/// <remarks>Everything is written below the test's own work folder; the fixtures are only read.</remarks>

interface

uses
  DLT.Engine;

type
  /// <summary>Scratch form, scratch repository and engine calls of one test.</summary>
  TDLGridEventsKit = record
    /// <summary>Work folder of the test.</summary>
    Dir: string;
    /// <summary>The repository file.</summary>
    Repo: string;
    /// <summary>The copied DFM and unit.</summary>
    Dfm: string;
    Pas: string;
    /// <summary>Copies a fixture form and makes an empty repository of the newest schema.</summary>
    /// <param name="pFolder">Folder below tests\fixtures\fieldrepo.</param>
    /// <param name="pUnit">Unit name of the form without extension.</param>
    /// <returns>The kit; Drop deletes its folder.</returns>
    class function New(const pFolder, pUnit: string): TDLGridEventsKit; static;
    /// <summary>Deletes the work folder.</summary>
    procedure Drop;
    /// <summary>Runs SQL statements on the repository.</summary>
    /// <param name="pSql">The statements, in order.</param>
    procedure Sql(const pSql: array of string);
    /// <summary>Stores the two grid event bodies of one field or unbound entry of table ORDERS (replaces the row).</summary>
    /// <param name="pField">FIELD_NAME.</param>
    /// <param name="pKind">FIELD_KIND (1 data, 10 unbound).</param>
    /// <param name="pText">GRID_DISPLAYTEXT_BODY; '' = NULL.</param>
    /// <param name="pDraw">GRID_DRAWCELL_BODY; '' = NULL.</param>
    procedure SetField(const pField: string; pKind: Integer; const pText, pDraw: string);
    /// <summary>Runs `repo VERB --repo R --dfm D` with more arguments.</summary>
    /// <param name="pVerb">gen-events, write-grid, read-grid, ...</param>
    /// <param name="pArgs">The other arguments.</param>
    /// <returns>Exit code and output.</returns>
    function Repo_(const pVerb: string; const pArgs: array of string): TDLRunResult;
    /// <summary>The unit text (one character per byte).</summary>
    function PasText: string;
    /// <summary>The DFM text (one character per byte).</summary>
    function DfmText: string;
    /// <summary>Writes the unit text (one byte per character).</summary>
    /// <param name="pText">The text.</param>
    procedure PutPas(const pText: string);
  end;

/// <summary>The text from the start marker of a DLFR region to the end of its end marker.</summary>
/// <param name="pText">Unit text.</param>
/// <param name="pId">Region id.</param>
/// <returns>The region; '' when the text has none.</returns>
function RegionOf(const pText, pId: string): string;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  FireDAC.Comp.Client,
  DRagLint.FieldRepo.Schema,
  DLT.Paths,
  DLT.WorkDir;

const
  FIXTURES = 'tests\fixtures\fieldrepo\';

function RegionOf(const pText, pId: string): string;
var
  VFirst, VLast: Integer;
  VEnd: string;
begin
  VEnd := '{$ENDREGION ''DLFR ' + pId + '''}';
  VFirst := pText.IndexOf('{$REGION ''DLFR ' + pId + ' ');
  VLast := pText.IndexOf(VEnd);
  Result := if (VFirst < 0) or (VLast < VFirst) then '' else pText.Substring(VFirst, VLast + Length(VEnd) - VFirst);
end;

function ReadBytesText(const pFile: string): string;
begin
  Result := TEncoding.ANSI.GetString(TFile.ReadAllBytes(pFile));
end;

function Literal(const pText: string): string;
begin
  Result := if pText = '' then 'NULL' else QuotedStr(pText);
end;

class function TDLGridEventsKit.New(const pFolder, pUnit: string): TDLGridEventsKit;
var
  VForm: string;
begin
  Result.Dir := TDLWorkDir.New('v169ttdfmevents');
  VForm := TPath.Combine(Result.Dir, 'form');
  TDirectory.Copy(TDLPaths.Repo(FIXTURES + pFolder), VForm);
  Result.Dfm := TPath.Combine(VForm, pUnit + '.dfm');
  Result.Pas := TPath.Combine(VForm, pUnit + '.pas');
  Result.Repo := TPath.Combine(Result.Dir, 'r.dlrepo');
  CreateRepository(Result.Repo);
end;

procedure TDLGridEventsKit.Drop;
begin
  TDLWorkDir.Drop(Dir);
end;

procedure TDLGridEventsKit.Sql(const pSql: array of string);
var
  VConn: TFDConnection;
  VSql: string;
begin
  VConn := OpenRepository(Repo, False);
  try
    VConn.ResourceOptions.MacroCreate := False;
    VConn.ResourceOptions.MacroExpand := False;
    VConn.ResourceOptions.ParamCreate := False;
    VConn.ResourceOptions.ParamExpand := False;
    VConn.ResourceOptions.EscapeExpand := False;
    for VSql in pSql do
      VConn.ExecSQL(VSql);
  finally
    VConn.Free;
  end;
end;

procedure TDLGridEventsKit.SetField(const pField: string; pKind: Integer; const pText, pDraw: string);
const
  UNBOUND = 10;
begin
  Sql(['DELETE FROM "DL_FIELDS_INFO" WHERE "FIELD_NAME" = ' + QuotedStr(pField),
    'INSERT INTO "DL_FIELDS_INFO" ("TABLE_NAME", "FIELD_NAME", "FIELD_KIND", "UNBOUND_KIND", "GRID_DISPLAYTEXT_BODY", '
    + '"GRID_DRAWCELL_BODY") VALUES (''ORDERS'', ' + QuotedStr(pField) + ', ' + IntToStr(pKind) + ', '
    + (if pKind = UNBOUND then (if pDraw = '' then '''text''' else '''graphic''') else 'NULL') + ', '
    + Literal(pText) + ', ' + Literal(pDraw) + ')']);
end;

function TDLGridEventsKit.Repo_(const pVerb: string; const pArgs: array of string): TDLRunResult;
var
  VArgs: TArray<string>;
  VArg: string;
begin
  VArgs := ['repo', pVerb, '--repo', Repo, '--dfm', Dfm];
  for VArg in pArgs do
    VArgs := VArgs + [VArg];
  Result := TDLEngine.Run(VArgs, Dir);
end;

function TDLGridEventsKit.PasText: string;
begin
  Result := ReadBytesText(Pas);
end;

function TDLGridEventsKit.DfmText: string;
begin
  Result := ReadBytesText(Dfm);
end;

procedure TDLGridEventsKit.PutPas(const pText: string);
begin
  TFile.WriteAllBytes(Pas, TEncoding.ANSI.GetBytes(pText));
end;

end.
