unit DLT.T4fs12.IndexAllLibraryFirst;

/// <summary>Twin of run_index_all_library_first.ps1: `index --all` runs library sections BEFORE project sections, and a project section binds the library of ITS OWN platform (plan 2026-10-28 library-first-resolve s.2.6, lf-order). A manifest lists two project sections before its registry-libraries section; the dry run (text and --json) must plan the library first, `--only` must not delay a project, a closure section whose .dproj says Win64 opens library-Win64 under a Win32 manifest default, an explicit --platform wins, and an unknown platform prints one visible NOTE.</summary>
/// <remarks>Twin of run_index_all_library_first.ps1. 11 checks as the runner, same order and conditions. The engine runs from a private COPY with its OWN drag-lint.json from a neutral working directory; the library DBs are tiny fixtures built in the scratch folder, no real DB is read or written. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_all_library_first.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12IndexAllLibraryFirstTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1IndexAllLibraryFirstCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T4fs12.Common;

const
  IdBuilt = 'fixture libraries built';
  IdPlanned = 'dry-run: all three sections planned';
  IdOrder = 'dry-run (text): library listed before both project sections';
  IdJson = 'dry-run (json): first section is the library';
  IdOnly = '--only <project>: not delayed, planned alone';
  IdW64 = 'Win64 .dproj: library-Win64 is opened';
  IdNoW32 = 'Win64 .dproj: library-Win32 is NOT opened';
  IdExplicit = 'explicit --platform Win32 wins over the .dproj';
  IdPreWalk = 'explicit --platform Win32: the pre-walk library: line names library-Win32 too';
  IdNote = 'unknown platform: a visible NOTE names the section';
  IdNoNote = 'known platform: no such NOTE';
  FixDir = 'tests\callresolve\fixtures\xtyped';
  AppDpr = 'program App;'#10#10'uses'#10'  xt_app in ''xt_app.pas'','#10'  xt_app2 in ''xt_app2.pas'';'#10#10'begin'#10'end.'#10;
  AppDproj = '<Project><PropertyGroup><Platform Condition="''$(Platform)''==''''">Win64</Platform></PropertyGroup></Project>'#10;

function Crlf(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10).Replace(#10, #13#10);
end;

function Fwd(const pPath: string): string;
begin
  Result:= pPath.Replace('\', '/');
end;

function Rx(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure TDLT4fs12IndexAllLibraryFirstTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-libfirst');
  try
    var Fix: string:= TDLPaths.Repo(FixDir);
    var Eng: string:= Fx.P('eng');
    var OutDir: string:= Fx.P('out');
    var Lib: string:= Fx.P('lib');
    var App64: string:= Fx.P('app64');
    var AppNo: string:= Fx.P('appno');
    var Cwd: string:= Fx.P('cwd');
    for var D: string in [OutDir, Lib, App64, AppNo, Cwd] do
      TDirectory.CreateDirectory(D);
    var Exe: string:= TT4s12.EngineCopy(Eng);
    TFile.Copy(TPath.Combine(Fix, 'xt_lib.pas'), TPath.Combine(Lib, 'xt_lib.pas'), True);
    for var A: string in [App64, AppNo] do
    begin
      TFile.Copy(TPath.Combine(Fix, 'xt_app.pas'), TPath.Combine(A, 'xt_app.pas'), True);
      TFile.Copy(TPath.Combine(Fix, 'xt_app2.pas'), TPath.Combine(A, 'xt_app2.pas'), True);
      TFile.WriteAllText(TPath.Combine(A, 'App.dpr'), Crlf(AppDpr), TEncoding.ASCII);
    end;
    TFile.WriteAllText(TPath.Combine(App64, 'App.dproj'), Crlf(AppDproj), TEncoding.ASCII);

    // project sections are listed BEFORE the library section on purpose
    TT4s12.WriteManifest(Eng, '{'#10'  "settings": { "defaultPlatform": "Win32", "maxJobs": 1 },'#10'  "indexes": { "outDir": "' + Fwd(OutDir) + '", "sections": ['#10 +
      '    { "name": "Proj64", "db": "proj64.sqlite", "include": ["' + Fwd(App64) + '/App.dpr"], "libraryResolve": true },'#10 +
      '    { "name": "ProjNo",  "db": "projno.sqlite",  "include": ["' + Fwd(AppNo) + '/App.dpr"], "libraryResolve": true },'#10 +
      '    { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win32","Win64"] }'#10'  ] }'#10'}'#10);

    // --platform per DB: the readiness probe checks the library's plat= stamp
    for var P: string in ['Win32', 'Win64'] do
      TT4s12.Go(Exe, Cwd, ['index', Lib, '--db', TPath.Combine(OutDir, 'library-' + P + '.sqlite'), '--platform', P]);
    FRec.Add(IdBuilt, TFile.Exists(TPath.Combine(OutDir, 'library-Win32.sqlite')) and TFile.Exists(TPath.Combine(OutDir, 'library-Win64.sqlite')), OutDir);

    // 1. ORDER
    var Text: TDLProcResult:= TT4s12.Go(Exe, Cwd, ['index', '--all', '--dry-run']);
    var Txt: string:= Text.StdOut + Text.StdErr;
    var ILib: Integer:= Txt.IndexOf('[Library[');
    var IP64: Integer:= Txt.IndexOf('[Proj64]');
    var IPNo: Integer:= Txt.IndexOf('[ProjNo]');
    FRec.Add(IdPlanned, (ILib >= 0) and (IP64 >= 0) and (IPNo >= 0), Txt);
    FRec.Add(IdOrder, (ILib >= 0) and (ILib < IP64) and (ILib < IPNo), Txt);
    var JText: string:= TT4s12.Go(Exe, Cwd, ['index', '--all', '--dry-run', '--json']).StdOut;
    var Names: TArray<string>:= nil;
    var J: TJSONValue:= TJSONObject.ParseJSONValue(JText.Substring(JText.IndexOf('{')));
    try
      for var S: TJSONObject in C4Objs(J, 'sections') do
        Names:= Names + [C4Str(S, 'name')];
    finally
      J.Free;
    end;
    FRec.Add(IdJson, (Length(Names) >= 3) and SameText(Names[0], 'Library'), string.Join(',', Names));  // dl:ok magic-literal@5132 -- REVIEWED 2026-12-09 DTEST4F: fixture literal copied from the runner check
    Text:= TT4s12.Go(Exe, Cwd, ['index', '--all', '--dry-run', '--only', 'Proj64']);
    Txt:= Text.StdOut + Text.StdErr;
    FRec.Add(IdOnly, Rx(Txt, '\[Proj64\]') and (not Rx(Txt, '\[Library\[')), Txt);

    // 2. PLATFORM from the .dproj (manifest default is Win32)
    Text:= TT4s12.Go(Exe, Cwd, ['index', '--all', '--only', 'Proj64']);
    Txt:= Text.StdOut + Text.StdErr;
    FRec.Add(IdW64, Rx(Txt, '\+ library-db .*library-Win64\.sqlite'), Txt);
    FRec.Add(IdNoW32, not Rx(Txt, 'library-Win32\.sqlite'), Txt);

    // 3. explicit --platform wins
    Text:= TT4s12.Go(Exe, Cwd, ['index', '--all', '--only', 'Proj64', '--platform', 'Win32', '--force-reparse']);
    Txt:= Text.StdOut + Text.StdErr;
    FRec.Add(IdExplicit, Rx(Txt, '\+ library-db .*library-Win32\.sqlite'), Txt);
    FRec.Add(IdPreWalk, Rx(Txt, '(?m)^library: .*library-Win32\.sqlite') and (not Rx(Txt, '(?m)^library: .*library-Win64\.sqlite')), Txt);

    // 4. unknown platform -> visible NOTE
    Text:= TT4s12.Go(Exe, Cwd, ['index', '--all', '--only', 'ProjNo']);
    Txt:= Text.StdOut + Text.StdErr;
    FRec.Add(IdNote, Rx(Txt, 'NOTE: platform of section "ProjNo" is unknown'), Txt);
    Text:= TT4s12.Go(Exe, Cwd, ['index', '--all', '--only', 'Proj64', '--force-reparse']);
    FRec.Add(IdNoNote, not Rx(Text.StdOut + Text.StdErr, 'is unknown'), Text.StdOut + Text.StdErr);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs12IndexAllLibraryFirstTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12IndexAllLibraryFirstTest.T1IndexAllLibraryFirstCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IndexAllLibraryFirstCheck', [IdBuilt, IdPlanned, IdOrder, IdJson, IdOnly, IdW64, IdNoW32, IdExplicit, IdPreWalk, IdNote, IdNoNote]);
  TDUnitX.RegisterTestFixture(TDLT4fs12IndexAllLibraryFirstTest);

end.
