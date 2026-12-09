unit DLT.T4fs15.ScopedResolveAdditions;

/// <summary>Twin of run_scoped_resolve_additions.ps1: a run that ADDS a type name (uNew: TNew = class(TBase)) may scope the call-resolve and must still produce the whole-database answer. Default (nothing set) scopes and equals the whole DB; DRAGLINT_SCOPED_RESOLVE_ADDITIONS=permissive scopes and DROPS the inherited edge X.Ping -> uBase.TBase.Ping (the positive control); =0 declines on the type-name gate and is byte-identical to the whole DB.</summary>
/// <remarks>Twin of run_scoped_resolve_additions.ps1, 9 checks 1:1. Six-unit fixture (the corpus must stay over the 1-in-3 limit), four DB copies of one base index, one engine run each with exactly one hatch set (both hatches cleared and restored around each spawn). The edge dump (file name, line, column, name, target qualified name, confidence, receiver type) is read with the engine sql verb; its membership tests are case-insensitive like PowerShell -notcontains. Spawned private engine on scratch DBs. Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_scoped_resolve_additions.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15ScopedResolveAdditionsTest = class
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
    procedure T1S15ScopedAddCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4ds1.Common,
  DLT.TwinKit;

const
  FillerCount = 3;
  NoScopedVar = 'DRAGLINT_NO_SCOPED_RESOLVE';
  AdditionsVar = 'DRAGLINT_SCOPED_RESOLVE_ADDITIONS';
  IdWholePath = 'CONTROL: whole-DB run took the WHOLE DB path';
  IdFlip = 'THE FLIP: with NOTHING set, an addition run takes the SCOPED path';
  IdPermPath = 'CONTROL: permissive run took the SCOPED path too';
  IdOffPath = 'OFF SWITCH: =0 sends the same addition run to the WHOLE DB';
  IdOffGate = 'OFF SWITCH: and it declines on the TYPE-NAME gate, not something else';
  IdHazard = 'CONTROL: the whole-DB run really does bind X.Ping to the untouched TBase.Ping';
  IdDefault = 'DEFAULT addition-scoped resolve equals the whole-DB resolve';
  IdOffSame = 'OFF SWITCH: its declined pass is byte-identical to the whole-DB pass';
  IdPerm = 'POSITIVE CONTROL: permissive (widening off) DROPS the inherited edge';
  UBase = 'unit uBase;'#10#10'interface'#10#10'type'#10'  TBase = class'#10'  public'#10'    procedure Ping;'#10'  end;'#10#10'implementation'#10#10'procedure TBase.Ping;'#10'begin'#10'end;'#10#10'end.'#10;
  UConsumer = 'unit uConsumer;'#10#10'interface'#10#10'uses'#10'  uNew;'#10#10'procedure Go;'#10#10'implementation'#10#10'procedure Go;'#10'var'#10'  X: TNew;'#10'begin'#10'  X := TNew.Create;'#10'  X.Ping;'#10'end;'#10#10'end.'#10;
  UFill = 'unit uFill%0:d;'#10#10'interface'#10#10'type'#10'  TFill%0:d = class'#10'  public'#10'    procedure Work%0:d;'#10'  end;'#10#10'procedure Drive%0:d;'#10#10'implementation'#10#10 +
    'procedure TFill%0:d.Work%0:d;'#10'begin'#10'end;'#10#10'procedure Drive%0:d;'#10'var'#10'  F: TFill%0:d;'#10'begin'#10'  F := TFill%0:d.Create;'#10'  F.Work%0:d;'#10'end;'#10#10'end.'#10;
  UNew = 'unit uNew;'#10#10'interface'#10#10'uses'#10'  uBase;'#10#10'type'#10'  TNew = class(TBase)'#10'  end;'#10#10'implementation'#10#10'end.'#10;
  EdgeSql = 'SELECT f.path, r.start_line, r.start_col, r.name_text, COALESCE(s.qualified_name,''?''), COALESCE(e.confidence,''''), COALESCE(rt.qualified_name,''<NULL>'') ' +
    'FROM call_edges e JOIN refs r ON r.id = e.ref_id JOIN files f ON f.id = r.file_id LEFT JOIN symbols s ON s.id = e.target_symbol_id ' +
    'LEFT JOIN symbols rt ON rt.id = e.receiver_type_symbol_id ORDER BY f.path, r.start_line, r.start_col, r.name_text';

function DumpEdges(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= '';
  var R: TTwinRows:= TT4.Q(pFx, pDb, EdgeSql);
  for var Row: TArray<string> in R.Rows do
  begin
    var Cells: TArray<string>:= Copy(Row);
    Cells[0]:= TPath.GetFileName(Cells[0]);
    Result:= Result + 'EDGE|' + string.Join('|', Cells) + #10;
  end;
  if Result = '' then Result:= #10;
end;

function DumpLines(const pDump: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pDump.Replace(#13#10, #10).Split([#10]) do
    if L <> '' then Result:= Result + [L];
end;

function RunIndex(pFx: TC4Fx; const pDb, pNoScoped, pAdditions: string): string;
begin
  Winapi.Windows.SetEnvironmentVariable(NoScopedVar, nil);
  Winapi.Windows.SetEnvironmentVariable(AdditionsVar, nil);
  if pNoScoped <> '' then Winapi.Windows.SetEnvironmentVariable(NoScopedVar, PChar(pNoScoped));
  if pAdditions <> '' then Winapi.Windows.SetEnvironmentVariable(AdditionsVar, PChar(pAdditions));
  try
    Result:= TT3.Go(pFx, ['index', pFx.P('src'), '--db', pDb]).Both;
  finally
    Winapi.Windows.SetEnvironmentVariable(NoScopedVar, nil);
    Winapi.Windows.SetEnvironmentVariable(AdditionsVar, nil);
  end;
end;

function ContainsCi(const pHay: TArray<string>; const pItem: string): Boolean;
begin
  for var S: string in pHay do
    if SameText(S, pItem) then Exit(True);
  Result:= False;
end;

procedure TDLT4fs15ScopedResolveAdditionsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-sra');
  var SavedNo: string:= GetEnvironmentVariable(NoScopedVar);
  var SavedAdd: string:= GetEnvironmentVariable(AdditionsVar);
  try
    Fx.Put('src\uBase.pas', UBase);
    Fx.Put('src\uConsumer.pas', UConsumer);
    for var N: Integer:= 1 to FillerCount do
      Fx.Put('src\uFill' + IntToStr(N) + '.pas', Format(UFill, [N]));
    var DbBase: string:= TT4fDb.Guard(Fx.P('base.sqlite'));
    var DbWhole: string:= TT4fDb.Guard(Fx.P('whole.sqlite'));
    var DbDefault: string:= TT4fDb.Guard(Fx.P('default.sqlite'));
    var DbPerm: string:= TT4fDb.Guard(Fx.P('permissive.sqlite'));
    var DbOff: string:= TT4fDb.Guard(Fx.P('off.sqlite'));
    // 1. index WITHOUT uNew -- X.Ping cannot resolve yet
    Winapi.Windows.SetEnvironmentVariable(NoScopedVar, nil);
    Winapi.Windows.SetEnvironmentVariable(AdditionsVar, nil);
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', DbBase]);
    for var Copy1: string in [DbWhole, DbDefault, DbPerm, DbOff] do
      TFile.Copy(DbBase, Copy1, True);
    // 2. ADD the new unit. Nothing else on disk changes.
    Fx.Put('src\uNew.pas', UNew);
    var OutWhole: string:= RunIndex(Fx, DbWhole, '1', '');
    var OutDefault: string:= RunIndex(Fx, DbDefault, '', '');
    var OutPerm: string:= RunIndex(Fx, DbPerm, '', 'permissive');
    var OutOff: string:= RunIndex(Fx, DbOff, '', '0');
    FRec.Add(IdWholePath, TRegEx.IsMatch(OutWhole, 'WHOLE DB', [roIgnoreCase]), OutWhole);
    FRec.Add(IdFlip, TRegEx.IsMatch(OutDefault, 'affected call-site ref\(s\)', [roIgnoreCase]), OutDefault);
    FRec.Add(IdPermPath, TRegEx.IsMatch(OutPerm, 'affected call-site ref\(s\)', [roIgnoreCase]), OutPerm);
    FRec.Add(IdOffPath, TRegEx.IsMatch(OutOff, 'WHOLE DB', [roIgnoreCase]), OutOff);
    FRec.Add(IdOffGate, TRegEx.IsMatch(OutOff, 'changed the set of declared type names', [roIgnoreCase]), OutOff);
    var DumpW: string:= DumpEdges(Fx, DbWhole);
    var DumpX: string:= DumpEdges(Fx, DbDefault);
    var DumpP: string:= DumpEdges(Fx, DbPerm);
    var DumpO: string:= DumpEdges(Fx, DbOff);
    var Binds: Boolean:= False;
    for var L: string in DumpLines(DumpW) do
      if TRegEx.IsMatch(L, '^EDGE\|uConsumer\.pas\|', [roIgnoreCase]) and TRegEx.IsMatch(L, 'Ping', [roIgnoreCase]) and TRegEx.IsMatch(L, 'TBase', [roIgnoreCase]) then
        Binds:= True;
    FRec.Add(IdHazard, Binds, DumpW);
    FRec.Add(IdDefault, DumpX = DumpW, 'default=' + IntToStr(DumpX.Length) + ' whole=' + IntToStr(DumpW.Length));
    FRec.Add(IdOffSame, DumpO = DumpW, 'off=' + IntToStr(DumpO.Length) + ' whole=' + IntToStr(DumpW.Length));
    var PermLines: TArray<string>:= DumpLines(DumpP);
    var Missing: string:= '';
    var AnyMissing: Boolean:= False;
    for var L: string in DumpLines(DumpW) do
      if not ContainsCi(PermLines, L) then
      begin
        AnyMissing:= True;
        Missing:= Missing + (if Missing = '' then '' else #10) + L;
      end;
    FRec.Add(IdPerm, AnyMissing and TRegEx.IsMatch(Missing, 'uConsumer\.pas\|.*Ping\|uBase\.TBase\.Ping', [roIgnoreCase]), 'permissive is missing: ' + Missing);
  finally
    if SavedNo = '' then Winapi.Windows.SetEnvironmentVariable(NoScopedVar, nil)
    else Winapi.Windows.SetEnvironmentVariable(NoScopedVar, PChar(SavedNo));
    if SavedAdd = '' then Winapi.Windows.SetEnvironmentVariable(AdditionsVar, nil)
    else Winapi.Windows.SetEnvironmentVariable(AdditionsVar, PChar(SavedAdd));
    Fx.Free;
  end;
end;

procedure TDLT4fs15ScopedResolveAdditionsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15ScopedResolveAdditionsTest.T1S15ScopedAddCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15ScopedAddCheck', [IdWholePath, IdFlip, IdPermPath, IdOffPath, IdOffGate, IdHazard, IdDefault, IdOffSame, IdPerm]);
  TDUnitX.RegisterTestFixture(TDLT4fs15ScopedResolveAdditionsTest);

end.
