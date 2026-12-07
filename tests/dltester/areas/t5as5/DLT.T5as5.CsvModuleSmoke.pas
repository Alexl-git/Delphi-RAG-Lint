unit DLT.T5as5.CsvModuleSmoke;

/// <summary>Twin of src\tools\data-modules\csv\run_csv_module_smoke.ps1 (1.67 PIPEMOD-CSV): the out-of-process smoke of
/// dl-data-csv.exe -- identity (--version, --caps --json, PE32+), protocol dl-data 1 on stdio (hello .. close in order, only
/// frames on stdout, counts, exit 0), the standalone CLI round trip, and the S6 / S1 refusals.</summary>
/// <remarks>17 checks -> 17 tests (the runner's normal path; its X0 / X2.0 / X9 checks only appear on a failure and are folded
/// into the detail of the 17). The runner needs the exe built by build_csv.bat into the tree; the twin COMPILES (S5 redesign 1):
/// one gated msbuild per fixture (T5S5.MsBuild) with DCC_ExeOutput / DCC_DcuOutput pointing into a TDLWorkDir folder. The stdio
/// session (S5 redesign 3) writes the seven request frames to a file and runs the module with stdin from that file and stdout
/// into a file (cmd redirection, binary-safe, Job Object timeout); the runner writes the same frames up front and closes stdin
/// after "closed", so the module sees the same byte stream. Category t5as5.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: DUnitX / FireDAC are not in the lane lint DB (no library DB by design); the same uses line is in every DLTester unit
  DLT.T2c4.Common;

type
  /// <summary>run_csv_module_smoke.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as5')]
  TDLT5as5CsvModuleSmokeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Builds the module (gated) and runs the smoke once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure CsvSmokeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.Hash,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T5as5.Common;

const
  TAIL = 1500;
  PE_OFFSET = $3C;
  PE_MAGIC_AT = 24;
  PE32_PLUS = $20B;
  HEAD_LEN = 8;
  FRAME_R = $52;
  SESSION_TIMEOUT_MS = 60_000;
  EXIT_REFUSED = 2;
  BITNESS = 64;
  ROWS_A = 3;

type
  TCsvRun = class
  strict private
    FRec: TC4Rec;
    FExe: string;
    FScratch: string;
    function Cli(const pArgs: array of string; out pText: string): Integer;
    procedure Identity;
    procedure Protocol(const pSeed: string);
    procedure Standalone(const pSeed, pConnSeed, pSeedHash: string);
  public
    constructor Create(pRec: TC4Rec; const pExe, pScratch: string);
    procedure Run;
  end;

function JStr(const pS: string): string;
begin
  var V: TJSONString:= TJSONString.Create(pS);
  try
    Result:= V.ToJSON;
  finally
    V.Free;
  end;
end;

function Frame(const pJson: string): TBytes;
begin
  var P: TBytes:= TEncoding.UTF8.GetBytes(pJson);
  var L: Cardinal:= Length(P);
  Result:= [$44, $4C, $4A, 0] + [Byte(L), Byte(L shr 8), Byte(L shr 16), Byte(L shr 24)] + P;  // dl:ok magic-literal@3468 -- REVIEWED 2026-12-07 DTEST5A: literal copied from the runner check (byte offsets, counts, protocol values) so the twin reads 1:1 with its runner
end;

function HashDir(const pDir: string): string;
begin
  Result:= '';
  var Files: TArray<string>:= TDirectory.GetFiles(pDir);
  TArray.Sort<string>(Files, TIStringComparer.Ordinal);
  for var F: string in Files do
    Result:= Result + THashSHA2.GetHashStringFromFile(F) + ',';
end;

function TableNames(pObj: TJSONValue): string;
begin
  Result:= '';
  var A: TJSONArray:= nil;
  if (pObj is TJSONObject) and TJSONObject(pObj).TryGetValue<TJSONArray>('tables', A) then
    for var T: TJSONValue in A do
      Result:= Result + (if Result = '' then '' else ',') + T.GetValue<string>('name', '');
end;

constructor TCsvRun.Create(pRec: TC4Rec; const pExe, pScratch: string);
begin
  inherited Create;
  FRec:= pRec;
  FExe:= pExe;
  FScratch:= pScratch;
end;

