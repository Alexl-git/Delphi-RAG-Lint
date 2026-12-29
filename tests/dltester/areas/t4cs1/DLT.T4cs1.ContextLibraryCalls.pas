unit DLT.T4cs1.ContextLibraryCalls;

/// <summary>Twin of run_context_library_calls.ps1 (item 4 / plan task C3, RSV-R2, E-CONTEXT-LIBCALLS): `context --task "modify Go"` prints ONE line `Library calls: N (top: a, b, c)` and `--format json` carries library_calls {count, top, via} when the routine body holds N calls, with or without parentheses, whose refs.external_target is set (a project indexed with --library-db, via = stored); a project indexed without a library has no such line and no key; with --library-db the oracle binds receivers typed by name (via = oracle, stored refs not double counted, `none` opts out); with no --library-db the engine manifest's library section for the DB's platform is the default, and a section that does not target the platform, a project section named like a library, or the project DB itself is never opened.</summary>
/// <remarks>24 runner checks -> 24 tests, 1:1 (ids = the runner's Check names). Fixture tests\callresolve\fixtures\xtyped (xt_lib = library, xt_app + xt_app2 = project); the "library" is a scratch DB indexed from xt_lib, never a real library DB. Main calls are spawned hermetic engine calls; the manifest arms use a PRIVATE engine copy with its own drag-lint.json (DLT.T4cs1.Common EngineCopy). Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_context_library_calls.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1ContextLibraryCallsTest = class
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
    procedure T1LibCallsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4cs1.Common,
  DLT.TwinKit;

