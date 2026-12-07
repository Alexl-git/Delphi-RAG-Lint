unit DLT.T4cs5.RepoCliSchema;

/// <summary>Twin of run_repo_cli_schema.ps1 (FR-SCHEMA, 1.53): `repo seed-fb` / `repo refresh-schema` as a change set on the built engine, offline from --ddl fixtures. C1 dry run writes no byte, C1b --dry-run beats --apply, C2 --apply fills the repository, C3 seeding a filled repository exits 1, C4 a vanished column is an unchecked delete, C5 --apply keeps it and --select &lt;file&gt; removes it, C6 an unknown --select id exits 2 with nothing written (C6b / C6c --json keeps stdout one document), C7 no source or two sources exits 1, C8 a failed --connection never echoes the Password (C8b masked, C8c positive control, C8d a destructive FireDAC key is refused by name for three verbs, C8e for fb-snapshot) and C9 `resolve-dbs --project` names the repository.</summary>
/// <remarks>32 runner checks -> 32 tests, 1:1. Spawned engine; stdout and stderr merged (the runner's Run) except C6b / C6c which keep them apart (RunSplit). Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_repo_cli_schema.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5RepoCliSchemaTest = class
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
    procedure T1RepoSchemaCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4cs5.Common;

const
  KEYS: array[0..4] of string = ('OpenMode', 'CreateDatabase', 'DropDatabase', 'ConnectionDef', 'ConnectionDefName');
  SUBS: array[0..2] of string = ('refresh-schema', 'seed-fb', 'import-fb');
  PW = 'Zq7s3cr3tPw';
  ID_C1 = 'C1 seed-fb --ddl without --apply is a dry run (exit 0, change lines, no byte written)';
  ID_C1B = 'C1b --dry-run wins over --apply (exit 0, no byte written)';
  ID_C2 = 'C2 seed-fb --ddl --apply writes the fields';
  ID_C3 = 'C3 seed-fb on a filled repository -> exit 1, nothing written';
  ID_C4 = 'C4 refresh dry run: the vanished column is a delete, (unchecked), counted in the header';
  ID_C5A = 'C5a refresh --apply keeps the vanished row';
  ID_C5B = 'C5b refresh --select <file> naming the delete removes the row';
  ID_C6 = 'C6 --select with an unknown id -> exit 2 (v2 design: usage error), nothing written';
  ID_C6B = 'C6b --json: stdout is exactly one JSON document, the dry-run notice goes to stderr';
  ID_C6C = 'C6c --json with --apply: stdout is one JSON document, the applied lines go to stderr';
  ID_C7 = 'C7 no source / two sources -> exit 1';
  ID_C8 = 'C8 a failed connect exits 1 and never echoes the Password';
  ID_C8B = 'C8b an error text holding the password is masked in any case';
  ID_C8C = 'C8c positive control: the same text shows when it is not the password';
  ID_C8E = 'C8e fb-snapshot refuses DropDatabase (non-zero exit, names the key, no password, file survives)';
  ID_C9A = 'C9a resolve-dbs --project --json carries the manifest repository';
  ID_C9B = 'C9b resolve-dbs --project without a repository says `repo: none`';

function IdC8d(const pSub, pKey: string): string;
begin
  Result:= 'C8d ' + pSub + ' refuses ' + pKey + ' (exit 1, names the key, no password, file survives)';
end;

/// <summary>All check ids in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= [ID_C1, ID_C1B, ID_C2, ID_C3, ID_C4, ID_C5A, ID_C5B, ID_C6, ID_C6B, ID_C6C, ID_C7, ID_C8, ID_C8B, ID_C8C];
  for var K: string in KEYS do
    for var S: string in SUBS do
      Result:= Result + [IdC8d(S, K)];
  Result:= Result + [ID_C8E, ID_C9A, ID_C9B];
end;

