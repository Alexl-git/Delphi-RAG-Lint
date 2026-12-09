unit DLT.T4fs14.HelperMethodEdges;

/// <summary>Twin of run_helper_method_edges.ps1: a call to a method declared on a record/type HELPER must resolve to a call edge (TCallResolver never consulted type_helpers: the call produced a `call` ref and no edge, so find-callers answered "nothing calls this"). Case 1 a helper on a plain record (no alias), case 2 reached through an alias-typed receiver, case 3 a helper on an enum; the impostor guard (a same-named method of an unrelated class must not be bound by name alone) and the control (an ordinary method call still resolves with confidence certain).</summary>
/// <remarks>Twin of run_helper_method_edges.ps1. 9 checks as the runner, same order and conditions; the runner's DlSqlite scalar reads are TT4fSqlite on the scratch index. Every engine call is a spawned private engine. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_helper_method_edges.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14HelperMethodEdgesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1HelperEdgeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs1.Sqlite;

const
  BaseSrc = '''
unit uBaseH;

interface

type
  TWidget = record
    Value: Integer;
  end;

  TAliasW = TWidget;

  { Enum helpers are a everyday Delphi idiom (TMyEnum.ToString), and on ORM3
    CLIENT 16 of 22 helper targets are enums. }
  TMood = (moCalm, moCross);

implementation

end.
''';
  HelperSrc = '''
unit uHelperH;

interface

uses
  uBaseH;

type
  TWidgetHelper = record helper for TWidget
    procedure Poke;
  end;

  TMoodHelper = record helper for TMood
    function Describe: string;
  end;

implementation

procedure TWidgetHelper.Poke;
begin
end;

function TMoodHelper.Describe: string;
begin
  result:= '';
end;

end.
''';
  ImpostorSrc = '''
unit uImpostorH;

interface

type
  TOtherThing = class
    procedure Poke;
    procedure OrdinaryCall;
  end;

implementation

procedure TOtherThing.Poke;
begin
end;

procedure TOtherThing.OrdinaryCall;
begin
end;

end.
''';
  CallerSrc = '''
unit uCallerH;

interface

procedure CallViaHelper;
procedure CallViaAliasHelper;
procedure CallOrdinaryMethod;
procedure CallViaEnumHelper;

implementation

uses
  uBaseH, uHelperH, uImpostorH;

procedure CallViaHelper;
var
  W: TWidget;
begin
  W.Poke;
end;

procedure CallViaAliasHelper;
var
  X: TAliasW;
begin
  X.Poke;
end;

procedure CallOrdinaryMethod;
var
  O: TOtherThing;
begin
  O.OrdinaryCall;
end;

procedure CallViaEnumHelper;
var
  M: TMood;
begin
  M.Describe;
end;

end.
''';
  Helper = 'uhelperh.twidgethelper.poke';
  Impostor = 'uimpostorh.totherthing.poke';
  Ordinary = 'uimpostorh.totherthing.ordinarycall';

function EdgeFrom(const pCaller, pTarget: string): string;
begin
  Result:= 'FROM call_edges e JOIN refs r ON r.id = e.ref_id JOIN symbols en ON en.id = r.enclosing_symbol_id JOIN symbols t ON t.id = e.target_symbol_id ' +
    'WHERE en.name LIKE ''' + pCaller + ''' COLLATE NOCASE AND LOWER(t.qualified_name) = ''' + pTarget + '''';
end;

procedure TDLT4fs14HelperMethodEdgesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-helperedge');
  try
    Fx.Put('uBaseH.pas', BaseSrc);
    Fx.Put('uHelperH.pas', HelperSrc);
    Fx.Put('uImpostorH.pas', ImpostorSrc);
    Fx.Put('uCallerH.pas', CallerSrc);
    var Db: string:= TT4fDb.Guard(Fx.P('helper.sqlite'));
    TT3.Go(Fx, ['index', Fx.Work, '--db', Db, '--quiet']);
    var Edges: TFunc<string, string, Integer>:= function(pCaller, pTarget: string): Integer
      begin
        Result:= StrToIntDef(TT4fSqlite.Scalar(Db, 'SELECT COUNT(*) ' + EdgeFrom(pCaller, pTarget)), -1);
      end;
    var Conf: TFunc<string, string, string>:= function(pCaller, pTarget: string): string
      begin
        Result:= TT4fSqlite.Scalar(Db, 'SELECT e.confidence ' + EdgeFrom(pCaller, pTarget));
      end;
    var PlainToHelper: Integer:= Edges('CallViaHelper', Helper);
    var PlainConf: string:= Conf('CallViaHelper', Helper);
    var PlainToImpostor: Integer:= Edges('CallViaHelper', Impostor);
    var AliasToHelper: Integer:= Edges('CallViaAliasHelper', Helper);
    var AliasToImpostor: Integer:= Edges('CallViaAliasHelper', Impostor);
    var OrdinaryResolves: Integer:= Edges('CallOrdinaryMethod', Ordinary);
    var EnumToHelper: Integer:= Edges('CallViaEnumHelper', 'uhelperh.tmoodhelper.describe');
    var OrdinaryConf: string:= Conf('CallOrdinaryMethod', Ordinary);
    var HelperRows: Integer:= StrToIntDef(TT4fSqlite.Scalar(Db, 'SELECT COUNT(*) FROM type_helpers'), -1);

    FRec.Add('CONTROL: type_helpers is populated', HelperRows >= 1, 'rows=' + IntToStr(HelperRows));
    FRec.Add('HAZARD: W.Poke resolves to the helper method', PlainToHelper >= 1, 'edges=' + IntToStr(PlainToHelper));
    FRec.Add('HAZARD: and with confidence certain', PlainConf = 'certain', 'confidence=' + PlainConf);
    FRec.Add('HAZARD: X.Poke on an alias-typed receiver resolves', AliasToHelper >= 1, 'edges=' + IntToStr(AliasToHelper));
    FRec.Add('HAZARD: M.Describe on an enum-typed receiver resolves', EnumToHelper >= 1, 'edges=' + IntToStr(EnumToHelper));
    FRec.Add('the plain-record call does NOT bind the impostor Poke', PlainToImpostor = 0, 'edges=' + IntToStr(PlainToImpostor));
    FRec.Add('the alias-typed call does NOT bind the impostor Poke', AliasToImpostor = 0, 'edges=' + IntToStr(AliasToImpostor));
    FRec.Add('a non-helper method call still resolves', OrdinaryResolves >= 1, 'edges=' + IntToStr(OrdinaryResolves));
    FRec.Add('and still with confidence certain', OrdinaryConf = 'certain', 'confidence=' + OrdinaryConf);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14HelperMethodEdgesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14HelperMethodEdgesTest.T1HelperEdgeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HelperEdgeCheck', ['CONTROL: type_helpers is populated', 'HAZARD: W.Poke resolves to the helper method', 'HAZARD: and with confidence certain',
    'HAZARD: X.Poke on an alias-typed receiver resolves', 'HAZARD: M.Describe on an enum-typed receiver resolves', 'the plain-record call does NOT bind the impostor Poke',
    'the alias-typed call does NOT bind the impostor Poke', 'a non-helper method call still resolves', 'and still with confidence certain']);
  TDUnitX.RegisterTestFixture(TDLT4fs14HelperMethodEdgesTest);

end.
