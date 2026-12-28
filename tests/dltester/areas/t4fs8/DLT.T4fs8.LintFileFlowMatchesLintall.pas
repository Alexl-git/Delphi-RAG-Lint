unit DLT.T4fs8.LintFileFlowMatchesLintall;

/// <summary>Twin of run_lint_file_flow_matches_lintall.ps1: the used-before-assignment verdicts of `lint <file> --db` and `lint-all --project --db` agree per variable: a record local defined by its own method call (P.Init) is reported by neither verb, a genuinely unassigned local (N) is reported by both (the live control).</summary>
/// <remarks>All 6 checks of the runner. A private two-unit fixture project is indexed into a scratch DB; both verbs are spawned with the fixture folder as working directory. No real database. Category t4fs8.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_lint_file_flow_matches_lintall.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs8')]
  TDLT4fs8LintFileFlowMatchesLintallTest = class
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
    procedure T1FileFlowCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  UFlow = 'unit uFlow;'#10#10'interface'#10#10'type'#10'  TProf = record'#10'    FActive: Boolean;'#10'    FMark  : Integer;'#10'    procedure Init(const AName: string);'#10 +
    '    procedure Stamp;'#10'  end;'#10#10'function RecordLocalIsDefinedByItsOwnMethodCall: Integer;'#10'function GenuinelyUnassignedLocal: Integer;'#10#10 +
    'implementation'#10#10'procedure TProf.Init(const AName: string);'#10'begin'#10'  FActive := AName <> '''';'#10'  FMark   := 0;'#10'end;'#10#10 +
    'procedure TProf.Stamp;'#10'begin'#10'  Inc(FMark);'#10'end;'#10#10'{ MUST NOT be reported: P.Init defines P. }'#10 +
    'function RecordLocalIsDefinedByItsOwnMethodCall: Integer;'#10'var'#10'  P: TProf;'#10'begin'#10'  P.Init(''run'');'#10'  P.Stamp;'#10'  Result := P.FMark;'#10'end;'#10#10 +
    '{ MUST be reported by BOTH verbs -- the live control. }'#10'function GenuinelyUnassignedLocal: Integer;'#10'var'#10'  N: Integer;'#10'begin'#10'  Result := N + 1;'#10'end;'#10#10'end.'#10;
  AppDpr = 'program App;'#10'uses'#10'  uFlow in ''uFlow.pas'';'#10'begin'#10'  Writeln(RecordLocalIsDefinedByItsOwnMethodCall);'#10'end.'#10;

function FlowLines(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Split([#10]) do
    if TRegEx.IsMatch(L, 'used-before-assignment') and TRegEx.IsMatch(L, 'uFlow\.pas') then Result:= Result + [L];
end;

function SevOf(const pLines: TArray<string>; const pVar: string): string;
begin
  Result:= 'none';
  for var L: string in pLines do
    if L.ToLower.Contains('"' + pVar.ToLower + '"') then
    begin
      var M: TMatch:= TRegEx.Match(L, '\[(error|warning|info|hint)\]');
      Exit(if M.Success then M.Groups[1].Value else 'unknown');
    end;
end;

procedure TDLT4fs8LintFileFlowMatchesLintallTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1FileFlowCheck');
  var Fx: TC4Fx:= TC4Fx.Create('t4fs8-fileflow');
  try
    var App: string:= Fx.P('app');
    var Drag: string:= TPath.Combine(App, '_D-RAG');
    TDirectory.CreateDirectory(Drag);
    Fx.Cwd:= App;
    S8WriteAscii(TPath.Combine(App, 'uFlow.pas'), UFlow);
    S8WriteAscii(TPath.Combine(App, 'App.dpr'), AppDpr);
    S8WriteAscii(TPath.Combine(Drag, 'drag-lint-project.json'), '{ "ownRoots": ["."] }');
    var Db: string:= TT4fDb.Guard(TPath.Combine(Drag, 'app.sqlite'));
    var Src: string:= TPath.Combine(App, 'uFlow.pas');
    var Proj: string:= TPath.Combine(App, 'App.dpr');
    TT3.Go(Fx, ['index', App, '--db', Db]);

    var LintLines: TArray<string>:= FlowLines(TT3.Go(Fx, ['lint', Src, '--db', Db]).Both);
    var LintAllLines: TArray<string>:= FlowLines(TT3.Go(Fx, ['lint-all', '--project', Proj, '--db', Db]).Both);

    // LIVE CONTROL: the genuine defect is reported by BOTH verbs
    var NLint: string:= SevOf(LintLines, 'n');
    var NLintAll: string:= SevOf(LintAllLines, 'n');
    FRec.Add('lint <file> still reports the genuinely unassigned local', NLint <> 'none', 'severity: ' + NLint);
    FRec.Add('lint-all still reports the genuinely unassigned local', NLintAll <> 'none', 'severity: ' + NLintAll);

    // THE ASSERTION: the record local is reported by NEITHER verb
    var PLint: string:= SevOf(LintLines, 'p');
    var PLintAll: string:= SevOf(LintAllLines, 'p');
    FRec.Add('lint-all does not report the record local', PLintAll = 'none', 'got: ' + PLintAll);
    FRec.Add('lint <file> does not report the record local (needs the store)', PLint = 'none', 'got: ' + PLint);

    // AGREEMENT
    FRec.Add('the two verbs agree on the record local', PLint = PLintAll, 'lint=' + PLint + ' lint-all=' + PLintAll);
    FRec.Add('the two verbs agree on the genuine defect', NLint = NLintAll, 'lint=' + NLint + ' lint-all=' + NLintAll);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs8LintFileFlowMatchesLintallTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs8LintFileFlowMatchesLintallTest.T1FileFlowCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FileFlowCheck', ['lint <file> still reports the genuinely unassigned local', 'lint-all still reports the genuinely unassigned local',
    'lint-all does not report the record local', 'lint <file> does not report the record local (needs the store)', 'the two verbs agree on the record local',
    'the two verbs agree on the genuine defect']);
  TDUnitX.RegisterTestFixture(TDLT4fs8LintFileFlowMatchesLintallTest);

end.
