unit DLT.T4fs12.LibraryResolveKey;

/// <summary>Twin of run_library_resolve_key.ps1 (item 4, untypable receivers): the per-section manifest key "libraryResolve" (default FALSE) lets `index --all` / `index --project` open the platform library index as an extra store for the call-resolve pass, so a value receiver typed by name binds to refs.external_target without --library-db. Default OFF opens no library and binds nothing; ON (index --all --only, then index --project) opens "+ library-db ...library-Win64.sqlite" and binds; an explicit --library-db wins (opened exactly once).</summary>
/// <remarks>Twin of run_library_resolve_key.ps1, check for check: 10 labels. Hermetic engine copy with its own drag-lint.json on scratch folders; the library DB is indexed from the xtyped fixture, never a real DB. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_library_resolve_key.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12LibraryResolveKeyTest = class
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
    procedure T1LibraryResolveKeyCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.WorkDir,
  DLT.T4fs12.H2Common;

const
  LabLib = 'library index built at the manifest library path';
  LabOffIdx = 'AppOff: section indexed';
  LabOffNo = 'OFF: no library opened';
  LabOffNull = 'OFF: external_target NULL on every row';
  LabOnIdx = 'AppOn: section indexed';
  LabAllOpen = 'ON (--all): the platform library is opened';
  LabAllBind = 'ON (--all): sites bind (external_target filled)';
  LabProjOpen = 'ON (--project): the platform library is opened';
  LabProjBind = 'ON (--project): sites bind (external_target filled)';
  LabExplicit = 'explicit --library-db: opened once, not twice';
  OpenRx = '\+ library-db .*library-Win64\.sqlite';
  ExtCount = 'select count(*) from refs where external_target is not null and external_target <> ''''  ';
  DetailLen = 300;

procedure TDLT4fs12LibraryResolveKeyTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var L: TH12Layout:= TH12.XtLayout('t4fs12-libkey');
  try
    var Exe: string:= TH12.NewEngine(TT3.Exe, L.Eng, '');
    var O: string:= L.Out.Replace('\', '/');
    var A: string:= L.App.Replace('\', '/');
    TH12.Ascii(TPath.Combine(L.Eng, 'drag-lint.json'),
      '{'#10'  "settings": { "defaultPlatform": "Win64", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "' + O + '", "sections": ['#10 +
      '    { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win64"] },'#10 +
      '    { "name": "AppOff", "db": "appoff.sqlite", "include": ["' + A + '"] },'#10 +
      '    { "name": "AppOn",  "db": "appon.sqlite",  "include": ["' + A + '"], "libraryResolve": true },'#10 +
      '    { "name": "ProjOn", "db": "projon.sqlite", "include": ["' + A + '/App.dpr"], "libraryResolve": true }'#10 +
      '  ] }'#10'}'#10);
    var LibDb: string:= TPath.Combine(L.Out, 'library-Win64.sqlite');
    var Code: Integer;
    TH12.Both(Exe, ['index', L.Lib, '--db', LibDb, '--platform', 'Win64'], L.Cwd, Code);
    FRec.Add(LabLib, TFile.Exists(LibDb) and (Code = 0));

    var Txt: string:= TH12.Both(Exe, ['index', '--all', '--only', 'AppOff'], L.Cwd, Code);
    var OffDb: string:= TPath.Combine(L.Out, 'appoff.sqlite');
    FRec.Add(LabOffIdx, TFile.Exists(OffDb), Copy(Txt, 1, DetailLen));
    FRec.Add(LabOffNo, not TH12.Match(Txt, '\+ library-db'), Copy(Txt, 1, DetailLen));
    FRec.Add(LabOffNull, TH12.Num(Exe, OffDb, ExtCount, L.Cwd) = 0);

    Txt:= TH12.Both(Exe, ['index', '--all', '--only', 'AppOn'], L.Cwd, Code);
    var OnDb: string:= TPath.Combine(L.Out, 'appon.sqlite');
    FRec.Add(LabOnIdx, TFile.Exists(OnDb), Copy(Txt, 1, DetailLen));
    FRec.Add(LabAllOpen, TH12.Match(Txt, OpenRx), Copy(Txt, 1, DetailLen));
    FRec.Add(LabAllBind, TH12.Num(Exe, OnDb, ExtCount, L.Cwd) > 0);

    var Dpr: string:= TPath.Combine(L.App, 'App.dpr');
    Txt:= TH12.Both(Exe, ['index', '--project', Dpr], L.Cwd, Code);
    FRec.Add(LabProjOpen, TH12.Match(Txt, OpenRx), Copy(Txt, 1, DetailLen));
    FRec.Add(LabProjBind, TH12.Num(Exe, TPath.Combine(L.Out, 'projon.sqlite'), ExtCount, L.Cwd) > 0);

    Txt:= TH12.Both(Exe, ['index', '--project', Dpr, '--library-db', LibDb, '--resolve-only'], L.Cwd, Code);
    FRec.Add(LabExplicit, TH12.Cnt(Txt, '\+ library-db') = 1, Copy(Txt, 1, DetailLen));
  finally
    TDLWorkDir.Drop(L.Root);
  end;
end;

procedure TDLT4fs12LibraryResolveKeyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12LibraryResolveKeyTest.T1LibraryResolveKeyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LibraryResolveKeyCheck', [LabLib, LabOffIdx, LabOffNo, LabOffNull, LabOnIdx, LabAllOpen, LabAllBind, LabProjOpen, LabProjBind, LabExplicit]);
  TDUnitX.RegisterTestFixture(TDLT4fs12LibraryResolveKeyTest);

end.
