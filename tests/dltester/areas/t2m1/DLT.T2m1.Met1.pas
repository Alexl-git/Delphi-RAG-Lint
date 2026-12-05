unit DLT.T2m1.Met1;

/// <summary>Twin of run_v156_MET1.ps1: the metrics verb (schema metrics/1): routine, unit, class and folder rows against symbol_facts, fan in / out, comment lines, parameters, repeated parameter groups, single heirs, flags and refusals, --in, --save / --trend, text and determinism over tests\fixtures\v156-met1.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_MET1.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1Met1Test = class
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
    procedure M1Met1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.Math,
  System.RegularExpressions,
  DLT.Engine;

/// <summary>A path of a JSON value; nil when missing.</summary>
function At(pRoot: TJSONValue; const pPath: string): TJSONValue;
begin
  Result:= (if pRoot = nil then nil else pRoot.FindValue(pPath));
end;

/// <summary>An integer by path; -999999 when missing or not a number.</summary>
function Num(pRoot: TJSONValue; const pPath: string): Integer;
begin
  var V: TJSONValue:= At(pRoot, pPath);
  Result:= (if V is TJSONNumber then TJSONNumber(V).AsInt else -999999);  // dl:ok large-magic-number@4146, magic-literal@4146 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
end;

/// <summary>Text by path; empty when missing or null.</summary>
function Str(pRoot: TJSONValue; const pPath: string): string;
begin
  var V: TJSONValue:= At(pRoot, pPath);
  Result:= (if (V = nil) or (V is TJSONNull) then '' else V.Value);
end;

/// <summary>A boolean by path; False when missing.</summary>
function Flag(pRoot: TJSONValue; const pPath: string): Boolean;
begin
  Result:= At(pRoot, pPath) is TJSONTrue;
end;

/// <summary>Length of an array by path; 0 when missing.</summary>
function ArrLen(pRoot: TJSONValue; const pPath: string): Integer;
begin
  var V: TJSONValue:= At(pRoot, pPath);
  Result:= (if V is TJSONArray then TJSONArray(V).Count else 0);
end;

/// <summary>The row of an array whose key equals a text (case-insensitive); nil when none.</summary>
function RowByKey(pRoot: TJSONValue; const pArr, pKey, pValue: string): TJSONObject;
begin
  Result:= nil;
  var V: TJSONValue:= At(pRoot, pArr);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if (E is TJSONObject) and SameText(Str(E, pKey), pValue) then
        Exit(TJSONObject(E));
end;

/// <summary>The row of an array by its name field.</summary>
function RowByName(pRoot: TJSONValue; const pArr, pName: string): TJSONObject;
begin
  Result:= RowByKey(pRoot, pArr, 'name', pName);
end;

/// <summary>The first row of an array whose name ends in a suffix; nil when none.</summary>
function RowBySuffix(pRoot: TJSONValue; const pArr, pSuffix: string): TJSONObject;
begin
  Result:= nil;
  var V: TJSONValue:= At(pRoot, pArr);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      if (E is TJSONObject) and Str(E, 'name').EndsWith(pSuffix, True) then
        Exit(TJSONObject(E));
end;

/// <summary>Elements of an array field joined by a separator; an element is read by a sub field, or as text when the sub field is empty.</summary>
function JoinArr(pRoot: TJSONValue; const pArr, pSub, pSep: string): string;
begin
  Result:= '';
  var V: TJSONValue:= At(pRoot, pArr);
  if V is TJSONArray then
    for var E: TJSONValue in TJSONArray(V) do
      Result:= Result + (if Result = '' then '' else pSep) + (if pSub = '' then E.Value else Str(E, pSub));
