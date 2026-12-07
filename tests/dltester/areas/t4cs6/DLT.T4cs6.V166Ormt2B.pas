unit DLT.T4cs6.V166Ormt2B;

/// <summary>Twin of run_v166_ORMT2_B.ps1 (1.66 ORMT2-B): `repo verify-preserve` (ORM redo T8, proof of preservation) and the run manifest of the ORM generator verbs plus `repo restore --run` (T10, rollback of one --apply run). verify-preserve counts the lines changed OUTSIDE the generator regions (P1 - P7: region body edit / inserted region / adopted markers / uses change = 0; one outside character = 1; CRLF -> LF is a change; a missing unit fails and a new one does not; --json; single files; usage exit 2); the manifest and restore --run (M0 - M9: manifest with both sha256, verify-preserve --run, dry run, restore, second restore, restoring a gen-orm run deletes its files, a file edited after the run is REFUSED, --no-manifest / --run-dir / --run &lt;manifest&gt;, --json run.id).</summary>
/// <remarks>17 runner checks -> 17 tests, 1:1 (ids = the runner Check names). The repo is a scratch .dlrepo made by `repo init` / `repo backup` / `repo restore` from a text backup the twin patches with two fields of ORDERS (exactly as the runner does); no real or library database is touched. Text answers are the runners' 2&gt;&amp;1 capture with the line ends normalised, json answers stdout only. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_ORMT2_B.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6V166Ormt2BTest = class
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
    procedure T4cs6Ormt2B_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_P1 = 'P1 region edit + inserted region + adopted markers + uses change: outside_changed=0, exit 0, uses +System.Classes named';
  ID_P2 = 'P2 positive control: one outside character -> uY outside_changed=1, line 19 named, exit 1';
  ID_P3 = 'P3 positive control: CRLF -> LF on one outside line is an outside change';
  ID_P4 = 'P4 a unit missing after the run fails; a new one is listed, not failed';
  ID_P5 = 'P5 --json: one document, units[] with outside_changed and uses, summary';
  ID_P6 = 'P6 --before / --after single files';
  ID_P7 = 'P7 usage: --after missing -> exit 2';
  ID_M0 = 'M0 fixture: gen-orm + gen-dataservice wrote the four units, each printed a run line';
  ID_M1 = 'M1 adopt-regions --apply: run line, manifest under <repo folder>\dl-orm-runs, before/after sha256 per written file';
  ID_M2 = 'M2 verify-preserve --run <id>: adopt-regions changed nothing outside its regions';
  ID_M3 = 'M3 restore --run dry run: lists the files to restore, writes nothing';
  ID_M4 = 'M4 restore --run --apply: every unit byte-identical to its state before the run';
  ID_M5 = 'M5 a second restore: every file unchanged, exit 0';
  ID_M6 = 'M6 restore of the gen-orm run deletes the two units it created';
  ID_M7 = 'M7 a file edited after the run: REFUSED, kept, exit 1; the others restored';
  ID_M8 = 'M8 --no-manifest writes no run; --run-dir moves it; restore --run <manifest path> needs no --repo';
  ID_M9 = 'M9 --json plan of an --apply run carries run.id and run.manifest';
  CP_1252 = 1252;
  EXIT_USAGE = 2;
  FIELD_SIZE_ID = 8;
  FIELD_SIZE_NAME = 40;
  CR = #13#10;
  NAMES: array[0..3] of string = ('iORDERS.PAS', 'uORDERS.PAS', 'uORDERS_SERVER.PAS', 'uORDERS_CLIENT.PAS');

