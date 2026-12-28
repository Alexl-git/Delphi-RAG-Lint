unit DLT.Ps2507.CastShutdown;

/// <summary>Twin of run_v1511_CAST_shutdown.ps1 (v1511 CAST B25): a narrow-param / redundant-cast PLAN run opens the control channel, so `shutdown --db &lt;its db&gt;` stops it with exit 1.</summary>
/// <remarks>Same checks as the runner, one test each (3): `narrow-param --all` and `lint --fix --fix-rule redundant-cast` run on a project, `shutdown --db` asks the engine that holds the index to stop, and the run ends with exit 1 inside the wait; RESULT counts the failures.
/// The runner took a private copy of a large index. The project is generated now; when a run is over before the request finds it, the project is made twice as large (HoldUntilSeen), so no check depends on the speed of the computer. Only the engine of the scratch index is stopped. Category ps2507.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_CAST_shutdown.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2507')]
  TDLPs2507CastShutdownTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs both verbs once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2507CastShutdownCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.Paths,
  DLT.Ps2507.Lab,
  DLT.UnderLoad;

const
  ID_NARROW = 'narrow-param';
  ID_CAST = 'redundant-cast';
  ID_RESULT = 'RESULT';
  NO_ENGINE_TEXT = 'no running drag-lint engine';
  FIRST_UNITS = 100;
  UNIT_ROUTINES = 40;
  RETRY_MS = 50;
  INDEX_MS = 1_200_000;
  SHUTDOWN_CALL_MS = 120000;
  STOP_WAIT_MS = 40000;
  EXIT_STOPPED = 1;

/// <summary>Writes and indexes a project in which every routine has a parameter that can be narrowed and a cast that does nothing.</summary>
/// <param name="pFx">Scratch folder of the test.</param>
/// <param name="pUnits">How many units.</param>
/// <param name="pDb">Its index.</param>
/// <returns>Its .dproj.</returns>
function PutCastProject(pFx: TC4Fx; pUnits: Integer; out pDb: string): string;
begin
  var Root: string:= pFx.P(Format('cast%d', [pUnits]));
  TDirectory.CreateDirectory(Root);
  PutLab(Root, 'uCastTypes.pas', ['unit uCastTypes;', '', 'interface', '', 'type', '  TCastBase = class(TObject)', '  public', '    procedure Touch;', '  end;', '',
    '  TCastItem = class(TCastBase)', '  public', '    procedure Own;', '  end;', '', 'implementation', '', 'procedure TCastBase.Touch;', 'begin', 'end;', '',
    'procedure TCastItem.Own;', 'begin', 'end;', '', 'end.']);
  var Heads: TArray<string>:= [];
  var Bodies: TArray<string>:= [];
  for var R: Integer:= 1 to UNIT_ROUTINES do
  begin
    var Head: string:= Format('procedure Show%d(pItem: TCastItem; pCount: Integer);', [R]);
    Heads:= Heads + [Head];
    Bodies:= Bodies + [Head, 'begin', '  if Integer(pCount) > 1 then pItem.Touch;', '  pItem.Touch;', 'end;', ''];
  end;
  var Units: TArray<string>:= ['uCastTypes'];
  for var I: Integer:= 1 to pUnits do
  begin
    var Name: string:= Format('uCast%.4d', [I]);
    Units:= Units + [Name];
    PutLab(Root, Name + '.pas', ['unit ' + Name + ';', '', 'interface', '', 'uses', '  uCastTypes;', '', string.Join(#13#10, Heads), '', 'implementation', '',
      string.Join(#13#10, Bodies) + 'end.']);
  end;
  Result:= PutLabProject(Root, 'CastLab', Units, []);
  pDb:= TPath.Combine(Root, 'cast.sqlite');
  TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Result, '--db', pDb, '--library-db', 'none', '--rule-cache-warm', 'off'], pFx.Work, INDEX_MS);
end;

/// <summary>The runner's Test-One: starts the verb, sends `shutdown --db` until an engine holds the index, then expects the run to end with exit 1.</summary>
/// <param name="pRec">Recorder; gets no line when the run was over first.</param>
/// <param name="pId">Check id (the runner's Name).</param>
/// <param name="pWork">Working directory of both processes.</param>
/// <param name="pDb">The scratch index.</param>
/// <param name="pArgs">The verb's argument list.</param>
/// <returns>False = the run was over before the request found it.</returns>
function StoppedWhileRunning(pRec: TC4Rec; const pId, pWork, pDb: string; const pArgs: array of string): Boolean;
begin
  Result:= False;
  var Eng: string:= TDLPaths.EngineExe;
  var P: TDLAsyncProcess:= TDLAsyncProcess.Start(Eng, pArgs, pWork);
  try
    var Said: string:= '';
    while not Result and P.Running do
    begin
      Said:= TDLProcess.Run(Eng, ['shutdown', '--db', pDb, '--wait', '30'], pWork, SHUTDOWN_CALL_MS).Both;
      Result:= not Said.Contains(NO_ENGINE_TEXT);
      if not Result then Sleep(RETRY_MS);
    end;
    if not Result then Exit;
    var Stopped: Boolean:= P.WaitFor(STOP_WAIT_MS);
    pRec.Add(pId, Stopped and (P.ExitCode = EXIT_STOPPED),
      'stopped=' + BoolToStr(Stopped, True) + ' exit=' + (if Stopped then IntToStr(P.ExitCode) else 'running') + '; shutdown said: ' + Said.Trim);
  finally
    P.Kill;
    P.Free;
  end;
end;

procedure TDLPs2507CastShutdownTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('ps2507cast');
  try
    for var Id: string in [ID_NARROW, ID_CAST] do
    begin
      var Verb: TArray<string>:= ['lint', '--fix', '--fix-rule', 'redundant-cast'];
      if Id = ID_NARROW then Verb:= ['narrow-param', '--all'];
      var Seen: Boolean:= HoldUntilSeen(FIRST_UNITS,
        function(pUnits: Integer): Boolean
        begin
          var Db: string;
          var Project: string:= PutCastProject(Fx, pUnits, Db);
          Result:= StoppedWhileRunning(FRec, Id, Fx.Work, Db, Verb + ['--db', Db, '--project', Project, '--library-db', 'none']);
        end);
      if not Seen then
        FRec.Add(Id, False, 'every run ended before the shutdown could reach it');
    end;
    var Failed: string;
    var Fails: Integer:= FRec.Failures(Failed);
    FRec.Add(ID_RESULT, Fails = 0, IntToStr(Fails) + ' FAIL ' + Failed);
  finally
    Fx.Free;
  end;
end;
procedure TDLPs2507CastShutdownTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2507CastShutdownTest.TPs2507CastShutdownCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2507CastShutdownCheck', [ID_NARROW, ID_CAST, ID_RESULT]);
  TDUnitX.RegisterTestFixture(TDLPs2507CastShutdownTest);

end.
