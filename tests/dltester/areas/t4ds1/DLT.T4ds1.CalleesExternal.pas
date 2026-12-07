unit DLT.T4ds1.CalleesExternal;

/// <summary>Twin of run_find_callees_external.ps1: find-callees lists the LIBRARY callees of a routine: from the stored edge (project DB indexed with --library-db), from the oracle (library DB named at read time with a second --db or --library-db), and says what it could not see when no library is open.</summary>
/// <remarks>All 24 checks (1:1). Fixture tests\callresolve\fixtures\xtyped (xt_lib in lib\, xt_app and xt_app2 in app\). Every engine call is a spawned engine (TT3.Go) in a scratch folder. Category t4ds1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_find_callees_external.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds1')]
  TDLT4ds1CalleesExternalTest = class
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
    procedure T1CalleesExternalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.T4ds1.Common;

const
  WANT: array[0..2] of string = ('xt_lib.TLibStream.Read', 'xt_lib.TLibDefs.Add', 'xt_lib.TLibBase.Base');

/// <summary>The rows of `find-callees --qname xt_app.Go ... --json` (a bare array); nil root when absent.</summary>
function Callees(pFx: TC4Fx; const pArgs: array of string; out pRoot: TJSONValue): TArray<TJSONValue>;
begin
  Result:= nil;
  var A: TArray<string>:= ['find-callees', '--qname', 'xt_app.Go'];
  for var S: string in pArgs do
    A:= A + [S];
  A:= A + ['--json'];
  pRoot:= TT4.Parse(TT3.Go(pFx, A).StdOut);
  if pRoot is TJSONArray then
    for var R: TJSONValue in TJSONArray(pRoot) do
      Result:= Result + [R];
end;

/// <summary>Whether a row's boolean field external is true.</summary>
function IsExt(pRow: TJSONValue): Boolean;
begin
  Result:= TT4.Js(pRow, 'external') = 'true';
end;

/// <summary>Count of rows with the exact (case-sensitive) target and an optional via.</summary>
function CountTarget(const pRows: TArray<TJSONValue>; const pQ, pVia: string; pExtOnly, pNotExt: Boolean): Integer;  // dl:ok boolean-flag-parameter@50fc -- REVIEWED 2026-12-06 DTEST4D: helper mirrors the runner function signature; the flag selects one of two fixed arms of the same query
begin
  Result:= 0;
  for var R: TJSONValue in pRows do
    if (TT4.Js(R, 'target_qname') = pQ) and ((pVia = '') or (TT4.Js(R, 'via') = pVia)) and (not pExtOnly or IsExt(R)) and (not pNotExt or not IsExt(R)) then  // dl:ok boolean-expression-complexity@b814 -- REVIEWED 2026-12-06 DTEST4D: predicate transcribed one to one from the runner check; splitting it would hide the correspondence
      Inc(Result);
end;

/// <summary>Count of external rows whose target contains TOtherLib.</summary>
function CountOther(const pRows: TArray<TJSONValue>): Integer;
begin
  Result:= 0;
  for var R: TJSONValue in pRows do
    if IsExt(R) and TT4.Js(R, 'target_qname').Contains('TOtherLib') then
      Inc(Result);
end;

/// <summary>Count of external rows.</summary>
function CountExt(const pRows: TArray<TJSONValue>): Integer;
begin
  Result:= 0;
  for var R: TJSONValue in pRows do
    if IsExt(R) then
      Inc(Result);
end;

