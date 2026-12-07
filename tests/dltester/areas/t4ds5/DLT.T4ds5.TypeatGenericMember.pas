unit DLT.T4ds5.TypeatGenericMember;

/// <summary>Twin of run_typeat_generic_member.ps1: typeat resolves an instance member that is inherited or lives on a generic base (ATokens.Count with TTokenList = TMyList of T) across two stores (project DB + library DB): the local resolves with the library DB passed last, ATokens.Count resolves to MyColl.TMyList.Count with signature NativeInt, an absent member keeps the honest owner_type_fallback floor, a project-internal inherited member resolves to the ancestor.</summary>
/// <remarks>11 runner checks -> 11 tests, 1:1 (ids = the runner Check names). Spawned engine; two synthetic DBs written in Delphi (the runner's here-strings). Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_typeat_generic_member.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5TypeatGenericMemberTest = class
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
    procedure T1TypeatCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common;

const
  IDS: array[0..10] of string = (
    'index lib exits 0',
    'index prj exits 0',
    'located ATokens line',
    'local resolves with dbLib passed last (primary-store selection)',
    'located Count line',
    'ATokens.Count resolves to the generic base Count property',
    'and shows the real signature (NativeInt)',
    'absent member -> honest owner-type floor (not a wrong symbol)',
    'reindex prj (with Inh) exits 0',
    'located D.BaseOp line',
    'inherited member resolves to the ancestor method');
  USE_LINE = '  N := ATokens.Count;';

/// <summary>Writes the first fixture file of this twin into the scratch folder.</summary>
procedure WriteGenericFixture(pFx: TC4Fx);
begin
  TT5.Put(pFx, 'lib\MyColl.pas', TT5.Src([
      'unit MyColl;', '', 'interface', '', 'type', '  TMyEnumerable<T> = class', '  public',
      '    function ToArray: TArray<T>;', '  end;', '', '  TMyList<T> = class(TMyEnumerable<T>)', '  public',
      '    property Count: NativeInt read GetCount;', '  end;', '', 'implementation', '', 'end.']));
end;

procedure TDLT4ds5TypeatGenericMemberTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5typeatgen');
  try
    var DbLib: string:= Fx.P('lib.sqlite');
    var DbPrj: string:= Fx.P('prj.sqlite');
    WriteGenericFixture(Fx);
    FRec.Add(IDS[0], TT5.Code(Fx, ['index', Fx.P('lib'), '--db', DbLib]) = 0);
    var Consumer: string:= Fx.P('prj\Consumer.pas');
    TT5.Put(Fx, 'prj\Consumer.pas', TT5.Src([
      'unit Consumer;', '', 'interface', '', 'type', '  TThing = class end;', '  TThingList = TMyList<TThing>;', '',
      '  TUser = class', '  public', '    procedure Use;', '  end;', '', 'var', '  GGlobalOnlyInPrj: Integer;', '',
      'implementation', '', 'procedure TUser.Use;', 'var', '  ATokens: TThingList;', '  N: NativeInt;', 'begin',
      USE_LINE, '  GGlobalOnlyInPrj := N;', 'end;', '', 'end.']));
    FRec.Add(IDS[1], TT5.Code(Fx, ['index', Fx.P('prj'), '--db', DbPrj]) = 0);
    var ALine: Integer:= TT5.LineNo(Consumer, USE_LINE);
    FRec.Add(IDS[2], ALine > 0);
    var ACol: Integer:= USE_LINE.IndexOf('ATokens') + 1;
    var AOut: string:= TT5.Both(Fx, ['typeat', Consumer + ':' + IntToStr(ALine) + ':' + IntToStr(ACol), '--db', DbPrj, '--db', DbLib, '--format', 'json']);
    FRec.Add(IDS[3], TT5.Rx(AOut, '"resolved":"Consumer\.TUser\.Use\.ATokens"'), AOut);
    var CLine: Integer:= TT5.LineNo(Consumer, USE_LINE);
    FRec.Add(IDS[4], CLine > 0);
    var CCol: Integer:= USE_LINE.IndexOf('.Count') + 2;
    var COut: string:= TT5.Both(Fx, ['typeat', Consumer + ':' + IntToStr(CLine) + ':' + IntToStr(CCol), '--db', DbPrj, '--db', DbLib, '--format', 'json']);
    FRec.Add(IDS[5], TT5.Rx(COut, '"resolved":"MyColl\.TMyList\.Count"'), COut);
    FRec.Add(IDS[6], TT5.Rx(COut, '"signature":"NativeInt"'), COut);
    TT5.Put(Fx, 'prj\NoSuch.pas', TT5.Src([
      'unit NoSuch;', '', 'interface', '', 'type', '  TThing2 = class end;', '  TList2 = TMyList<TThing2>;', '',
      '  TU2 = class', '    procedure P;', '  end;', '', 'implementation', '', 'procedure TU2.P;', 'var', '  L: TList2;',
      'begin', '  L.Nonexistent;', 'end;', '', 'end.']));
    TT5.Code(Fx, ['index', Fx.P('prj'), '--db', DbPrj]);
    var Ns: string:= Fx.P('prj\NoSuch.pas');
    var NsText: string:= '  L.Nonexistent;';
    var NsLine: Integer:= TT5.LineNo(Ns, NsText);
    var NsCol: Integer:= NsText.IndexOf('.Nonexistent') + 2;
    var NsOut: string:= TT5.Both(Fx, ['typeat', Ns + ':' + IntToStr(NsLine) + ':' + IntToStr(NsCol), '--db', DbPrj, '--db', DbLib, '--format', 'json']);
    FRec.Add(IDS[7], TT5.Rx(NsOut, '"owner_type_fallback":true'), NsOut);
    TT5.Put(Fx, 'prj\Inh.pas', TT5.Src([
      'unit Inh;', '', 'interface', '', 'type', '  TBase = class', '  public', '    procedure BaseOp;', '  end;', '',
      '  TDerived = class(TBase)', '  public', '    procedure DerivedOp;', '  end;', '', 'implementation', '',
      'procedure TBase.BaseOp; begin end;', '', 'procedure TDerived.DerivedOp;', 'var', '  D: TDerived;', 'begin',
      '  D.BaseOp;', 'end;', '', 'end.']));
    FRec.Add(IDS[8], TT5.Code(Fx, ['index', Fx.P('prj'), '--db', DbPrj]) = 0);
    var Inh: string:= Fx.P('prj\Inh.pas');
    var InhText: string:= '  D.BaseOp;';
    var InhLine: Integer:= TT5.LineNo(Inh, InhText);
    FRec.Add(IDS[9], InhLine > 0);
    var InhCol: Integer:= InhText.IndexOf('.BaseOp') + 2;
    var InhOut: string:= TT5.Both(Fx, ['typeat', Inh + ':' + IntToStr(InhLine) + ':' + IntToStr(InhCol), '--db', DbPrj, '--db', DbLib, '--format', 'json']);
    FRec.Add(IDS[10], TT5.Rx(InhOut, '"resolved":"Inh\.TBase\.BaseOp"'), InhOut);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5TypeatGenericMemberTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5TypeatGenericMemberTest.T1TypeatCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TypeatCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5TypeatGenericMemberTest);

end.
