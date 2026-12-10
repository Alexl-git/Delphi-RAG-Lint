unit DLT.T4fs15.ScopedResolveEquivalence;

/// <summary>Twin of run_scoped_resolve_equivalence.ps1: the SCOPED call-resolve of an incremental index produces row-identical refs and call edges to the whole-DB resolve (DRAGLINT_NO_SCOPED_RESOLVE=1): same five-unit fixture, same body-only edit of uCore.pas, two DBs; run A logs `affected call-site ref(s)`, run B logs `WHOLE DB`, at least 3 edges and 5 refs exist, and the two dumps are identical.</summary>
/// <remarks>Twin of run_scoped_resolve_equivalence.ps1, 5 checks 1:1. The dump (every ref with its receiver_text / external_target, every call edge with its target qualified name and confidence, each ordered by file, line, column) is read with the engine sql verb on the scratch DBs; both dumps are joined the same way, so only a real difference shows. Spawned private engine; DRAGLINT_NO_SCOPED_RESOLVE is set around run B only and restored. No real DB. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_scoped_resolve_equivalence.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15ScopedResolveEquivalenceTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S15ScopedEquivCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4ds1.Common,
  DLT.TwinKit;

const
  MinEdges = 3;
  MinRefs = 5;
  NoScopedVar = 'DRAGLINT_NO_SCOPED_RESOLVE';
  IdScoped = 'POSITIVE CONTROL: run A took the SCOPED path';
  IdWhole = 'POSITIVE CONTROL: run B took the WHOLE DB path';
  IdEdges = 'SANITY: there are call edges to compare (an empty A/B proves nothing)';
  IdRefs = 'SANITY: there are refs to compare';
  IdSame = 'SCOPED and WHOLE-DB resolve produce IDENTICAL refs + call edges';
  UCore = 'unit uCore;'#10#10'interface'#10#10'type'#10'  TEngine = class'#10'    function Compute(AValue: Integer): Integer;'#10'    function Scale(AValue: Integer): Integer;'#10'  end;'#10#10 +
    'implementation'#10#10'function TEngine.Compute(AValue: Integer): Integer;'#10'begin'#10'  Result := AValue * 2;'#10'end;'#10#10 +
    'function TEngine.Scale(AValue: Integer): Integer;'#10'begin'#10'  Result := Compute(AValue) + 1;'#10'end;'#10#10'end.'#10;
  UMid = 'unit uMid;'#10#10'interface'#10#10'uses'#10'  uCore;'#10#10'function RunOne(AEngine: TEngine; AValue: Integer): Integer;'#10#10'implementation'#10#10 +
    'function RunOne(AEngine: TEngine; AValue: Integer): Integer;'#10'begin'#10'  Result := AEngine.Compute(AValue);'#10'end;'#10#10'end.'#10;
  UTop = 'unit uTop;'#10#10'interface'#10#10'uses'#10'  uCore, uMid;'#10#10'function Drive(AValue: Integer): Integer;'#10#10'implementation'#10#10 +
    'function Drive(AValue: Integer): Integer;'#10'var'#10'  E: TEngine;'#10'begin'#10'  E := TEngine.Create;'#10'  Result := RunOne(E, AValue) + E.Scale(AValue);'#10'end;'#10#10'end.'#10;
  UExtraA = 'unit uExtraA;'#10#10'interface'#10#10'uses'#10'  uCore;'#10#10'function AlphaUse(AEngine: TEngine): Integer;'#10#10'implementation'#10#10 +
    'function AlphaUse(AEngine: TEngine): Integer;'#10'begin'#10'  Result := AEngine.Compute(7);'#10'end;'#10#10'end.'#10;
  UExtraB = 'unit uExtraB;'#10#10'interface'#10#10'uses'#10'  uCore;'#10#10'function BetaUse(AEngine: TEngine): Integer;'#10#10'implementation'#10#10 +
    'function BetaUse(AEngine: TEngine): Integer;'#10'begin'#10'  Result := AEngine.Scale(9);'#10'end;'#10#10'end.'#10;
  RefSql = 'SELECT f.path, r.start_line, r.start_col, r.name_text, COALESCE(r.receiver_text,''<NULL>''), COALESCE(r.external_target,''<NULL>'') FROM refs r JOIN files f ON f.id = r.file_id ORDER BY f.path, r.start_line, r.start_col, r.name_text';
  EdgeSql = 'SELECT f.path, r.start_line, r.start_col, r.name_text, COALESCE(s.qualified_name,''?''), COALESCE(e.confidence,'''') FROM call_edges e JOIN refs r ON r.id = e.ref_id JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = e.target_symbol_id ORDER BY f.path, r.start_line, r.start_col';

procedure Dump(pFx: TC4Fx; const pDb: string; out pText: string; out pEdges, pRefs: Integer);
begin
  pText:= '';
  pEdges:= 0;
  pRefs:= 0;
  var R: TTwinRows:= TT4.Q(pFx, pDb, RefSql);
  for var Row: TArray<string> in R.Rows do
  begin
    pText:= pText + 'REF|' + string.Join('|', Row) + #10;
    Inc(pRefs);
  end;
  var E: TTwinRows:= TT4.Q(pFx, pDb, EdgeSql);
  for var Row: TArray<string> in E.Rows do
  begin
    pText:= pText + 'EDGE|' + string.Join('|', Row) + #10;
    Inc(pEdges);
  end;
end;

procedure TDLT4fs15ScopedResolveEquivalenceTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-sre');
  var SavedVar: string:= GetEnvironmentVariable(NoScopedVar);
  try
    Fx.Put('src\uCore.pas', UCore);
    Fx.Put('src\uMid.pas', UMid);
    Fx.Put('src\uTop.pas', UTop);
    Fx.Put('src\uExtraA.pas', UExtraA);
    Fx.Put('src\uExtraB.pas', UExtraB);
    var DbScoped: string:= TT4fDb.Guard(Fx.P('scoped.sqlite'));
    var DbWhole: string:= TT4fDb.Guard(Fx.P('whole.sqlite'));
    Winapi.Windows.SetEnvironmentVariable(NoScopedVar, nil);
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', DbScoped]);
    CopyFile(PChar(DbScoped), PChar(DbWhole), False);
    // Edit a BODY only -- no type added or removed, so ScopedResolveIsSound holds.
    Fx.Put('src\uCore.pas', Fx.Text('src\uCore.pas').Replace('Result := AValue * 2;', 'Result := (AValue * 2) + 0;'));
    var OutScoped: string:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', DbScoped]).Both;
    Winapi.Windows.SetEnvironmentVariable(NoScopedVar, '1');
    var OutWhole: string:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', DbWhole]).Both;
    Winapi.Windows.SetEnvironmentVariable(NoScopedVar, nil);
    FRec.Add(IdScoped, ContainsText(OutScoped, 'affected call-site ref(s)'), OutScoped);
    FRec.Add(IdWhole, ContainsText(OutWhole, 'WHOLE DB'), OutWhole);
    var DumpS, DumpW: string;
    var EdgesS, RefsS, EdgesW, RefsW: Integer;
    Dump(Fx, DbScoped, DumpS, EdgesS, RefsS);
    Dump(Fx, DbWhole, DumpW, EdgesW, RefsW);
    FRec.Add(IdEdges, EdgesS >= MinEdges, 'edges=' + IntToStr(EdgesS));
    FRec.Add(IdRefs, RefsS >= MinRefs, 'refs=' + IntToStr(RefsS));
    FRec.Add(IdSame, DumpS = DumpW, 'scoped=' + IntToStr(DumpS.Length) + ' whole=' + IntToStr(DumpW.Length));
  finally
    if SavedVar = '' then Winapi.Windows.SetEnvironmentVariable(NoScopedVar, nil)
    else Winapi.Windows.SetEnvironmentVariable(NoScopedVar, PChar(SavedVar));
    Fx.Free;
  end;
end;

procedure TDLT4fs15ScopedResolveEquivalenceTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15ScopedResolveEquivalenceTest.T1S15ScopedEquivCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15ScopedEquivCheck', [IdScoped, IdWhole, IdEdges, IdRefs, IdSame]);
  TDUnitX.RegisterTestFixture(TDLT4fs15ScopedResolveEquivalenceTest);

end.
