unit DLT.T5cs1.IncludeSites;

/// <summary>Twin of run_include_sites.ps1: N-06 T1: Preprocess reports its include SITES through `preprocess-file --include-sites` (one TSV line per site: site, depth, line, col, byte count, MD5 of the resolved bytes, path): host.pas gives exactly ONE site (live.inc, line 7, col 3, depth 0), the inactive-branch dead.inc gives none, the site byte count and MD5 equal the child output of `preprocess-file` over live.inc itself (and --define HOST_FLAG changes the MD5 - positive control), a plain run keeps offset identity and has no site lines, and --include-mode off reports no site.</summary>
/// <remarks>11 runner checks -> 11 tests, 1:1. Every engine call is a SPAWNED engine; the fixtures are read in place (include_sites). Category t5cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_include_sites.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs1')]
  TDLT5cs1IncludeSitesTest = class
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
    procedure T1IncludeSitesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  DLT.Paths,
  DLT.T5cs1.Common;

const
  ID_01 = 'one site reported';
  ID_02 = 'site depth 0, line 7, col 3';
  ID_03 = 'site path is live.inc';
  ID_04 = 'inactive-branch dead.inc gives no site';
  ID_05 = 'site byte count = child output';
  ID_06 = 'site MD5 = MD5 of the child output';
  ID_07 = 'positive control: HOST_FLAG changes the site MD5';
  ID_08 = 'with HOST_FLAG the site MD5 = that child output';
  ID_09 = 'plain run keeps offset identity';
  ID_10 = 'plain run has no site lines';
  ID_11 = '--include-mode off reports no site';

  FIELD_COUNT = 7;

/// <summary>The site lines ("site" TAB ...) of an output, as the runner's Sites filter.</summary>
function SiteLines(const pOut: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in TT5.Lines(pOut) do
    if L.StartsWith('site' + #9) then
      Result:= Result + [L];
end;

/// <summary>The seven TAB fields of a site line; seven empty fields when there is no line.</summary>
function FieldsOf(const pSites: TArray<string>): TArray<string>;
begin
  Result:= nil;
  if Length(pSites) >= 1 then
    Result:= pSites[0].Split([#9]);
  while Length(Result) < FIELD_COUNT do
    Result:= Result + [''];
end;

procedure TDLT5cs1IncludeSitesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t5cs1sites');
  try
    var HostP: string:= TDLPaths.Repo('tests\preprocess\fixtures\include_sites\host.pas');
    var Live: string:= TDLPaths.Repo('tests\preprocess\fixtures\include_sites\live.inc');
    var Ex: Integer;
    var S: TArray<string>:= SiteLines(TT5.AsciiOf(TT5.RunBytes(Fx, ['preprocess-file', '--file', HostP, '--include-mode', 'defines-only', '--include-sites'], 'o1.bin', Ex)));
    FRec.Add(ID_01, Length(S) = 1, 'got ' + IntToStr(Length(S)));
    var F: TArray<string>:= FieldsOf(S);
    FRec.Add(ID_02, (F[1] = '0') and (F[2] = '7') and (F[3] = '3'), 'got ' + F[1] + ',' + F[2] + ',' + F[3]);
    FRec.Add(ID_03, SameText(F[6], Live), 'got ' + F[6]);
    var Dead: Boolean:= False;
    for var L: string in S do
      if ContainsText(L, 'dead.inc') then
        Dead:= True;
    FRec.Add(ID_04, not Dead);
    var Child: TBytes:= TT5.RunBytes(Fx, ['preprocess-file', '--file', Live, '--include-mode', 'defines-only'], 'o2.bin', Ex);
    FRec.Add(ID_05, F[4] = IntToStr(Length(Child)), 'site ' + F[4] + ' vs child ' + IntToStr(Length(Child)));
    FRec.Add(ID_06, F[5] = TT5.Md5Hex(Child));
    var SFlag: TArray<string>:= SiteLines(TT5.AsciiOf(TT5.RunBytes(Fx,
      ['preprocess-file', '--file', HostP, '--include-mode', 'defines-only', '--include-sites', '--define', 'HOST_FLAG'], 'o3.bin', Ex)));
    var FFlag: TArray<string>:= FieldsOf(SFlag);
    FRec.Add(ID_07, (FFlag[5] <> '') and (FFlag[5] <> F[5]));
    var ChildFlag: TBytes:= TT5.RunBytes(Fx, ['preprocess-file', '--file', Live, '--include-mode', 'defines-only', '--define', 'HOST_FLAG'], 'o4.bin', Ex);
    FRec.Add(ID_08, FFlag[5] = TT5.Md5Hex(ChildFlag));
    var Plain: TBytes:= TT5.RunBytes(Fx, ['preprocess-file', '--file', HostP, '--include-mode', 'defines-only'], 'o5.bin', Ex);
    FRec.Add(ID_09, Length(Plain) = Length(TFile.ReadAllBytes(HostP)));
    FRec.Add(ID_10, Length(SiteLines(TT5.AsciiOf(Plain))) = 0);
    var Off: TBytes:= TT5.RunBytes(Fx, ['preprocess-file', '--file', HostP, '--include-mode', 'off', '--include-sites'], 'o6.bin', Ex);
    FRec.Add(ID_11, Length(SiteLines(TT5.AsciiOf(Off))) = 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT5cs1IncludeSitesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs1IncludeSitesTest.T1IncludeSitesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1IncludeSitesCheck', [ID_01, ID_02, ID_03, ID_04, ID_05, ID_06, ID_07, ID_08, ID_09, ID_10, ID_11]);
  TDUnitX.RegisterTestFixture(TDLT5cs1IncludeSitesTest);

end.
