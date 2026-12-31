unit DLT.T4fs13.ProptreeProgress;

/// <summary>Twin of run_proptree_progress.ps1 (engine 1.20.6, T2e): progress lines on STDERR for proptree and convert-scaffold (`--progress-interval S`) and the info capability keys. Arms: a default run == --progress-interval 0 (streams merged, byte-identical, no "progress"); c a non-digit interval -> exit 2 naming the flag; d convert-apply / convert-validate reject the flag (exit 3); e info --json capabilities are JSON true; b (library) >= 2 progress lines on STDERR on TcxGrid --depth 4 (killed at the second), on TFDQuery exact keys in order, monotone, STDOUT still proptree/2; f (library copy) a run that is killed (up to 2.15 it wrote types back; since 2.16 it only reads): PRAGMA integrity_check = ok after the kill.</summary>
/// <remarks>Twin of run_proptree_progress.ps1; 38 checks as the runner (1:1, same labels; the c loop is 5 values x 2 labels). The runner's b/f arms run only with -LibDb (its SKIP otherwise): the twin runs them whenever the platform library exists, on a scratch COPY (DLT.T3s5b.Common TT3s5bLib, one per process; f copies it once more as the runner does), and Assert.Pass-es them without it. The runner's DlSqlite integrity check is DLT.T4fs8.Common TS8Sql over the engine's sqlite3.dll. The kill in f is a live TT4fPipe session. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_proptree_progress.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13ProptreeProgressTest = class
  strict private
    FRec: TC4Rec;
    procedure ArmsAtoE(pFx: TC4Fx; const pEng: string);
    procedure ArmB(pFx: TC4Fx);
    procedure ArmF(pFx: TC4Fx; const pEng: string);
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S13ProgressCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.DateUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5b.Common,
  DLT.T4f.Common,
  DLT.T4fs8.Common;

const
  Keys = 'elapsed_s,verb,class,depth,max_depth,classes_done,classes_queued,nodes';
  Qn = 'FireDAC.Comp.Client.TFDQuery';
  QnLong = 'cxGrid.TcxGrid'; // 170 classes at depth 4, the tree builds for 8 s and more; TFDQuery has 98 and is done in about 2 s
  BadVals: array[0..4] of string = ('x', '-1', '+3', '$A', '1.5');
  CapKeys: array[0..3] of string = ('book_depth', 'progress_lines', 'lazy_validate', 'apply_unit_rules');
  IdFx = 'fx the fixture index was built';
  IdA1 = 'a1 proptree default: exit 0, JSON parsed';
  IdA2 = 'a2 proptree --progress-interval 0: exit 0, byte-identical to the default';
  IdA3 = 'a3 proptree default carries no progress line';
  IdA4 = 'a4 convert-scaffold default: exit 0, a #link emitted';
  IdA5 = 'a5 convert-scaffold --progress-interval 0: exit 0, byte-identical to the default';
  IdA6 = 'a6 convert-scaffold default carries no progress line';
  IdA7 = 'a7 a run shorter than the interval prints nothing extra (stdout+stderr == default)';
  IdD1 = 'd1 convert-apply --progress-interval 1 -> exit 3, unknown argument, no progress';
  IdD2 = 'd2 convert-validate --progress-interval 1 -> exit 3, unknown argument, no progress';
  IdD3 = 'd3 CONTROL convert-validate without the flag -> exit 0';
  IdE0 = 'e0 info --json: exit 0, JSON parsed';
  IdB1 = 'b1 exit 0 with and without the flag';
  IdB2 = 'b2 >= 2 progress lines on STDERR';
  IdB3 = 'b3 no progress line on STDOUT';
  IdB4 = 'b4 every progress line is one JSON object with exactly the documented keys, in order';
  IdB5 = 'b5 every progress line is 7-bit ASCII';
  IdB6 = 'b6 elapsed_s, classes_done and nodes are non-decreasing';
  IdB7 = 'b7 verb=proptree, class=the qname, max_depth=4, 0 <= depth <= 4';
  IdB8 = 'b8 STDOUT is still proptree/2 with the same node count as without the flag';
  IdB9 = 'b9 without the flag: no progress line on STDERR';
  IdF1 = 'f1 a progress line arrived while the default run was live, and it was killed';
  IdF2 = 'f2 PRAGMA integrity_check on the killed copy = ok';
  IdF3 = 'f3 proptree --no-write-back on the killed copy still answers';
  ProgFixSrc = '''
    unit ProgFix;

    interface

    uses
      Classes;

    type
      TInner = class(TPersistent)
      private
        FV: Integer;
      published
        property V: Integer read FV write FV;
      end;

      TMid = class(TPersistent)
      private
        FInner: TInner;
        FW: Integer;
      published
        property Inner: TInner read FInner write FInner;
        property W: Integer read FW write FW;
      end;

      TProgA = class(TComponent)
      private
        FMid: TMid;
      published
        property Mid: TMid read FMid write FMid;
      end;

      TProgB = class(TComponent)
      private
        FMid: TMid;
      published
        property Mid: TMid read FMid write FMid;
      end;

    implementation

    end.
    ''';
  ProgFormSrc = '''
    unit ProgForm;

    interface

    uses
      Classes, ProgFix;

    type
      TProgForm = class(TForm)
        a1: TProgA;
      end;

    implementation

    {$R *.dfm}

    end.
    ''';
  ProgDfm = '''
    object ProgForm: TProgForm
      object a1: TProgA
      end
    end
    ''';
  RunTimeoutMs = 900000;
  KillPollMs = 200;
  KillDeadlineMs = 180000;
  DepthB = 4;
  MinLines = 2;
  DepthF = 5;
  ExitUsage = 2;
  ExitUnknown = 3;