type
  /// <summary>Raised when the scratch ORM repo of the twin cannot be restored from its patched backup (the twin cannot run).</summary>
  EOrmTwin = class(Exception);

  /// <summary>One engine answer: exit code and text.</summary>
  TAns = record
    Code: Integer;
    Out: string;
  end;

  /// <summary>The scratch state of one run.</summary>
  TOrm = class
  strict private
    FFx: TC4Fx;
    FAnsi: TEncoding;
  public
    constructor Create(pFx: TC4Fx);
    function Run(const pArgs: array of string): TAns;
    function RunJson(const pArgs: array of string): TAns;
    function ReadText(const pFile: string): string;
    procedure WriteText(const pFile, pText: string);
    function NewDir(const pName: string): string;
    class function HashOf(const pFile: string): string;
    function SameHashes(const pDir: string; const pBase: TArray<string>): Boolean;
    function Hashes(const pDir: string): TArray<string>;
    class procedure CopyUnits(const pFromDir, pToDir: string);
  end;

constructor TOrm.Create(pFx: TC4Fx);
begin
  inherited Create;
  FFx:= pFx;
  FAnsi:= TEncoding.GetEncoding(CP_1252);
end;

/// <summary>Line ends as a PowerShell capture has them (LF, no trailing newline).</summary>
function Norm(const pText: string): string;
begin
  Result:= pText.Replace(#13, '').TrimRight([#10]);
end;

function TOrm.Run(const pArgs: array of string): TAns;
begin
  var R: TDLProcResult:= TT3.Go(FFx, pArgs);
  Result.Code:= R.ExitCode;
  Result.Out:= Norm(R.Both);
end;

function TOrm.RunJson(const pArgs: array of string): TAns;
begin
  var R: TDLProcResult:= TT3.Go(FFx, pArgs);
  Result.Code:= R.ExitCode;
  Result.Out:= Norm(R.StdOut);
end;

function TOrm.ReadText(const pFile: string): string;
begin
  Result:= TFile.ReadAllText(pFile, FAnsi);
end;

procedure TOrm.WriteText(const pFile, pText: string);
begin
  TFile.WriteAllText(pFile, pText, FAnsi);
end;

function TOrm.NewDir(const pName: string): string;
begin
  Result:= FFx.P(pName);
  TDirectory.CreateDirectory(Result);
end;

class function TOrm.HashOf(const pFile: string): string;
begin
  Result:= LowerCase(TTwinKit.HashOf(pFile));
end;

function TOrm.Hashes(const pDir: string): TArray<string>;
begin
  Result:= nil;
  for var N: string in NAMES do
    Result:= Result + [HashOf(pDir + '\' + N)];
end;

function TOrm.SameHashes(const pDir: string; const pBase: TArray<string>): Boolean;
begin
  Result:= TTwinKit.Join(Hashes(pDir)) = TTwinKit.Join(pBase);
end;

class procedure TOrm.CopyUnits(const pFromDir, pToDir: string);
begin
  for var N: string in NAMES do
    TFile.Copy(pFromDir + '\' + N, pToDir + '\' + N, True);
end;

/// <summary>(run id, manifest path) of the "run &lt;id&gt;: manifest &lt;path&gt;" line; empty strings when absent.</summary>
function RunId(const pOut: string; out pPath: string): string;
begin
  var M: TMatch:= TRegEx.Match(pOut, '^run (\S+): manifest (.+)$', [roMultiLine]);
  Result:= (if M.Success then M.Groups[1].Value else '');
  pPath:= (if M.Success then M.Groups[2].Value.Trim else '');
end;

/// <summary>One field row block of the patched backup.</summary>
function FieldRows(const pName, pPk, pAs, pVar: string; pSize: Integer): string;
begin
  Result:= '[DL_FIELDS_INFO ORDERS|' + pName + ']'#10'DISPLAY_LABEL=' + pName + #10'VISIBLE=true'#10'TRIGGERED=false'#10'DISPLAY_WIDTH=10'#10 +
    'FIELD_AS_TYPE=' + pAs + #10'VAR_TYPE=' + pVar + #10'BG_COLOR=false'#10'FG_COLOR=false'#10'DEFAULTVAL='#10'FIELD_SIZE=' + IntToStr(pSize) +
    #10'STRING_SIZE=0'#10'NULL_FLAG=0'#10'UNIQUE_FLAG=false'#10'FIELD_KIND=1'#10'PRIMARY_KEY=' + pPk +
    #10'CUSTOM_TYPE=false'#10'ISCALCULATED=false'#10'ISLOOKUP=false'#10'ISENUM=false'#10#10;
end;

/// <summary>The runner's backup patch: two ORDERS fields, a schema_read_at_utc meta row, meta rows reordered.</summary>
function PatchBackup(const pLines: TArray<string>): string;
begin
  var Fields: string:= FieldRows('ID', 'true', 'AsLargeInt', 'Int64', FIELD_SIZE_ID) + FieldRows('NAME', 'false', 'AsString', 'string', FIELD_SIZE_NAME);
  var Sb: string:= '';
  for var L: string in pLines do
  begin
    var M: TMatch:= TRegEx.Match(L, '^#end DL_META (\d+)$');
    if L = '#end DL_FIELDS_INFO 0' then
      Sb:= Sb + Fields + '#end DL_FIELDS_INFO 2'#10
    else if M.Success then
      Sb:= Sb + '[DL_META schema_read_at_utc]'#10'META_VALUE=2026-11-23T00:00:00Z'#10#10'#end DL_META ' + IntToStr(StrToInt(M.Groups[1].Value) + 1) + #10
    else
      Sb:= Sb + L + #10;
  end;
  Result:= Sb;
  var Sw: TMatch:= TRegEx.Match(Result, '(\[DL_META schema_version\].*?'#10#10')(\[DL_META schema_read_at_utc\].*?'#10#10')', [roSingleLine]);
  if Sw.Success then
    Result:= Result.Replace(Sw.Value, Sw.Groups[2].Value + Sw.Groups[1].Value);
end;

/// <summary>Whether one file entry of a run manifest has the sha256 the twin recorded before the run, the sha256 of the file now, and existed = true.</summary>
function ManifestFileMatches(pO: TOrm; pEntry: TJSONValue; const pH0: TArray<string>): Boolean;
begin
  Result:= False;
  var Fn: string:= TT4cs6.Str(pEntry as TJSONObject, 'file');
  var Idx: Integer:= -1;
  for var N: Integer:= 0 to High(NAMES) do
    if SameText(NAMES[N], ExtractFileName(Fn)) then
      Idx:= N;
  if (Idx < 0) or (Idx > High(pH0)) then
    Exit;
  var Before: Boolean:= LowerCase(TT4cs6.Str(pEntry as TJSONObject, 'before_sha256')) = pH0[Idx];
  var After: Boolean:= LowerCase(TT4cs6.Str(pEntry as TJSONObject, 'after_sha256')) = pO.HashOf(Fn);
  Result:= Before and After and SameText(TT4cs6.Str(pEntry as TJSONObject, 'existed'), 'true');
end;

/// <summary>Reads the run manifest: verb and run id, and whether every written file entry matches (at least one entry).</summary>
function ManifestMatches(pO: TOrm; const pMan: string; const pH0: TArray<string>; out pVerb, pRun: string): Boolean;
begin
  Result:= False;
  pVerb:= '';
  pRun:= '';
  if (pMan = '') or not TFile.Exists(pMan) then
    Exit;
  var MJ: TJSONValue:= TT4cs6.Json(TFile.ReadAllText(pMan));
  try
    pVerb:= TT4cs6.Str(MJ as TJSONObject, 'verb');
    pRun:= TT4cs6.Str(MJ as TJSONObject, 'run');
    var Files: TJSONArray:= TT4cs6.Arr(MJ, 'files');
    if (Files = nil) or (Files.Count < 1) then
      Exit;
    var Good: Integer:= 0;
    for var FJ: TJSONValue in Files do
      if ManifestFileMatches(pO, FJ, pH0) then
        Inc(Good);
    Result:= Good = Files.Count;
  finally
    MJ.Free;
  end;
end;
/// <summary>Checks P1 - P7: verify-preserve on hand-made units.</summary>
procedure PreserveChecks(pRec: TC4Rec; pO: TOrm);
begin
    // ---- verify-preserve on hand-made units ----
    var UnitA: string:= 'unit uX;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.SysUtils, MSCTYPES;'#13#10#13#10'type'#13#10'  TX = class'#13#10 +
      '{$REGION ''DB-RAD 2 hash=0123456789abcdef''}'#13#10'    FA: Integer;'#13#10'{$ENDREGION ''DB-RAD 2''}'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
      'procedure Hand;'#13#10'begin'#13#10'  Writeln(''hand'');'#13#10'end;'#13#10#13#10'procedure Gen;'#13#10'begin'#13#10'  Writeln(''gen'');'#13#10'end;'#13#10#13#10'end.'#13#10;
    var UnitB: string:= ReplaceStr(ReplaceStr(UnitA, '    FA: Integer;', '    FA: Int64;'#13#10'    FB: string;'), 'hash=0123456789abcdef', 'hash=fedcba9876543210');
    UnitB:= ReplaceStr(UnitB, '  end;'#13#10#13#10'implementation', '{$REGION ''DB-RAD 16''}'#13#10'    procedure BinWrite;'#13#10'{$ENDREGION ''DB-RAD 16''}'#13#10'  end;'#13#10#13#10'implementation');
    UnitB:= ReplaceStr(UnitB, 'procedure Gen;'#13#10'begin'#13#10'  Writeln(''gen'');'#13#10'end;'#13#10,
      '{$REGION ''DB-RAD A-GEN hash=00112233445566ff''}'#13#10'procedure Gen;'#13#10'begin'#13#10'  Writeln(''gen'');'#13#10'end;'#13#10'{$ENDREGION ''DB-RAD A-GEN''}'#13#10);
    UnitB:= ReplaceStr(UnitB, 'System.SysUtils, MSCTYPES;', 'System.SysUtils, MSCTYPES,'#13#10'  System.Classes;');
    var B: string:= pO.NewDir('p-before');
    var A: string:= pO.NewDir('p-after');
    pO.WriteText(B + '\uX.PAS', UnitA);
    pO.WriteText(A + '\uX.PAS', UnitB);
    pO.WriteText(B + '\uY.PAS', UnitA);
    pO.WriteText(A + '\uY.PAS', UnitA);
    var R: TAns:= pO.Run(['repo', 'verify-preserve', '--before', B, '--after', A]);
    pRec.Add(ID_P1, (R.Code = 0) and TT4cs6.Rx(R.Out, '(?m)^unit uX\.PAS outside_changed=0') and TT4cs6.Rx(R.Out, 'uses \+System\.Classes')
      and TT4cs6.Rx(R.Out, '(?m)^unit uY\.PAS outside_changed=0')
      and TT4cs6.Rx(R.Out, '(?m)^repo verify-preserve: 2 unit\(s\), 0 outside the regions changed, 0 failing, 0 missing, 0 new$'), R.Out);

    pO.WriteText(A + '\uY.PAS', ReplaceStr(UnitA, 'Writeln(''hand'')', 'Writeln(''hand!'')'));
    R:= pO.Run(['repo', 'verify-preserve', '--before', B, '--after', A]);
    pRec.Add(ID_P2, (R.Code = 1) and TT4cs6.Rx(R.Out, '(?m)^unit uY\.PAS outside_changed=1 first_after_line=19')
      and TT4cs6.Rx(R.Out, '(?m)^  \+ +Writeln\(''hand!''\);') and TT4cs6.Rx(R.Out, '1 failing'), R.Out);

    pO.WriteText(A + '\uY.PAS', ReplaceStr(UnitA, 'procedure Hand;'#13#10, 'procedure Hand;'#10));
    R:= pO.Run(['repo', 'verify-preserve', '--before', B, '--after', A]);
    pRec.Add(ID_P3, (R.Code = 1) and TT4cs6.Rx(R.Out, '(?m)^unit uY\.PAS outside_changed=[12] '), R.Out);

    pO.WriteText(A + '\uY.PAS', UnitA);
    TFile.Move(A + '\uY.PAS', A + '\uZ.PAS');
    R:= pO.Run(['repo', 'verify-preserve', '--before', B, '--after', A]);
    pRec.Add(ID_P4, (R.Code = 1) and TT4cs6.Rx(R.Out, '(?m)^missing uY\.PAS') and TT4cs6.Rx(R.Out, '(?m)^new uZ\.PAS')
      and TT4cs6.Rx(R.Out, '1 missing, 1 new'), R.Out);
    TFile.Move(A + '\uZ.PAS', A + '\uY.PAS');

    R:= pO.RunJson(['repo', 'verify-preserve', '--before', B, '--after', A, '--json']);
    var J: TJSONValue:= TT4cs6.Json(R.Out);
    try
      var Ok5: Boolean:= False;
      var Units: TJSONArray:= TT4cs6.Arr(J, 'units');
      if (J is TJSONObject) and (Units <> nil) then
      begin
        var Sum: TJSONValue:= TJSONObject(J).GetValue('summary');
        var UxAdded: Integer:= 0;
        for var U: TJSONValue in Units do
          if (TT4cs6.Str(U as TJSONObject, 'file') = 'uX.PAS') and (TT4cs6.Arr(U, 'uses_added') <> nil)
            and TT4cs6.Arr(U, 'uses_added').ToString.Contains('System.Classes') then
            Inc(UxAdded);
        var Head: Boolean:= (R.Code = 0) and (TT4cs6.Str(TJSONObject(J), 'verb') = 'verify-preserve') and (Units.Count = 2);
        var Clean: Boolean:= (TT4cs6.Int(Sum, 'outside_changed') = 0) and (TT4cs6.Int(Sum, 'failing') = 0);
        Ok5:= Head and Clean and (UxAdded = 1);
      end;
      pRec.Add(ID_P5, Ok5, R.Out);
    finally
      J.Free;
    end;

    R:= pO.Run(['repo', 'verify-preserve', '--before', B + '\uX.PAS', '--after', A + '\uX.PAS']);
    pRec.Add(ID_P6, (R.Code = 0) and TT4cs6.Rx(R.Out, '(?m)^unit uX\.PAS outside_changed=0'), R.Out);

    R:= pO.Run(['repo', 'verify-preserve', '--before', B]);
    pRec.Add(ID_P7, R.Code = EXIT_USAGE, R.Out);
end;

/// <summary>Checks M0 - M9: the run manifest and restore --run on generator output.</summary>
procedure ManifestChecks(pRec: TC4Rec; pO: TOrm; pFx: TC4Fx);  // dl:ok cyclomatic-complexity@5fdd -- REVIEWED 2026-12-06 DTEST4C: the manifest half of run_v166_ORMT2_B transcribed check for check; each check id maps to one pRec.Add in runner order and shares the scratch state
begin
    var R: TAns;
    // ---- run manifest + restore --run on generator output ----
    var Empty: string:= pFx.P('r.empty.dlrepo');
    var Bk: string:= pFx.P('r.txt');
    pO.Run(['repo', 'init', '--repo', Empty]);
    pO.Run(['repo', 'backup', '--repo', Empty, '--output', Bk]);
    TFile.WriteAllText(Bk, PatchBackup(TFile.ReadAllLines(Bk)));
    var Rp: string:= pFx.P('r.dlrepo');
    R:= pO.Run(['repo', 'restore', '--repo', Rp, '--in', Bk]);
    if R.Code <> 0 then
      raise EOrmTwin.Create('restore failed: ' + R.Out);
    var Runs: string:= pFx.P('dl-orm-runs');

    // M6 first (it makes the fixture): gen-orm + gen-dataservice into an empty folder
    var Fresh: string:= pO.NewDir('fresh');
    var R1: TAns:= pO.Run(['repo', 'gen-orm', '--repo', Rp, '--code-dir', Fresh, '--table', 'ORDERS', '--apply', '--no-backup']);
    var R2: TAns:= pO.Run(['repo', 'gen-dataservice', '--repo', Rp, '--server-dir', Fresh, '--client-dir', Fresh, '--table', 'ORDERS', '--apply', '--no-backup']);
    var Path1: string;
    var Path2: string;
    var Id1: string:= RunId(R1.Out, Path1);
    var Id2: string:= RunId(R2.Out, Path2);
    var Written: Integer:= 0;
    for var N: string in NAMES do
      if TFile.Exists(Fresh + '\' + N) then
        Inc(Written);
    pRec.Add(ID_M0, (R1.Code = 0) and (R2.Code = 0) and (Written = Length(NAMES)) and (Id1 <> '') and (Id2 <> ''), R1.Out + #10 + R2.Out);
    var Gen: string:= pO.NewDir('gen');
    pO.CopyUnits(Fresh, Gen);

    var D: string:= pO.NewDir('m1');
    pO.CopyUnits(Fresh, D);
    var H0: TArray<string>:= pO.Hashes(D);
    R:= pO.Run(['repo', 'adopt-regions', '--repo', Rp, '--code-dir', D, '--server-dir', D, '--client-dir', D, '--table', 'ORDERS', '--apply', '--no-backup']);
    var Man: string;
    var Id: string:= RunId(R.Out, Man);
    var Verb: string;
    var RunField: string;
    var OkSha: Boolean:= ManifestMatches(pO, Man, H0, Verb, RunField);
    var Located: Boolean:= (R.Code = 0) and (Id <> '') and Man.StartsWith(Runs);
    pRec.Add(ID_M1, Located and OkSha and (Verb = 'adopt-regions') and (RunField = Id), R.Out + ' manifest=' + Man);

    R:= pO.Run(['repo', 'verify-preserve', '--run', Id, '--repo', Rp]);
    pRec.Add(ID_M2, (R.Code = 0) and TT4cs6.Rx(R.Out, '0 outside the regions changed, 0 failing'), R.Out);

    var H1: TArray<string>:= pO.Hashes(D);
    R:= pO.Run(['repo', 'restore', '--run', Id, '--repo', Rp]);
    pRec.Add(ID_M3, (R.Code = 0) and pO.SameHashes(D, H1) and TT4cs6.Rx(R.Out, '(?m)^restore .*uORDERS_SERVER\.PAS$') and TT4cs6.Rx(R.Out, 'dry run$'), R.Out);

    R:= pO.Run(['repo', 'restore', '--run', Id, '--repo', Rp, '--apply']);
    pRec.Add(ID_M4, (R.Code = 0) and pO.SameHashes(D, H0), R.Out);

    R:= pO.Run(['repo', 'restore', '--run', Id, '--repo', Rp, '--apply']);
    pRec.Add(ID_M5, (R.Code = 0) and not TT4cs6.Rx(R.Out, '(?m)^restore ') and TT4cs6.Rx(R.Out, '(?m)^unchanged .*uORDERS\.PAS'), R.Out);

    R:= pO.Run(['repo', 'restore', '--run', Id1, '--repo', Rp, '--apply']);
    pRec.Add(ID_M6, (R.Code = 0) and not TFile.Exists(Fresh + '\iORDERS.PAS') and not TFile.Exists(Fresh + '\uORDERS.PAS')
      and TFile.Exists(Fresh + '\uORDERS_SERVER.PAS') and TT4cs6.Rx(R.Out, '(?m)^delete .*iORDERS\.PAS'), R.Out);

    // M7 refused: an edit after the run
    D:= pO.NewDir('m7');
    pO.CopyUnits(Gen, D);
    H0:= pO.Hashes(D);
    R:= pO.Run(['repo', 'adopt-regions', '--repo', Rp, '--code-dir', D, '--server-dir', D, '--client-dir', D, '--table', 'ORDERS', '--apply', '--no-backup']);
    Id:= RunId(R.Out, Man);
    var Edited: string:= D + '\uORDERS_SERVER.PAS';
    pO.WriteText(Edited, pO.ReadText(Edited) + '// edited after the run'#13#10);
    var HEdit: string:= pO.HashOf(Edited);
    R:= pO.Run(['repo', 'restore', '--run', Id, '--repo', Rp, '--apply']);
    var Others: Boolean:= True;
    for var N: Integer:= 0 to High(NAMES) do
      if (NAMES[N] <> 'uORDERS_SERVER.PAS') and (pO.HashOf(D + '\' + NAMES[N]) <> H0[N]) then
        Others:= False;
    pRec.Add(ID_M7, (R.Code = 1) and (pO.HashOf(Edited) = HEdit) and Others
      and TT4cs6.Rx(R.Out, '(?m)^REFUSED .*uORDERS_SERVER\.PAS: changed since the run'), R.Out);

    // M8 --no-manifest, --run-dir, --run <manifest path>
    D:= pO.NewDir('m8');
    pO.CopyUnits(Gen, D);
    var Before: Integer:= Length(TDirectory.GetDirectories(Runs));
    R:= pO.Run(['repo', 'adopt-regions', '--repo', Rp, '--code-dir', D, '--server-dir', D, '--client-dir', D, '--table', 'ORDERS', '--apply', '--no-backup', '--no-manifest']);
    var NoPath: string;
    var NoMan: Boolean:= (R.Code = 0) and (RunId(R.Out, NoPath) = '') and (Length(TDirectory.GetDirectories(Runs)) = Before);
    var D2: string:= pO.NewDir('m8b');
    pO.CopyUnits(Gen, D2);
    H0:= pO.Hashes(D2);
    var Alt: string:= pFx.P('alt-runs');
    R:= pO.Run(['repo', 'adopt-regions', '--repo', Rp, '--code-dir', D2, '--server-dir', D2, '--client-dir', D2, '--table', 'ORDERS', '--apply', '--no-backup', '--run-dir', Alt]);
    RunId(R.Out, Man);
    var RR: TAns:= pO.Run(['repo', 'restore', '--run', Man, '--apply']);
    pRec.Add(ID_M8, NoMan and Man.StartsWith(Alt) and (RR.Code = 0) and pO.SameHashes(D2, H0), R.Out + #10 + RR.Out);

    // M9 --json of an --apply run
    D:= pO.NewDir('m9');
    pO.CopyUnits(Gen, D);
    R:= pO.RunJson(['repo', 'adopt-regions', '--repo', Rp, '--code-dir', D, '--server-dir', D, '--client-dir', D, '--table', 'ORDERS', '--apply', '--no-backup', '--json']);
    var J9: TJSONValue:= TT4cs6.Json(R.Out);
    try
      var Ok9: Boolean:= False;
      if J9 is TJSONObject then
      begin
        var RunObj: TJSONValue:= TJSONObject(J9).GetValue('run');
        Ok9:= (R.Code = 0) and (RunObj is TJSONObject) and (TT4cs6.Str(TJSONObject(RunObj), 'id') <> '')
          and TFile.Exists(TT4cs6.Str(TJSONObject(RunObj), 'manifest'));
      end;
      pRec.Add(ID_M9, Ok9, R.Out);
    finally
      J9.Free;
    end;
end;

procedure TDLT4cs6V166Ormt2BTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6ormt2b');
  var O: TOrm:= TOrm.Create(Fx);
  try
    PreserveChecks(FRec, O);
    ManifestChecks(FRec, O, Fx);
  finally
    O.Free;
    Fx.Free;
  end;
end;

procedure TDLT4cs6V166Ormt2BTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6V166Ormt2BTest.T4cs6Ormt2B_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6Ormt2B_Check', [
    ID_P1,
    ID_P2,
    ID_P3,
    ID_P4,
    ID_P5,
    ID_P6,
    ID_P7,
    ID_M0,
    ID_M1,
    ID_M2,
    ID_M3,
    ID_M4,
    ID_M5,
    ID_M6,
    ID_M7,
    ID_M8,
    ID_M9]);
  TDUnitX.RegisterTestFixture(TDLT4cs6V166Ormt2BTest);

end.
