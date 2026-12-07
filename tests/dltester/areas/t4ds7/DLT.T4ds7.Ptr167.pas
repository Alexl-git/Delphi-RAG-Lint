unit DLT.T4ds7.Ptr167;

/// <summary>Twin of run_v167_PTR167.ps1: the BUILT-IN type Pointer (and any System built-in) is never typed or bound as a project's GENERIC type of the same name (the Spring4D shape Pointer<T>): not as the element type of a non-generic TList subscript through a conditional copy of System.Classes, not as the type of a variable / Result declared Pointer, not as the target of the bare Pointer type use itself; controls: the generic still binds when named with its type argument and the project's non-generic TBox still wins a bare TBox.</summary>
/// <remarks>All 18 checks (1:1). Fixture tests\fixtures\v167\ptr167 in a scratch folder with a private library index of its lib folder and a registry fixture (DRAGLINT_TEST_BDS_REGISTRY, saved and restored); ProjQ is indexed with conditionalCopies off (control) and auto (the copy). Spawned engine. Category t4ds7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_PTR167.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds7')]
  TDLT4ds7Ptr167Test = class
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
    procedure T1Ptr167Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.Generics.Collections,
  System.RegularExpressions,
  Winapi.Windows;

type
  /// <summary>One run: the fixture folder, the marker lines and the two project indexes (copies off / auto).</summary>
  TPtrRun = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FLines: TDictionary<string, Integer>;
    function Run(const pArgs: array of string): TDLProcResult;
    function Sql(const pDb, pQ: string): TTwinRows;
    function FactAt(const pDb, pM, pKind, pName, pTable: string): string;
    function UseAt(const pDb, pUnit, pM, pName: string): string;
    function Snap(const pDb: string): TDictionary<string, string>;
    function SnapText(pS: TDictionary<string, string>): string;
    procedure SetCopies(const pValue: string);
  public
    /// <summary>Creates the run.</summary>
    /// <param name="pRec">The recorder.</param>
    constructor Create(pRec: TC4Rec);
    /// <summary>Frees the marker table.</summary>
    destructor Destroy; override;
    /// <summary>Runs the whole script.</summary>
    /// <param name="pFx">The scratch folder.</param>
    procedure Go(pFx: TC4Fx);
  end;

constructor TPtrRun.Create(pRec: TC4Rec);
begin
  inherited Create;
  FRec:= pRec;
  FLines:= TDictionary<string, Integer>.Create;
end;

destructor TPtrRun.Destroy;
begin
  FLines.Free;
  inherited;
end;

