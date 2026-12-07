unit DLT.T4as5.V166Gh26;

/// <summary>Twin of run_v166_GH26.ps1 (GitHub #26): a file skipped by `index --max-file-kb` is reported on stderr, in the Done line, by `outline`, `query --name` and `query find-callers` (no misleading `usages --rw` hint); `--max-file-kb 0` indexes it and every note disappears.</summary>
/// <remarks>Same 14 checks as the runner, in the runner's order (the second index run reuses the DB); every engine call is spawned. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_GH26.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V166Gh26Test = class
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
    procedure T5Gh26Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T4as5.Common;

procedure TDLT4as5V166Gh26Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5gh26');
  try
    var Pad: string:= '';
    for var I: Integer:= 1 to 8 do  // dl:ok magic-literal@1f50 -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
      Pad:= Pad + '{ ' + StringOfChar('x', 1000) + ' }'#10;
    Fx.Put('src\BigU.pas', 'unit BigU;'#10#10'interface'#10#10'procedure BigProc;'#10#10'implementation'#10#10 + Pad + 'procedure BigProc;'#10'begin'#10'end;'#10#10'end.'#10);
    Fx.Put('src\SmallU.pas', TT45.Ln(['unit SmallU;', '', 'interface', '', 'uses BigU;', '', 'procedure Go;', '', 'implementation', '', 'procedure Go;', 'begin', '  BigProc;', 'end;', '', 'end.']));
    var Src: string:= Fx.P('src');
    var Big: string:= Fx.P('src\BigU.pas');
    var R: TDLProcResult:= TT45.Go(Fx, ['index', Src, '--db', Fx.Db, '--max-file-kb', '4']);
    FRec.Add('index exits 0', R.ExitCode = 0, R.StdErr);
    FRec.Add('control: stdout SKIP line kept', TT45.Rx(R.StdOut, 'SKIP .*BigU\.pas'), R.StdOut);
    FRec.Add('stderr warns, naming the file', TT45.Rx(R.StdErr, 'warning: .*BigU\.pas'), R.StdErr);
    FRec.Add('stderr warning names --max-file-kb', TT45.Rx(R.StdErr, '--max-file-kb'), R.StdErr);
    FRec.Add('Done line counts the size skip', TT45.Rx(R.StdOut, 'Done\. Files: \d+,.*1 skipped over the size limit \(4 KB\)'), R.StdOut);
    var O: TDLProcResult:= TT45.Go(Fx, ['outline', '--in', Big, '--db', Fx.Db]);
    FRec.Add('outline: says skipped for size', TT45.Rx(O.Both, 'skipped .*size|over the size limit'), O.Both);
    FRec.Add('outline: names --max-file-kb', TT45.Rx(O.Both, '--max-file-kb'), O.Both);
    var Q: TDLProcResult:= TT45.Go(Fx, ['query', '--name', 'BigProc', '--exact', '--db', Fx.Db]);
    FRec.Add('query --name: notes the size skip', TT45.Rx(Q.StdErr, 'BigU\.pas'), Q.StdErr);
    var F: TDLProcResult:= TT45.Go(Fx, ['query', 'find-callers', '--name', 'BigProc', '--resolved', '--db', Fx.Db]);
    FRec.Add('find-callers: no usages --rw hint', not TT45.Rx(F.StdErr, 'usages --rw'), F.StdErr);
    FRec.Add('find-callers: notes the size skip', TT45.Rx(F.StdErr, 'BigU\.pas'), F.StdErr);
    R:= TT45.Go(Fx, ['index', Src, '--db', Fx.Db, '--max-file-kb', '0']);
    FRec.Add('control: --max-file-kb 0 indexes it, no warning', (R.ExitCode = 0) and not TT45.Rx(R.StdErr, 'warning: .*BigU\.pas') and not TT45.Rx(R.StdOut, 'size limit'), R.Both);
    O:= TT45.Go(Fx, ['outline', '--in', Big, '--db', Fx.Db]);
    FRec.Add('control: outline answers after the full index', (O.ExitCode = 0) and TT45.Rx(O.StdOut, 'BigProc'), O.Both);
    F:= TT45.Go(Fx, ['query', 'find-callers', '--name', 'BigProc', '--resolved', '--db', Fx.Db]);
    FRec.Add('control: find-callers finds SmallU.Go, no size note', TT45.Rx(F.StdOut, 'SmallU\.Go') and not TT45.Rx(F.StdErr, 'size'), F.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as5V166Gh26Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V166Gh26Test.T5Gh26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5Gh26Check', ['index exits 0', 'control: stdout SKIP line kept', 'stderr warns, naming the file', 'stderr warning names --max-file-kb', 'Done line counts the size skip',
    'outline: says skipped for size', 'outline: names --max-file-kb', 'query --name: notes the size skip', 'find-callers: no usages --rw hint', 'find-callers: notes the size skip',
    'control: --max-file-kb 0 indexes it, no warning', 'control: outline answers after the full index', 'control: find-callers finds SmallU.Go, no size note']);
  TDUnitX.RegisterTestFixture(TDLT4as5V166Gh26Test);

end.
