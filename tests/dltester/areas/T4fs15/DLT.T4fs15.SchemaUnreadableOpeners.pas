unit DLT.T4fs15.SchemaUnreadableOpeners;

/// <summary>Twin of run_schema_unreadable_openers.ps1 (150 TL guard): read-only verbs that open an index through a bare TSQLiteSymbolStore.Create refuse an index BELOW SCHEMA_READ_MIN with the named reason ("older than this engine reads") instead of an access violation. O1..O4 butterfly / menu-tree / forms-csv / unwith --plan on a copy stamped READ_MIN-1; C1..C4 the same verbs on the current index; U1/U3/U4 an unstamped populated index and the stamped one through lint-tree and menu-tree; E1..E5 an EMPTY unstamped index (0-byte file, schema_meta-only file) opens and answers empty.</summary>
/// <remarks>Twin of run_schema_unreadable_openers.ps1, 16 checks 1:1 (check id = the runner label with its variable parts as *). SCHEMA_READ_MIN is read from src\storage\DRagLint.Storage.Schema.pas like the runner; the stamped copies are written through the engine's own sqlite3.dll (TT4.Exec: the sql verb is read-only). Every -match of the runner is case-insensitive in PowerShell, so the twin's regular expressions are too. Spawned private engine on scratch DBs under the DLT run root; the engine runs in the scratch folder (the runner ran in the repo root; no check reads the working directory). Category T4fs15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_schema_unreadable_openers.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15SchemaUnreadableOpenersTest = class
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
    procedure T1S15SchemaOpenersCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4ds1.Common;

const
  AppUnit = 'unit AppU;'#10#10'interface'#10#10'type'#10'  TThing = class'#10'  public'#10'    procedure Run;'#10'  end;'#10#10'procedure Go;'#10#10'implementation'#10#10 +
    'procedure TThing.Run;'#10'begin'#10'end;'#10#10'procedure Go;'#10'var'#10'  T: TThing;'#10'begin'#10'  T:= TThing.Create;'#10'  with T do'#10'    Run;'#10'  T.Free;'#10'end;'#10#10'end.'#10;
  AppDpr = 'program App;'#10#10'uses'#10'  AppU in ''AppU.pas'';'#10#10'begin'#10'  Go;'#10'end.'#10;
  DetailMax = 600;
  IdU1 = 'U1 lint-tree (OpenReadable) on an UNSTAMPED index: refused as UNSTAMPED (not ''older''), no AV (exit *)';
  IdU4 = 'U4 menu-tree (CreateReadable) on an UNSTAMPED populated index: no AV (exit *)';
  IdU3 = 'U3 lint-tree (OpenReadable) on a STAMPED v* index still refused with the reason (exit *)';
  IdE1 = 'E1 lint-tree (OpenReadable) on an EMPTY unstamped index (empty-0byte.sqlite): opens, answers empty (''does not cover''), no AV (exit *)';
  IdE2 = 'E2 lint-tree (OpenReadable) on an EMPTY unstamped index (empty-meta.sqlite): opens, answers empty (''does not cover''), no AV (exit *)';
  IdE3 = 'E3 schema --json (JSON probes) on the 0-byte index: parses, stale=false, no AV (exit *)';
  IdE4 = 'E4 sql --json (JSON probes) on the schema_meta-only index: parses, stale=false, no AV (exit *)';
  IdE5 = 'E5 the 0-byte index is not written (still 0 bytes, no -wal/-shm)';

type
  TVerb = record
    Id: string;
    Name: string;
    Args: TArray<string>;
  end;

function MakeVerb(const pId, pName: string; const pArgs: TArray<string>): TVerb;
begin
  Result.Id:= pId;
  Result.Name:= pName;
  Result.Args:= pArgs;
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function Av(const pText: string): Boolean;
begin
  Result:= Rx(pText, 'AccessViolation|Access violation');
end;

function Run(pFx: TC4Fx; const pArgs: TArray<string>): TDLProcResult;
begin
  Result:= TT3.Go(pFx, pArgs);
end;

function JsonOf(const pOut: string): TJSONObject;
begin
  Result:= nil;
  var P: Integer:= pOut.IndexOf('{');
  if P < 0 then Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pOut.Substring(P));
  if V is TJSONObject then Result:= TJSONObject(V)
  else V.Free;
end;

function BoolIs(pO: TJSONObject; const pKey: string; pWant: Boolean): Boolean;
begin
  var V: TJSONValue:= pO.GetValue(pKey);
  Result:= (V is TJSONBool) and (TJSONBool(V).AsBoolean = pWant);