const
  ID_INDEXES = 'indexes built';
  ID_PRE = 'fixture precondition: Go has 6 external_target refs (plan C3)';
  ID_MD = 'appx: markdown has the Library calls line with N';
  ID_JCOUNT = 'appx: json carries library_calls.count';
  ID_JTOP = 'appx: json library_calls.top is a non-empty list';
  ID_ABSENT = 'app (no library): the line is ABSENT';
  ID_CONTROL = 'app CONTROL: the bundle still resolved Go';
  ID_NOKEY = 'app (no library): json has no library_calls key';
  ID_R2PRE = 'R2 precondition: find-callees binds some Go calls through the oracle';
  ID_R2MD = 'R2 app + --library-db: the Library calls line counts the oracle hits';
  ID_R2COUNT = 'R2 app + --library-db: json library_calls.count';
  ID_R2VIA = 'R2 app + --library-db: json library_calls.via is oracle';
  ID_R2STORED = 'R2 appx (stored external_target): json via is stored';
  ID_R2DOUBLE = 'R2 appx + --library-db: stored refs are not double counted';
  ID_R2NONE = 'R2 --library-db none: no oracle, no library_calls key';
  ID_DCOUNT = 'DEFAULT: no --library-db, the manifest library binds Go';
  ID_DVIA = 'DEFAULT: via is oracle';
  ID_DMD = 'DEFAULT: the markdown line is there';
  ID_OPTOUT = 'OPT-OUT: --library-db none keeps the stored-only answer';
  ID_PLAT = 'PLATFORM: no library DB for Win32, no key, no error';
  ID_PLATCTL = 'PLATFORM CONTROL: that bundle still resolved Go';
  ID_PLATSEC = 'PLATFORM: a section that does not target the platform is not opened';
  ID_KIND = 'KIND: a project section named like a library is not opened';
  ID_SELF = 'SELF: the project DB is never its own library';
  EXPECT_EXTERNAL = 8;  { 2.8: `S.Defs` in `S.Defs.Add('n')` calls a function of the library without parentheses;
                          2.11: Exit is the routine of the compiler, the library index shows that xt_lib declares none }
  COUNT_SQL = 'select r.name_text from refs r join symbols s on s.id = r.enclosing_symbol_id where s.qualified_name = ''xt_app.Go'' '
    + 'and (r.kind = ''call'' or r.external_kind = ''parenless-call'') and r.external_target is not null and r.external_target <> ''''';

/// <summary>The JSON text after the first brace of a mixed output, '' when there is none.</summary>
function JsonOf(const pText: string): string;
begin
  var B: Integer:= pText.IndexOf('{');
  Result:= (if B < 0 then '' else pText.Substring(B));
end;

/// <summary>The library_calls object of a context JSON: -1 when the key is absent, else its count; pVia / pTop are filled.</summary>
function LibCalls(const pJson: string; out pVia: string; out pTop: Integer): Integer;
begin
  Result:= -1;
  pVia:= '';
  pTop:= 0;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(JsonOf(pJson));
  try
    if J is TJSONObject then
    begin
      var L: TJSONValue:= TJSONObject(J).GetValue('library_calls');
      if L is TJSONObject then
      begin
        Result:= TJSONObject(L).GetValue<Integer>('count', 0);
        pVia:= TJSONObject(L).GetValue<string>('via', '');
        var T: TJSONValue:= TJSONObject(L).GetValue('top');
        if T is TJSONArray then
          pTop:= TJSONArray(T).Count;
      end;
    end;
  finally
    J.Free;
  end;
end;

/// <summary>True when the context JSON still resolved Go (the runner's PLATFORM CONTROL).</summary>
function ResolvedGo(const pJson: string): Boolean;
begin
  Result:= False;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(JsonOf(pJson));
  try
    if J is TJSONObject then
    begin
      var O: TJSONObject:= TJSONObject(J);
      var Resolved: TJSONValue:= O.GetValue('resolved');
      var NotFalse: Boolean:= not ((Resolved is TJSONBool) and not TJSONBool(Resolved).AsBoolean);
      var Names: string:= O.GetValue<string>('qname', '') + O.GetValue<string>('q_name', '') + O.GetValue<string>('target', '');
      Result:= NotFalse and TT4cs1.Rx(Names, 'Go');
    end;
  finally
    J.Free;
  end;
end;

procedure TDLT4cs1ContextLibraryCallsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1libcalls');
  try
    TDirectory.CreateDirectory(Fx.P('lib'));
    TDirectory.CreateDirectory(Fx.P('app'));
    TTwinKit.CopyOne(Fx, 'tests\callresolve\fixtures\xtyped\xt_lib.pas', 'lib');
    TTwinKit.CopyOne(Fx, 'tests\callresolve\fixtures\xtyped\xt_app.pas', 'app');
    TTwinKit.CopyOne(Fx, 'tests\callresolve\fixtures\xtyped\xt_app2.pas', 'app');
    var LibDb: string:= Fx.P('lib.sqlite');
    var App: string:= Fx.P('app.sqlite');
    var AppX: string:= Fx.P('appx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb], True);
    TT3.Go(Fx, ['index', Fx.P('app'), '--db', App], True);
    TT3.Go(Fx, ['index', Fx.P('app'), '--db', AppX, '--library-db', LibDb], True);
    FRec.Add(ID_INDEXES, TFile.Exists(LibDb) and TFile.Exists(App) and TFile.Exists(AppX));

    // expected N = refs with external_target inside Go, counted straight from the DB
    var N: Integer:= 0;
    var Q: string:= JsonOf(TT3.Go(Fx, ['sql', '--db', AppX, '--json', '--limit', '500', '--query', COUNT_SQL], True).StdOut);
    var QJ: TJSONValue:= TJSONObject.ParseJSONValue(Q);
    try
      if (QJ is TJSONObject) and (TJSONObject(QJ).GetValue('rows') is TJSONArray) then
        N:= TJSONArray(TJSONObject(QJ).GetValue('rows')).Count;
    finally
      QJ.Free;
    end;
    FRec.Add(ID_PRE, N = EXPECT_EXTERNAL, 'got ' + IntToStr(N));

    var Via: string;
    var Top: Integer;
    var Md: string:= TT3.Go(Fx, ['context', '--task', 'modify Go', '--db', AppX], True).Both;
    FRec.Add(ID_MD, TT4cs1.Rx(Md, '(?m)^Library calls: ' + IntToStr(N) + ' \(top: [^)]+\)\s*$'), Md);
    var Js: string:= TT3.Go(Fx, ['context', '--task', 'modify Go', '--db', AppX, '--format', 'json'], True).Both;
    var C1: Integer:= LibCalls(Js, Via, Top);
    var ViaAppx: string:= Via;
    FRec.Add(ID_JCOUNT, C1 = N, 'got ' + IntToStr(C1));
    FRec.Add(ID_JTOP, Top >= 1);

    var Md2: string:= TT3.Go(Fx, ['context', '--task', 'modify Go', '--db', App], True).Both;
    FRec.Add(ID_ABSENT, not TT4cs1.Rx(Md2, 'Library calls'));
    FRec.Add(ID_CONTROL, TT4cs1.Rx(Md2, '\bGo\b'));
    var Js2: string:= TT3.Go(Fx, ['context', '--task', 'modify Go', '--db', App, '--format', 'json'], True).Both;
    FRec.Add(ID_NOKEY, LibCalls(Js2, Via, Top) < 0);

    // RSV-R2: the opt-in oracle
    var Fc: string:= TT3.Go(Fx, ['find-callees', '--qname', 'xt_app.Go', '--db', App, '--library-db', LibDb], True).Both;
    var NOr: Integer:= TRegEx.Matches(Fc, '\(library, resolved now\)', [roIgnoreCase]).Count;
    FRec.Add(ID_R2PRE, (NOr >= 1) and (NOr < N), 'oracle=' + IntToStr(NOr) + ' stored=' + IntToStr(N));
    var Mo: string:= TT3.Go(Fx, ['context', '--task', 'modify Go', '--db', App, '--library-db', LibDb], True).Both;
    FRec.Add(ID_R2MD, TT4cs1.Rx(Mo, '(?m)^Library calls: ' + IntToStr(NOr) + ' \(top: [^)]+\)\s*$'), Mo);
    var Jo: string:= TT3.Go(Fx, ['context', '--task', 'modify Go', '--db', App, '--library-db', LibDb, '--format', 'json'], True).Both;
    var C2: Integer:= LibCalls(Jo, Via, Top);
    FRec.Add(ID_R2COUNT, C2 = NOr, 'got ' + IntToStr(C2));
    FRec.Add(ID_R2VIA, Via = 'oracle', 'got ' + Via);
    FRec.Add(ID_R2STORED, ViaAppx = 'stored', 'got ' + ViaAppx);
    var Jx: string:= TT3.Go(Fx, ['context', '--task', 'modify Go', '--db', AppX, '--library-db', LibDb, '--format', 'json'], True).Both;
    var C3: Integer:= LibCalls(Jx, Via, Top);
    FRec.Add(ID_R2DOUBLE, C3 = N, 'got ' + IntToStr(C3));
    var Jn: string:= TT3.Go(Fx, ['context', '--task', 'modify Go', '--db', App, '--library-db', 'none', '--format', 'json'], True).Both;
    FRec.Add(ID_R2NONE, LibCalls(Jn, Via, Top) < 0);

    // E-CONTEXT-LIBCALLS: the manifest library is the default; a private engine copy with its own manifest
    var Eng: string:= TT4cs1.EngineCopy(Fx, 'engine');
    TFile.Copy(LibDb, Fx.P('lib-Win64.sqlite'), True);
    TFile.Copy(LibDb, Fx.P('fixed.sqlite'), True);
    var SetManifest: TProc<string>:=
      procedure(pSections: string)
      begin
        TFile.WriteAllText(ExtractFileDir(Eng) + '\drag-lint.json',
          '{"settings":{"defaultPlatform":"Win64"},"indexes":{"outDir":"' + Fx.Work.Replace('\', '\\') + '","sections":[' + pSections + ']}}', TEncoding.ASCII);
      end;
    var CtxJson: TFunc<TArray<string>, string>:=
      function(pExtra: TArray<string>): string
      begin
        var A: TArray<string>:= ['context', '--task', 'modify Go', '--db', App, '--format', 'json'];
        Result:= TDLProcess.Run(Eng, A + pExtra, Fx.Work).StdOut;
      end;
    SetManifest('{"name":"Library","db":"lib-{platform}.sqlite","source":"registry-libraries","platforms":["Win32","Win64"]}');
    var D1: string:= CtxJson(['--platform', 'Win64']);
    var CD: Integer:= LibCalls(D1, Via, Top);
    FRec.Add(ID_DCOUNT, CD = NOr, 'got ' + IntToStr(CD) + ', want ' + IntToStr(NOr));
    FRec.Add(ID_DVIA, Via = 'oracle', 'got ' + Via);
    var Dm: string:= TDLProcess.Run(Eng, ['context', '--task', 'modify Go', '--db', App, '--platform', 'Win64'], Fx.Work).Both;
    FRec.Add(ID_DMD, TT4cs1.Rx(Dm, '(?m)^Library calls: ' + IntToStr(NOr) + ' \(top: [^)]+\)\s*$'));
    FRec.Add(ID_OPTOUT, LibCalls(CtxJson(['--platform', 'Win64', '--library-db', 'none']), Via, Top) < 0);
    var D3: string:= CtxJson(['--platform', 'Win32']);
    FRec.Add(ID_PLAT, LibCalls(D3, Via, Top) < 0);
    FRec.Add(ID_PLATCTL, ResolvedGo(D3));
    SetManifest('{"name":"Library","db":"fixed.sqlite","source":"registry-libraries","platforms":["Win32"]}');
    FRec.Add(ID_PLATSEC, LibCalls(CtxJson(['--platform', 'Win64']), Via, Top) < 0);
    SetManifest('{"name":"Lib-ish","db":"lib-Win64.sqlite","include":["C:\\TEMP\\no-such-folder"]}');
    FRec.Add(ID_KIND, LibCalls(CtxJson(['--platform', 'Win64']), Via, Top) < 0);
    SetManifest('{"name":"Library","db":"app.sqlite","source":"registry-libraries","platforms":["Win64"]}');
    FRec.Add(ID_SELF, LibCalls(CtxJson(['--platform', 'Win64']), Via, Top) < 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1ContextLibraryCallsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1ContextLibraryCallsTest.T1LibCallsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LibCallsCheck', [ID_INDEXES, ID_PRE, ID_MD, ID_JCOUNT, ID_JTOP, ID_ABSENT, ID_CONTROL, ID_NOKEY, ID_R2PRE, ID_R2MD,
    ID_R2COUNT, ID_R2VIA, ID_R2STORED, ID_R2DOUBLE, ID_R2NONE, ID_DCOUNT, ID_DVIA, ID_DMD, ID_OPTOUT, ID_PLAT, ID_PLATCTL, ID_PLATSEC,
    ID_KIND, ID_SELF]);
  TDUnitX.RegisterTestFixture(TDLT4cs1ContextLibraryCallsTest);

end.
