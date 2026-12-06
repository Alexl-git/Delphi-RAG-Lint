unit DLT.T4bs2.NestedRoutineSymbols;

/// <summary>Twin of run_nested_routine_symbols.ps1 (DTEST4B slice 2, 1.68): a nested routine is a symbol qualified by its enclosing routine (query, SharedName twins, locals per routine, document public surface, inline / for-var locals, duplicate loop-variable binding).</summary>
/// <remarks>Spawned engine on two fixtures (nestsyms.pas, duploc.pas) written under a scratch folder. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_nested_routine_symbols.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2NestedRoutineSymbolsTest = class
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
    procedure T1NestedRoutineSymbolsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  DLT.T4bs2.Common;

type
  TQRow = record
    QName: string;
    Kind: string;
  end;

function QueryRows(pFx: TC4Fx; const pDb, pName: string): TArray<TQRow>;
begin
  var R: TArray<TQRow>:= nil;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(TT3.Go(pFx, ['query', '--name', pName, '--db', pDb, '--json']).StdOut);
  try
    if J is TJSONArray then
      for var E: TJSONValue in TJSONArray(J) do
      begin
        var Q: TQRow;
        Q.QName:= E.GetValue<string>('qualified_name', '');
        Q.Kind:= E.GetValue<string>('kind', '');
        R:= R + [Q];
      end;
  finally
    J.Free;
  end;
  Result:= R;
end;

