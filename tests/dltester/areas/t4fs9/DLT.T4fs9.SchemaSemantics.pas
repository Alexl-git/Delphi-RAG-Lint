unit DLT.T4fs9.SchemaSemantics;

/// <summary>Twin of run_schema_semantics.ps1 (1.68 DTEST4F slice 9): `schema --format json` must carry what a column MEANS and what it may contain. Check 1: the document is ONE valid object; refs.kind and symbols.section enumerate their vocabulary (refs.kind keeps the five verified core values; symbols.section keeps the EMPTY value), symbols.parent_id says NEVER NULL, call_edges.confidence lists ambiguous and certain, and an undocumented column (call_edges.ref_id) carries neither description nor values. Check 2: every column the document says has a closed vocabulary is scanned with `sql` SELECT DISTINCT (limit 500) against a live index; the scan must not be truncated and the data must hold no value the document omits (a curated value the index does not contain is only a NOTE).</summary>
/// <remarks>Twin of run_schema_semantics.ps1, check for check. The runner's -DbFile defaults to the repo self-index; the twin indexes a small scratch fixture instead (the vocabularies come from the schema document, not from the data; the asymmetric data check holds on any index). The per-vocabulary checks are a LOOP in the runner (8 vocabularies on this schema: one label each for 'scan not truncated' and 'data holds no value the document omits', plus the fail-only 'name is identifier-shaped' and 'SELECT DISTINCT ran'); the twin runs the loop once and records ONE aggregate verdict per loop label whose detail names every failing column, and the positive control (at least 3 vocabularies) keeps the loop from passing vacuously. PowerShell string comparison is case-insensitive; so is the twin's. Engine calls are spawned processes. No real DB. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_schema_semantics.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9SchemaSemanticsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check label of the runner (a loop label is one test over the whole loop).</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T9SchemaCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.Math,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdOne = 'schema --format json is ONE valid object';
  IdRkEnum = 'refs.kind enumerates its vocabulary';
  IdRkCore = 'refs.kind still declares all five verified core values';
  IdSecEnum = 'symbols.section enumerates its vocabulary';
  IdSecEmpty = 'symbols.section keeps the EMPTY value (it is real, not a mistake)';
  IdParent = 'symbols.parent_id says it is never NULL';
  IdConf = 'call_edges.confidence enumerates ambiguous/certain';
  IdNeg = 'negative control: an undocumented column carries NO description';
  IdVocab = 'the schema document actually declares closed vocabularies';
  IdShape = '*.*: name is identifier-shaped';
  IdRan = '*.*: SELECT DISTINCT ran';
  IdTrunc = '*.*: the DISTINCT scan was not truncated';
  IdData = '*.*: the data holds NO value the document omits';
  MinVocab = 3;
  ScanLimit = '500';
  RawShow = 200;
  CoreKinds: array[0..4] of string = ('call', 'member-access', 'read', 'type_use', 'write');
  UnitA = 'unit uA;'#10'interface'#10'type'#10'  TA = class'#10'    procedure Run;'#10'  end;'#10'implementation'#10'procedure TA.Run;'#10'begin'#10'end;'#10'end.'#10;
  UnitB = 'unit uB;'#10'interface'#10'uses uA;'#10'procedure Go;'#10'implementation'#10'procedure Go;'#10'var'#10'  A: TA;'#10'begin'#10'  A := TA.Create;'#10'  A.Run;'#10'end;'#10'end.'#10;

type
  /// <summary>One closed vocabulary the schema document declares.</summary>
  TVocab = record
    Table: string;
    Column: string;
    Values: TArray<string>;
  end;

{ The member of an object, nil when absent or JSON null (PowerShell: $null). }
function Mem(pO: TJSONValue; const pKey: string): TJSONValue;
begin
  Result:= nil;
  if pO is TJSONObject then
    Result:= TJSONObject(pO).GetValue(pKey);
  if Result is TJSONNull then
    Result:= nil;
end;

function StrsOf(pV: TJSONValue): TArray<string>;
begin
  Result:= nil;
  if pV is TJSONArray then
    for var E: TJSONValue in TJSONArray(pV) do
      Result:= Result + [if E is TJSONNull then '' else E.Value];