function TCsvRun.Cli(const pArgs: array of string; out pText: string): Integer;
begin
  var R: TDLProcResult:= TDLProcess.Run(FExe, pArgs, FScratch);
  pText:= R.Both;
  Result:= R.ExitCode;
end;

procedure TCsvRun.Identity;
begin
  var T: string;
  var C: Integer:= Cli(['--version'], T);
  FRec.Add('X1.1 --version names the kind', (C = 0) and TRegEx.IsMatch(T, '^dl-data-csv ', [roIgnoreCase]), T);
  C:= Cli(['--caps', '--json'], T);
  var H: TJSONValue:= TJSONObject.ParseJSONValue(T.Trim);
  try
    var Kind: string:= '';
    var Bits: Integer:= 0;
    var Caps: TArray<string>:= [];
    if H is TJSONObject then
    begin
      TJSONObject(H).TryGetValue<string>('kind', Kind);
      TJSONObject(H).TryGetValue<Integer>('bitness', Bits);
      var A: TJSONArray:= nil;
      if TJSONObject(H).TryGetValue<TJSONArray>('caps', A) then
        for var V: TJSONValue in A do
          Caps:= Caps + [V.Value];
    end;
    FRec.Add('X1.2 --caps --json: kind csv, 64-bit', (C = 0) and SameText(Kind, 'csv') and (Bits = BITNESS), T);
    TArray.Sort<string>(Caps, TIStringComparer.Ordinal);
    FRec.Add('X1.3 --caps --json: caps of 8.3', SameText(string.Join(' ', Caps), 'blob-stream count-exact read truncate write-new'), string.Join(' ', Caps));
  finally
    H.Free;
  end;
  var B: TBytes:= TFile.ReadAllBytes(FExe);
  var Pe: Integer:= PInteger(@B[PE_OFFSET])^;
  FRec.Add('X1.4 PE32+ (Win64) image', PWord(@B[Pe + PE_MAGIC_AT])^ = PE32_PLUS);
end;

procedure TCsvRun.Protocol(const pSeed: string);
begin
  var Msgs: TArray<string>:= ['{"t":"hello","id":1,"protocol":1,"host_version":"smoke","max_frame":16777216}',
    '{"t":"open","id":2,"mode":"read","conn":{"directory":' + JStr(pSeed) + '},"job":{"id":"smoke"}}',
    '{"t":"list-tables","id":3}', '{"t":"describe","id":4,"table":"A"}', '{"t":"count","id":5,"table":"A"}',
    '{"t":"read","id":6,"table":"A","batch_rows":1000}', '{"t":"close","id":7}'];
  var Inp: TBytes:= [];
  for var M: string in Msgs do
    Inp:= Inp + Frame(M);
  var InF: string:= TPath.Combine(FScratch, 'session.in');
  var OutF: string:= TPath.Combine(FScratch, 'session.out');
  var ErrF: string:= TPath.Combine(FScratch, 'session.err');
  TFile.WriteAllBytes(InF, Inp);
  var Code: Integer:= T5S5.RunRedirected(FExe, [], InF, OutF, ErrF, FScratch, SESSION_TIMEOUT_MS);
  var O: TBytes:= TFile.ReadAllBytes(OutF);
  var Names: TArray<string>:= [];
  var Tables: string:= '';
  var Counted: Int64:= -1;
  var ReadEnd: Int64:= -1;
  var BadMagic: Boolean:= False;
  var Short: string:= '';
  var P: Integer:= 0;
  while True do
  begin
    if P + HEAD_LEN > Length(O) then
    begin
      Short:= Format('stdout ended at byte %d of %d (runner: uncaught throw)', [P, Length(O)]);
      Break;
    end;
    if (O[P] <> $44) or (O[P + 1] <> $4C) then  // dl:ok magic-literal@2701 -- REVIEWED 2026-12-07 DTEST5A: literal copied from the runner check (byte offsets, counts, protocol values) so the twin reads 1:1 with its runner
    begin
      BadMagic:= True;
      Break;
    end;
    var Kind: Byte:= O[P + 2];
    var Len: Cardinal:= PCardinal(@O[P + 4])^;
    if P + HEAD_LEN + Integer(Len) > Length(O) then
    begin
      Short:= 'stdout ended inside a frame (runner: uncaught throw)';
      Break;
    end;
    var Payload: string:= TEncoding.UTF8.GetString(O, P + HEAD_LEN, Len);
    P:= P + HEAD_LEN + Integer(Len);
    if Kind = FRAME_R then
    begin
      Names:= Names + ['R'];
      Continue;
    end;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Payload);
    try
      var T: string:= '';
      if J is TJSONObject then
        TJSONObject(J).TryGetValue<string>('t', T);
      Names:= Names + [T];
      if T = 'tables' then
        Tables:= TableNames(J);
      if T = 'counted' then
        TJSONObject(J).TryGetValue<Int64>('rows', Counted);
      if T = 'read-end' then
        TJSONObject(J).TryGetValue<Int64>('rows', ReadEnd);
      if T = 'error' then
        Names:= Names + ['(' + TJSONObject(J).GetValue<string>('code', '') + ')'];
      if T = 'closed' then
        Break;
    finally
      J.Free;
    end;
  end;
  var Seq: string:= string.Join(' ', Names);
  FRec.Add('X2.1 only frames on stdout (magic DL)', (not BadMagic) and (Short = ''), Short);
  FRec.Add('X2.2 replies in protocol order', (Short = '') and SameText(Seq, 'hello opened tables described counted read-begin R read-end closed'), Seq + ' ' + Short);
  FRec.Add('X2.3 list-tables = the *.csv files', (Short = '') and SameText(Tables, 'A,B'), Tables);
  FRec.Add('X2.4 count and read-end rows', (Short = '') and (Counted = ROWS_A) and (ReadEnd = ROWS_A), Format('%d / %d', [Counted, ReadEnd]));
  FRec.Add('X2.5 exit code 0 after close', (Short = '') and (Code = 0), Format('%d %s', [Code, TFile.ReadAllText(ErrF)]));
