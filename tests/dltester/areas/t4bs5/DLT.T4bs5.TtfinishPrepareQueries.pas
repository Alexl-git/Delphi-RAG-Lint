unit DLT.T4bs5.TtfinishPrepareQueries;

/// <summary>Twin of run_v152_TTFINISH_prepare_queries.ps1 (1.52 BK-TTFINISH U6): `repo gen-param-array --prepare-queries` on a copy of tests\fieldrepo\paramarray\prepproj -- control (no --prepare-queries: no-block, exit 1, nothing written), print (the INSERT params block, the preparation report on stderr, nothing written), plan (.dfm and .pas diffs, nothing written, --json prepare object).</summary>
/// <remarks>PARTIAL: 11 of the runner's 18 checks (control, print, plan). The apply and rollback arms (7 checks) are NOT twinned: --apply --project runs the compile gate, which builds the fixture with dcc (blocked for DTEST4B, handed to 4E/4F). Every case runs the spawned engine (DLT.T3s1.Common) on a fresh copy of the fixture. Category t4bs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_TTFINISH_prepare_queries.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs5')]
  TDLT4bs5TtfinishPrepareQueriesTest = class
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
    procedure T1TtfinishPrepareQueriesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4bs4.Common;

/// <summary>Copy of the fixture project in a scratch sub-folder.</summary>
/// <param name="pFx">The scratch folder.</param>
/// <param name="pName">Sub-folder name.</param>
/// <returns>The copy's path.</returns>
function NewCopy(pFx: TC4Fx; const pName: string): string;
begin
  Result:= pFx.P(pName);
  TDirectory.Copy(TT4s.Repo('tests\fieldrepo\paramarray\prepproj'), Result);
end;

/// <summary>SHA-256 over every file of a tree except build output (Win64 / Win32, backups, .res, .identcache).</summary>
/// <param name="pDir">The tree.</param>
/// <returns>name:hash;... in name order.</returns>
function HashOf(const pDir: string): string;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var F: string in TDirectory.GetFiles(pDir, '*', TSearchOption.soAllDirectories) do
      if not TT4s.Rx(F, '\\(Win64|Win32)\\|\.BCK|\.res$|\.identcache$') then
        L.Add(F);
    L.Sort(TComparer<string>.Construct(
      function(const pA, pB: string): Integer
      begin
        Result:= CompareText(pA, pB);
      end));
    Result:= '';
    for var F: string in L do
      Result:= Result + (if Result = '' then '' else ';') + TPath.GetFileName(F) + ':' + THashSHA2.GetHashStringFromFile(F);
  finally
    L.Free;
  end;
end;

procedure TDLT4bs5TtfinishPrepareQueriesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs5prep');
  try
    var W: string:= NewCopy(Fx, 'control');
    var H: string:= HashOf(W);
    var R: TDLProcResult:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uLoad.pas', '--plan']);
    FRec.Add('control: no --prepare-queries -> no-block, exit 1', (R.ExitCode = 1) and TT4s.Rx(R.StdErr, 'no-block'), 'exit ' + IntToStr(R.ExitCode) + ' err [' + R.StdErr + ']');
    FRec.Add('control: nothing written', HashOf(W) = H);
    W:= NewCopy(Fx, 'print');
    H:= HashOf(W);
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uLoad.pas', '--prepare-queries']);
    FRec.Add('print: exit 0', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + ' err [' + R.StdErr + ']');
    FRec.Add('print: block uses the INSERT params', TT4s.Rx(R.StdOut, 'parNEW_ID\s+= 0;') and TT4s.Rx(R.StdOut, 'parNEW_NAME\s+= 1;'), R.StdOut);
    FRec.Add('print: preparation reported', TT4s.Rx(R.StdErr, 'prepare-queries: qryFOLDERS; renamed updFOLDERS -> ZZZupdFOLDERS, SA1 -> ZZZSA1; 2 persistent field'), R.StdErr);
    FRec.Add('print: nothing written', HashOf(W) = H);
    W:= NewCopy(Fx, 'plan');
    H:= HashOf(W);
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uLoad.pas', '--prepare-queries', '--plan']);
    FRec.Add('plan: exit 0', R.ExitCode = 0, 'exit ' + IntToStr(R.ExitCode) + ' err [' + R.StdErr + ']');
    FRec.Add('plan: dfm diff', R.StdOut.Contains('--- a/uLoad.dfm') and R.StdOut.Contains('+    ObjectView = False') and R.StdOut.Contains('-    CachedUpdates = True') and
      R.StdOut.Contains('+  object ZZZupdFOLDERS: TFDUpdateSQL'), R.StdOut);
    FRec.Add('plan: pas diff', R.StdOut.Contains('--- a/uLoad.pas') and R.StdOut.Contains('-    qryFOLDERSID: TIntegerField;') and R.StdOut.Contains('+    ZZZSA1: TFDSchemaAdapter;') and
      R.StdOut.Contains('+{'), R.StdOut);
    FRec.Add('plan: nothing written', HashOf(W) = H);
    R:= TT3.Go(Fx, ['repo', 'gen-param-array', '--in', W + '\uLoad.pas', '--prepare-queries', '--plan', '--json']);
    var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
    try
      var Ok: Boolean:= False;
      if J <> nil then
      begin
        var Us: TJSONValue:= J.FindValue('units');
        if (Us is TJSONArray) and (TJSONArray(Us).Count > 0) then
        begin
          var Q: TJSONValue:= TJSONArray(Us).Items[0].FindValue('prepare.queries');
          var Rf: TJSONValue:= TJSONArray(Us).Items[0].FindValue('prepare.removed_fields');
          Ok:= (Q is TJSONArray) and (TJSONArray(Q).Count > 0) and (TJSONArray(Q).Items[0].Value = 'qryFOLDERS') and (Rf is TJSONArray) and (TJSONArray(Rf).Count = 2);
        end;
      end;
      FRec.Add('plan --json: prepare object', Ok, R.StdOut);
    finally
      J.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs5TtfinishPrepareQueriesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs5TtfinishPrepareQueriesTest.T1TtfinishPrepareQueriesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TtfinishPrepareQueriesCheck', ['control: no --prepare-queries -> no-block, exit 1', 'control: nothing written', 'print: exit 0',
    'print: block uses the INSERT params', 'print: preparation reported', 'print: nothing written', 'plan: exit 0', 'plan: dfm diff', 'plan: pas diff',
    'plan: nothing written', 'plan --json: prepare object']);
  TDUnitX.RegisterTestFixture(TDLT4bs5TtfinishPrepareQueriesTest);

end.
