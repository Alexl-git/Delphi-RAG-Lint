unit DLT.T4fs13.UnitUsesTargets;

/// <summary>Twin of run_unit_uses_targets.ps1: INDEX-TIME repair of unit_uses.target_file_id. A fixture tree is indexed into a scratch DB and every `uses` name is probed: A dotted exact, B bare exact, C bare to a unique dotted last segment, D ambiguous segment stays NULL, E dotted never falls back to another namespace, F no such unit, G bare never infers a GUI-namespace stem, H dotted exact into a GUI stem resolves; I-N only a .pas can be a uses target (the DFKIT.PAS / DFKIT.dfm mixed-case collision with its scan-order premise, .inc / .dpr / .dpk as sole holders, an uppercase .PAS, a whole-table sweep, the de-vacuators, a helper edge only the uses-scope can resolve); a second index pass changes no answer; and a row POISONED behind the indexer's back is repaired (a wrong target corrected, an invented target cleared).</summary>
/// <remarks>Twin of run_unit_uses_targets.ps1. 38 checks as the runner (1:1: the 13 fixture-sanity probes are 13 ids). The runner reads the scratch DB through DlSqlite (sqlite3.dll); the twin does the same through the private engine's sqlite3.dll (TT4s13Sqlite) on the scratch DB only, including the poisoning UPDATE. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unit_uses_targets.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13UnitUsesTargetsTest = class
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
    procedure T1UnitUsesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs13.Common;

const
  AllNames: array[0..12] of string = ('Ns.Alpha', 'Plain', 'Beta', 'Gamma', 'Zed.Alpha', 'NoSuchUnit9', 'Widgets9', 'Vcl.Delta',
    'DfKit', 'Shared', 'Prog', 'Pkg', 'Upper.Kit');
  IdPremise = 'I/N premise: in the resolver''s own `files` scan order, DFKIT.dfm comes AFTER DFKIT.PAS';
  IdSanity = 'fixture sanity: Consumer''s ''uses %s'' produced a unit_uses row';
  RxPas = '[\\/]DFKIT\.PAS$';
  RxUpper = '[\\/]Upper\.Kit\.PAS$';
  NoRowText = 'NOROW';

