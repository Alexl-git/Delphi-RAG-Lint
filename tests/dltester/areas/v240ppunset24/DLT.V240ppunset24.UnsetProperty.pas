unit DLT.V240ppunset24.UnsetProperty;

/// <summary>PPUNSET24: the define profile reads a PropertyGroup whose Condition carries a clause on a build
/// property of its own (<c>'$(Base)'!='' and '$(DL_EUREKALOG)'=='1'</c>) by MSBuild rules: an unset property is
/// '' (the build default), so the group is not applied; a property the .dproj itself sets wins.</summary>
/// <remarks>White-box over DprojEffectiveDefines on inline .dproj text. Positive controls: the plain Base define
/// is present in every case, and the explicitly set case must produce the EurekaLog defines.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Unset vs explicitly set build property in a conditional define group.</summary>
  [TestFixture]
  [Category('v240ppunset24')]
  TDLTV240PpunsetTest = class
  public
    /// <summary>Property unset: DL_EUREKALOG / EUREKALOG / EUREKALOG_VER7 are not defined; the Base define is.</summary>
    [Test] procedure Unset_GroupNotApplied;
    /// <summary>Property set to 1 in the .dproj: the group applies and the three defines are present.</summary>
    [Test] procedure ExplicitlySet_Wins;
    /// <summary>Property set to 0: the group is not applied (the clause compares to 1).</summary>
    [Test] procedure ExplicitlyZero_NotApplied;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.Preprocess.Profile;

const
  GROUPS = '<Project><PropertyGroup Condition="''$(Base)''!=''''"><DCC_Other>x</DCC_Other></PropertyGroup><PropertyGroup Condition="''$(Config)''==''Debug'' or ''$(Cfg_1)''!=''''"><CfgParent>Base</CfgParent></PropertyGroup><PropertyGroup Condition="''$(Cfg_1)''!=''''"><DCC_Define>PLAINDEF;$(DCC_Define)</DCC_Define></PropertyGroup>'
    + '<PropertyGroup Condition="''$(Base)''!='''' and ''$(DL_EUREKALOG)''==''1''">'
    + '<DCC_Define>DL_EUREKALOG;EUREKALOG;EUREKALOG_VER7;$(DCC_Define)</DCC_Define></PropertyGroup>';

function Has(const pContent, pSym: string): Boolean;
var
  D: TDprojDefine;
begin
  Result := False;
  for D in DprojEffectiveDefines(pContent, 'Win64', 'Debug') do
    if SameText(D.Name, pSym) then Exit(True);
end;

procedure TDLTV240PpunsetTest.Unset_GroupNotApplied;
begin
  Assert.IsTrue(Has(GROUPS + '</Project>', 'PLAINDEF'), 'positive control: Base define present');
  Assert.IsFalse(Has(GROUPS + '</Project>', 'DL_EUREKALOG'), 'unset => not applied');
  Assert.IsFalse(Has(GROUPS + '</Project>', 'EUREKALOG'), 'unset => not applied');
  Assert.IsFalse(Has(GROUPS + '</Project>', 'EUREKALOG_VER7'), 'unset => not applied');
end;

procedure TDLTV240PpunsetTest.ExplicitlySet_Wins;
var
  S: string;
begin
  S := '<Project><PropertyGroup><DL_EUREKALOG>1</DL_EUREKALOG></PropertyGroup>' + Copy(GROUPS, Length('<Project>') + 1) + '</Project>';
  Assert.IsTrue(Has(S, 'PLAINDEF'), 'Base define present');
  Assert.IsTrue(Has(S, 'DL_EUREKALOG'), 'set to 1 => applied');
  Assert.IsTrue(Has(S, 'EUREKALOG'), 'set to 1 => applied');
  Assert.IsTrue(Has(S, 'EUREKALOG_VER7'), 'set to 1 => applied');
end;

procedure TDLTV240PpunsetTest.ExplicitlyZero_NotApplied;
var
  S: string;
begin
  S := '<Project><PropertyGroup><DL_EUREKALOG>0</DL_EUREKALOG></PropertyGroup>' + Copy(GROUPS, Length('<Project>') + 1) + '</Project>';
  Assert.IsTrue(Has(S, 'PLAINDEF'), 'Base define present');
  Assert.IsFalse(Has(S, 'EUREKALOG'), 'set to 0 => not applied');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV240PpunsetTest);

end.
