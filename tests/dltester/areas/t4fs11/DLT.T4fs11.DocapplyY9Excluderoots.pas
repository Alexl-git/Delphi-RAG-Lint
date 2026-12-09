unit DLT.T4fs11.DocapplyY9Excluderoots;

/// <summary>Twin of run_v1511_DOCAPPLY_y9_excluderoots.ps1: `document --project` honours the project's "excludeRoots" however the project path is spelled (a relative --project from the project folder skips the vendored unit just like an absolute one; the own unit IS documented; --document-third-party stays the opt-in).</summary>
/// <remarks>Twin of run_v1511_DOCAPPLY_y9_excluderoots.ps1, check for check: 8 labels (2 setup, REL x3, ABS, CONTROL, OPTIN). Fixture only: the app, its vendor\ folder and _D-RAG\drag-lint-project.json are written into a scratch folder and indexed into a scratch DB; no real DB is read. Every engine call is a spawned private-engine process; the relative-path arms run with the app folder as the current directory, as the runner does with Push-Location. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_DOCAPPLY_y9_excluderoots.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11DocapplyY9ExcluderootsTest = class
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
    procedure T1ExcludeRootsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs11.H2Common;

const
  LabIdx = 'setup: index built';
  LabVend = 'setup: the vendored unit is indexed (exclusion is a real decision)';
  LabRelList = 'REL dry run does not list the vendored file';
  LabRelName = 'REL dry run names the skipped root';
  LabRelApply = 'REL --apply leaves the vendored file byte-identical';
  LabAbs = 'ABS --apply leaves the vendored file byte-identical';
  LabCtl = 'CONTROL uApp.pas received engine output';
  LabOpt = 'OPTIN dry run lists the vendored file';
  VendorSrc = 'unit uVendor;'#13#10'interface'#13#10'function VendorLen(const AName: string): Integer;'#13#10'implementation'#13#10 +
    'function VendorLen(const AName: string): Integer;'#13#10'begin'#13#10'  Result := Length(AName);'#13#10'end;'#13#10'end.';
  AppSrc = 'unit uApp;'#13#10'interface'#13#10'uses uVendor;'#13#10'function AppDo(const AName: string): Integer;'#13#10'implementation'#13#10 +
    'function AppDo(const AName: string): Integer;'#13#10'begin'#13#10'  Result := VendorLen(AName);'#13#10'end;'#13#10'end.';
  DprSrc = 'program App;'#13#10'uses'#13#10'  uApp in ''uApp.pas'','#13#10'  uVendor in ''vendor\uVendor.pas'';'#13#10'begin'#13#10'  Writeln(AppDo(''x''));'#13#10'end.';

procedure TDLT4fs11DocapplyY9ExcluderootsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-y9');
  try
    Fx.Put('app\vendor\uVendor.pas', VendorSrc);
    Fx.Put('app\uApp.pas', AppSrc);
    Fx.Put('app\App.dpr', DprSrc);
    Fx.Put('app\_D-RAG\drag-lint-project.json', '{ "ownRoots": ["."], "excludeRoots": ["vendor"] }');
    var App: string:= Fx.P('app');
    var Db: string:= TT4fDb.Guard(Fx.P('app\_D-RAG\app.sqlite'));
    var VFile: string:= Fx.P('app\vendor\uVendor.pas');
    var AFile: string:= Fx.P('app\uApp.pas');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', App, '--db', Db]);
    FRec.Add(LabIdx, Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    var Q: string:= TT3.Go(Fx, ['query', '--name', 'VendorLen', '--db', Db]).Both;
    FRec.Add(LabVend, TH2.Match(Q, 'VendorLen'));
    var VBefore: string:= TFile.ReadAllText(VFile, TEncoding.ASCII);
    var ABefore: string:= TFile.ReadAllText(AFile, TEncoding.ASCII);

    Fx.Cwd:= App;
    var O: string:= TT3.Go(Fx, ['document', '--project', 'App.dpr', '--db', Db]).Both;
    FRec.Add(LabRelList, not TH2.Match(O, '(?m)^File:.*uVendor\.pas'), TH2.PickLines(O, '^File:.*uVendor', ''));
    FRec.Add(LabRelName, TH2.Match(O, 'skipped third-party root'));
    TT3.Go(Fx, ['document', '--project', 'App.dpr', '--db', Db, '--apply', '--no-backup']);
    FRec.Add(LabRelApply, TFile.ReadAllText(VFile, TEncoding.ASCII) = VBefore);

    Fx.Cwd:= '';
    TFile.WriteAllText(VFile, VBefore, TEncoding.ASCII);
    TT3.Go(Fx, ['document', '--project', TPath.Combine(App, 'App.dpr'), '--db', Db, '--apply', '--no-backup']);
    FRec.Add(LabAbs, TFile.ReadAllText(VFile, TEncoding.ASCII) = VBefore);

    var ANow: string:= TFile.ReadAllText(AFile, TEncoding.ASCII);
    FRec.Add(LabCtl, not SameText(ANow, ABefore) and TH2.Match(ANow, 'drag-lint:auto'));

    Fx.Cwd:= App;
    O:= TT3.Go(Fx, ['document', '--project', 'App.dpr', '--db', Db, '--document-third-party']).Both;
    FRec.Add(LabOpt, TH2.Match(O, '(?m)^File:.*uVendor\.pas'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11DocapplyY9ExcluderootsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11DocapplyY9ExcluderootsTest.T1ExcludeRootsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ExcludeRootsCheck', [LabIdx, LabVend, LabRelList, LabRelName, LabRelApply, LabAbs, LabCtl, LabOpt]);
  TDUnitX.RegisterTestFixture(TDLT4fs11DocapplyY9ExcluderootsTest);

end.
