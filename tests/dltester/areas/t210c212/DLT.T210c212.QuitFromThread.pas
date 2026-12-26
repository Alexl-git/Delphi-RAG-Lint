unit DLT.T210c212.QuitFromThread;

/// <summary>Twin of tests\lint-project\quit-from-thread\run_quit_from_thread.ps1: quit-from-thread (OFF by default) fires on exactly the TRIGGER-QF lines (thread code calling PostQuitMessage, Application.Terminate, Halt or ExitProcess outside Synchronize/Queue) and on no CONTROL-QF line; the message names the entry and the call; a never-constructed thread class is a labelled hint; the rule is off in a plain lint-all and under --disable; a project that declares its own TThread / TTask answers nothing; a DB without ref_types answers nothing.</summary>
/// <remarks>Same 10 checks as the runner (one test per Check line). Fixtures src\ and lib\ of tests\lint-project\quit-from-thread are copied into a scratch folder; lib\ is indexed into its own "platform library" DB. The runner's DlSqlite DROP TABLE is a FireDAC statement on a DB copy (TT5.Exec). Category t210c212.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_quit_from_thread.ps1 twin.</summary>
  [TestFixture]
  [Category('t210c212')]
  TDLT210c212QuitFromThreadTest = class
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
    procedure T1QuitFromThreadCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T5bs1.Common,
  DLT.T210c212.Common;

const
  RULE = 'quit-from-thread';
  C_01 = 'quit-from-thread fires on exactly the TRIGGER-QF lines';
  C_02 = 'the fixture has triggers and controls';
  C_03 = 'the message names the entry and the call';
  C_04 = 'a never-constructed thread class: labelled and a hint';
  C_05 = 'a constructed thread class: a warning, no label';
  C_06 = 'a plain lint-all: the rule ships OFF';
  C_07 = '--disable keeps it off';
  C_08 = 'a project TThread and TTask are not the RTL ones (no library): nothing fires';
  C_09 = 'the control DB really has no ref_types';
  C_10 = 'no ref_types table: the rule answers nothing';
  MIN_TRIGGERS = 7;
  MIN_CONTROLS = 5;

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

procedure TDLT210c212QuitFromThreadTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t210c212qf');
  try
    TT5.Stage(Fx, 'tests\lint-project\quit-from-thread\src', 'src');
    TT5.Stage(Fx, 'tests\lint-project\quit-from-thread\lib', 'lib');
    TDirectory.CreateDirectory(Fx.P('own'));
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('qf.sqlite');
    var Lib: string:= Fx.P('lib.sqlite');
    var OwnDb: string:= Fx.P('own.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib]);
    TT3.Go(Fx, ['index', Src, '--db', Db]);

    var Found: TArray<TTwinFind>:= Finds(Fx, [Db, Lib], ['--enable', RULE]);
    var Got: TArray<string>:= TT212.Keys(Found, RULE, '');
    var Want: TArray<string>:= Markers(Src, 'TRIGGER-QF');
    FRec.Add(C_01, TT212.J(Got) = TT212.J(Want), 'got [' + TT212.J(Got) + '] want [' + TT212.J(Want) + ']');
    FRec.Add(C_02, (Length(Want) >= MIN_TRIGGERS) and (Length(Markers(Src, 'CONTROL-QF')) >= MIN_CONTROLS), IntToStr(Length(Want)) + ' trigger(s)');

    var Post: TArray<TTwinFind>:= TT212.AtKey(Found, Markers(Src, 'TRIGGER-QF-POST')[0]);
    var PostMsg: string:= (if Length(Post) > 0 then Post[0].Msg else '');
    FRec.Add(C_03, (Length(Post) = 1) and C4Rx(PostMsg, 'TQfPoster\.Execute') and C4Rx(PostMsg, 'PostQuitMessage'), PostMsg);
    var Unbuilt: TArray<TTwinFind>:= TT212.AtKey(Found, Markers(Src, 'TRIGGER-QF-UNBUILT')[0]);
    var UnMsg: string:= (if Length(Unbuilt) > 0 then Unbuilt[0].Msg else '');
    var UnSev: string:= (if Length(Unbuilt) > 0 then Unbuilt[0].Severity else '');
    FRec.Add(C_04, (Length(Unbuilt) = 1) and C4Rx(UnMsg, '\(class never constructed\)$') and SameText(UnSev, 'hint'), UnSev + ': ' + UnMsg);
    var PostSev: string:= (if Length(Post) > 0 then Post[0].Severity else '');
    FRec.Add(C_05, (Length(Post) = 1) and not C4Rx(PostMsg, 'never constructed') and SameText(PostSev, 'warning'), PostSev);

    var Plain: TArray<TTwinFind>:= Finds(Fx, [Db, Lib], []);
    FRec.Add(C_06, Length(Plain) = 0, IntToStr(Length(Plain)) + ' finding(s)');
    var Dis: TArray<TTwinFind>:= Finds(Fx, [Db, Lib], ['--enable', RULE, '--disable', RULE]);
    FRec.Add(C_07, Length(Dis) = 0, IntToStr(Length(Dis)) + ' finding(s)');

    // A project that declares its own TThread is not the RTL's.
    // 2.8: it counts where the unit uses it.
    TFile.WriteAllText(Fx.P('own\uQfThreads.pas'), TFile.ReadAllText(TPath.Combine(Src, 'uQfThreads.pas'), TEncoding.ASCII)
      .Replace('Vcl.Forms;', 'Vcl.Forms, uQfOwnThread;'), TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('own\uQfOwnThread.pas'), 'unit uQfOwnThread;' + #13#10 + 'interface' + #13#10 + 'type' + #13#10 + '  TThread = class(TObject)' + #13#10 + '  end;' + #13#10 +
      '  TTask = class(TObject)' + #13#10 + '  end;' + #13#10 + 'implementation' + #13#10 + 'end.' + #13#10, TEncoding.ASCII);
    TT3.Go(Fx, ['index', Fx.P('own'), '--db', OwnDb]);
    var OwnHits: TArray<TTwinFind>:= Finds(Fx, [OwnDb], ['--enable', RULE]);
    FRec.Add(C_08, Length(OwnHits) = 0, TT212.J(TT212.Keys(OwnHits, RULE, '')));

    var Old: string:= Fx.P('old.sqlite');
    TFile.Copy(Db, Old, True);
    TT5.Exec(Old, 'DROP TABLE ref_types');
    var Gone: string:= TT3.Go(Fx, ['sql', '--db', Old, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_types'''], False).Both;
    FRec.Add(C_09, C4Rx(Gone, '\b0 row'), Gone);
    var OldHits: TArray<TTwinFind>:= Finds(Fx, [Old, Lib], ['--enable', RULE]);
    FRec.Add(C_10, Length(OldHits) = 0, IntToStr(Length(OldHits)) + ' finding(s)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT210c212QuitFromThreadTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210c212QuitFromThreadTest.T1QuitFromThreadCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1QuitFromThreadCheck', [C_01, C_02, C_03, C_04, C_05, C_06, C_07, C_08, C_09, C_10]);
  TDUnitX.RegisterTestFixture(TDLT210c212QuitFromThreadTest);

end.