type
  /// The runner's Run: exit code and stdout+stderr.
  TRun = record
    Code: Integer;
    Out: string;
  end;

var
  GEng: string;
  GWork: string;

function RunArgs(const pArgs: TArray<string>): TRun;
begin
  var R: TDLProcResult:= TDLProcess.Run(GEng, pArgs, GWork, RunTimeoutMs);
  Result.Code:= R.ExitCode;
  Result.Out:= R.Both;
end;

// The runner's Json: the first open brace .. the last close brace, parsed (nil when none).
function CutJson(const pS: string): TJSONValue;
begin
  Result:= nil;
  var A: Integer:= pS.IndexOf('{');
  var B: Integer:= pS.LastIndexOf('}');
  if (A >= 0) and (B > A) then
    Result:= TJSONObject.ParseJSONValue(pS.Substring(A, B - A + 1));
end;

function Props(pJ: TJSONValue): Integer;
begin
  Result:= -1;
  if (pJ is TJSONObject) and (TJSONObject(pJ).GetValue('properties') is TJSONArray) then
    Result:= TJSONArray(TJSONObject(pJ).GetValue('properties')).Count;
end;

function StrOf(pO: TJSONValue; const pKey: string): string;
begin
  Result:= '';
  if (pO is TJSONObject) and (TJSONObject(pO).GetValue(pKey) <> nil) then
    Result:= TJSONObject(pO).GetValue(pKey).Value;
end;

function NumOf(pO: TJSONValue; const pKey: string): Double;
begin
  Result:= StrToFloatDef(StrOf(pO, pKey), -1, TFormatSettings.Invariant);
end;

function KeyList(pO: TJSONValue): string;
begin
  Result:= '';
  if pO is TJSONObject then
    for var P: TJSONPair in TJSONObject(pO) do
      Result:= Result + (if Result = '' then '' else ',') + P.JsonString.Value;
end;