procedure TDLT4ds1CalleesExternalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds1fcext');
  var Roots: array[0..5] of TJSONValue;
  for var I: Integer:= 0 to High(Roots) do
    Roots[I]:= nil;
  try
    var Lib: string:= Fx.P('lib');
    var App: string:= Fx.P('app');
    TDirectory.CreateDirectory(Lib);
    TDirectory.CreateDirectory(App);
    var Src: string:= TDLPaths.Repo('tests\callresolve\fixtures\xtyped');
    TFile.Copy(TPath.Combine(Src, 'xt_lib.pas'), TPath.Combine(Lib, 'xt_lib.pas'), True);
    TFile.Copy(TPath.Combine(Src, 'xt_app.pas'), TPath.Combine(App, 'xt_app.pas'), True);
    TFile.Copy(TPath.Combine(Src, 'xt_app2.pas'), TPath.Combine(App, 'xt_app2.pas'), True);
    var LibDb: string:= Fx.P('lib.sqlite');
    var AppDb: string:= Fx.P('app.sqlite');
    var AppxDb: string:= Fx.P('appx.sqlite');
    FRec.Add('library index built', TT3.Go(Fx, ['index', Lib, '--db', LibDb]).ExitCode = 0);
    FRec.Add('app index built (no library)', TT3.Go(Fx, ['index', App, '--db', AppDb]).ExitCode = 0);
    FRec.Add('appx index built (--library-db)', TT3.Go(Fx, ['index', App, '--db', AppxDb, '--library-db', LibDb]).ExitCode = 0);

    var A: TArray<TJSONValue>:= Callees(Fx, ['--db', AppxDb], Roots[0]);
    for var Q: string in WANT do
      FRec.Add('appx: ' + Q + ' listed via edge', CountTarget(A, Q, 'edge', True, False) > 0);
    FRec.Add('appx: P4 xt_app.TAppStream.Own is a normal resolved callee', CountTarget(A, 'xt_app.TAppStream.Own', '', False, True) > 0);
    FRec.Add('appx CONTROL: TOtherLib.Add never listed', CountOther(A) = 0);
    var T: string:= TT3.Go(Fx, ['find-callees', '--qname', 'xt_app.Go', '--db', AppxDb]).Both;
    FRec.Add('appx: text marks the library callee "(library"', T.Contains('Read') and T.Contains('(library'), T);

    for var K: Integer:= 0 to 1 do
    begin
      var Flag: string:= (if K = 0 then '--db' else '--library-db');
      var O: TArray<TJSONValue>:= Callees(Fx, ['--db', AppDb, Flag, LibDb], Roots[1 + K]);
      for var Q: string in WANT do
        FRec.Add('oracle [' + Flag + ']: ' + Q + ' via oracle', CountTarget(O, Q, 'oracle', True, False) > 0);
      FRec.Add('oracle [' + Flag + ']: P4 still a normal resolved callee', CountTarget(O, 'xt_app.TAppStream.Own', '', False, True) > 0);
      FRec.Add('oracle [' + Flag + '] CONTROL: TOtherLib.Add never listed', CountOther(O) = 0);
    end;
    var TO_: string:= TT3.Go(Fx, ['find-callees', '--qname', 'xt_app.Go', '--db', AppDb, '--db', LibDb]).Both;
    FRec.Add('oracle: text marks "(library, resolved now)"', TO_.Contains('(library, resolved now)'), TO_);

    var N: TArray<TJSONValue>:= Callees(Fx, ['--db', AppDb], Roots[3]);
    FRec.Add('no library: no external rows', CountExt(N) = 0);
    FRec.Add('no library: P4 still a normal resolved callee', CountTarget(N, 'xt_app.TAppStream.Own', '', False, False) > 0);
    var TN: string:= TT3.Go(Fx, ['find-callees', '--qname', 'xt_app.Go', '--db', AppDb]).Both;
    var M: TMatch:= TRegEx.Match(TN, '(\d+) external \(library not open\)');
    FRec.Add('no library: text says "M external (library not open)" with M > 0', M.Success and (StrToIntDef(M.Groups[1].Value, 0) > 0), TN);
    FRec.Add('no library: text has no "(library," marker', not TN.Contains('(library,'));
  finally
    for var I: Integer:= 0 to High(Roots) do
      Roots[I].Free;
    Fx.Free;
  end;
end;

procedure TDLT4ds1CalleesExternalTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds1CalleesExternalTest.T1CalleesExternalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>Every check id in the order the runner prints them.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['library index built', 'app index built (no library)', 'appx index built (--library-db)'];
  for var Q: string in WANT do
    Result:= Result + ['appx: ' + Q + ' listed via edge'];
  Result:= Result + ['appx: P4 xt_app.TAppStream.Own is a normal resolved callee', 'appx CONTROL: TOtherLib.Add never listed', 'appx: text marks the library callee "(library"'];
  for var Flag: string in ['--db', '--library-db'] do
  begin
    for var Q: string in WANT do
      Result:= Result + ['oracle [' + Flag + ']: ' + Q + ' via oracle'];
    Result:= Result + ['oracle [' + Flag + ']: P4 still a normal resolved callee', 'oracle [' + Flag + '] CONTROL: TOtherLib.Add never listed'];
  end;
  Result:= Result + ['oracle: text marks "(library, resolved now)"', 'no library: no external rows', 'no library: P4 still a normal resolved callee',
    'no library: text says "M external (library not open)" with M > 0', 'no library: text has no "(library," marker'];
end;

initialization
  TC4Registry.Add('T1CalleesExternalCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4ds1CalleesExternalTest);

end.