function Join(const pLines: array of string): string;
begin
  Result:= string.Join(#13#10, pLines);
end;

function Stub(const pUnit: string): string;
begin
  Result:= Join(['unit ' + pUnit + ';', '', 'interface', '', 'implementation', '', 'end.']);
end;

procedure WriteFixture(const pDir: string);
begin
  for var N: string in ['Ns.Alpha', 'Ns.Beta', 'Plain', 'Ns.Gamma', 'Zed.Gamma', 'Vcl.Widgets9', 'Vcl.Delta'] do
    TT4s13.WriteAscii(TPath.Combine(pDir, N + '.pas'), Stub(N));
  TT4s13.WriteAscii(TPath.Combine(pDir, 'Consumer.pas'), Join(['unit Consumer;', '', 'interface', '', 'uses', '  Ns.Alpha,', '  Plain,', '  Beta,', '  Gamma,',
    '  Zed.Alpha,', '  NoSuchUnit9,', '  Widgets9,', '  Vcl.Delta;', '', 'implementation', '', 'end.']));
  TT4s13.WriteAscii(TPath.Combine(pDir, 'DFKIT.PAS'), Join(['unit DfKit;', '', 'interface', '', 'type', '  TDfmRec = record', '    DfmMarker: Integer;', '  end;', '',
    'implementation', '', '{$R *.dfm}', '', 'end.']));
  TT4s13.WriteAscii(TPath.Combine(pDir, 'DFKIT.dfm'), Join(['object DfmForm: TDfmForm', '  Left = 0', '  Top = 0', '  Caption = ''Kit''', 'end']));
  TT4s13.WriteAscii(TPath.Combine(pDir, 'Dup.Kit.pas'), Join(['unit Dup.Kit;', '', 'interface', '', 'type', '  TDfmRec = record', '    DupPoison: Integer;', '  end;', '',
    'implementation', '', 'end.']));
  TT4s13.WriteAscii(TPath.Combine(pDir, 'Shared.inc'), Join(['{ SHAPE 1: an INCLUDE file, the sole holder of the stem ''shared''. Case J. }', 'const', '  CSharedMarker = 1;']));
  TT4s13.WriteAscii(TPath.Combine(pDir, 'Prog.dpr'), Join(['program Prog;', '', 'begin', 'end.']));
  TT4s13.WriteAscii(TPath.Combine(pDir, 'Pkg.dpk'), Join(['package Pkg;', '', 'requires', '  rtl;', '', 'end.']));
  TT4s13.WriteAscii(TPath.Combine(pDir, 'Upper.Kit.PAS'), Stub('Upper.Kit'));
  TT4s13.WriteAscii(TPath.Combine(pDir, 'HelpKit.pas'), Join(['unit HelpKit;', '', 'interface', '', 'uses', '  DfKit;', '', 'type', '  TKitHelper = record helper for TDfmRec',
    '    function Twice: Integer;', '  end;', '', 'implementation', '', 'function TKitHelper.Twice: Integer;', 'begin', '  Result:= 2;', 'end;', '', 'end.']));
  TT4s13.WriteAscii(TPath.Combine(pDir, 'Consumer2.pas'), Join(['unit Consumer2;', '', 'interface', '', 'uses', '  DfKit,', '  Shared,', '  Prog,', '  Pkg,',
    '  Upper.Kit;', '', 'implementation', '', 'end.']));
end;

function Esc(const pText: string): string;
begin
  Result:= pText.Replace('''', '''''');
end;

function GetUse(const pDb, pName: string): string;
begin
  var R: TArray<TArray<string>>:= TT4s13Sqlite.Query(pDb, 'SELECT u.unit_name, u.unit_name_norm, u.target_file_id, f.path FROM unit_uses u ' +
    'LEFT JOIN files f ON f.id = u.target_file_id WHERE LOWER(u.unit_name) = LOWER(''' + Esc(pName) + ''') LIMIT 1');
  if Length(R) = 0 then Exit(NoRowText);
  var X: TArray<string> := R[0];
  Result:= X[0] + '|' + X[1] + '|' + (if X[2] = '' then 'NULL' else 'SET') + '|' + (if X[3] <> '' then ExtractFileName(X[3]) else 'NULL');
end;

function SqlRows(const pDb, pQuery: string): TArray<string>;
begin
  Result:= nil;
  for var Row: TArray<string> in TT4s13Sqlite.Query(pDb, pQuery) do
  begin
    var T: string:= string.Join('|', Row).Trim;
    if T <> '' then Result:= Result + [T];
  end;
end;

function SqlText(const pDb, pQuery: string): string;
begin
  var Rows: TArray<string>:= nil;
  for var Row: TArray<string> in TT4s13Sqlite.Query(pDb, pQuery) do
    Rows:= Rows + [string.Join('|', Row)];
  Result:= string.Join(#10, Rows).Trim;
end;

function TargetsOf(const pDb, pUnit: string): TArray<string>;
begin
  Result:= SqlRows(pDb, 'SELECT DISTINCT f.path FROM unit_uses u JOIN files f ON f.id=u.target_file_id WHERE LOWER(u.unit_name) = LOWER(''' + pUnit + ''')');  // dl:ok sql-injection-concat@e78d -- REVIEWED 2026-12-09 DTEST4F: fixed probe SQL on a scratch DB; no external input
end;

function SoleTarget(const pRows: TArray<string>; const pExpect: string): Boolean;
begin
  Result:= (Length(pRows) = 1) and TT4s13.Rx(pRows[0], pExpect);
end;

function Detail(const pRows: TArray<string>; const pExpect: string): string;
begin
  Result:= 'rows=' + IntToStr(Length(pRows)) + ' targets=[' + string.Join('; ', pRows) + '] expected=' + pExpect;
end;

function IndexOfRx(const pRows: TArray<string>; const pPattern: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pRows) do
    if TT4s13.Rx(pRows[I], pPattern) then Exit(I);
end;

procedure TDLT4fs13UnitUsesTargetsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-usestargets');
  try
    var Work: string:= Fx.P('fixture');
    WriteFixture(Work);
    var Db: string:= TT4fDb.Guard(Fx.P('uses.sqlite'));
    var Idx: TDLProcResult:= TT3.Go(Fx, ['index', Work, '--db', Db]);
    FRec.Add('index exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode) + '; ' + Idx.Both);

    for var N: string in AllNames do
      FRec.Add(Format(IdSanity, [N]), GetUse(Db, N) <> NoRowText, 'row=' + GetUse(Db, N));

    var A: string:= GetUse(Db, 'Ns.Alpha');
    FRec.Add('A: dotted ''uses Ns.Alpha'' RESOLVES (criterion 12 -- was NULL for every dotted name)', EndsText('|SET|Ns.Alpha.pas', A), 'row=' + A);
    var B: string:= GetUse(Db, 'Plain');
    FRec.Add('B: bare ''uses Plain'' still resolves to Plain.pas (nothing that worked was lost)', EndsText('|SET|Plain.pas', B), 'row=' + B);
    var C: string:= GetUse(Db, 'Beta');
    FRec.Add('C: bare ''uses Beta'' resolves to Ns.Beta.pas via its UNIQUE last segment', EndsText('|SET|Ns.Beta.pas', C), 'row=' + C);
    var D: string:= GetUse(Db, 'Gamma');
    FRec.Add('D: bare ''uses Gamma'' stays NULL -- ''gamma'' is carried by TWO stems (declining is the point)', EndsText('|NULL|NULL', D), 'row=' + D);
    var E: string:= GetUse(Db, 'Zed.Alpha');
    FRec.Add('E: dotted ''uses Zed.Alpha'' stays NULL -- it must NOT seize Ns.Alpha.pas', EndsText('|NULL|NULL', E), 'row=' + E);
    var F: string:= GetUse(Db, 'NoSuchUnit9');
    FRec.Add('F: ''uses NoSuchUnit9'' stays NULL (no candidate file exists)', EndsText('|NULL|NULL', F), 'row=' + F);
    var G: string:= GetUse(Db, 'Widgets9');
    FRec.Add('G: bare ''uses Widgets9'' stays NULL -- rule B never infers a GUI-namespace target (criterion 5)', EndsText('|NULL|NULL', G), 'row=' + G);
    var H: string:= GetUse(Db, 'Vcl.Delta');
    FRec.Add('H: dotted ''uses Vcl.Delta'' RESOLVES -- the GUI refusal binds rule B, never rule A', EndsText('|SET|Vcl.Delta.pas', H), 'row=' + H);

    // I-N
    var Scan: TArray<string>:= SqlRows(Db, 'SELECT path FROM files');
    var IPas: Integer:= IndexOfRx(Scan, '[\\/]DFKIT\.PAS$');
    var IDfm: Integer:= IndexOfRx(Scan, '[\\/]DFKIT\.dfm$');
    FRec.Add(IdPremise, (IPas >= 0) and (IDfm > IPas), 'PAS at index ' + IntToStr(IPas) + ', dfm at index ' + IntToStr(IDfm));
    var ITargets: TArray<string>:= TargetsOf(Db, 'DfKit');
    FRec.Add('I: ''uses DfKit'' binds to DFKIT.PAS, never the DFKIT.dfm that sorts after it', SoleTarget(ITargets, RxPas), Detail(ITargets, RxPas));
    var JRows: TArray<string>:= TargetsOf(Db, 'Shared');
    FRec.Add('J: ''uses Shared'' stays NULL -- only Shared.inc carries that stem, and an .inc declares no unit', Length(JRows) = 0, 'targets=[' + string.Join('; ', JRows) + ']');
    var KRows: TArray<string>:= TargetsOf(Db, 'Prog');
    FRec.Add('K: ''uses Prog'' stays NULL -- only Prog.dpr carries that stem, and a program declares no unit', Length(KRows) = 0, 'targets=[' + string.Join('; ', KRows) + ']');
    var K2Rows: TArray<string>:= TargetsOf(Db, 'Pkg');
    FRec.Add('K2: ''uses Pkg'' stays NULL -- only Pkg.dpk carries that stem, and a package declares no unit', Length(K2Rows) = 0, 'targets=[' + string.Join('; ', K2Rows) + ']');
    var LTargets: TArray<string>:= TargetsOf(Db, 'Upper.Kit');
    FRec.Add('L: ''uses Upper.Kit'' binds to Upper.Kit.PAS -- an UPPERCASE extension is still a unit', SoleTarget(LTargets, RxUpper), Detail(LTargets, RxUpper));
    var MSweep: string:= SqlText(Db, 'SELECT COUNT(*) FROM unit_uses u JOIN files f ON f.id=u.target_file_id WHERE LOWER(f.path) NOT LIKE ''%.pas''');
    FRec.Add('M: sweep -- no uses row anywhere targets a non-.pas', MSweep = '0', 'rows targeting a non-.pas=' + MSweep);
    var DevNon: string:= SqlText(Db, 'SELECT COUNT(*) FROM files WHERE LOWER(path) LIKE ''%.dfm'' OR LOWER(path) LIKE ''%.inc'' OR LOWER(path) LIKE ''%.dpr'' OR LOWER(path) LIKE ''%.dpk''');
    FRec.Add('I/J/K/K2 de-vacuator: the .dfm/.inc/.dpr/.dpk files ARE indexed and did compete', DevNon = '4', 'non-.pas files in the index=' + DevNon);
    var DevUp: string:= SqlText(Db, 'SELECT COUNT(*) FROM files WHERE path GLOB ''*.PAS''');
    FRec.Add('I/L de-vacuator: the two uppercase-extension paths really are stored uppercase', DevUp = '2', 'files matching GLOB ''*.PAS''=' + DevUp);

    // N
    var NDup: string:= SqlText(Db, 'SELECT COUNT(*) FROM symbols WHERE name=''TDfmRec''');
    FRec.Add('N de-vacuator: TDfmRec is declared TWICE, so no global-uniqueness fallback can rescue the edge', NDup = '2', 'TDfmRec symbols=' + NDup);
    var NEdge: string:= SqlText(Db, 'SELECT COALESCE(f.path, ''<UNRESOLVED>'') FROM type_helpers th JOIN symbols h ON h.id = th.helper_symbol_id ' +
      'LEFT JOIN symbols t ON t.id = th.target_symbol_id LEFT JOIN files f ON f.id = t.file_id WHERE h.name = ''TKitHelper''');
    FRec.Add('N: stored helper edge TKitHelper -> TDfmRec resolves to DFKIT.PAS', TT4s13.Rx(NEdge, RxPas), 'target=' + NEdge);

    // idempotency
    var Before: string:= '';
    for var N: string in AllNames do
      Before:= Before + (if Before = '' then '' else ';') + GetUse(Db, N);
    TT3.Go(Fx, ['index', Work, '--db', Db]);
    var After: string:= '';
    for var N: string in AllNames do
      After:= After + (if After = '' then '' else ';') + GetUse(Db, N);
    FRec.Add('re-indexing leaves every target_file_id unchanged', SameText(Before, After), 'before=' + Before + ' after=' + After);

    // repair
    TT4s13Sqlite.Exec(Db, 'UPDATE unit_uses SET target_file_id=(SELECT id FROM files WHERE path LIKE ''%Plain.pas'' LIMIT 1) WHERE LOWER(unit_name) IN (''ns.alpha'', ''gamma'')');
    FRec.Add('fixture sanity: the poison took (Ns.Alpha now points at Plain.pas)', EndsText('|SET|Plain.pas', GetUse(Db, 'Ns.Alpha')), 'row=' + GetUse(Db, 'Ns.Alpha'));
    FRec.Add('fixture sanity: the poison took (Gamma now has a target at all)', EndsText('|SET|Plain.pas', GetUse(Db, 'Gamma')), 'row=' + GetUse(Db, 'Gamma'));
    TT3.Go(Fx, ['index', Work, '--db', Db]);
    var R1: string:= GetUse(Db, 'Ns.Alpha');
    var R2: string:= GetUse(Db, 'Gamma');
    FRec.Add('repair: a WRONG target is corrected by the next pass', EndsText('|SET|Ns.Alpha.pas', R1), 'row=' + R1);
    FRec.Add('repair: a target that should not exist is cleared back to NULL', EndsText('|NULL|NULL', R2), 'row=' + R2);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs13UnitUsesTargetsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13UnitUsesTargetsTest.T1UnitUsesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function AllIds: TArray<string>;
begin
  Result:= ['index exits 0'];
  for var N: string in AllNames do
    Result:= Result + [Format(IdSanity, [N])];
  Result:= Result + ['A: dotted ''uses Ns.Alpha'' RESOLVES (criterion 12 -- was NULL for every dotted name)',
    'B: bare ''uses Plain'' still resolves to Plain.pas (nothing that worked was lost)', 'C: bare ''uses Beta'' resolves to Ns.Beta.pas via its UNIQUE last segment',
    'D: bare ''uses Gamma'' stays NULL -- ''gamma'' is carried by TWO stems (declining is the point)', 'E: dotted ''uses Zed.Alpha'' stays NULL -- it must NOT seize Ns.Alpha.pas',
    'F: ''uses NoSuchUnit9'' stays NULL (no candidate file exists)', 'G: bare ''uses Widgets9'' stays NULL -- rule B never infers a GUI-namespace target (criterion 5)',
    'H: dotted ''uses Vcl.Delta'' RESOLVES -- the GUI refusal binds rule B, never rule A', IdPremise,
    'I: ''uses DfKit'' binds to DFKIT.PAS, never the DFKIT.dfm that sorts after it', 'J: ''uses Shared'' stays NULL -- only Shared.inc carries that stem, and an .inc declares no unit',
    'K: ''uses Prog'' stays NULL -- only Prog.dpr carries that stem, and a program declares no unit', 'K2: ''uses Pkg'' stays NULL -- only Pkg.dpk carries that stem, and a package declares no unit',
    'L: ''uses Upper.Kit'' binds to Upper.Kit.PAS -- an UPPERCASE extension is still a unit', 'M: sweep -- no uses row anywhere targets a non-.pas',
    'I/J/K/K2 de-vacuator: the .dfm/.inc/.dpr/.dpk files ARE indexed and did compete', 'I/L de-vacuator: the two uppercase-extension paths really are stored uppercase',
    'N de-vacuator: TDfmRec is declared TWICE, so no global-uniqueness fallback can rescue the edge', 'N: stored helper edge TKitHelper -> TDfmRec resolves to DFKIT.PAS',
    're-indexing leaves every target_file_id unchanged', 'fixture sanity: the poison took (Ns.Alpha now points at Plain.pas)',
    'fixture sanity: the poison took (Gamma now has a target at all)', 'repair: a WRONG target is corrected by the next pass',
    'repair: a target that should not exist is cleared back to NULL'];
end;

initialization
  TC4Registry.Add('T1UnitUsesCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4fs13UnitUsesTargetsTest);

end.
