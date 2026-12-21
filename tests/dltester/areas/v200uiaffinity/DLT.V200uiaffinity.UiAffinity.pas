unit DLT.V200uiaffinity.UiAffinity;

/// <summary>2.0 UIAFFINITY: symbol_facts.ui_affinity does not depend on the order files are walked in.</summary>
/// <remarks>New test (no PowerShell runner). Category v200uiaffinity. RED before the change: U1 read ''
/// when the user of a control class was walked before the unit that declares it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One routine touching a field of a class another unit declares.</summary>
  [TestFixture]
  [Category('v200uiaffinity')]
  TDLV171UiAffinityTest = class
  strict private
    FDir: string;
    function AffinityOf(const pOrder: TArray<string>; const pRoutine: string): string;
  public
    /// <summary>A work folder with the two units.</summary>
    [Setup] procedure Setup;
    /// <summary>Drops the work folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>U1: the class is declared in a unit walked LATER.</summary>
    [Test] procedure U1_ClassWalkedLater;
    /// <summary>U2: the class is declared in a unit walked EARLIER (positive control).</summary>
    [Test] procedure U2_ClassWalkedEarlier;
    /// <summary>U3: a class that is no control stays unreported in both orders (negative control).</summary>
    [Test] procedure U3_OtherClassStaysEmpty;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.SysUtils,
  DLT.WorkDir,
  DRagLint.Core.Indexer,
  DRagLint.Core.Interfaces,
  DRagLint.Core.Model,
  DRagLint.Parser.Delphi13,
  DRagLint.Storage.SQLite;

const
  F_USER = 'UUser.pas';
  F_DECL = 'UDecl.pas';

procedure TDLV171UiAffinityTest.Setup;
begin
  FDir:= TDLWorkDir.New('v200uiaffinity');
  TFile.WriteAllText(TPath.Combine(FDir, F_DECL),
    'unit UDecl;'#13#10'interface'#13#10'uses Vcl.ExtCtrls;'#13#10'type'#13#10 +
    '  TMyBox = class(TCustomPanel)'#13#10'  end;'#13#10'  TMyData = class(TObject)'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.'#13#10, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(FDir, F_USER),
    'unit UUser;'#13#10'interface'#13#10'uses UDecl;'#13#10'type'#13#10 +
    '  TUser = class'#13#10'    FBox: TMyBox;'#13#10'    FData: TMyData;'#13#10 +
    '    procedure Show;'#13#10'    procedure Work;'#13#10'  end;'#13#10'implementation'#13#10 +
    'procedure TUser.Show;'#13#10'begin'#13#10'  FBox.Visible:= True;'#13#10'end;'#13#10 +
    'procedure TUser.Work;'#13#10'begin'#13#10'  FData.Free;'#13#10'end;'#13#10'end.'#13#10, TEncoding.ASCII);
end;

procedure TDLV171UiAffinityTest.TearDown;
begin
  TDLWorkDir.Drop(FDir);
end;

function TDLV171UiAffinityTest.AffinityOf(const pOrder: TArray<string>; const pRoutine: string): string;
var
  Store: ISymbolStore;
  Idx  : IIndexer    ;
begin
  Store:= TSQLiteSymbolStore.Create(TPath.Combine(FDir, TGUID.NewGuid.ToString + '.sqlite'));
  Store.Migrate;
  Idx:= TIndexer.Create(Store, [TDelphi13Parser.Create]);
  for var F: string in pOrder do Idx.IndexFile(TPath.Combine(FDir, F));
  Store.ResolveAncestry;
  Idx.ApplyInheritedFieldFacts;
  Result:= '(no facts)';
  for var S: TSymbol in Store.FindSymbolsByExactName(pRoutine) do
    if Store.GetSymbolFacts(S.Id).Present then Result:= Store.GetSymbolFacts(S.Id).UiAffinity;
end;

procedure TDLV171UiAffinityTest.U1_ClassWalkedLater;
begin
  Assert.AreEqual('FBox', AffinityOf([F_USER, F_DECL], 'Show'));
end;

procedure TDLV171UiAffinityTest.U2_ClassWalkedEarlier;
begin
  Assert.AreEqual('FBox', AffinityOf([F_DECL, F_USER], 'Show'));
end;

procedure TDLV171UiAffinityTest.U3_OtherClassStaysEmpty;
begin
  Assert.AreEqual('', AffinityOf([F_USER, F_DECL], 'Work'));
  Assert.AreEqual('', AffinityOf([F_DECL, F_USER], 'Work'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171UiAffinityTest);

end.