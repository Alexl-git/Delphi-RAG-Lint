unit DLT.T4gs1.ReconcileAppliedOutcome;

/// <summary>Twin of run_reconcile_applied_outcome.ps1: reconcile-project --json reports the OUTCOME of --apply (applied true / false, backups, edited, the narrowed missing set under --only) and the text path says "nothing to write" instead of claiming units were added.</summary>
/// <remarks>Same 14 checks as the runner (one test per Check line; positive controls 2a / 4a / 5a stay beside the false-assertions they guard). The fixture is tests\fixtures\reconcile copied into one scratch folder per phase (the runner's FreshCopy); the lane engine runs without --db. The engine is SPAWNED (DLT.T3s1.Common). Category t4gs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_reconcile_applied_outcome.ps1 twin.</summary>
  [TestFixture]
  [Category('t4gs1')]
  TDLT4gs1ReconcileAppliedOutcomeTest = class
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
    procedure T1ReconcileAppliedOutcomeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4gs1.Common;

/// <summary>Runs reconcile-project on the copy's App.dpr with extra arguments and parses stdout as one JSON value (caller frees; nil when it does not parse).</summary>
function ReconcileJson(pFx: TC4Fx; const pSub: string; const pExtra: array of string): TJSONValue;
begin
  var A: TArray<string>:= ['reconcile-project', pFx.P(pSub + '\App.dpr')];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= TT4g.AsJson(TT3.Go(pFx, A).StdOut);
end;

