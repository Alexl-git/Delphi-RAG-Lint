unit DLT.T3s1.FoldresLibreceivers;

/// <summary>Twin of run_v163_FOLDRES_libreceivers.ps1 (1.63 FOLD-RES F5, G-79): a member on a SUBSCRIPTED library-typed receiver binds to the library (DS.Fields[0].AsString, AParams[0].AsString, AParams.Items[1].Name, Comp.Components[0].Name, DS.Arr[0].AsString, a chain that subscripts twice); refs.external_target is the library member's qualified name. Negative twins: a generic default property (H.GL[0].Name), a missing member and a member typed by the library type's own generic parameter stay unbound; a generic ARGUMENT does not block the step.</summary>
/// <remarks>Same 15 checks as the runner (2 index checks, 7 line checks, the line-30 middle step, 5 negative twins / line 34 -> 15 tests). Fixture read in place from tests\fixtures\v163-foldres\libreceivers (lib\ is indexed as the library store of app\, a scratch DB, never a real library DB). The engine is SPAWNED; refs are read with `sql --json`; a NULL external_target reads as an empty cell. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_FOLDRES_libreceivers.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1FoldresLibreceiversTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1FoldresLibreceiversCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  WantLines: array[0..6] of Integer = (25, 26, 27, 28, 29, 30, 33);
  WantNames: array[0..6] of string = ('AsString', 'AsString', 'Name', 'Name', 'AsString', 'AsString', 'AsString');
  WantTargets: array[0..6] of string = ('LrLib.TLrField.AsString', 'LrLib.TLrParam.AsString', 'LrLib.TLrParam.Name', 'LrLib.TLrComponent.Name',
    'LrLib.TLrField.AsString', 'LrLib.TLrField.AsString', 'LrLib.TLrField.AsString');
  WantDescr: array[0..6] of string = ('DS.Fields[0].AsString (member of a library type, then its default property)', 'AParams[0].AsString (a library-typed parameter, default property)',
    'AParams.Items[1].Name (indexed default property by name)', 'Comp.Components[0].Name (indexed, not default)', 'DS.Arr[0].AsString (TArray<TLrField> member)',
    'DS.Fields[0].DataSet.Fields[1].AsString (two subscripts)', 'POSITIVE CONTROL: DS.FieldByName(..).AsString');

var
  Ids: TArray<string>;

/// <summary>Check name of one line check, as the runner prints it.</summary>
function LineId(pI: Integer): string;
begin
  Result:= Format('line %d: %s -> %s', [WantLines[pI], WantDescr[pI], WantTargets[pI]]);  // dl:ok index-possibly-out-of-range@4975 -- REVIEWED 2026-12-05 DTEST3: parallel arrays of equal length, index comes from a caller loop over the same constant array
end;

/// <summary>Index of the LAST row of a line; -1 when none (the runner's LastAt).</summary>
function LastAt(const pRows: TTwinRows; pLine: Integer): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to pRows.Count - 1 do
    if StrToIntDef(pRows.Cell(I, 'l'), -1) = pLine then
      Result:= I;
end;

