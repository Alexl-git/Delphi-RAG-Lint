unit DLT.V260fpfix263.PrivateAndForms;

/// <summary>2.6 FPFIX26-3: member-could-be-private is silent for a member of an implementation-section class that the
/// rest of the unit uses; dfm-component-unused is silent for a column of a view in a view repository, an image
/// collection item, a controller that acts by existing, and a component another project that compiles the same form
/// uses.</summary>
/// <remarks>Two program projects, One and Two, share uShared.pas / .dfm and are in one project group (2.8: an index
/// that only lies in the same folder is not asked). The platform library (read only) places the
/// DevExpress classes.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V260fpfix263.Kit;

type
  /// <summary>Both rules over project One.</summary>
  [TestFixture]
  [Category('v260fpfix263')]
  TDLV260PrivateAndForms = class
  strict private
    FKit    : TFixtureKit;
    FMembers: string;
    FForms  : string;
    function CouldBePrivate(const pMember: string): Boolean;
    function Unused(const pObject: string): Boolean;
  public
    /// <summary>Writes and indexes both projects, runs both rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A member of an implementation-section class used by the rest of the unit is silent.</summary>
    [Test] procedure ImplementationClassMemberSilent;
    /// <summary>Control: a public method of an interface-section class called only in its own unit fires.</summary>
    [Test] procedure InterfaceClassMemberFires;
    /// <summary>Control: a public member of an implementation-section class that only the class itself uses fires.</summary>
    [Test] procedure ImplementationClassOwnUseFires;
    /// <summary>Column of a repository view and image collection item are silent.</summary>
    [Test] procedure PartsOfParentSilent;
    /// <summary>Look-and-feel and default edit style controllers are silent.</summary>
    [Test] procedure ActingControllersSilent;
    /// <summary>A component only project Two uses is silent in project One.</summary>
    [Test] procedure SharedFormUsedByOtherProjectSilent;
    /// <summary>Control: a data source nothing links, the unlinked view itself and an edit style controller no edit
    /// names fire.</summary>
    [Test] procedure UnlinkedComponentsFire;
    /// <summary>Control: a component of the shared form that neither project uses fires.</summary>
    [Test] procedure SharedFormUnusedEverywhereFires;
  end;

implementation

uses
  System.SysUtils;

procedure TDLV260PrivateAndForms.SetupFixture;
begin
  FKit:= TFixtureKit.Create;
  FKit.PutProject('One.dproj', 'One.dpr');
  FKit.PutProject('Two.dproj', 'Two.dpr');
  FKit.Put('Both.groupproj', ['<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">', '  <ItemGroup>', '    <Projects Include="One.dproj"/>',
    '    <Projects Include="Two.dproj"/>', '  </ItemGroup>', '</Project>']);
  FKit.Put('One.dpr', ['program One;', 'uses', '  uShared in ''uShared.pas'' {dmShared: TDataModule},', '  uOne in ''uOne.pas'' {frmOne},',
    '  uClasses in ''uClasses.pas'';', 'begin', '  RunAll;', 'end.']);
  FKit.Put('Two.dpr', ['program Two;', 'uses', '  uShared in ''uShared.pas'' {dmShared: TDataModule},', '  uTwo in ''uTwo.pas'';', 'begin',
    '  ShowIt;', 'end.']);
  FKit.Put('uShared.pas', ['unit uShared;', 'interface', 'uses', '  System.Classes, Vcl.ExtCtrls;', 'type', '  TdmShared = class(TDataModule)',
    '    tmrTwo: TTimer;', '    tmrNobody: TTimer;', '  end;', 'var', '  dmShared: TdmShared;', 'implementation', '{$R *.dfm}', 'end.']);
  FKit.Put('uShared.dfm', ['object dmShared: TdmShared', '  object tmrTwo: TTimer', '    Enabled = False', '  end',
    '  object tmrNobody: TTimer', '    Enabled = False', '  end', 'end']);
  FKit.Put('uTwo.pas', ['unit uTwo;', 'interface', 'procedure ShowIt;', 'implementation', 'uses', '  uShared;', 'procedure ShowIt;', 'begin',
    '  dmShared.tmrTwo.Enabled := True;', 'end;', 'end.']);
  FKit.Put('uOne.pas', ['unit uOne;', 'interface', 'uses',
    '  System.Classes, Vcl.Forms, Vcl.Controls, Data.DB, cxGrid, cxGridDBTableView, cxGraphics, cxLookAndFeels, cxEdit;', 'type',
    '  TfrmOne = class(TForm)', '    dsAlone: TDataSource;', '    repViews: TcxGridViewRepository;', '    vwLookup: TcxGridDBTableView;',
    '    colName: TcxGridDBColumn;', '    icoAll: TcxImageCollection;', '    icoFirst: TcxImageCollectionItem;',
    '    lafMain: TcxLookAndFeelController;', '    escDefault: TcxDefaultEditStyleController;', '    escAlone: TcxEditStyleController;', '  end;',
    'var', '  frmOne: TfrmOne;', 'implementation', '{$R *.dfm}', 'end.']);
  FKit.Put('uOne.dfm', ['object frmOne: TfrmOne', '  Caption = ''One''', '  object dsAlone: TDataSource', '    Left = 8', '  end',
    '  object repViews: TcxGridViewRepository', '    object vwLookup: TcxGridDBTableView', '      object colName: TcxGridDBColumn', '      end',
    '    end', '  end', '  object icoAll: TcxImageCollection', '    object icoFirst: TcxImageCollectionItem', '    end', '  end',
    '  object lafMain: TcxLookAndFeelController', '    Left = 40', '  end', '  object escDefault: TcxDefaultEditStyleController', '    Left = 72', '  end',
    '  object escAlone: TcxEditStyleController', '    Left = 104', '  end', 'end']);
  FKit.Put('uClasses.pas', ['unit uClasses;', 'interface', 'type', '  TOuter = class', '  public', '    procedure OuterStep;', '  end;',
    'procedure RunAll;', 'implementation', 'type', '  TInner = class', '  public', '    FromOutside: Integer;', '    procedure InnerStep;',
    '    procedure OwnStep;', '  end;', 'procedure TOuter.OuterStep;', 'begin', 'end;', 'procedure TInner.InnerStep;', 'begin', '  OwnStep;', 'end;',
    'procedure TInner.OwnStep;', 'begin', 'end;', 'procedure RunAll;', 'var', '  O: TOuter;', '  N: TInner;', 'begin', '  O := TOuter.Create;',
    '  O.OuterStep;', '  N := TInner.Create;', '  N.FromOutside := 1;', '  N.InnerStep;', 'end;', 'end.']);
  FKit.Index('One.dproj', 'One');
  FKit.Index('Two.dproj', 'Two');
  FMembers:= FKit.Messages('One', 'member-could-be-private');
  FForms  := FKit.Messages('One', 'dfm-component-unused');
