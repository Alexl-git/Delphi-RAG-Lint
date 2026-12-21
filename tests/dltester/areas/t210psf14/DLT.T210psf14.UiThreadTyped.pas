unit DLT.T210psf14.UiThreadTyped;

/// <summary>Twin of run_ui_thread_typed.ps1: ui-access-in-thread-typed fires on exactly the TRIGGER-UIT lines, prints call-hop paths and witnesses, labels a never-constructed thread class (hint), ships ON, answers per file under lint &lt;file&gt;, and answers nothing without the ref_types table.</summary>
/// <remarks>The ref_types table is dropped through the FireDAC scratch-DB writer TH2.Exec. One test per Check of the runner (same names); the scenario runs once in SetupFixture. The engine is SPAWNED (TT3.Go). Category t210psf14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_ui_thread_typed.ps1 twin.</summary>
  [TestFixture]
  [Category('t210psf14')]
  TDLT210psf14UiThreadTypedTest = class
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
    procedure T1UiThreadTypedPsf14Check(const pId: string);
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

procedure TDLT210psf14UiThreadTypedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t210psf14uit');
  try
    TP14.CopySubs(Fx, 'tests\lint-project\ui-thread-typed', ['src', 'lib', 'own']);
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('tt.sqlite');
    var Lib: string:= Fx.P('lib.sqlite');
    var Own: string:= Fx.P('own.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib]);
    TT3.Go(Fx, ['index', Src, '--db', Db]);
    TT3.Go(Fx, ['index', Fx.P('own'), '--db', Own]);

    var Found: TArray<TTwinFind>:= TP14.RuleFinds(Fx, [Db, Lib], ['--rule', 'ui-access-in-thread-typed'], 'ui-access-in-thread-typed');
    var Got: TArray<string>:= TP14.Positions(Found);
    var Want: TArray<string>:= TP14.Markers(Src, 'TRIGGER-UIT');
    FRec.Add('ui-access-in-thread-typed fires on exactly the TRIGGER-UIT lines', TP14.Join(Got) = TP14.Join(Want), 'got [' + TP14.Join(Got) + '] want [' + TP14.Join(Want) + ']');
    FRec.Add('the fixture has triggers and controls', (Length(Want) >= 15) and (Length(TP14.Markers(Src, 'CONTROL-UIT')) >= 15));

    var Hop2M: TArray<string>:= TP14.Markers(Src, 'TRIGGER-UIT-HOP-2');
    var HopTwo: TArray<TTwinFind>:= TP14.At(Found, if Length(Hop2M) > 0 then Hop2M[0] else '');
    FRec.Add('a call hop prints the whole path and the witness', (Length(HopTwo) = 1) and TRegEx.IsMatch(HopTwo[0].Msg, 'TTtWorker\.Execute -> TTtWorker\.Relay -> TTtForm\.TouchUi', [roIgnoreCase]) and TRegEx.IsMatch(HopTwo[0].Msg, 'Label1\.Caption', [roIgnoreCase]));
    var Hop1M: TArray<string>:= TP14.Markers(Src, 'TRIGGER-UIT-HOP-1');
    var HopFile: TArray<TTwinFind>:= TP14.At(Found, if Length(Hop1M) > 0 then Hop1M[0] else '');
    FRec.Add('a hop into another unit names the witness file', (Length(HopFile) = 1) and TRegEx.IsMatch(HopFile[0].Msg, 'uTtForm\.pas:\d+', [roIgnoreCase]));
    var CastM: TArray<string>:= TP14.Markers(Src, 'TRIGGER-UIT-CAST');
    var Direct: TArray<TTwinFind>:= TP14.At(Found, if Length(CastM) > 0 then CastM[0] else '');
    FRec.Add('a direct finding names the type and the root', (Length(Direct) = 1) and TRegEx.IsMatch(Direct[0].Msg, 'TLabel', [roIgnoreCase]) and TRegEx.IsMatch(Direct[0].Msg, 'TControl', [roIgnoreCase]));

    var NoLib: TArray<string>:= TP14.Positions(TP14.RuleFinds(Fx, [Db, Own], ['--rule', 'ui-access-in-thread-typed'], 'ui-access-in-thread-typed'));
    var Names: TArray<string>:= TP14.Cat(TP14.Markers(Src, 'TRIGGER-UIT-APPLICATION'), TP14.Markers(Src, 'TRIGGER-UIT-SCREEN'));
    TArray.Sort<string>(Names, TStringComparer.Ordinal);
    FRec.Add('no ancestry in the library: only the Application and Screen globals answer', TP14.Join(NoLib) = TP14.Join(Names), 'got [' + TP14.Join(NoLib) + '] want [' + TP14.Join(Names) + ']');

    var OwnHits: TArray<TTwinFind>:= TP14.RuleFinds(Fx, [Own, Lib], ['--rule', 'ui-access-in-thread-typed'], 'ui-access-in-thread-typed');
    FRec.Add('a project TControl and TTask are not the VCL ones', Length(OwnHits) = 0, TP14.Join(TP14.Positions(OwnHits)));

    var UnM: TArray<string>:= TP14.Markers(Src, 'TRIGGER-UIT-UNBUILT');
    var Unbuilt: TArray<TTwinFind>:= TP14.At(Found, if Length(UnM) > 0 then UnM[0] else '');
    FRec.Add('a never-constructed thread class: labelled and a hint', (Length(Unbuilt) = 1) and TRegEx.IsMatch(Unbuilt[0].Msg, '\(class never constructed\)$', [roIgnoreCase]) and SameText(Unbuilt[0].Severity, 'hint'));
    var BuiltM: TArray<string>:= TP14.Markers(Src, 'TRIGGER-UIT-BUILT');
    var Built: TArray<TTwinFind>:= TP14.At(Found, if Length(BuiltM) > 0 then BuiltM[0] else '');
    FRec.Add('a constructed thread class: a warning, no label', (Length(Built) = 1) and not TRegEx.IsMatch(Built[0].Msg, 'never constructed', [roIgnoreCase]) and SameText(Built[0].Severity, 'warning'));

    var Plain: TArray<TTwinFind>:= TP14.RuleFinds(Fx, [Db, Lib], [], 'ui-access-in-thread-typed');
    FRec.Add('a plain lint-all: the rule ships ON', Length(Plain) = Length(Want), IntToStr(Length(Plain)) + ' of ' + IntToStr(Length(Want)));
    var Disabled: TArray<TTwinFind>:= TP14.RuleFinds(Fx, [Db, Lib], ['--disable', 'ui-access-in-thread-typed'], 'ui-access-in-thread-typed');
    FRec.Add('--disable switches it off', Length(Disabled) = 0);
    var Enabled: TArray<TTwinFind>:= TP14.RuleFinds(Fx, [Db, Lib], ['--enable', 'ui-access-in-thread-typed'], 'ui-access-in-thread-typed');
    FRec.Add('--enable switches it on', Length(Enabled) = Length(Want), IntToStr(Length(Enabled)) + ' of ' + IntToStr(Length(Want)));

    var OneFile: string:= TPath.Combine(Src, 'uTtThreads.pas');
    var One: TArray<TTwinFind>:= TT5.OfRule(TT5.Json(Fx, ['lint', OneFile, '--db', Db, '--library-db', Lib, '--rule', 'ui-access-in-thread-typed']), 'ui-access-in-thread-typed');
    var WantOne: TArray<string>:= nil;
    for var W: string in Want do
      if W.StartsWith('uTtThreads', True) then
        WantOne:= WantOne + [W];
    FRec.Add('lint <file> --rule answers that file only', TP14.Join(TP14.Positions(One)) = TP14.Join(WantOne), IntToStr(Length(One)) + ' of ' + IntToStr(Length(WantOne)));

    var Old: string:= Fx.P('old.sqlite');
    TFile.Copy(Db, Old, True);
    TH2.Exec(Old, 'DROP TABLE ref_types');
    var Gone: TDLProcResult:= TT3.Go(Fx, ['sql', '--db', Old, '--query', 'SELECT name FROM sqlite_master WHERE name = ''ref_types''']);
    FRec.Add('the control DB really has no ref_types', TP14.ZeroRows(Gone.StdOut + ' ' + Gone.StdErr));
    var OldHits: TArray<TTwinFind>:= TP14.RuleFinds(Fx, [Old, Lib], ['--rule', 'ui-access-in-thread-typed'], 'ui-access-in-thread-typed');
    FRec.Add('no ref_types table (an index older than 1.44): the rule answers nothing', Length(OldHits) = 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT210psf14UiThreadTypedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210psf14UiThreadTypedTest.T1UiThreadTypedPsf14Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UiThreadTypedPsf14Check', ['ui-access-in-thread-typed fires on exactly the TRIGGER-UIT lines', 'the fixture has triggers and controls', 'a call hop prints the whole path and the witness', 'a hop into another unit names the witness file', 'a direct finding names the type and the root', 'no ancestry in the library: only the Application and Screen globals answer', 'a project TControl and TTask are not the VCL ones', 'a never-constructed thread class: labelled and a hint', 'a constructed thread class: a warning, no label', 'a plain lint-all: the rule ships ON', '--disable switches it off', '--enable switches it on', 'lint <file> --rule answers that file only', 'the control DB really has no ref_types', 'no ref_types table (an index older than 1.44): the rule answers nothing']);
  TDUnitX.RegisterTestFixture(TDLT210psf14UiThreadTypedTest);

end.