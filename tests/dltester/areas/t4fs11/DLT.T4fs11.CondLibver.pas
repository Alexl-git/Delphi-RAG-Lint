unit DLT.T4fs11.CondLibver;

/// <summary>Twin of run_cond_libver.ps1 (COND-LIBVER, 1.67): the library index is named per platform AND compiler, library-Platform-Compiler.sqlite, and the legacy name stays an alias until `migrate-dbs --apply`: the {compiler} token expands in the plan (A), a section pinned to Studio 23.0 resolves the D12 name and is skipped (B), only the legacy file on disk resolves to the legacy path plus a NOTE (C), migrate-dbs renames without changing a byte (D), both files on disk make the fresh name win (E), and the shipped manifests use the template (F).</summary>
/// <remarks>Twin of run_cond_libver.ps1, check for check: 17 labels. Fixture only (a scratch manifest plus stand-in files; no library DB is read or written). Engine calls run in a neutral scratch working folder with --config naming the scratch manifest; F reads the two checked-in manifests under third_party read-only. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cond_libver.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11CondLibverTest = class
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
    procedure T1CondLibverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs11.H2Common;

const
  LabA0 = 'A0 the dry run printed a plan JSON';
  LabA1 = 'A  Library db = library-Win32-D13.sqlite';
  LabA2 = 'A  Library compiler = D13, skip_build false';
  LabB1 = 'B  pinned section db = libold-Win32-D12.sqlite';
  LabB2 = 'B  pinned section skip_build true';
  LabB3 = 'B  text dry run builds 1 section (the D12 one is skipped)';
  LabC1 = 'C  resolve-dbs returns the legacy path';
  LabC2 = 'C  resolve-dbs says it is the legacy name (NOTE ... legacy name)';
  LabC3 = 'C  resolve-dbs does not list the fresh name as a file';
  LabD1 = 'D  migrate-dbs dry run names the rename and touches nothing';
  LabD2 = 'D  migrate-dbs --apply exits 0';
  LabD3 = 'D  legacy file gone, fresh file present, bytes identical';
  LabD4 = 'D  resolve-dbs now returns the fresh name, no NOTE';
  LabE1 = 'E  both files: fresh name returned, legacy name absent from the answer, no NOTE';
  LabE2 = 'E  both files: the legacy file is untouched';
  LabF1 = 'F  shipped dll-win32 manifest names library-{platform}-{compiler}.sqlite';
  LabF2 = 'F  shipped dll-win64 manifest names library-{platform}-{compiler}.sqlite';
  Template = 'library-{platform}-{compiler}.sqlite';
  DetailLen = 300;
  LegacyFirst = 1;
  LegacyLast = 64;
  BothFirst = 9;
  BothLast = 40;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

function RangeBytes(pFrom, pTo: Byte): TBytes;
begin
  SetLength(Result, pTo - pFrom + 1);
  for var I: Integer:= 0 to High(Result) do
    Result[I]:= pFrom + I;
end;

function HasLineEqual(const pText, pLine: string): Boolean;
begin
  Result:= False;
  for var L: string in TH2.Lines(pText) do
    if SameText(L, pLine) then
      Exit(True);
end;

function IsFalse(pJ: TJSONValue; const pKey: string): Boolean;
begin
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pKey));
  Result:= V is TJSONFalse;
end;

function IsTrue(pJ: TJSONValue; const pKey: string): Boolean;
begin
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pKey));
  Result:= V is TJSONTrue;
end;

function SectionNamed(pPlan: TJSONValue; const pName: string): TJSONObject;
begin
  Result:= nil;
  var Arr: TJSONValue:= (if pPlan = nil then nil else pPlan.FindValue('sections'));
  if Arr is TJSONArray then
    for var E: TJSONValue in TJSONArray(Arr) do
      if (E is TJSONObject) and SameText(TH2.Str(E, 'name'), pName) then
        Exit(TJSONObject(E));
end;

