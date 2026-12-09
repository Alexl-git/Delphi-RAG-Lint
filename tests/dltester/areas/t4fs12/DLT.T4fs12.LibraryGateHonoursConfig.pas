unit DLT.T4fs12.LibraryGateHonoursConfig;

/// <summary>Twin of run_library_gate_honours_config.ps1 (LIBRARY-GATE-IGNORES-CONFIG): `index --all --config manifest` evaluates the library gate against THAT manifest, not the engine directory's drag-lint.json. Hermetic engine copy whose own drag-lint.json is a stub without a Library section; (a) with --config the run reports no "library: PENDING", the marker is state=bound and external_target &gt; 0; (b) the positive control without --config is pending with external_target = 0.</summary>
/// <remarks>Twin of run_library_gate_honours_config.ps1, check for check: 7 labels. Scratch folders only; the library DB is indexed from the xtyped fixture, never a real DB. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_library_gate_honours_config.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12LibraryGateHonoursConfigTest = class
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
    procedure T1LibraryGateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T3s1.Common,
  DLT.WorkDir,
  DLT.T4fs12.H2Common;

const
  LabLib = 'library index built';
  LabProj = 'project DB built';
  LabAPending = 'a: no "library: PENDING" with --config';
  LabABound = 'a: marker state=bound';
  LabAExt = 'a: external_target > 0';
  LabBPending = 'b control: without --config the stub engine json cannot see the library (pending)';
  LabBExt = 'b control: external_target = 0';
  ExtCount = 'select count(*) from refs where external_target is not null and external_target <> ''''';
  DetailLen = 300;

procedure TDLT4fs12LibraryGateHonoursConfigTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var L: TH12Layout:= TH12.XtLayout('t4fs12-libcfg');
  try
    var Exe: string:= TH12.NewEngine(TT3.Exe, L.Eng, '');
    var O: string:= L.Out.Replace('\', '/');
    var A: string:= L.App.Replace('\', '/');
    var Sect: string:= '    { "name": "ProjOn", "db": "projon.sqlite", "include": ["' + A + '/App.dpr"], "libraryResolve": true }'#10;
    TH12.Ascii(TPath.Combine(L.Eng, 'drag-lint.json'),
      '{ "settings": { "defaultPlatform": "Win64", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "' + O + '", "sections": [ ' + Sect.TrimLeft + ' ] } }'#10);
    var Cfg: string:= TPath.Combine(L.Root, 'real.json');
    TH12.Ascii(Cfg,
      '{ "settings": { "defaultPlatform": "Win64", "maxJobs": 1 },'#10 +
      '  "indexes": { "outDir": "' + O + '", "sections": ['#10 +
      '    { "name": "Library", "db": "library-{platform}.sqlite", "source": "registry-libraries", "platforms": ["Win64"] },'#10 +
      '    ' + Sect.TrimLeft + ' ] } }'#10);
    var ProjOn: string:= TPath.Combine(L.Out, 'projon.sqlite');
    var LibDb: string:= TPath.Combine(L.Out, 'library-Win64.sqlite');
    var Code: Integer;
    TH12.Both(Exe, ['index', L.Lib, '--db', LibDb, '--platform', 'Win64'], L.Cwd, Code);
    FRec.Add(LabLib, TFile.Exists(LibDb));
    var Txt: string:= TH12.Both(Exe, ['index', '--all', '--config', Cfg, '--only', 'ProjOn'], L.Cwd, Code);
    FRec.Add(LabProj, TFile.Exists(ProjOn), Copy(Txt, 1, DetailLen));
    FRec.Add(LabAPending, not TH12.Match(Txt, 'library: PENDING'), Copy(Txt, 1, DetailLen));
    var M: string:= TH12.Out(Exe, ['sql', '--db', ProjOn, '--json', '--query', 'select value from schema_meta where key = ''library_resolve_state'''], L.Cwd);
    FRec.Add(LabABound, TH12.Match(M, 'bound'), M);
    FRec.Add(LabAExt, TH12.Num(Exe, ProjOn, ExtCount, L.Cwd) > 0);
    TFile.Delete(ProjOn);
    var Txt2: string:= TH12.Both(Exe, ['index', '--all', '--only', 'ProjOn'], L.Cwd, Code);
    FRec.Add(LabBPending, TH12.Match(Txt2, 'library: PENDING|NOT READY'), Copy(Txt2, 1, DetailLen));
    FRec.Add(LabBExt, TH12.Num(Exe, ProjOn, ExtCount, L.Cwd) = 0);
  finally
    TDLWorkDir.Drop(L.Root);
  end;
end;

procedure TDLT4fs12LibraryGateHonoursConfigTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12LibraryGateHonoursConfigTest.T1LibraryGateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LibraryGateCheck', [LabLib, LabProj, LabAPending, LabABound, LabAExt, LabBPending, LabBExt]);
  TDUnitX.RegisterTestFixture(TDLT4fs12LibraryGateHonoursConfigTest);

end.
