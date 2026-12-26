unit DLT.T210psf14.QuitFromThread;

/// <summary>Twin of run_quit_from_thread.ps1: quit-from-thread fires on exactly the TRIGGER-QF lines (opt-in rule), names the entry and the call, labels a never-constructed thread class (hint), ships OFF, ignores a project-declared TThread, and answers nothing without the ref_types table.</summary>
/// <remarks>The ref_types table is dropped through the FireDAC scratch-DB writer TH2.Exec. One test per Check of the runner (same names); the scenario runs once in SetupFixture. The engine is SPAWNED (TT3.Go). Category t210psf14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_quit_from_thread.ps1 twin.</summary>
  [TestFixture]
  [Category('t210psf14')]
  TDLT210psf14QuitFromThreadTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check name.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1QuitFromThreadPsf14Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4fs16.H2Common,
  DLT.T5bs2.Common,
  DLT.T210psf14.Common;

procedure TDLT210psf14QuitFromThreadTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t210psf14qf');
  try
    TP14.CopySubs(Fx, 'tests\lint-project\quit-from-thread', ['src', 'lib']);
    TDirectory.CreateDirectory(Fx.P('own'));
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('qf.sqlite');
    var Lib: string:= Fx.P('lib.sqlite');
    var OwnDb: string:= Fx.P('own.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib]);
    TT3.Go(Fx, ['index', Src, '--db', Db]);

    var Found: TArray<TTwinFind>:= TP14.RuleFinds(Fx, [Db, Lib], ['--enable', 'quit-from-thread'], 'quit-from-thread');
    var Got: TArray<string>:= TP14.Positions(Found);
    var Want: TArray<string>:= TP14.Markers(Src, 'TRIGGER-QF');
    FRec.Add('quit-from-thread fires on exactly the TRIGGER-QF lines', TP14.Join(Got) = TP14.Join(Want), 'got [' + TP14.Join(Got) + '] want [' + TP14.Join(Want) + ']');
    FRec.Add('the fixture has triggers and controls', (Length(Want) >= 7) and (Length(TP14.Markers(Src, 'CONTROL-QF')) >= 5));

    var PostM: TArray<string>:= TP14.Markers(Src, 'TRIGGER-QF-POST');
    var Post: TArray<TTwinFind>:= TP14.At(Found, if Length(PostM) > 0 then PostM[0] else '');
    FRec.Add('the message names the entry and the call', (Length(Post) = 1) and TRegEx.IsMatch(Post[0].Msg, 'TQfPoster\.Execute', [roIgnoreCase]) and TRegEx.IsMatch(Post[0].Msg, 'PostQuitMessage', [roIgnoreCase]));
    var UnM: TArray<string>:= TP14.Markers(Src, 'TRIGGER-QF-UNBUILT');
    var Unbuilt: TArray<TTwinFind>:= TP14.At(Found, if Length(UnM) > 0 then UnM[0] else '');
    FRec.Add('a never-constructed thread class: labelled and a hint', (Length(Unbuilt) = 1) and TRegEx.IsMatch(Unbuilt[0].Msg, '\(class never constructed\)$', [roIgnoreCase]) and SameText(Unbuilt[0].Severity, 'hint'));
    FRec.Add('a constructed thread class: a warning, no label', (Length(Post) = 1) and not TRegEx.IsMatch(Post[0].Msg, 'never constructed', [roIgnoreCase]) and SameText(Post[0].Severity, 'warning'));

    var Plain: TArray<TTwinFind>:= TP14.RuleFinds(Fx, [Db, Lib], [], 'quit-from-thread');
    FRec.Add('a plain lint-all: the rule ships OFF', Length(Plain) = 0);
    var Dis: TArray<TTwinFind>:= TP14.RuleFinds(Fx, [Db, Lib], ['--enable', 'quit-from-thread', '--disable', 'quit-from-thread'], 'quit-from-thread');
    FRec.Add('--disable keeps it off', Length(Dis) = 0);

    // 2.8: it counts where the unit uses it.
    TFile.WriteAllText(Fx.P('own\uQfThreads.pas'), TFile.ReadAllText(TPath.Combine(Src, 'uQfThreads.pas'), TEncoding.ASCII)
      .Replace('Vcl.Forms;', 'Vcl.Forms, uQfOwnThread;'), TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('own\uQfOwnThread.pas'), 'unit uQfOwnThread;'#13#10'interface'#13#10'type'#13#10'  TThread = class(TObject)'#13#10'  end;'#13#10'  TTask = class(TObject)'#13#10'  end;'#13#10'implementation'#13#10'end.'#13#10);
    TT3.Go(Fx, ['index', Fx.P('own'), '--db', OwnDb]);
    var OwnHits: TArray<TTwinFind>:= TP14.RuleFinds(Fx, [OwnDb], ['--enable', 'quit-from-thread'], 'quit-from-thread');
    FRec.Add('a project TThread and TTask are not the RTL ones (no library): nothing fires', Length(OwnHits) = 0, TP14.Join(TP14.Positions(OwnHits)));

    var Old: string:= Fx.P('old.sqlite');
    TFile.Copy(Db, Old, True);
    TH2.Exec(Old, 'DROP TABLE ref_types');
    var Gone: TDLProcResult:= TT3.Go(Fx, ['sql', '--db', Old, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_types''']);
    FRec.Add('the control DB really has no ref_types', TP14.ZeroRows(Gone.StdOut + ' ' + Gone.StdErr));
    var OldHits: TArray<TTwinFind>:= TP14.RuleFinds(Fx, [Old, Lib], ['--enable', 'quit-from-thread'], 'quit-from-thread');
    FRec.Add('no ref_types table: the rule answers nothing', Length(OldHits) = 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT210psf14QuitFromThreadTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210psf14QuitFromThreadTest.T1QuitFromThreadPsf14Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1QuitFromThreadPsf14Check', ['quit-from-thread fires on exactly the TRIGGER-QF lines', 'the fixture has triggers and controls', 'the message names the entry and the call', 'a never-constructed thread class: labelled and a hint', 'a constructed thread class: a warning, no label', 'a plain lint-all: the rule ships OFF', '--disable keeps it off', 'a project TThread and TTask are not the RTL ones (no library): nothing fires', 'the control DB really has no ref_types', 'no ref_types table: the rule answers nothing']);
  TDUnitX.RegisterTestFixture(TDLT210psf14QuitFromThreadTest);

end.