unit DLT.T4bs4.UsesRecoverWriteGuard;

/// <summary>Twin of run_uses_recover_write_guard.ps1: uses-recover --apply (149-HW write path): a read run writes nothing, --apply stores one hpp files row per recovered header with unit_uses rows and binds the project row, a second apply is a no-op, a header no longer recovered loses its row, the binding survives a re-index, and --project reads DCC_UnitAlias.</summary>
/// <remarks>Same 35 checks as the runner (one test per Check line). Fixture tests\fixtures\uses-recover: src\*.dpr is copied to the scratch folder, hpp, rtlsrc and src-alias are read in place. sql rows are read through TT3.Sql (positional rows mapped onto column names). The engine is SPAWNED (DLT.T3s1.Common). Category t4bs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_recover_write_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs4')]
  TDLT4bs4UsesRecoverWriteGuardTest = class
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
    procedure T1UsesRecoverWriteGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Hash,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

function Leaf(const pPath: string): string;
begin
  Result:= (if pPath = '' then '' else TPath.GetFileName(pPath));
end;

function RootOf(const pText: string): TJSONObject;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf('{');
  if B >= 0 then
  begin
    var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(B));
    if J is TJSONObject then
      Result:= TJSONObject(J)
    else
      J.Free;
  end;
end;

function UnitsKey(const pText: string): string;
begin
  Result:= '';
  var R: TJSONObject:= RootOf(pText);
  if R = nil then
    Exit;
  try
    var Parts: TArray<string>:= nil;
    var Us: TJSONValue:= R.FindValue('units');
    if Us is TJSONArray then
      for var U: TJSONValue in TJSONArray(Us) do
      begin
        var L: string:= '';
        var UsRows: TJSONValue:= U.FindValue('uses');
        if UsRows is TJSONArray then
          for var X: TJSONValue in TJSONArray(UsRows) do
            L:= L + (if L = '' then '' else ',') + X.GetValue<string>('unit', '') + '=' + X.GetValue<string>('status', '');
        Parts:= Parts + [U.GetValue<string>('unit', '') + ':' + U.GetValue<string>('reach', '') + ':' + L];
      end;
    var Nh: TJSONValue:= R.FindValue('no_header');
    if Nh is TJSONArray then
      for var N: TJSONValue in TJSONArray(Nh) do
        Parts:= Parts + ['nohdr:' + N.GetValue<string>('unit', '')];
    Result:= string.Join(';', Parts);
  finally
    R.Free;
  end;
end;

function NoHdrCount(const pText, pUnit: string): Integer;
begin
  Result:= 0;
  var R: TJSONObject:= RootOf(pText);
  if R = nil then
    Exit;
  try
    var Nh: TJSONValue:= R.FindValue('no_header');
    if Nh is TJSONArray then
      for var N: TJSONValue in TJSONArray(Nh) do
        if N.GetValue<string>('unit', '') = pUnit then
          Inc(Result);
  finally
    R.Free;
  end;
end;

function AliasOf(const pText, pUnit: string): string;
begin
  Result:= '';
  var R: TJSONObject:= RootOf(pText);
  if R = nil then
    Exit;
  try
    var A: TJSONValue:= R.FindValue('aliases');
    if A is TJSONArray then
      for var N: TJSONValue in TJSONArray(A) do
        if N.GetValue<string>('unit', '') = pUnit then
          Result:= Result + '[' + N.GetValue<string>('to', '') + '|' + N.GetValue<string>('status', '') + ']';
  finally
    R.Free;
  end;
end;

function AppliedFiles(const pText: string): Integer;
begin
  Result:= -1;
  var R: TJSONObject:= RootOf(pText);
  if R = nil then
    Exit;
  try
    var A: TJSONValue:= R.FindValue('applied');
    if A <> nil then
      Result:= A.GetValue<Integer>('files', -1);
  finally
    R.Free;
  end;
end;