end;

function HasText(const pList: TArray<string>; const pText: string): Boolean;
begin
  for var S: string in pList do
    if SameText(S, pText) then
      Exit(True);
  Result:= False;
end;

{ The runner's Col: the column object of a table, nil when the table or column is absent. }
function Col(pDoc: TJSONValue; const pTable, pColumn: string): TJSONValue;
begin
  Result:= nil;
  var Tables: TJSONValue:= Mem(pDoc, 'tables');
  if Tables is not TJSONArray then
    Exit;
  for var T: TJSONValue in TJSONArray(Tables) do
    if (Mem(T, 'name') <> nil) and SameText(Mem(T, 'name').Value, pTable) then
    begin
      var Cols: TJSONValue:= Mem(T, 'columns');
      if Cols is TJSONArray then
        for var C: TJSONValue in TJSONArray(Cols) do
          if (Mem(C, 'name') <> nil) and SameText(Mem(C, 'name').Value, pColumn) then
            Exit(C);
      Exit;
    end;
end;

function Vocabs(pDoc: TJSONValue): TArray<TVocab>;
begin
  Result:= nil;
  var Tables: TJSONValue:= Mem(pDoc, 'tables');
  if Tables is TJSONArray then
    for var T: TJSONValue in TJSONArray(Tables) do
    begin
      var Cols: TJSONValue:= Mem(T, 'columns');
      if Cols is TJSONArray then
        for var C: TJSONValue in TJSONArray(Cols) do
          if Mem(C, 'values') <> nil then
          begin
            var V: TVocab;
            V.Table:= Mem(T, 'name').Value;
            V.Column:= Mem(C, 'name').Value;
            V.Values:= StrsOf(Mem(C, 'values'));
            Result:= Result + [V];
          end;
    end;
end;

procedure TDLT4fs9SchemaSemanticsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-schema');
  var Doc: TJSONValue:= nil;
  try
    var Work: string:= Fx.Work;
    Fx.Put('src\uA.pas', UnitA);
    Fx.Put('src\uB.pas', UnitB);
    var Db: string:= TT4fDb.Guard(Fx.P('schema.sqlite'));
    TDLProcess.Run(TT3.Exe, ['index', Fx.P('src'), '--db', Db], Work);

    var Raw: string:= TDLProcess.Run(TT3.Exe, ['schema', '--db', Db, '--format', 'json'], Work).StdOut;
    var I: Integer:= Raw.IndexOf('{');
    if I >= 0 then
      Doc:= TJSONObject.ParseJSONValue(Raw.Substring(I));
    FRec.Add(IdOne, Doc <> nil, 'schema output: ' + Raw.Substring(0, Min(Length(Raw), RawShow)));
    if Doc = nil then
      Exit;

    // check 1: the document carries the curated semantics
    var RefKind: TJSONValue:= Col(Doc, 'refs', 'kind');
    FRec.Add(IdRkEnum, (RefKind <> nil) and (Mem(RefKind, 'values') <> nil));
    if (RefKind <> nil) and (Mem(RefKind, 'values') <> nil) then
    begin
      var Got: TArray<string>:= StrsOf(Mem(RefKind, 'values'));
      var Missing: string:= '';
      for var K: string in CoreKinds do
        if not HasText(Got, K) then
          Missing:= Missing + (if Missing = '' then '' else ',') + K;
      FRec.Add(IdRkCore, Missing = '', 'missing: ' + Missing + ' -- got: ' + string.Join(',', Got));
    end;

    var Sec: TJSONValue:= Col(Doc, 'symbols', 'section');
    FRec.Add(IdSecEnum, (Sec <> nil) and (Mem(Sec, 'values') <> nil));
    FRec.Add(IdSecEmpty, (Sec <> nil) and (Mem(Sec, 'values') <> nil) and HasText(StrsOf(Mem(Sec, 'values')), ''), 'got: ' + string.Join('|', StrsOf(Mem(Sec, 'values'))));

    var Par: TJSONValue:= Col(Doc, 'symbols', 'parent_id');
    FRec.Add(IdParent, (Par <> nil) and (Mem(Par, 'description') <> nil) and TRegEx.IsMatch(Mem(Par, 'description').Value, 'NEVER NULL', [roIgnoreCase]));

    var Conf: TJSONValue:= Col(Doc, 'call_edges', 'confidence');
    FRec.Add(IdConf, (Conf <> nil) and HasText(StrsOf(Mem(Conf, 'values')), 'ambiguous') and HasText(StrsOf(Mem(Conf, 'values')), 'certain'));

    // NEGATIVE CONTROL: the emitter must not blanket-attach prose to every column
    var Plain: TJSONValue:= Col(Doc, 'call_edges', 'ref_id');
    FRec.Add(IdNeg, (Plain <> nil) and (Mem(Plain, 'description') = nil) and (Mem(Plain, 'values') = nil), 'semantics must be curated, not blanket-applied');

    // check 2: every closed vocabulary vs SELECT DISTINCT
    var Voc: TArray<TVocab>:= Vocabs(Doc);
    FRec.Add(IdVocab, Length(Voc) >= MinVocab, 'found ' + IntToStr(Length(Voc)));
    var BadShape: string:= '';
    var BadRan: string:= '';
    var BadTrunc: string:= '';
    var BadData: string:= '';
    for var V: TVocab in Voc do
    begin
      if not (TRegEx.IsMatch(V.Table, '^[A-Za-z_][A-Za-z0-9_]*$') and TRegEx.IsMatch(V.Column, '^[A-Za-z_][A-Za-z0-9_]*$')) then
      begin
        BadShape:= BadShape + V.Table + '.' + V.Column + ' ';
        Continue;
      end;
      var Res: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--query', 'SELECT DISTINCT ' + V.Column + ' AS v FROM ' + V.Table, '--db', Db, '--json', '--limit', ScanLimit], Work);
      var Scan: TJSONValue:= nil;
      if Res.ExitCode = 0 then
        Scan:= TJSONObject.ParseJSONValue(Res.StdOut);
      try
        if Scan = nil then
        begin
          BadRan:= BadRan + V.Table + '.' + V.Column + ' (exit ' + IntToStr(Res.ExitCode) + ' / ' + Res.StdErr.Trim + ') ';
          Continue;
        end;
        if (Mem(Scan, 'truncated') is TJSONBool) and TJSONBool(Mem(Scan, 'truncated')).AsBoolean then
          BadTrunc:= BadTrunc + V.Table + '.' + V.Column + ' ';
        var Undoc: string:= '';
        if Mem(Scan, 'rows') is TJSONArray then
          for var Row: TJSONValue in TJSONArray(Mem(Scan, 'rows')) do
            if (Row is TJSONArray) and (TJSONArray(Row).Count > 0) and (TJSONArray(Row).Items[0] is not TJSONNull)
              and not HasText(V.Values, TJSONArray(Row).Items[0].Value) then
              Undoc:= Undoc + '''' + TJSONArray(Row).Items[0].Value + ''' ';
        if Undoc <> '' then
          BadData:= BadData + V.Table + '.' + V.Column + ' undocumented: ' + Undoc;
      finally
        Scan.Free;
      end;
    end;
    FRec.Add(IdShape, BadShape = '', 'refusing to inline: ' + BadShape);
    FRec.Add(IdRan, BadRan = '', BadRan);
    FRec.Add(IdTrunc, BadTrunc = '', 'a truncated scan cannot prove the vocabulary is complete: ' + BadTrunc);
    FRec.Add(IdData, BadData = '', BadData);
  finally
    Doc.Free;
    Fx.Free;
  end;
end;

procedure TDLT4fs9SchemaSemanticsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9SchemaSemanticsTest.T9SchemaCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T9SchemaCheck', [IdOne, IdRkEnum, IdRkCore, IdSecEnum, IdSecEmpty, IdParent, IdConf, IdNeg, IdVocab, IdShape, IdRan, IdTrunc, IdData]);
  TDUnitX.RegisterTestFixture(TDLT4fs9SchemaSemanticsTest);

end.
