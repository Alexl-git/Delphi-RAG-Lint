unit DLT.T210c212.UiThreadTyped;

/// <summary>Twin of tests\lint-project\ui-thread-typed\run_ui_thread_typed.ps1: ui-access-in-thread-typed fires on exactly the TRIGGER-UIT lines (a reference reached from thread code whose receiver descends from a UI root) and no CONTROL-UIT line; a call hop prints the path and the witness; a library without the classes leaves only the Application and Screen globals; a project TControl / TTask is not the VCL one; a never-constructed thread class is a labelled hint; the rule is ON by default, --disable / --enable switch it; lint of one file answers that file only; a DB without ref_types answers nothing.</summary>
/// <remarks>Same 15 checks as the runner (one test per Check line). Fixtures src\, lib\ and own\ of tests\lint-project\ui-thread-typed are copied into a scratch folder and indexed into three DBs. The runner's DlSqlite DROP TABLE is a FireDAC statement on a DB copy (TT5.Exec). Category t210c212.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ui_thread_typed.ps1 twin.</summary>
  [TestFixture]
  [Category('t210c212')]
  TDLT210c212UiThreadTypedTest = class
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
    procedure T1UiThreadTypedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common,
  DLT.T210c212.Common;

const
  RULE = 'ui-access-in-thread-typed';
  C_01 = 'ui-access-in-thread-typed fires on exactly the TRIGGER-UIT lines';
  C_02 = 'the fixture has triggers and controls';
  C_03 = 'a call hop prints the whole path and the witness';
  C_04 = 'a hop into another unit names the witness file';
  C_05 = 'a direct finding names the type and the root';
  C_06 = 'no ancestry in the library: only the Application and Screen globals answer';
  C_07 = 'a project TControl and TTask are not the VCL ones';
  C_08 = 'a never-constructed thread class: labelled and a hint';
  C_09 = 'a constructed thread class: a warning, no label';
  C_10 = 'a plain lint-all: the rule ships ON';
  C_11 = '--disable switches it off';
  C_12 = '--enable switches it on';
  C_13 = 'lint <file> --rule answers that file only';
  C_14 = 'the control DB really has no ref_types';
  C_15 = 'no ref_types table (an index older than 1.44): the rule answers nothing';
  MIN_MARKERS = 15;

/// <summary>Marker keys "file:line" of a prefix (the runner's MarkerLines pattern).</summary>
function Markers(const pDir, pPrefix: string): TArray<string>;
begin
  Result:= TT212.Marks(pDir, '// ' + pPrefix + '(-[A-Z0-9-]+)?\s*$');
end;

/// <summary>The rule's findings of a lint-all over the DBs with extra switches.</summary>
function Finds(pFx: TC4Fx; const pDbs: array of string; const pExtra: array of string): TArray<TTwinFind>;
begin
  var A: TArray<string>:= ['lint-all'];
  for var D: string in pDbs do
    A:= A + ['--db', D];
  for var S: string in pExtra do
    A:= A + [S];
  Result:= TT212.OfRule(TT3.Finds(pFx, A), RULE);
end;