function LocalsOf(pFx: TC4Fx; const pDb, pQName: string): string;
begin
  var Rows: TTwinRows:= TT3.Sql(pFx, pDb, 'SELECT l.name FROM symbols l JOIN symbols r ON l.parent_id=r.id WHERE l.kind=''local_var'' AND r.qualified_name=''' + pQName + ''' ORDER BY l.name');  // dl:ok sql-injection-concat@a2d0 -- REVIEWED 2026-12-06 DTEST4B: pQName is a literal qualified name of the fixture, never external input
  var A: TArray<string>:= nil;
  for var I: Integer:= 0 to Rows.Count - 1 do
    A:= A + [Rows.Cell(I, 'name')];
  Result:= string.Join(',', A);
end;

function HasName(const pList, pName: string): Boolean;
begin
  Result:= ((',' + pList + ',').Contains(',' + pName + ','));
end;

procedure TDLT4bs2NestedRoutineSymbolsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2nestsyms');
  try
    TT4.PutFix(Fx, 'nestsyms.pas', 'nestsyms.pas');
    TT4.PutFix(Fx, 'duploc.pas', 'duploc.pas');
    var Db: string:= Fx.P('nestsyms.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.Work, '--db', Db, '--quiet']);
    FRec.Add('index exits 0', Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    var Nh: TArray<TQRow>:= QueryRows(Fx, Db, 'NestedHelper');
    FRec.Add('NestedHelper is indexed as a symbol', Length(Nh) >= 1, 'rows=' + IntToStr(Length(Nh)));
    if Length(Nh) >= 1 then
    begin
      FRec.Add('NestedHelper is qualified by its enclosing routine (nestsyms.OuterOne.NestedHelper)', C4Rx(Nh[0].QName, 'nestsyms\.OuterOne\.NestedHelper'), 'qname=' + Nh[0].QName);
      FRec.Add('NestedHelper is a routine kind', C4Rx(Nh[0].Kind, 'function|procedure'), 'kind=' + Nh[0].Kind);
    end;
    var Tw: TArray<TQRow>:= QueryRows(Fx, Db, 'SharedName');
    FRec.Add('both SharedName routines are indexed, not collapsed into one', Length(Tw) = 2, 'rows=' + IntToStr(Length(Tw)));
    if Length(Tw) = 2 then
    begin
      var Q: TArray<string>:= [Tw[0].QName, Tw[1].QName];
      TArray.Sort<string>(Q);
      FRec.Add('their qualified names name their DIFFERENT enclosing routines', C4Rx(string.Join('|', Q), 'TwinGuest\.SharedName.*TwinHost\.SharedName'), string.Join(', ', Q));
    end;
    FRec.Add('OuterOne is still indexed exactly once', Length(QueryRows(Fx, Db, 'OuterOne')) = 1);
    var Doc: TDLProcResult:= TT3.Go(Fx, ['document', '--unit', Fx.P('nestsyms.pas'), '--db', Db, '--json']);
    var DJ: TJSONValue:= TJSONObject.ParseJSONValue(Doc.StdOut);
    try
      var Dc: Integer:= (if DJ <> nil then DJ.GetValue<Integer>('declCount', -1) else -1);
      FRec.Add('document --unit public surface is still exactly the 3 interface decls', Dc = 3, 'declCount=' + IntToStr(Dc));  // dl:ok magic-literal@abc6 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    finally
      DJ.Free;
    end;
    var Nl: string:= LocalsOf(Fx, Db, 'nestsyms.OuterOne.NestedHelper');
    FRec.Add('N1 NestedHelper has local_var NestedLocal, NestedOther', HasName(Nl, 'NestedLocal') and HasName(Nl, 'NestedOther'), 'locals=' + Nl);
    FRec.Add('N2 NestedHelper has inline local InlineOne', HasName(Nl, 'InlineOne'), 'locals=' + Nl);
    FRec.Add('N2 NestedHelper has for-var local LoopVar', HasName(Nl, 'LoopVar'), 'locals=' + Nl);
    var Qn: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT qualified_name FROM symbols WHERE kind=''local_var'' AND name=''InlineOne''');
    FRec.Add('N1/N2 qualified_name is Unit.Outer.Nested.X', (Qn.Count = 1) and (Qn.Cell(0, 'qualified_name') = 'nestsyms.OuterOne.NestedHelper.InlineOne'));
    var Ol: string:= LocalsOf(Fx, Db, 'nestsyms.OuterOne');
    FRec.Add('N3 OuterOne keeps exactly its own two locals', Ol = 'OuterLocal,ResolvedYadf', 'locals=' + Ol);
    FRec.Add('N3 OuterOne did NOT gain NestedLocal/InlineOne/LoopVar', not (HasName(Ol, 'NestedLocal') or HasName(Ol, 'InlineOne') or HasName(Ol, 'LoopVar')));
    var Hl: string:= LocalsOf(Fx, Db, 'nestsyms.TwinHost.SharedName');
    var Gl: string:= LocalsOf(Fx, Db, 'nestsyms.TwinGuest.SharedName');
    FRec.Add('N4 TwinHost.SharedName has HostOnly only', Hl = 'HostOnly', 'locals=' + Hl);
    FRec.Add('N4 TwinGuest.SharedName has GuestOnly only', Gl = 'GuestOnly', 'locals=' + Gl);
    FRec.Add('N5 ResolvedYadf (space before ;) is a local of OuterOne', HasName(Ol, 'ResolvedYadf'));
    var Dl: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT signature FROM symbols WHERE kind=''local_var'' AND qualified_name=''duploc.THost.TwoLoops.Item'' ORDER BY start_line');
    FRec.Add('D1 TwoLoops has TWO local_var Item rows with distinct signatures (TAlpha, TBeta)', (Dl.Count = 2) and (Dl.Cell(0, 'signature') = 'TAlpha') and (Dl.Cell(1, 'signature') = 'TBeta'));
    var De: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT r.start_line AS ln, t.qualified_name AS target FROM refs r JOIN symbols s ON s.id=r.enclosing_symbol_id JOIN call_edges e ON e.ref_id=r.id JOIN symbols t ON t.id=e.target_symbol_id WHERE r.kind=''call'' AND r.name_text=''Ping'' AND s.qualified_name=''duploc.THost.TwoLoops'' ORDER BY r.start_line');
    FRec.Add('D1 each TwoLoops Item.Ping binds to its OWN declaration (1st -> TAlpha.Ping, 2nd -> TBeta.Ping, distinct lines)',
      (De.Count = 2) and (StrToIntDef(De.Cell(0, 'ln'), 0) < StrToIntDef(De.Cell(1, 'ln'), 0)) and (De.Cell(0, 'target') = 'duploc.TAlpha.Ping') and (De.Cell(1, 'target') = 'duploc.TBeta.Ping'));
    var Dn: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT r.start_line AS ln, e.target_symbol_id AS tid FROM refs r JOIN symbols s ON s.id=r.enclosing_symbol_id LEFT JOIN call_edges e ON e.ref_id=r.id WHERE r.kind=''call'' AND r.name_text=''Ping'' AND s.qualified_name=''duploc.THost.Late'' ORDER BY r.start_line');
    FRec.Add('D1 negative control: Late.Item.Ping with no preceding declaration declines; the later one binds', (Dn.Count = 2) and (Dn.Cell(0, 'tid') = '') and (Dn.Cell(1, 'tid') <> ''));
    var Dc1: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT t.qualified_name AS target FROM refs r JOIN symbols s ON s.id=r.enclosing_symbol_id JOIN call_edges e ON e.ref_id=r.id JOIN symbols t ON t.id=e.target_symbol_id WHERE r.kind=''call'' AND r.name_text=''Ping'' AND s.qualified_name=''duploc.THost.OneLoop''');
    FRec.Add('D1 control: OneLoop Item.Ping still resolves to duploc.TAlpha.Ping (the rung is alive)', (Dc1.Count = 1) and (Dc1.Cell(0, 'target') = 'duploc.TAlpha.Ping'));
    var Cnt: TTwinRows:= TT3.Sql(Fx, Db, 'SELECT COUNT(*) AS n FROM symbols l JOIN symbols r ON l.parent_id=r.id WHERE l.kind=''local_var'' AND r.qualified_name=''nestsyms.OuterOne.NestedHelper''');
    FRec.Add('control: NestedHelper has exactly 4 locals (delete one from the fixture -> red)', Cnt.Cell(0, 'n') = '4', 'n=' + Cnt.Cell(0, 'n'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2NestedRoutineSymbolsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2NestedRoutineSymbolsTest.T1NestedRoutineSymbolsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1NestedRoutineSymbolsCheck', [
    'index exits 0', 'NestedHelper is indexed as a symbol', 'NestedHelper is qualified by its enclosing routine (nestsyms.OuterOne.NestedHelper)',
    'NestedHelper is a routine kind', 'both SharedName routines are indexed, not collapsed into one', 'their qualified names name their DIFFERENT enclosing routines',
    'OuterOne is still indexed exactly once', 'document --unit public surface is still exactly the 3 interface decls',
    'N1 NestedHelper has local_var NestedLocal, NestedOther', 'N2 NestedHelper has inline local InlineOne', 'N2 NestedHelper has for-var local LoopVar',
    'N1/N2 qualified_name is Unit.Outer.Nested.X', 'N3 OuterOne keeps exactly its own two locals', 'N3 OuterOne did NOT gain NestedLocal/InlineOne/LoopVar',
    'N4 TwinHost.SharedName has HostOnly only', 'N4 TwinGuest.SharedName has GuestOnly only', 'N5 ResolvedYadf (space before ;) is a local of OuterOne',
    'D1 TwoLoops has TWO local_var Item rows with distinct signatures (TAlpha, TBeta)',
    'D1 each TwoLoops Item.Ping binds to its OWN declaration (1st -> TAlpha.Ping, 2nd -> TBeta.Ping, distinct lines)',
    'D1 negative control: Late.Item.Ping with no preceding declaration declines; the later one binds',
    'D1 control: OneLoop Item.Ping still resolves to duploc.TAlpha.Ping (the rung is alive)',
    'control: NestedHelper has exactly 4 locals (delete one from the fixture -> red)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2NestedRoutineSymbolsTest);

end.
