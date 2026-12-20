unit DLT.V171usessuffix.UsesOrder;

/// <summary>1.71 lane USESSUFFIX: a bare call of a name two used units declare binds to the unit listed last in the
/// uses clauses (the implementation uses after the interface uses), as the compiler does, and stays unbound when
/// that unit cannot be known.</summary>
/// <remarks>Spawns the engine once on a scratch tree; every case is one unit with one call. The expected answers of
/// the decided cases are dcc64's (37.0). X* = the contract (RED before the lane); C* = controls that stay unbound;
/// P* = bound before and after. Category v171usessuffix.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>refs.symbol_id of a bare call that more than one used unit could answer.</summary>
  [TestFixture]
  [Category('v171usessuffix')]
  TDLV171UsesOrderTest = class
  strict private
    FFx: TC4Fx;
    procedure WriteCase(const pUnit, pIntfUses, pImplUses, pCall: string);
    function Target(const pUnit, pCall: string): string;
  public
    /// <summary>Writes the library units and one unit per case, then indexes the tree.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The routine one call binds to, or UNBOUND.</summary>
    /// <param name="pUnit">The unit that holds the call.</param>
    /// <param name="pCall">The called name.</param>
    /// <param name="pExpect">Qualified name of the target, or UNBOUND.</param>
    [Test]
    [TestCase('P1_OnlyInTheEarlierUnit', 'CaseEarlier,OnlyA,Lib.A.OnlyA')]
    [TestCase('P2_OverloadsPickedByCount', 'CaseOverload,Ov,Lib.A.Ov')]
    [TestCase('P3_HelperOfATypeOfTheLastUnit', 'CaseHelper,Hop,CaseHelper.TFwdHelper.Hop')]
    [TestCase('X1_LastUnitWins', 'CaseLast,Plain,Lib.B.Plain')]
    [TestCase('X2_OrderNotName', 'CaseSwapped,Plain,Lib.A.Plain')]
    [TestCase('X3_ImplementationUsesComeLater', 'CaseImpl,Plain,Lib.A.Plain')]
    [TestCase('X4_UnresolvedEarlierUnitIsHarmless', 'CaseMissingFirst,Plain,Lib.B.Plain')]
    [TestCase('X5_LaterWithoutOverloadHides', 'CaseHide,Hid,Lib.B.Hid')]
    [TestCase('X6_EarlierWithoutOverloadIsHidden', 'CaseHalf,Half,Lib.B.Half')]
    [TestCase('X7_ParameterlessCall', 'CaseQuiet,Quiet,Lib.B.Quiet')]
    [TestCase('X8_ReExportedClassKeepsItsMembers', 'CaseAlias,Make,Lib.A.TKit.Make')]
    [TestCase('X9_CastAcrossBothUsesClauses', 'CaseCast,TCastMe,Lib.A.TCastMe')]
    [TestCase('X10_PrivateTypeOfTheLaterUnit', 'CasePrivate,TPrivate,Lib.A.TPrivate')]
    [TestCase('X11_UnresolvedUnitBetween', 'CaseBetween,Half,Lib.B.Half')]
    [TestCase('X12_CastToTheOwnImplementationType', 'CaseOwn,Walk,CaseOwn.TNode.Walk')]
    [TestCase('X13_ChainThroughTheOwnImplementationType', 'CaseOwn,Step,CaseOwn.TNode.Step')]
    [TestCase('X14_ForwardIsNotASecondType', 'CaseForward,Tell,Lib.A.TFwd.Tell')]
    [TestCase('C7_UnresolvedUnitInsideAnOverloadSet', 'CaseBetweenSet,Two,Lib.A.Two')]
    [TestCase('C6_CastWithUnresolvedLaterUnit', 'CaseCastMissing,TCastMe,UNBOUND')]
    [TestCase('X15_UnresolvedLaterUnitWithHarmlessCandidates', 'CaseGui,Plain,Lib.B.Plain')]
    [TestCase('X16_CastBesideAHarmlessCandidate', 'CaseGuiCast,TCastMe,Lib.A.TCastMe')]
    [TestCase('X17_ReExportedParameterType', 'CaseBox,Draw,Lib.B.Draw')]
    [TestCase('C8_OneCandidateDeclaresTheName', 'CaseGuiHides,Quiet,UNBOUND')]
    [TestCase('C9_OneCandidateReExportsTheType', 'CaseGuiAlias,TCastMe,UNBOUND')]
    [TestCase('C10_NotAPartOfTheWrittenName', 'CaseGuiDotted,Plain,UNBOUND')]
    [TestCase('C1_UnresolvedLaterUnit', 'CaseMissingLast,Plain,UNBOUND')]
    [TestCase('C2_SameOverloadInBoth', 'CaseTwin,Twin,UNBOUND')]
    [TestCase('C3_LaterUnitHasATypeOfTheName', 'CaseType,Plain,UNBOUND')]
    [TestCase('C4_UnitListedTwice', 'CaseTwice,Plain,UNBOUND')]
    [TestCase('C5_UnresolvedUnitInTheImplementationUses', 'CaseMissingImpl,Plain,UNBOUND')]
    procedure S2(const pUnit, pCall, pExpect: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs13.Common;

const
  TREE    = 'order';
  DB_FILE = 'order.sqlite';
  UNBOUND = 'UNBOUND';
  CALL_ONE = '(1)';
  LIB_A = 'unit Lib.A;'#13#10'interface'#13#10'type'#13#10'  TKit = class'#13#10 +
          '    class procedure Make(X: Integer);'#13#10'  end;'#13#10 +
          '  TFwd = class;'#13#10'  TFwd = class'#13#10 +
          '    class procedure Tell(X: Integer);'#13#10'  end;'#13#10'  TBox = record L: Integer; end;'#13#10'  TCastMe = type Integer;'#13#10'  TPrivate = type Integer;'#13#10 +
          'function Plain(X: Integer): Integer;'#13#10 +
          'function OnlyA(X: Integer): Integer;'#13#10 +
          'function Ov(X: Integer): Integer; overload;'#13#10 +
          'function Hid(X: Integer): Integer; overload;'#13#10 +
          'function Half(X: Integer): Integer;'#13#10 +
          'function Twin(X: Integer): Integer; overload;'#13#10 +
          'function Two(X: Integer): Integer; overload;'#13#10 +
          'procedure Quiet;'#13#10 +
          'implementation'#13#10 +
          'class procedure TKit.Make(X: Integer); begin end;'#13#10 +
          'class procedure TFwd.Tell(X: Integer); begin end;'#13#10 +
          'function Plain(X: Integer): Integer; begin Result:= X; end;'#13#10 +
          'function OnlyA(X: Integer): Integer; begin Result:= X; end;'#13#10 +
          'function Ov(X: Integer): Integer; begin Result:= X; end;'#13#10 +
          'function Hid(X: Integer): Integer; begin Result:= X; end;'#13#10 +
          'function Half(X: Integer): Integer; begin Result:= X; end;'#13#10 +
          'function Twin(X: Integer): Integer; begin Result:= X; end;'#13#10 +
          'function Two(X: Integer): Integer; begin Result:= X; end;'#13#10 +
          'procedure Quiet; begin end;'#13#10'end.'#13#10;
  LIB_B = 'unit Lib.B;'#13#10'interface'#13#10'uses Lib.A;'#13#10'type'#13#10'  TKit = Lib.A.TKit;'#13#10'  TBox = Lib.A.TBox;'#13#10'  PBox = ^TBox;'#13#10'  TCastMe = type Byte;'#13#10'  TNode = class end;'#13#10'  TFwd = class end;'#13#10 +
          'function Plain(X: Integer): Integer;'#13#10 +
          'function Ov(X, Y: Integer): Integer; overload;'#13#10 +
          'function Hid(X: Integer): Integer;'#13#10 +
          'function Half(X: Integer): Integer; overload;'#13#10 +
          'function Twin(Y: Integer): Integer; overload;'#13#10 +
          'function Two(const S: string): Integer; overload;'#13#10 +
          'procedure Draw(const R: TBox); overload;'#13#10 +
          'procedure Draw(R: PBox); overload;'#13#10 +
          'procedure Quiet;'#13#10 +
          'implementation'#13#10'type'#13#10'  TPrivate = type Byte;'#13#10 +
          'function Plain(X: Integer): Integer; begin Result:= X; end;'#13#10 +
          'function Ov(X, Y: Integer): Integer; begin Result:= X; end;'#13#10 +
          'function Hid(X: Integer): Integer; begin Result:= X; end;'#13#10 +
          'function Half(X: Integer): Integer; begin Result:= X; end;'#13#10 +
          'function Twin(Y: Integer): Integer; begin Result:= Y; end;'#13#10 +
          'function Two(const S: string): Integer; begin Result:= 0; end;'#13#10 +
          'procedure Draw(const R: TBox); begin end;'#13#10 +
          'procedure Draw(R: PBox); begin end;'#13#10 +
          'procedure Quiet; begin end;'#13#10'end.'#13#10;
  LIB_T = 'unit Lib.T;'#13#10'interface'#13#10'type'#13#10'  Plain = type Integer;'#13#10'implementation'#13#10'end.'#13#10;
  { Pane is two indexed units, so the uses entry stays unresolved; none of them declares Plain }
  PANE_VCL = 'unit Vcl.Pane;'#13#10'interface'#13#10'implementation'#13#10'procedure Plain; begin end;'#13#10'end.'#13#10;
  PANE_FMX = 'unit FMX.Pane;'#13#10'interface'#13#10'procedure Quiet;'#13#10'implementation'#13#10'procedure Quiet; begin end;'#13#10'end.'#13#10;
  SHEET_VCL = 'unit Vcl.Sheet;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  SHEET_FMX = 'unit FMX.Sheet;'#13#10'interface'#13#10'uses Lib.A;'#13#10'type'#13#10'  TCastMe = Lib.A.TCastMe;'#13#10'implementation'#13#10'end.'#13#10;
  CASE_TEXT = 'unit %0:s;'#13#10'interface'#13#10'%1:s'#13#10'procedure Go;'#13#10'implementation'#13#10'%2:s'#13#10 +
              'procedure Go;'#13#10'begin'#13#10'  %3:s;'#13#10'end;'#13#10'end.'#13#10;
  { the own implementation type TNode (with a forward) beside Lib.B's: a cast receiver and a two-step chain }
  OWN_TEXT = 'unit CaseOwn;'#13#10'interface'#13#10'uses Lib.A, Lib.B;'#13#10'procedure Go(P: TObject);'#13#10 +
             'implementation'#13#10'type'#13#10'  TNode = class;'#13#10'  THold = class'#13#10'    FNode: TNode;'#13#10'  end;'#13#10 +
             '  TNode = class'#13#10'    FHold: THold;'#13#10'    FNext: TNode;'#13#10'    procedure Step;'#13#10 +
             '    procedure Walk;'#13#10'  end;'#13#10 +
             'procedure TNode.Step;'#13#10'begin'#13#10'end;'#13#10 +
             'procedure TNode.Walk;'#13#10'begin'#13#10'  FHold.FNode.Step;'#13#10'end;'#13#10 +
             'procedure Go(P: TObject);'#13#10'begin'#13#10'  TNode(P).Walk;'#13#10'end;'#13#10'end.'#13#10;
  { a helper for a type that two used units declare, one of them with a forward }
  HELPER_TEXT = 'unit CaseHelper;'#13#10'interface'#13#10'uses Lib.B, Lib.A;'#13#10'type'#13#10 +
                '  TFwdHelper = class helper for TFwd'#13#10'    procedure Hop(X: Integer);'#13#10'  end;'#13#10 +
                'procedure Go(P: TFwd);'#13#10'implementation'#13#10 +
                'procedure TFwdHelper.Hop(X: Integer);'#13#10'begin'#13#10'end;'#13#10 +
                'procedure Go(P: TFwd);'#13#10'begin'#13#10'  P.Hop(1);'#13#10'end;'#13#10'end.'#13#10;
  { the argument's TBox is Lib.A's, the parameter's is Lib.B's re-export of it }
  BOX_TEXT = 'unit CaseBox;'#13#10'interface'#13#10'uses Lib.B, Lib.A;'#13#10'procedure Go;'#13#10'implementation'#13#10 +
             'procedure Go;'#13#10'var'#13#10'  R: TBox;'#13#10'begin'#13#10'  Draw(R);'#13#10'end;'#13#10'end.'#13#10;
  USES_AB   = 'uses Lib.A, Lib.B;';
  TARGET_SQL = 'SELECT COALESCE(s.qualified_name, ''' + UNBOUND + ''') FROM refs r JOIN files f ON f.id = r.file_id ' +
               'LEFT JOIN symbols s ON s.id = r.symbol_id WHERE r.kind = ''call'' AND r.name_text = ''%s'' ' +
               'AND f.path LIKE ''%%\%s.pas''';

procedure TDLV171UsesOrderTest.WriteCase(const pUnit, pIntfUses, pImplUses, pCall: string);
begin
  TFile.WriteAllText(TPath.Combine(FFx.P(TREE), pUnit + '.pas'), Format(CASE_TEXT, [pUnit, pIntfUses, pImplUses, pCall]),
    TEncoding.ASCII);
end;

procedure TDLV171UsesOrderTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v171usesorder');
  var Dir: string:= FFx.P(TREE);
  TDirectory.CreateDirectory(Dir);
  TFile.WriteAllText(TPath.Combine(Dir, 'Lib.A.pas'), LIB_A, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'Lib.B.pas'), LIB_B, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'Lib.T.pas'), LIB_T, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'CaseHelper.pas'), HELPER_TEXT, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'CaseBox.pas'), BOX_TEXT, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'CaseOwn.pas'), OWN_TEXT, TEncoding.ASCII);
  WriteCase('CaseForward', 'uses Lib.B, Lib.A;', '', 'TFwd.Tell' + CALL_ONE);
  TFile.WriteAllText(TPath.Combine(Dir, 'Vcl.Pane.pas'), PANE_VCL, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'FMX.Pane.pas'), PANE_FMX, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'Vcl.Sheet.pas'), SHEET_VCL, TEncoding.ASCII);
  TFile.WriteAllText(TPath.Combine(Dir, 'FMX.Sheet.pas'), SHEET_FMX, TEncoding.ASCII);
  WriteCase('CaseGui', 'uses Lib.A, Lib.B, Pane;', '', 'Plain' + CALL_ONE);
  WriteCase('CaseGuiHides', 'uses Lib.A, Lib.B, Pane;', '', 'Quiet');
  WriteCase('CaseGuiCast', 'uses Lib.B;', 'uses Lib.A, Pane;', 'TCastMe' + CALL_ONE);
  WriteCase('CaseGuiAlias', 'uses Lib.B;', 'uses Lib.A, Sheet;', 'TCastMe' + CALL_ONE);
  WriteCase('CaseGuiDotted', 'uses Lib.A, Lib.B, Missing.Pane;', '', 'Plain' + CALL_ONE);
  WriteCase('CaseEarlier', USES_AB, '', 'OnlyA' + CALL_ONE);
  WriteCase('CaseOverload', USES_AB, '', 'Ov' + CALL_ONE);
  WriteCase('CaseLast', USES_AB, '', 'Plain' + CALL_ONE);
  WriteCase('CaseSwapped', 'uses Lib.B, Lib.A;', '', 'Plain' + CALL_ONE);
  WriteCase('CaseImpl', 'uses Lib.B;', 'uses Lib.A;', 'Plain' + CALL_ONE);
  WriteCase('CaseMissingFirst', 'uses Missing.Kit, Lib.A, Lib.B;', '', 'Plain' + CALL_ONE);
  WriteCase('CaseHide', USES_AB, '', 'Hid' + CALL_ONE);
  WriteCase('CaseHalf', USES_AB, '', 'Half' + CALL_ONE);
  WriteCase('CaseQuiet', USES_AB, '', 'Quiet');
  WriteCase('CaseAlias', USES_AB, '', 'TKit.Make' + CALL_ONE);
  WriteCase('CaseCast', 'uses Lib.B;', 'uses Lib.A;', 'TCastMe' + CALL_ONE);
  WriteCase('CasePrivate', USES_AB, '', 'TPrivate' + CALL_ONE);
  WriteCase('CaseCastMissing', 'uses Lib.B;', 'uses Lib.A, Missing.Kit;', 'TCastMe' + CALL_ONE);
  WriteCase('CaseBetween', 'uses Lib.A, Missing.Kit, Lib.B;', '', 'Half' + CALL_ONE);
  WriteCase('CaseBetweenSet', 'uses Lib.A, Missing.Kit, Lib.B;', '', 'Two' + CALL_ONE);
  WriteCase('CaseMissingLast', 'uses Lib.A, Lib.B, Missing.Kit;', '', 'Plain' + CALL_ONE);
  WriteCase('CaseTwin', USES_AB, '', 'Twin' + CALL_ONE);
  WriteCase('CaseType', 'uses Lib.A, Lib.B, Lib.T;', '', 'Plain' + CALL_ONE);
  WriteCase('CaseTwice', 'uses Lib.B, Lib.A, Lib.B;', '', 'Plain' + CALL_ONE);
  WriteCase('CaseMissingImpl', USES_AB, 'uses Missing.Kit;', 'Plain' + CALL_ONE);
  var R: TDLProcResult:= TT3.Go(FFx, ['index', Dir, '--db', FFx.P(DB_FILE)]);
  Assert.AreEqual(0, R.ExitCode, 'index: ' + R.Both);
end;

procedure TDLV171UsesOrderTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV171UsesOrderTest.Target(const pUnit, pCall: string): string;
begin
  var Rows: TArray<TArray<string>>:= TT4s13Sqlite.Query(FFx.P(DB_FILE), Format(TARGET_SQL, [pCall, pUnit]));
  Assert.AreEqual(1, Integer(Length(Rows)), 'call refs of ' + pCall + ' in ' + pUnit);
  Result:= Rows[0][0];
end;

procedure TDLV171UsesOrderTest.S2(const pUnit, pCall, pExpect: string);
begin
  Assert.AreEqual(pExpect, Target(pUnit, pCall), pUnit);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171UsesOrderTest);

end.