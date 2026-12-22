unit DLT.V230ifdefpkg23.Rules;

/// <summary>Tests of IFDEFPKG23: the symbols of a .dpk header (IMPLICITBUILDING) are IDE-defined and never reported, a typo in a .pas still is; an empty brace comment that is part of a banner box or sits at the file top is silent, a lone one inside a routine still fires.</summary>

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('v230ifdefpkg23')]
  TDLV230IfdefPkg23Test = class
  public
    /// <summary>ifdef-undefined-symbol: IMPLICITBUILDING in a .dpk is silent; TYPO in a .pas of the same project fires.</summary>
    [Test] procedure PackageHeaderSymbolsAreIdeDefined;
    /// <summary>empty-block-comment: the middle line of a banner box and a brace comment at the file top are silent; a lone empty comment in a routine fires.</summary>
    [Test] procedure BannerBoxAndFileTopAreSilent;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.V210ruletext.Common,
  DLT.WorkDir,
  DLT.Engine;

const
  HIT = '// HIT';
  RULE = 'ifdef-undefined-symbol';
  DPROJ = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>P.dpr</MainSource></PropertyGroup></Project>';

procedure Put(const pDir, pName, pText: string);
begin
  TFile.WriteAllText(TPath.Combine(pDir, pName), pText + #13#10, TEncoding.ASCII);
end;

{ Number of ifdef-undefined-symbol findings the engine prints for one file of the project. }
function FindingCount(const pDir, pFile: string): Integer;
begin
  var LRun: TDLRunResult:= TDLEngine.Run(['lint', TPath.Combine(pDir, pFile), '--project', TPath.Combine(pDir, 'P.dproj'), '--json', '--rule', RULE], pDir);
  Result:= 0;
  var LRoot: TJSONValue:= TJSONObject.ParseJSONValue(LRun.StdOut);
  try
    Assert.IsTrue(LRoot is TJSONArray, 'lint --json printed an array: ' + LRun.StdOut + LRun.StdErr);
    for var LItem: TJSONValue in TJSONArray(LRoot) do
      if LItem.GetValue<string>('rule', '') = RULE then Inc(Result);
  finally
    LRoot.Free;
  end;
end;

procedure TDLV230IfdefPkg23Test.PackageHeaderSymbolsAreIdeDefined;
begin
  var LDir: string:= TDLWorkDir.New('v230ifdefpkg23');
  try
    Put(LDir, 'P.dproj', DPROJ);
    Put(LDir, 'X.dpk', 'package X;'#13#10'{$IFDEF IMPLICITBUILDING This IFDEF should not be used by users}'#13#10'{$ALIGN 1}'#13#10'{$ENDIF}'#13#10'end.');
    Put(LDir, 'U.pas', 'unit U;'#13#10'interface'#13#10'{$IFDEF TYPO}'#13#10'{$ENDIF}'#13#10'implementation'#13#10'end.');
    Assert.AreEqual(0, FindingCount(LDir, 'X.dpk'), 'a .dpk header symbol is IDE-defined');
    Assert.AreEqual(1, FindingCount(LDir, 'U.pas'), 'control: a typo in a .pas fires');
  finally
    TDLWorkDir.Drop(LDir);
  end;
end;

// positive-control: empty-block-comment
procedure TDLV230IfdefPkg23Test.BannerBoxAndFileTopAreSilent;
begin
  TRuleTextFixture.Check('empty-block-comment', HIT, [
    '{ }',
    'unit uFx;',
    'interface',
    'implementation',
    '{--------------}',
    '{              }',
    '{--------------}',
    'procedure P;',
    'begin',
    '{ }  // HIT',
    'end;',
    'end.']);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV230IfdefPkg23Test);

end.