function HasApplied(const pText: string): Boolean;
begin
  Result:= False;
  var R: TJSONObject:= RootOf(pText);
  if R = nil then
    Exit;
  try
    Result:= R.FindValue('applied') <> nil;
  finally
    R.Free;
  end;
end;

function HppNames(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= '';
  var Q: TTwinRows:= TT3.Sql(pFx, pDb, 'SELECT id, path, language FROM files WHERE language = ''hpp'' ORDER BY path');
  for var I: Integer:= 0 to Q.Count - 1 do
    Result:= Result + (if Result = '' then '' else ',') + Leaf(Q.Cell(I, 'path'));
end;

function Dump(pFx: TC4Fx; const pDb: string): string;
begin
  Result:= '';
  var H: TTwinRows:= TT3.Sql(pFx, pDb, 'SELECT id, path, language FROM files WHERE language = ''hpp'' ORDER BY path');
  for var I: Integer:= 0 to H.Count - 1 do
    Result:= Result + 'F ' + Leaf(H.Cell(I, 'path')) + ' ' + H.Cell(I, 'language') + #10;
  var U: TTwinRows:= TT3.Sql(pFx, pDb, 'SELECT f.path AS src, u.unit_name, u.section, u.origin_path, t.path AS dst FROM unit_uses u JOIN files f ON f.id = u.file_id LEFT JOIN files t ON t.id = u.target_file_id ORDER BY f.path, u.unit_name');
  for var I: Integer:= 0 to U.Count - 1 do
    Result:= Result + 'U ' + Leaf(U.Cell(I, 'src')) + ' ' + U.Cell(I, 'unit_name') + ' ' + U.Cell(I, 'section') + ' ' + Leaf(U.Cell(I, 'origin_path')) + ' -> ' + Leaf(U.Cell(I, 'dst')) + #10;
end;

procedure TDLT4bs4UsesRecoverWriteGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs4urw');
  try
    var FixRel: string:= 'tests\fixtures\uses-recover';
    TT4s.CopyTop(Fx, FixRel + '\src', 'src');
    var ProjDb: string:= Fx.P('proj.sqlite');
    var CtlDb: string:= Fx.P('ctl.sqlite');
    var LibDb: string:= Fx.P('lib.sqlite');
    var AliasDb: string:= Fx.P('alias.sqlite');
    var Hpp: string:= TT4s.Repo(FixRel + '\hpp');
    var Dproj: string:= TT4s.Repo(FixRel + '\src-alias\Probe3.dproj');
    var QUses: string:= 'SELECT f.path AS src, u.unit_name, u.section, u.origin_path, t.path AS dst FROM unit_uses u JOIN files f ON f.id = u.file_id LEFT JOIN files t ON t.id = u.target_file_id ORDER BY f.path, u.unit_name';
    FRec.Add('setup: project fixture indexed', TT3.Go(Fx, ['index', Fx.P('src'), '--db', ProjDb]).ExitCode = 0);
    FRec.Add('setup: control project fixture indexed', TT3.Go(Fx, ['index', Fx.P('src'), '--db', CtlDb]).ExitCode = 0);
    FRec.Add('setup: library fixture indexed', TT3.Go(Fx, ['index', TT4s.Repo(FixRel + '\rtlsrc'), '--db', LibDb]).ExitCode = 0);
    var Base: TArray<string>:= ['uses-recover', '--db', ProjDb, '--hpp-dir', Hpp, '--library-db', LibDb, '--json'];
    var Before: string:= UnitsKey(TT3.Go(Fx, Base).StdOut);
    FRec.Add('setup: read report recovers FixLibA + FixLibB', TT4s.Rx(Before, 'FixLibA:direct') and TT4s.Rx(Before, 'FixLibB:header'), Before);

    // 1: positive control, no --apply writes nothing
    var Sha0: string:= THashSHA2.GetHashStringFromFile(CtlDb);
    var R1: TDLProcResult:= TT3.Go(Fx, ['uses-recover', '--db', CtlDb, '--hpp-dir', Hpp, '--library-db', LibDb, '--json']);
    FRec.Add('1 read run exits 0', R1.ExitCode = 0, 'exit ' + IntToStr(R1.ExitCode));
    FRec.Add('1 read run: DB bytes unchanged', THashSHA2.GetHashStringFromFile(CtlDb) = Sha0);
    FRec.Add('1 read run: 0 header rows', HppNames(Fx, CtlDb) = '');
    FRec.Add('1 read run: no "applied" member', (RootOf(R1.StdOut) <> nil) and not HasApplied(R1.StdOut), R1.StdOut.Trim);

    // 2: --apply stores the header rows and binds the project row
    var R2: TDLProcResult:= TT3.Go(Fx, Base + ['--apply']);
    FRec.Add('2 apply exits 0', R2.ExitCode = 0, 'exit ' + IntToStr(R2.ExitCode) + ' ' + R2.StdOut.Trim);
    FRec.Add('2 json reports applied files=2', AppliedFiles(R2.StdOut) = 2, R2.StdOut.Trim);
    var Names2: string:= HppNames(Fx, ProjDb);
    FRec.Add('2 two header file rows (FixLibA.hpp, FixLibB.hpp)', Names2 = 'FixLibA.hpp,FixLibB.hpp', Names2);
    var UsRows: TTwinRows:= TT3.Sql(Fx, ProjDb, QUses);
    var ANames: string:= '';
    var ABad: Integer:= 0;
    var ACnt: Integer:= 0;
    var ABadOrig: Integer:= 0;
    var AB: Integer:= -1;
    var AR: Integer:= -1;
    var PA: Integer:= -1;
    var PaCnt: Integer:= 0;
    var NhCnt: Integer:= 0;
    var Nh: Integer:= -1;
    for var I: Integer:= 0 to UsRows.Count - 1 do
    begin
      if Leaf(UsRows.Cell(I, 'src')) = 'FixLibA.hpp' then
      begin
        Inc(ACnt);
        ANames:= ANames + (if ANames = '' then '' else ',') + UsRows.Cell(I, 'unit_name');
        if UsRows.Cell(I, 'section') <> 'interface' then
          Inc(ABad);
        if Leaf(UsRows.Cell(I, 'origin_path')) <> 'FixLibA.hpp' then
          Inc(ABadOrig);
        if UsRows.Cell(I, 'unit_name') = 'FixLibB' then
          AB:= I;
        if UsRows.Cell(I, 'unit_name') = 'FixRtl' then
          AR:= I;
      end;
      if (Leaf(UsRows.Cell(I, 'src')) = 'Probe.dpr') and (UsRows.Cell(I, 'unit_name') = 'FixLibA') then
      begin
        Inc(PaCnt);
        PA:= I;
      end;
      if UsRows.Cell(I, 'unit_name') = 'NoHdrLib' then
      begin
        Inc(NhCnt);
        Nh:= I;
      end;
    end;
    FRec.Add('2 FixLibA.hpp -> FixLibB, FixRtl (no System/SysInit)', ANames = 'FixLibB,FixRtl', ANames);
    FRec.Add('2 header rows are section interface', (ABad = 0) and (ACnt > 0));
    FRec.Add('2 header rows carry origin_path = the header', (ABadOrig = 0) and (ACnt > 0));
    FRec.Add('2 Probe.dpr uses FixLibA -> FixLibA.hpp (target_file_id bound)', (PaCnt = 1) and (Leaf(UsRows.Cell(PA, 'dst')) = 'FixLibA.hpp'), Dump(Fx, ProjDb));
    FRec.Add('2 FixLibA.hpp uses FixLibB -> FixLibB.hpp', (AB >= 0) and (Leaf(UsRows.Cell(AB, 'dst')) = 'FixLibB.hpp'));
    FRec.Add('2 FixRtl (library) stays unbound in the project DB', (AR >= 0) and (UsRows.Cell(AR, 'dst') = ''));
    FRec.Add('2 NoHdrLib (no header) stays unbound', (NhCnt = 1) and (UsRows.Cell(Nh, 'dst') = ''));

    // 3: idempotent; the read report does not change after --apply
    var Dump1: string:= Dump(Fx, ProjDb);
    var R3: TDLProcResult:= TT3.Go(Fx, Base + ['--apply']);
    FRec.Add('3 second apply exits 0', R3.ExitCode = 0, 'exit ' + IntToStr(R3.ExitCode));
    var Dump2: string:= Dump(Fx, ProjDb);
    FRec.Add('3 rows identical after a second apply', TT4s.Rx(Dump1, 'F FixLibA.hpp hpp') and (Dump1 = Dump2), #10 + '--1--' + #10 + Dump1 + '--2--' + #10 + Dump2);
    var After: string:= UnitsKey(TT3.Go(Fx, Base).StdOut);
    FRec.Add('3 read report after apply = before apply', After = Before, 'before=' + Before + ' after=' + After);

    // 4: replacement: a header no longer recovered loses its row
    TT3.Go(Fx, ['uses-recover', '--db', ProjDb, '--hpp-dir', Hpp, '--apply', '--json']);
    var Names4: string:= HppNames(Fx, ProjDb);
    FRec.Add('4 without --library-db FixRtl.hpp is stored too', Names4 = 'FixLibA.hpp,FixLibB.hpp,FixRtl.hpp', Names4);
    TT3.Go(Fx, Base + ['--apply']);
    var Names4b: string:= HppNames(Fx, ProjDb);
    FRec.Add('4 with --library-db again FixRtl.hpp is removed', Names4b = 'FixLibA.hpp,FixLibB.hpp', Names4b);
    FRec.Add('4 rows back to the step-2 state', TT4s.Rx(Dump1, 'F FixLibA.hpp hpp') and (Dump(Fx, ProjDb) = Dump1), Dump(Fx, ProjDb));

    // 5: the binding survives a re-index of the project
    var Probe: string:= Fx.P('src\Probe.dpr');
    TFile.AppendAllText(Probe, #13#10'{ touched by the guard }'#13#10, TEncoding.ASCII);
    TFile.SetLastWriteTime(Probe, Now + 1 / 1440);  // dl:ok large-magic-number@b190, magic-literal@b190 -- REVIEWED 2026-12-06 DTEST4B: expected fixture value copied from the runner check; REVIEWED 2026-12-06 DTEST4B: expected fixture line / count / literal copied from the runner check
    FRec.Add('5 re-index exits 0', TT3.Go(Fx, ['index', Fx.P('src'), '--db', ProjDb]).ExitCode = 0);
    var U5: TTwinRows:= TT3.Sql(Fx, ProjDb, QUses);
    var P5: Integer:= 0;
    var P5Ok: Boolean:= False;
    for var I: Integer:= 0 to U5.Count - 1 do
      if (Leaf(U5.Cell(I, 'src')) = 'Probe.dpr') and (U5.Cell(I, 'unit_name') = 'FixLibA') then
      begin
        Inc(P5);
        P5Ok:= Leaf(U5.Cell(I, 'dst')) = 'FixLibA.hpp';
      end;
    FRec.Add('5 Probe.dpr uses FixLibA still -> FixLibA.hpp', (P5 = 1) and P5Ok, Dump(Fx, ProjDb));
    FRec.Add('5 header rows survive the re-index', HppNames(Fx, ProjDb) = 'FixLibA.hpp,FixLibB.hpp');

    // 6: unit aliases from --project (DCC_UnitAlias)
    FRec.Add('6 alias fixture indexed', TT3.Go(Fx, ['index', TT4s.Repo(FixRel + '\src-alias'), '--db', AliasDb]).ExitCode = 0);
    var J6a: string:= TT3.Go(Fx, ['uses-recover', '--db', AliasDb, '--hpp-dir', Hpp, '--library-db', LibDb, '--json']).StdOut;
    FRec.Add('6 control: without --project OldName is under no_header', (RootOf(J6a) <> nil) and (NoHdrCount(J6a, 'OldName') = 1), UnitsKey(J6a));
    var R6: TDLProcResult:= TT3.Go(Fx, ['uses-recover', '--db', AliasDb, '--hpp-dir', Hpp, '--library-db', LibDb, '--project', Dproj, '--json']);
    FRec.Add('6 --project exits 0', R6.ExitCode = 0, 'exit ' + IntToStr(R6.ExitCode));
    FRec.Add('6 with --project OldName is no longer under no_header', (RootOf(R6.StdOut) <> nil) and (NoHdrCount(R6.StdOut, 'OldName') = 0), R6.StdOut.Trim);
    FRec.Add('6 aliases lists OldName -> FixRtl (library)', AliasOf(R6.StdOut, 'OldName') = '[FixRtl|library]', R6.StdOut.Trim);
    FRec.Add('6 Delphi-targets default alias WinProcs -> Winapi.Windows', TT4s.Rx(AliasOf(R6.StdOut, 'WinProcs'), '^\[Winapi\.Windows\|'), R6.StdOut.Trim);
    FRec.Add('6 control: without --project WinProcs is under no_header', (RootOf(J6a) <> nil) and (NoHdrCount(J6a, 'WinProcs') = 1));
    FRec.Add('6 missing --project file exits 2', TT3.Go(Fx, ['uses-recover', '--db', AliasDb, '--hpp-dir', Hpp, '--project', Fx.P('nope.dproj')]).ExitCode = 2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs4UsesRecoverWriteGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs4UsesRecoverWriteGuardTest.T1UsesRecoverWriteGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UsesRecoverWriteGuardCheck', ['setup: project fixture indexed',
    'setup: control project fixture indexed',
    'setup: library fixture indexed',
    'setup: read report recovers FixLibA + FixLibB',
    '1 read run exits 0',
    '1 read run: DB bytes unchanged',
    '1 read run: 0 header rows',
    '1 read run: no "applied" member',
    '2 apply exits 0',
    '2 json reports applied files=2',
    '2 two header file rows (FixLibA.hpp, FixLibB.hpp)',
    '2 FixLibA.hpp -> FixLibB, FixRtl (no System/SysInit)',
    '2 header rows are section interface',
    '2 header rows carry origin_path = the header',
    '2 Probe.dpr uses FixLibA -> FixLibA.hpp (target_file_id bound)',
    '2 FixLibA.hpp uses FixLibB -> FixLibB.hpp',
    '2 FixRtl (library) stays unbound in the project DB',
    '2 NoHdrLib (no header) stays unbound',
    '3 second apply exits 0',
    '3 rows identical after a second apply',
    '3 read report after apply = before apply',
    '4 without --library-db FixRtl.hpp is stored too',
    '4 with --library-db again FixRtl.hpp is removed',
    '4 rows back to the step-2 state',
    '5 re-index exits 0',
    '5 Probe.dpr uses FixLibA still -> FixLibA.hpp',
    '5 header rows survive the re-index',
    '6 alias fixture indexed',
    '6 control: without --project OldName is under no_header',
    '6 --project exits 0',
    '6 with --project OldName is no longer under no_header',
    '6 aliases lists OldName -> FixRtl (library)',
    '6 Delphi-targets default alias WinProcs -> Winapi.Windows',
    '6 control: without --project WinProcs is under no_header',
    '6 missing --project file exits 2']);
  TDUnitX.RegisterTestFixture(TDLT4bs4UsesRecoverWriteGuardTest);

end.