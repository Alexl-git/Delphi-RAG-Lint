unit DLT.T2f1.IndexExcludeUnderSlashForms;

/// <summary>`index --project --exclude-under &lt;dir&gt;` recognises a compile-closure unit under &lt;dir&gt; whatever slash form or
/// relative form the root is written in: the unit stays indexed (project member) and is named in the NOTE for a backslash, a
/// forward-slash and a relative root; a non-matching root names nothing.</summary>
/// <remarks>Twin of tests\autotest\run_index_exclude_under_slash_forms.ps1 (6 checks -> 6 tests, same expectations). The five
/// index runs happen once, in the fixture set-up; category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_exclude_under_slash_forms.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexExcludeUnderSlashFormsTest = class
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
    procedure F1ExcludeUnderCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T2f1.Common;

procedure TDLT2f1IndexExcludeUnderSlashFormsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1exclunder');
  try
    Fx.Put('Ex.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
      '  <PropertyGroup><MainSource>Ex.dpr</MainSource><Config Condition="''$(Config)''==''''">Debug</Config><Base>true</Base></PropertyGroup>'#10 +
      '  <PropertyGroup Condition="''$(Base)''!=''''"><DCC_UnitSearchPath>ext;$(DCC_UnitSearchPath)</DCC_UnitSearchPath></PropertyGroup>'#10 +
      '  <ItemGroup><DelphiCompile Include="Ex.dpr"><MainSource>MainSource</MainSource></DelphiCompile></ItemGroup>'#10'</Project>'#10);
    Fx.Put('Ex.dpr', 'program Ex;'#10'uses ExtU;'#10'begin'#10'end.'#10);
    Fx.Put('ext\ExtU.pas', 'unit ExtU;'#10#10'interface'#10#10'procedure P;'#10#10'implementation'#10#10'procedure P;'#10'begin'#10'end;'#10#10'end.'#10);
    var Ext: string:= Fx.P('ext');
    var Cases: TArray<TArray<string>>:=
      [['s1'], ['s2', Ext], ['s3', Ext.Replace('\', '/')], ['s4', 'ext'], ['s5', Fx.P('other').Replace('\', '/')]];
    for var C: TArray<string> in Cases do
    begin
      var Args: TArray<string>:= ['index', '--project', Fx.P('Ex.dproj'), '--db', Fx.P(C[0] + '.sqlite')];
      if Length(C) > 1 then
        Args:= Args + ['--exclude-under', C[1]];
      var Res: TC4Res:= Fx.Run(Args);
      var Paths: TArray<string>:= TT2f.Col0(Fx, Fx.P(C[0] + '.sqlite'), 'SELECT path FROM files');
      var ExtU: Boolean:= False;
      for var P: string in Paths do
        if P.EndsWith('\ext\ExtU.pas', True) then
          ExtU:= True;
      var Noted: Boolean:= C4Rx(Res.Out, '(?s)NOTE: --exclude-under.*\\ext\\ExtU\.pas');
      var Detail: string:= string.Join(', ', Paths);
      if C[0] = 's1' then
      begin
        FRec.Add('S1a', (Res.Code = 0) and (Length(Paths) > 0), Format('exit=%d files=%d', [Res.Code, Length(Paths)]));
        FRec.Add('S1b', ExtU and not Noted, Detail);
      end
      else if C[0] = 's5' then
        FRec.Add('S5', ExtU and not Noted, Detail)
      else
        FRec.Add(UpperCase(C[0]), ExtU and Noted, Detail + ' | ' + Res.Out);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexExcludeUnderSlashFormsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexExcludeUnderSlashFormsTest.F1ExcludeUnderCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1ExcludeUnderCheck', ['S1a', 'S1b', 'S2', 'S3', 'S4', 'S5']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexExcludeUnderSlashFormsTest);

end.