procedure TDLT210c212UiThreadTypedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t210c212uit');
  try
    for var D: string in ['src', 'lib', 'own'] do
      TT5.Stage(Fx, 'tests\lint-project\ui-thread-typed\' + D, D);
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('tt.sqlite');
    var Lib: string:= Fx.P('lib.sqlite');
    var Own: string:= Fx.P('own.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib]);
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    TT3.Go(Fx, ['index', Fx.P('own'), '--db', Own]);

    var Found: TArray<TTwinFind>:= Finds(Fx, [Db, Lib], ['--rule', RULE]);
    var Got: TArray<string>:= TT212.Keys(Found, RULE, '');
    var Want: TArray<string>:= Markers(Src, 'TRIGGER-UIT');
    FRec.Add(C_01, TT212.J(Got) = TT212.J(Want), 'got [' + TT212.J(Got) + '] want [' + TT212.J(Want) + ']');
    FRec.Add(C_02, (Length(Want) >= MIN_MARKERS) and (Length(Markers(Src, 'CONTROL-UIT')) >= MIN_MARKERS), IntToStr(Length(Want)) + ' trigger(s)');

    var HopTwo: TArray<TTwinFind>:= TT212.AtKey(Found, Markers(Src, 'TRIGGER-UIT-HOP-2')[0]);
    var HopTwoMsg: string:= (if Length(HopTwo) > 0 then HopTwo[0].Msg else '');
    FRec.Add(C_03, (Length(HopTwo) = 1) and C4Rx(HopTwoMsg, 'TTtWorker\.Execute -> TTtWorker\.Relay -> TTtForm\.TouchUi') and C4Rx(HopTwoMsg, 'Label1\.Caption'), HopTwoMsg);
    var HopFile: TArray<TTwinFind>:= TT212.AtKey(Found, Markers(Src, 'TRIGGER-UIT-HOP-1')[0]);
    var HopFileMsg: string:= (if Length(HopFile) > 0 then HopFile[0].Msg else '');
    FRec.Add(C_04, (Length(HopFile) = 1) and C4Rx(HopFileMsg, 'uTtForm\.pas:\d+'), HopFileMsg);
    var Direct: TArray<TTwinFind>:= TT212.AtKey(Found, Markers(Src, 'TRIGGER-UIT-CAST')[0]);
    var DirectMsg: string:= (if Length(Direct) > 0 then Direct[0].Msg else '');
    FRec.Add(C_05, (Length(Direct) = 1) and C4Rx(DirectMsg, 'TLabel') and C4Rx(DirectMsg, 'TControl'), DirectMsg);

    // A library that declares none of the classes (the own DB), so a real one is never resolved instead.
    var NoLib: TArray<string>:= TT212.Keys(Finds(Fx, [Db, Own], ['--rule', RULE]), RULE, '');
    var Names: TList<string>:= TList<string>.Create;
    try
      Names.AddRange(Markers(Src, 'TRIGGER-UIT-APPLICATION'));
      Names.AddRange(Markers(Src, 'TRIGGER-UIT-SCREEN'));
      Names.Sort;
      FRec.Add(C_06, TT212.J(NoLib) = TT212.J(Names.ToArray), 'got [' + TT212.J(NoLib) + '] want [' + TT212.J(Names.ToArray) + ']');
    finally
      Names.Free;
    end;

    var OwnHits: TArray<TTwinFind>:= Finds(Fx, [Own, Lib], ['--rule', RULE]);
    FRec.Add(C_07, Length(OwnHits) = 0, TT212.J(TT212.Keys(OwnHits, RULE, '')));

    // Reachability: a thread class nothing constructs is labelled and down-ranked; the constructed one is the control.
    var Unbuilt: TArray<TTwinFind>:= TT212.AtKey(Found, Markers(Src, 'TRIGGER-UIT-UNBUILT')[0]);
    var UnMsg: string:= (if Length(Unbuilt) > 0 then Unbuilt[0].Msg else '');
    var UnSev: string:= (if Length(Unbuilt) > 0 then Unbuilt[0].Severity else '');
    FRec.Add(C_08, (Length(Unbuilt) = 1) and C4Rx(UnMsg, '\(class never constructed\)$') and SameText(UnSev, 'hint'), UnSev + ': ' + UnMsg);
    var Built: TArray<TTwinFind>:= TT212.AtKey(Found, Markers(Src, 'TRIGGER-UIT-BUILT')[0]);
    var BuiltMsg: string:= (if Length(Built) > 0 then Built[0].Msg else '');
    var BuiltSev: string:= (if Length(Built) > 0 then Built[0].Severity else '');
    FRec.Add(C_09, (Length(Built) = 1) and not C4Rx(BuiltMsg, 'never constructed') and SameText(BuiltSev, 'warning'), BuiltSev + ': ' + BuiltMsg);

    var Plain: TArray<TTwinFind>:= Finds(Fx, [Db, Lib], []);
    FRec.Add(C_10, Length(Plain) = Length(Want), IntToStr(Length(Plain)) + ' of ' + IntToStr(Length(Want)));
    var Disabled: TArray<TTwinFind>:= Finds(Fx, [Db, Lib], ['--disable', RULE]);
    FRec.Add(C_11, Length(Disabled) = 0, IntToStr(Length(Disabled)) + ' finding(s)');
    var Enabled: TArray<TTwinFind>:= Finds(Fx, [Db, Lib], ['--enable', RULE]);
    FRec.Add(C_12, Length(Enabled) = Length(Want), IntToStr(Length(Enabled)) + ' of ' + IntToStr(Length(Want)));

    var One: TArray<TTwinFind>:= TT212.OfRule(TT3.Finds(Fx, ['lint', Fx.P('src\uTtThreads.pas'), '--db', Db, '--library-db', Lib, '--rule', RULE]), RULE);
    var WantOne: TList<string>:= TList<string>.Create;
    try
      for var W: string in Want do
        if W.ToLower.StartsWith('uttthreads') then
          WantOne.Add(W);
      var OneKeys: TArray<string>:= TT212.Keys(One, RULE, '');
      FRec.Add(C_13, TT212.J(OneKeys) = TT212.J(WantOne.ToArray), IntToStr(Length(One)) + ' of ' + IntToStr(WantOne.Count));
    finally
      WantOne.Free;
    end;

    var Old: string:= Fx.P('old.sqlite');
    TFile.Copy(Db, Old, True);
    TT5.Exec(Old, 'DROP TABLE ref_types');
    var Gone: string:= TT3.Go(Fx, ['sql', '--db', Old, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_types'''], False).Both;
    FRec.Add(C_14, C4Rx(Gone, '\b0 row'), Gone);
    var OldHits: TArray<TTwinFind>:= Finds(Fx, [Old, Lib], ['--rule', RULE]);
    FRec.Add(C_15, Length(OldHits) = 0, IntToStr(Length(OldHits)) + ' finding(s)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT210c212UiThreadTypedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210c212UiThreadTypedTest.T1UiThreadTypedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UiThreadTypedCheck', [C_01, C_02, C_03, C_04, C_05, C_06, C_07, C_08, C_09, C_10, C_11, C_12, C_13, C_14, C_15]);
  TDUnitX.RegisterTestFixture(TDLT210c212UiThreadTypedTest);

end.