procedure TDLT4fs11CondLibverTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-condlibver');
  try
    var OutDir: string:= Fx.P('out');
    var SrcDir: string:= Fx.P('src');
    TDirectory.CreateDirectory(OutDir);
    TDirectory.CreateDirectory(SrcDir);
    TDirectory.CreateDirectory(Fx.P('neutral'));
    Fx.Cwd:= Fx.P('neutral');
    var OutJ: string:= OutDir.Replace('\', '/');
    var SrcJ: string:= SrcDir.Replace('\', '/');
    var Cfg: string:= Fx.P('drag-lint.json');
    var Mf: string:= '{ "indexes": { "outDir": "' + OutJ + '", "sections": [ ' +
      '{ "name": "Library", "source": "registry-libraries", "db": "library-{platform}-{compiler}.sqlite", "platforms": ["Win32"], "include": ["' + SrcJ + '"] }, ' +
      '{ "name": "LibraryOld", "source": "registry-libraries", "studio": "23.0", "db": "libold-{platform}-{compiler}.sqlite", "platforms": ["Win32"], "include": ["' + SrcJ + '"] } ] } }';
    TFile.WriteAllText(Cfg, Mf, TEncoding.ASCII);
    var Fresh: string:= TPath.Combine(OutDir, 'library-Win32-D13.sqlite');
    var Legacy: string:= TPath.Combine(OutDir, 'library-Win32.sqlite');

    var R: TDLProcResult:= TT3.Go(Fx, ['index', '--all', '--dry-run', '--json', '--config', Cfg, '--platform', 'Win32']);
    var Plan: TJSONValue:= TJSONObject.ParseJSONValue(R.Both);
    try
      FRec.Add(LabA0, (Plan <> nil) and (TH2.Cnt(Plan, 'sections') > 0), Copy(R.Both, 1, DetailLen));
      if (Plan <> nil) and (TH2.Cnt(Plan, 'sections') > 0) then
      begin
        var Lib: TJSONObject:= SectionNamed(Plan, 'Library');
        var Old: TJSONObject:= SectionNamed(Plan, 'LibraryOld');
        FRec.Add(LabA1, (Lib <> nil) and SameText(ExtractFileName(TH2.Str(Lib, 'db').Replace('/', '\')), 'library-Win32-D13.sqlite'), 'db=' + TH2.Str(Lib, 'db'));
        FRec.Add(LabA2, (Lib <> nil) and SameText(TH2.Str(Lib, 'compiler'), 'D13') and IsFalse(Lib, 'skip_build'), 'compiler=' + TH2.Str(Lib, 'compiler'));
        FRec.Add(LabB1, (Old <> nil) and SameText(ExtractFileName(TH2.Str(Old, 'db').Replace('/', '\')), 'libold-Win32-D12.sqlite'), 'db=' + TH2.Str(Old, 'db'));
        FRec.Add(LabB2, (Old <> nil) and IsTrue(Old, 'skip_build'));
      end;
    finally
      Plan.Free;
    end;
    var T: string:= TT3.Go(Fx, ['index', '--all', '--dry-run', '--config', Cfg, '--platform', 'Win32']).Both;
    FRec.Add(LabB3, TH2.Match(T, 'Sections to build: 1\b'), TH2.PickLines(T, 'Sections to build', ' | '));

    TFile.WriteAllBytes(Legacy, RangeBytes(LegacyFirst, LegacyLast));
    var Rd: string:= TT3.Go(Fx, ['resolve-dbs', '--config', Cfg, '--platform', 'Win32']).Both;
    FRec.Add(LabC1, TH2.Match(Rd, TRegEx.Escape(Legacy)), Rd);
    FRec.Add(LabC2, TH2.Match(Rd, 'NOTE:.*legacy name'), Rd);
    FRec.Add(LabC3, not HasLineEqual(Rd, Fresh), Rd);

    var Before: TBytes:= TFile.ReadAllBytes(Legacy);
    var Dry: string:= TT3.Go(Fx, ['migrate-dbs', '--config', Cfg]).Both;
    FRec.Add(LabD1, TH2.Match(Dry, 'library-Win32-D13\.sqlite') and TFile.Exists(Legacy) and not TFile.Exists(Fresh), Dry);
    var Ap: TDLProcResult:= TT3.Go(Fx, ['migrate-dbs', '--config', Cfg, '--apply']);
    FRec.Add(LabD2, Ap.ExitCode = 0, Ap.Both);
    FRec.Add(LabD3, not TFile.Exists(Legacy) and TFile.Exists(Fresh) and SameBytes(TFile.ReadAllBytes(Fresh), Before));
    var Rd2: string:= TT3.Go(Fx, ['resolve-dbs', '--config', Cfg, '--platform', 'Win32']).Both;
    FRec.Add(LabD4, TH2.Match(Rd2, TRegEx.Escape(Fresh)) and not TH2.Match(Rd2, 'legacy name'), Rd2);

    TFile.WriteAllBytes(Legacy, RangeBytes(BothFirst, BothLast));
    var Rd3: string:= TT3.Go(Fx, ['resolve-dbs', '--config', Cfg, '--platform', 'Win32']).Both;
    FRec.Add(LabE1, TH2.Match(Rd3, TRegEx.Escape(Fresh)) and not HasLineEqual(Rd3, Legacy) and not TH2.Match(Rd3, 'legacy name'), Rd3);
    FRec.Add(LabE2, TFile.GetSize(Legacy) = BothLast - BothFirst + 1);

    var Txt32: string:= TFile.ReadAllText(TDLPaths.Repo('third_party\dll-win32\drag-lint.json'), TEncoding.ASCII);
    FRec.Add(LabF1, Txt32.Contains(Template));
    var Txt64: string:= TFile.ReadAllText(TDLPaths.Repo('third_party\dll-win64\drag-lint.json'), TEncoding.ASCII);
    FRec.Add(LabF2, Txt64.Contains(Template));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11CondLibverTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11CondLibverTest.T1CondLibverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CondLibverCheck', [LabA0, LabA1, LabA2, LabB1, LabB2, LabB3, LabC1, LabC2, LabC3, LabD1, LabD2, LabD3, LabD4, LabE1, LabE2, LabF1, LabF2]);
  TDUnitX.RegisterTestFixture(TDLT4fs11CondLibverTest);

end.