end;

procedure TDLV260PrivateAndForms.TearDownFixture;
begin
  FKit.Free;
end;

function TDLV260PrivateAndForms.CouldBePrivate(const pMember: string): Boolean;
begin
  Result:= FMembers.Contains('member ' + pMember + ' is only');
end;

function TDLV260PrivateAndForms.Unused(const pObject: string): Boolean;
begin
  Result:= FForms.Contains(pObject + ': T');
end;

procedure TDLV260PrivateAndForms.ImplementationClassMemberSilent;
begin
  Assert.IsFalse(CouldBePrivate('TInner.InnerStep'), FMembers);
  Assert.IsFalse(CouldBePrivate('TInner.FromOutside'), FMembers);
end;

procedure TDLV260PrivateAndForms.InterfaceClassMemberFires;
begin
  Assert.IsTrue(CouldBePrivate('TOuter.OuterStep'), FMembers);
  Assert.Contains(FMembers, 'TOuter.OuterStep is only referenced inside its own unit');
end;

procedure TDLV260PrivateAndForms.ImplementationClassOwnUseFires;
begin
  Assert.IsTrue(CouldBePrivate('TInner.OwnStep'), FMembers);
end;

procedure TDLV260PrivateAndForms.PartsOfParentSilent;
begin
  Assert.IsFalse(Unused('colName'), FForms);
  Assert.IsFalse(Unused('icoFirst'), FForms);
end;

procedure TDLV260PrivateAndForms.ActingControllersSilent;
begin
  Assert.IsFalse(Unused('lafMain'), FForms);
  Assert.IsFalse(Unused('escDefault'), FForms);
end;

procedure TDLV260PrivateAndForms.SharedFormUsedByOtherProjectSilent;
begin
  Assert.IsFalse(Unused('tmrTwo'), FForms);
end;

procedure TDLV260PrivateAndForms.UnlinkedComponentsFire;
begin
  Assert.IsTrue(Unused('dsAlone'), FForms);
  Assert.IsTrue(Unused('vwLookup'), FForms);
  Assert.IsTrue(Unused('icoAll'), FForms);
  Assert.IsTrue(Unused('escAlone'), FForms);
end;

procedure TDLV260PrivateAndForms.SharedFormUnusedEverywhereFires;
begin
  Assert.IsTrue(Unused('tmrNobody'), FForms);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV260PrivateAndForms);

end.
