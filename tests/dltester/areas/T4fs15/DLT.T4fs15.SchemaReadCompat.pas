unit DLT.T4fs15.SchemaReadCompat;

/// <summary>Twin of run_schema_read_compat.ps1 (150 SC): an engine reads an index in [SCHEMA_READ_MIN, SCHEMA_VERSION] with full function and refuses one below SCHEMA_READ_MIN with a named reason, never an access violation. Fixture: library LibU (TLibBase, TLibThing.Run) and project App.dpr / AppU.pas calling it; the library and a project index are COPIED and stamped down (schema_version, the three schema-24 file-fact tables dropped). Arm R (stamped READ_MIN): R1 index --library-db attaches it, R2 the call binds into the library, R3 lint-all pp-unresolved-if, R4 lint-tree, R5 uses-recover, R6 query, R7 schema_readable = true. Arm U (READ_MIN - 1): U1 library skipped with the named reason, U2 query refused by name, U3 lint-tree exit 2 + reason, U4 uses-recover refused, U5 schema_readable = false. R0: an exe that reports engine_schema_read_min reports the repo's SCHEMA_READ_MIN.</summary>
/// <remarks>Twin of run_schema_read_compat.ps1, check for check (R0..R7, U1..U5 = 13 checks, 1:1). The runner's SKIP arms are kept: without the engine_schema_read_min key R0 prints nothing and R7 / U5 SKIP ("schema_readable key absent (pre-150 exe)"); this engine has the key. The runner's FATAL exits (a failed index, a missing or too-high SCHEMA_READ_MIN) raise in the fixture setup and turn every check red. DlSqlite stamping is FireDAC SQLite on scratch copies; every engine call is spawned (TDLProcess) with the worktree root as cwd (the runner's Set-Location), stdout and stderr merged. PowerShell -match is case-insensitive (roIgnoreCase). Category T4fs15.</remarks>

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_schema_read_compat.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs15')]
  TDLT4fs15SchemaReadCompatTest = class
  strict private
    FRec: TC4Rec;
    FSkip: TDictionary<string, string>;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S15SchemaReadCompatCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.DApt,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  LibText = 'unit LibU;'#10#10'interface'#10#10'type'#10'  TLibBase = class'#10'  public'#10'    procedure Base;'#10'  end;'#10#10'  TLibThing = class(TLibBase)'#10'  public'#10'    procedure Run;'#10'  end;'#10#10 +
    'implementation'#10#10'procedure TLibBase.Base;'#10'begin'#10'end;'#10#10'procedure TLibThing.Run;'#10'begin'#10'end;'#10#10'end.'#10;
  AppUText = 'unit AppU;'#10#10'interface'#10#10'procedure Go;'#10#10'implementation'#10#10'uses LibU;'#10#10'procedure Go;'#10'var'#10'  T: TLibThing;'#10'begin'#10'  T:= TLibThing.Create;'#10'  T.Run;'#10'  T.Free;'#10 +
    '{$IF Declared(TLibThing)}'#10'  T:= nil;'#10'{$IFEND}'#10'end;'#10#10'end.'#10;
  AppDprText = 'program App;'#10#10'uses'#10'  AppU in ''AppU.pas'';'#10#10'begin'#10'  Go;'#10'end.'#10;
  CheckIds: array[0..12] of string = ('R0', 'R1', 'R2', 'R3', 'R4', 'R5', 'R6', 'R7', 'U1', 'U2', 'U3', 'U4', 'U5');
  StampSql = 'UPDATE schema_meta SET value = ''%d'' WHERE key = ''schema_version''; DROP TABLE IF EXISTS file_includes; DROP TABLE IF EXISTS dfm_objects; DROP TABLE IF EXISTS pp_regions;';

{ PowerShell -match: case-insensitive. }
function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

function NoAv(const pText: string): Boolean;
begin
  Result:= not Rx(pText, 'AccessViolation|Access violation');
end;

