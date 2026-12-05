unit DLT.T3s2.FoldresSubscript;

/// <summary>Twin of run_v163_FOLDRES_subscript.ps1 (1.63 FOLD-RES F6): the derived table ref_subscript_types types the whole subscripted designator `A[i]` (own dynamic array, own default property, member chain); the redundant-cast rule reads it. Positive control: `TFoo(ABox.Head)` fires on the older ref_types path; negative twins: a downcast `TBar(AArr[I])` and an element TObject stay silent.</summary>
/// <remarks>Same 17 checks as the runner (index, table, 5 typed rows, AObjs, no-row, no-row-outside, positive control, 4 firing lines, 2 negative twins -> 17 tests). Fixture tests\fixtures\v163-foldres\subscript is copied into a scratch folder, indexed with --library-db none; the index, `sql --json` and `lint-all` are SPAWNED. Category t3s2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v163_FOLDRES_subscript.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s2')]
  TDLT3s2FoldresSubscriptTest = class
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
    procedure T1FoldresSubscriptCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  TypedNames: array[0..4] of string = ('AArr', 'ABox', 'List', 'Items', 'AArr');
  TypedLines: array[0..4] of Integer = (18, 19, 20, 21, 22);

/// <summary>Index of the first row with the given ref name and line; -1 when none (the runner's RowAt).</summary>
function RowAt(const pRows: TTwinRows; const pName: string; pLine: Integer): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to pRows.Count - 1 do
    if SameText(pRows.Cell(I, 'n'), pName) and (StrToIntDef(pRows.Cell(I, 'l'), -1) = pLine) then
      Exit(I);
end;

/// <summary>Number of rows with the given ref name and line (the runner's RowAt count).</summary>
function RowsAt(const pRows: TTwinRows; const pName: string; pLine: Integer): Integer;
begin
  Result:= pRows.CountWhere(['n', pName, 'l', IntToStr(pLine)]);
end;

procedure TDLT3s2FoldresSubscriptTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s2foldsub');
  try
    Fx.CopyFixture('tests\fixtures\v163-foldres\subscript', 'src');
    var Db: string:= Fx.P('fs.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db, '--library-db', 'none']);
    FRec.Add('index exits 0', Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));

    var Tab: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT name FROM sqlite_master WHERE type = ''table'' AND name = ''ref_subscript_types''');
    FRec.Add('table ref_subscript_types exists', Tab.Count = 1, '');

    var Rows: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT r.name_text AS n, r.start_line AS l, s.type_qname AS q, s.type_symbol_id AS t ' +
      'FROM ref_subscript_types s JOIN refs r ON r.id = s.ref_id JOIN files f ON f.id = r.file_id ' +
      'WHERE f.path LIKE ''%FsUse.pas'' ORDER BY r.start_line');
    for var K: Integer:= 0 to High(TypedNames) do
    begin
      var N: Integer:= RowsAt(Rows, TypedNames[K], TypedLines[K]);
      var I: Integer:= RowAt(Rows, TypedNames[K], TypedLines[K]);
      FRec.Add(Format('%s[I] at line %d typed FsTypes.TFoo, with its id', [TypedNames[K], TypedLines[K]]),
        (N = 1) and (Rows.Cell(I, 'q') = 'FsTypes.TFoo') and (StrToInt64Def(Rows.Cell(I, 't'), 0) > 0), Format('rows=%d q=%s t=%s', [N, Rows.Cell(I, 'q'), Rows.Cell(I, 't')]));
    end;
    var O: Integer:= RowAt(Rows, 'AObjs', 23);  // dl:ok large-magic-number@1fec -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('AObjs[I] at line 23 typed TObject by text (library type, no id)',
      (RowsAt(Rows, 'AObjs', 23) = 1) and Rows.Cell(O, 'q').EndsWith('TObject') and (Rows.Cell(O, 't') = ''), Format('q=%s t=%s', [Rows.Cell(O, 'q'), Rows.Cell(O, 't')]));  // dl:ok large-magic-number@bd13 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    var None: Integer:= 0;
    var Ret: Integer:= 0;
    for var I: Integer:= 0 to Rows.Count - 1 do
    begin
      var L: Integer:= StrToIntDef(Rows.Cell(I, 'l'), 0);
      if MatchText(Rows.Cell(I, 'n'), ['F', 'I', 'Head', 'ABox']) and ((L = 17) or (L = 24) or (L = 25)) then  // dl:ok large-magic-number@6e1d, magic-literal@6e1d -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
        Inc(None);
      if L < 17 then  // dl:ok large-magic-number@189f, magic-literal@189f -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
        Inc(Ret);
    end;
    FRec.Add('no row for a ref without a subscript (I, F, ABox.Head)', None = 0, 'rows=' + IntToStr(None));
    FRec.Add('no row outside the subscript sites of FsUse', Ret = 0, 'rows=' + IntToStr(Ret));

    var Rc: TArray<Integer>:= nil;
    for var F: TTwinFind in TT3.Finds(Fx, ['lint-all', '--db', Db, '--enable', 'redundant-cast']) do
      if (F.Rule = 'redundant-cast') and SameText(F.FileName, 'FsUse.pas') then
        Rc:= Rc + [F.Line];
    var Det: string:= 'lines: ' + TT3.Show(Rc);
    FRec.Add('POSITIVE CONTROL: TFoo(ABox.Head) at line 24 fires (ref_types path)', TT3.Has(Rc, 24), Det);  // dl:ok magic-literal@fb37 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    for var Ln: Integer in [18, 19, 20, 21] do  // dl:ok large-magic-number@71a5, magic-literal@71a5 -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
      FRec.Add(Format('redundant-cast fires on the subscript operand at line %d', [Ln]), TT3.Has(Rc, Ln), Det);
    FRec.Add('NEGATIVE TWIN: TBar(AArr[I]) at line 22 is silent (a downcast)', not TT3.Has(Rc, 22), Det);  // dl:ok large-magic-number@dabb, magic-literal@dabb -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
    FRec.Add('NEGATIVE TWIN: TFoo(AObjs[I]) at line 23 is silent (element TObject)', not TT3.Has(Rc, 23), Det);  // dl:ok large-magic-number@07ee, magic-literal@07ee -- REVIEWED 2026-12-05 DTEST3: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s2FoldresSubscriptTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s2FoldresSubscriptTest.T1FoldresSubscriptCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FoldresSubscriptCheck', ['index exits 0', 'table ref_subscript_types exists',
    'AArr[I] at line 18 typed FsTypes.TFoo, with its id', 'ABox[I] at line 19 typed FsTypes.TFoo, with its id', 'List[I] at line 20 typed FsTypes.TFoo, with its id',
    'Items[I] at line 21 typed FsTypes.TFoo, with its id', 'AArr[I] at line 22 typed FsTypes.TFoo, with its id',
    'AObjs[I] at line 23 typed TObject by text (library type, no id)', 'no row for a ref without a subscript (I, F, ABox.Head)', 'no row outside the subscript sites of FsUse',
    'POSITIVE CONTROL: TFoo(ABox.Head) at line 24 fires (ref_types path)', 'redundant-cast fires on the subscript operand at line 18', 'redundant-cast fires on the subscript operand at line 19',
    'redundant-cast fires on the subscript operand at line 20', 'redundant-cast fires on the subscript operand at line 21',
    'NEGATIVE TWIN: TBar(AArr[I]) at line 22 is silent (a downcast)', 'NEGATIVE TWIN: TFoo(AObjs[I]) at line 23 is silent (element TObject)']);
  TDUnitX.RegisterTestFixture(TDLT3s2FoldresSubscriptTest);

end.
