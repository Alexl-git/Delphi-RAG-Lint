unit DLT.T4fs8.MigrateDbsKeepsUnmodelledKeys;

/// <summary>Twin of run_migrate_dbs_keeps_unmodelled_keys.ps1: `migrate-dbs --config &lt;manifest&gt; --apply` moves each section's DB into its project's _D-RAG folder and rewrites the manifest changing ONLY that (the section's "db" key goes): the keys the parser does not model ("_comment", "scan", settings.futureKnob, the section's "_note") survive and no defaulted key (docs, settings.defaultPlatform, sqlOnlyMS) is added, settings.maxJobs keeps its value.</summary>
/// <remarks>All 10 checks of the runner. A private manifest in a scratch folder (never the real one); the DB to migrate is built with `index --project` into an "elsewhere" folder; the manifest is read back with System.JSON. Every call is a spawned engine. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_migrate_dbs_keeps_unmodelled_keys.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8MigrateDbsKeepsUnmodelledKeysTest = class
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
    procedure T1MigrateKeepsKeysCheck(const pId: string);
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
  FutureKnobValue = 7;

function HasKey(pObj: TJSONValue; const pKey: string): Boolean;
begin
  Result:= (pObj is TJSONObject) and (TJSONObject(pObj).GetValue(pKey) <> nil);
end;

function IntOf(pObj: TJSONValue; const pKey: string): Integer;
begin
  Result:= if pObj is TJSONObject then TJSONObject(pObj).GetValue<Integer>(pKey, -1) else -1;
end;

procedure TDLT4fs8MigrateDbsKeepsUnmodelledKeysTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1MigrateKeepsKeysCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-migrate');
  try
    var Work: string:= Fx.Work;
    TDirectory.CreateDirectory(TPath.Combine(Work, 'proj'));
    TDirectory.CreateDirectory(TPath.Combine(Work, 'elsewhere'));
    S8WriteAscii(TPath.Combine(Work, 'proj\App.dpr'), 'program App;'#10'begin'#10'end.'#10);
    var OldDb: string:= TT4fDb.Guard(TPath.Combine(Work, 'elsewhere\App.sqlite'));
    var NewDb: string:= TT4fDb.Guard(TPath.Combine(Work, 'proj\_D-RAG\App.sqlite'));
    var P: TDLProcResult:= TT3.Go(Fx, ['index', '--project', TPath.Combine(Work, 'proj\App.dpr'), '--db', OldDb]);
    FRec.Add('fixture: the DB to migrate was built', (P.ExitCode = 0) and TFile.Exists(OldDb), 'exit=' + IntToStr(P.ExitCode));

    var Esc: string:= Work.Replace('\', '\\');
    var Cfg: string:= TPath.Combine(Work, 'm.json');
    S8WriteAscii(Cfg, '{"_comment":"keep me","settings":{"maxJobs":2,"futureKnob":7},"indexes":{"sections":[{"name":"App","include":["' + Esc +
      '\\proj\\App.dpr"],"db":"' + Esc + '\\elsewhere\\App.sqlite","_note":"mine"}]},"scan":{"x":1}}');  // dl:ok hardcoded-absolute-path@ce0c -- REVIEWED 2026-12-09 DTEST4F: JSON-escaped path FRAGMENTS of the manifest text the runner writes; the full path is the scratch folder joined at run time

    var Mig: TDLProcResult:= TT3.Go(Fx, ['migrate-dbs', '--config', Cfg, '--apply']);
    var MigOut: string:= TRegEx.Replace(Mig.StdOut.Trim, '\s+', ' ');
    var Text: string:= TFile.ReadAllText(Cfg);
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Text);
    try
      var Sec: TJSONObject:= nil;
      var Count: Integer:= 0;
      var Secs: TJSONArray:= nil;
      if (J is TJSONObject) and (TJSONObject(J).GetValue('indexes') is TJSONObject) then
        Secs:= TJSONObject(TJSONObject(J).GetValue('indexes')).GetValue('sections') as TJSONArray;
      if Secs <> nil then
        for var I: Integer:= 0 to Secs.Count - 1 do
          if (Secs.Items[I] is TJSONObject) and (TJSONObject(Secs.Items[I]).GetValue<string>('name', '') = 'App') then
          begin
            Sec:= TJSONObject(Secs.Items[I]);
            Inc(Count);
          end;
      var Flat: string:= TRegEx.Replace(Text, '\s+', ' ');
      var Settings: TJSONValue:= if J is TJSONObject then TJSONObject(J).GetValue('settings') else nil;

      FRec.Add('P: migrate-dbs --apply exit 0', Mig.ExitCode = 0, 'exit=' + IntToStr(Mig.ExitCode) + ' out=''' + MigOut + '''');
      FRec.Add('P: the DB moved to the project''s _D-RAG folder', TFile.Exists(NewDb) and not TFile.Exists(OldDb));
      FRec.Add('P: the section''s "db" key is gone (the migrated path DID change)', (Count = 1) and not HasKey(Sec, 'db'), Flat);

      FRec.Add('K: "_comment" survives', (J is TJSONObject) and (TJSONObject(J).GetValue<string>('_comment', '') = 'keep me'));
      FRec.Add('K: "scan" survives', (J is TJSONObject) and (IntOf(TJSONObject(J).GetValue('scan'), 'x') = 1));
      FRec.Add('K: settings.futureKnob survives', IntOf(Settings, 'futureKnob') = FutureKnobValue);
      FRec.Add('K: section "_note" survives', (Count = 1) and (Sec.GetValue<string>('_note', '') = 'mine'));

      FRec.Add('N: settings.maxJobs keeps its value', IntOf(Settings, 'maxJobs') = 2);
      FRec.Add('N: no defaulted key is added', not HasKey(J, 'docs') and not HasKey(Settings, 'defaultPlatform') and (Count = 1) and not HasKey(Sec, 'sqlOnlyMS'), Flat);
    finally
      J.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8MigrateDbsKeepsUnmodelledKeysTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8MigrateDbsKeepsUnmodelledKeysTest.T1MigrateKeepsKeysCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MigrateKeepsKeysCheck', ['fixture: the DB to migrate was built', 'P: migrate-dbs --apply exit 0', 'P: the DB moved to the project''s _D-RAG folder',
    'P: the section''s "db" key is gone (the migrated path DID change)', 'K: "_comment" survives', 'K: "scan" survives', 'K: settings.futureKnob survives',
    'K: section "_note" survives', 'N: settings.maxJobs keeps its value', 'N: no defaulted key is added']);
  TDUnitX.RegisterTestFixture(TDLT4fs8MigrateDbsKeepsUnmodelledKeysTest);

end.