{ The JSON object of an engine answer: Substring(IndexOf('{')) | ConvertFrom-Json. nil when it does not parse. }
function JsonOf(const pText: string): TJSONObject;
begin
  Result:= nil;
  var P: Integer:= pText.IndexOf('{');
  if P < 0 then Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(P));
  if V is TJSONObject then Result:= TJSONObject(V) else V.Free;
end;

{ $obj.key as a JSON bool: 1 = true, 0 = false, -1 = absent or not a bool. }
function BoolKey(pObj: TJSONObject; const pKey: string): Integer;
begin
  Result:= -1;
  if (pObj <> nil) and (pObj.GetValue(pKey) is TJSONBool) then Result:= Ord(TJSONBool(pObj.GetValue(pKey)).AsBoolean);
end;

procedure StampCopy(const pSrc, pDst: string; pVer: Integer);
begin
  TFile.Copy(pSrc, pDst, True);
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= pDst;
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL(Format(StampSql, [pVer]));
    C.Close;
  finally
    C.Free;
  end;
end;

procedure TDLT4fs15SchemaReadCompatTest.SetupFixture;  // dl:ok cyclomatic-complexity@3831 -- REVIEWED 2026-12-09 DTEST4F: fixture setup mirrors the runner step list; splitting would hide the order
begin
  FRec:= TC4Rec.Create;
  FSkip:= TDictionary<string, string>.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs15-schemarc');
  try
    var Eng: string:= TT3.Exe;
    var Repo: string:= TDLPaths.RepoRoot;
    var Run: TFunc<TArray<string>, TDLProcResult>:= function(pArgs: TArray<string>): TDLProcResult
      begin
        Result:= TDLProcess.Run(Eng, pArgs, Repo);
      end;
    Fx.Put('lib\LibU.pas', LibText);
    Fx.Put('app\AppU.pas', AppUText);
    Fx.Put('app\App.dpr', AppDprText);
    TDirectory.CreateDirectory(Fx.P('hpp'));
    var AppDpr: string:= Fx.P('app\App.dpr');
    var AppU: string:= Fx.P('app\AppU.pas');
    var Lib: string:= TT4fDb.Guard(Fx.P('lib.sqlite'));
    var R: TDLProcResult:= Run(['index', Fx.P('lib'), '--db', Lib]);
    if R.ExitCode <> 0 then raise Exception.Create('FATAL: library index exit ' + IntToStr(R.ExitCode) + #10 + R.Both);  // dl:ok raise-bare-exception@b74e -- REVIEWED 2026-12-09 DTEST4F: FATAL abort of the fixture, the message is the contract
    var Proj: string:= TT4fDb.Guard(Fx.P('proj.sqlite'));
    R:= Run(['index', '--project', AppDpr, '--db', Proj, '--library-db', Lib]);
    if R.ExitCode <> 0 then raise Exception.Create('FATAL: project index exit ' + IntToStr(R.ExitCode) + #10 + R.Both);  // dl:ok raise-bare-exception@313e -- REVIEWED 2026-12-09 DTEST4F: FATAL abort of the fixture, the message is the contract

    // the engine's range
    var Schema: TJSONObject:= JsonOf(Run(['schema', '--db', Lib, '--format', 'json']).Both);
    try
      var Engine: Integer:= 0;
      var HasKeys: Boolean:= False;
      var EngKeyReadMin: string:= '';
      if Schema <> nil then
      begin
        if Schema.GetValue('engine_schema_version') <> nil then Engine:= StrToIntDef(Schema.GetValue('engine_schema_version').Value, 0)
        else if Schema.GetValue('schema_version') <> nil then Engine:= StrToIntDef(Schema.GetValue('schema_version').Value, 0);
        HasKeys:= Schema.GetValue('engine_schema_read_min') <> nil;
        if HasKeys then EngKeyReadMin:= Schema.GetValue('engine_schema_read_min').Value;
      end;
      var Src: TMatch:= TRegEx.Match(TFile.ReadAllText(TDLPaths.Repo('src\storage\DRagLint.Storage.Schema.pas')), 'SCHEMA_READ_MIN\s*=\s*(\d+)\s*;');
      if not Src.Success then raise Exception.Create('FATAL: SCHEMA_READ_MIN not found in DRagLint.Storage.Schema.pas');  // dl:ok raise-bare-exception@fb0e -- REVIEWED 2026-12-09 DTEST4F: FATAL abort of the fixture, the message is the contract
      var ReadMin: Integer:= StrToInt(Src.Groups[1].Value);
      if HasKeys then FRec.Add('R0', StrToIntDef(EngKeyReadMin, -1) = ReadMin, 'the exe reports READ_MIN v' + EngKeyReadMin + ', the repo declares v' + IntToStr(ReadMin))
      else FSkip.Add('R0', 'engine_schema_read_min key absent: the runner prints no R0');
      if ReadMin > Engine then raise Exception.Create('FATAL: repo READ_MIN v' + IntToStr(ReadMin) + ' is above the exe''s schema v' + IntToStr(Engine));  // dl:ok raise-bare-exception@0c6a -- REVIEWED 2026-12-09 DTEST4F: FATAL abort of the fixture, the message is the contract

      // arm R: READ_MIN
      var LibR: string:= Fx.P('lib-r.sqlite');
      StampCopy(Lib, LibR, ReadMin);
      var ProjR: string:= Fx.P('proj-r.sqlite');
      StampCopy(Proj, ProjR, ReadMin);
      var R1Db: string:= TT4fDb.Guard(Fx.P('r1.sqlite'));
      R:= Run(['index', '--project', AppDpr, '--db', R1Db, '--library-db', LibR]);
      FRec.Add('R1', (R.ExitCode = 0) and Rx(R.Both, '\+ library-db') and not Rx(R.Both, 'library-db skipped') and NoAv(R.Both), 'index --library-db <lib@v' + IntToStr(ReadMin) + '> attaches it (exit ' + IntToStr(R.ExitCode) + ') ' + R.Both);
      var Q: TDLProcResult:= Run(['sql', '--query', 'SELECT COUNT(*) AS n FROM refs WHERE external_target LIKE ''%TLibThing.Run%''', '--db', R1Db, '--json']);
      var N: Integer:= -1;
      var Qj: TJSONObject:= JsonOf(Q.Both);
      try
        if (Qj <> nil) and (Qj.GetValue('rows') is TJSONArray) and (TJSONArray(Qj.GetValue('rows')).Count > 0) and
           (TJSONArray(Qj.GetValue('rows')).Items[0] is TJSONArray) and (TJSONArray(TJSONArray(Qj.GetValue('rows')).Items[0]).Count > 0) then
          N:= StrToIntDef(TJSONArray(TJSONArray(Qj.GetValue('rows')).Items[0]).Items[0].Value, -1);
      finally
        Qj.Free;
      end;
      FRec.Add('R2', N > 0, 'the call T.Run binds into the library (external_target rows=' + IntToStr(N) + ')');

      R:= Run(['lint-all', '--db', R1Db, '--library-db', LibR, '--rule', 'pp-unresolved-if', '--output', TPath.Combine(Fx.Work, 'lint-report.txt')]);
      FRec.Add('R3', ((R.ExitCode = 0) or (R.ExitCode = 1)) and NoAv(R.Both), 'lint-all --library-db <lib@v' + IntToStr(ReadMin) + '> pp-unresolved-if: exit ' + IntToStr(R.ExitCode) + ', no AV');

      R:= Run(['lint-tree', '--unit', AppU, '--db', ProjR]);
      FRec.Add('R4', (R.ExitCode <> 2) and not Rx(R.Both, 'older than this engine reads') and NoAv(R.Both), 'lint-tree --db <proj@v' + IntToStr(ReadMin) + '>: exit ' + IntToStr(R.ExitCode));

      R:= Run(['uses-recover', '--db', ProjR, '--hpp-dir', Fx.P('hpp'), '--library-db', LibR]);
      FRec.Add('R5', not Rx(R.Both, 'cannot read index') and NoAv(R.Both), 'uses-recover --db <proj@v' + IntToStr(ReadMin) + '>: exit ' + IntToStr(R.ExitCode) + ', reads it');

      R:= Run(['query', '--name', 'Go', '--db', ProjR]);
      FRec.Add('R6', (R.ExitCode = 0) and Rx(R.Both, 'AppU\.Go') and not Rx(R.Both, 'index schema v\d+ <') and NoAv(R.Both), 'query --db <proj@v' + IntToStr(ReadMin) + '> answers (exit ' + IntToStr(R.ExitCode) + ')');

      if HasKeys then
      begin
        var Sr: TJSONObject:= JsonOf(Run(['schema', '--db', LibR, '--format', 'json']).Both);
        try
          FRec.Add('R7', BoolKey(Sr, 'schema_readable') = 1, 'schema reports v' + IntToStr(ReadMin) + ' readable');
        finally
          Sr.Free;
        end;
      end
      else FSkip.Add('R7', 'SKIP R7 schema_readable key absent (pre-150 exe)');

      // arm U: READ_MIN - 1
      var Old: Integer:= ReadMin - 1;
      var LibU: string:= Fx.P('lib-u.sqlite');
      StampCopy(Lib, LibU, Old);
      var ProjU: string:= Fx.P('proj-u.sqlite');
      StampCopy(Proj, ProjU, Old);
      R:= Run(['index', '--project', AppDpr, '--db', TT4fDb.Guard(Fx.P('u1.sqlite')), '--library-db', LibU]);
      FRec.Add('U1', (R.ExitCode = 0) and Rx(R.Both, 'library-db skipped') and Rx(R.Both, 'older than this engine reads') and NoAv(R.Both), 'index --library-db <lib@v' + IntToStr(Old) + '> skips it with the named reason (exit ' + IntToStr(R.ExitCode) + ')');

      R:= Run(['query', '--name', 'Go', '--db', ProjU]);
      FRec.Add('U2', Rx(R.Both, 'index schema v' + IntToStr(Old) + ' <') and NoAv(R.Both), 'query --db <proj@v' + IntToStr(Old) + '> is refused by name (exit ' + IntToStr(R.ExitCode) + ')');

      R:= Run(['lint-tree', '--unit', AppU, '--db', ProjU]);
      FRec.Add('U3', (R.ExitCode = 2) and Rx(R.Both, 'older than this engine reads') and NoAv(R.Both), 'lint-tree --db <proj@v' + IntToStr(Old) + '>: exit ' + IntToStr(R.ExitCode) + ' + reason');

      R:= Run(['uses-recover', '--db', ProjU, '--hpp-dir', Fx.P('hpp')]);
      FRec.Add('U4', Rx(R.Both, 'older than this engine reads') and NoAv(R.Both), 'uses-recover --db <proj@v' + IntToStr(Old) + '>: refused with the reason (exit ' + IntToStr(R.ExitCode) + ')');  // dl:ok duplicate-code@c146 -- REVIEWED 2026-12-09 DTEST4F: ported check kept check-for-check identical to its runner; the U-row asserts repeat by design

      if HasKeys then
      begin
        var Su: TJSONObject:= JsonOf(Run(['schema', '--db', LibU, '--format', 'json']).Both);
        try
          FRec.Add('U5', BoolKey(Su, 'schema_readable') = 0, 'schema reports v' + IntToStr(Old) + ' unreadable');
        finally
          Su.Free;
        end;
      end
      else FSkip.Add('U5', 'SKIP U5 schema_readable key absent (pre-150 exe)');
    finally
      Schema.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs15SchemaReadCompatTest.TearDownFixture;
begin
  FSkip.Free;
  FRec.Free;
end;

procedure TDLT4fs15SchemaReadCompatTest.T1S15SchemaReadCompatCheck(const pId: string);
begin
  var Why: string:= '';
  if FSkip.TryGetValue(pId, Why) then
  begin
    Assert.Pass(Why);
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S15SchemaReadCompatCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLT4fs15SchemaReadCompatTest);

end.
