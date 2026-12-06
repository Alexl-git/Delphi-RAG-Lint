unit DLT.T4as3.ReviewMarkerCommentSilencedHandler;

/// <summary>Twin of run_review_marker_comment_silenced_handler.ps1: a `dl:ok empty-on-handler` marker on the `on ... do` line of an EMPTY handler suppresses a LIVE finding (no unused hint, no warning), a plain comment between `do` and `;` no longer silences the rule, and the controls (no handler, non-empty handler, wrong hash) still report.</summary>
/// <remarks>Same 10 checks as the runner (its parse-failure check fires only on a failure and is folded into 'lint returned findings'); HERMETIC engine copy without drag-lint.json, as the runner's Get-HermeticEngine; project index via --project. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_review_marker_comment_silenced_handler.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3ReviewMarkerCommentSilencedHandlerTest = class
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
    procedure T1HandlerMarkerCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T4as1.Common;

function SrcLines: TArray<string>;
begin
  Result:= ['unit RmUnit;', '', 'interface', '', 'procedure CaseA;', 'procedure CaseB;', 'procedure CaseC;', 'procedure CaseD;', 'procedure CaseF;', '', 'implementation', '', 'uses',
    '  System.SysUtils;', '', 'procedure CaseA;', 'begin', '  try', '    Writeln(''a'');', '  except // dl:ok try-except-swallowed -- fixture',
    '    on Exception do // dl:ok empty-on-handler -- see the except above {A}', '      ;', '  end;', 'end;', '', 'procedure CaseB;', 'begin', '  try', '    Writeln(''b'');',
    '  except // dl:ok try-except-swallowed@0bad -- wrong hash {E}', '    on Exception do', '      ;', '  end;', 'end;', '', 'procedure CaseC;', 'var', '  X: Integer;', 'begin',
    '  X := 1; // dl:ok empty-on-handler -- no handler on this line {C}', '  Writeln(X);', 'end;', '', 'procedure CaseD;', 'begin', '  try', '    Writeln(''d'');', '  except',
    '    on Exception do // dl:ok empty-on-handler -- body is not empty {D}', '      Writeln(''handled'');', '  end;', 'end;', '', 'procedure CaseF;', 'begin', '  try',
    '    Writeln(''f'');', '  except // dl:ok try-except-swallowed -- fixture', '    on Exception do // swallowed on purpose, no marker {F}', '      ;', '  end;', 'end;', '', 'end.'];
end;

function LineOfTag(const pSrc: TArray<string>; const pTag: string): Integer;
begin
  Result:= -1;
  for var I: Integer:= 0 to High(pSrc) do
    if pSrc[I].Contains(pTag) then
      Exit(I + 1);
end;

procedure TDLT4as3ReviewMarkerCommentSilencedHandlerTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3rmhandler');
  try
    var Src: TArray<string>:= SrcLines;
    Fx.Put('RmUnit.pas', TT4.Ln(Src));
    Fx.Put('RmProj.dpr', TT4.Ln(['program RmProj;', '', 'uses', '  RmUnit in ''RmUnit.pas'';', '', 'begin', '  CaseA;', 'end.']));
    var LA: Integer:= LineOfTag(Src, '{A}');
    var LB: Integer:= LineOfTag(Src, 'Writeln(''b'')') + 2;
    var LC: Integer:= LineOfTag(Src, '{C}');
    var LD: Integer:= LineOfTag(Src, '{D}');
    var LE: Integer:= LineOfTag(Src, '{E}');
    var LF: Integer:= LineOfTag(Src, '{F}');
    var Db: string:= Fx.P('rm.sqlite');
    var Ix: Integer:= TT4.Go(Fx, ['index', '--project', Fx.P('RmProj.dpr'), '--db', Db], True).ExitCode;
    FRec.Add('index exit 0', Ix = 0, 'exit=' + IntToStr(Ix));
    var All: TArray<TTwinFind>:= TT4.Finds(Fx, ['lint', Fx.P('RmUnit.pas'), '--db', Db], True);
    FRec.Add('lint returned findings (non-empty answer)', Length(All) > 0, 'count=' + IntToStr(Length(All)));
    var Unused: TArray<Integer>:= TT4.LinesOf(All, 'review-marker-unused');
    var Empty: TArray<Integer>:= TT4.LinesOf(All, 'empty-on-handler');
    var Stale: TArray<Integer>:= TT4.LinesOf(All, 'review-marker-stale');
    FRec.Add('A: no review-marker-unused on the comment-silenced handler', not TT4.Has(Unused, LA), 'line ' + IntToStr(LA));
    FRec.Add('A: no empty-on-handler warning', not TT4.Has(Empty, LA), 'line ' + IntToStr(LA));
    FRec.Add('B: control -- empty-on-handler fires on the bare handler', TT4.Has(Empty, LB), 'line ' + IntToStr(LB) + ' got ' + TT4.Show(Empty));
    FRec.Add('C: control -- marker with no handler still reported unused', TT4.Has(Unused, LC), 'line ' + IntToStr(LC) + ' got ' + TT4.Show(Unused));
    FRec.Add('D: control -- marker on a non-empty handler still reported unused', TT4.Has(Unused, LD), 'line ' + IntToStr(LD) + ' got ' + TT4.Show(Unused));
    FRec.Add('A2: the A marker meets a live finding, not an exemption', TT4.Has(Stale, LA), 'line ' + IntToStr(LA) + ' got ' + TT4.Show(Stale));
    FRec.Add('F: a plain comment between do and ; no longer silences the rule', TT4.Has(Empty, LF), 'line ' + IntToStr(LF) + ' got ' + TT4.Show(Empty));
    FRec.Add('E: control -- wrong @hash on a live finding still stale', TT4.Has(Stale, LE), 'line ' + IntToStr(LE) + ' got ' + TT4.Show(Stale));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3ReviewMarkerCommentSilencedHandlerTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3ReviewMarkerCommentSilencedHandlerTest.T1HandlerMarkerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HandlerMarkerCheck', ['index exit 0', 'lint returned findings (non-empty answer)', 'A: no review-marker-unused on the comment-silenced handler',
    'A: no empty-on-handler warning', 'B: control -- empty-on-handler fires on the bare handler', 'C: control -- marker with no handler still reported unused',
    'D: control -- marker on a non-empty handler still reported unused', 'A2: the A marker meets a live finding, not an exemption',
    'F: a plain comment between do and ; no longer silences the rule', 'E: control -- wrong @hash on a live finding still stale']);
  TDUnitX.RegisterTestFixture(TDLT4as3ReviewMarkerCommentSilencedHandlerTest);

end.
