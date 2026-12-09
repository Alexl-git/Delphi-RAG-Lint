unit DLT.T4fs8.InfoIndexNewerThanEngine;

/// <summary>Twin of run_info_index_newer_than_engine.ps1: `info --json` reports an index stamped NEWER than the engine (resolver or extractor axis) as verdict index-newer with a "newer engine" remedy (never --resolve-only, never a re-parse), while an OLDER stamp keeps its owed verdicts (resolve-owed / reparse-owed) and an untouched index is current.</summary>
/// <remarks>All 9 checks of the runner plus its final verdict line. The stamps are planted with the engine's own sqlite3.dll (TS8Sql) into a scratch project DB under a TC4Fx folder; the runner's python-free DlSqlite path is mirrored one to one. No real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_info_index_newer_than_engine.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8InfoIndexNewerThanEngineTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1InfoNewerCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  UnitA = 'unit uA;'#10'interface'#10'procedure Go;'#10'implementation'#10'procedure Go;'#10'begin'#10'end;'#10'end.'#10;
  ProgApp = 'program App;'#10'uses'#10'  uA in ''uA.pas'';'#10'begin'#10'end.'#10;

function IndexRow(pFx: TC4Fx; const pDb: string): TJSONObject;
begin
  Result:= nil;
  var R: TDLProcResult:= TT3.Go(pFx, ['info', '--json', '--db', pDb]);
  var I: Integer:= R.StdOut.IndexOf('{');
  if I < 0 then Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Substring(I));
  try
    if J is TJSONObject then
    begin
      var A: TJSONArray:= TJSONObject(J).GetValue('indexes') as TJSONArray;
      if (A <> nil) and (A.Count > 0) and (A.Items[0] is TJSONObject) then Result:= TJSONObject(A.Items[0].Clone);
    end;
  finally
    J.Free;
  end;
end;

function Str(pO: TJSONObject; const pKey: string): string;
begin
  Result:= if pO = nil then '' else pO.GetValue<string>(pKey, '');
end;

function Flag(pO: TJSONObject; const pKey: string; pWant: Boolean): Boolean;
begin
  Result:= False;
  if pO = nil then Exit;
  var V: TJSONValue:= pO.GetValue(pKey);
  Result:= (V is TJSONBool) and (TJSONBool(V).AsBoolean = pWant);
end;

