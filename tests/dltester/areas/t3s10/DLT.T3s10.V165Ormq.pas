unit DLT.T3s10.V165Ormq;

/// <summary>Twin of run_v165_ORMQ.ps1 (1.65 lane ORMQ165, ORM-redo tools T13 + T14): `query regions` counts / lists the indexed symbols per {$REGION} id of a unit (by declaration or implementation line, locals and parameters left out; --region filters, --list names the symbols) and `query find-callers --name X --receiver-type MASK` keeps only the resolved call sites whose receiver's static type matches the mask. Positive controls: 3 unfiltered resolved callers, a mask matching nothing gives [] and exit 1; library-bound sites (refs.external_target, no call_edges row) are kept by the mask too.</summary>
/// <remarks>All 33 of the runner's checks -> 33 tests, 1:1 (ids = the runner's Check names without the "got N" tails). The MCP check "MCP find_callers receiver_type TGen* gives 2 sites" is merged in from the former t4fs7 twin: one spawned `serve` session with its stdin read from a file (TT4fRpc.McpSession). The fixture unit is written under a scratch folder, indexed by a SPAWNED engine (DLT.T3s1.Common TT3 / DLT.T3s10.Common TT10); the two region checks that depend on the region count are recorded only when it is 3, as the runner does. Category t3s10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_ORMQ.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s10')]
  TDLT3s10V165OrmqTest = class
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
    procedure T1OrmqCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs7.Common,
  DLT.T3s10.Common;

const
  ID_INDEXED = 'fixture indexed';
  ID_MCP = 'MCP find_callers receiver_type TGen* gives 2 sites';
  ID_CONTROL3 = 'control: 3 resolved Assign sites unfiltered';
  ID_GEN_EXIT = 'TGen* exit 0';
  ID_GEN_KEEPS = 'TGen* keeps 2 sites';
  ID_GEN_LINES = 'TGen* sites are lines 40,41';
  ID_GEN_RECV = 'receiver_type is TGenFoo then TGenBar';
  ID_GEN_CALLER = 'caller_qname is uOrmq.UseAll';
  ID_GEN_TARGET = 'TGenBar receiver still resolves to TGenFoo.Assign';
  ID_TEXT_ROW = 'text row for THand (case-insensitive mask) at line 42';
  ID_TEXT_TOTAL = 'text total line names the mask';
  ID_TEXT_OTHER = 'text total counts the 2 other-type sites';
  ID_QUAL = 'qualified mask uOrmq.TGenBar keeps 1 site';
  ID_NOMATCH = 'no match: [] and exit 1';
  ID_REG_EXIT = 'regions exit 0';
  ID_REG_3 = '3 regions';
  ID_R1_SPAN = 'region 1: id, key, span 21-25';
  ID_R1_COUNT = 'region 1 holds 1 symbol (TGenFoo.Assign impl; param left out)';
  ID_R2_COUNT = 'region 2 (listed third, regions open in file order) holds 1 symbol (UseAll impl; locals left out)';
  ID_R1_NOSYM = 'no symbols array without --list';
  ID_R3_BODY = 'region 3 (body fragment) holds 0 symbols, inside uOrmq.THand.Assign';
  ID_R1_NOINSIDE = 'region 1 (whole routine) has no inside key';
  ID_ONE = '--region ''DB-RAD 2'' (bare file name) gives 1 region';
  ID_LIST_NAMES = '--list names uOrmq.UseAll';
  ID_LIST_WHERE = 'UseAll is in the region by its implementation';
  ID_TXT_REGION = 'text row for region 1';
  ID_TXT_LIST = 'text --list row for TGenFoo.Assign';
  ID_TXT_TOTAL = 'text total line';
  ID_UNKNOWN = 'control: unknown region id gives [] and exit 1';
  ID_APP_INDEXED = 'app indexed with --library-db';
  ID_LIB_ONCE = 'library-bound L.Assign kept once';
  ID_LIB_ROW = 'library row: target uOrmqLib.TLibList.Assign, confidence external, line 10, caller uOrmqApp.Go';
  ID_LIB_OTHER = 'control: the library site counts as other-type for a different mask';

  FIXTURE_UNIT: array[0..39] of string = (
    'unit uOrmq;', '', 'interface', '', 'type',
    '  TGenFoo = class', '  public', '    procedure Assign(ASrc: TGenFoo);', '  end;',
    '  TGenBar = class(TGenFoo)', '  end;',
    '  THand = class', '  public', '    procedure Assign(ASrc: THand);', '  end;', '',
    'procedure UseAll;', '', 'implementation', '',
    '{$REGION ''DB-RAD 1 hash=aa11''}', 'procedure TGenFoo.Assign(ASrc: TGenFoo);', 'begin', 'end;', '{$ENDREGION}', '',
    'procedure THand.Assign(ASrc: THand);', 'begin', '{$REGION ''DB-RAD 3 hash=cc33''}', '{$ENDREGION}', 'end;', '',
    '{$REGION ''DB-RAD 2 hash=bb22''}', 'procedure UseAll;', 'var', '  F, G: TGenFoo;', '  B: TGenBar;', '  H, K: THand;',
    'begin', '  F.Assign(G);');
  FIXTURE_TAIL: array[0..4] of string = ('  B.Assign(F);', '  H.Assign(K);', 'end;', '{$ENDREGION}', '');

