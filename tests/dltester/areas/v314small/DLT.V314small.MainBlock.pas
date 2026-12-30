unit DLT.V314small.MainBlock;

/// <summary>2.14 SMALL314. `drag-lint flow` takes the name of a program for its main block: what the program calls there,
/// CreateForm to OnCreate, Application.Run to Application.OnMessage. A call on an object of unknown class says how many
/// project routines have the name, also when they are methods.</summary>
/// <remarks>RED on the base: every row but the keep_ ones. Category v314small.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The verb flow on main blocks and on receivers of unknown class.</summary>
  [TestFixture]
  [Category('v314small')]
  TDLTV314smallMainBlockTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V314smallMainCheck(const pId: string);
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  DLT.Paths;

type
  { One start: a pattern the answer must have, and one it must not have; '' = no such check. }
  TStartCase = record
    Id: string;
    From: string;
    Must: string;
    MustNot: string;
  end;

const
  FIXTURE = 'tests\dltester\areas\v314small\fixture\main';
  RUN_TIME = 'only known at run time';
  L = 'uLate.TCaller.';

  CASES: array[0..17] of TStartCase = (
    (Id: 'main_head'; From: 'DemoMain'; Must: '(?m)^DemoMain  DemoMain\.dpr:21'; MustNot: 'no body found'),
    (Id: 'main_create'; From: 'DemoMain'; Must: '(?m)^  call    uWork\.TWorker\.Create '; MustNot: ''),
    (Id: 'main_call'; From: 'DemoMain'; Must: '(?m)^  call    uWork\.TWorker\.Start '; MustNot: 'TWorker\.Rest'),
    (Id: 'main_condition'; From: 'DemoMain'; Must: '(?m)^  call    DemoMain\.Helper .*if ParamCount > 0'; MustNot: 'NeverCalled'),
    (Id: 'main_run'; From: 'DemoMain'; Must: 'Run / Application\.OnMessage -> uWork\.TWorker\.SeeMessage .*  medium'; MustNot: ''),
    (Id: 'main_form'; From: 'DemoMain'; Must: 'uFirst\.TfrmFirst\.FormCreate '; MustNot: ''),
    (Id: 'main_property'; From: 'DemoMain'; Must: 'writes Level -> uWork\.TWorker\.SetLevel '; MustNot: ''),
    (Id: 'main_dead'; From: 'DemoMain'; Must: 'TWorker\.Start '; MustNot: 'Skipped'),
    (Id: 'main_other'; From: 'NoLoop'; Must: '(?m)^  call    uWork\.StartWork '; MustNot: 'SeeMessage|TWorker'),
    (Id: 'main_any_case'; From: 'noloop'; Must: '(?m)^  call    uWork\.StartWork '; MustNot: ''),
    (Id: 'keep_unit'; From: 'uWork'; Must: 'routine not found: uWork'; MustNot: '->'),
    (Id: 'late_count'; From: L + 'AskAny'; Must: 'OutsideThings\[AIndex\]\.Refill .*the class of OutsideThings\[AIndex\] is ' + RUN_TIME +
      '; 2 project routine\(s\) have this name'; MustNot: 'library'),
    (Id: 'keep_outside'; From: L + 'AskOutside'; Must: 'library Unheard'; MustNot: RUN_TIME),
    (Id: 'keep_known'; From: L + 'AskKnown'; Must: '(?m)^  call    uLate\.TTank\.Refill '; MustNot: RUN_TIME),
    (Id: 'keep_class'; From: L + 'MakeOutside'; Must: 'library Create'; MustNot: RUN_TIME),
    (Id: 'keep_qualified'; From: L + 'MakeQualified'; Must: 'library Create'; MustNot: RUN_TIME),
    (Id: 'keep_unit_name'; From: L + 'AskUnit'; Must: 'library Refill'; MustNot: RUN_TIME),
    (Id: 'keep_typed'; From: L + 'ClearList'; Must: 'library Clear'; MustNot: RUN_TIME));

procedure TDLTV314smallMainBlockTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v314small');
  try
    TDirectory.CreateDirectory(Fx.P('src'));
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do TFile.Copy(F, Fx.P('src\' + ExtractFileName(F)));
    var Db: string:= Fx.P('main.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--library-db', 'none']);
    FRec.Add('keep_index', R.Code = 0, R.Out);
    for var C: TStartCase in CASES do
    begin
      R:= Fx.Run(['flow', '--from', C.From, '--depth', '1', '--db', Db]);
      FRec.Add(C.Id, C4Rx(R.Out, C.Must) and ((C.MustNot = '') or not C4Rx(R.Out, C.MustNot)), R.Out);
    end;
    R:= Fx.Run(['call-path', '--from', 'DemoMain', '--to', 'uWork.TWorker.SeeMessage', '--run-time', '--db', Db]);
    FRec.Add('path_from_main', C4Rx(R.Out, 'DemoMain -> uWork\.TWorker\.SeeMessage'), R.Out);
    { the rules and the way without run-time links keep to routines }
    R:= Fx.Run(['call-path', '--from', 'DemoMain', '--to', 'uWork.TWorker.SeeMessage', '--db', Db]);
    FRec.Add('keep_path_without', not C4Rx(R.Out, 'DemoMain -> uWork\.TWorker\.SeeMessage'), R.Out);
    { a program that changed since it was indexed is said to be so }
    var Changed: string:= Fx.P('src\NoLoop.dpr');
    TFile.WriteAllText(Changed, sLineBreak + sLineBreak + TFile.ReadAllText(Changed));
    R:= Fx.Run(['flow', '--from', 'NoLoop', '--depth', '1', '--db', Db]);
    FRec.Add('main_changed', C4Rx(R.Out, 'the file changed since the last index run'), R.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV314smallMainBlockTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV314smallMainBlockTest.V314smallMainCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['keep_index', 'path_from_main', 'keep_path_without', 'main_changed'];
  for var C: TStartCase in CASES do Result:= Result + [C.Id];
end;

initialization
  TC4Registry.Add('V314smallMainCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV314smallMainBlockTest);

end.