end;
procedure TDLT2m1Met1Test.SetupFixture;  // dl:ok cyclomatic-complexity@a4be, cognitive-complexity@6a2e -- REVIEWED 2026-12-04 DTEST2m: one-script twin: straight-line list of the runner checks
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mmet1');
  var Doc: TJSONValue:= nil;
  try
    Fx.CopyFixture('tests\fixtures\v156-met1', 'fx');
    var Db: string:= Fx.Db;
    TTwinKit.Eng(Fx, ['index', Fx.P('fx'), '--db', Db]);
    var Facts: TTwinRows:= TTwinKit.Sql(Fx, Db, 'SELECT s.id, s.qualified_name AS qn, f.cyclomatic, f.body_loc, p.kind AS pkind, fl.path FROM symbol_facts f JOIN symbols s ON s.id = f.symbol_id JOIN files fl ON fl.id = s.file_id LEFT JOIN symbols p ON p.id = s.parent_id', '100000');
    FRec.Add('VACUITY the fixture was indexed and has 16 routine facts', Facts.Count = 16, 'rows ' + IntToStr(Facts.Count));  // dl:ok magic-literal@ac10 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check

    // T0
    var R: TDLRunResult:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--json']);
    Doc:= TJSONObject.ParseJSONValue(R.StdOut);
    FRec.Add('T0 metrics --json answers with schema metrics/1', (R.ExitCode = 0) and (Doc <> nil) and (Str(Doc, 'schema') = 'metrics/1'), 'rc ' + IntToStr(R.ExitCode) + ' ' + R.StdErr.Trim);
    if Doc = nil then
      Exit;

    // T1
    var Bad: Integer:= 0;
    for var I: Integer:= 0 to Facts.Count - 1 do
    begin
      var Row: TJSONObject:= RowByKey(Doc, 'routines', 'symbol_id', Facts.Cell(I, 'id'));
      if (Row = nil) or (Num(Row, 'cyclomatic') <> StrToIntDef(Facts.Cell(I, 'cyclomatic'), -1)) or (Num(Row, 'body_loc') <> StrToIntDef(Facts.Cell(I, 'body_loc'), -1)) or not SameText(Str(Row, 'name'), Facts.Cell(I, 'qn')) then
        Inc(Bad);
    end;
    FRec.Add('T1 every symbol_facts routine has one row with its cyclomatic and body_loc', (Bad = 0) and (ArrLen(Doc, 'routines') = Facts.Count), 'mismatches ' + IntToStr(Bad) + ', rows ' + IntToStr(ArrLen(Doc, 'routines')));
    var Clamp: TJSONObject:= RowByName(Doc, 'routines', 'uMetUtil.Clamp');
    FRec.Add('T1 POSITIVE CONTROL Clamp has cyclomatic > 1 and body_loc > 1', (Clamp <> nil) and (Num(Clamp, 'cyclomatic') > 1) and (Num(Clamp, 'body_loc') > 1), 'cyclomatic ' + IntToStr(Num(Clamp, 'cyclomatic')));
    FRec.Add('T1 a routine row covers itself', (Clamp <> nil) and (Num(Clamp, 'routines') = 1) and (Str(Clamp, 'level') = 'routine') and (Num(Clamp, 'cyclomatic_max') = Num(Clamp, 'cyclomatic')) and (Str(Clamp, 'parent') = 'uMetUtil') and (Num(Clamp, 'line') > 1), 'parent ' + Str(Clamp, 'parent'));  // dl:ok boolean-expression-complexity@da45 -- REVIEWED 2026-12-04 DTEST2m: conjunction of the runner check conditions

    // T2
    var SumCyc: Integer:= 0;
    var MaxCyc: Integer:= 0;
    var SumBody: Integer:= 0;
    var SumAll: Integer:= 0;
    for var I: Integer:= 0 to Facts.Count - 1 do
      if Facts.Cell(I, 'path').EndsWith('uMetCalc.pas', True) then
      begin
        var Cy: Integer:= StrToIntDef(Facts.Cell(I, 'cyclomatic'), 0);
        var Bl: Integer:= StrToIntDef(Facts.Cell(I, 'body_loc'), 0);
        Inc(SumCyc, Cy);
        MaxCyc:= Max(MaxCyc, Cy);
        Inc(SumAll, Bl);
        var PK: string:= Facts.Cell(I, 'pkind');
        if not (SameText(PK, 'function') or SameText(PK, 'procedure') or SameText(PK, 'method')) then
          Inc(SumBody, Bl);
      end;
    var Calc: TJSONObject:= RowByName(Doc, 'units', 'uMetCalc');
    var UnitNames: string:= '';
    for var V: TJSONValue in (Doc.FindValue('units') as TJSONArray) do
      UnitNames:= UnitNames + (if UnitNames = '' then '' else ',') + Str(V, 'name');
    FRec.Add('T2 three unit rows, by name', UnitNames = 'uMetCalc,uMetShapes,uMetUtil', UnitNames);
    FRec.Add('T2 uMetCalc = sum of its 7 routines', (Calc <> nil) and (Num(Calc, 'routines') = 7) and (Num(Calc, 'cyclomatic') = SumCyc) and (Num(Calc, 'cyclomatic_max') = MaxCyc), 'cyclomatic ' + IntToStr(Num(Calc, 'cyclomatic')) + ' want ' + IntToStr(SumCyc));  // dl:ok magic-literal@7413 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    FRec.Add('T2 unit body_loc leaves the nested routine out', (Calc <> nil) and (Num(Calc, 'body_loc') = SumBody) and (SumBody < SumAll), 'body_loc ' + IntToStr(Num(Calc, 'body_loc')) + ' want ' + IntToStr(SumBody));
    FRec.Add('T2 unit lines = the file length', (Calc <> nil) and (Num(Calc, 'lines') = Length(TFile.ReadAllLines(Fx.P('fx\app\uMetCalc.pas')))), 'lines ' + IntToStr(Num(Calc, 'lines')));

    // T3
    var Shapes: TJSONObject:= RowByName(Doc, 'units', 'uMetShapes');
    FRec.Add('T3 ten class rows, two of them interfaces', (ArrLen(Doc, 'classes') = 10) and (Num(Shapes, 'classes') = 10) and (Num(Shapes, 'interfaces') = 2), 'rows ' + IntToStr(ArrLen(Doc, 'classes')));  // dl:ok magic-literal@612d -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    var Circle: TJSONObject:= RowByName(Doc, 'classes', 'uMetShapes.TCircle');
    FRec.Add('T3 TCircle covers its two routines and has two declared ancestors', (Circle <> nil) and (Num(Circle, 'routines') = 2) and (Num(Circle, 'fan_out') = 2) and (Str(Circle, 'parent') = 'uMetShapes') and (Str(Circle, 'kind') = 'class'), 'routines ' + IntToStr(Num(Circle, 'routines')));
    FRec.Add('T3 class fan_in = heirs in the index', (Num(RowByName(Doc, 'classes', 'uMetShapes.IShape'), 'fan_in') = 2) and (Num(RowByName(Doc, 'classes', 'uMetShapes.TMulti'), 'fan_in') = 2) and (Num(RowByName(Doc, 'classes', 'uMetShapes.TBase'), 'fan_in') = 1) and (Num(RowByName(Doc, 'classes', 'uMetShapes.TLeaf'), 'fan_in') = 0), 'IShape ' + IntToStr(Num(RowByName(Doc, 'classes', 'uMetShapes.IShape'), 'fan_in')));

    // T4
    var App: TJSONObject:= RowBySuffix(Doc, 'folders', '\app');
    var Lib: TJSONObject:= RowBySuffix(Doc, 'folders', '\lib');
    FRec.Add('T4 two folder rows: app (2 units), lib (1 unit)', (ArrLen(Doc, 'folders') = 2) and (Num(App, 'units') = 2) and (Num(Lib, 'units') = 1) and (Num(App, 'routines') = 14) and (Num(Lib, 'routines') = 2), 'folders ' + IntToStr(ArrLen(Doc, 'folders')));  // dl:ok magic-literal@2e65 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    FRec.Add('T4 folder fan: lib is used by two outside units, app uses one', (Num(Lib, 'fan_in') = 2) and (Num(Lib, 'fan_out') = 0) and (Num(App, 'fan_out') = 1) and (Num(App, 'fan_in') = 0), 'lib in ' + IntToStr(Num(Lib, 'fan_in')));
    FRec.Add('T4 total row: 3 units, 16 routines, fan not measured (null)', (Num(Doc, 'total.units') = 3) and (Num(Doc, 'total.routines') = 16) and (Num(Doc, 'total.classes') = 10) and (Doc.FindValue('total.fan_in') is TJSONNull) and (Str(Doc, 'total.level') = 'total'), 'units ' + IntToStr(Num(Doc, 'total.units')));  // dl:ok magic-literal@a99e -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check

    // T5
    var Util: TJSONObject:= RowByName(Doc, 'units', 'uMetUtil');
    FRec.Add('T5 unit fan from the uses clauses', (Num(Util, 'fan_in') = 2) and (Num(Util, 'fan_out') = 0) and (Num(Shapes, 'fan_out') = 2) and (Num(Shapes, 'fan_in') = 0) and (Num(Calc, 'fan_in') = 1) and (Num(Calc, 'fan_out') = 1), 'uMetUtil in ' + IntToStr(Num(Util, 'fan_in')));  // dl:ok boolean-expression-complexity@76f1 -- REVIEWED 2026-12-04 DTEST2m: conjunction of the runner check conditions

    // T6
    var Step: TJSONObject:= RowByName(Doc, 'routines', 'uMetCalc.SumEven.Step');
    var Sum: TJSONObject:= RowByName(Doc, 'routines', 'uMetCalc.SumEven');
    var Area: TJSONObject:= RowByName(Doc, 'routines', 'uMetCalc.RectArea');
    FRec.Add('T6 the nested routine is marked and names its enclosing routine', (Step <> nil) and (Sum <> nil) and Flag(Step, 'nested') and (Str(Step, 'parent') = 'uMetCalc.SumEven') and not Flag(Sum, 'nested'), 'parent ' + Str(Step, 'parent'));
    FRec.Add('T6 routine fan = distinct callers / callees', (Num(Clamp, 'fan_in') = 2) and (Num(Area, 'fan_in') = 2) and (Num(Sum, 'fan_out') = 1) and (Num(Step, 'fan_out') = 1) and (Num(Step, 'fan_in') = 1), 'Clamp in ' + IntToStr(Num(Clamp, 'fan_in')));
    var Method: TJSONObject:= RowByName(Doc, 'routines', 'uMetShapes.TCircle.Area');
    FRec.Add('T6 a method names its class as parent', Str(Method, 'parent') = 'uMetShapes.TCircle', 'parent ' + Str(Method, 'parent'));

    // T7, T8
    FRec.Add('T7 comment lines inside a body, and in the whole unit', (Num(Clamp, 'comment_lines') = 1) and (Num(Sum, 'comment_lines') = 1) and (Num(Method, 'comment_lines') = 1) and (Num(Area, 'comment_lines') = 0) and (Num(Util, 'comment_lines') = 5), 'uMetUtil ' + IntToStr(Num(Util, 'comment_lines')));  // dl:ok magic-literal@4fdc -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    FRec.Add('T8 params: routine count, unit maximum', (Num(Clamp, 'params') = 3) and (Num(Area, 'params') = 4) and (Num(Calc, 'params') = 4) and (Num(Util, 'params') = 3), 'Clamp ' + IntToStr(Num(Clamp, 'params')));  // dl:ok magic-literal@ad41 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check

    // T9
    var Pg: TJSONArray:= Doc.FindValue('param_groups') as TJSONArray;
    var G3: TJSONValue:= nil;
    var G4: TJSONValue:= nil;
    var InGroups: string:= '|';
    for var G: TJSONValue in Pg do
    begin
      var Ps: TJSONArray:= G.FindValue('params') as TJSONArray;
      if Ps.Count = 3 then  // dl:ok magic-literal@0f38 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
        G3:= G
      else if Ps.Count = 4 then  // dl:ok magic-literal@954d -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
        G4:= G;
      for var Rt: TJSONValue in (G.FindValue('routines') as TJSONArray) do
        InGroups:= InGroups + Str(Rt, 'name') + '|';
    end;
    FRec.Add('T9 POSITIVE CONTROL the group of three parameters in four routines is listed first', (Pg.Count = 2) and (JoinArr(Pg.Items[0], 'params', '', '|') = 'pleft: integer|ptop: integer|pwidth: integer') and SameText(JoinArr(Pg.Items[0], 'routines', 'name', ','), 'uMetCalc.RectArea,uMetCalc.RectClampedArea,uMetCalc.RectIsWide,uMetCalc.RectRight'), 'groups ' + IntToStr(Pg.Count));
    FRec.Add('T9 the wider group of four parameters is one row with three routines', (G4 <> nil) and JoinArr(G4, 'params', '', '|').Contains('pheight: integer') and ((G4.FindValue('routines') as TJSONArray).Count = 3) and not JoinArr(G4, 'routines', 'name', ',').Contains('uMetCalc.RectRight'), 'g4 ' + BoolToStr(G4 <> nil, True));  // dl:ok magic-literal@9418 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    FRec.Add('T9 PairOnly and Clamp are in no group', not InGroups.Contains('|uMetCalc.PairOnly|') and not InGroups.Contains('|uMetUtil.Clamp|') and (G3 <> nil) and (Num((G3.FindValue('routines') as TJSONArray).Items[0], 'line') > 0) and Str((G3.FindValue('routines') as TJSONArray).Items[0], 'file').EndsWith('uMetCalc.pas', True), InGroups);

    // T10
    var Only: TJSONObject:= RowByName(Doc, 'single_heirs', 'uMetShapes.IOnly');
    var Base: TJSONObject:= RowByName(Doc, 'single_heirs', 'uMetShapes.TBase');
    FRec.Add('T10 POSITIVE CONTROL IOnly <- TOnlyImpl and TBase <- TLeaf are listed', (Only <> nil) and (Str(Only, 'kind') = 'interface') and (Str(Only, 'heir') = 'uMetShapes.TOnlyImpl') and (Base <> nil) and (Str(Base, 'kind') = 'class') and (Str(Base, 'heir') = 'uMetShapes.TLeaf') and (Num(Base, 'heir_line') > Num(Base, 'line')), 'rows ' + IntToStr(ArrLen(Doc, 'single_heirs')));  // dl:ok boolean-expression-complexity@6062 -- REVIEWED 2026-12-04 DTEST2m: conjunction of the runner check conditions
    FRec.Add('T10 IShape and TMulti are not listed', (ArrLen(Doc, 'single_heirs') = 2) and (RowByName(Doc, 'single_heirs', 'uMetShapes.IShape') = nil) and (RowByName(Doc, 'single_heirs', 'uMetShapes.TMulti') = nil), 'rows ' + IntToStr(ArrLen(Doc, 'single_heirs')));

    // T11
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--json', '--level', 'unit,folder']);
    var Lv: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
    try
      FRec.Add('T11 --level unit,folder writes those arrays only', (Lv <> nil) and (Lv.FindValue('units') <> nil) and (Lv.FindValue('folders') <> nil) and (Lv.FindValue('routines') = nil) and (Lv.FindValue('classes') = nil) and (Lv.FindValue('total') <> nil) and (Lv.FindValue('param_groups') <> nil), R.StdOut.Substring(0, Min(200, Length(R.StdOut))));  // dl:ok large-magic-number@e39e, boolean-expression-complexity@e39e, magic-literal@e39e -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check; REVIEWED 2026-12-04 DTEST2m: conjunction of the runner check conditions
    finally
      Lv.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--level', 'module']);
    FRec.Add('T11 an unknown --level is refused (exit 2, nothing on stdout)', (R.ExitCode = 2) and (R.StdOut.Trim = '') and R.StdErr.Contains('unknown --level "module"'), 'rc ' + IntToStr(R.ExitCode));
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--bogus']);
    FRec.Add('T11 an unknown flag is exit 3', R.ExitCode = 3, 'rc ' + IntToStr(R.ExitCode));  // dl:ok magic-literal@98ee -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    R:= TTwinKit.Eng(Fx, ['metrics', '--json']);
    FRec.Add('T11 no --db is exit 2', (R.ExitCode = 2) and R.StdErr.Contains('--db'), 'rc ' + IntToStr(R.ExitCode));
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Fx.P('absent.sqlite')]);
    FRec.Add('T11 a missing index is exit 2, named, nothing on stdout', (R.ExitCode = 2) and R.StdErr.Contains('index not found') and (R.StdOut.Trim = ''), 'rc ' + IntToStr(R.ExitCode));

    // T12
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--json', '--in', Fx.P('fx\app')]);
    var InDoc: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
    try
      FRec.Add('T12 --in <folder> keeps that folder (fan still counted over the index)', (InDoc <> nil) and (ArrLen(InDoc, 'units') = 2) and (Num(InDoc, 'total.units') = 2) and (ArrLen(InDoc, 'folders') = 1) and (ArrLen(InDoc, 'routines') = 14) and (Num(RowByName(InDoc, 'units', 'uMetCalc'), 'fan_out') = 1), 'units ' + IntToStr(ArrLen(InDoc, 'units')));  // dl:ok boolean-expression-complexity@0124, magic-literal@0124 -- REVIEWED 2026-12-04 DTEST2m: conjunction of the runner check conditions; REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
    finally
      InDoc.Free;
    end;

    // T13
    var Hist: string:= Db + '.metrics.jsonl';
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--trend']);
    FRec.Add('T13 --trend with no snapshot is refused and says it needs two', (R.ExitCode = 2) and R.StdErr.Contains('needs two saved snapshots') and R.StdErr.Contains('holds 0') and (R.StdOut.Trim = ''), 'rc ' + IntToStr(R.ExitCode));
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--save', '--in', Fx.P('fx\app')]);
    FRec.Add('T13 --save with --in is refused, nothing is written', (R.ExitCode = 2) and not FileExists(Hist), 'rc ' + IntToStr(R.ExitCode));
    var HashBefore: string:= THashSHA2.GetHashStringFromFile(Db);
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--save', '--json']);
    var HashAfter: string:= THashSHA2.GetHashStringFromFile(Db);
    var Saved: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
    try
      FRec.Add('T13 --save appends one snapshot line beside the index and still prints the rows', (R.ExitCode = 0) and FileExists(Hist) and (Length(TFile.ReadAllLines(Hist)) = 1) and (Str(Saved, 'schema') = 'metrics/1'), 'rc ' + IntToStr(R.ExitCode));
    finally
      Saved.Free;
    end;
    FRec.Add('T13 --save does not write the index', HashBefore = HashAfter, 'the index changed');
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--trend']);
    FRec.Add('T13 --trend with ONE save says it needs two', (R.ExitCode = 2) and R.StdErr.Contains('needs two saved snapshots') and R.StdErr.Contains('holds 1'), 'rc ' + IntToStr(R.ExitCode) + ' ' + R.StdErr.Trim);
    // a new routine in uMetUtil, re-index, second save
    var UtilPath: string:= Fx.P('fx\lib\uMetUtil.pas');
    var Src: string:= TFile.ReadAllText(UtilPath);
    var Add: string:= 'function Twice(pValue: Integer): Integer;'#13#10'begin'#13#10'  if pValue > 0 then'#13#10'    Result:= pValue * 2'#13#10'  else'#13#10'    Result:= 0;'#13#10'end;'#13#10#13#10'end.';
    TFile.WriteAllText(UtilPath, Src.Substring(0, Src.LastIndexOf('end.')) + Add + #13#10, TEncoding.ASCII);
    TTwinKit.Eng(Fx, ['index', Fx.P('fx'), '--db', Db]);
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--save', '--trend', '--json']);
    var Tr: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
    try
      FRec.Add('T13 second --save, then --trend answers (metrics-trend/1, 2 snapshots)', (R.ExitCode = 0) and (Tr <> nil) and (Str(Tr, 'schema') = 'metrics-trend/1') and (Num(Tr, 'snapshots') = 2) and (Length(TFile.ReadAllLines(Hist)) = 2), 'rc ' + IntToStr(R.ExitCode) + ' ' + R.StdErr.Trim);
      FRec.Add('T13 POSITIVE CONTROL the total gained one routine and its cyclomatic value', (Tr <> nil) and (Num(Tr, 'total.routines.delta') = 1) and (Num(Tr, 'total.routines.from') = 16) and (Num(Tr, 'total.routines.to') = 17) and (Num(Tr, 'total.cyclomatic.delta') >= 2), 'routines delta ' + (if Tr <> nil then IntToStr(Num(Tr, 'total.routines.delta')) else 'no document'));  // dl:ok large-magic-number@af2a, magic-literal@af2a -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
      FRec.Add('T13 only the changed unit is listed; the other two are counted as unchanged', (Tr <> nil) and (ArrLen(Tr, 'units') = 1) and (Str((Tr.FindValue('units') as TJSONArray).Items[0], 'name') = 'uMetUtil') and (Str((Tr.FindValue('units') as TJSONArray).Items[0], 'status') = 'changed') and (Num((Tr.FindValue('units') as TJSONArray).Items[0], 'numbers.routines.delta') = 1) and (Num(Tr, 'units_unchanged') = 2), 'listed ' + (if Tr <> nil then IntToStr(ArrLen(Tr, 'units')) else 'no document'));  // dl:ok boolean-expression-complexity@85be -- REVIEWED 2026-12-04 DTEST2m: conjunction of the runner check conditions
    finally
      Tr.Free;
    end;
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--trend']);
    FRec.Add('T13 --trend as text names both numbers', (R.ExitCode = 0) and TRegEx.IsMatch(R.StdOut, 'total routines 16 -> 17 \(\+1\)') and TRegEx.IsMatch(R.StdOut, 'changed uMetUtil:') and TRegEx.IsMatch(R.StdOut, 'unchanged units: 2'), 'rc ' + IntToStr(R.ExitCode));
    TFile.AppendAllText(Hist, 'not a snapshot'#13#10);
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--trend']);
    FRec.Add('T13 a damaged history file is exit 1 and names the line', (R.ExitCode = 1) and R.StdErr.Contains('line 3 of the history file'), 'rc ' + IntToStr(R.ExitCode));

    // T14
    R:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--top', '2']);
    FRec.Add('T14 text: total line, cut tables, both sections', (R.ExitCode = 0) and TRegEx.IsMatch(R.StdOut, 'total: 3 unit\(s\), 10 class\(es\) of which 2 interface\(s\), 17 routine\(s\)') and TRegEx.IsMatch(R.StdOut, 'routines: 17, the 2 with the highest cyclomatic value') and TRegEx.IsMatch(R.StdOut, 'repeated parameter groups') and TRegEx.IsMatch(R.StdOut, 'interface\s+uMetShapes\.IOnly') and TRegEx.IsMatch(R.StdOut, 'one implementor / one descendant \(counted inside this index\): 2'), 'rc ' + IntToStr(R.ExitCode));  // dl:ok boolean-expression-complexity@f0cd -- REVIEWED 2026-12-04 DTEST2m: conjunction of the runner check conditions
    var R0: TDLRunResult:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--top', '0', '--level', 'routine']);
    var Listed: Integer:= 0;
    for var Ln: string in R0.StdOut.Split([#10]) do
      if TRegEx.IsMatch(Ln, 'uMet\w+\.pas:\d+\s*$') and TRegEx.IsMatch(Ln, '^\s+\d+\s+\d+\s+1\s') then
        Inc(Listed);
    FRec.Add('T14 --top 0 lists every routine', (R0.ExitCode = 0) and TRegEx.IsMatch(R0.StdOut, 'routines: 17\r?\n') and (Listed = 17), 'rc ' + IntToStr(R0.ExitCode) + ' listed ' + IntToStr(Listed));  // dl:ok large-magic-number@24bb, magic-literal@24bb -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check

    // T15
    var A1: string:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--json']).StdOut;
    var B1: string:= TTwinKit.Eng(Fx, ['metrics', '--db', Db, '--json']).StdOut;
    FRec.Add('T15 two runs give the same bytes', (A1 = B1) and (Length(A1) > 1000), 'length ' + IntToStr(Length(A1)));  // dl:ok magic-literal@8963 -- REVIEWED 2026-12-04 DTEST2m: expected value copied from the runner check
  finally
    Doc.Free;
    Fx.Free;
  end;
end;

procedure TDLT2m1Met1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1Met1Test.M1Met1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('M1Met1Check', ['VACUITY the fixture was indexed and has 16 routine facts',
    'T0 metrics --json answers with schema metrics/1',
    'T1 every symbol_facts routine has one row with its cyclomatic and body_loc',
    'T1 POSITIVE CONTROL Clamp has cyclomatic > 1 and body_loc > 1',
    'T1 a routine row covers itself',
    'T2 three unit rows, by name',
    'T2 uMetCalc = sum of its 7 routines',
    'T2 unit body_loc leaves the nested routine out',
    'T2 unit lines = the file length',
    'T3 ten class rows, two of them interfaces',
    'T3 TCircle covers its two routines and has two declared ancestors',
    'T3 class fan_in = heirs in the index',
    'T4 two folder rows: app (2 units), lib (1 unit)',
    'T4 folder fan: lib is used by two outside units, app uses one',
    'T4 total row: 3 units, 16 routines, fan not measured (null)',
    'T5 unit fan from the uses clauses',
    'T6 the nested routine is marked and names its enclosing routine',
    'T6 routine fan = distinct callers / callees',
    'T6 a method names its class as parent',
    'T7 comment lines inside a body, and in the whole unit',
    'T8 params: routine count, unit maximum',
    'T9 POSITIVE CONTROL the group of three parameters in four routines is listed first',
    'T9 the wider group of four parameters is one row with three routines',
    'T9 PairOnly and Clamp are in no group',
    'T10 POSITIVE CONTROL IOnly <- TOnlyImpl and TBase <- TLeaf are listed',
    'T10 IShape and TMulti are not listed',
    'T11 --level unit,folder writes those arrays only',
    'T11 an unknown --level is refused (exit 2, nothing on stdout)',
    'T11 an unknown flag is exit 3',
    'T11 no --db is exit 2',
    'T11 a missing index is exit 2, named, nothing on stdout',
    'T12 --in <folder> keeps that folder (fan still counted over the index)',
    'T13 --trend with no snapshot is refused and says it needs two',
    'T13 --save with --in is refused, nothing is written',
    'T13 --save appends one snapshot line beside the index and still prints the rows',
    'T13 --save does not write the index',
    'T13 --trend with ONE save says it needs two',
    'T13 second --save, then --trend answers (metrics-trend/1, 2 snapshots)',
    'T13 POSITIVE CONTROL the total gained one routine and its cyclomatic value',
    'T13 only the changed unit is listed; the other two are counted as unchanged',
    'T13 --trend as text names both numbers',
    'T13 a damaged history file is exit 1 and names the line',
    'T14 text: total line, cut tables, both sections',
    'T14 --top 0 lists every routine',
    'T15 two runs give the same bytes']);
  TDUnitX.RegisterTestFixture(TDLT2m1Met1Test);

end.