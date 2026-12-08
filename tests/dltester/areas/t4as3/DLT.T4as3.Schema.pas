unit DLT.T4as3.Schema;

/// <summary>Twin of run_schema.ps1: the `schema` verb dumps an indexed DB as JSON (schema_version, core tables with row_count and typed columns) and as text (schema_version line, one `table (N rows)` line per core table).</summary>
/// <remarks>Same 20 checks as the runner; the engine is SPAWNED and only STDOUT is read (diagnostic lines on stderr would corrupt the JSON, as the runner's note says). Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_schema.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3SchemaTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckJson(const pText: string);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1SchemaCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4as1.Common,
  DLT.T4as3.Common;

const
  CORE_TABLES: array[0..6] of string = ('files', 'symbols', 'refs', 'unit_uses', 'schema_meta', 'type_ancestors', 'type_helpers');
  TEXT_TABLES: array[0..4] of string = ('files', 'symbols', 'refs', 'unit_uses', 'schema_meta');

procedure TDLT4as3SchemaTest.CheckJson(const pText: string);
begin
  var J: TJSONValue:= nil;
  var B: Integer:= pText.IndexOf('{');
  if B >= 0 then
    J:= TJSONObject.ParseJSONValue(pText.Substring(B));
  try
    FRec.Add('--format json: output parses as JSON', J <> nil, pText);
    if J = nil then
      Exit;
    var Ver: TJSONValue:= J.FindValue('schema_version');
    FRec.Add('schema_version present and > 0', (Ver <> nil) and (StrToIntDef(Ver.Value, 0) > 0), 'schema_version=' + (if Ver = nil then '' else Ver.Value));
    var Names: TList<string>:= TList<string>.Create;
    try
      var FilesEntry: TJSONObject:= nil;
      var Tabs: TJSONValue:= J.FindValue('tables');
      if Tabs is TJSONArray then
        for var T: TJSONValue in TJSONArray(Tabs) do
        begin
          var N: string:= T.GetValue<string>('name', '');
          Names.Add(N);
          if (N = 'files') and (FilesEntry = nil) then
            FilesEntry:= T as TJSONObject;
        end;
      for var T: string in CORE_TABLES do
        FRec.Add('core table present: ' + T, Names.Contains(T), 'tables=' + string.Join(',', Names.ToArray));
      if FilesEntry = nil then
      begin
        FRec.Add('files: table entry found in dump', False);
        Exit;
      end;
      var RowCount: TJSONValue:= FilesEntry.GetValue('row_count');
      FRec.Add('files: row_count is present', RowCount <> nil, '');
      FRec.Add('files: row_count > 0 (2 fixture units indexed)', (RowCount <> nil) and (StrToIntDef(RowCount.Value, 0) > 0), 'row_count=' + (if RowCount = nil then '' else RowCount.Value));
      var Cols: TJSONValue:= FilesEntry.GetValue('columns');
      FRec.Add('files: columns array present and non-empty', (Cols is TJSONArray) and (TJSONArray(Cols).Count > 0), '');
      FRec.Add('files: columns carry a type field', (Cols is TJSONArray) and (TJSONArray(Cols).Count > 0) and (TJSONArray(Cols).Items[0].FindValue('type') <> nil), '');
    finally
      Names.Free;
    end;
  finally
    J.Free;
  end;
end;

procedure TDLT4as3SchemaTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3schema');
  try
    Fx.Put('uSchemaA.pas', TT4.Ln(['unit uSchemaA;', 'interface', 'uses uSchemaB;', 'function Foo(const AWidth: Integer): Boolean;', 'implementation',
      'function Foo(const AWidth: Integer): Boolean;', 'begin', '  Result := AWidth > 0;', 'end;', 'end.']));
    Fx.Put('uSchemaB.pas', TT4.Ln(['unit uSchemaB;', 'interface', 'function Bar: Integer;', 'implementation', 'function Bar: Integer;', 'begin', '  Result := 42;', 'end;', 'end.']));
    var Db: string:= Fx.P('schema.sqlite');
    TT4.Go(Fx, ['index', Fx.Work, '--db', Db]);
    CheckJson(TT4.Go(Fx, ['schema', '--db', Db, '--format', 'json']).StdOut);
    var Txt: TDLProcResult:= TT4.Go(Fx, ['schema', '--db', Db]);
    FRec.Add('text mode: exit code 0', Txt.ExitCode = 0, 'exit=' + IntToStr(Txt.ExitCode));
    FRec.Add('text mode: prints schema_version line', TT43.Rx(Txt.StdOut, 'schema_version:\s*\d+'), Txt.StdOut);
    for var T: string in TEXT_TABLES do
      FRec.Add('text mode: table line for ' + T + ' with row count', TT43.Rx(Txt.StdOut, TRegEx.Escape(T) + '\s*\(\d+\s*rows\)'), Txt.StdOut);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3SchemaTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3SchemaTest.T1SchemaCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CoreIds: TArray<string>;
begin
  Result:= nil;
  for var T: string in CORE_TABLES do
    Result:= Result + ['core table present: ' + T];
end;

function TextIds: TArray<string>;
begin
  Result:= nil;
  for var T: string in TEXT_TABLES do
    Result:= Result + ['text mode: table line for ' + T + ' with row count'];
end;

function AllIds: TArray<string>;
begin
  Result:= ['--format json: output parses as JSON', 'schema_version present and > 0'];
  Result:= Result + CoreIds;
  Result:= Result + ['files: row_count is present', 'files: row_count > 0 (2 fixture units indexed)', 'files: columns array present and non-empty', 'files: columns carry a type field',
    'text mode: exit code 0', 'text mode: prints schema_version line'];
  Result:= Result + TextIds;
end;

initialization
  TC4Registry.Add('T1SchemaCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4as3SchemaTest);

end.