procedure TDLT3s1FoldresLibreceiversTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1foldres');
  try
    var Src: string:= TDLPaths.Repo('tests\fixtures\v163-foldres\libreceivers');
    TDirectory.CreateDirectory(Fx.P('lib'));
    TDirectory.CreateDirectory(Fx.P('app'));
    for var F: string in TDirectory.GetFiles(Src + '\lib') do
      TFile.Copy(F, Fx.P('lib\' + ExtractFileName(F)));
    for var F: string in TDirectory.GetFiles(Src + '\app') do
      TFile.Copy(F, Fx.P('app\' + ExtractFileName(F)));
    var Lib: string:= Fx.P('lib.sqlite');
    var Db: string:= Fx.P('app.sqlite');
    var Li: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib, '--library-db', 'none']);
    FRec.Add('library stub indexes', Li.ExitCode = 0, Li.Both);
    var Ai: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('app'), '--db', Db, '--library-db', Lib]);
    FRec.Add('project indexes against the stub library', Ai.ExitCode = 0, Ai.Both);

    var Rows: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT r.start_line AS l, r.start_col AS c, r.name_text AS n, r.external_target AS x FROM refs r ' +
      'JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%LrUse.pas'' AND r.kind IN (''member-access'', ''call'') ' +
      'AND r.start_line BETWEEN 25 AND 36 ORDER BY r.start_line, r.start_col');
    for var K: Integer:= 0 to High(WantLines) do
    begin
      var R: Integer:= LastAt(Rows, WantLines[K]);
      FRec.Add(LineId(K), (R >= 0) and SameText(Rows.Cell(R, 'n'), WantNames[K]) and SameText(Rows.Cell(R, 'x'), WantTargets[K]),
        'got: ' + (if R >= 0 then Rows.Cell(R, 'n') + ' -> ' + Rows.Cell(R, 'x') else 'no row'));
    end;
    var MidN: Integer:= 0;
    var Mid: Integer:= -1;
    for var I: Integer:= 0 to Rows.Count - 1 do
      if (StrToIntDef(Rows.Cell(I, 'l'), -1) = 30) and SameText(Rows.Cell(I, 'n'), 'DataSet') then  // dl:ok magic-literal@4d12 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      begin
        Inc(MidN);
        Mid:= I;
      end;
    FRec.Add('line 30: the middle step DataSet binds to LrLib.TLrField.DataSet', (MidN = 1) and SameText(Rows.Cell(Mid, 'x'), 'LrLib.TLrField.DataSet'), 'got: ' + IntToStr(MidN) + ' rows');
    var G: Integer:= LastAt(Rows, 31);  // dl:ok large-magic-number@f1c0, magic-literal@f1c0 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('NEGATIVE TWIN line 31: H.GL[0].Name (generic default property) stays unbound -- never LrLib.T.Name', (G >= 0) and SameText(Rows.Cell(G, 'n'), 'Name') and (Rows.Cell(G, 'x') = ''), 'got: ' + (if G >= 0 then Rows.Cell(G, 'x') else 'no row'));
    var M: Integer:= LastAt(Rows, 32);  // dl:ok magic-literal@88c9 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('NEGATIVE TWIN line 32: DS.Fields[0].Missing (no such member) stays unbound', (M >= 0) and SameText(Rows.Cell(M, 'n'), 'Missing') and (Rows.Cell(M, 'x') = ''), 'got: ' + (if M >= 0 then Rows.Cell(M, 'x') else 'no row'));
    var En: Integer:= LastAt(Rows, 34);  // dl:ok large-magic-number@03b2, magic-literal@03b2 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('line 34: GL.GetEnumerator.Index -> LrLib.TLrEnum.Index (a generic ARGUMENT does not block the step)', (En >= 0) and SameText(Rows.Cell(En, 'n'), 'Index') and SameText(Rows.Cell(En, 'x'), 'LrLib.TLrEnum.Index'), 'got: ' + (if En >= 0 then Rows.Cell(En, 'x') else 'no row'));  // dl:ok duplicate-code@20c4 -- REVIEWED 2026-12-05 DTEST3: parallel negative-twin checks mirror the runner per-line Check lines
    var Cu: Integer:= LastAt(Rows, 35);  // dl:ok large-magic-number@8c54, magic-literal@8c54 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('NEGATIVE TWIN line 35: GL.GetEnumerator.Current.Name (Current: T) stays unbound', (Cu >= 0) and SameText(Rows.Cell(Cu, 'n'), 'Name') and (Rows.Cell(Cu, 'x') = ''), 'got: ' + (if Cu >= 0 then Rows.Cell(Cu, 'x') else 'no row'));
    var Ar: Integer:= LastAt(Rows, 36);  // dl:ok large-magic-number@900a, magic-literal@900a -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('NEGATIVE TWIN line 36: GL.Arr[0].Name (Arr: TArray<T>) stays unbound', (Ar >= 0) and SameText(Rows.Cell(Ar, 'n'), 'Name') and (Rows.Cell(Ar, 'x') = ''), 'got: ' + (if Ar >= 0 then Rows.Cell(Ar, 'x') else 'no row'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1FoldresLibreceiversTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1FoldresLibreceiversTest.T1FoldresLibreceiversCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  Ids:= ['library stub indexes', 'project indexes against the stub library'];
  for var K: Integer:= 0 to High(WantLines) do
    Ids:= Ids + [LineId(K)];
  Ids:= Ids + ['line 30: the middle step DataSet binds to LrLib.TLrField.DataSet',
    'NEGATIVE TWIN line 31: H.GL[0].Name (generic default property) stays unbound -- never LrLib.T.Name',
    'NEGATIVE TWIN line 32: DS.Fields[0].Missing (no such member) stays unbound',
    'line 34: GL.GetEnumerator.Index -> LrLib.TLrEnum.Index (a generic ARGUMENT does not block the step)',
    'NEGATIVE TWIN line 35: GL.GetEnumerator.Current.Name (Current: T) stays unbound',
    'NEGATIVE TWIN line 36: GL.Arr[0].Name (Arr: TArray<T>) stays unbound'];
  TC4Registry.Add('T1FoldresLibreceiversCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT3s1FoldresLibreceiversTest);

end.