procedure TDLT4gs1ReconcileAppliedOutcomeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4gs1recapp');
  try
    Fx.CopyFixture('tests\fixtures\reconcile', 'w1');
    var Dry: TJSONValue:= ReconcileJson(Fx, 'w1', ['--json']);
    var App: TJSONValue:= nil;
    var Again: TJSONValue:= nil;
    try
      FRec.Add('1a baseline: dry run parses and lists three MISSING units', (Dry <> nil) and (TT4g.CountOf(Dry, 'missing') = 3),  // dl:ok magic-literal@4c8e -- REVIEWED 2026-12-06 DTEST4G: expected count, fixture line number or field index copied from the runner check
        'got missing=' + IntToStr(TT4g.CountOf(Dry, 'missing')));
      FRec.Add('1b dry run: applied is present and false', TT4g.HasKey(Dry, 'applied') and TT4g.IsBool(Dry, 'applied', False));
      App:= ReconcileJson(Fx, 'w1', ['--apply', '--json']);
      FRec.Add('2a apply that writes: applied is true', (App <> nil) and TT4g.IsBool(App, 'applied', True), 'positive control for every false-assertion below');
      FRec.Add('2b apply: two backups and two edited files', (App <> nil) and (TT4g.CountOf(App, 'backups') = 2) and (TT4g.CountOf(App, 'edited') = 2),
        Format('backups=%d edited=%d', [TT4g.CountOf(App, 'backups'), TT4g.CountOf(App, 'edited')]));
      FRec.Add('2c dry run omits backups/edited; apply carries them',
        not TT4g.HasKey(Dry, 'backups') and not TT4g.HasKey(Dry, 'edited') and TT4g.HasKey(App, 'backups') and TT4g.HasKey(App, 'edited'));
      var Baks: TArray<string>:= TT4g.PathList(App, 'backups');
      var AllExist: Boolean:= True;
      for var B: string in Baks do
        if not TFile.Exists(B) then
          AllExist:= False;
      FRec.Add('2d apply: every reported backup path exists on disk', AllExist and (Length(Baks) > 0), 'reported: ' + string.Join(' | ', Baks));
      Again:= ReconcileJson(Fx, 'w1', ['--apply', '--json']);
      FRec.Add('3a second apply: MISSING is now empty (the fixture really was reconciled)', (Again <> nil) and (TT4g.CountOf(Again, 'missing') = 0),
        'got missing=' + IntToStr(TT4g.CountOf(Again, 'missing')));
      FRec.Add('3b second apply: applied is FALSE -- nothing was written', (Again <> nil) and TT4g.IsBool(Again, 'applied', False));
      FRec.Add('3c second apply: no backups and no edits reported', (Again <> nil) and (TT4g.CountOf(Again, 'backups') = 0) and (TT4g.CountOf(Again, 'edited') = 0),
        Format('backups=%d edited=%d', [TT4g.CountOf(Again, 'backups'), TT4g.CountOf(Again, 'edited')]));
    finally
      Again.Free;
      App.Free;
      Dry.Free;
    end;
    Fx.CopyFixture('tests\fixtures\reconcile', 'w2');
    var Only: TJSONValue:= ReconcileJson(Fx, 'w2', ['--only', 'uHelper', '--apply', '--json']);
    var Left: TJSONValue:= nil;
    try
      FRec.Add('4a --only --apply: applied is true and files were edited', (Only <> nil) and TT4g.IsBool(Only, 'applied', True) and (TT4g.CountOf(Only, 'edited') > 0),
        Format('positive control for 4c; edited=%d', [TT4g.CountOf(Only, 'edited')]));
      FRec.Add('4b --only --apply: the document reports the NARROWED missing set', (Only <> nil) and (TT4g.CountOf(Only, 'missing') = 1),
        'got missing=' + IntToStr(TT4g.CountOf(Only, 'missing')));
      Left:= ReconcileJson(Fx, 'w2', ['--json']);
      FRec.Add('4c after a partial apply: the two unselected units are still MISSING', (Left <> nil) and (TT4g.CountOf(Left, 'missing') = 2) and TT4g.IsBool(Left, 'applied', False),
        'missing=' + IntToStr(TT4g.CountOf(Left, 'missing')));
    finally
      Left.Free;
      Only.Free;
    end;
    Fx.CopyFixture('tests\fixtures\reconcile', 'w3');
    var Dpr: string:= Fx.P('w3\App.dpr');
    var TxtApply: string:= TT3.Go(Fx, ['reconcile-project', Dpr, '--apply']).Both;
    FRec.Add('5a text apply that writes: names the files it updated', TT4g.Rx(TxtApply, 'Applied: updated .*App\.dpr') and TT4g.Rx(TxtApply, 'Backup:\s+.*App\.dpr\.bak'),
      'positive control for 5b; got: ' + TxtApply);
    var TxtNoop: string:= TT3.Go(Fx, ['reconcile-project', Dpr, '--apply']).Both;
    FRec.Add('5b text no-op apply: says nothing was written, not "units added"', TT4g.Rx(TxtNoop, 'nothing to write') and not TT4g.Rx(TxtNoop, 'Applied: updated'),
      'got: ' + TxtNoop);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4gs1ReconcileAppliedOutcomeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4gs1ReconcileAppliedOutcomeTest.T1ReconcileAppliedOutcomeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ReconcileAppliedOutcomeCheck', ['1a baseline: dry run parses and lists three MISSING units',
    '1b dry run: applied is present and false',
    '2a apply that writes: applied is true',
    '2b apply: two backups and two edited files',
    '2c dry run omits backups/edited; apply carries them',
    '2d apply: every reported backup path exists on disk',
    '3a second apply: MISSING is now empty (the fixture really was reconciled)',
    '3b second apply: applied is FALSE -- nothing was written',
    '3c second apply: no backups and no edits reported',
    '4a --only --apply: applied is true and files were edited',
    '4b --only --apply: the document reports the NARROWED missing set',
    '4c after a partial apply: the two unselected units are still MISSING',
    '5a text apply that writes: names the files it updated',
    '5b text no-op apply: says nothing was written, not "units added"']);
  TDUnitX.RegisterTestFixture(TDLT4gs1ReconcileAppliedOutcomeTest);

end.
