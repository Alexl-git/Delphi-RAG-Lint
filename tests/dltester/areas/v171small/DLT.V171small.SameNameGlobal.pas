unit DLT.V171small.SameNameGlobal;

/// <summary>Taint holders: two units that both declare a unit variable GShared are two holders. A writer that fills
/// uGlobA.GShared does not reach a reader of uGlobB.GShared when neither variable is in the reader's file.</summary>
/// <remarks>Fixture tests\lint-project\taint-samename-global (LibText.pas from taint-libinst, copied below an
/// Embarcadero folder so its field is a library field). Before SMALL171 HolderIdsOf gave every unit variable of the
/// name, so both readers were reported; now the name binds to the unit the reader's file uses (UsesRank). Positive
/// control: the reader of uGlobA.GShared is still reported. Category v171small.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Same-named unit variables of two units are two taint holders.</summary>
  [TestFixture]
  [Category('v171small')]
  TDLV171SameNameGlobalTest = class
  strict private
    FDir: string;
    FJson: string;
    FErr: string;
    function Reported(const pUnit, pMarker: string): Boolean;
  public
    /// <summary>Indexes and lints a scratch copy of the fixture.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch directory.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The reader of uGlobB.GShared is silent.</summary>
    [Test] procedure OtherUnitsVariableIsSilent;
    /// <summary>Positive control: the reader of uGlobA.GShared is reported.</summary>
    [Test] procedure SameUnitsVariableIsReported;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.WorkDir,
  DLT.Engine;

const
  RULE = 'taint-path-traversal';
  FIXTURE = 'tests\lint-project\taint-samename-global\';

procedure TDLV171SameNameGlobalTest.SetupFixture;
begin
  FDir:= TDLWorkDir.New('v171samename');
  var LRoot: string:= TPath.Combine(FDir, 'src');
  var LLib: string:= TPath.Combine(LRoot, 'Embarcadero\source');
  TDirectory.CreateDirectory(LLib);
  TFile.Copy(TDLPaths.Repo('tests\lint-project\taint-libinst\LibText.pas'), TPath.Combine(LLib, 'LibText.pas'));
  for var LUnit: string in ['uGlobA.pas', 'uGlobB.pas', 'uShareFill.pas', 'uReadA.pas', 'uReadB.pas'] do
    TFile.Copy(TDLPaths.Repo(FIXTURE + LUnit), TPath.Combine(LRoot, LUnit));
  var LCfg: string:= TPath.Combine(FDir, 'empty.json');
  TFile.WriteAllText(LCfg, '{}', TEncoding.ASCII);
  var LDb: string:= TPath.Combine(FDir, 'sn.sqlite');
  var R: TDLRunResult:= TDLEngine.Run(['index', LRoot, '--db', LDb], FDir);
  FErr:= R.StdErr;
  R:= TDLEngine.Run(['lint-all', '--db', LDb, '--library-db', 'none', '--rule', RULE, '--json', '--quiet', '--config', LCfg], FDir);
  FErr:= FErr + R.StdErr;
  FJson:= R.StdOut;
end;

procedure TDLV171SameNameGlobalTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV171SameNameGlobalTest.Reported(const pUnit, pMarker: string): Boolean;
begin
  var LLine: Integer:= 0;
  var LText: TArray<string>:= TFile.ReadAllLines(TDLPaths.Repo(FIXTURE + pUnit));
  for var I: Integer:= 0 to High(LText) do
    if LText[I].Contains('{ ' + pMarker + ' }') then LLine:= I + 1;
  Assert.IsTrue(LLine > 0, 'marker ' + pMarker + ' is not in ' + pUnit);
  Result:= False;
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(FJson);
  try
    Assert.IsTrue(LRoot is TJSONArray, 'lint-all gave no JSON array; stderr: ' + FErr);
    for var LItem: TJSONValue in TJSONArray(LRoot) do
      if (LItem.GetValue<string>('rule', '') = RULE) and (LItem.GetValue<Integer>('start_line', 0) = LLine)
         and LItem.GetValue<string>('file_path', '').EndsWith(pUnit, True) then Result:= True;
  finally
    LRoot.Free;
  end;
end;

procedure TDLV171SameNameGlobalTest.OtherUnitsVariableIsSilent;
begin
  Assert.IsFalse(Reported('uReadB.pas', 'OTHERUNIT'), 'uGlobB.GShared is not the holder FillShared wrote; answer: ' + FJson);
end;

procedure TDLV171SameNameGlobalTest.SameUnitsVariableIsReported;
begin
  Assert.IsTrue(Reported('uReadA.pas', 'SAMEUNIT'), 'POSITIVE CONTROL: uGlobA.GShared is; answer: ' + FJson);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171SameNameGlobalTest);

end.