function UnitText: string;
begin
  Result:= string.Join(#10, FIXTURE_UNIT) + #10 + string.Join(#10, FIXTURE_TAIL) + #10 + 'end.' + #10;
end;

function Joined(const pRows: TArray<TJSONObject>; const pKey: string): string;
begin
  Result:= '';
  for var R: TJSONObject in pRows do
    Result:= Result + (if Result = '' then '' else ',') + C4Str(R, pKey);
end;

function CountWhere(const pRows: TArray<TJSONObject>; const pKey, pValue: string): Integer;
begin
  Result:= 0;
  for var R: TJSONObject in pRows do
    if SameText(C4Str(R, pKey), pValue) then
      Inc(Result);
end;

function Fc(pFx: TC4Fx; const pDb: string; const pMore: array of string; out pCode: Integer): string;
begin
  var A: TArray<string>:= ['query', 'find-callers', '--name', 'Assign'];
  for var S: string in pMore do
    A:= A + [S];
  A:= A + ['--db', pDb];
  var R: TOrmRun:= TT10.RunOut(pFx, A);
  pCode:= R.Code;
  Result:= R.Out;
end;

procedure TDLT3s10V165OrmqTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Js: TObjectList<TJSONValue>:= TObjectList<TJSONValue>.Create(True);
  var Fx: TC4Fx:= TC4Fx.Create('t3s10ormq');
  try
    var Code: Integer;
    var Pas: string:= Fx.P('fx\uOrmq.pas');
    Fx.Put('fx\uOrmq.pas', UnitText);
    var Db: string:= Fx.P('fx.sqlite');
    FRec.Add(ID_INDEXED, TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]).ExitCode = 0);

    var All: TArray<TJSONObject>:= TT10.Rows(Js, Fc(Fx, Db, ['--resolved', '--json'], Code));
    FRec.Add(ID_CONTROL3, Length(All) = 3, 'got ' + IntToStr(Length(All)));  // dl:ok magic-literal@33eb -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    var G: string:= Fc(Fx, Db, ['--receiver-type', 'TGen*', '--json'], Code);
    FRec.Add(ID_GEN_EXIT, Code = 0, 'got ' + IntToStr(Code));
    var GRows: TArray<TJSONObject>:= TT10.Rows(Js, G);
    FRec.Add(ID_GEN_KEEPS, Length(GRows) = 2, 'got ' + IntToStr(Length(GRows)));
    FRec.Add(ID_GEN_LINES, Joined(GRows, 'line') = '40,41', 'got ' + Joined(GRows, 'line'));
    FRec.Add(ID_GEN_RECV, Joined(GRows, 'receiver_type') = 'TGenFoo,TGenBar', Joined(GRows, 'receiver_type'));
    FRec.Add(ID_GEN_CALLER, CountWhere(GRows, 'caller_qname', 'uOrmq.UseAll') = 2);
    FRec.Add(ID_GEN_TARGET, CountWhere(GRows, 'target_qname', 'uOrmq.TGenFoo.Assign') = 2);
    var H: string:= Fc(Fx, Db, ['--receiver-type', 'thand'], Code);
    FRec.Add(ID_TEXT_ROW, C4Rx(H, 'uOrmq\.pas:42:\d+\s+uOrmq\.UseAll\s+->\s+uOrmq\.THand\.Assign\s+receiver THand'), H);
    FRec.Add(ID_TEXT_TOTAL, C4Rx(H, '1 caller\(s\) with receiver type matching "thand"'), H);
    FRec.Add(ID_TEXT_OTHER, C4Rx(H, '2 other-type'), H);
    FRec.Add(ID_QUAL, Length(TT10.Rows(Js, Fc(Fx, Db, ['--receiver-type', 'uOrmq.TGenBar', '--json'], Code))) = 1);
    var None: string:= Fc(Fx, Db, ['--receiver-type', 'TNone*', '--json'], Code);
    FRec.Add(ID_NOMATCH, (Code = 1) and C4Rx(None.Trim, '^\[\s*\]$'), 'got exit ' + IntToStr(Code));

    var Rj: TOrmRun:= TT10.RunOut(Fx, ['query', 'regions', '--file', Pas, '--db', Db, '--json']);
    FRec.Add(ID_REG_EXIT, Rj.Code = 0, 'got ' + IntToStr(Rj.Code));
    var Regs: TArray<TJSONObject>:= TT10.Rows(Js, Rj.Out);
    FRec.Add(ID_REG_3, Length(Regs) = 3, 'got ' + IntToStr(Length(Regs)));  // dl:ok magic-literal@239c -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    if Length(Regs) = 3 then  // dl:ok magic-literal@76bd -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    begin
      FRec.Add(ID_R1_SPAN, (C4Str(Regs[0], 'id') = 'DB-RAD 1 hash=aa11') and (C4Str(Regs[0], 'key') = 'DB-RAD 1') and
        (TT10.Num(Regs[0], 'start_line') = 21) and (TT10.Num(Regs[0], 'end_line') = 25));  // dl:ok large-magic-number@10a3, magic-literal@10a3 -- REVIEWED 2026-12-06 DTEST3: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
      FRec.Add(ID_R1_COUNT, TT10.Num(Regs[0], 'symbol_count') = 1, 'got ' + IntToStr(TT10.Num(Regs[0], 'symbol_count')));
      FRec.Add(ID_R2_COUNT, TT10.Num(Regs[2], 'symbol_count') = 1, 'got ' + IntToStr(TT10.Num(Regs[2], 'symbol_count')));
      FRec.Add(ID_R1_NOSYM, not TT10.HasKey(Regs[0], 'symbols'));
      FRec.Add(ID_R3_BODY, (C4Str(Regs[1], 'key') = 'DB-RAD 3') and (TT10.Num(Regs[1], 'symbol_count') = 0) and (C4Str(Regs[1], 'inside') = 'uOrmq.THand.Assign'));
      FRec.Add(ID_R1_NOINSIDE, not TT10.HasKey(Regs[0], 'inside'));
    end;
    var One: TOrmRun:= TT10.RunOut(Fx, ['query', 'regions', '--file', 'uOrmq.pas', '--region', 'DB-RAD 2', '--list', '--db', Db, '--json']);
    var O: TArray<TJSONObject>:= TT10.Rows(Js, One.Out);
    FRec.Add(ID_ONE, Length(O) = 1, 'got ' + IntToStr(Length(O)));
    if Length(O) = 1 then
    begin
      var Syms: TArray<TJSONObject>:= C4Objs(O[0], 'symbols');
      FRec.Add(ID_LIST_NAMES, Joined(Syms, 'qualified_name') = 'uOrmq.UseAll', Joined(Syms, 'qualified_name'));
      FRec.Add(ID_LIST_WHERE, Joined(Syms, 'where') = 'impl', Joined(Syms, 'where'));
    end;
    var T: string:= TT10.RunOut(Fx, ['query', 'regions', '--file', Pas, '--list', '--db', Db]).Out;
    FRec.Add(ID_TXT_REGION, C4Rx(T, 'uOrmq\.pas:21-25\s+DB-RAD 1 hash=aa11\s+1 symbol\(s\)'), T);
    FRec.Add(ID_TXT_LIST, C4Rx(T, '\s+method\s+uOrmq\.TGenFoo\.Assign\s+:22\s+\[impl\]'), T);
    FRec.Add(ID_TXT_TOTAL, C4Rx(T, '3 region\(s\), 2 symbol\(s\)'), T);
    var None2: TOrmRun:= TT10.RunOut(Fx, ['query', 'regions', '--file', Pas, '--region', 'DB-RAD 9', '--db', Db, '--json']);
    FRec.Add(ID_UNKNOWN, (None2.Code = 1) and C4Rx(None2.Out.Trim, '^\[\s*\]$'), 'got exit ' + IntToStr(None2.Code));

    // the MCP arm: find_callers with receiver_type through one `serve` session
    var Mcp: TT4fRpcResult:= TT4fRpc.McpSession(TT3.Exe, Fx.Work, Db, [TT4s7.InitLineId(0),
      TT4s7.CallLine(1, 'find_callers', '{"name":"Assign","receiver_type":"TGen*"}')], []);
    try
      var Txt: string:= TT4s7.ToolText(Mcp, 1);
      FRec.Add(ID_MCP, TRegEx.IsMatch(Txt, '2 caller\(s\) with receiver type matching "TGen\*"'), 'got: ' + Txt.Replace(#10, ' | '));
    finally
      Mcp.Free;
    end;

    // library-bound sites (refs.external_target, no call_edges row)
    Fx.Put('lib\uOrmqLib.pas', 'unit uOrmqLib;'#10'interface'#10'type'#10'  TLibList = class'#10'  public'#10'    procedure Assign(ASrc: TLibList);'#10'  end;'#10 +
      'implementation'#10'procedure TLibList.Assign(ASrc: TLibList);'#10'begin'#10'end;'#10'end.'#10);
    Fx.Put('app\uOrmqApp.pas', 'unit uOrmqApp;'#10'interface'#10'procedure Go;'#10'implementation'#10'uses uOrmqLib;'#10'procedure Go;'#10'var'#10'  L, M: TLibList;'#10 +
      'begin'#10'  L.Assign(M);'#10'end;'#10'end.'#10);
    var LibDb: string:= Fx.P('lib.sqlite');
    var AppDb: string:= Fx.P('app.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]);
    FRec.Add(ID_APP_INDEXED, TT3.Go(Fx, ['index', Fx.P('app'), '--db', AppDb, '--library-db', LibDb]).ExitCode = 0);
    var X: TArray<TJSONObject>:= TT10.Rows(Js, Fc(Fx, AppDb, ['--receiver-type', 'TLibList', '--json'], Code));
    FRec.Add(ID_LIB_ONCE, Length(X) = 1, 'got ' + IntToStr(Length(X)));
    if Length(X) = 1 then
      FRec.Add(ID_LIB_ROW, (C4Str(X[0], 'target_qname') = 'uOrmqLib.TLibList.Assign') and SameText(C4Str(X[0], 'confidence'), 'external') and
        (TT10.Num(X[0], 'line') = 10) and (C4Str(X[0], 'caller_qname') = 'uOrmqApp.Go'));  // dl:ok magic-literal@8a4e -- REVIEWED 2026-12-06 DTEST3: expected count or literal copied 1:1 from the runner check this test twins
    var Xo: string:= Fc(Fx, AppDb, ['--receiver-type', 'TOther'], Code);
    FRec.Add(ID_LIB_OTHER, C4Rx(Xo, '1 other-type'), Xo);
  finally
    Fx.Free;
    Js.Free;
  end;
end;

procedure TDLT3s10V165OrmqTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s10V165OrmqTest.T1OrmqCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1OrmqCheck', [ID_INDEXED, ID_CONTROL3, ID_GEN_EXIT, ID_GEN_KEEPS, ID_GEN_LINES, ID_GEN_RECV, ID_GEN_CALLER, ID_GEN_TARGET,
    ID_TEXT_ROW, ID_TEXT_TOTAL, ID_TEXT_OTHER, ID_QUAL, ID_NOMATCH, ID_REG_EXIT, ID_REG_3, ID_R1_SPAN, ID_R1_COUNT, ID_R2_COUNT, ID_R1_NOSYM,
    ID_R3_BODY, ID_R1_NOINSIDE, ID_ONE, ID_LIST_NAMES, ID_LIST_WHERE, ID_TXT_REGION, ID_TXT_LIST, ID_TXT_TOTAL, ID_UNKNOWN, ID_APP_INDEXED,
    ID_LIB_ONCE, ID_LIB_ROW, ID_LIB_OTHER, ID_MCP]);
  TDUnitX.RegisterTestFixture(TDLT3s10V165OrmqTest);

end.
