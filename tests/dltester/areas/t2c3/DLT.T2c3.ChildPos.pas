unit DLT.T2c3.ChildPos;

/// <summary>`convert-apply` keeps the child-position markers ([n]) of an inherited chain: a retyped
/// ancestor table, nested markers of its fields, an own instance re-emitted in the descendant, and an
/// inline frame whose child is retyped.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_child_pos.ps1 (6 of 10 checks -> 6 tests, same
/// expectations; fixtures areas\t2c3\fixtures\child_pos). NOT twinned: P4, P5, LOAD1 and the 'chain loader
/// available' check -- they drive the real VCL reader through lib\DfmChainLoad.ps1 / DfmLoadCheck.ps1
/// (compiled Delphi helper); see TWINNED.txt. Category t2c3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c3.Common;

type
  /// <summary>run_convert_apply_child_pos.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c3')]
  TDLT2c3ChildPosTest = class
  strict private
    FWork: string;
    FDb: string;
    FR: TCARuns;
    FChild: string;
    FHost: string;
    FBaseDfm: string;
    procedure Apply(const pKey, pUnit: string);
  public
    /// <summary>Stages the fixtures, indexes, and converts ancestor, descendant and host once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>V: the fixture index was built.</summary>
    [Test] procedure V_IndexBuilt;
    /// <summary>A1: CPBase (ancestor) converted: exit 0, object tbl: TFDTable.</summary>
    [Test] procedure A1_AncestorConverted;
    /// <summary>A2: CPChild --apply: exit 0, tbl retyped.</summary>
    [Test] procedure A2_ChildRetyped;
    /// <summary>P1: the retyped table keeps its nested markers.</summary>
    [Test] procedure P1_NestedMarkers;
    /// <summary>P2: an own instance re-emitted in the descendant keeps its marker.</summary>
    [Test] procedure P2_OwnInstanceMarker;
    /// <summary>P3: inline frame: its retyped child keeps [0], the frame header is untouched.</summary>
    [Test] procedure P3_InlineFrame;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir;

const
  SET_NAME = 'child_pos';

procedure TDLT2c3ChildPosTest.Apply(const pKey, pUnit: string);
begin
  FR.Run(pKey, ['convert-apply', '--unit', TPath.Combine(FWork, pUnit), '--rules', TPath.Combine(FWork, 'cp.rules'), '--db', FDb,
    '--apply', '--no-backup'], FWork);
end;

procedure TDLT2c3ChildPosTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('t2c3-childpos');
  FR:= TCARuns.Create;
  TCA.Put(FWork, SET_NAME, ['LibA.pas', 'LibB.pas', 'CPBase.pas', 'CPBase.dfm', 'CPChild.pas', 'CPChild.dfm', 'CPFrame.pas',
    'CPFrame.dfm', 'CPHost.pas', 'CPHost.dfm', 'cp.rules']);
  FDb:= TPath.Combine(FWork, 'fx.sqlite');
  FR.Run('index', ['index', FWork, '--db', FDb], FWork);
  Apply('A1', 'CPBase.pas');
  FBaseDfm:= TCA.Text(TPath.Combine(FWork, 'CPBase.dfm'));
  TCA.Index(FWork, FDb, FWork);
  Apply('A2', 'CPChild.pas');
  FChild:= TCA.Text(TPath.Combine(FWork, 'CPChild.dfm'));
  Apply('P3', 'CPHost.pas');
  FHost:= TCA.Text(TPath.Combine(FWork, 'CPHost.dfm'));
end;

procedure TDLT2c3ChildPosTest.TearDownFixture;
begin
  FR.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2c3ChildPosTest.V_IndexBuilt;
begin
  Assert.AreEqual(0, FR.Code('index'), FR.Out('index'));
  Assert.IsTrue(TFile.Exists(FDb), 'fx.sqlite exists');
end;

procedure TDLT2c3ChildPosTest.A1_AncestorConverted;
begin
  Assert.AreEqual(0, FR.Code('A1'), FR.Out('A1'));
  Assert.IsTrue(TCA.Rx(FBaseDfm, 'object tbl: TFDTable'), FBaseDfm);
end;

procedure TDLT2c3ChildPosTest.A2_ChildRetyped;
begin
  Assert.AreEqual(0, FR.Code('A2'), FR.Out('A2'));
  Assert.IsTrue(TCA.Rx(FChild, '(?m)^  inherited tbl: TFDTable\r?$'), FR.Out('A2') + #10 + FChild);
end;

procedure TDLT2c3ChildPosTest.P1_NestedMarkers;
begin
  Assert.IsTrue(TCA.Rx(FChild, '(?m)^    object tblN: TStringField \[0\]\r?$'), FChild);
  Assert.IsTrue(TCA.Rx(FChild, '(?m)^    inherited tblB: TStringField \[1\]\r?$'), FChild);
end;

procedure TDLT2c3ChildPosTest.P2_OwnInstanceMarker;
begin
  Assert.IsTrue(TCA.Rx(FChild, '(?m)^  object own2: TFDTable \[0\]\r?$'), FChild);
end;

procedure TDLT2c3ChildPosTest.P3_InlineFrame;
begin
  Assert.AreEqual(0, FR.Code('P3'), FR.Out('P3'));
  Assert.IsTrue(TCA.Rx(FHost, '(?m)^    inherited fz: TFDTable \[0\]\r?$'), FHost);
  Assert.IsTrue(TCA.Rx(FHost, '(?m)^  inline frm: TCPFrame \[0\]\r?$'), FHost);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c3ChildPosTest);

end.