procedure TDLT4fs8InfoIndexNewerThanEngineTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1InfoNewerCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-infonewer');
  try
    S8WriteAscii(Fx.P('uA.pas'), UnitA);
    S8WriteAscii(Fx.P('App.dpr'), ProgApp);
    var Db: string:= TT4fDb.Guard(Fx.P('_D-RAG\App.sqlite'));
    TDirectory.CreateDirectory(Fx.P('_D-RAG'));
    var Reindex: TProc:= procedure
      begin
        TT3.Go(Fx, ['index', '--project', Fx.P('App.dpr'), '--db', Db]);
      end;
    var Plant: TProc<string, string>:= procedure(pKey, pValue: string)
      begin
        TS8Sql.Exec(Db, 'UPDATE schema_meta SET value=''' + pValue + ''' WHERE key=''' + pKey + '''');  // dl:ok sql-injection-concat@9319 -- REVIEWED 2026-12-09 DTEST4F: a test helper writing the runner's own fixed key / version stamps into a scratch DB it just built (the runner does the same with DlSqlite); no external input
        var V: TDLProcResult:= TT3.Go(Fx, ['sql', '--query', 'SELECT value FROM schema_meta WHERE key=''' + pKey + '''', '--db', Db, '--json']);  // dl:ok sql-injection-concat@8117 -- REVIEWED 2026-12-09 DTEST4F: read-only sql verb over the scratch DB with the runner's own fixed key; no external input
        if not V.StdOut.Contains(pValue) then raise EArgumentException.Create('FIXTURE: planting ' + pKey + '=' + pValue + ' did not take');
      end;

    Reindex();
    var Ok: TJSONObject:= IndexRow(Fx, Db);
    try
      FRec.Add('CONTROL: an untouched index is current', Str(Ok, 'verdict') = 'current', 'got ''' + Str(Ok, 'verdict') + '''');
      var Rfp: string:= Str(Ok, 'resolver_fingerprint');
      var Ifp: string:= Str(Ok, 'indexer_fingerprint');
      if not TRegEx.IsMatch(Rfp, '^r=[^;]+;') or not TRegEx.IsMatch(Ifp, '^v=[^;]+;') then
        raise EArgumentException.Create('FIXTURE: unexpected stamps rfp=''' + Rfp + ''' ifp=''' + Ifp + '''');

      // resolver axis: NEWER
      Plant('resolver_fingerprint', TRegEx.Replace(Rfp, '^r=[^;]+;', 'r=99.0.0-alpha;'));
      var R: TJSONObject:= IndexRow(Fx, Db);
      try
        FRec.Add('resolver NEWER than the engine -> verdict index-newer (not resolve-owed)', Str(R, 'verdict') = 'index-newer',
          'got ''' + Str(R, 'verdict') + ''' remedy=''' + Str(R, 'remedy') + '''');
        FRec.Add('resolver NEWER: resolver_newer=true, resolver_stale=false', Flag(R, 'resolver_newer', True) and Flag(R, 'resolver_stale', False));
        FRec.Add('resolver NEWER: the remedy says to use a newer engine and never advises --resolve-only',
          S8Match(Str(R, 'remedy'), 'newer engine') and not S8Match(Str(R, 'remedy'), 'resolve-only'), 'remedy=''' + Str(R, 'remedy') + '''');
      finally
        R.Free;
      end;

      // resolver axis: OLDER (positive control)
      Plant('resolver_fingerprint', TRegEx.Replace(Rfp, '^r=[^;]+;', 'r=0.0.1-alpha;'));
      R:= IndexRow(Fx, Db);
      try
        FRec.Add('CONTROL: resolver OLDER than the engine is still resolve-owed',
          (Str(R, 'verdict') = 'resolve-owed') and Flag(R, 'resolver_stale', True) and S8Match(Str(R, 'remedy'), 'resolve-only'),
          'got ''' + Str(R, 'verdict') + ''' remedy=''' + Str(R, 'remedy') + '''');
      finally
        R.Free;
      end;

      // extractor axis: NEWER
      Reindex();
      Plant('indexer_fingerprint', TRegEx.Replace(Ifp, '^v=[^;]+;', 'v=99.0.0-alpha;'));
      var X: TJSONObject:= IndexRow(Fx, Db);
      try
        FRec.Add('extractor NEWER than the engine -> verdict index-newer (not reparse-owed)', Str(X, 'verdict') = 'index-newer',
          'got ''' + Str(X, 'verdict') + ''' remedy=''' + Str(X, 'remedy') + '''');
        FRec.Add('extractor NEWER: indexer_newer=true, indexer_stale=false', Flag(X, 'indexer_newer', True) and Flag(X, 'indexer_stale', False));
        FRec.Add('extractor NEWER: the remedy says to use a newer engine and does not advise a re-parse',
          S8Match(Str(X, 'remedy'), 'newer engine') and not S8Match(Str(X, 'remedy'), 're-parse: hours'), 'remedy=''' + Str(X, 'remedy') + '''');
      finally
        X.Free;
      end;

      // extractor axis: OLDER (positive control)
      Plant('indexer_fingerprint', TRegEx.Replace(Ifp, '^v=[^;]+;', 'v=0.0.1-alpha;'));
      X:= IndexRow(Fx, Db);
      try
        FRec.Add('CONTROL: extractor OLDER than the engine is still reparse-owed', (Str(X, 'verdict') = 'reparse-owed') and Flag(X, 'indexer_stale', True),
          'got ''' + Str(X, 'verdict') + '''');
      finally
        X.Free;
      end;
    finally
      Ok.Free;
    end;
    FRec.Finish('run_info_index_newer_than_engine');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8InfoIndexNewerThanEngineTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8InfoIndexNewerThanEngineTest.T1InfoNewerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InfoNewerCheck', ['CONTROL: an untouched index is current', 'resolver NEWER than the engine -> verdict index-newer (not resolve-owed)',
    'resolver NEWER: resolver_newer=true, resolver_stale=false', 'resolver NEWER: the remedy says to use a newer engine and never advises --resolve-only',
    'CONTROL: resolver OLDER than the engine is still resolve-owed', 'extractor NEWER than the engine -> verdict index-newer (not reparse-owed)',
    'extractor NEWER: indexer_newer=true, indexer_stale=false', 'extractor NEWER: the remedy says to use a newer engine and does not advise a re-parse',
    'CONTROL: extractor OLDER than the engine is still reparse-owed', 'run_info_index_newer_than_engine']);
  TDUnitX.RegisterTestFixture(TDLT4fs8InfoIndexNewerThanEngineTest);

end.
