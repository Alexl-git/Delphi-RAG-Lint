unit DLT.T170f.DocPol;

/// <summary>Twin of run_v152_DOCPOL.ps1 (1.52 lane DOCPOL, ruling B2): missing-doc documents all real code. m1-m3: a DFM-bound handler with code in a published
/// section and an empty bound handler are silent (1.69 FPORM-B owner ruling), an unbound undocumented method fires (positive control); p1-p5: doc-placeholder
/// fires on the "Summary here ..." summary, a real summary is silent for doc-placeholder and doc-malformed-summary, doc-malformed-summary is off by default,
/// fires once enabled, and does not report the placeholder.</summary>
/// <remarks>All 8 checks of the runner, one test case each (the ids are the runner's messages, in its order). Fixtures tests\lint\missing-doc-bound-handler.pas /
/// .dfm and doc-placeholder.pas are copied into a scratch folder with a scratch index. Category t170f.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v152_DOCPOL.ps1 twin.</summary>
  [TestFixture]
  [Category('t170f')]
  TDLT170fDocPolTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1DocPolCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  CIds: array of string = [
    'm1 bound handler with code in a published section: silent (1.69 FPORM-B owner ruling)',
    'm2 empty bound handler: silent',
    'm3 control: unbound undocumented method fires',
    'p1 doc-placeholder fires on "Summary here ..."',
    'p2 real summary silent for both rules',
    'p3 doc-malformed-summary OFF by default',
    'p4 doc-malformed-summary fires once enabled',
    'p5 placeholder is not reported as malformed'];

type
  TFinding = record
    Rule: string;
    FilePath: string;
    Line: Integer;
  end;

function RunAll(const pExe, pDb, pCfg: string): TArray<TFinding>;
begin
  Result:= nil;
  var A: TArray<string>:= ['lint-all', '--db', pDb, '--json'];
  if pCfg <> '' then
    A:= A + ['--config', pCfg];
  var Raw: string:= TDLProcess.Run(pExe, A, '', CTimeoutMs).StdOut;
  var S: Integer:= Raw.IndexOf('[');
  var E: Integer:= Raw.LastIndexOf(']');
  if (S < 0) or (E <= S) then
    Exit;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(S, E - S + 1));
  if V = nil then
    Exit;
  try
    if V is TJSONArray then
      for var I: TJSONValue in TJSONArray(V) do
        if I is TJSONObject then
        begin
          var F: TFinding;
          F.Rule:= TJSONObject(I).GetValue<string>('rule', '');
          F.FilePath:= TJSONObject(I).GetValue<string>('file_path', '');
          F.Line:= TJSONObject(I).GetValue<Integer>('start_line', 0);
          Result:= Result + [F];
        end;
  finally
    V.Free;
  end;
end;

function Has(const pFs: TArray<TFinding>; const pRule, pFile: string; pLine: Integer): Boolean;
begin
  Result:= False;
  for var F: TFinding in pFs do
    if (F.Rule = pRule) and F.FilePath.EndsWith(pFile, True) and (F.Line = pLine) then
      Exit(True);
end;

function LineOf(const pWork, pFile, pNeedle: string): Integer;
begin
  Result:= 0;
  for var L: string in TFile.ReadAllLines(TPath.Combine(pWork, pFile)) do
  begin
    Inc(Result);
    if L.Contains(pNeedle) then
      Exit;
  end;
  raise EArgumentException.Create('needle not in ' + pFile + ': ' + pNeedle);
end;

function CountRule(const pFs: TArray<TFinding>; const pRule: string): Integer;
begin
  Result:= 0;
  for var F: TFinding in pFs do
    if F.Rule = pRule then
      Inc(Result);
end;

procedure TDLT170fDocPolTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1DocPolCheck');
  var Work: string:= TDLWorkDir.New('docpol');
  try
    var Exe: string:= TT3.Exe;
    for var F: string in ['missing-doc-bound-handler.pas', 'missing-doc-bound-handler.dfm', 'doc-placeholder.pas'] do
      TFile.Copy(TDLPaths.Repo('tests\lint\' + F), TPath.Combine(Work, F), True);
    var Db: string:= TPath.Combine(Work, 'docpol.sqlite');
    var CfgOn: string:= TPath.Combine(Work, 'on.json');
    TFile.WriteAllText(CfgOn, '{ "enabled": ["missing-doc", "doc-malformed-summary"] }', TEncoding.ASCII);
    TDLProcess.Run(Exe, ['index', Work, '--db', Db], '', CTimeoutMs);
    var On: TArray<TFinding>:= RunAll(Exe, Db, CfgOn);
    var Off: TArray<TFinding>:= RunAll(Exe, Db, '');
    var B1: Integer:= LineOf(Work, 'missing-doc-bound-handler.pas', 'procedure Button1Click');
    var B2: Integer:= LineOf(Work, 'missing-doc-bound-handler.pas', 'procedure Button2Click');
    var Pl: Integer:= LineOf(Work, 'missing-doc-bound-handler.pas', 'procedure Plain;');
    FRec.Add(CIds[0], not Has(On, 'missing-doc', 'missing-doc-bound-handler.pas', B1));
    FRec.Add(CIds[1], not Has(On, 'missing-doc', 'missing-doc-bound-handler.pas', B2));
    FRec.Add(CIds[2], Has(On, 'missing-doc', 'missing-doc-bound-handler.pas', Pl));
    var Ph: Integer:= LineOf(Work, 'doc-placeholder.pas', 'procedure Placeholder;');
    var Rl: Integer:= LineOf(Work, 'doc-placeholder.pas', 'procedure Real;');
    var Mf: Integer:= LineOf(Work, 'doc-placeholder.pas', 'procedure Malformed;');
    FRec.Add(CIds[3], Has(Off, 'doc-placeholder', 'doc-placeholder.pas', Ph));
    FRec.Add(CIds[4], (not Has(On, 'doc-placeholder', 'doc-placeholder.pas', Rl)) and (not Has(On, 'doc-malformed-summary', 'doc-placeholder.pas', Rl)));
    FRec.Add(CIds[5], CountRule(Off, 'doc-malformed-summary') = 0);
    FRec.Add(CIds[6], Has(On, 'doc-malformed-summary', 'doc-placeholder.pas', Mf));
    FRec.Add(CIds[7], not Has(On, 'doc-malformed-summary', 'doc-placeholder.pas', Ph));
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170fDocPolTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170fDocPolTest.T1DocPolCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DocPolCheck', CIds);
  TDUnitX.RegisterTestFixture(TDLT170fDocPolTest);

end.