function TPtrRun.Run(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT3.Go(FFx, pArgs);
end;

function TPtrRun.Sql(const pDb, pQ: string): TTwinRows;
begin
  Result:= TT3.Sql(FFx, pDb, pQ);
end;

procedure TPtrRun.SetCopies(const pValue: string);
begin
  TFile.WriteAllText(FFx.P('fx\.drag-lint.json'), '{ "settings": { "conditionalCopies": "' + pValue + '" } }', TEncoding.ASCII);
end;

function TPtrRun.FactAt(const pDb, pM, pKind, pName, pTable: string): string;
begin
  var G: TTwinRows:= Sql(pDb, 'SELECT t.type_qname AS tq, t.type_symbol_id AS tid, (SELECT s.qualified_name FROM symbols s WHERE s.id = t.type_symbol_id) AS tsq, r.id AS rid ' +
    'FROM refs r JOIN files f ON f.id = r.file_id LEFT JOIN ' + pTable + ' t ON t.ref_id = r.id ' +
    'WHERE lower(f.path) LIKE ''%\pmain.pas'' AND r.start_line = ' + IntToStr(FLines[pM]) + ' AND r.kind = ''' + pKind + ''' AND r.name_text = ''' + pName + ''' ORDER BY r.start_col');  // dl:ok dictionary-get-without-check@3ea3 -- REVIEWED 2026-12-06 DTEST4D: marker table filled from the fixture just read: a missing marker raising is the runner marker-not-found failure
  if G.Count < 1 then
    Exit('refs=0');
  if (G.Cell(0, 'tq') = '') and (G.Cell(0, 'tid') = '') then
    Exit('none');
  var B: string:= (if G.Cell(0, 'tid') = '' then '-' else if G.Cell(0, 'tsq') = 'Spring.Pointer' then 'gen' else 'sym:' + G.Cell(0, 'tsq'));
  Result:= G.Cell(0, 'tq') + '#' + B;
end;

function TPtrRun.UseAt(const pDb, pUnit, pM, pName: string): string;
begin
  var G: TTwinRows:= Sql(pDb, 'SELECT (SELECT s.qualified_name FROM symbols s WHERE s.id = r.symbol_id) AS q FROM refs r JOIN files f ON f.id = r.file_id ' +
    'WHERE lower(f.path) LIKE ''%\' + pUnit.ToLower + ''' AND r.start_line = ' + IntToStr(FLines[pM]) + ' AND r.kind = ''type_use'' AND r.name_text = ''' + pName + ''' ORDER BY r.start_col');  // dl:ok dictionary-get-without-check@e240 -- REVIEWED 2026-12-06 DTEST4D: marker table filled from the fixture just read: a missing marker raising is the runner marker-not-found failure
  if G.Count < 1 then
    Exit('refs=0');
  Result:= (if G.Cell(0, 'q') = '' then '-' else G.Cell(0, 'q'));
end;

function TPtrRun.Snap(const pDb: string): TDictionary<string, string>;
begin
  Result:= TDictionary<string, string>.Create;
  Result.Add('P1.sub', FactAt(pDb, 'P1', 'read', 'L', 'ref_subscript_types'));
  Result.Add('P1.P', FactAt(pDb, 'P1', 'write', 'P', 'ref_types'));
  Result.Add('P2.sub', FactAt(pDb, 'P2', 'member-access', 'Items', 'ref_subscript_types'));
  Result.Add('P2.Items', FactAt(pDb, 'P2', 'member-access', 'Items', 'ref_types'));
  Result.Add('P2.Result', FactAt(pDb, 'P2', 'write', 'Result', 'ref_types'));
  Result.Add('P4.N', FactAt(pDb, 'P4', 'write', 'N', 'ref_types'));
  Result.Add('P5.G', FactAt(pDb, 'P5', 'read', 'G', 'ref_types'));
  Result.Add('P6.C', FactAt(pDb, 'P6', 'write', 'C', 'ref_types'));
  Result.Add('P7.B', FactAt(pDb, 'P7', 'write', 'B', 'ref_types'));
  Result.Add('P8.GB', FactAt(pDb, 'P8', 'read', 'GB', 'ref_types'));
  Result.Add('D1.use', UseAt(pDb, 'PMain.pas', 'D1', 'Pointer'));
  Result.Add('D2.use', UseAt(pDb, 'PMain.pas', 'D2', 'Pointer'));
  Result.Add('D3.use', UseAt(pDb, 'PMain.pas', 'D3', 'Pointer'));
  Result.Add('D4.use', UseAt(pDb, 'PMain.pas', 'D4', 'Cardinal'));
  Result.Add('D5.use', UseAt(pDb, 'PMain.pas', 'D5', 'TBox'));
  Result.Add('D6.use', UseAt(pDb, 'PMain.pas', 'D6', 'TBox'));
  Result.Add('S1.use', UseAt(pDb, 'Spring.pas', 'S1', 'Pointer'));
end;

function TPtrRun.SnapText(pS: TDictionary<string, string>): string;  // dl:ok method-could-be-static@28e0 -- REVIEWED 2026-12-06 DTEST4D: helper kept beside the run state like the runner function it mirrors
begin
  Result:= '';
  for var K: string in ['P1.sub', 'P1.P', 'P2.sub', 'P2.Items', 'P2.Result', 'P4.N', 'P5.G', 'P6.C', 'P7.B', 'P8.GB', 'D1.use', 'D2.use', 'D3.use', 'D4.use', 'D5.use', 'D6.use', 'S1.use'] do
    Result:= Result + (if Result = '' then '' else '; ') + K + '=' + pS[K];  // dl:ok dictionary-get-without-check@2ecb -- REVIEWED 2026-12-06 DTEST4D: marker table filled from the fixture just read: a missing marker raising is the runner marker-not-found failure
end;

function IsGenericPointer(const pF: string): Boolean;
begin
  Result:= pF.EndsWith('#gen') or pF.StartsWith('Spring.Pointer#');
end;

procedure TPtrRun.Go(pFx: TC4Fx);
begin
  FFx:= pFx;
  pFx.CopyFixture('tests\fixtures\v167\ptr167', 'fx');
  var Work: string:= pFx.P('fx');
  var Lib: string:= Work + '\lib';
  var CopyPath: string:= (Lib + '\System.Classes.pas').ToLower;
  // lib\ is a registry library path (the closure stops there); the fixture replaces the whole registry.
  var RegFix: string:= pFx.P('bds-registry.json');
  var LibJ: string:= Lib.Replace('\', '\\');
  var LibPath: string:= '{ "Search Path": "' + LibJ + '", "Browsing Path": "" }';
  TFile.WriteAllText(RegFix, '{ "37.0": { "RootDir": "C:\\NoStudio", "Library": { "Win32": ' + LibPath + ', "Win64": ' + LibPath + ' }, "Environment Variables": {} } }', TEncoding.ASCII);
  pFx.Cwd:= Work;
  var Saved: string:= GetEnvironmentVariable('DRAGLINT_TEST_BDS_REGISTRY');
  SetEnvironmentVariable('DRAGLINT_TEST_BDS_REGISTRY', PChar(RegFix));
  try
    for var U: string in ['PMain.pas', 'Spring.pas'] do
    begin
      var Src: TArray<string>:= TFile.ReadAllLines(Work + '\' + U);
      for var I: Integer:= 0 to High(Src) do
      begin
        var M: TMatch:= TRegEx.Match(Src[I], '// ([PDS]\d)\b');
        if M.Success then
          FLines.AddOrSetValue(M.Groups[1].Value, I + 1);
      end;
    end;
    // I: library index, markers, both project runs
    var LibDb: string:= pFx.P('library.sqlite');
    var RL: TDLProcResult:= Run(['index', Lib, '--db', LibDb]);
    var LibRows: TTwinRows:= Sql(LibDb, 'SELECT qualified_name AS q FROM symbols WHERE qualified_name IN (''System.Classes.TList'', ''System.Classes.TList.Items'')');
    FRec.Add('I1 private library index over lib\ built: TList + TList.Items read back (2 rows)', (RL.ExitCode = 0) and (LibRows.Count = 2), RL.Both);
    FRec.Add('I2 markers P1..P8 + D1..D6 (PMain.pas) and S1 (Spring.pas) found (15)', FLines.Count = 15, IntToStr(FLines.Count));  // dl:ok magic-literal@c3c7 -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
    SetCopies('off');
    var DbOff: string:= pFx.P('projQ-off.sqlite');
    var RO: TDLProcResult:= Run(['index', '--project', Work + '\ProjQ.dproj', '--db', DbOff, '--library-db', LibDb]);
    var COff: TTwinRows:= Sql(DbOff, 'SELECT c.file_id AS id FROM project_copies c');
    var Gen: TTwinRows:= Sql(DbOff, 'SELECT s.signature AS sig FROM symbols s WHERE s.qualified_name IN (''Spring.Pointer'', ''Spring.Cardinal'', ''Spring.TBox'', ''Twins.TBox'')');
    FRec.Add('I3 control run (copies off): indexed, no project_copies row, the fixture types Spring.Pointer / Spring.Cardinal / Spring.TBox / Twins.TBox are 4 symbols', (RO.ExitCode = 0) and (COff.Count = 0) and (Gen.Count = 4), IntToStr(Gen.Count) + ' row(s)'#10 + RO.Both);  // dl:ok magic-literal@59e6 -- REVIEWED 2026-12-06 DTEST4D: expected fixture value, line number or limit copied 1:1 from the runner check
    SetCopies('auto');
    var DbAuto: string:= pFx.P('projQ-auto.sqlite');
    var RA: TDLProcResult:= Run(['index', '--project', Work + '\ProjQ.dproj', '--db', DbAuto, '--library-db', LibDb]);
    var CAuto: TTwinRows:= Sql(DbAuto, 'SELECT lower(f.path) AS p FROM project_copies c JOIN files f ON f.id = c.file_id');
    FRec.Add('I4 copy run (copies auto): exactly one project_copies row, lib\System.Classes.pas', (RA.ExitCode = 0) and (CAuto.Count = 1) and (CAuto.Cell(0, 'p') = CopyPath), IntToStr(CAuto.Count) + ' row(s)'#10 + RA.Both);
    var O: TDictionary<string, string>:= Snap(DbOff);
    var A: TDictionary<string, string>:= Snap(DbAuto);
    try
      var Show: string:= 'off:  ' + SnapText(O) + #10'      auto: ' + SnapText(A);
      var Missing: Integer:= 0;
      for var V: string in O.Values do
        if V = 'refs=0' then
          Inc(Missing);
      for var V: string in A.Values do
        if V = 'refs=0' then
          Inc(Missing);
      FRec.Add('I5 instrument: every probed ref read back in both runs', Missing = 0, Show);
      var POnly: TTwinRows:= Sql(DbAuto, 'SELECT s.qualified_name AS q FROM refs r JOIN files f ON f.id = r.file_id JOIN symbols s ON s.id = r.symbol_id WHERE lower(f.path) LIKE ''%\pmain.pas'' AND r.kind = ''call'' AND r.name_text = ''POnly'' AND r.start_line = ' + IntToStr(FLines['P3']));
      var Both: TFunc<string, TFunc<string, Boolean>, Boolean>:= function(pKey: string; pOk: TFunc<string, Boolean>): Boolean
        begin
          Result:= pOk(O[pKey]) and pOk(A[pKey]);
        end;
      // P: positive controls (green before and after PTR167)
      FRec.Add('P1 control (library): the L[0] subscript carries no generic-Pointer fact', not IsGenericPointer(O['P1.sub']), Show);
      FRec.Add('P2 copy is live: P3 L.POnly (PROJ_P-only) binds into the copy', (POnly.Count = 1) and (POnly.Cell(0, 'q') = 'System.Classes.TList.POnly'), Show);
      FRec.Add('P3 Pointer<Integer> named WITH its type argument binds the project generic in both runs: G typed and its type use bound Spring.Pointer',
        Both('P5.G', function(V: string): Boolean begin Result:= IsGenericPointer(V); end) and Both('D3.use', function(V: string): Boolean begin Result:= V = 'Spring.Pointer'; end), Show);
      FRec.Add('P4 a built-in with no project twin (N: Integer) is never typed by a project symbol',
        Both('P4.N', function(V: string): Boolean begin Result:= not V.Contains('#sym') and not V.EndsWith('#gen'); end), Show);
      FRec.Add('P5 the project''s own NON-generic TBox beside the generic TBox<T> still wins a bare TBox: B typed and its type use bound Twins.TBox',
        Both('P7.B', function(V: string): Boolean begin Result:= V.EndsWith('#sym:Twins.TBox'); end) and Both('D5.use', function(V: string): Boolean begin Result:= V = 'Twins.TBox'; end), Show);
      FRec.Add('P6 TBox<Integer> WITH its argument binds the generic: GB typed and its type use bound Spring.TBox',
        Both('P8.GB', function(V: string): Boolean begin Result:= V.EndsWith('#sym:Spring.TBox'); end) and Both('D6.use', function(V: string): Boolean begin Result:= V = 'Spring.TBox'; end), Show);
      // X: the contract
      FRec.Add('X1 copy run: the L[0] subscript (non-generic TList, Items: Pointer) is NOT typed as the generic Spring.Pointer<T>', not IsGenericPointer(A['P1.sub']), Show);
      FRec.Add('X2 copy run: L.Items[1] -- neither its subscript fact nor its type is the generic Spring.Pointer<T>', not IsGenericPointer(A['P2.sub']) and not IsGenericPointer(A['P2.Items']), Show);
      FRec.Add('X3 both runs: P (declared `P: Pointer`, the built-in) is NOT typed as the generic Spring.Pointer<T>',
        Both('P1.P', function(V: string): Boolean begin Result:= not IsGenericPointer(V); end), Show);
      FRec.Add('X4 both runs: Result of `function Run(..): Pointer` is NOT typed as the generic Spring.Pointer<T>',
        Both('P2.Result', function(V: string): Boolean begin Result:= not IsGenericPointer(V); end), Show);
      FRec.Add('X5 both runs: the bare type uses `: Pointer` (D1 result, D2 variable) are NOT bound to the generic Spring.Pointer<T>',
        Both('D1.use', function(V: string): Boolean begin Result:= V <> 'Spring.Pointer'; end) and Both('D2.use', function(V: string): Boolean begin Result:= V <> 'Spring.Pointer'; end), Show);
      FRec.Add('X6 both runs: a bare `Pointer` inside the unit that declares Pointer<T> (Spring.pas S1) is NOT bound to it',
        Both('S1.use', function(V: string): Boolean begin Result:= V <> 'Spring.Pointer'; end), Show);
      FRec.Add('X7 both runs: another built-in (C: Cardinal beside Cardinal<T>) -- neither C''s type nor its type use is the generic Spring.Cardinal<T>',
        Both('P6.C', function(V: string): Boolean begin Result:= not V.EndsWith('#sym:Spring.Cardinal'); end) and Both('D4.use', function(V: string): Boolean begin Result:= V <> 'Spring.Cardinal'; end), Show);
    finally
      A.Free;
      O.Free;
    end;
  finally
    SetEnvironmentVariable('DRAGLINT_TEST_BDS_REGISTRY', (if Saved = '' then nil else PChar(Saved)));
    pFx.Cwd:= '';
  end;
end;

procedure TDLT4ds7Ptr167Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds7ptr167');
  var Run: TPtrRun:= TPtrRun.Create(FRec);
  try
    Run.Go(Fx);
  finally
    Run.Free;
    Fx.Free;
  end;
end;


procedure TDLT4ds7Ptr167Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds7Ptr167Test.T1Ptr167Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Ptr167Check', [
    'I1 private library index over lib\ built: TList + TList.Items read back (2 rows)',
    'I2 markers P1..P8 + D1..D6 (PMain.pas) and S1 (Spring.pas) found (15)',
    'I3 control run (copies off): indexed, no project_copies row, the fixture types Spring.Pointer / Spring.Cardinal / Spring.TBox / Twins.TBox are 4 symbols',
    'I4 copy run (copies auto): exactly one project_copies row, lib\System.Classes.pas',
    'I5 instrument: every probed ref read back in both runs',
    'P1 control (library): the L[0] subscript carries no generic-Pointer fact',
    'P2 copy is live: P3 L.POnly (PROJ_P-only) binds into the copy',
    'P3 Pointer<Integer> named WITH its type argument binds the project generic in both runs: G typed and its type use bound Spring.Pointer',
    'P4 a built-in with no project twin (N: Integer) is never typed by a project symbol',
    'P5 the project''s own NON-generic TBox beside the generic TBox<T> still wins a bare TBox: B typed and its type use bound Twins.TBox',
    'P6 TBox<Integer> WITH its argument binds the generic: GB typed and its type use bound Spring.TBox',
    'X1 copy run: the L[0] subscript (non-generic TList, Items: Pointer) is NOT typed as the generic Spring.Pointer<T>',
    'X2 copy run: L.Items[1] -- neither its subscript fact nor its type is the generic Spring.Pointer<T>',
    'X3 both runs: P (declared `P: Pointer`, the built-in) is NOT typed as the generic Spring.Pointer<T>',
    'X4 both runs: Result of `function Run(..): Pointer` is NOT typed as the generic Spring.Pointer<T>',
    'X5 both runs: the bare type uses `: Pointer` (D1 result, D2 variable) are NOT bound to the generic Spring.Pointer<T>',
    'X6 both runs: a bare `Pointer` inside the unit that declares Pointer<T> (Spring.pas S1) is NOT bound to it',
    'X7 both runs: another built-in (C: Cardinal beside Cardinal<T>) -- neither C''s type nor its type use is the generic Spring.Cardinal<T>']);
  TDUnitX.RegisterTestFixture(TDLT4ds7Ptr167Test);

end.