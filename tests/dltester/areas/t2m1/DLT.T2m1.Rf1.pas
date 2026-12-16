unit DLT.T2m1.Rf1;

/// <summary>Twin of run_v156_RF1.ps1: duplicate-global-decl compares the types a declaration names, one level deep (unit pair written to a scratch folder; --library-db none, no platform library involved).</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_RF1.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1Rf1Test = class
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
    procedure M1Rf1Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  System.IOUtils,
  System.Generics.Collections,
  System.RegularExpressions;

const
  UnitA = 'unit uRf1A;'#13#10'interface'#13#10'type'#13#10'  TLeafDiff = array [1..2] of Integer;'#13#10'  THoldDiff = array [1..3] of TLeafDiff;'#13#10'  TLeafSame = array [1..2] of Integer;'#13#10'  THoldSame = array [1..3] of TLeafSame;'#13#10 +
    '  THoldGone = array [1..3] of TNowhereDeclared;'#13#10'  TPlain    = array [1..3] of Integer;'#13#10'  TRecLeaf  = record X: Integer; end;'#13#10'  TRecHold  = array [1..3] of TRecLeaf;'#13#10'implementation'#13#10'end.'#13#10;
  UnitB = 'unit uRf1B;'#13#10'interface'#13#10'type'#13#10'  TLeafDiff = array [1..9] of Integer;'#13#10'  THoldDiff = array [1..3] of TLeafDiff;'#13#10'  TLeafSame = array [1..2] of Integer;'#13#10'  THoldSame = array [1..3] of TLeafSame;'#13#10 +
    '  THoldGone = array [1..3] of TNowhereDeclared;'#13#10'  TPlain    = array [1..3] of Integer;'#13#10'  TRecLeaf  = record X: Integer; end;'#13#10'  TRecHold  = array [1..3] of TRecLeaf;'#13#10'implementation'#13#10'end.'#13#10;
procedure TDLT2m1Rf1Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mrf1');
  try
    Fx.Put('src\uRf1A.pas', UnitA);
    Fx.Put('src\uRf1B.pas', UnitB);
    TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db, '--quiet']);
    FRec.Add('scratch index built', FileExists(Fx.Db), 'no DB');
    var All: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--quiet', '--library-db', 'none']);
    var M: TDictionary<string, string>:= TDictionary<string, string>.Create;
    try
      for var N: string in ['TLeafDiff', 'THoldDiff', 'TLeafSame', 'THoldSame', 'THoldGone', 'TPlain', 'TRecHold'] do
      begin
        var Parts: TArray<string>:= nil;
        for var F: TTwinFind in All do
          if (F.Rule = 'duplicate-global-decl') and TRegEx.IsMatch(F.Msg, '^' + TRegEx.Escape(N) + '\b', [roIgnoreCase]) then
            Parts:= Parts + [F.Msg];
        M.Add(N, string.Join(' | ', Parts));
      end;
      FRec.Add('POSITIVE TPlain still fires and says identical', TRegEx.IsMatch(M['TPlain'], 'identical,', [roIgnoreCase]) and not M['TPlain'].Contains('NOT compared'), M['TPlain']);
      FRec.Add('TLeafDiff says DECLARATIONS DIFFER', M['TLeafDiff'].Contains('DECLARATIONS DIFFER'), M['TLeafDiff']);
      FRec.Add('THoldDiff fires and says DECLARATIONS DIFFER', (M['THoldDiff'] <> '') and M['THoldDiff'].Contains('DECLARATIONS DIFFER') and M['THoldDiff'].Contains('TLeafDiff', True), M['THoldDiff']);
      FRec.Add('THoldSame says identical', TRegEx.IsMatch(M['THoldSame'], 'identical,', [roIgnoreCase]) and not M['THoldSame'].Contains('NOT compared') and not M['THoldSame'].Contains('DIFFER'), M['THoldSame']);
      FRec.Add('THoldGone is identical since v161 NITS', TRegEx.IsMatch(M['THoldGone'], 'identical,', [roIgnoreCase]) and not M['THoldGone'].Contains('NOT compared') and not M['THoldGone'].Contains('DIFFER'), M['THoldGone']);
      FRec.Add('TRecHold (record bodies equal) is identical since 1.69 EXT-FP', TRegEx.IsMatch(M['TRecHold'], 'identical,', [roIgnoreCase]) and not M['TRecHold'].Contains('NOT compared') and not M['TRecHold'].Contains('DIFFER'), M['TRecHold']);
    finally
      M.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1Rf1Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1Rf1Test.M1Rf1Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('M1Rf1Check', ['scratch index built', 'POSITIVE TPlain still fires and says identical', 'TLeafDiff says DECLARATIONS DIFFER', 'THoldDiff fires and says DECLARATIONS DIFFER', 'THoldSame says identical', 'THoldGone is identical since v161 NITS', 'TRecHold (record bodies equal) is identical since 1.69 EXT-FP']);
  TDUnitX.RegisterTestFixture(TDLT2m1Rf1Test);

end.