function ProgressLines(const pText: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if L.Contains('"progress"') then
      Result:= Result + [L];
end;

procedure TDLT4fs13ProptreeProgressTest.ArmsAtoE(pFx: TC4Fx; const pEng: string);  // dl:ok unused-parameter@d784 -- REVIEWED 2026-12-09 DTEST4F: parameter kept so the arm procedure signature matches its sibling arms
begin
  pFx.Put('fx\ProgFix.pas', ProgFixSrc);
  pFx.Put('fx\ProgForm.pas', ProgFormSrc);
  pFx.Put('fx\ProgForm.dfm', ProgDfm);
  var Db: string:= TT4fDb.Guard(pFx.P('fx.sqlite'));
  var Ix: TRun:= RunArgs(['index', pFx.P('fx'), '--db', Db]);
  FRec.Add(IdFx, (Ix.Code = 0) and TFile.Exists(Db), 'exit=' + IntToStr(Ix.Code) + '; ' + Ix.Out);
  var Book: string:= pFx.P('b.rules');
  pFx.Put('b.rules', '#convert ProgFix.TProgA -> ProgFix.TProgB, ProgFix'#10'#link Mid.W <- Mid.W'#10);
  var Pt: TArray<string>:= ['proptree', '--qname', 'ProgFix.TProgA', '--no-write-back', '--json', '--db', Db];
  var Sc: TArray<string>:= ['convert-scaffold', '--from', 'ProgFix.TProgA', '--to', 'ProgFix.TProgB', '--db', Db];

  var D: TRun:= RunArgs(Pt);
  var Z: TRun:= RunArgs(Pt + ['--progress-interval', '0']);
  var J: TJSONValue:= CutJson(D.Out);
  FRec.Add(IdA1, (D.Code = 0) and (J <> nil), 'exit=' + IntToStr(D.Code) + ' ' + D.Out);
  J.Free;
  FRec.Add(IdA2, (Z.Code = 0) and (Z.Out = D.Out), 'exit=' + IntToStr(Z.Code) + ' ' + Z.Out);
  FRec.Add(IdA3, not D.Out.Contains('"progress"'), D.Out);
  D:= RunArgs(Sc);
  Z:= RunArgs(Sc + ['--progress-interval', '0']);
  FRec.Add(IdA4, (D.Code = 0) and TRegEx.IsMatch(D.Out, '#link Mid\.W <- Mid\.W'), 'exit=' + IntToStr(D.Code) + ' ' + D.Out);
  FRec.Add(IdA5, (Z.Code = 0) and (Z.Out = D.Out), 'exit=' + IntToStr(Z.Code) + ' ' + Z.Out);
  FRec.Add(IdA6, not D.Out.Contains('"progress"'), D.Out);
  Z:= RunArgs(Pt + ['--progress-interval', '5']);
  FRec.Add(IdA7, (Z.Code = 0) and (Z.Out = RunArgs(Pt).Out), 'exit=' + IntToStr(Z.Code) + ' ' + Z.Out);

  for var V: string in BadVals do
  begin
    var R: TRun:= RunArgs(Pt + ['--progress-interval', V]);
    FRec.Add('c1 proptree --progress-interval ' + V + ' -> exit 2 naming the flag', (R.Code = ExitUsage) and R.Out.Contains('--progress-interval'), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    R:= RunArgs(Sc + ['--progress-interval', V]);
    FRec.Add('c2 convert-scaffold --progress-interval ' + V + ' -> exit 2 naming the flag', (R.Code = ExitUsage) and R.Out.Contains('--progress-interval'), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
  end;

  var R: TRun:= RunArgs(['convert-apply', '--unit', pFx.P('fx\ProgForm.pas'), '--rules', Book, '--db', Db, '--progress-interval', '1']);
  FRec.Add(IdD1, (R.Code = ExitUnknown) and R.Out.Contains('unknown option --progress-interval') and not R.Out.Contains('"progress"'), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
  R:= RunArgs(['convert-validate', '--rules', Book, '--db', Db, '--progress-interval', '1']);
  FRec.Add(IdD2, (R.Code = ExitUnknown) and R.Out.Contains('unknown option --progress-interval') and not R.Out.Contains('"progress"'), 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
  R:= RunArgs(['convert-validate', '--rules', Book, '--db', Db]);
  FRec.Add(IdD3, R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);

  R:= RunArgs(['info', '--json']);
  var Inf: TJSONValue:= CutJson(R.Out);
  try
    FRec.Add(IdE0, (R.Code = 0) and (Inf <> nil), R.Out);
    for var K: string in CapKeys do
    begin
      var V: TJSONValue:= nil;
      if (Inf is TJSONObject) and (TJSONObject(Inf).GetValue('capabilities') is TJSONObject) then
        V:= TJSONObject(TJSONObject(Inf).GetValue('capabilities')).GetValue(K);
      FRec.Add('e1 capabilities.' + K + ' is [bool] true', (V is TJSONBool) and TJSONBool(V).AsBoolean, 'value=' + (if V = nil then '' else V.ToString));
    end;
  finally
    Inf.Free;
  end;
end;

{ Runs the engine until stderr holds pLines whole progress lines, then kills it; pErr = what stderr held. True = the lines came
  while the engine was still at work. }
function LiveUntil(pFx: TC4Fx; const pArgs: TArray<string>; pLines: Integer; out pErr: string): Boolean;
begin
  var Pipe: TT4fPipe:= TT4fPipe.Create(GEng, pArgs, pFx.Work);
  try
    var Start: TDateTime:= Now;
    var Line: string;
    var Seen: Boolean:= False;
    while (not Seen) and (not Pipe.WaitExit(0)) and (MilliSecondsBetween(Now, Start) < KillDeadlineMs) do
    begin
      Pipe.ReadLine(KillPollMs, Line);
      pErr:= Pipe.StdErr;
      pErr:= Copy(pErr, 1, pErr.LastIndexOf(#10) + 1); // a line that is still being written does not count
      Seen:= Length(ProgressLines(pErr)) >= pLines;
    end;
    Result:= Seen and not Pipe.WaitExit(0);
    if not Pipe.WaitExit(0) then
      Pipe.Kill;
  finally
    Pipe.Free;
  end;
end;

procedure TDLT4fs13ProptreeProgressTest.ArmB(pFx: TC4Fx);
begin
  var Lib: string:= TT3s5bLib.Path;
  // The progress lines (b2, b4 to b7) are read from a class whose tree builds much longer than two 1 s ticks, and that run
  // is killed at its second line: its document of 266 MB is never written. TFDQuery, the class of the finished runs (b1,
  // b3, b8, b9), is built in about 2 s on a fast PC, so the number of its lines says how fast the PC is, not what the flag does.
  var Base: TArray<string>:= ['proptree', '--qname', Qn, '--depth', IntToStr(DepthB), '--no-write-back', '--json', '--db', Lib];
  var W: TDLProcResult:= TDLProcess.Run(GEng, Base + ['--progress-interval', '1'], pFx.Work, RunTimeoutMs);
  var N: TDLProcResult:= TDLProcess.Run(GEng, Base, pFx.Work, RunTimeoutMs);
  var LongErr: string;
  LiveUntil(pFx, ['proptree', '--qname', QnLong, '--depth', IntToStr(DepthB), '--no-write-back', '--json', '--progress-interval', '1', '--db', Lib], MinLines, LongErr);
  var ErrLines: TArray<string>:= ProgressLines(LongErr);
  FRec.Add(IdB1, (W.ExitCode = 0) and (N.ExitCode = 0), 'with=' + IntToStr(W.ExitCode) + ' without=' + IntToStr(N.ExitCode));
  FRec.Add(IdB2, Length(ErrLines) >= MinLines, 'count=' + IntToStr(Length(ErrLines)) + ' ' + LongErr);
  FRec.Add(IdB3, not W.StdOut.Contains('"progress"'));
  var Parsed: TArray<TJSONValue>:= nil;
  var ShapeOk: Boolean:= True;
  var Bad: string:= '';
  try
    for var L: string in ErrLines do
    begin
      var O: TJSONValue:= TJSONObject.ParseJSONValue(L);
      if (O = nil) or (KeyList(O) <> 'progress') or (KeyList(TJSONObject(O).GetValue('progress')) <> Keys) then
      begin
        O.Free;
        ShapeOk:= False;
        Bad:= L;
        Break;
      end;
      Parsed:= Parsed + [O];
    end;
    FRec.Add(IdB4, ShapeOk and (Length(Parsed) = Length(ErrLines)), Bad);
    FRec.Add(IdB5, not TRegEx.IsMatch(string.Join('', ErrLines), '[^\x20-\x7E]'));
    var Mono: Boolean:= True;
    for var I: Integer:= 1 to High(Parsed) do
    begin
      var Cur: TJSONValue:= TJSONObject(Parsed[I]).GetValue('progress');
      var Prv: TJSONValue:= TJSONObject(Parsed[I - 1]).GetValue('progress');
      if (NumOf(Cur, 'elapsed_s') < NumOf(Prv, 'elapsed_s')) or (NumOf(Cur, 'classes_done') < NumOf(Prv, 'classes_done')) or (NumOf(Cur, 'nodes') < NumOf(Prv, 'nodes')) then
        Mono:= False;
    end;
    FRec.Add(IdB6, Mono);
    var First: TJSONValue:= nil;
    var DepthOk: Boolean:= True;
    for var P: TJSONValue in Parsed do
    begin
      var Pr: TJSONValue:= TJSONObject(P).GetValue('progress');
      if First = nil then
        First:= Pr;
      if (NumOf(Pr, 'depth') < 0) or (NumOf(Pr, 'depth') > DepthB) then
        DepthOk:= False;
    end;
    FRec.Add(IdB7, (First <> nil) and (StrOf(First, 'verb') = 'proptree') and (StrOf(First, 'class') = QnLong) and (Round(NumOf(First, 'max_depth')) = DepthB) and DepthOk, string.Join(' | ', ErrLines));
  finally
    for var P: TJSONValue in Parsed do
      P.Free;
  end;
  var Jw: TJSONValue:= CutJson(W.StdOut);
  var Jn: TJSONValue:= CutJson(N.StdOut);
  try
    var Cw: Integer:= Props(Jw);
    var Cn: Integer:= (if Jn = nil then -2 else Props(Jn));  // dl:ok magic-literal@d67d -- REVIEWED 2026-12-09 DTEST4F: numeric literal is the runner's own expected count / fixture value, kept verbatim for check-for-check parity
    FRec.Add(IdB8, (Jw <> nil) and (StrOf(Jw, 'schema') = 'proptree/2') and (Cw = Cn) and (Cw > 0), 'with=' + IntToStr(Cw) + ' without=' + IntToStr(Cn));
  finally
    Jw.Free;
    Jn.Free;
  end;
  FRec.Add(IdB9, Length(ProgressLines(N.StdErr)) = 0, 'count=' + IntToStr(Length(ProgressLines(N.StdErr))));
end;

procedure TDLT4fs13ProptreeProgressTest.ArmF(pFx: TC4Fx; const pEng: string);
begin
  var Copy: string:= TT4fDb.Guard(pFx.P('kill.sqlite'));
  TFile.Copy(TT3s5bLib.Path, Copy);
  var LiveErr: string;
  var Live: Boolean:= LiveUntil(pFx, ['proptree', '--qname', QnLong, '--depth', IntToStr(DepthF), '--refs-as-leaves', '--json', '--progress-interval', '1', '--db', Copy], 1, LiveErr);
  FRec.Add(IdF1, Live, 'stderr=' + LiveErr);
  var Ic: string:= '';
  try
    Ic:= TS8Sql.Scalar(Copy, 'PRAGMA integrity_check');
  except
    on E: Exception do
      Ic:= E.Message;
  end;
  FRec.Add(IdF2, Ic.Trim = 'ok', Ic);
  var R: TDLProcResult:= TDLProcess.Run(pEng, ['proptree', '--qname', Qn, '--depth', '1', '--refs-as-leaves', '--no-write-back', '--json', '--db', Copy], pFx.Work, RunTimeoutMs);
  var J: TJSONValue:= CutJson(R.StdOut);
  try
    FRec.Add(IdF3, (R.ExitCode = 0) and (J <> nil) and (Props(J) > 0), 'exit=' + IntToStr(R.ExitCode));
  finally
    J.Free;
  end;
  TFile.Delete(Copy);
end;

procedure TDLT4fs13ProptreeProgressTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-progress');
  try
    GEng:= TT3.Exe;
    GWork:= Fx.Work;
    ArmsAtoE(Fx, GEng);
    if TT3s5bLib.Available then
    begin
      ArmB(Fx);
      ArmF(Fx, GEng);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs13ProptreeProgressTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13ProptreeProgressTest.T1S13ProgressCheck(const pId: string);
begin
  if (pId[1] in ['b', 'f']) and not TT3s5bLib.Available then
  begin
    Assert.Pass('SKIPPED b/f: no platform library scratch copy (' + TT3s5bLib.Source + ')');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S13ProgressCheck', [IdFx, IdA1, IdA2, IdA3, IdA4, IdA5, IdA6, IdA7,
    'c1 proptree --progress-interval x -> exit 2 naming the flag', 'c2 convert-scaffold --progress-interval x -> exit 2 naming the flag',
    'c1 proptree --progress-interval -1 -> exit 2 naming the flag', 'c2 convert-scaffold --progress-interval -1 -> exit 2 naming the flag',
    'c1 proptree --progress-interval +3 -> exit 2 naming the flag', 'c2 convert-scaffold --progress-interval +3 -> exit 2 naming the flag',
    'c1 proptree --progress-interval $A -> exit 2 naming the flag', 'c2 convert-scaffold --progress-interval $A -> exit 2 naming the flag',
    'c1 proptree --progress-interval 1.5 -> exit 2 naming the flag', 'c2 convert-scaffold --progress-interval 1.5 -> exit 2 naming the flag',
    IdD1, IdD2, IdD3, IdE0,
    'e1 capabilities.book_depth is [bool] true', 'e1 capabilities.progress_lines is [bool] true',
    'e1 capabilities.lazy_validate is [bool] true', 'e1 capabilities.apply_unit_rules is [bool] true',
    IdB1, IdB2, IdB3, IdB4, IdB5, IdB6, IdB7, IdB8, IdB9, IdF1, IdF2, IdF3]);
  TDUnitX.RegisterTestFixture(TDLT4fs13ProptreeProgressTest);

end.