end;

function ExportTables(const pFile: string): TJSONValue;
begin
  Result:= nil;
  if TFile.Exists(pFile) then
    Result:= TJSONObject.ParseJSONValue(TFile.ReadAllText(pFile));
end;

function SameExports(pE1, pE2: TJSONValue): Boolean;
begin
  var A1, A2: TJSONArray;
  Result:= (pE1 is TJSONObject) and (pE2 is TJSONObject) and TJSONObject(pE1).TryGetValue<TJSONArray>('tables', A1) and
    TJSONObject(pE2).TryGetValue<TJSONArray>('tables', A2) and (A1.Count = A2.Count);
  if not Result then
    Exit;
  for var T: TJSONValue in A1 do
  begin
    var Found: Boolean:= False;
    for var O: TJSONValue in A2 do
      if SameText(O.GetValue<string>('name', ''), T.GetValue<string>('name', '')) then
      begin
        Found:= True;
        Result:= Result and (O.GetValue<string>('rows', '') = T.GetValue<string>('rows', '')) and
          (O.GetValue<string>('chain', '') = T.GetValue<string>('chain', ''));
      end;
    Result:= Result and Found;
  end;
end;

procedure TCsvRun.Standalone(const pSeed, pConnSeed, pSeedHash: string);
begin
  var T: string;
  var C: Integer:= Cli(['list', '--conn-file', pConnSeed, '--json'], T);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(T.Trim);
  try
    FRec.Add('X3.1 list --json', (C = 0) and SameText(TableNames(J), 'A,B'), T);
  finally
    J.Free;
  end;
  var Out1: string:= TPath.Combine(FScratch, 'out1');
  C:= Cli(['export', '--conn-file', pConnSeed, '--out', Out1], T);
  FRec.Add('X3.2 export', (C = 0) and TFile.Exists(TPath.Combine(Out1, 'export.json')), T);
  var Imp: string:= TPath.Combine(FScratch, 'imp');
  var ConnImp: string:= TPath.Combine(FScratch, 'imp.conn.json');
  TFile.WriteAllText(ConnImp, '{"directory":' + JStr(Imp) + '}', TEncoding.ASCII);
  C:= Cli(['import', '--conn-file', ConnImp, '--from', Out1, '--new'], T);
  FRec.Add('X3.3 import --new', C = 0, T);
  var Out2: string:= TPath.Combine(FScratch, 'out2');
  C:= Cli(['export', '--conn-file', ConnImp, '--out', Out2], T);
  var E1: TJSONValue:= ExportTables(TPath.Combine(Out1, 'export.json'));
  var E2: TJSONValue:= ExportTables(TPath.Combine(Out2, 'export.json'));
  try
    FRec.Add('X3.4 export -> import --new -> export: rows and chains equal', (C = 0) and SameExports(E1, E2));
  finally
    E1.Free;
    E2.Free;
  end;
  C:= Cli(['import', '--conn-file', ConnImp, '--from', Out1, '--new'], T);
  FRec.Add('X3.5 import --new into an existing target refused, exit 2', C = EXIT_REFUSED, T);
  C:= Cli(['list', '--conn', '{"directory":"' + pSeed.Replace('\', '\\') + '","password":"canary-pw-77"}'], T);
  FRec.Add('X3.6 S6: a password inside --conn is refused, exit 2', C = EXIT_REFUSED, T);
  FRec.Add('X3.7 S6: the refusal does not echo the password', not TRegEx.IsMatch(T, 'canary-pw-77', [roIgnoreCase]), T);
  FRec.Add('X3.8 S1: the source folder is unchanged', HashDir(pSeed) = pSeedHash);
end;

procedure TCsvRun.Run;
begin
  Identity;
  var Seed: string:= TPath.Combine(FScratch, 'seed');
  TDirectory.CreateDirectory(Seed);
  var U8: TEncoding:= TUTF8Encoding.Create(False);
  try
    TFile.WriteAllText(TPath.Combine(Seed, 'A.csv'), 'ID,NAME'#13#10'1,"Ann"'#13#10'2,'#13#10'3,"x, ""y"""'#13#10, U8);
    TFile.WriteAllText(TPath.Combine(Seed, 'B.csv'), 'K'#13#10'"v"'#13#10, U8);
  finally
    U8.Free;
  end;
  var ConnSeed: string:= TPath.Combine(FScratch, 'seed.conn.json');
  TFile.WriteAllText(ConnSeed, '{"directory":' + JStr(Seed) + '}', TEncoding.ASCII);
  var SeedHash: string:= HashDir(Seed);
  Protocol(Seed);
  Standalone(Seed, ConnSeed, SeedHash);
end;

procedure TDLT5as5CsvModuleSmokeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Work: string:= TDLWorkDir.New('t5as5csv');
  try
    var Bin: string:= TPath.Combine(Work, 'bin');
    var B: TDLProcResult:= T5S5.MsBuild(TDLPaths.Repo('src\tools\data-modules\csv\dl-data-csv.dproj'), 'Win64', Work,
      '"/p:DCC_ExeOutput=' + Bin + '" "/p:DCC_DcuOutput=' + TPath.Combine(Work, 'dcu') + '"');
    var Exe: string:= TPath.Combine(Bin, 'dl-data-csv.exe');
    if not TFile.Exists(Exe) then
    begin
      for var Id: string in TC4Registry.Ids('CsvSmokeCheck') do
        FRec.Add(Id, False, 'X0 module exe does not exist (gated msbuild): ' + Copy(B.Both, Length(B.Both) - TAIL, TAIL));
      Exit;
    end;
    var Scratch: string:= TPath.Combine(Work, 'scratch');
    TDirectory.CreateDirectory(Scratch);
    var R: TCsvRun:= TCsvRun.Create(FRec, Exe, Scratch);
    try
      R.Run;
    finally
      R.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT5as5CsvModuleSmokeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as5CsvModuleSmokeTest.CsvSmokeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('CsvSmokeCheck', [
    'X1.1 --version names the kind', 'X1.2 --caps --json: kind csv, 64-bit', 'X1.3 --caps --json: caps of 8.3', 'X1.4 PE32+ (Win64) image',
    'X2.1 only frames on stdout (magic DL)', 'X2.2 replies in protocol order', 'X2.3 list-tables = the *.csv files',
    'X2.4 count and read-end rows', 'X2.5 exit code 0 after close',
    'X3.1 list --json', 'X3.2 export', 'X3.3 import --new', 'X3.4 export -> import --new -> export: rows and chains equal',
    'X3.5 import --new into an existing target refused, exit 2', 'X3.6 S6: a password inside --conn is refused, exit 2',
    'X3.7 S6: the refusal does not echo the password', 'X3.8 S1: the source folder is unchanged']);
  TDUnitX.RegisterTestFixture(TDLT5as5CsvModuleSmokeTest);

end.