procedure TDLT4cs5RepoCliSchemaTest.SetupFixture;  // dl:ok cyclomatic-complexity@0528 -- REVIEWED 2026-12-06 DTEST4C: one runner script transcribed check for check; each check id maps to one Add in run order
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5reposchema');
  try
    var Run: TFunc<TArray<string>, TDLProcResult>:= function(pArgs: TArray<string>): TDLProcResult
      begin
        Result:= S5Go(Fx, Fx.Work, pArgs);
      end;
    var Fields: TFunc<string, Integer>:= function(pRepo: string): Integer
      begin
        Result:= 0;
        var J: TJSONValue:= TJSONObject.ParseJSONValue(Run(['repo', 'info', '--json', '--repo', pRepo]).Both);
        try
          Result:= C4Int((if J is TJSONObject then TJSONObject(J).GetValue('tables') else nil), 'DL_FIELDS_INFO');
        finally
          J.Free;
        end;
      end;
    var Hash: TFunc<string, TBytes>:= function(pPath: string): TBytes
      begin
        Result:= TFile.ReadAllBytes(pPath);
      end;
    var Fix: string:= TDLPaths.Repo('tests\fixtures\fieldrepo');
    var Ddl: string:= TPath.Combine(Fix, 'schema\ddl_basic.sql');
    var X: string:= Fx.P('x.dlrepo');
    Run(['repo', 'init', '--repo', X]);
    var H0: TBytes:= Hash(X);
    var R: TDLProcResult:= Run(['repo', 'seed-fb', '--ddl', Ddl, '--repo', X]);
    FRec.Add(ID_C1, (R.ExitCode = 0) and S5Cx(R.Both, 'direction db-to-repo, \d+ changes, 0 blocked, 0 unchecked') and S5Cx(R.Both, '\] insert DL_FIELDS_INFO CUSTOMER\|CITY')
      and S5Cx(R.Both, 'dry run: nothing written') and C4SameBytes(H0, Hash(X)), 'exit=' + IntToStr(R.ExitCode) + #10 + R.Both);
    R:= Run(['repo', 'seed-fb', '--ddl', Ddl, '--repo', X, '--apply', '--dry-run']);
    FRec.Add(ID_C1B, (R.ExitCode = 0) and S5Cx(R.Both, 'dry run: nothing written') and C4SameBytes(H0, Hash(X)), 'exit=' + IntToStr(R.ExitCode) + #10 + R.Both);
    R:= Run(['repo', 'seed-fb', '--ddl', Ddl, '--repo', X, '--apply']);
    FRec.Add(ID_C2, (R.ExitCode = 0) and S5Cx(R.Both, 'applied: \d+ changes') and (Fields(X) > 0), 'exit=' + IntToStr(R.ExitCode) + #10 + R.Both);
    var N0: Integer:= Fields(X);
    var H1: TBytes:= Hash(X);
    R:= Run(['repo', 'seed-fb', '--ddl', Ddl, '--repo', X, '--apply']);
    FRec.Add(ID_C3, (R.ExitCode = 1) and C4SameBytes(H1, Hash(X)), 'exit=' + IntToStr(R.ExitCode) + #10 + R.Both);
    // a schema where CUSTOMER.CITY is gone
    var Less: string:= Fx.P('less.sql');
    var Kept: string:= '';
    for var L: string in TFile.ReadAllLines(Ddl) do
      if not TRegEx.IsMatch(L, '^\s*CITY ', [roIgnoreCase]) then
        Kept:= Kept + (if Kept = '' then '' else #10) + L;
    TFile.WriteAllText(Less, Kept, TEncoding.ASCII);
    R:= Run(['repo', 'refresh-schema', '--ddl', Less, '--repo', X]);
    var Del: TMatch:= TRegEx.Match(R.Both, '\[(\d+)\] delete DL_FIELDS_INFO CUSTOMER\|CITY', [roIgnoreCase]);
    FRec.Add(ID_C4, (R.ExitCode = 0) and Del.Success and S5Cx(R.Both, #10'  \(unchecked\)') and S5Cx(R.Both, ', 1 unchecked') and C4SameBytes(H1, Hash(X)), 'exit=' + IntToStr(R.ExitCode) + #10 + R.Both);
    R:= Run(['repo', 'refresh-schema', '--ddl', Less, '--repo', X, '--apply']);
    FRec.Add(ID_C5A, (R.ExitCode = 0) and (Fields(X) = N0), 'exit=' + IntToStr(R.ExitCode) + ' fields=' + IntToStr(Fields(X)) + ' want=' + IntToStr(N0) + #10 + R.Both);
    var Sel: string:= Fx.P('sel.txt');
    TFile.WriteAllText(Sel, '# delete the vanished column'#10 + Del.Groups[1].Value + #10, TEncoding.ASCII);
    R:= Run(['repo', 'refresh-schema', '--ddl', Less, '--repo', X, '--select', Sel]);
    FRec.Add(ID_C5B, (R.ExitCode = 0) and (Fields(X) = N0 - 1) and S5Cx(R.Both, 'replacing'), 'exit=' + IntToStr(R.ExitCode) + ' fields=' + IntToStr(Fields(X)) + #10 + R.Both);
    var H2: TBytes:= Hash(X);
    TFile.WriteAllText(Sel, '999'#10, TEncoding.ASCII);
    R:= Run(['repo', 'refresh-schema', '--ddl', Less, '--repo', X, '--select', Sel]);
    FRec.Add(ID_C6, (R.ExitCode = 2) and C4SameBytes(H2, Hash(X)), 'exit=' + IntToStr(R.ExitCode) + #10 + R.Both);
    R:= Run(['repo', 'refresh-schema', '--ddl', Less, '--repo', X, '--json']);
    var Jd: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
    try
      FRec.Add(ID_C6B, (R.ExitCode = 0) and (Jd <> nil) and (C4Str(Jd, 'direction') = 'db-to-repo') and S5Cx(R.StdErr, 'dry run: nothing written') and not S5Cx(R.StdOut, '(?i)dry run'), 'exit=' + IntToStr(R.ExitCode) + #10 + R.StdOut);
    finally
      Jd.Free;
    end;
    var Y: string:= Fx.P('y.dlrepo');
    Run(['repo', 'init', '--repo', Y]);
    R:= Run(['repo', 'seed-fb', '--ddl', Ddl, '--repo', Y, '--apply', '--json']);
    Jd:= TJSONObject.ParseJSONValue(R.StdOut);
    try
      FRec.Add(ID_C6C, (R.ExitCode = 0) and (Jd <> nil) and S5Cx(R.StdErr, 'applied: \d+ changes') and not C4Rx(R.StdOut, 'applied:') and (Fields(Y) > 0),
        'exit=' + IntToStr(R.ExitCode) + #10 + R.StdOut + #10 + R.StdErr);
    finally
      Jd.Free;
    end;
    var R1: TDLProcResult:= Run(['repo', 'refresh-schema', '--repo', X]);
    var R2: TDLProcResult:= Run(['repo', 'refresh-schema', '--repo', X, '--ddl', Ddl, '--connection', 'Database=localhost:nofile.fdb;User_Name=SYSDBA;Password=x']);  // dl:ok hardcoded-connection-string@b165 -- REVIEWED 2026-12-06 DTEST4C: fixture argument text the runner passes to a refusal check (the engine must refuse it; no database exists at that path)
    FRec.Add(ID_C7, (R1.ExitCode = 1) and (R2.ExitCode = 1) and C4Rx(R1.Both, 'exactly one source'), IntToStr(R1.ExitCode) + '/' + IntToStr(R2.ExitCode));
    R:= Run(['repo', 'refresh-schema', '--repo', X, '--connection', 'Database=localhost:C:\no\such\dl-test.fdb;User_Name=SYSDBA;Password=' + PW + ';DriverID=FB']);
    FRec.Add(ID_C8, (R.ExitCode = 1) and not R.Both.Contains(PW), 'exit=' + IntToStr(R.ExitCode) + #10 + R.Both);
    // the driver id is echoed by FireDAC in the given and in UPPER case, so this output carries the password unless it is masked
    var Conn: string:= 'Database=localhost:C:\no\x.fdb;User_Name=SYSDBA;DriverID=' + PW + ';Password=';
    R:= Run(['repo', 'refresh-schema', '--repo', X, '--connection', Conn + PW]);
    FRec.Add(ID_C8B, (R.ExitCode = 1) and C4Rx(R.Both, '\*\*\*') and not C4Rx(R.Both, PW), 'exit=' + IntToStr(R.ExitCode) + #10 + R.Both);
    R:= Run(['repo', 'refresh-schema', '--repo', X, '--connection', Conn + 'other']);
    FRec.Add(ID_C8C, S5Cx(R.Both, PW), R.Both);
    // a destructive FireDAC key is refused before anything is opened, the file survives, the password is never echoed
    var Victim: string:= Fx.P('victim.fdb');
    var Junk: TBytes:= nil;
    SetLength(Junk, 64);  // dl:ok magic-literal@b5de -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    for var I: Integer:= 0 to High(Junk) do
      Junk[I]:= I + 1;
    TFile.WriteAllBytes(Victim, Junk);
    var Alive: TFunc<Boolean>:= function: Boolean
      begin
        Result:= TFile.GetSize(Victim) = 64;  // dl:ok magic-literal@11a3 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
      end;
    for var K: string in KEYS do
      for var S: string in SUBS do
      begin
        var Fresh: string:= Fx.P('fresh-' + S + '-' + K + '.dlrepo');
        Run(['repo', 'init', '--repo', Fresh]);
        R:= Run(['repo', S, '--repo', Fresh, '--connection', 'Database=' + Victim + ';User_Name=SYSDBA;Password=' + PW + ';DriverID=FB;' + K + '=Yes']);
        FRec.Add(IdC8d(S, K), (R.ExitCode = 1) and C4Rx(R.Both, TRegEx.Escape(K)) and not R.Both.Contains(PW) and Alive(), 'exit=' + IntToStr(R.ExitCode) + #10 + R.Both);
      end;
    R:= Run(['fb-snapshot', '--db', Fx.P('sn.sqlite'), '--connection', 'Database=' + Victim + ';User_Name=SYSDBA;Password=' + PW + ';DriverID=FB;DropDatabase=Yes']);
    FRec.Add(ID_C8E, (R.ExitCode <> 0) and C4Rx(R.Both, 'DropDatabase') and not R.Both.Contains(PW) and Alive(), 'exit=' + IntToStr(R.ExitCode) + #10 + R.Both);
    // resolve-dbs names the repository
    var Loc: string:= TPath.Combine(Fix, 'locate');
    var Mw: string:= Fx.P('manifest');
    TDirectory.CreateDirectory(Mw);
    Fx.CopyFixture('tests\fixtures\fieldrepo\locate', 'manifest');
    R:= Run(['resolve-dbs', '--project', TPath.Combine(Mw, 'man\App.dproj'), '--config', TPath.Combine(Mw, 'manifest.json'), '--json']);
    var RepoVal: string:= '';
    for var Ln: string in R.Both.Replace(#13#10, #10).Split([#10]) do
      if Ln.StartsWith('{') then
      begin
        var Jr: TJSONValue:= TJSONObject.ParseJSONValue(Ln);
        try
          RepoVal:= C4Str(Jr, 'repo');
        finally
          Jr.Free;
        end;
      end;
    FRec.Add(ID_C9A, (R.ExitCode = 0) and RepoVal.EndsWith('man.dlrepo', True), 'exit=' + IntToStr(R.ExitCode) + #10 + R.Both + ' repo=' + RepoVal + ' ' + Loc);
    R:= Run(['resolve-dbs', '--project', TPath.Combine(Mw, 'none\App.dproj'), '--config', TPath.Combine(Mw, 'manifest.json')]);
    FRec.Add(ID_C9B, (R.ExitCode = 0) and C4Rx(R.Both, 'repo: none'), 'exit=' + IntToStr(R.ExitCode) + #10 + R.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs5RepoCliSchemaTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5RepoCliSchemaTest.T1RepoSchemaCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RepoSchemaCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4cs5RepoCliSchemaTest);

end.
