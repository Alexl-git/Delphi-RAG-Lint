unit DLT.T2f1.IndexFreshness;

/// <summary>A stale index is announced by a stderr note: a freshly built index emits NO staleness note (the mtime probe and the
/// indexer agree), a modified file produces "1 of 2 indexed file(s) changed" naming the file and the repair command, the note never
/// appears on stdout, findings and exit code are identical stale vs fresh, and re-indexing silences the note.</summary>
/// <remarks>Twin of tests\autotest\run_index_freshness.ps1 (9 checks -> 9 tests, same expectations). `lint-all` runs in a CHILD engine
/// process (TDLProcess, stdout and stderr apart): the engine notes staleness once per process, so an in-process run would stay
/// silent after the first one of the tester. The runs happen once, in the fixture set-up; category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_freshness.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexFreshnessTest = class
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
    procedure F1FreshnessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T2f1.Common;

/// <summary>The sorted finding lines of a lint-all stdout.</summary>
function FindingsOnly(const pText: string): string;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Sorted:= True;
    L.Duplicates:= dupAccept;
    for var S: string in pText.Split([#10]) do
      if TRegEx.IsMatch(S, ':\d+:\d+\s+\[(error|warning|info|hint)\]', [roIgnoreCase]) then
        L.Add(S.TrimRight);
    Result:= L.Text;
  finally
    L.Free;
  end;
end;

function Count(const pText: string): Integer;
begin
  Result:= Length(FindingsOnly(pText).Split([#10])) - 1;
end;

procedure TDLT2f1IndexFreshnessTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1fresh');
  try
    Fx.Put('src\uAlpha.pas', 'unit uAlpha;'#10'interface'#10'function Widen(AValue: Integer): Integer;'#10'implementation'#10 +
      'function Widen(AValue: Integer): Integer;'#10'var'#10'  Scratch: Integer;'#10'begin'#10'  if AValue > 0 then'#10'    Scratch := AValue * 2;'#10 +
      '  Result := Scratch;'#10'end;'#10'end.'#10);
    Fx.Put('src\uBeta.pas', 'unit uBeta;'#10'interface'#10'procedure Emit(ACount: Integer);'#10'implementation'#10'uses'#10'  System.SysUtils;'#10 +
      'procedure Emit(ACount: Integer);'#10'var'#10'  I: Integer;'#10'  S: string;'#10'begin'#10'  for I := 0 to ACount do'#10'    if I > 2 then'#10 +
      '      S := IntToStr(I);'#10'  if S = '''' then'#10'    Exit;'#10'end;'#10'end.'#10);
    var Db: string:= Fx.P('fresh.sqlite');
    TT2f.Eng(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Fresh: TDLProcResult:= TT2f.LintAllProc(Fx, Db);
    FRec.Add('VACUITY', Count(Fresh.StdOut) > 0, 'no findings -- F5 would compare two empty sets');
    FRec.Add('F1', not C4Rx(Fresh.StdErr, 'indexed file\(s\) changed'), TT2f.Lines(Fresh.StdErr, 'note:'));
    TT2f.Settle;
    TFile.SetLastWriteTime(Fx.P('src\uAlpha.pas'), Now);
    var Stale: TDLProcResult:= TT2f.LintAllProc(Fx, Db);
    FRec.Add('F2a', C4Rx(Stale.StdErr, '1 of 2 indexed file\(s\) changed'), TT2f.Lines(Stale.StdErr, 'note:'));
    FRec.Add('F2b', C4Rx(Stale.StdErr, 'uAlpha\.pas') and C4Rx(Stale.StdErr, 'drag-lint index'), Stale.StdErr);
    FRec.Add('F3', not C4Rx(Stale.StdOut, 'note:.*indexed file'), 'the advisory leaked into stdout');
    FRec.Add('F5a', FindingsOnly(Fresh.StdOut) = FindingsOnly(Stale.StdOut), Format('fresh=%d stale=%d', [Count(Fresh.StdOut), Count(Stale.StdOut)]));
    FRec.Add('F5b', Fresh.ExitCode = Stale.ExitCode, Format('fresh=%d stale=%d', [Fresh.ExitCode, Stale.ExitCode]));
    TT2f.Eng(Fx, ['index', Fx.P('src'), '--db', Db]);
    var Healed: TDLProcResult:= TT2f.LintAllProc(Fx, Db);
    FRec.Add('F6', not C4Rx(Healed.StdErr, 'indexed file\(s\) changed'), 'still warning after the reindex it recommended');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexFreshnessTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexFreshnessTest.F1FreshnessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1FreshnessCheck', ['VACUITY', 'F1', 'F2a', 'F2b', 'F3', 'F5a', 'F5b', 'F6']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexFreshnessTest);

end.