end;

function NumIs(pO: TJSONObject; const pKey: string; pWant: Integer): Boolean;
begin
  var V: TJSONValue:= pO.GetValue(pKey);
  Result:= (V is TJSONNumber) and (TJSONNumber(V).AsInt = pWant);
end;

function ReadMin: Integer;
begin
  var Src: string:= TFile.ReadAllText(TDLPaths.Repo('src\storage\DRagLint.Storage.Schema.pas'), TEncoding.ASCII);
  var M: TMatch:= TRegEx.Match(Src, 'SCHEMA_READ_MIN\s*=\s*(\d+)\s*;', [roIgnoreCase]);
  if not M.Success then raise EInvalidOpException.Create('FATAL: SCHEMA_READ_MIN not found in DRagLint.Storage.Schema.pas');
  Result:= StrToInt(M.Groups[1].Value);
end;

procedure Stamp(const pDb, pSql: string);
begin
  if TT4.Exec(pDb, pSql) <> 0 then raise EInvalidOpException.Create('sqlite step failed on ' + pDb + ': ' + pSql);
end;

procedure TDLT4fs15SchemaUnreadableOpenersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-suo');
  try
    Fx.Put('app\AppU.pas', AppUnit);
    Fx.Put('app\App.dpr', AppDpr);
    var Dpr: string:= Fx.P('app\App.dpr');
    var AppU: string:= Fx.P('app\AppU.pas');
    var Proj: string:= TT4fDb.Guard(Fx.P('proj.sqlite'));
    var Ix: TDLProcResult:= Run(Fx, ['index', '--project', Dpr, '--db', Proj]);
    if Ix.ExitCode <> 0 then raise EInvalidOpException.Create('project index exit ' + IntToStr(Ix.ExitCode) + #10 + Ix.Both);
    var Old: Integer:= ReadMin - 1;
    var ProjU: string:= TT4fDb.Guard(Fx.P('proj-u.sqlite'));
    TFile.Copy(Proj, ProjU, True);
    Stamp(ProjU, 'UPDATE schema_meta SET value = ''' + IntToStr(Old) + ''' WHERE key = ''schema_version''');

    var Verbs: TArray<TVerb>:= [
      MakeVerb('O1', 'butterfly (Charts.Q.Butterfly)', ['butterfly', '--qname', 'AppU.Go', '--format', 'text']),
      MakeVerb('O2', 'menu-tree (MenuTree)', ['menu-tree', '--project', Dpr]),
      MakeVerb('O3', 'forms-csv (FormsMap)', ['forms-csv', '--project', Dpr, '--output', Fx.P('f.csv')]),
      MakeVerb('O4', 'unwith --plan (Refactor.Unwith)', ['unwith', '--in', AppU, '--plan'])];
    for var V: TVerb in Verbs do
    begin
      var R: TDLProcResult:= Run(Fx, V.Args + ['--db', ProjU]);
      var Out: string:= R.Both;
      var Ok: Boolean:= (Rx(Out, 'older than this engine reads') or ((V.Id = 'O1') and (R.ExitCode = 2) and Rx(Out, 'A stale index is not authoritative'))) and not Av(Out);
      FRec.Add(V.Id + ' ' + V.Name + ' on a v* index: named reason, no AV (exit *)', Ok, 'exit ' + IntToStr(R.ExitCode) + #10 + Out.Substring(0, Min(DetailMax, Out.Length)));
      var C: TDLProcResult:= Run(Fx, V.Args + ['--db', Proj]);
      FRec.Add('C' + V.Id.Substring(1) + ' ' + V.Name + ' on the current index: no refusal, no AV (exit *)',
        not Rx(C.Both, 'older than this engine reads') and not Av(C.Both), 'exit ' + IntToStr(C.ExitCode) + #10 + C.Both.Substring(0, Min(DetailMax, C.Both.Length)));
    end;

    // 150 INT2: an UNSTAMPED but POPULATED index (schema_version row deleted = v0)
    var Unst: string:= TT4fDb.Guard(Fx.P('proj-unstamped.sqlite'));
    TFile.Copy(Proj, Unst, True);
    Stamp(Unst, 'DELETE FROM schema_meta WHERE key = ''schema_version''');
    var U: TDLProcResult:= Run(Fx, ['lint-tree', '--unit', AppU, '--db', Unst]);
    FRec.Add(IdU1, Rx(U.Both, 'has no schema stamp') and not Rx(U.Both, 'older than this engine reads') and (U.ExitCode = 2) and not Av(U.Both), 'exit ' + IntToStr(U.ExitCode) + #10 + U.Both);
    var M: TDLProcResult:= Run(Fx, ['menu-tree', '--project', Dpr, '--db', Unst]);
    FRec.Add(IdU4, not Av(M.Both), 'exit ' + IntToStr(M.ExitCode));
    var S: TDLProcResult:= Run(Fx, ['lint-tree', '--unit', AppU, '--db', ProjU]);
    FRec.Add(IdU3, Rx(S.Both, 'older than this engine reads') and (S.ExitCode = 2) and not Av(S.Both), 'exit ' + IntToStr(S.ExitCode) + #10 + S.Both);

    // 150 Y1: an UNSTAMPED store that holds NO index
    var E0: string:= TT4fDb.Guard(Fx.P('empty-0byte.sqlite'));
    TFile.WriteAllBytes(E0, nil);
    var Em: string:= TT4fDb.Guard(Fx.P('empty-meta.sqlite'));
    TFile.WriteAllBytes(Em, nil);
    Stamp(Em, 'CREATE TABLE schema_meta(key TEXT PRIMARY KEY, value TEXT)');
    var N: Integer:= 1;
    for var Edb: string in [E0, Em] do
    begin
      var Lt: TDLProcResult:= Run(Fx, ['lint-tree', '--unit', AppU, '--db', Edb]);
      FRec.Add((if N = 1 then IdE1 else IdE2), Rx(Lt.Both, 'does not cover') and not Rx(Lt.Both, 'has no schema stamp|older than this engine reads') and (Lt.ExitCode = 2) and not Av(Lt.Both),
        'exit ' + IntToStr(Lt.ExitCode) + #10 + Lt.Both);
      Inc(N);
    end;
    var Sj: TDLProcResult:= Run(Fx, ['schema', '--json', '--db', E0]);
    var SjOk: Boolean;
    var O: TJSONObject:= JsonOf(Sj.Both);
    try
      SjOk:= (O <> nil) and BoolIs(O, 'stale', False) and NumIs(O, 'stale_files', 0);
    finally
      O.Free;
    end;
    FRec.Add(IdE3, SjOk and (Sj.ExitCode = 0) and not Av(Sj.Both), 'exit ' + IntToStr(Sj.ExitCode) + #10 + Sj.Both);
    var Qj: TDLProcResult:= Run(Fx, ['sql', '--json', '--query', 'SELECT 1 AS x', '--db', Em]);
    var QjOk: Boolean;
    O:= JsonOf(Qj.Both);
    try
      QjOk:= (O <> nil) and BoolIs(O, 'stale', False) and NumIs(O, 'row_count', 1);
    finally
      O.Free;
    end;
    FRec.Add(IdE4, QjOk and (Qj.ExitCode = 0) and not Av(Qj.Both), 'exit ' + IntToStr(Qj.ExitCode) + #10 + Qj.Both);
    var Untouched: Boolean:= (TFile.GetSize(E0) = 0) and not TFile.Exists(E0 + '-wal') and not TFile.Exists(E0 + '-shm');
    FRec.Add(IdE5, Untouched);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15SchemaUnreadableOpenersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs15SchemaUnreadableOpenersTest.T1S15SchemaOpenersCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15SchemaOpenersCheck', [
    'O1 butterfly (Charts.Q.Butterfly) on a v* index: named reason, no AV (exit *)',
    'C1 butterfly (Charts.Q.Butterfly) on the current index: no refusal, no AV (exit *)',
    'O2 menu-tree (MenuTree) on a v* index: named reason, no AV (exit *)',
    'C2 menu-tree (MenuTree) on the current index: no refusal, no AV (exit *)',
    'O3 forms-csv (FormsMap) on a v* index: named reason, no AV (exit *)',
    'C3 forms-csv (FormsMap) on the current index: no refusal, no AV (exit *)',
    'O4 unwith --plan (Refactor.Unwith) on a v* index: named reason, no AV (exit *)',
    'C4 unwith --plan (Refactor.Unwith) on the current index: no refusal, no AV (exit *)',
    IdU1, IdU4, IdU3, IdE1, IdE2, IdE3, IdE4, IdE5]);
  TDUnitX.RegisterTestFixture(TDLT4fs15SchemaUnreadableOpenersTest);

end.
